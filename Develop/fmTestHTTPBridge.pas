unit fmTestHTTPBridge;

interface

uses
  System.SysUtils, System.Types, System.UITypes, System.Classes,
  System.Variants, System.DateUtils,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Dialogs, http.bridge,
  FMX.Controls.Presentation, FMX.StdCtrls, FMX.Memo.Types, FMX.ScrollBox,
  FMX.Memo,  System.TypInfo,   System.Rtti, System.JSON, FMX.Ani,
  XSuperObject,    System.Hash, System.NetEncoding, BonusServerUnitTypes,
  System.Net.HttpClient,  System.Net.URLClient, rest.rio,

  //
  uJsonConverter, FMX.Objects, FMX.Layouts, http.bridge.rx, FMX.TabControl,
  BonusServerFrame;

type
  TOperation = record
    message: string;
  end;

  TSignInRequest = record
    login: string;
    password: String;
    session_id: String;
  end;

  TSignInResponse = record
    access_token: string;
    expires: UInt64;
    refresh_token: string;
  end;

  TOrganization = record
    id: string;
    name: string;
    email: string;
    phone: String;
    login: string;
    password: string;
  end;

  RVersion = record
    version : string;
    base_url : String;
    stable : Boolean;
  end;

  RVersions = TArray<RVersion>;


  IEcrCloud = Interface(IHTTPBridge)
    [Get('ping')]
    function Ping: TOperation;
    [Headers('Cache-Control: no-cache')]
    [Post('sign_in')]
    function SignIn([Body] ASignInRequest: TSignInRequest): TSignInResponse;
    [Get('{api_version}/organization')]
    function GetOrganization: TOrganization;
    [Get('versions')]
    function Versions: RVersions;
  end;

  //0b38bed8-3770-4181-bdb6-d9edf680038c.jpg
  IABSCloudRarus = interface(IHTTPBridge)
    [GET('api/hs/customer_display/background/{filename}')]
    function GetImage([PATH('filename')] FileName : String) : TObservable<TBytesStream>;
  end;


type
  TfrmTestHTTPBridge = class(TForm, IHTTPBridgeInterceptor, IConverterFactory)
    Memo1: TMemo;
    btnPing: TButton;
    btnSignIn: TButton;
    statStatus: TStatusBar;
    lblStatus: TLabel;
    btnGetOrganization: TButton;
    pnlButtons: TPanel;
    btGetImage: TButton;
    Layout1: TLayout;
    Image1: TImage;
    Timer1: TTimer;
    Button1: TButton;
    Rectangle1: TRectangle;
    Image2: TImage;
    FloatAnimation1: TFloatAnimation;
    TabControl1: TTabControl;
    TabItem1: TTabItem;
    TabItem2: TTabItem;
    Frame11: TFrame1;
    Layout2: TLayout;
    Button2: TButton;
    Button3: TButton;
    Button4: TButton;
    Button5: TButton;
    procedure btnPingClick(Sender: TObject);
    procedure btnSignInClick(Sender: TObject);
    procedure btnGetOrganizationClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure btGetImageClick(Sender: TObject);
    procedure Button1Click(Sender: TObject);
    procedure Frame11btBS_SignInClick(Sender: TObject);
    procedure Button2Click(Sender: TObject);
    procedure Button5Click(Sender: TObject);
    procedure Button4Click(Sender: TObject);
    procedure Button3Click(Sender: TObject);
  private
    FStartTime: Cardinal;
    FToken: string;
    OnlineKKTAPI : IEcrCloud;
//    Versions : RVersions;
    StableVersion : String;
    test : IRelay<Boolean>;

    Source1 : IRelay<String>;
    Source2 : IRelay<String>;
    Source3 : IRelay<String>;
    Source4 : IRelay<String>;

    CombineDouble : ICombine<String, String>;


    SourceIndex : Integer;
  private
    function GetApi: IEcrCloud;
    function GetABSApi: IABSCloudRarus;
    procedure Start;
    procedure Stop;
    procedure Init;
  private
    procedure DebugLog(const message: String);
    procedure BeforeExecute(const ARequestMethod, AURIStr: string; const ASourceStream, AContentStream: TStringStream;
      var AHeaders: TNetHeaders);
    procedure AfterExecute(LResponse: IHTTPResponse; const AContentStream: TStringStream);

    function Serialize(Value : TValue) : TStringStream;
    function DeSerialize(const Value : TStringStream; TypeInfo : PTypeInfo) : TValue;
    function CheckResponse(AResponse: TJSONObject): string;
  public
    { Public declarations }
    procedure GetImage;
    function CalcToken(out TimeStamp : string) : String;
    procedure StartLoading;
    procedure StopLoading;
  end;

