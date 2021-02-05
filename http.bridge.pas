unit http.bridge;

interface

uses  SysUtils,
      Classes,
      System.Rtti,
      System.TypInfo,
      System.Net.HttpClientComponent,
      System.Net.HttpClient,
      http.bridge.attributes,
      System.Net.URLClient;

const

  IID_CanBeRemoteInterface  = '{AE0ECD25-3E67-4767-9A9B-BB6D9585AA0A}';
const
  str_HTTP_Proto = 'http';
  str_HTTPS_Proto = 'https';
  str_TCP_Proto = 'TCP';
  sec = 1000;
  int_DefaultExecuteTimeout = 5*60*sec;
  int_DefaultConnectTimeout = 10*sec;

type

  IHTTPBridgeInterceptor = interface
    procedure D(message : String);
  end;


  IHTTPBridge = Interface(IInvokable)
    [IID_CanBeRemoteInterface]
  end;

  IBuilder<T> = interface
    function BaseURL(const aBaseURL : String) : IBuilder<T>;
    function SetInterceptor(Value : IHTTPBridgeInterceptor) : IBuilder<T>;
    function SetPathValue(const aName, aValue : String) : IBuilder<T>;
    function Get : T;
  end;

  HTTPBridge = class;
  TBuilderImplementation<T> = class(TInterfacedObject, IBuilder<T>)
  private
    obj : T;
    Bridge : HTTPBridge;
    function BaseURL(const aBaseURL : String) : IBuilder<T>;
    function SetInterceptor(Value : IHTTPBridgeInterceptor) : IBuilder<T>;
    function SetPathValue(const aName, aValue : String) : IBuilder<T>;
    function Get : T;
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
      function QueryInterface(const IID: TGUID; out Obj): HRESULT; override; stdcall;
    end;
  private
    FInterface: IInterface;
    FTypeInfo : PTypeInfo;
    [WEAK]
    Finterceptor : IHTTPBridgeInterceptor;
    URL : String;
//    Postfix : String;
    PathValues : TStringList;
    procedure D(const mess : String);
  protected
    function IInterface.QueryInterface = QueryInterface;
    function QueryInterface(const IID: TGUID; out Obj): HRESULT; stdcall;
    procedure Generic(Method: TRttiMethod;
      const Args: TArray<TValue>; out Result: TValue);
    function InternalQI(const IID: TGUID; out Obj): HResult; stdcall;

    constructor Create(aValue : PTypeInfo);
    class function InternalBuild<T>(out Bridge : HTTPBridge): T;

  public
    destructor Destroy; override;
    class function Build<T> : IBuilder<T>;
    procedure test;

    procedure test1;
    procedure test2;
    procedure test3;
    procedure test_log_attribute(att : TCustomAttribute);
  end;

  EHTTPBridgeException = class(Exception)

  end;

implementation

{ HTTPBridge }

class function HTTPBridge.InternalBuild<T>(out Bridge : HTTPBridge): T;
var
  Vl, Vl2 : TValue;
  It : IInterface;
begin
  Vl := TValue.From(Result);
  if VL.TypeInfo.Kind = TTypeKind.tkInterface then
  begin
    Bridge := HTTPBridge.Create(Vl.TypeInfo);
    it :=  (Bridge) as IInterface;
    IT.QueryInterface(VL.TypeData.Guid, Result);
  end else
    raise EHTTPBridgeException.Create('Invalid type for RIO : '+Vl.ToString); ;
end;

constructor HTTPBridge.Create(aValue: PTypeInfo);
begin
  Inherited Create;
  FTypeInfo := aValue;
  Pointer(FInterface) := THTTPBridgeVirtualInterface.Create(Self, FTypeInfo);
  THTTPBridgeVirtualInterface(Pointer(FInterface)).OnInvoke := Generic;
  PathValues := TStringList.Create;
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
  FreeAndNil(PathValues);
  inherited;
end;

procedure HTTPBridge.Generic(Method: TRttiMethod; const Args: TArray<TValue>;
  out Result: TValue);
var
  a: TCustomAttribute;
  Param : TRttiParameter;
  HTTPPath, HTTPQuery, HTTPMethod : String;
  HTTPClient : TNetHTTPClient;
  Index : Integer;
  sName, sValue, sURL : String;
  vl : TValue;
  InputStream, OutputStream : TStringStream;
  Stream : TStream;
  Response : IHTTPResponse;
