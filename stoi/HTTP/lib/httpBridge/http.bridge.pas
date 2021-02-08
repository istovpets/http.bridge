unit http.bridge;

interface

uses System.SysUtils,
  System.Classes,
  System.Rtti,
  System.TypInfo,
  System.Net.HttpClientComponent,
  System.Net.HttpClient,
  System.Net.URLClient,
  System.NetEncoding,
  System.JSON,
  //
  uJsonConverter;

const
  IID_CanBeRemoteInterface = '{AE0ECD25-3E67-4767-9A9B-BB6D9585AA0A}';

type

  TValueAttribute = class(TCustomAttribute)
  private
    FValue: String;
  public
    constructor Create(const AValue: String);
  public
    property Value: String read FValue;
  end;

  BodyAttribute = class(TCustomAttribute);
  HeaderAttribute = class(TValueAttribute);
  PostAttribute = class(TValueAttribute);
  PutAttribute = class(TValueAttribute);
  GetAttribute = class(TValueAttribute);
  QueryAttribute = class(TValueAttribute);
  PathAttribute = class(TValueAttribute);

  IHTTPBridgeInterceptor = interface
    procedure DebugLog(message: String);
    procedure BeforeParseContent(AContent: TStringStream);
  end;

  IHTTPBridge = Interface(IInvokable)
    [IID_CanBeRemoteInterface]
  end;

  IBuilder<T> = interface
    function BaseURL(const aBaseURL: String): IBuilder<T>;
    function SetInterceptor(Value: IHTTPBridgeInterceptor): IBuilder<T>;
    function Get: T;
  end;

  HTTPBridge = class;

  TBuilderImplementation<T> = class(TInterfacedObject, IBuilder<T>)
  private
    FObj: T;
    FBridge: HTTPBridge;
  private
    function BaseURL(const aBaseURL: String): IBuilder<T>;
    function SetInterceptor(Value: IHTTPBridgeInterceptor): IBuilder<T>;
    function Get: T;
  public
    procedure AfterConstruction; override;
  end;

  HTTPBridge = class(TInterfacedObject, IInterface)
  private type
    THTTPBridgeVirtualInterface = class(TVirtualInterface)
    private
      FBridge: HTTPBridge;
    protected
      function _AddRef: Integer; override; stdcall;
      function _Release: Integer; override; stdcall;
    public
      constructor Create(ABridge: HTTPBridge; AInterface: Pointer);
      function QueryInterface(const IID: TGUID; out obj): HRESULT;
        override; stdcall;
    end;
  private
    FInterface: IInterface;
    FTypeInfo: PTypeInfo;
    [WEAK]
    FInterceptor: IHTTPBridgeInterceptor;
    FUrl: String;
  private
    procedure DebugLog(const AMessage: String);
    procedure BeforeParseContent(AContent: TStringStream);
    procedure ParseMethodAttrs(AMethod: TRttiMethod;
      out AHttpMethod, AHttpPath: string);
    procedure ParseArgsAttrs(AMethod: TRttiMethod; const AArgs: TArray<TValue>;
      var AHeaders: TNetHeaders; var AHttpQuery, AHttpPath: string;
      var ASourceStream: TStringStream);
    function ParseResult(AMethod: TRttiMethod;
      AContentStream: TStringStream): TValue;
  protected
    function IInterface.QueryInterface = QueryInterface;
    function QueryInterface(const IID: TGUID; out obj): HRESULT; stdcall;
    function InternalQI(const IID: TGUID; out obj): HRESULT; stdcall;
    procedure InvokeMethod(AMethod: TRttiMethod; const AArgs: TArray<TValue>;
      out AResult: TValue);
  protected
    constructor Create(AValue: PTypeInfo);
    class function InternalBuild<T>(out ABridge: HTTPBridge): T;
  public
    destructor Destroy; override;
    class function Build<T>: IBuilder<T>;
  public
    property Url: string read FUrl write FUrl;
  end;

  EHTTPBridgeException = class(Exception);

  EHTTPStatusException = class(EHTTPBridgeException)
  public
    HttpStatusCode: Integer;
    HttpStatusText: string;
    HttpContent: string;
  public
    constructor Create(ACode: Integer; const AText, AContent: string);
  end;

implementation

function CorrectPath(const APath: string): string;
begin
  Result := APath;
  if (not APath.IsEmpty) and (not APath.StartsWith('/')) then
    Result := '/' + Result;
end;

{ HTTPBridge }

class function HTTPBridge.InternalBuild<T>(out ABridge: HTTPBridge): T;
var
  LResultValue: TValue;
  LIntf: IInterface;
begin
  LResultValue := TValue.From(Result);
  if LResultValue.TypeInfo.Kind = TTypeKind.tkInterface then
  begin
    ABridge := HTTPBridge.Create(LResultValue.TypeInfo);
    LIntf := (ABridge) as IInterface;
    LIntf.QueryInterface(LResultValue.TypeData.Guid, Result);
  end
  else
    raise EHTTPBridgeException.CreateFmt('Invalid type for Bridge: %s',
      [LResultValue.ToString]);