var
  frmTestHTTPBridge: TfrmTestHTTPBridge;

implementation

uses BonusServerUnit;

function UnbraceGUID(const AValue: string): string;
begin
  Result := Trim(AValue);
  if Length(AValue) = 38 then
    Result := Copy(Result, 2, 36);
end;

{$R *.fmx}

procedure TfrmTestHTTPBridge.AfterExecute(LResponse: IHTTPResponse;
  const AContentStream: TStringStream);
begin
  Memo1.Lines.Add(AContentStream.DataString);
end;

procedure TfrmTestHTTPBridge.BeforeExecute(const ARequestMethod,
  AURIStr: string; const ASourceStream, AContentStream: TStringStream;
  var AHeaders: TNetHeaders);
begin
end;

procedure TfrmTestHTTPBridge.btGetImageClick(Sender: TObject);
var
  Item1, Item2 : RItem;
  Context : TRttiContext;
  rtType : TRttiType;
  Meths : TArray<TRttiMethod>;
  vl : TValue;
begin
//  GetImage;
  test.Accept(true);
  exit;

  Context := TRttiContext.Create;
  try
    rtType := Context.GetType(TypeInfo(RItem));
    Meths := rtType.GetMethods('EQ');
    if Length(Meths)=1 then
    begin
      Item1.id := '123';
      Item2.id := '345';
      vl := Meths[0].Invoke(TValue.From<RItem>(Item1), [TValue.From<RItem>(Item2)])
    end;
  finally
    Context.Free;
  end;

end;

procedure TfrmTestHTTPBridge.btnGetOrganizationClick(Sender: TObject);
var
  LOrganization: TOrganization;
begin
  Start;
  try
    LOrganization := OnlineKKTAPI.GetOrganization;
  finally
    Stop;
  end;
  Memo1.Lines.Add(LOrganization.name);
end;

procedure TfrmTestHTTPBridge.btnPingClick(Sender: TObject);
var
  LOperation: TOperation;
begin
  Start;
  try
    LOperation := OnlineKKTAPI.Ping;
  finally
    Stop;
  end;
  Memo1.Lines.Add(LOperation.message);
end;

procedure TfrmTestHTTPBridge.btnSignInClick(Sender: TObject);
var
  LRequest: TSignInRequest;
  LResponse: TSignInResponse;
begin
  LRequest.login := 'Kriv';
  LRequest.password := '7110eda4d09e062aa5e4a390b0a572ac0d2c0220';
  LRequest.session_id := UnbraceGUID(TGuid.NewGuid.toString.ToLower);;

  Start;
  try
    LResponse := OnlineKKTAPI.SignIn(LRequest);
  finally
    Stop;
  end;
  FToken := LResponse.access_token;
  Memo1.Lines.Add(LResponse.access_token);
end;

procedure TfrmTestHTTPBridge.Button1Click(Sender: TObject);
begin
  Observable.Single<Integer>(
      procedure (const Emmiter : IEmmiter<Integer>)
      var
        I: Integer;
      begin
        for I := 0 to 100 do
        begin
          Emmiter.onNext(i);
          Emmiter.onNext(i);
//          TThread.Sleep(10 + Random(80));
        end;
        Emmiter.OnComplete;
      end)
   // .Debounce(100)
    .SubscribeOn(SchedulersType.IO)
    .ObserveOn(SchedulersType.NewTask)
    .Filter(
      function (const InputValue : Integer) : Boolean
      begin
        Result := (InputValue<4) or (InputValue>6)
      end)
    .Map<String>(
      function (const InputValue : Integer) : String
      begin
        if InputValue=3 then
          raise Exception.Create('Error Message #3');
        Result := InputValue.ToString;
      end)
    .toList<TArray<String>>
    .Sort(
      function (const Left, Right :String) : Integer
      begin
        Result := CompareStr(Left, Right);
      end)
    .ObserveOn(SchedulersType.MainThread)
    .Subscribe(
      procedure (const InputValue: TArray<String>)

      var
        I: Integer;
      begin
        Memo1.Lines.Add('Массив. Длина='+Length(InputValue).ToString);
        for I := 0 to Length(InputValue)-1 do
          Memo1.Lines.Add(InputValue[I])
      end)
    .SubscribeError(
      procedure (const Error : Exception)
      begin
        Memo1.Lines.Add(Error.Message);
      end)
    .FreeAfterComplete;
