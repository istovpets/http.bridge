unit http.bridge.serializer;

interface
uses
   System.Rtti,
   System.TypInfo;

type
  ISerializer = interface
    function Serialize(Value : TValue) : String;
    function DeSerialize(const Value : String; TI : PTypeInfo) : TValue;
  end;

implementation

end.
