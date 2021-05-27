unit BonusServerUnit;

interface

uses
    System.Classes,
    System.SysUtils,
    System.Hash,
    http.bridge.rx,
    http.bridge,
    System.Variants,
    System.Math,
    System.RTTI,
    System.Types,
    System.Net.URLClient,
    System.Generics.Collections,
    XSuperObject,
    rest.rio,
    System.TypInfo,
    FMX.Graphics,
    FMX.Objects,
    FMX.ListBox,
    BonusServerUnitTypes,
    System.Net.HttpClientComponent,
    System.Net.HttpClient;

type

  TAssortimentDB = class(TList<RItem>)
  private
    procedure Lock;
    procedure Unlock;
  public
    procedure Update(const aItems : RItems);
    function SelectByID(const ID : String) : RItems;
    function SelectByParentID(const ID : String) : RItems;
  end;

  TImageStore = class
  private
    Store : TDictionary<String, TBitmap>;
    AttachList : TDictionary<String, TListBoxItem>;
    DoLoad : IRelay<Boolean>;
    NoImage : TBitmap;
    procedure LoadAttach;
  public
    constructor Create;
    destructor Destroy; override;
    function Load(const URL : String) : TBitmap;

    procedure Attach(const URL : String; Image : TListBoxItem);
    procedure CancelAttach;
  end;

  IBonusServerCloud = interface(IHTTPBridge)
    [POST('/sign_in')]
    function SignIn([BODY] const SingInRequest : RSignInRequest) : TObservable<RSignInResponse>;
    [DELETE('/sign_out')]
    function SignOut() : TObservable<RSignOutResponse>;
    [GET('/user/assortment')]
    function assortment(
        [QUERY('timestamp')] timestamp : UInt64;
        [QUERY('parent_id')] parent_id : String;
        [QUERY('price_type_id')] price_id : String;
        [QUERY('with_remains')] with_remains : Boolean;
        [QUERY('page')] page : Integer;
        [QUERY('per_page')] per_page : Integer;
        [QUERY('calculate_count')] calculate_count : Boolean
           ) : TObservable<RAssortmentResponse>;
    [GET('/user/assortment_sorted')]
    function assortment_sorted_get(
        [QUERY('parent_id')] parent_id : String;
        [QUERY('name_filter')] name_filter : String;
        [QUERY('order_by')] order_by : String;
        [QUERY('order_direction')] order_direction : String;
        [QUERY('price_type_id')] price_id : String;
        [QUERY('with_remains')] with_remains : Boolean;
        [QUERY('with_groups')] with_groups : Boolean;
        [QUERY('page')] page : Integer;
        [QUERY('per_page')] per_page : Integer;
        [QUERY('calculate_count')] calculate_count : Boolean
           ) : TObservable<RAssortmentResponse>;
    [POST('/user/assortment_sorted')]
    function assortment_sorted_post(
        [BODY] query : RQuery
           ) : TObservable<RAssortmentResponse>;

    [GET('/user/assortment/properties')]
    function assortment_properties(
        [QUERY('parent_id')] parent_id : String;
        [QUERY('page')] page : Integer;
        [QUERY('per_page')] per_page : Integer;
        [QUERY('calculate_count')] calculate_count : Boolean
           ) : TObservable<RProperiesResponse>;
  end;

function BonusServerAPI : IBonusServerCloud;

type
  TBonusServerManager = class
  private
    procedure Init;
    procedure InitLoadAssotments;
    procedure Done;
  public
    Stack : TStack<RQuery>;
    IsFirst : Boolean;
    Images : TImageStore;
    constructor Create;
    destructor Destroy; override;
    function GetTimestamp(const GroupId : String) : UInt64;
    procedure SetTimestamp(const GroupId : String; Timestamp : UInt64);

    procedure SignIn(SingInRequest : RSignInRequest);
    procedure SignOut;

    procedure OpenCatalog(const CatalogID : String);
    procedure OpenItem(const ItemID : String);
    procedure Search(const Pattern : String);
    procedure Sort(const aName, aDirection : String);
    procedure Back;
    procedure Attach(const URL : String; Image : TListBoxItem);
  end;

var
    CurrentQuery : IRelay<RQuery>;

    CurrentGroupName : IRelay<String>;
    ProductsList : IRelay<RItems>;
    ProductItem : IRelay<RItem>;
    PropertiesList : IRelay<RProperties>;
    FilterPropertiesList : IRelay<RProperties>;
    SortPropertiesList : IRelay<RProperties>;
    Error : IRelay<String>;
    BonusServerToken : IRelay<String>;
    DoStartLoad : iRelay<Boolean>;
    DoNextPageLoad : iRelay<Boolean>;
    IsLoading : iRelay<Boolean>;
    Pagination : IRelay<RPagination>;
    CurrentPage : IRelay<Integer>;
    DoStartLoadProperies : iRelay<Boolean>;



