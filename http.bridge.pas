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
  System.Generics.Collections,
  System.JSON;

const
  IID_CanBeRemoteInterface = '{AE0ECD25-3E67-4767-9A9B-BB6D9585AA0A}';

type


  EMPTY = class
  public
    const &String = 'Null';
    const &Integer = 999999999;
    const &Float = 999999999.99;
  protected
    class function ValueIsEmpty(const Value : TValue) : System.Boolean;
  end;

  TValueAttribute = class(TCustomAttribute)
  private
    FValue: String;
  public
    constructor Create(const AValue: String);
  public
    property Value: String read FValue;
  end;

  BODY = class(TCustomAttribute);
  HEADER = class(TValueAttribute);
  HEADERS = class(TValueAttribute);
  QUERY = class(TValueAttribute);
  PATH = class(TValueAttribute);


  TMethodAttribute = class(TValueAttribute);
  POST = class(TMethodAttribute);
  PUT = class(TMethodAttribute);
  GET = class(TMethodAttribute);
  DELETE = class(TMethodAttribute);

  IHTTPBridgeInterceptor = interface
    procedure DebugLog(const message: String);
    procedure BeforeExecute(const ARequestMethod, AURIStr: string; const ASourceStream, AContentStream: TStringStream;
      var AHeaders: TNetHeaders);
    procedure AfterExecute(AResponse: IHTTPResponse; const AContentStream: TStringStream);
  end;

  THTTPBridgeInterceptorBeforeExecuteProc = reference to procedure (const ARequestMethod, AURIStr: string; const ASourceStream, AContentStream: TStream;
  var AHeaders: TNetHeaders);

  THTTPBridgeInterceptorAfterExecuteProc = reference to procedure (const ARequestMethod, AURIStr: string; AResponse: IHTTPResponse; const AContentStream: TStringStream);

  THTTPBridgeInterceptorDebugLogProc = reference to procedure (const message: String);

  THTTPBridgeInterceptorBeforeExecuteMeth = procedure (const ARequestMethod, AURIStr: string; const ASourceStream, AContentStream: TStream;
  var AHeaders: TNetHeaders) of object;

  THTTPBridgeInterceptorAfterExecuteMeth = procedure (const ARequestMethod, AURIStr: string; AResponse: IHTTPResponse; const AContentStream: TStringStream) of object;

  THTTPBridgeInterceptorDebugLogMeth = procedure (const message: String) of object;

  RHTTPBridgeInterceptor = record
    Interceptor1 : IHTTPBridgeInterceptor;
    Interceptor2 : THTTPBridgeInterceptorBeforeExecuteProc;
    Interceptor3 : THTTPBridgeInterceptorAfterExecuteProc;
    Interceptor4 : THTTPBridgeInterceptorDebugLogProc;
    Interceptor5 : THTTPBridgeInterceptorBeforeExecuteMeth;
    Interceptor6 : THTTPBridgeInterceptorAfterExecuteMeth;
    Interceptor7 : THTTPBridgeInterceptorDebugLogMeth;
    procedure Clear;
      constructor New(Interceptor1 : IHTTPBridgeInterceptor); overload;
      constructor New(Interceptor2 : THTTPBridgeInterceptorBeforeExecuteProc); overload;
      constructor New(Interceptor3 : THTTPBridgeInterceptorAfterExecuteProc); overload;
      constructor New(Interceptor4 : THTTPBridgeInterceptorDebugLogProc); overload;
      constructor New(Interceptor5 : THTTPBridgeInterceptorBeforeExecuteMeth); overload;
      constructor New(Interceptor6 : THTTPBridgeInterceptorAfterExecuteMeth); overload;
      constructor New(Interceptor7 : THTTPBridgeInterceptorDebugLogMeth); overload;
  end;


  THTTPBridgeListInterceptors = TList<RHTTPBridgeInterceptor>;


  IHTTPBridge = Interface(IInvokable)
    [IID_CanBeRemoteInterface]
  end;

  IConverterFactory = interface
    function Serialize(Value : TValue) : TStringStream;
    function DeSerialize(const Value : TStringStream; TypeInfo : PTypeInfo) : TValue;
  end;

  IBuilder<T> = interface
    function BaseURL(const aBaseURL: String): IBuilder<T>;
    function AddInterceptor(Value: IHTTPBridgeInterceptor): IBuilder<T>; overload;
    function AddInterceptor(Value: THTTPBridgeInterceptorBeforeExecuteProc): IBuilder<T>; overload;
    function AddInterceptor(Value: THTTPBridgeInterceptorAfterExecuteProc): IBuilder<T>; overload;
    function AddInterceptor(Value: THTTPBridgeInterceptorDebugLogProc): IBuilder<T>; overload;
    function AddInterceptor(Value: THTTPBridgeInterceptorAfterExecuteMeth): IBuilder<T>; overload;
    function AddHeader(const Value: String): IBuilder<T>; overload;
    function AddHeader(const Name, Value: String): IBuilder<T>; overload;
    function AddPath(const Pattern, Value: String): IBuilder<T>;
    function SetConverter(Value: IConverterFactory): IBuilder<T>; overload;
    function SetConverter(Value: IConverterFactory; TypeInfo : PTypeInfo): IBuilder<T>; overload;
    function UseSecurity(const aSecurity: THTTPSecureProtocols): IBuilder<T>;
    function Get: T;
  end;

  HTTPBridge = class;

  TBuilderImplementation<T> = class(TInterfacedObject, IBuilder<T>)
  private
    FObj: T;
    FBridge: HTTPBridge;
  private
    function BaseURL(const aBaseURL: String): IBuilder<T>;
    function AddInterceptor(Value: IHTTPBridgeInterceptor): IBuilder<T>; overload;
    function AddInterceptor(Value: THTTPBridgeInterceptorBeforeExecuteProc): IBuilder<T>; overload;
    function AddInterceptor(Value: THTTPBridgeInterceptorAfterExecuteProc): IBuilder<T>; overload;
    function AddInterceptor(Value: THTTPBridgeInterceptorDebugLogProc): IBuilder<T>; overload;
    function AddInterceptor(Value: THTTPBridgeInterceptorAfterExecuteMeth): IBuilder<T>; overload;
    function AddHeader(const Value: String): IBuilder<T>; overload;
    function AddHeader(const Name, Value: String): IBuilder<T>; overload;
    function AddPath(const Pattern, Value: String): IBuilder<T>;
    function SetConverter(Value: IConverterFactory): IBuilder<T>; overload;
    function SetConverter(Value: IConverterFactory; TypeInfo : PTypeInfo): IBuilder<T>; overload;
    function UseSecurity(const aSecurity: THTTPSecureProtocols): IBuilder<T>;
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
    ListInterceptors: THTTPBridgeListInterceptors;
    FConverter : IConverterFactory;
    FConverters : TDictionary<TTypeInfo, IConverterFactory>;
    FCommonHeaders : TNetHeaders;
    FCommonPaths : TStringList;
    FUrl: String;
    FSecurity: THTTPSecureProtocols;
  private
    procedure DebugLog(const AMessage: String);
    procedure BeforeExecute(const ARequestMethod, AURIStr: string; const ASourceStream, AContentStream: TStringStream;
      var AHeaders: TNetHeaders);
    procedure AfterExecute(const ARequestMethod, AURIStr: string; AResponse: IHTTPResponse; const AContentStream: TStringStream);


    procedure ParseMethodAttrs(AMethod: TRttiMethod;
      out AHttpMethod, AHttpPath: string; var AHeaders: TNetHeaders);
    procedure ParseArgsAttrs(AMethod: TRttiMethod; const AArgs: TArray<TValue>;
      var AHeaders: TNetHeaders; var AHttpQuery, AHttpPath: string;
      var ASourceStream: TStringStream);

    function ConvertResult(ReturnType: TRttiType;
      AContentStream: TStringStream): TValue;
    function ConvertBody(AMethod: TRttiMethod; const AArg : TValue) : TStringStream;

  protected
    function IInterface.QueryInterface = QueryInterface;
    function QueryInterface(const IID: TGUID; out obj): HRESULT; stdcall;
    function InternalQI(const IID: TGUID; out obj): HRESULT; stdcall;
    procedure InvokeMethod(AMethod: TRttiMethod; const AArgs: TArray<TValue>;
      out AResult: TValue);
    procedure InvokeMethodDirect(AMethod: TRttiMethod; const AArgs: TArray<TValue>;
      out AResult: TValue; ResultType : TRttiType);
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