//    .GetDisposer;


end;

procedure TfrmTestHTTPBridge.Button2Click(Sender: TObject);
begin
  Source1.Accept('Data_'+SourceIndex.ToString);
  Inc(SourceIndex);
end;

procedure TfrmTestHTTPBridge.Button3Click(Sender: TObject);
begin
  Source4.Accept('Data_'+SourceIndex.ToString);
  Inc(SourceIndex);
end;

procedure TfrmTestHTTPBridge.Button4Click(Sender: TObject);
begin
  Source3.Accept('Data_'+SourceIndex.ToString);
  Inc(SourceIndex);
end;

procedure TfrmTestHTTPBridge.Button5Click(Sender: TObject);
begin
  Source2.Accept('Data_'+SourceIndex.ToString);
  Inc(SourceIndex);
end;

function TfrmTestHTTPBridge.CalcToken(out TimeStamp : string): String;
begin
  TimeStamp := IntToStr(DateTimeToUnix(Now, False) * 1000);
  Result := UpperCase(THashSHA1.GetHashString(TimeStamp + 'STOI-PC'));
  Result := UpperCase(Result);
end;

function TfrmTestHTTPBridge.GetABSApi: IABSCloudRarus;
var
  LTimeStamp, LToken : String;
  LJsonObj : TJSONObject;
begin
  LToken := CalcToken(LTimeStamp);
  Result := HTTPBridge
    .Build<IABSCloudRarus>
    .BaseURL('https://demo-ads.corp.rarus-cloud.ru')
//    .AddHeader('content-type: application/json')
    .AddHeader('DeviceID','STOI-PC')
    .AddHeader('ACCESS-TOKEN', LToken)
    .AddHeader('TimeStamp', LTimeStamp)
    .AddInterceptor(
      procedure (const LHttpMethod, LUrl : String; Response : IHTTPResponse; const ASourceStream :  TStringStream)
      var
        ct : String;
      begin
        ct := Response.HeaderValue['content-type'];
        if ct.Contains('application/json') then
        begin
          LJsonObj := TJSONObject.ParseJSONValue(ASourceStream.DataString) as TJSONObject;
          try
             raise EHTTPBridgeException.Create(CheckResponse(LJsonObj));
          finally
            FreeAndNil(LJsonObj);
          end;

        end;

      end)
    .AddInterceptor(
      procedure (const ARequestMethod, AURIStr: string; const ASourceStream, AContentStream: TStream;
        var AHeaders: TNetHeaders)
      begin
        TThread.Synchronize(nil, procedure
        begin
          Memo1.Lines.Add(ARequestMethod+' '+AURIStr);
        end);
      end)
    .Get;
end;


function TfrmTestHTTPBridge.CheckResponse(AResponse: TJSONObject): string;
type
  TOperation = record
    code: Integer;
    message: string;
  end;
  TCommonResponse = record
  public
    operation: TOperation;
  end;
var
  LReponse: TCommonResponse;
begin
  LReponse := TJsonConverter.JsonToRecord<TCommonResponse>(AResponse);
  Result := LReponse.operation.message;
  if LReponse.operation.code <> 0 then
  begin
    if LReponse.operation.code = -1 then
      Result := Result + '.  : ' + AResponse.ToString;
    raise EHTTPStatusException.Create(LReponse.operation.code, Result, 'капец - 200 код ошибки');
  end;
end;


