program httptest;

uses
  System.StartUpCopy,
  FMX.Forms,
  fmTestHTTPBridge in 'fmTestHTTPBridge.pas' {frmTestHTTPBridge},
  http.bridge in '..\http.bridge.pas',
  rest.rio in 'rest.rio.pas';

{$R *.res}

begin
  ReportMemoryLeaksOnShutdown := True;
  Application.Initialize;
  Application.CreateForm(TfrmTestHTTPBridge, frmTestHTTPBridge);
  Application.Run;
end.