begin

  D('invoke ['+Method.Name+']');

  HTTPPath := URL;
  HTTPQuery := '';
  HTTPMethod := '';
  InputStream := nil;
  HTTPClient := TNetHTTPClient.Create(nil);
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
          sName := HEADER(a).Name;
          sValue := Args[Index].ToString;
          HTTPClient.CustomHeaders[sName] := sValue;
          D('add header: '+sName+'='+sValue);
        end;

        if a is QUERY then
        begin
          sName := QUERY(a).Name;
          sValue := Args[Index].ToString;
          if not HTTPQuery.IsEmpty then
             HTTPQuery := HTTPQuery+'&';
          HTTPQuery := HTTPQuery + sName+'='+sValue;   
          D('add query: '+sName+'='+sValue);
        end;
        
        if a is PATH then
        begin
          sName := PATH(a).Name;
          sValue := Args[Index].ToString;

          HTTPPath := HTTPPath.Replace(sName, sValue, [rfReplaceAll, rfIgnoreCase]);
          D('path change: '+sName+' to '+sValue);
        end;

        if a is BODY then
        begin
          vl := Args[Index];
          if vl.IsType<String> then
          begin
            InputStream := TStringStream.Create(vl.AsString, TEncoding.UTF8);
          end else
            if vl.IsType<TStringStream> then
            begin
              InputStream := TStringStream.Create;
              Stream := vl.AsType<TStream>;
              Stream.Position :=0;
              InputStream.CopyFrom(Stream, Stream.Size);
            end else
              raise EHTTPBridgeException.Create('Unsupported body type');
          
        end;
      
      end;

      Inc(Index);
    end;

    sUrl := HTTPPath;
    if not HTTPQuery.IsEmpty then
      sURL := sURL +'?'+HTTPQuery;


    OutputStream := TStringStream.Create('', TEncoding.UTF8);  
    Response := HTTPClient.Execute(HTTPMethod, sURL, InputStream, OutputStream);  

    if Response.StatusCode<>200 then
      raise EHTTPBridgeException.Create(Response.StatusCode.ToString+' - '+Response.StatusText);
    
    Result := TValue.From<TStringStream>(OutputStream);
    
  finally
    if Assigned(InputStream) then
      FreeAndNil(InputStream);
    FreeAndNil(HTTPClient)
  end;
  
end;

function HTTPBridge.InternalQI(const IID: TGUID; out Obj): HResult;
begin
  Result := THTTPBridgeVirtualInterface(Pointer(FInterface)).QueryInterface(IID, Obj);
end;

class function HTTPBridge.Build<T>: IBuilder<T>;
begin
  Result := TBuilderImplementation<T>.Create;
end;

function HTTPBridge.QueryInterface(const IID: TGUID; out Obj): HRESULT;
begin
  Result := InternalQI(IID, Obj);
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
  lParam : TRttiParameter;
begin
  try
    LContext := TRttiContext.Create;

    LType := LContext.GetType(FTypeInfo);

    D('interface '+LType.Name);
    for LAttr in LType.GetAttributes do
    begin
      test_log_attribute(LAttr);
    end;

    D('');

    for lMethod in LType.GetMethods do
    begin
      D('method: '+lMethod.Name);
      for LAttr in lMethod.GetAttributes do
        test_log_attribute(LAttr);

     for lParam in lMethod.GetParameters do
     begin
       D('param: '+lParam.Name);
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
    D('attr: '+att.ClassName + ' Value: '+ TNamedAttribute(att).Name) else
    if att is TNamedValueAttribute then
      D('attr: '+att.ClassName + ' Value: '+ TNamedValueAttribute(att).Name+' = '+TNamedValueAttribute(att).Value) else
      D('attr: '+att.ClassName);
end;

{ HTTPBridge.THTTPBridgeVirtualInterface }

constructor HTTPBridge.THTTPBridgeVirtualInterface.Create(ABridge: HTTPBridge;
  AInterface: Pointer);
begin
  inherited Create(AInterface);
  Fbridge := ABridge;
end;

function HTTPBridge.THTTPBridgeVirtualInterface.QueryInterface(const IID: TGUID;
  out Obj): HRESULT;
begin
  Result := inherited;
  if Result <> 0 then
    Result := Fbridge.InternalQI(IID, Obj);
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
  obj := HTTPBridge.InternalBuild<T>(Bridge);
end;

function TBuilderImplementation<T>.BaseURL(const aBaseURL: String): IBuilder<T>;
begin
  Bridge.URL := aBaseURL;
  Result := Self;
end;

function TBuilderImplementation<T>.Get: T;
begin
  Result := obj;
  Obj := Default(T);
end;

function TBuilderImplementation<T>.SetInterceptor(
  Value: IHTTPBridgeInterceptor): IBuilder<T>;
begin
  Bridge.Finterceptor := Value;
  Result := Self;
end;


function TBuilderImplementation<T>.SetPathValue(const aName,
  aValue: String): IBuilder<T>;
begin
  Bridge.PathValues.Values[aName] := aValue;
end;

end.
