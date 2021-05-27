unit BonusServerUnitTypes;

interface

uses
    System.Classes,
    System.SysUtils,
    System.Hash,
    System.Variants,
    FMX.Graphics,
    System.Generics.Collections,
    System.SyncObjs;

type
  DVL = record
    aMin, aMax : Currency;
  end;

  RSignInRequest = record
    login :String;       // "+79036617959"
    password : String;   // "4267aff6d72494ec104515f13b706024d39908a9"
    role : String;       // "client"
    company_id : Integer;  // 1038
    app_client : String;   // "Android"
    phone : String;        // "+79030000000"
    email : String;        // "rarus@rarus.ru"
    class function OrgID_1038 : RSignInRequest; static;
    class function OrgID_1168 : RSignInRequest; static;
  end;


  RSignInResponse = record
    code : Integer;  //  0,
    message : String;  //"Операция выполнена",
    token : string;  //"1B5A2E1C3DA5404FB551C78D6F3F42081038",
    company_id : string;  //"1038",
    company_tarif : Integer;  //  0,
    expires : Integer;  //  36000,
    demo : Boolean;  //false
  end;

  RSignOutResponse = record
    code : Integer;  //  0,
    message : String;  //"Операция выполнена",
  end;

  RPagination = record
    per_page : Integer;
    page : Integer;
    Items : Integer;
    pages : Integer;
  end;

  Rassortment_price = record
    price_type_id : String;
    assortment_id : String;
    feature_id : String;
    price : Currency;
  end;
  Rassortment_prices = TArray<Rassortment_price>;
  TRassortment_pricesHelper = record helper for Rassortment_prices
    function MinPrice : Currency;
    function MaxPrice : Currency;
  end;

  Rassortment_remain = record
    shop_id : String;
    assortment_id : String;
    feature_id : String;
    quantity : Currency;
  end;
  Rassortment_remains = TArray<Rassortment_remain>;

  RpropertyValue = record
    row_number : Integer;
    assortment_id : String;
    property_id : String;
    value : String;
    representation : String;
    timestamp : UInt64;
  end;
  RpropertiesValues = TArray<RpropertyValue>;

  RItem = record
    row_number : Integer;
    id : String;
    article : String;
    name : String;
    isgroup : Boolean;
    parent_id : String;
    timestamp : UInt64;
    image : String;
    property_values : RpropertiesValues;
    assortment_prices : Rassortment_prices;
    assortment_remains : Rassortment_remains;
    aMin, aMax : Currency;
    function EQ(const Value : RItem) : Boolean;
    function PriceStr : String;
  end;

  RItems =  TArray<RItem>;
  TRItemsHelper = record helper for Ritems
    function Filter(const ID : String) : RItem;
  end;

  RAssortmentResponse = record
    pagination : RPagination;
    assortment : RItems;
    code : Integer;
    message : String;
  end;

  RResult = record
    code : Integer;
    message : String;
  end;


  RPropertyFilter = record
    property_id : String;
    value : String;
  end;

  RPropertiesFilter = TArray<RPropertyFilter>;


  RQuery = record
    id : Variant;
    parent_id : Variant;
    shop_id : Variant;
    name_filter : String;
    property_id : String;
    order_by : String;
    order_direction : String;
    price_from : Integer;
    price_to : Integer;

    properties : RPropertiesFilter;

    page : Integer;
    per_page : Integer;
    calculate_count : boolean;
    class function New : RQuery; static;
  end;

  RProperty = record
    row_number : Integer;
    id : String;
    name : String;
    &type : String;
    isfilter : Boolean;
    issort : Boolean;
    deleted : Boolean;
    description : String;
    unload : Boolean;
  end;

  RProperties = TArray<RProperty>;
  TRPropertiesHelper = record helper for RProperties
    function Filter(const ID : String) : RProperty;
  end;

  RProperiesResponse = record
    pagination : RPagination;
    assortment_properties : RProperties;
    code : Integer;
    message : String;
  end;

  RBitmap = record
    Bitmap : TBitmap;
    URL : String;
  end;

const
  intPageSize = 100;

implementation

{ RQuery }

class function RQuery.New : RQuery;
begin
  Result.parent_id := Null;
  Result.id := Null;
  Result.price_from :=0;
  Result.price_to := 0;
  Result.name_filter := '';
  Result.order_by := '';
  Result.order_direction := '';
  Result.property_id := '';
  Result.shop_id := 'fd2a3ff3-369b-11e5-b972-74d02b7dfd8c';
  Result.properties := [];
  Result.page :=1;
  Result.per_page :=intPageSize;
  Result.calculate_count := True;
end;

{ TRItemHelper }

function TRItemsHelper.Filter(const ID: String): RItem;
var
  I: Integer;
begin
  Result := Default(RItem);
  for I := 0 to Length(Self)-1 do
  begin
    if ID=Self[I].ID then
    begin
      Result := Self[I];
      break;
    end;
  end;
end;

{ TRPropertiesHelper }

function TRPropertiesHelper.Filter(const ID: String): RProperty;
var
  I: Integer;
begin
  Result := Default(RProperty);
  for I := 0 to Length(Self)-1 do
  begin
    if ID=Self[I].ID then
    begin
      Result := Self[I];
      break;
    end;
  end;
end;

{ TRassortment_pricesHelper }

function TRassortment_pricesHelper.MaxPrice: Currency;
var
  Item: Rassortment_price;
  aMin, aMax : Currency;
begin
  aMin := 0;
  aMax := 0;

  for Item in Self do
  begin
    if Item.price>aMax then
      aMax := Item.price;
    if aMin=0 then
      aMin := aMax;
    if Item.price<aMin then
      aMin := Item.price;
  end;

  Result := aMax;

end;

function TRassortment_pricesHelper.MinPrice: Currency;
var
  Item: Rassortment_price;
  aMin, aMax : Currency;
begin
  aMin := 0;
  aMax := 0;

  for Item in Self do
  begin
    if Item.price>aMax then
      aMax := Item.price;
    if aMin=0 then
      aMin := aMax;
    if Item.price<aMin then
      aMin := Item.price;
  end;

  Result := aMin;

end;

{ RSignInRequest }

class function RSignInRequest.OrgID_1038 : RSignInRequest;
var
  res : RSignInRequest;
begin
  res.login  := '1';
  res.password := THashSHA1.GetHashString('123');
  res.role := 'client';
  res.company_id := 1038;
  res.app_client := 'Android';
  res.phone := '+79030000000';
  res.email := 'rarus@rarus.ru';
  Result := res;
end;

class function RSignInRequest.OrgID_1168: RSignInRequest;
var
  res : RSignInRequest;
begin
  res.login  := 'krivvt@yandex.ru';
  res.password := THashSHA1.GetHashString('rit16');
  res.role := 'client';
  res.company_id := 1168;
  res.app_client := 'Android';
  res.phone := '+79030000000';
  res.email := 'rarus@rarus.ru';
  Result := res;
end;

{ RItem }

function RItem.EQ(const Value: RItem): Boolean;
begin
  Result := id = Value.id;
end;

function RItem.PriceStr: String;
begin
  Result := 'нет цены';
  if (aMin>0) then
  begin
    if aMin=aMax then
    begin
      Result := CurrToStr(aMin)+' р.';
    end else begin
      Result := CurrToStr(aMin)+'..'+CurrToStr(aMax)+' р.';
    end;
  end;
end;



end.