function TfrmTestHTTPBridge.GetApi: IEcrCloud;
begin
  Result := HTTPBridge
    .Build<IEcrCloud>
    .BaseURL('https://kkm.rarus-cloud.ru')
    .AddHeader('content-type: application/json')
    .AddPath('api_version', StableVersion)
    .SetConverter(self)
    .AddInterceptor(
      procedure (const Message : String)
      begin
        Memo1.Lines.Add(Message);
      end)
    .AddInterceptor(
      procedure (const ARequestMethod, AURIStr: string; const ASourceStream, AContentStream: TStream;
        var AHeaders: TNetHeaders)
      begin
        Memo1.Lines.Add(ARequestMethod+' '+AURIStr);
        if not FToken.IsEmpty then
        begin
          AHeaders := AHeaders + [TNetHeader.Create('X-ACCESS-TOKEN', FToken)];
        end;
      end)
    .Get;
end;

procedure TfrmTestHTTPBridge.GetImage;
begin
  GetABSApi.GetImage('0b38bed8-3770-4181-bdb6-d9edf680038c.jpg')
    .SubscribeOn(SchedulersType.IO)
    .Map<TBitmap>(
      function (const Source : TBytesStream) : TBitmap
      begin
        Result := TBitmap.Create;
        Result.LoadFromStream(Source);
        Sleep(5000);
        Source.SaveToFile('D:\111111\222\image.jpg');
        Source.Free;
      end)
    .ObserveOn(SchedulersType.MainThread)
    .Subscribe(
      procedure (const Image : TBitmap)
      begin
        Image1.Bitmap.Assign(Image);
        Image.Free;
        StopLoading;
      end)
    .SubscribeError(
      procedure (const Error : Exception)
      begin
        Memo1.Lines.Add(Error.Message);
      end)
    .SubscribeStart(
      procedure
      begin
        TThread.Queue(nil, StartLoading);
      end)
    .FreeAfterComplete;
end;

procedure TfrmTestHTTPBridge.Init;
begin

   Source1.Subscribe(
     procedure (const Value : String)
     begin
       Memo1.Lines.Add('Source1 - '+Value);
     end, SchedulersType.MainThread);

   Source2.Subscribe(
     procedure (const Value : String)
     begin
       Memo1.Lines.Add('Source2 - '+Value);
     end, SchedulersType.MainThread);

   Source3.Subscribe(
     procedure (const Value : String)
     begin
       Memo1.Lines.Add('Source3 - '+Value);
     end, SchedulersType.MainThread);

   Source4.Subscribe(
     procedure (const Value : String)
     begin
       Memo1.Lines.Add('Source4 - '+Value);
     end, SchedulersType.MainThread);


   CombineDouble.Subscribe(
     procedure (const Value : IDoubleValue<String, String>)
     begin
       Memo1.Lines.Add('CombineDouble - '+Value.GetValue1+':'+Value.GetValue2);
     end, SchedulersType.MainThread);


