program httptest;

uses
  System.StartUpCopy,
  FMX.Forms,
  fmTestHTTPBridge in 'fmTestHTTPBridge.pas' {Form1},
  http.bridge in 'lib\httpBridge\http.bridge.pas',
  http.bridge.attributes in 'lib\httpBridge\http.bridge.attributes.pas',
  http.bridge.Serializer in 'lib\httpBridge\http.bridge.Serializer.pas';

{$R *.res}

begin
  Application.Initialize;
  Application.CreateForm(TForm1, Form1);
  Application.Run;
end.
