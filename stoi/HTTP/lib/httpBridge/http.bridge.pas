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

const
  str_HTTP_Proto = 'http';
  str_HTTPS_Proto = 'https';
  str_TCP_Proto = 'TCP';
  sec = 1000;
  int_DefaultExecuteTimeout = 5 * 60 * sec;
  int_DefaultConnectTimeout = 10 * sec;

type

  TNamedAttribute = class(TCustomAttribute)
  private
    FName: String;
  public
    constructor Create(const aName: String);
    property Name: String read FName;
  end;

  TNamedValueAttribute = class(TCustomAttribute)
  private
    FName, FValue: String;
  public
    constructor Create(const aName, AValue: String);
    property Name: String read FName;
    property Value: String read FValue;
  end;

  HEADER = class(TNamedAttribute);
  BODY = class(TCustomAttribute);
  POST = class(TNamedAttribute);
  GET = class(TNamedAttribute);
  QUERY = class(TNamedAttribute);
  PATH = class(TNamedAttribute);
  PATHVALUE = class(TNamedValueAttribute);

  IHTTPBridgeInterceptor = interface
    procedure D(message: String);
  end;

  IHTTPBridge = Interface(IInvokable)
    [IID_CanBeRemoteInterface]
  end;

  IBuilder<T> = interface
    function BaseURL(const aBaseURL: String): IBuilder<T>;
    function SetInterceptor(Value: IHTTPBridgeInterceptor): IBuilder<T>;
    function GET: T;
  end;

  HTTPBridge = class;

  TBuilderImplementation<T> = class(TInterfacedObject, IBuilder<T>)
  private
    FObj: T;
    FBridge: HTTPBridge;
  private
    function BaseURL(const aBaseURL: String): IBuilder<T>;
    function SetInterceptor(Value: IHTTPBridgeInterceptor): IBuilder<T>;
    function GET: T;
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
    URL: String;
  private
    procedure D(const AMessage: String);
    procedure ParseMethodAttrs(AMethod: TRttiMethod;
      out AHttpMethod, AHttpPath: string);
    procedure ParseArgsAttrs(AMethod: TRttiMethod; const AArgs: TArray<TValue>;
      var AHeaders: TNetHeaders; var AHttpQuery, AHttpPath: string;
      var AInStream: TStringStream);
    function ParseResult(AMethod: TRttiMethod;
      AContentStream: TStringStream): TValue;
  protected
    function IInterface.QueryInterface = QueryInterface;
    function QueryInterface(const IID: TGUID; out obj): HRESULT; stdcall;
    function InternalQI(const IID: TGUID; out obj): HRESULT; stdcall;
    procedure Generic(AMethod: TRttiMethod; const AArgs: TArray<TValue>;
      out AResult: TValue);
  protected
    constructor Create(AValue: PTypeInfo);
    class function InternalBuild<T>(out ABridge: HTTPBridge): T;
  public
    destructor Destroy; override;
    class function Build<T>: IBuilder<T>;
  end;

  EHTTPBridgeException = class(Exception);

  EHTTPStatusException = class(EHTTPStatusException)
  public
{$MESSAGE WARN 'TO DO: HTTPException'}
    HttpStatusCode: Integer;
    HttpStatusText: string;
  end;

implementation

{ TNamedAttribute }

constructor TNamedAttribute.Create(const aName: String);
begin
  FName := aName;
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
    raise EHTTPBridgeException.Create('Invalid type for Bridge : ' +
      LResultValue.ToString);
end;

constructor HTTPBridge.Create(AValue: PTypeInfo);
begin
  Inherited Create;
  FTypeInfo := AValue;
  Pointer(FInterface) := THTTPBridgeVirtualInterface.Create(Self, FTypeInfo);
  THTTPBridgeVirtualInterface(Pointer(FInterface)).OnInvoke := Generic;
end;

procedure HTTPBridge.D(const AMessage: String);
begin
  if Assigned(FInterceptor) then
    FInterceptor.D(AMessage);
end;

destructor HTTPBridge.Destroy;
begin
  THTTPBridgeVirtualInterface(Pointer(FInterface)).Free;
  Pointer(FInterface) := nil;
  inherited;
end;

procedure HTTPBridge.Generic(AMethod: TRttiMethod; const AArgs: TArray<TValue>;
  out AResult: TValue);
var
  LHttpPath, LHttpQuery, LHttpMethod: String;
  LHttpClient: TNetHTTPClient;
  LUrl: String;
  LSourceStream, LContentStream: TStringStream;
  LResponse: IHTTPResponse;
  LHttpHeaders: TArray<TNetHeader>;
