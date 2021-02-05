unit http.bridge;

interface

uses SysUtils,
  Classes,
  System.Rtti,
  System.TypInfo,
  System.Net.HttpClientComponent,
  System.Net.HttpClient,
  System.Net.URLClient,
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
    constructor Create(const aName, aValue: String);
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
    obj: T;
    bridge: HTTPBridge;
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
      Fbridge: HTTPBridge;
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
    Finterceptor: IHTTPBridgeInterceptor;
    URL: String;
    // Postfix: String;
    procedure D(const mess: String);
  protected
    function IInterface.QueryInterface = QueryInterface;
    function QueryInterface(const IID: TGUID; out obj): HRESULT; stdcall;
    procedure Generic(Method: TRttiMethod; const Args: TArray<TValue>;
      out Result: TValue);
    function InternalQI(const IID: TGUID; out obj): HRESULT; stdcall;

    constructor Create(aValue: PTypeInfo);
    class function InternalBuild<T>(out bridge: HTTPBridge): T;

  public
    destructor Destroy; override;
    class function Build<T>: IBuilder<T>;
    procedure test;

    procedure test1;
    procedure test2;
    procedure test3;
    procedure test_log_attribute(att: TCustomAttribute);
  end;

  EHTTPBridgeException = class(Exception)

  end;

implementation

{ TNamedAttribute }

constructor TNamedAttribute.Create(const aName: String);
begin
  FName := aName;
end;

{ HTTPBridge }

class function HTTPBridge.InternalBuild<T>(out bridge: HTTPBridge): T;
var
  Vl, Vl2: TValue;
  It: IInterface;
begin
  Vl := TValue.From(Result);
  if Vl.TypeInfo.Kind = TTypeKind.tkInterface then
  begin
    bridge := HTTPBridge.Create(Vl.TypeInfo);
    It := (bridge) as IInterface;
    It.QueryInterface(Vl.TypeData.Guid, Result);
  end
  else
    raise EHTTPBridgeException.Create('Invalid type for RIO : ' + Vl.ToString);;
end;

constructor HTTPBridge.Create(aValue: PTypeInfo);
begin
  Inherited Create;
  FTypeInfo := aValue;
  Pointer(FInterface) := THTTPBridgeVirtualInterface.Create(Self, FTypeInfo);
  THTTPBridgeVirtualInterface(Pointer(FInterface)).OnInvoke := Generic;
end;

procedure HTTPBridge.D(const mess: String);
begin
  if Assigned(Finterceptor) then
    Finterceptor.D(mess);
end;

destructor HTTPBridge.Destroy;
begin
  THTTPBridgeVirtualInterface(Pointer(FInterface)).Free;
  Pointer(FInterface) := nil;
  inherited;
end;

procedure HTTPBridge.Generic(Method: TRttiMethod; const Args: TArray<TValue>;
  out Result: TValue);
var
  a: TCustomAttribute;
  Param: TRttiParameter;
  HTTPPath, HTTPQuery, HTTPMethod: String;
  HttpClient: TNetHTTPClient;
  Index: Integer;
  sName, sValue, sURL: String;
  Vl: TValue;
  InputStream, OutputStream: TStringStream;
  Stream: TStream;
  Response: IHTTPResponse;
  PResult: Pointer;
  ResultSize: Int64;
