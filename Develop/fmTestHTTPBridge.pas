unit fmTestHTTPBridge;

interface

uses
  System.SysUtils, System.Types, System.UITypes, System.Classes,
  System.Variants, System.DateUtils,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Dialogs, http.bridge,
  FMX.Controls.Presentation, FMX.StdCtrls, FMX.Memo.Types, FMX.ScrollBox,
  FMX.Memo,  System.TypInfo,   System.Rtti, System.JSON,
  XSuperObject,    System.Hash,
  System.Net.HttpClient,  System.Net.URLClient, rest.rio,

  //
  uJsonConverter, FMX.Objects, FMX.Layouts;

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
    function GetImage([PATH('filename')] FilrNamt : String) : TBytesStream;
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
    procedure btnPingClick(Sender: TObject);
    procedure btnSignInClick(Sender: TObject);
    procedure btnGetOrganizationClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure btGetImageClick(Sender: TObject);
  private
    FStartTime: Cardinal;
    FToken: string;
    OnlineKKTAPI : IEcrCloud;
    Versions : RVersions;
    StableVersion : String;
  private
    function GetApi: IEcrCloud;
    function GetABSApi: IABSCloudRarus;
    procedure Start;
    procedure Stop;
  private
    procedure DebugLog(const message: String);
    procedure BeforeExecute(const ARequestMethod, AURIStr: string; const ASourceStream, AContentStream: TStringStream;
      var AHeaders: TNetHeaders);
    procedure AfterExecute(LResponse: IHTTPResponse; const AContentStream: TStringStream);

    function Serialize(Value : TValue) : TStringStream;
    function DeSerialize(const Value : TStringStream; TypeInfo : TRttiType) : TValue;
    function CheckResponse(AResponse: TJSONObject): string;
  public
    { Public declarations }
    procedure GetImage;
    function CalcToken(out TimeStamp : string) : String;
  end;

var
  frmTestHTTPBridge: TfrmTestHTTPBridge;

implementation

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
begin
  GetImage;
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
      procedure (Response : IHTTPResponse; const ASourceStream :  TStringStream)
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
        Memo1.Lines.Add(ARequestMethod+' '+AURIStr);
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
var
  bs : TBytesStream;
begin
  bs := GetABSApi.GetImage('0b38bed8-3770-4181-bdb6-d9edf680038c.jpg');
  bs.SaveToFile('D:\111111\222\image.jpg');
  Image1.Bitmap.LoadFromStream(bs);
  FreeAndNil(bs);
end;

procedure TfrmTestHTTPBridge.DebugLog(const message: String);
begin
  Memo1.Lines.Add(message);
end;

function TfrmTestHTTPBridge.DeSerialize(const Value: TStringStream;
  TypeInfo: TRttiType): TValue;
var
  LResultSize : Integer;
  LPResult : Pointer;
  so1 : ISuperObject;
begin
  so1 := SO(Value.DataString);

  Result := TSerializeParse.DeSerialize(TypeInfo.Handle, so1, TValue.From<TObject>(nil), nil);
end;

procedure TfrmTestHTTPBridge.FormCreate(Sender: TObject);
var
  ver: RVersion;
begin
  OnlineKKTAPI := GetApi;
  Versions := OnlineKKTAPI.Versions;
  for ver in Versions do
  begin
    if ver.stable then
    begin
      StableVersion := ver.base_url;
      break;
    end;
  end;
  OnlineKKTAPI := GetApi;
end;

procedure TfrmTestHTTPBridge.Start;
begin
  FStartTime := TThread.GetTickCount;
end;

function TfrmTestHTTPBridge.Serialize(Value: TValue): TStringStream;
var
  LJson: TJSONObject;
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

end.