procedure SetCustomHeaderValue(var AHeaders: TNetHeaders;
  const AName, Value: string);

implementation

{$IFDEF RX}
uses http.bridge.rx;
{$ENDIF}

function CorrectPath(const APath: string): string;
begin
  Result := APath;
  if (not APath.IsEmpty) and (not APath.StartsWith('/')) then
    Result := '/' + Result;
end;

procedure SetCustomHeaderValue(var AHeaders: TNetHeaders;
  const AName, Value: string);
var
  I, Max: Integer;
begin
  I := 0;
  Max := Length(AHeaders);
  while I < Max do
  begin
    if string.CompareText(AHeaders[I].Name, AName) = 0 then
      Break;
    Inc(I);
  end;
  if I = Max then
  begin
    SetLength(AHeaders, Max + 1);
    AHeaders[I].Name := AName;
  end;
  AHeaders[I].Value := Value;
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
  ListInterceptors := THTTPBridgeListInterceptors.Create;
  FCommonHeaders := [];
  FConverter := nil;
  FCommonPaths := TStringList.Create;
  FConverters := TDictionary<TTypeInfo, IConverterFactory>.Create;
  FSecurity := [];
end;

procedure HTTPBridge.DebugLog(const AMessage: String);
var
  Interceptor: RHTTPBridgeInterceptor;