end;

constructor HTTPBridge.Create(AValue: PTypeInfo);
begin
  Inherited Create;
  FTypeInfo := AValue;
  Pointer(FInterface) := THTTPBridgeVirtualInterface.Create(Self, FTypeInfo);
  THTTPBridgeVirtualInterface(Pointer(FInterface)).OnInvoke := InvokeMethod;
end;

procedure HTTPBridge.DebugLog(const AMessage: String);
begin
  if Assigned(FInterceptor) then
    FInterceptor.DebugLog(AMessage);
end;

destructor HTTPBridge.Destroy;
begin
  THTTPBridgeVirtualInterface(Pointer(FInterface)).Free;
  Pointer(FInterface) := nil;
  inherited;
end;

procedure HTTPBridge.InvokeMethod(AMethod: TRttiMethod; const AArgs: TArray<TValue>;
  out AResult: TValue);
var
  LHttpPath, LHttpQuery, LHttpMethod: String;
  LHttpClient: TNetHTTPClient;
  LUrl: String;
  LSourceStream, LContentStream: TStringStream;
  LResponse: IHTTPResponse;
  LHttpHeaders: TArray<TNetHeader>;
begin
  DebugLog('Invoke [' + AMethod.Name + ']');

  LSourceStream := nil;
  LContentStream := nil;

  LHttpClient := TNetHTTPClient.Create(nil);
  try
    ParseMethodAttrs(AMethod, LHttpMethod, LHttpPath);
    ParseArgsAttrs(AMethod, AArgs, LHttpHeaders, LHttpQuery, LHttpPath,
      LSourceStream);

    LUrl := FUrl + CorrectPath(LHttpPath);
    if not LHttpQuery.IsEmpty then
      LUrl := LUrl + '?' + LHttpQuery;

    LContentStream := TStringStream.Create('', TEncoding.UTF8);
    LResponse := LHttpClient.Execute(LHttpMethod, LUrl, LSourceStream,
      LContentStream, LHttpHeaders);

    BeforeParseContent(LContentStream);
    if LResponse.StatusCode <> 200 then
      raise EHTTPStatusException.Create(LResponse.StatusCode,
        LResponse.StatusText, LContentStream.DataString);

    AResult := ParseResult(AMethod, LContentStream);

  finally
    FreeAndNil(LSourceStream);
    FreeAndNil(LContentStream);
    FreeAndNil(LHttpClient);
  end;

end;

function HTTPBridge.InternalQI(const IID: TGUID; out obj): HRESULT;
begin
  Result := THTTPBridgeVirtualInterface(Pointer(FInterface))
    .QueryInterface(IID, obj);
end;

procedure HTTPBridge.ParseArgsAttrs(AMethod: TRttiMethod;
  const AArgs: TArray<TValue>; var AHeaders: TNetHeaders;
  var AHttpQuery, AHttpPath: string; var ASourceStream: TStringStream);
var
  I: Integer;
  LParams: TArray<TRttiParameter>;
  LAttr: TCustomAttribute;
  LAttrValue, S: string;
  LValue: TValue;
  LStream: TStream;
  LJson: TJSONObject;
begin
  SetLength(AHeaders, 0);
  AHttpQuery := '';
  LParams := AMethod.GetParameters;

  for I := 0 to Length(LParams) - 1 do
  begin
    for LAttr in LParams[I].GetAttributes do
    begin
      LAttrValue := TValueAttribute(LAttr).Value;

      if LAttr is HeaderAttribute then
      begin
        S := AArgs[I + 1].ToString;
        if S.IsEmpty then
          raise Exception.CreateFmt('Header "%s" value is empty', [LAttrValue]);
        SetLength(AHeaders, Length(AHeaders) + 1);
        AHeaders[High(AHeaders)].Name := LAttrValue;
        AHeaders[High(AHeaders)].Value := S;
      end
      else if LAttr is QueryAttribute then
      begin
        if not AHttpQuery.IsEmpty then
          AHttpQuery := AHttpQuery + '&';
        AHttpQuery := AHttpQuery + LAttrValue + '=' + TNetEncoding.Url.Encode
          (AArgs[I + 1].ToString);
      end
      else if LAttr is PathAttribute then
      begin
        AHttpPath := AHttpPath.Replace('{' + LAttrValue + '}',
          AArgs[I + 1].ToString, [rfReplaceAll, rfIgnoreCase]);
      end
      else if LAttr is BodyAttribute then
      begin
        LValue := AArgs[I + 1];
        if LValue.IsType<String> then
          ASourceStream := TStringStream.Create(LValue.AsString, TEncoding.UTF8)
        else if LValue.IsType<TStringStream> then
        begin
          ASourceStream := TStringStream.Create;
          LStream := LValue.AsType<TStream>;
          LStream.Position := 0;
          ASourceStream.CopyFrom(LStream, LStream.Size);
        end
        else if LValue.IsType<TJSONObject> then
        begin
          LJson := LValue.AsType<TJSONObject>;
          ASourceStream := TStringStream.Create(LJson.ToString, TEncoding.UTF8)
        end
        else if LValue.Kind = tkRecord then
        begin
          LJson := TJsonConverter.RecordToJson(LValue);
          try
            ASourceStream := TStringStream.Create(LJson.ToString,
              TEncoding.UTF8)
          finally
            LJson.Free;
          end;
        end
        else if LValue.Kind = tkClass then
        begin
{$MESSAGE WARN 'TO DO: tkClass'}
        end
        else
          raise EHTTPBridgeException.Create('Unsupported body parameter type');
      end;
    end;
  end;