begin
  D('Invoke [' + AMethod.Name + ']');

  LSourceStream := nil;
  LContentStream := nil;

  LHttpClient := TNetHTTPClient.Create(nil);
  try
    ParseMethodAttrs(AMethod, LHttpMethod, LHttpPath);
    ParseArgsAttrs(AMethod, AArgs, LHttpHeaders, LHttpQuery, LHttpPath,
      LSourceStream);

    LUrl := URL + LHttpPath;
    if not LHttpQuery.IsEmpty then
      LUrl := LUrl + '?' + LHttpQuery;

    LContentStream := TStringStream.Create('', TEncoding.UTF8);
    LResponse := LHttpClient.Execute(LHttpMethod, LUrl, LSourceStream,
      LContentStream, LHttpHeaders);

    AResult := ParseResult(AMethod, LContentStream);

    if LResponse.StatusCode <> 200 then
      raise EHTTPBridgeException.Create(LResponse.StatusCode.ToString + ' - ' +
        LResponse.StatusText);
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
  var AHttpQuery, AHttpPath: string; var AInStream: TStringStream);
var
  I: Integer;
  LParams: TArray<TRttiParameter>;
  LAttr: TCustomAttribute;
  LAttrValue: string;
  LValue: TValue;
  LStream: TStream;
begin
  SetLength(AHeaders, 0);
  AHttpQuery := '';
  LParams := AMethod.GetParameters;

  for I := 0 to Length(LParams) - 1 do
  begin
    for LAttr in LParams[I].GetAttributes do
    begin
      LAttrValue := TNamedAttribute(LAttr).FName;

      if LAttr is HEADER then
      begin
        SetLength(AHeaders, Length(AHeaders) + 1);
        AHeaders[High(AHeaders)].Name := LAttrValue;
        AHeaders[High(AHeaders)].Value := AArgs[I + 1].ToString;
      end
      else if LAttr is QUERY then
      begin
        if not AHttpQuery.IsEmpty then
          AHttpQuery := AHttpQuery + '&';
        AHttpQuery := AHttpQuery + LAttrValue + '=' + TNetEncoding.URL.Encode
          (AArgs[I + 1].ToString);
      end
      else if LAttr is PATH then
      begin
        AHttpPath := LAttrValue.Replace('{' + LParams[I].Name + '}',
          AArgs[I + 1].ToString, [rfReplaceAll, rfIgnoreCase]);
      end
      else if LAttr is BODY then
      begin
        LValue := AArgs[I + 1];
        if LValue.IsType<String> then
          AInStream := TStringStream.Create(LValue.AsString, TEncoding.UTF8)
        else if LValue.IsType<TStringStream> then
        begin
          AInStream := TStringStream.Create;
          LStream := LValue.AsType<TStream>;
          LStream.Position := 0;
          AInStream.CopyFrom(LStream, LStream.Size);
        end
        else if LValue.IsType<TJSONObject> then
        begin
{$MESSAGE WARN 'TO DO: HTTPBridge.ParseArgsAttrs'}
        end
        else if LValue.Kind = tkRecord then
        begin
{$MESSAGE WARN 'TO DO: HTTPBridge.ParseArgsAttrs'}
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
    if (LAttr is GET) or (LAttr is POST) then
    begin
      if LAttr is GET then
        AHttpMethod := sHTTPMethodGet
      else if LAttr is POST then
        AHttpMethod := sHTTPMethodPost;
      AHttpPath := AHttpPath + TNamedAttribute(LAttr).Name;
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
{$MESSAGE WARN 'TO DO: HTTPBridge.Generic'}
    end
    else if AMethod.ReturnType.TypeKind = tkString then
    begin
      Result := TValue.From(AContentStream.DataString);
    end
    else
      raise Exception.Create('Result type must be record type');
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
  FBridge.URL := aBaseURL;
  Result := Self;
end;

function TBuilderImplementation<T>.GET: T;
begin
  Result := FObj;
end;

function TBuilderImplementation<T>.SetInterceptor(Value: IHTTPBridgeInterceptor)
  : IBuilder<T>;
begin
  FBridge.FInterceptor := Value;
  Result := Self;
end;

{ TNamedValueAttribute }

constructor TNamedValueAttribute.Create(const aName, AValue: String);
begin
  FName := aName;
  FValue := AValue;
end;

end.