begin
  for Interceptor in ListInterceptors do
  begin
    if Assigned(Interceptor.Interceptor1) then
       Interceptor.Interceptor1.DebugLog(AMessage);
    if Assigned(Interceptor.Interceptor4) then
       Interceptor.Interceptor4(AMessage);
    if Assigned(Interceptor.Interceptor7) then
       Interceptor.Interceptor7(AMessage);
  end;
end;

destructor HTTPBridge.Destroy;
begin
  THTTPBridgeVirtualInterface(Pointer(FInterface)).Free;
  Pointer(FInterface) := nil;
  FreeAndNil(ListInterceptors);
  FreeAndNil(FCommonPaths);
  FConverter := nil;
  FConverters.Clear;
  FreeAndNil(FConverters);
  inherited;
end;

procedure HTTPBridge.InvokeMethod(AMethod: TRttiMethod; const AArgs: TArray<TValue>;
  out AResult: TValue);
{$IFDEF RX}
var
  ps : TObservable;
{$ENDIF}
begin
{$IFDEF RX}
  ps := nil;
  if AMethod.ReturnType<>nil then
  begin
    ps := Observable.Single(AMethod.ReturnType,
      procedure (const Emmiter : IEmmiter<TValue>)
      var
        Res : TValue;
      begin
        try
          InvokeMethodDirect(AMethod, AArgs, Res, (ps as IObservableInfo).GetSubItemType);
          Emmiter.OnNext(Res);
          Emmiter.OnComplete;
        except on E : Exception do
          Emmiter.OnError(E);
        end;
      end);
  end;

  if Assigned(ps) then
  begin
     TValue.Make(@ps, AMethod.ReturnType.Handle, AResult);
  end else
  begin
    InvokeMethodDirect(AMethod, AArgs, AResult, nil);
  end;
{$ELSE}
  InvokeMethodDirect(AMethod, AArgs, AResult, nil);
{$ENDIF}
end;


procedure HTTPBridge.InvokeMethodDirect(AMethod: TRttiMethod; const AArgs: TArray<TValue>;
  out AResult: TValue; ResultType : TRttiType);
var
  LHttpPath, LHttpQuery, LHttpMethod: String;
  LHttpClient: TNetHTTPClient;
  LUrl: String;
  LSourceStream, LContentStream: TStringStream;
  LResponse: IHTTPResponse;
  LHttpHeaders: TArray<TNetHeader>;
  I : Integer;
begin

  DebugLog('Invoke [' + AMethod.Name + ']');

  LSourceStream := nil;
  LContentStream := nil;

  LHttpClient := TNetHTTPClient.Create(nil);
  LHttpClient.SecureProtocols := FSecurity;
  try
    LHttpHeaders := FCommonHeaders;
    ParseMethodAttrs(AMethod, LHttpMethod, LHttpPath, LHttpHeaders);
    ParseArgsAttrs(AMethod, AArgs, LHttpHeaders, LHttpQuery, LHttpPath,
      LSourceStream);

    for I := 0 to FCommonPaths.Count-1 do
    begin
        LHttpPath := LHttpPath.Replace('{' + FCommonPaths.Names[I] + '}',
          FCommonPaths.ValueFromIndex[I], [rfReplaceAll, rfIgnoreCase]);
    end;


    LUrl := FUrl + CorrectPath(LHttpPath);
    if not LHttpQuery.IsEmpty then
      LUrl := LUrl + '?' + LHttpQuery;

    LContentStream := TStringStream.Create('', TEncoding.UTF8);

    BeforeExecute(LHttpMethod, LUrl, LSourceStream,
      LContentStream, LHttpHeaders);
    LResponse := LHttpClient.Execute(LHttpMethod, LUrl, LSourceStream,
      LContentStream, LHttpHeaders);