implementation

uses fmTestHTTPBridge;

type
  TJSONConverter = class(TInterfacedObject, IConverterFactory)
    function Serialize(Value : TValue) : TStringStream;
    function DeSerialize(const Value : TStringStream; TypeInfo : PTypeInfo) : TValue; overload;
    destructor Destroy; override;
  end;

function BonusServerAPI : IBonusServerCloud;
begin
  Result := HTTPBridge
    .Build<IBonusServerCloud>
    .BaseURL('https://demo.bonus.rarus-online.com:88')
    .SetConverter(TJSONConverter.Create)
    .AddInterceptor(
      procedure (const LHttpMethod, LUrl : String; Response : IHTTPResponse; const ASourceStream :  TStringStream)
      var
        conv : IConverterFactory;
        res : RResult;
      begin
        if (Response.StatusCode>=400) and (Response.StatusCode<500) then
        begin
          conv := TJSONConverter.Create;
          res := conv.DeSerialize(ASourceStream, TypeInfo(RResult)).AsType<RResult>;
          if res.code<>114 then
            raise ENetHTTPException.Create(Res.code.ToString+': '+ Res.message+sLineBreak+LHttpMethod+' '+LUrl) else
            ASourceStream.Clear;
        end;

      end)
    .AddInterceptor(
      procedure (const ARequestMethod, AURIStr: string; const ASourceStream, AContentStream: TStream;
        var AHeaders: TNetHeaders)
      begin
        if not BonusServerToken.Get.isEmpty then
          AHeaders := AHeaders + [TNetHeader.Create('token', BonusServerToken.Get)];
      end)
    .Get;
end;

{ TJSONConverter }

function TJSONConverter.DeSerialize(const Value: TStringStream;
  TypeInfo: PTypeInfo): TValue;
var
  so1 : ISuperObject;
begin
  so1 := SO(Value.DataString);
  Result := TSerializeParse.DeSerialize(TypeInfo, so1, TValue.From<TObject>(nil), nil);
end;

destructor TJSONConverter.Destroy;
begin

  inherited;
end;

function TJSONConverter.Serialize(Value: TValue): TStringStream;
var
  so : ISuperObject;
begin
  so := TSerializeParse.Serialize(Value);
  Result := TStringStream.Create(so.AsJSON(false));
end;

{ TBonusServerManager }

procedure TBonusServerManager.Attach(const URL: String; Image: TListBoxItem);
begin
  Images.Attach(URL, Image);
end;

procedure TBonusServerManager.Back;
begin
  if Stack.Count>0 then
  begin
    Pagination.Accept(Default(RPagination));
    CurrentQuery.Accept(Stack.Pop);
  end;
end;

constructor TBonusServerManager.Create;
begin
  inherited Create;
  Stack := TStack<RQuery>.Create;
  Images := TImageStore.Create;
  Init;
end;

destructor TBonusServerManager.Destroy;
begin
  SignOut;
  while not BonusServerToken.Get.IsEmpty do
  begin
    CheckSynchronize(100);
  end;
  Done;
  FreeAndNil(Images);
  FreeAndNil(Stack);
  inherited;
end;

procedure TBonusServerManager.Done;
begin
  ProductsList := nil;
  CurrentQuery := nil;
  DoStartLoad := nil;
  CurrentGroupName := nil;
  BonusServerToken := nil;
  Error := nil;
  Pagination := nil;
  CurrentPage := nil;
  DoNextPageLoad := nil;
  ProductsList := nil;
  DoStartLoadProperies := nil;
  FilterPropertiesList := nil;
  SortPropertiesList := nil;
end;

function TBonusServerManager.GetTimestamp(const GroupId: String): UInt64;
begin
end;