begin

  D('invoke [' + Method.Name + ']');

  HTTPPath := URL;
  HTTPQuery := '';
  HTTPMethod := '';
  InputStream := nil;
  HttpClient := TNetHTTPClient.Create(nil);
  try
    for a in Method.GetAttributes do
    begin
      if a is GET then
      begin
        HTTPMethod := sHTTPMethodGet;
        HTTPPath := HTTPPath + GET(a).Name;
      end;
      if a is POST then
      begin
        HTTPMethod := sHTTPMethodPost;
        HTTPPath := HTTPPath + POST(a).Name;
      end;
    end;

    Index := 1;
    for Param in Method.GetParameters do
    begin
      for a in Param.GetAttributes do
      begin

        if a is HEADER then
        begin
          sName := HEADER(a).FName;
          sValue := Args[Index].ToString;
          HttpClient.CustomHeaders[sName] := sValue;
          D('add header: ' + sName + '=' + sValue);
        end;

        if a is QUERY then
        begin
          sName := QUERY(a).FName;
          sValue := Args[Index].ToString;
          if not HTTPQuery.IsEmpty then
            HTTPQuery := HTTPQuery + '&';
          HTTPQuery := HTTPQuery + sName + '=' + sValue;
          D('add query: ' + sName + '=' + sValue);
        end;

        if a is PATH then
        begin
          sName := PATH(a).FName;
          sValue := Args[Index].ToString;

          HTTPPath := HTTPPath.Replace(sName, sValue,
            [rfReplaceAll, rfIgnoreCase]);
          D('path change: ' + sName + ' to ' + sValue);
        end;

        if a is BODY then
        begin
          Vl := Args[Index];
          if Vl.IsType<String> then
          begin
            InputStream := TStringStream.Create(Vl.AsString, TEncoding.UTF8);
          end
          else if Vl.IsType<TStringStream> then
          begin
            InputStream := TStringStream.Create;
            Stream := Vl.AsType<TStream>;
            Stream.Position := 0;
            InputStream.CopyFrom(Stream, Stream.Size);
          end
          else
            raise EHTTPBridgeException.Create('Unsupported body type');

        end;

      end;

      Inc(Index);
    end;

    sURL := HTTPPath;
    if not HTTPQuery.IsEmpty then
      sURL := sURL + '?' + HTTPQuery;

    OutputStream := TStringStream.Create('', TEncoding.UTF8);
    Response := HttpClient.Execute(HTTPMethod, sURL, InputStream, OutputStream);

    if Response.StatusCode <> 200 then
      raise EHTTPBridgeException.Create(Response.StatusCode.ToString + ' - ' +
        Response.StatusText);

    if Assigned(Method.ReturnType) then
      if Method.ReturnType.TypeKind = tkRecord then
      begin
        ResultSize := Method.ReturnType.Handle.TypeData.RecSize;
        GetMem(PResult, ResultSize);
        try
          FillChar(PResult^, ResultSize, 0);

          TJsonConverter.JsonToRecord(PResult, Method.ReturnType,
            OutputStream.DataString);
          TValue.MakeWithoutCopy(PResult, Method.ReturnType.Handle, Result);
        finally
          FreeMem(PResult, ResultSize);
        end;
      end
      else
        raise Exception.Create('Result type must be record type');

  finally
    if Assigned(InputStream) then
      FreeAndNil(InputStream);
    FreeAndNil(HttpClient);
    FreeAndNil(OutputStream);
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

procedure HTTPBridge.test;
begin
  test1;
end;

procedure HTTPBridge.test1;
var
  LContext: TRttiContext;
  LType: TRttiType;
  LAttr: TCustomAttribute;
  lMethod: TRttiMethod;
  lParam: TRttiParameter;
begin
  try
    LContext := TRttiContext.Create;

    LType := LContext.GetType(FTypeInfo);

    D('interface ' + LType.Name);
    for LAttr in LType.GetAttributes do
    begin
      test_log_attribute(LAttr);
    end;

    D('');

    for lMethod in LType.GetMethods do
    begin
      D('method: ' + lMethod.Name);
      for LAttr in lMethod.GetAttributes do
        test_log_attribute(LAttr);

      for lParam in lMethod.GetParameters do
      begin
        D('param: ' + lParam.Name);
        for LAttr in lMethod.GetAttributes do
          test_log_attribute(LAttr);
      end;

    end;
  finally
    LContext.Free;
  end;
end;

procedure HTTPBridge.test2;
begin

end;

procedure HTTPBridge.test3;
begin

end;

procedure HTTPBridge.test_log_attribute(att: TCustomAttribute);
begin
  if att is TNamedAttribute then
    D('attr: ' + att.ClassName + ' Value: ' + TNamedAttribute(att).Name)
  else if att is TNamedValueAttribute then
    D('attr: ' + att.ClassName + ' Value: ' + TNamedValueAttribute(att).Name +
      ' = ' + TNamedValueAttribute(att).FValue)
  else
    D('attr: ' + att.ClassName);
end;

{ HTTPBridge.THTTPBridgeVirtualInterface }

constructor HTTPBridge.THTTPBridgeVirtualInterface.Create(ABridge: HTTPBridge;
  AInterface: Pointer);
begin
  inherited Create(AInterface);
  Fbridge := ABridge;
end;

function HTTPBridge.THTTPBridgeVirtualInterface.QueryInterface(const IID: TGUID;
  out obj): HRESULT;
begin
  Result := inherited;
  if Result <> 0 then
    Result := Fbridge.InternalQI(IID, obj);
end;

function HTTPBridge.THTTPBridgeVirtualInterface._AddRef: Integer;
begin
  Result := Fbridge._AddRef;
end;

function HTTPBridge.THTTPBridgeVirtualInterface._Release: Integer;
begin
  Result := Fbridge._Release;
end;

{ TBuilderImplementation<T> }

procedure TBuilderImplementation<T>.AfterConstruction;
begin
  inherited;
  obj := HTTPBridge.InternalBuild<T>(bridge);
end;

function TBuilderImplementation<T>.BaseURL(const aBaseURL: String): IBuilder<T>;
begin
  bridge.URL := aBaseURL;
  Result := Self;
end;

function TBuilderImplementation<T>.GET: T;
begin
  Result := obj;
end;

function TBuilderImplementation<T>.SetInterceptor(Value: IHTTPBridgeInterceptor)
  : IBuilder<T>;
begin
  bridge.Finterceptor := Value;
  Result := Self;
end;

{ TNamedValueAttribute }

constructor TNamedValueAttribute.Create(const aName, aValue: String);
begin
  FName := aName;
  FValue := aValue;
end;

end.