//    if LUrl.Contains('/user/assortment') then sleep(5000);
    AfterExecute(LHttpMethod, LUrl, LResponse, LContentStream);

    if not Assigned(ResultType) then
      ResultType := AMethod.ReturnType;
    AResult := ConvertResult(ResultType, LContentStream);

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
begin

  AHttpQuery := '';
  LParams := AMethod.GetParameters;

  for I := 0 to Length(LParams) - 1 do
  begin
    for LAttr in LParams[I].GetAttributes do
    begin
      LAttrValue := TValueAttribute(LAttr).Value;

      if LAttr is HEADER then
      begin
        S := AArgs[I + 1].ToString;
        if S.IsEmpty then
          raise Exception.CreateFmt('Header "%s" value is empty', [LAttrValue]);
        SetLength(AHeaders, Length(AHeaders) + 1);
        AHeaders[High(AHeaders)].Name := LAttrValue;
        AHeaders[High(AHeaders)].Value := S;
      end
      else if LAttr is QUERY then
      begin

        if EMPTY.ValueIsEmpty(AArgs[I + 1]) then
          Continue;


        if not AHttpQuery.IsEmpty then
          AHttpQuery := AHttpQuery + '&';
        AHttpQuery := AHttpQuery + LAttrValue + '=' + TNetEncoding.Url.Encode
          (AArgs[I + 1].ToString);
      end
      else if LAttr is PATH then
      begin
        AHttpPath := AHttpPath.Replace('{' + LAttrValue + '}',
          AArgs[I + 1].ToString, [rfReplaceAll, rfIgnoreCase]);
      end
      else if LAttr is BODY then
      begin
        LValue := AArgs[I + 1];
        ASourceStream := ConvertBody(AMethod, LValue);
      end;
    end;
  end;
end;

procedure HTTPBridge.ParseMethodAttrs(AMethod: TRttiMethod;
  out AHttpMethod, AHttpPath: string; var AHeaders: TNetHeaders);
var
  LAttr: TCustomAttribute;
  HeaderName, HeaderValue : String;
  Index : Integer;
begin
  AHttpMethod := '';
  AHttpPath := '';

  for LAttr in AMethod.GetAttributes do
  begin
    if (LAttr is GET) or (LAttr is POST) or (LAttr is PUT) or (LAttr is DELETE) then
    begin
      if LAttr is GET then
        AHttpMethod := sHTTPMethodGet
      else if LAttr is POST then
        AHttpMethod := sHTTPMethodPost
      else if LAttr is DELETE then
        AHttpMethod := sHTTPMethodDelete
      else if LAttr is PUT then
        AHttpMethod := sHTTPMethodPut
      else if LAttr is DELETE then
        AHttpMethod := sHTTPMethodDelete;
      AHttpPath := AHttpPath + TValueAttribute(LAttr).Value;
    end;
    if LAttr is HEADERS then
    begin
      HeaderName := HEADERS(LAttr).Value;
      Index :=  HeaderName.IndexOf(':');
      if Index>0 then
      begin
        HeaderValue := HeaderName.Substring(Index+1);
        HeaderName := HeaderName.Substring(0, Index);
        AHeaders := AHeaders + [TNetHeader.Create(HeaderName.Trim, HeaderValue.Trim)];
      end else
        raise EHTTPBridgeException.Create('Некорректный формат заголовка ['+HeaderName+']');
    end;
  end;
  if AHttpMethod.IsEmpty then
    raise EHTTPBridgeException.Create('HTTP метод не установлен');

end;

function HTTPBridge.ConvertBody(AMethod: TRttiMethod;
  const AArg: TValue): TStringStream;
var
  LStream : TStream;
  LJson : TJSONObject;
  conv : IConverterFactory;
begin
  if AArg.IsType<String> then
    Result := TStringStream.Create(AArg.AsString, TEncoding.UTF8)
  else if AArg.IsType<TStringStream> then
  begin
    Result := TStringStream.Create;
    LStream := AArg.AsType<TStream>;
    LStream.Position := 0;
    Result.CopyFrom(LStream, LStream.Size);
  end
  else if AArg.IsType<TJSONObject> then
  begin
    LJson := AArg.AsType<TJSONObject>;
    Result := TStringStream.Create(LJson.ToString, TEncoding.UTF8)
  end
  else
  begin
    conv := nil;
    if not FConverters.TryGetValue(AArg.TypeInfo^, conv) then
      conv := FConverter;
    if Assigned(conv) then
    begin
      Result := conv.Serialize(AArg);
    end else
      raise EHTTPBridgeException.Create('Не задан конвертер данных');
  end;