end;

procedure HTTPBridge.ParseMethodAttrs(AMethod: TRttiMethod;
  out AHttpMethod, AHttpPath: string);
var
  LAttr: TCustomAttribute;
begin
  AHttpMethod := '';
  AHttpPath := '';

  for LAttr in AMethod.GetAttributes do
  begin
    if (LAttr is GetAttribute) or (LAttr is PostAttribute) then
    begin
      if LAttr is GetAttribute then
        AHttpMethod := sHTTPMethodGet
      else if LAttr is PostAttribute then
        AHttpMethod := sHTTPMethodPost
      else if LAttr is PutAttribute then
        AHttpMethod := sHTTPMethodPut;
      AHttpPath := AHttpPath + TValueAttribute(LAttr).Value;
    end;
  end;
  if AHttpMethod.IsEmpty then
    raise Exception.Create('HTTP metod not set');
end;

function HTTPBridge.ParseResult(AMethod: TRttiMethod;
  AContentStream: TStringStream): TValue;
var
  LPResult: Pointer;
  LResultSize: Int64;
begin
  if Assigned(AMethod.ReturnType) then
    if AMethod.ReturnType.TypeKind = tkRecord then
    begin
      LResultSize := AMethod.ReturnType.Handle.TypeData.RecSize;
      GetMem(LPResult, LResultSize);
      try
        FillChar(LPResult^, LResultSize, 0);

        TJsonConverter.JsonToRecord(LPResult, AMethod.ReturnType,
          AContentStream.DataString);
        TValue.MakeWithoutCopy(LPResult, AMethod.ReturnType.Handle, Result);
      finally
        FreeMem(LPResult, LResultSize);
      end;
    end
    else if AMethod.ReturnType.TypeKind = tkClass then
    begin
{$MESSAGE WARN 'TO DO: tkClass'}
    end
    else if AMethod.ReturnType.TypeKind = tkString then
    begin
      Result := TValue.From(AContentStream.DataString);
    end
    else
      raise Exception.Create('Result type must be record type');
end;

procedure HTTPBridge.BeforeParseContent(AContent: TStringStream);
begin
  if Assigned(FInterceptor) then
    FInterceptor.BeforeParseContent(AContent);
end;

class function HTTPBridge.Build<T>: IBuilder<T>;
begin
  Result := TBuilderImplementation<T>.Create;
end;

function HTTPBridge.QueryInterface(const IID: TGUID; out obj): HRESULT;
begin
  Result := InternalQI(IID, obj);
end;

{ HTTPBridge.THTTPBridgeVirtualInterface }

constructor HTTPBridge.THTTPBridgeVirtualInterface.Create(ABridge: HTTPBridge;
  AInterface: Pointer);
begin
  inherited Create(AInterface);
  FBridge := ABridge;
end;

function HTTPBridge.THTTPBridgeVirtualInterface.QueryInterface(const IID: TGUID;
  out obj): HRESULT;
begin
  Result := inherited;
  if Result <> 0 then
    Result := FBridge.InternalQI(IID, obj);
end;

function HTTPBridge.THTTPBridgeVirtualInterface._AddRef: Integer;
begin
  Result := FBridge._AddRef;
end;

function HTTPBridge.THTTPBridgeVirtualInterface._Release: Integer;
begin
  Result := FBridge._Release;
end;

{ TBuilderImplementation<T> }

procedure TBuilderImplementation<T>.AfterConstruction;
begin
  inherited;
  FObj := HTTPBridge.InternalBuild<T>(FBridge);
end;

function TBuilderImplementation<T>.BaseURL(const aBaseURL: String): IBuilder<T>;
begin
  FBridge.FUrl := aBaseURL;
  Result := Self;
end;

function TBuilderImplementation<T>.Get: T;
begin
  Result := FObj;
end;

function TBuilderImplementation<T>.SetInterceptor(Value: IHTTPBridgeInterceptor)
  : IBuilder<T>;
begin
  FBridge.FInterceptor := Value;
  Result := Self;
end;

{ TValueAttribute }

constructor TValueAttribute.Create(const AValue: String);
begin
  inherited Create;
  FValue := AValue;
end;

{ EHTTPStatusException }

constructor EHTTPStatusException.Create(ACode: Integer;
  const AText, AContent: string);
begin
  inherited CreateFmt('HTTP error. Status code: %d, Status text: %s',
    [ACode, AText]);
  HttpStatusCode := ACode;
  HttpStatusText := AText;
  HttpContent := AContent;
end;

end.
