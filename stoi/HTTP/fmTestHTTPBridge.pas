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

  IHTTP = Interface(IHTTPBridge)
    [GET('/ping')]
    function ping([BODY] Stream: TStringStream): TOperation;
    [POST('/sign_in')]
    function sign_in([BODY] Stream: TStringStream): TStringStream;
    [GET('/{api_version}/organization')]
    function organization([HEADER('X-ACCESS-TOKEN')] Token: String;
      [BODY] Strean: TStringStream): TStringStream;
  end;

  TForm1 = class(TForm, IHTTPBridgeInterceptor)
    Button1: TButton;
    Memo1: TMemo;
    btn1: TButton;
    procedure Button1Click(Sender: TObject);
    procedure btn1Click(Sender: TObject);
  private
    procedure DebugLog(message: String);
    procedure BeforeParseContent(AContent: TStringStream);
    { Private declarations }
  public
    { Public declarations }
  end;

var
  Form1: TForm1;

implementation

{$R *.fmx}

procedure TForm1.BeforeParseContent(AContent: TStringStream);
begin
  Memo1.Lines.Add(AContent.DataString);
end;

procedure TForm1.btn1Click(Sender: TObject);
var
  http: IHTTP;
  ss: TStringStream;
  LOperation: TOperation;
begin
  http := HTTPBridge.Build<IHTTP>.BASEURL('https://kkm.rarus-cloud.ru')
    .SetInterceptor(self).Get;

  ss := TStringStream.Create;
  try
    LOperation := http.ping(ss);
    Memo1.Lines.Add(LOperation.message);
  finally
    FreeAndNil(ss);
  end;
end;

procedure TForm1.Button1Click(Sender: TObject);
var
  http: IHTTP;
  ss, ss1: TStringStream;
begin
  http := HTTPBridge.Build<IHTTP>.BASEURL('https://kkm.rarus-cloud.ru')
    .SetInterceptor(self).Get;

  ss := TStringStream.Create;
  try
//    ss1 := http.ping(ss);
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

end.