end;

function HTTPBridge.ConvertResult(ReturnType: TRttiType;
  AContentStream: TStringStream): TValue;
var
  St : TStringStream;
  bs : TBytesStream;
  conv : IConverterFactory;
begin
  if Assigned(ReturnType) then
  begin
    if ReturnType.TypeKind in [tkString, tkUString, tkLString] then
    begin
      Result := TValue.From(AContentStream.DataString);
    end else
    if (ReturnType.TypeKind=tkClass) and (ReturnType.Handle.Name='TStringStream') then
    begin
      st := TStringStream.Create(AContentStream.DataString, TEncoding.UTF8);
      Result := TValue.From<TStringStream>(St);
    end else begin
    if (ReturnType.TypeKind=tkClass) and (ReturnType.Handle.Name='TBytesStream') then
    begin
      bs := TBytesStream.Create();
      bs.LoadFromStream(AContentStream);
      Result := TValue.From<TBytesStream>(bs);
    end else begin
      conv := nil;
      if not FConverters.TryGetValue(ReturnType.Handle^, conv) then
      conv := FConverter;

      if Assigned(conv) then
      begin
        Result := conv.DeSerialize(AContentStream, ReturnType.Handle);
      end else
        raise EHTTPBridgeException.Create('Не задан конвертер данных');
    end;

    end;
  end;
end;

procedure HTTPBridge.AfterExecute(const ARequestMethod, AURIStr: string; AResponse: IHTTPResponse;
  const AContentStream: TStringStream);
var
  Interceptor: RHTTPBridgeInterceptor;
begin
  for Interceptor in ListInterceptors do
  begin
    if Assigned(Interceptor.Interceptor1) then
       Interceptor.Interceptor1.AfterExecute(AResponse, AContentStream);
    if Assigned(Interceptor.Interceptor3) then
       Interceptor.Interceptor3(ARequestMethod, AURIStr, AResponse, AContentStream);
    if Assigned(Interceptor.Interceptor6) then
       Interceptor.Interceptor6(ARequestMethod, AURIStr, AResponse, AContentStream);
  end;
end;

procedure HTTPBridge.BeforeExecute(const ARequestMethod, AURIStr: string;
  const ASourceStream, AContentStream: TStringStream;
  var AHeaders: TNetHeaders);
var
  Interceptor: RHTTPBridgeInterceptor;
begin
  for Interceptor in ListInterceptors do
  begin
    if Assigned(Interceptor.Interceptor1) then
       Interceptor.Interceptor1.BeforeExecute(ARequestMethod, AURIStr, ASourceStream, AContentStream, AHeaders);
    if Assigned(Interceptor.Interceptor2) then
       Interceptor.Interceptor2(ARequestMethod, AURIStr, ASourceStream, AContentStream, AHeaders);
    if Assigned(Interceptor.Interceptor5) then
       Interceptor.Interceptor5(ARequestMethod, AURIStr, ASourceStream, AContentStream, AHeaders);
  end;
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

function TBuilderImplementation<T>.AddInterceptor(
  Value: THTTPBridgeInterceptorBeforeExecuteProc): IBuilder<T>;
begin
  FBridge.ListInterceptors.Add(RHTTPBridgeInterceptor.New(Value));
  Result := Self;
end;

function TBuilderImplementation<T>.AddInterceptor(
  Value: THTTPBridgeInterceptorAfterExecuteProc): IBuilder<T>;
begin
  FBridge.ListInterceptors.Add(RHTTPBridgeInterceptor.New(Value));
  Result := Self;
end;

function TBuilderImplementation<T>.AddHeader(const Name,
  Value: String): IBuilder<T>;
begin
  SetCustomHeaderValue(FBridge.FCommonHeaders, Name, Value);
  Result := Self;
end;

function TBuilderImplementation<T>.AddHeader(const Value: String): IBuilder<T>;
var
  Index: Integer;
begin
  Index := Value.IndexOf(':');
  if Index <= 0 then
    raise EHTTPBridgeException.Create('Некорректный формат заголовка [' +
      Value + ']');
  SetCustomHeaderValue(FBridge.FCommonHeaders, Value.Substring(0, Index).Trim,
    Value.Substring(Index + 1).Trim);
  Result := Self;