procedure TBonusServerManager.Init;
begin

  IsFirst := True;

  CurrentQuery := Observable.Relay<RQuery>(RQuery.New);
  CurrentGroupName := Observable.Relay<String>;
  ProductsList := Observable.Relay<RItems>;
  ProductItem := Observable.Relay<RItem>;
  BonusServerToken := Observable.Relay<String>;
  Error := Observable.Relay<String>;
  DoStartLoad := Observable.Relay<Boolean>;
  DoStartLoadProperies := Observable.Relay<Boolean>;
  IsLoading := Observable.Relay<Boolean>(False);
  DoNextPageLoad := Observable.Relay<Boolean>;
  Pagination := Observable.Relay<RPagination>;
  CurrentPage := Observable.Relay<Integer>;
  PropertiesList := Observable.Relay<Rproperties>;
  FilterPropertiesList := Observable.Relay<Rproperties>;
  SortPropertiesList := Observable.Relay<Rproperties>;

  InitLoadAssotments;


  PropertiesList
    .Observable
    .SubscribeOn(SchedulersType.IO)
    .FromIterrable<RProperty>
    .Filter(
      function (const Item : RProperty) : Boolean
      begin
        Result := Item.isfilter;
      end)
    .toList<TArray<RProperty>>
    .Subscribe(
      procedure (const List : TArray<Rproperty>)
      begin
        FilterPropertiesList.Accept(List);
      end);

  PropertiesList
    .Observable
    .SubscribeOn(SchedulersType.IO)
    .FromIterrable<RProperty>
    .Filter(
      function (const Item : RProperty) : Boolean
      begin
        Result := Item.issort;
      end)
    .toList<TArray<RProperty>>
    .Subscribe(
      procedure (const List : TArray<Rproperty>)
      begin
        SortPropertiesList.Accept(List);
      end);


  DoStartLoadProperies
    .Observable
    .SubscribeOn(SchedulersType.IO)
    .Subscribe(
       procedure (const Value : Boolean)
       begin
         BonusServerAPI.assortment_properties(VarToStr(CurrentQuery.Get.parent_id), 1, 500, true)
          .SubscribeOn(SchedulersType.IO)
          .Map<RProperties>(
            function (const Value : RProperiesResponse) : RProperties
            begin
              Result := Value.assortment_properties;
            end)
          .Subscribe(
            procedure (const Value : RProperties)
            begin
              PropertiesList.Accept(Value);
            end)
          .FreeAfterComplete;
       end);

    DoStartLoad
      .Subscribe(
      procedure (const Flag : Boolean)
      begin
      end);

   CurrentQuery
     .Subscribe(
     procedure (const Value : RQuery)
     var
       Items : RItems;
     begin
       Items := ProductsList.Get;
       ProductsList.Accept([]);
       CurrentPage.Accept(1);
       if VarIsNull(Value.parent_id) then
          CurrentGroupName.Accept(' орневой каталог') else
       if Value.parent_id=EMPTY.String then
          CurrentGroupName.Accept('') else
       begin
         Items := [];
         if Length(Items)=1 then
           CurrentGroupName.Accept(Items[0].name) else
           CurrentGroupName.Accept('Ёлемент не найден ['+Value.parent_id+']');
       end;

     end, SchedulersType.IO);

   CurrentPage
     .Subscribe(
     procedure (const Value : Integer)
     begin
       DoStartLoad.Accept(True);
       if (Value=1) and (not VarIsNull(CurrentQuery.Get.parent_id)) then
         DoStartLoadProperies.Accept(True);
     end, SchedulersType.IO);

   Pagination
     .Subscribe(
     procedure (const Value : RPagination)
     begin
     end, SchedulersType.IO);


   DoNextPageLoad
     .Observable
     .SubscribeOn(SchedulersType.IO)
     .Debounce(1000)
     .Subscribe(
     procedure (const Value : Boolean)
     begin
       if CurrentPage.Get<(Pagination.Get.pages-1) then
       begin
         CurrentPage.Accept(CurrentPage.Get+1);
       end;

     end);



end;

