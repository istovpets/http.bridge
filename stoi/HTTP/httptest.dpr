program httptest;

uses
  System.StartUpCopy,
  FMX.Forms,
  fmTestHTTPBridge in 'fmTestHTTPBridge.pas' {frmTestHTTPBridge},
  http.bridge in 'lib\httpBridge\http.bridge.pas',
  uJsonConverter in '..\..\lib\objectconverters\uJsonConverter.pas',
  uObjectConvertersCommon in '..\..\lib\objectconverters\uObjectConvertersCommon.pas';

{$R *.res}

begin
  ReportMemoryLeaksOnShutdown := True;
  Application.Initialize;
  Application.CreateForm(TfrmTestHTTPBridge, frmTestHTTPBridge);
  Application.Run;
end.
