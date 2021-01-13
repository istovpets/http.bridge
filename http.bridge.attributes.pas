unit http.bridge.attributes;

interface

type
  TNamedAttribute = class(TCustomAttribute)
  private
    FName: String;
  public
    constructor Create(const aName : String);
    property Name: String read FName;
  end;

  TNamedValueAttribute = class(TCustomAttribute)
  private
    FName, FValue: String;
  public
    constructor Create(const aName, aValue : String);
    property Name: String read FName;
    property Value: String read FValue;
  end;

  TMethodAttribute = class(TNamedAttribute);

  HEADER = class(TNamedAttribute);
  BODY = class(TCustomAttribute);
  POST = class(TMethodAttribute);
  GET = class(TMethodAttribute);
  DELETE = class(TMethodAttribute);
  PUT = class(TMethodAttribute);
  QUERY = class(TNamedAttribute);
  PATH = class(TNamedAttribute);


implementation

{ TNamedValueAttribute }

constructor TNamedValueAttribute.Create(const aName, aValue: String);
begin
  FName := aName;
  FValue := aValue;
end;

{ TNamedAttribute }

constructor TNamedAttribute.Create(const aName: String);
begin
  FName := aName;
end;

end.