{  test
    .Observer
    .SubscribeOn(SchedulersType.NewTask)
    .Subscribe(
      procedure (const Value : Boolean)
      begin
        GetABSApi.GetImage('0b38bed8-3770-4181-bdb6-d9edf680038c.jpg')
//          .SubscribeOn(SchedulersType.IO)
          .Map<TBitmap>(
            function (const Source : TBytesStream) : TBitmap
            begin
              Result := TBitmap.Create;
              Result.LoadFromStream(Source);
              Source.SaveToFile('D:\111111\222\image.jpg');
              Source.Free;
              Sleep(5000);
            end)
          .ObserveOn(SchedulersType.MainThread)
          .Subscribe(
            procedure (const Image : TBitmap)
            begin
              Image1.Bitmap.Assign(Image);
              Image.Free;
              StopLoading;
            end)
          .SubscribeStart(
            procedure
            begin
              TThread.Queue(nil, StartLoading);
            end)
          .SubscribeError(
            procedure (const Error : Exception)
            begin
              Memo1.Lines.Add(Error.Message);
            end)
          .FreeAfterComplete;
      end)
    .ObserveOn(SchedulersType.MainThread)
    .SubscribeError(
      procedure (const Error : Exception)
      begin
        Memo1.Lines.Add(Error.Message);
      end);
 }


  test
    .Observable
    .SubscribeOn(SchedulersType.NewTask)
    .Subscribe(
      procedure (const Value : Boolean)
      begin
        Observable.Single<Integer>(
          procedure (const Emmiter : IEmmiter<Integer>)
          var
            I: Integer;
          begin
            for I := 0 to 100 do
            begin
              Emmiter.onNext(i);
              Sleep(10);
            end;
            Emmiter.OnComplete;
          end)
        .SubscribeOn(SchedulersType.IO)
        .ObserveOn(SchedulersType.IO)
        .Filter(
          function (const InputValue : Integer) : Boolean
          begin
            Result := (InputValue<3) or (InputValue>6)
          end)
        .Map<String>(
          function (const InputValue : Integer) : String
          begin
            if InputValue=3 then
              raise Exception.Create('Error Message #3');
            Result := InputValue.ToString +' '+ TThread.Current.ThreadID.ToString;
          end)
        .ObserveOn(SchedulersType.MainThread)
        .Subscribe(
          procedure (const InputValue: String)
          begin
            Memo1.Lines.Add(InputValue);
          end)
        .ObserveOn(SchedulersType.IO)
        .toList<TArray<String>>
        .Sort(
          function (const Left, Right :String) : Integer
          begin
            Result := CompareStr(Left, Right);
          end)
        .ObserveOn(SchedulersType.MainThread)
        .Subscribe(
          procedure (const InputValue: TArray<String>)

{          var
            I: Integer;}
          begin
            Memo1.Lines.Add('Массив. Длина='+Length(InputValue).ToString);
{            for I := 0 to Length(InputValue)-1 do
              Memo1.Lines.Add(InputValue[I])}
          end)
        .SubscribeError(
          procedure (const Error : Exception)
          begin
            Memo1.Lines.Add(Error.Message);
          end)
        .FreeAfterComplete;
      end)
    .ObserveOn(SchedulersType.MainThread)
    .SubscribeError(
      procedure (const Error : Exception)
      begin
        Memo1.Lines.Add(Error.Message);
      end);


end;

procedure TfrmTestHTTPBridge.DebugLog(const message: String);
begin
  Memo1.Lines.Add(message);
end;

function TfrmTestHTTPBridge.DeSerialize(const Value: TStringStream;
  TypeInfo: PTypeInfo): TValue;
var
  so1 : ISuperObject;
begin
  so1 := SO(Value.DataString);

  Result := TSerializeParse.DeSerialize(TypeInfo, so1, TValue.From<TObject>(nil), nil);
end;

procedure TfrmTestHTTPBridge.FormCreate(Sender: TObject);
{var
  ver: RVersion;}
begin
  SourceIndex := 0;
  Rectangle1.Opacity := 0;
  OnlineKKTAPI := GetApi;
{  Versions := OnlineKKTAPI.Versions;
  for ver in Versions do
  begin
    if ver.stable then
    begin
      StableVersion := ver.base_url;
      break;
    end;
  end;
  OnlineKKTAPI := GetApi;
//  RegisterClass(TObservable<TBytesStream>);
}
  test := Observable.Relay<Boolean>(False);
  Source1 := Observable.Relay<String>('');
  Source2 := Observable.Relay<String>('');
  Source3 := Observable.Relay<String>('');
  Source4 := Observable.Relay<String>;

  CombineDouble := Observable.CombineLatest<String, String>(Source1, Source2);

  Init;
end;

procedure TfrmTestHTTPBridge.Frame11btBS_SignInClick(Sender: TObject);
begin
  Frame11.btBS_SignInClick(Sender);

end;

procedure TfrmTestHTTPBridge.Start;
begin
  FStartTime := TThread.GetTickCount;
end;

procedure TfrmTestHTTPBridge.StartLoading;
begin
  TAnimator.AnimateFloat(Rectangle1, 'opacity', 1, 1);
end;

function TfrmTestHTTPBridge.Serialize(Value: TValue): TStringStream;
var
  so : ISuperObject;
begin
  so := TSerializeParse.Serialize(Value);
  Result := TStringStream.Create(so.AsJSON(false));
end;

procedure TfrmTestHTTPBridge.Stop;
begin
  lblStatus.Text := Format('elapsed time: %d ms',
    [TThread.GetTickCount - FStartTime]);
end;

procedure TfrmTestHTTPBridge.StopLoading;
begin
  TAnimator.AnimateFloat(Rectangle1, 'opacity', 0, 1);
end;

end.
