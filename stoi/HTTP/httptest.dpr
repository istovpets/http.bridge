program httptest;

uses
  System.StartUpCopy,
  FMX.Forms,
  fmTestHTTPBridge in 'fmTestHTTPBridge.pas' {Form1},
  http.bridge in 'lib\httpBridge\http.bridge.pas';

{$R *.res}

begin
  Application.Initialize;
  Application.CreateForm(TForm1, Form1);
  Application.Run;
end.
