program httptest;

uses
  System.StartUpCopy,
  FMX.Forms,
  fmTestHTTPBridge in 'fmTestHTTPBridge.pas' {Form1},
  http.bridge.attributes in '..\http.bridge.attributes.pas',
  http.bridge in '..\http.bridge.pas',
  http.bridge.serializer in '..\http.bridge.serializer.pas';

{$R *.res}

begin
  Application.Initialize;
  Application.CreateForm(TForm1, Form1);
  Application.Run;
end.