end;

function TBuilderImplementation<T>.AddInterceptor
  (Value: THTTPBridgeInterceptorDebugLogProc): IBuilder<T>;
begin
  FBridge.ListInterceptors.Add(RHTTPBridgeInterceptor.New(Value));
  Result := Self;
end;

function TBuilderImplementation<T>.AddPath(const Pattern,
  Value: String): IBuilder<T>;
begin
  FBridge.FCommonPaths.Values[Pattern] := Value;
  Result := Self;
end;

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

function TBuilderImplementation<T>.SetConverter(Value: IConverterFactory;
  TypeInfo: PTypeInfo): IBuilder<T>;
begin
  FBridge.FConverters.AddOrSetValue(TypeInfo^, Value);
  Result := Self;
end;

function TBuilderImplementation<T>.UseSecurity(const aSecurity: THTTPSecureProtocols): IBuilder<T>;
begin
  FBridge.FSecurity := aSecurity;
  Result := self;
end;

function TBuilderImplementation<T>.SetConverter(
  Value: IConverterFactory): IBuilder<T>;
begin
  FBridge.FConverter := Value;
  Result := Self;
end;

function TBuilderImplementation<T>.AddInterceptor(Value: IHTTPBridgeInterceptor)
  : IBuilder<T>;
begin
  FBridge.ListInterceptors.Add(RHTTPBridgeInterceptor.New(Value));
  Result := Self;
end;

function TBuilderImplementation<T>.AddInterceptor(
  Value: THTTPBridgeInterceptorAfterExecuteMeth): IBuilder<T>;
begin
  FBridge.ListInterceptors.Add(RHTTPBridgeInterceptor.New(Value));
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

{ RHTTPBridgeInterceptor }

procedure RHTTPBridgeInterceptor.Clear;
begin
  Interceptor1 := nil;
  Interceptor2 := nil;
  Interceptor3 := nil;
  Interceptor4 := nil;
  Interceptor5 := nil;
  Interceptor6 := nil;
  Interceptor7 := nil;
end;

constructor RHTTPBridgeInterceptor.New(
  Interceptor6: THTTPBridgeInterceptorAfterExecuteMeth);
begin
  Clear;
  Self.Interceptor6 := Interceptor6;
end;

constructor RHTTPBridgeInterceptor.New(
  Interceptor4: THTTPBridgeInterceptorDebugLogProc);
begin
  Clear;
  Self.Interceptor4 := Interceptor4;
end;

constructor RHTTPBridgeInterceptor.New(Interceptor1: IHTTPBridgeInterceptor);
begin
  Clear;
  Self.Interceptor1 := Interceptor1;
end;

constructor RHTTPBridgeInterceptor.New(
  Interceptor2: THTTPBridgeInterceptorBeforeExecuteProc);
begin
  Clear;
  Self.Interceptor2 := Interceptor2;
end;

constructor RHTTPBridgeInterceptor.New(
  Interceptor3: THTTPBridgeInterceptorAfterExecuteProc);
begin
  Clear;
  Self.Interceptor3 := Interceptor3;
end;

constructor RHTTPBridgeInterceptor.New(
  Interceptor7: THTTPBridgeInterceptorDebugLogMeth);
begin
  Clear;
  Self.Interceptor7 := Interceptor7;
end;

constructor RHTTPBridgeInterceptor.New(
  Interceptor5: THTTPBridgeInterceptorBeforeExecuteMeth);
begin
  Clear;
  Self.Interceptor5 := Interceptor5;
end;

{ EMPTY }

class function EMPTY.ValueIsEmpty(const Value: TValue): System.Boolean;
begin
  case Value.Kind of
    tkInt64,
    tkInteger: Result := Value.AsOrdinal=&Integer;
    tkFloat: Result := Value.AsExtended=&Float;
    tkString,
    tkUString,
    tkLString,
    tkWString: Result := Value.AsString=&String;
    tkEnumeration: Result := False;

    else
      raise Exception.Create('Неизвестный тип параметра');
{    tkVariant: ;
    tkWChar: ;
    tkChar: ;
    tkArray: ;
    tkRecord: ;
    tkInterface: ;
    tkDynArray: ;
    tkClassRef: ;
    tkPointer: ;
    tkProcedure: ;
    tkMRecord: ;
    tkUnknown: ;
    tkSet: ;
    tkClass: ;
    tkMethod: ;}
  end;
end;

end.
