program httptest;

uses
  System.StartUpCopy,
  FMX.Forms,
  fmTestHTTPBridge in 'fmTestHTTPBridge.pas' {Form1},
  http.bridge in 'lib\httpBridge\http.bridge.pas',
  uJsonConverter in '..\..\lib\objectconverters\uJsonConverter.pas',
  uObjectConvertersCommon in '..\..\lib\objectconverters\uObjectConvertersCommon.pas';

{$R *.res}

begin
  ReportMemoryLeaksOnShutdown := True;
  Application.Initialize;
  Application.CreateForm(TForm1, Form1);
  Application.Run;
end.
