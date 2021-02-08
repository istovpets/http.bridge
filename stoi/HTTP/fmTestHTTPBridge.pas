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

  IHTTP = Interface(IHTTPBridge)
    [GET('/ping')]
    function Ping(): TOperation;
    [POST('/sign_in')]
    function SignIn([BODY] LoignInRequest: TSignInRequest): TSignInResponse;
    [GET('/{api_version}/organization')]
    function organization([HEADER('X-ACCESS-TOKEN')] Token: String;
      [BODY] Strean: TStringStream): TStringStream;
  end;

  TForm1 = class(TForm, IHTTPBridgeInterceptor)
    Button1: TButton;
    Memo1: TMemo;
    btnPing: TButton;
    btnSignIn: TButton;
    statStatus: TStatusBar;
    lblStatus: TLabel;
    procedure Button1Click(Sender: TObject);
    procedure btnPingClick(Sender: TObject);
    procedure btnSignInClick(Sender: TObject);
  private
    FStartTime: Cardinal;
  private
    procedure Start;
    procedure Stop;
    procedure DebugLog(message: String);
    procedure BeforeParseContent(AContent: TStringStream);
    { Private declarations }
  public
    { Public declarations }
  end;

var
  Form1: TForm1;

implementation

function UnbraceGUID(const AValue: string): string;
begin
  Result := Trim(AValue);
  if Length(AValue) = 38 then
    Result := Copy(Result, 2, 36);
end;

{$R *.fmx}

procedure TForm1.BeforeParseContent(AContent: TStringStream);
begin
  Memo1.Lines.Add(AContent.DataString);
end;

procedure TForm1.btnPingClick(Sender: TObject);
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

procedure TForm1.btnSignInClick(Sender: TObject);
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
  Memo1.Lines.Add(LResponse.access_token);
end;

procedure TForm1.Button1Click(Sender: TObject);
var
  http: IHTTP;
  ss, ss1: TStringStream;
begin
  http := HTTPBridge.Build<IHTTP>.BASEURL('https://kkm.rarus-cloud.ru')
    .SetInterceptor(self).GET;

  ss := TStringStream.Create;
  try
    // ss1 := http.ping(ss);
    Memo1.Text := ss1.DataString;
  finally
    FreeAndNil(ss);
    FreeAndNil(ss1);
  end;

end;

procedure TForm1.DebugLog(message: String);
begin
  Memo1.Lines.Add(message);
end;

procedure TForm1.Start;
begin
  FStartTime := TThread.GetTickCount;
end;

procedure TForm1.Stop;
begin
  lblStatus.Text := Format('elapsed time: %d ms',
    [FStartTime - TThread.GetTickCount]);
end;

end.