procedure TBonusServerManager.InitLoadAssotments;
begin
  DoStartLoad
    .Observable
    .SubscribeOn(SchedulersType.IO)
    .Debounce(100)
    .Subscribe(
      procedure (const Flag : Boolean)
      var
        Query : RQuery;
        page : Integer;
      begin
        Query := CurrentQuery.Get;
        page := CurrentPage.Get;
        Query.page := page;
        BonusServerAPI.assortment_sorted_post(Query)
          .SubscribeOn(SchedulersType.IO)
          .Map<RItems>(
            function (const Request : RAssortmentResponse) : RItems
            var
              I : Integer;
            begin
              if page=1 then
                Pagination.Accept(Request.pagination);
              Result := Request.assortment;
              for I:=0 to Length(Result)-1 do
              begin
                Result[I].aMin := Result[I].assortment_prices.MinPrice;
                Result[I].aMax := Result[I].assortment_prices.MaxPrice;
              end;
            end)

          .Subscribe(
            procedure (const Items : RItems)
            var
              item : RItem;
              tm : UInt64;
              fItems : Ritems;
            begin
              if VarIsNull(Query.id) then
              begin

                if page=1 then
                  ProductsList.Accept(Items) else
                begin

                  fItems := ProductsList.Get;
                  fItems := fItems + Items;
                  ProductsList.Accept(ProductsList.Get+Items);
                end;
              end else
              begin
                Item := Default(RItem);
                Item.name := 'Ёлемене с ID='+Query.id+' не найден';
                if Length(Items)=1 then
                  Item := Items[0];
                ProductItem.Accept(Item);
              end;
              IsLoading.Accept(False);
            end)
          .SubscribeStart(
            procedure
            begin
              IsLoading.Accept(True);
            end)
          .ObserveOn(SchedulersType.MainThread)
          .SubscribeError(
          procedure (const Exc : Exception)
          begin
            Error.Accept(Exc.Message);
            IsLoading.Accept(False);
          end)
          .FreeAfterComplete;
    end);

end;

procedure TBonusServerManager.OpenCatalog(const CatalogID: String);
var
  Query : RQuery;
begin
  if not isFirst then
    Stack.Push(CurrentQuery.Get);
  isFirst := False;
  Pagination.Accept(Default(RPagination));
  Query := CurrentQuery.Get;
  Query.parent_id := CatalogID;
  Query.name_filter := '';
  Query.property_id := '';
  Query.order_by := '';
  CurrentQuery.Accept(Query);
end;

procedure TBonusServerManager.OpenItem(const ItemID: String);
var
  Query : RQuery;
begin
  if not isFirst then
    Stack.Push(CurrentQuery.Get);
  isFirst := False;
  ProductItem.Accept(ProductsList.Get.Filter(ItemID));
  Pagination.Accept(Default(RPagination));
  Query := CurrentQuery.Get;
  Query.parent_id := null;
  Query.id := ItemID;
  Query.name_filter := '';
  Query.property_id := '';
  Query.order_by := '';
  CurrentQuery.Accept(Query);
end;

procedure TBonusServerManager.Search(const Pattern: String);
var
  Query : RQuery;
begin
  if not isFirst then
    Stack.Push(CurrentQuery.Get);
  isFirst := False;
  Pagination.Accept(Default(RPagination));
  Query := RQuery.New;
  Query.name_filter := Pattern;
  CurrentQuery.Accept(Query);
end;

procedure TBonusServerManager.SetTimestamp(const GroupId: String;
  Timestamp: UInt64);
begin
end;

procedure TBonusServerManager.SignIn(SingInRequest: RSignInRequest);
begin
  BonusServerAPI.SignIn(SingInRequest)
    .SubscribeOn(SchedulersType.IO)
    .ObserveOn(SchedulersType.MainThread)
    .Subscribe(
      procedure (const response : RSignInResponse)
      begin
        BonusServerToken.Accept(response.token);
        OpenCatalog('');
      end)
     .SubscribeError(
      procedure (const Exc : Exception)
      begin
        BonusServerToken.Accept('');
        Error.Accept(Exc.Message);
      end)
     .FreeAfterComplete;
end;

procedure TBonusServerManager.SignOut;
begin
  BonusServerAPI.SignOut
    .SubscribeOn(SchedulersType.IO)
    .ObserveOn(SchedulersType.MainThread)
    .Subscribe(
    procedure (const response : RSignOutResponse)
    begin
      BonusServerToken.Accept('');
      ProductsList.Accept([]);
    end)
    .SubscribeError(
    procedure (const Exc : Exception)
    begin
      Error.Accept(Exc.Message);
    end)
    .FreeAfterComplete;
end;

procedure TBonusServerManager.Sort(const aName, aDirection: String);
var
  Query : RQuery;
begin
  if not isFirst then
    Stack.Push(CurrentQuery.Get);
  isFirst := False;
  Pagination.Accept(Default(RPagination));
  Query := CurrentQuery.Get;
  if (aName.ToLower='name') or (aName.ToLower='price') then
  begin
    Query.order_by := aName;
  end else
  begin
    Query.order_by := 'property';
    Query.property_id := aName;
  end;
  Query.order_direction := aDirection;
  CurrentQuery.Accept(Query);
end;

{ TAssortimentDB }

procedure TAssortimentDB.Lock;
begin
  TMonitor.Enter(Self);
end;

function TAssortimentDB.SelectByID(const ID: String): RItems;
var
 J : Integer;
