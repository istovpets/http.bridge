unit fmTestHTTPBridge;

interface

uses
  System.SysUtils, System.Types, System.UITypes, System.Classes, System.Variants,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Dialogs, http.bridge, http.bridge.attributes,
  FMX.Controls.Presentation, FMX.StdCtrls, FMX.Memo.Types, FMX.ScrollBox,
  FMX.Memo, FMX.WebBrowser;

type
  IHTTP = Interface(IHTTPBridge)
    [GET('/ping')]
    function ping([BODY] Stream : TStringStream) : TStringStream;
    [POST('/sign_in')]
    function sign_in([BODY] Stream : TStringStream): TStringStream;
    [GET('/{api_version}/organization')]
    function organization([HEADER('X-ACCESS-TOKEN')] Token : String; [BODY] Strean : TStringStream) : TStringStream;
  end;


  TForm1 = class(TForm, IHTTPBridgeInterceptor)
    Button1: TButton;
    Memo1: TMemo;
    procedure Button1Click(Sender: TObject);
  private
    procedure D(message : String);
//    procedure Test (Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Single);
    { Private declarations }
  public
    { Public declarations }
  end;

var
  Form1: TForm1;

implementation

{$R *.fmx}

procedure TForm1.Button1Click(Sender: TObject);
var
  http : IHTTP;
  ss, ss1 : TStringStream;
begin
  http := HTTPBridge
    .Build<IHTTP>
    .BASEURL('https://kkm.rarus-cloud.ru')
    .SetPathValue('api_version','v1')
    .SetInterceptor(self)
    .Get;

  ss := TStringStream.Create;
  try
    ss1 := http.ping(ss);
    Memo1.Text := ss1.DataString;
  finally
    FreeAndNil(ss);
    FreeAndNil(ss1);
  end;

end;

procedure TForm1.D(message: String);
begin
  Memo1.Lines.Add(message);
end;

//procedure TForm1.Test(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
//  X, Y: Single);
//begin
//  Tag := 1;
//end;

end.
