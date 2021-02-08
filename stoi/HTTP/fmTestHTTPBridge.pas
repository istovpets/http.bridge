unit fmTestHTTPBridge;

interface

uses
  System.SysUtils, System.Types, System.UITypes, System.Classes,
  System.Variants,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Dialogs, http.bridge,
  FMX.Controls.Presentation, FMX.StdCtrls, FMX.Memo.Types, FMX.ScrollBox,
  FMX.Memo;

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
    expires: string;
    refresh_token: string;
  end;

  TOrganization = record
    id: string;
    name: string;
    email: string;
    phone: Int64;
    login: string;
    password: string;
  end;

  IHTTP = Interface(IHTTPBridge)
    [GET('/ping')]
    function Ping(): TOperation;
    [POST('/sign_in')]
    function SignIn([BODY] LoignInRequest: TSignInRequest): TSignInResponse;
    [GET('/{api_version}/organization')]
    function GetOrganization([PATH('api_version')] ApiVersion: string;
      [HEADER('X-ACCESS-TOKEN')] Token: string): TOrganization;
  end;

  TfrmTestHTTPBridge = class(TForm, IHTTPBridgeInterceptor)
    Memo1: TMemo;
    btnPing: TButton;
    btnSignIn: TButton;
    statStatus: TStatusBar;
    lblStatus: TLabel;
    btnGetOrganization: TButton;
    procedure btnPingClick(Sender: TObject);
    procedure btnSignInClick(Sender: TObject);
    procedure btnGetOrganizationClick(Sender: TObject);
  private
    FStartTime: Cardinal;
    FToken: string;
  private
    procedure Start;
    procedure Stop;
  private
    procedure DebugLog(message: String);
    procedure BeforeParseContent(AContent: TStringStream);
  public
    { Public declarations }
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

procedure TfrmTestHTTPBridge.BeforeParseContent(AContent: TStringStream);
begin
  Memo1.Lines.Add(AContent.DataString);
end;

procedure TfrmTestHTTPBridge.btnGetOrganizationClick(Sender: TObject);
var
  http: IHTTP;
  LOrganization: TOrganization;
begin
  http := HTTPBridge.Build<IHTTP>.BASEURL('https://kkm.rarus-cloud.ru')
    .SetInterceptor(self).GET;

  Start;
  try
    LOrganization := http.GetOrganization('v1', FToken);
  finally
    Stop;
  end;
  Memo1.Lines.Add(LOrganization.name);
end;

procedure TfrmTestHTTPBridge.btnPingClick(Sender: TObject);
var
  http: IHTTP;
  LOperation: TOperation;
begin
  http := HTTPBridge.Build<IHTTP>.BASEURL('https://kkm.rarus-cloud.ru')
    .SetInterceptor(self).GET;

  Start;
  try
    LOperation := http.Ping;
  finally
    Stop;
  end;
  Memo1.Lines.Add(LOperation.message);
end;

procedure TfrmTestHTTPBridge.btnSignInClick(Sender: TObject);
var
  http: IHTTP;
  LRequest: TSignInRequest;
  LResponse: TSignInResponse;
begin
  http := HTTPBridge.Build<IHTTP>.BASEURL('https://kkm.rarus-cloud.ru')
    .SetInterceptor(self).GET;

  LRequest.login := 'Kriv';
  LRequest.password := '7110eda4d09e062aa5e4a390b0a572ac0d2c0220';
  LRequest.session_id := UnbraceGUID(TGuid.NewGuid.toString.ToLower);;

  Start;
  try
    LResponse := http.SignIn(LRequest);
  finally
    Stop;
  end;
  FToken := LResponse.access_token;
  Memo1.Lines.Add(LResponse.access_token);
end;

procedure TfrmTestHTTPBridge.DebugLog(message: String);
begin
  Memo1.Lines.Add(message);
end;

procedure TfrmTestHTTPBridge.Start;
begin
  FStartTime := TThread.GetTickCount;
end;

procedure TfrmTestHTTPBridge.Stop;
begin
  lblStatus.Text := Format('elapsed time: %d ms',
    [FStartTime - TThread.GetTickCount]);
end;

end.
