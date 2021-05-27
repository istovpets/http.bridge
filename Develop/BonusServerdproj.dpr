program BonusServerdproj;

{$R *.dres}

uses
  System.StartUpCopy,
  FMX.Forms,
  HeaderFooterTemplate in 'HeaderFooterTemplate.pas' {HeaderFooterForm},
  BonusServerFrame in 'BonusServerFrame.pas' {Frame1: TFrame},
  BonusServerUnit in 'BonusServerUnit.pas',
  rest.rio in 'rest.rio.pas',
  http.bridge in '..\http.bridge.pas',
  http.bridge.rx in '..\http.bridge.rx.pas',
  XSuperJSON in '..\lib\XSuperObject\XSuperJSON.pas',
  XSuperObject in '..\lib\XSuperObject\XSuperObject.pas',
  uDatasetConverter in '..\lib\objectconverters\uDatasetConverter.pas',
  uJsonConverter in '..\lib\objectconverters\uJsonConverter.pas',
  uObjectConverter in '..\lib\objectconverters\uObjectConverter.pas',
  uObjectConvertersCommon in '..\lib\objectconverters\uObjectConvertersCommon.pas',
  BonusServerUnitTypes in 'BonusServerUnitTypes.pas';

{$R *.res}

begin
  ReportMemoryLeaksOnShutdown := True;
  Application.Initialize;
  Application.CreateForm(THeaderFooterForm, HeaderFooterForm);
  Application.Run;
end.
