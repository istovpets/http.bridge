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
    procedure D(const AMessage: String);
  protected
    function IInterface.QueryInterface = QueryInterface;
    function QueryInterface(const IID: TGUID; out obj): HRESULT; stdcall;
    procedure Generic(AMethod: TRttiMethod; const AArgs: TArray<TValue>;
      out AResult: TValue);
    function InternalQI(const IID: TGUID; out obj): HRESULT; stdcall;
  protected
    constructor Create(AValue: PTypeInfo);
    class function InternalBuild<T>(out ABridge: HTTPBridge): T;
  public
    destructor Destroy; override;
    class function Build<T>: IBuilder<T>;
  end;

  EHTTPBridgeException = class(Exception);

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
  LAttr: TCustomAttribute;
  LParam: TRttiParameter;
  LHttpPath, LHttpQuery, LHttpMethod: String;
  LHttpClient: TNetHTTPClient;
  LIndex: Integer;
  LArgName, LArgValue, LUrl: String;
  LValue: TValue;
  LInStream, LOutStream: TStringStream;
  LStream: TStream;
  LResponse: IHTTPResponse;
  LPResult: Pointer;
  LResultSize: Int64;
begin
  D('Invoke [' + AMethod.Name + ']');

  LHttpPath := URL;
  LHttpQuery := '';
  LHttpMethod := '';
  LInStream := nil;
  LOutStream := nil;
  LHttpClient := TNetHTTPClient.Create(nil);
  try
    for LAttr in AMethod.GetAttributes do
    begin
      if LAttr is GET then
      begin
        LHttpMethod := sHTTPMethodGet;
        LHttpPath := LHttpPath + GET(LAttr).Name;
      end;
      if LAttr is POST then
      begin
        LHttpMethod := sHTTPMethodPost;
        LHttpPath := LHttpPath + POST(LAttr).Name;
      end;
    end;

    LIndex := 1;
    for LParam in AMethod.GetParameters do
    begin
      for LAttr in LParam.GetAttributes do
      begin
        if LAttr is HEADER then
        begin
          LArgName := HEADER(LAttr).FName;
          LArgValue := AArgs[LIndex].ToString;
          LHttpClient.CustomHeaders[LArgName] := LArgValue;
          D('add header: ' + LArgName + '=' + LArgValue);
        end;

        if LAttr is QUERY then
        begin
          LArgName := QUERY(LAttr).FName;
          LArgValue := AArgs[LIndex].ToString;
          if not LHttpQuery.IsEmpty then
            LHttpQuery := LHttpQuery + '&';
          LHttpQuery := LHttpQuery + LArgName + '=' + TNetEncoding.URL.Encode
            (LArgValue);
          D('add query: ' + LArgName + '=' + LArgValue);
        end;

        if LAttr is PATH then
        begin
          LArgName := PATH(LAttr).FName;
          LArgValue := AArgs[LIndex].ToString;

          LHttpPath := LHttpPath.Replace(LArgName, LArgValue,
            [rfReplaceAll, rfIgnoreCase]);
          D('Path changed: ' + LArgName + ' to ' + LArgValue);
        end;

        if LAttr is BODY then
        begin
          LValue := AArgs[LIndex];
          if LValue.IsType<String> then
          begin
            LInStream := TStringStream.Create(LValue.AsString, TEncoding.UTF8);
          end
          else if LValue.IsType<TStringStream> then
          begin
            LInStream := TStringStream.Create;
            LStream := LValue.AsType<TStream>;
            LStream.Position := 0;
            LInStream.CopyFrom(LStream, LStream.Size);
          end
          else
            raise EHTTPBridgeException.Create('Unsupported body type');
        end;
      end;

      Inc(LIndex);
    end;

    LUrl := LHttpPath;
    if not LHttpQuery.IsEmpty then
      LUrl := LUrl + '?' + LHttpQuery;

    LOutStream := TStringStream.Create('', TEncoding.UTF8);
    LResponse := LHttpClient.Execute(LHttpMethod, LUrl, LInStream, LOutStream);

    if LResponse.StatusCode <> 200 then
      raise EHTTPBridgeException.Create(LResponse.StatusCode.ToString + ' - ' +
        LResponse.StatusText);

    if Assigned(AMethod.ReturnType) then
      if AMethod.ReturnType.TypeKind = tkRecord then
      begin
        LResultSize := AMethod.ReturnType.Handle.TypeData.RecSize;
        GetMem(LPResult, LResultSize);
        try
          FillChar(LPResult^, LResultSize, 0);

          TJsonConverter.JsonToRecord(LPResult, AMethod.ReturnType,
            LOutStream.DataString);
          TValue.MakeWithoutCopy(LPResult, AMethod.ReturnType.Handle, AResult);
        finally
          FreeMem(LPResult, LResultSize);
        end;
      end
      else
        raise Exception.Create('Result type must be record type');

  finally
    FreeAndNil(LHttpClient);
    FreeAndNil(LInStream);
    FreeAndNil(LOutStream);
  end;

end;

function HTTPBridge.InternalQI(const IID: TGUID; out obj): HRESULT;
begin
  Result := THTTPBridgeVirtualInterface(Pointer(FInterface))
    .QueryInterface(IID, obj);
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