begin
  lock;
  try
    Result := [];
     for J := 0 to Count-1 do
       if Items[J].id=ID then
       begin
         Result := [Items[J]];
         break;
       end;

  finally
    Unlock;
  end;

end;

function TAssortimentDB.SelectByParentID(const ID: String): RItems;
var
 J : Integer;
begin
  lock;
  try
    Result := [];
     for J := 0 to Count-1 do
       if Items[J].parent_id=ID then
       begin
         Result := Result + [Items[J]];
       end;

  finally
    Unlock;
  end;

end;

procedure TAssortimentDB.Unlock;
begin
  TMonitor.Exit(Self);
end;

procedure TAssortimentDB.Update(const aItems: RItems);
var
  I: Integer;
  J: Integer;
  IsUpdate : Boolean;
begin
  lock;
  try
    for I := 0 to Length(aItems)-1 do
    begin
      IsUpdate := False;
      for J := 0 to Count-1 do
        if Items[J].id=aItems[I].id then
        begin
          Items[J] := aItems[I];
          IsUpdate := True;
          break;
        end;
      if not IsUpdate then
        Add(aItems[I]);
    end;
  finally
    Unlock;
  end;

end;



{ TImageStore }

procedure TImageStore.Attach(const URL: String; Image: TListBoxItem);
begin
  TMonitor.Enter(AttachList);
  try
    AttachList.AddOrSetValue(URl, Image);
    DoLoad.Accept(True);
  finally
    TMonitor.Exit(AttachList);
  end;
end;

procedure TImageStore.CancelAttach;
begin
  TMonitor.Enter(AttachList);
  try
    AttachList.Clear;
  finally
    TMonitor.Exit(AttachList);
  end;
end;

constructor TImageStore.Create;
var
  rs : TResourceStream;
begin
  inherited Create;
  rs := TResourceStream.Create(hInstance, 'noimage', RT_RCDATA);
  try
    NoImage := TBitmap.CreateFromStream(rs)
  finally
    FreeAndNil(rs);
  end;
  Store := TDictionary<String, TBitmap>.Create;
  AttachList := TDictionary<String, TListBoxItem>.Create;
  DoLoad := Observable.Relay<Boolean>;

  DoLoad
    .Observable
    .SubscribeOn(SchedulersType.IO)
    .Debounce(100)
    .Map<TArray<String>>(
      function (const Flag : Boolean) : TArray<String>
      begin
        Result := [];
        TMonitor.Enter(AttachList);
        try
          Result := AttachList.Keys.ToArray;
        finally
          TMonitor.Exit(AttachList);
        end;
      end)
    .FromIterrable<String>

    .Map<RBitmap>(
      function (const URL : String) : RBitmap
      begin
        Result.URL := URL;
        Result.Bitmap := Load(URL);
      end)
    .ObserveOn(SchedulersType.MainThread)
    .Subscribe(
      procedure (const Bitmap : RBitmap)
      var
        Item : TListBoxItem;
      begin
        TMonitor.Enter(AttachList);
        try
          if AttachList.TryGetValue(Bitmap.URL, Item) then
          begin
            Item.StylesData['Image'] := Bitmap.Bitmap;
          end;
        finally
          TMonitor.Exit(AttachList);
        end;
      end)
      ;

end;

destructor TImageStore.Destroy;
var
  Arg : TPair<String, TBitmap>;
begin
  for Arg in Store do
  begin
    FreeAndNil(Arg.Value);
  end;
  FreeAndNil(Store);
  FreeAndNil(AttachList);
  FreeAndNil(NoImage);
  inherited;
end;

function TImageStore.Load(const URL: String): TBitmap;
var
  http : TNetHTTPClient;
  ms : TMemoryStream;
  h : IHTTPResponse;
  bm : TBitmap;
  aUrl : String;
begin
  if not Store.TryGetValue(URL, Result) then
  begin
    http := TNetHTTPClient.Create(nil);
    ms := TMemoryStream.Create;
    try
      try
        http.Accept := 'image/avif,image/webp,image/apng,image/svg+xml,image/*,*/*;q=0.8';
        aUrl := StringReplace(URL, 'http://', 'https://', [rfIgnoreCase]);
        h := http.Get(aURL, ms);
        if h.StatusCode=200 then
        begin
          bm := TBitmap.CreateFromStream(ms);
          Store.AddOrSetValue(URL, bm);
        end;
      except
        bm := NoImage;
      end;
      Result := bm;
    finally
      FreeAndNil(http);
      FreeAndNil(ms);
    end;
  end;
end;

procedure TImageStore.LoadAttach;
begin

end;

end.

