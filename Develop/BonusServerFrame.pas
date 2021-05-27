unit BonusServerFrame;

interface

uses
  System.SysUtils, System.Types, System.UITypes, System.Classes, System.Variants,
  FMX.Types, FMX.Graphics, FMX.Controls, FMX.Forms, FMX.Dialogs, FMX.StdCtrls,
    http.bridge.rx,
    http.bridge,
    System.RTTI,
    System.Net.URLClient,
    System.Generics.Collections,
    BonusServerUnit, FMX.Controls.Presentation, FMX.Layouts, FMX.ListBox,
  FMX.Menus, FMX.Edit, FMX.Objects, FMX.Ani, FMX.Memo.Types, FMX.ScrollBox,
  FMX.Memo, BonusServerUnitTypes;
type
TListBox = class(FMX.ListBox.TListBox)
  end;

  TFrame1 = class(TFrame)
    Layout2: TLayout;
    StatusBar1: TStatusBar;
    lbStatusBarBonusServer: TLabel;
    Layout1: TLayout;
    lbError: TLabel;
    lbCurrentGroupInfo: TLabel;
    ListBox1: TListBox;
    Layout4: TLayout;
    Button1: TButton;
    StyleBook1: TStyleBook;
    edSearch: TEdit;
    lbPaginationInfo: TLabel;
    Button2: TButton;
    cbSort: TComboBox;
    Line1: TLine;
    Image1: TImage;
    layLoading: TLayout;
    FloatAnimation1: TFloatAnimation;
    edGroupID: TEdit;
    lbTime: TLabel;
    lbInfo: TLabel;
    lbInfo1: TLabel;
    Layout3: TLayout;
    layItem: TLayout;
    layList: TLayout;
    laItemName: TLabel;
    layItemImage: TImage;
    laItemProperties: TLabel;
    procedure btBS_SignInClick(Sender: TObject);
    procedure btBS_SignOutClick(Sender: TObject);
    procedure ListBox1DblClick(Sender: TObject);
    procedure btUpdateClick(Sender: TObject);
    procedure Button1Click(Sender: TObject);
    procedure ListBox1ViewportPositionChange(Sender: TObject;
      const OldViewportPosition, NewViewportPosition: TPointF;
      const ContentSizeChanged: Boolean);
    procedure Button2Click(Sender: TObject);
    procedure cbSortChange(Sender: TObject);
  private
    { Private declarations }
    bsManager : TBonusServerManager;
    Combine1 : ICombine<RPagination, Integer>;
    Interval : IDisposer;
    procedure Init;
    procedure UpdateList(const aItems : RItems);
    procedure ShowItem(const aItem : RItem);
    procedure ItemClick(Sender: TObject);
    procedure ItemTap(Sender: TObject; const Point: TPointF);

    procedure MakeFilterList;
  public
    procedure AfterConstruction; override;
    procedure BeforeDestruction; override;

    procedure BeginLoad;
    procedure EndLoad;

    procedure SwitchToList;
    procedure SwitchToItem;
    { Public declarations }
  end;

implementation

{$R *.fmx}

type
  TMyListItem = class(TListBoxItem)
  public
    Value : RItem;
  end;


procedure TFrame1.AfterConstruction;
begin
  inherited;
  bsManager := TBonusServerManager.Create;
  layLoading.Opacity := 0;
  Init;
end;

procedure TFrame1.BeforeDestruction;
begin
  Combine1 := nil;
  Interval.Terminate;
  Interval := nil;
  FreeAndNil(bsManager);
  inherited;
end;

procedure TFrame1.BeginLoad;
begin
  TAnimator.AnimateFloat(layLoading, 'opacity', 1);
end;

procedure TFrame1.btBS_SignInClick(Sender: TObject);
begin
  bsManager.SignIn(RSignInRequest.OrgID_1038());
end;

procedure TFrame1.btBS_SignOutClick(Sender: TObject);
begin
  bsManager.SignOut;
end;


procedure TFrame1.btUpdateClick(Sender: TObject);
begin
  DoStartLoad.Accept(True);
end;

procedure TFrame1.Button1Click(Sender: TObject);
begin
  bsManager.Back;
end;

procedure TFrame1.Button2Click(Sender: TObject);
begin
  bsManager.Search(edSearch.Text)
end;



procedure TFrame1.cbSortChange(Sender: TObject);
var
  SS : TArray<String>;
begin
  if cbSort.ItemIndex>=0 then
  begin
    SS := cbSort.Items[cbSort.ItemIndex].Split(['|']);
    bsManager.Sort(SS[0], SS[1]);
  end;

end;

procedure TFrame1.EndLoad;
begin
  TAnimator.AnimateFloat(layLoading, 'opacity', 0, 1);
end;

procedure TFrame1.Init;
begin

  ProductItem
    .Subscribe(
      procedure (const Item : RItem)
      begin
        ShowItem(Item);
      end);

  CurrentQuery
    .Subscribe(
      procedure (const Query : RQuery)
      begin
        if VarIsNull(Query.id) then
        begin
          SwitchToList;
        end else
        begin
          SwitchToItem;
        end;
      end);

  SortPropertiesList
    .Subscribe(
      procedure (const Value : TArray<RProperty>)
      begin
        lbInfo.Text := 'Sorted: '+Length(Value).ToString;
      end, SchedulersType.MainThread);

  FilterPropertiesList
    .Subscribe(
      procedure (const Value : TArray<RProperty>)
      begin
        MakeFilterList;
        lbInfo1.Text := 'Filtered: '+Length(Value).ToString;
      end, SchedulersType.MainThread);


  Interval := Observable.Interval(100, 500, INFINITE)
    .SubscribeOn(SchedulersType.MainThread)
    .Subscribe(
      procedure (const Value : Integer)
      begin
        lbTime.Text := TimeToStr(Now);
      end)
    .GetDisposer;



  BonusServerToken
    .Subscribe(
      procedure (const Token : String)
      begin
        lbStatusBarBonusServer.Text := 'Токен: '+Token;
        if Token.IsEmpty then
        begin
          ListBox1.Clear;
        end;
      end);

  Error
    .Subscribe(
    procedure (const Value : String)
    begin
      lbError.Text := Value;
    end);


  Combine1 := Observable.CombineLatest<RPagination, Integer>(Pagination, CurrentPage);
  Combine1
    .Subscribe(
    procedure (const Value : IDoubleValue<RPagination, Integer>)
    begin
      lbPaginationInfo.Text := Format('Товаров: %d, загружено страниц %d из %d', [Value.GetValue1.Items, Value.GetValue2, Value.GetValue1.pages]);
    end);

  ProductsList
    .Subscribe(
    procedure (const Items : RItems)
    begin
      lbCurrentGroupInfo.Text := Format('Группа [%s] элементов [%d]', [CurrentGroupName.Get+' ('+CurrentQuery.get.parent_id+')', Length(Items)]);
      edGroupID.Text :=  VarToStr(CurrentQuery.get.parent_id);
      UpdateList(Items);
    end);

  bsManager.SignIn(RSignInRequest.OrgID_1168);

  IsLoading
    .Subscribe(
      procedure (const Value : Boolean)
      begin
        if Value then
          BeginLoad else
          EndLoad;
      end, SchedulersType.IO);

{   PropertiesList
     .Observable
     .SubscribeOn(SchedulersType.IO)
     .}

end;


procedure TFrame1.ItemClick(Sender: TObject);
var
  Item : RItem;
begin

  Item := TMyListItem(Sender).Value;
  if Item.isgroup then
  begin
    bsManager.OpenCatalog(Item.id);
    SwitchToList;
  end else
  begin
    bsManager.OpenItem(Item.id);
    SwitchToItem;
  end;
end;

procedure TFrame1.ItemTap(Sender: TObject; const Point: TPointF);
var
  Item : RItem;
begin
  edSearch.Text := TListBox(Sender).ItemIndex.ToString;
  exit;
  Item := TMyListItem(Sender).Value;
  if Item.isgroup then
  begin
    bsManager.OpenCatalog(Item.id);
    SwitchToList;
  end else
  begin
    bsManager.OpenItem(Item.id);
    SwitchToItem;
  end;
end;

procedure TFrame1.ListBox1DblClick(Sender: TObject);
var
  Item : RItem;
begin
  Item := TMyListItem(ListBox1.Selected).Value;
  if Item.isgroup then
    bsManager.OpenCatalog(Item.id);
end;

procedure TFrame1.ListBox1ViewportPositionChange(Sender: TObject;
  const OldViewportPosition, NewViewportPosition: TPointF;
  const ContentSizeChanged: Boolean);
var
  S:single;
begin
  S:= ListBox1.ContentRect.Height;

  if ListBox1.VScrollBar.ValueRange.Max = S + ListBox1.VScrollBar.Value then
  begin
    DoNextPageLoad.Accept(True);
  end;
end;

procedure TFrame1.MakeFilterList;
var
  Prop : RProperty;
  aIndex : Integer;
  aCurrent : String;
begin
  cbSort.BeginUpdate;
  try
    cbSort.OnChange :=nil;
    aCurrent := '';
    if cbSort.ItemIndex>=0 then
      aCurrent := cbSort.Items[cbSort.ItemIndex];
    cbSort.Clear;
    cbSort.Items.Add('name|asc');
    cbSort.Items.Add('name|desc');
    cbSort.Items.Add('price|asc');
    cbSort.Items.Add('price|desc');
    for Prop in PropertiesList.Get do
    begin
      cbSort.Items.Add(Prop.id + '|asc');
      cbSort.Items.Add(Prop.id +'|desc');
    end;

    aIndex := cbSort.Items.IndexOf(aCurrent);
    if aIndex>=0 then
      cbSort.ItemIndex := aIndex;

    cbSort.OnChange := cbSortChange;
  finally
    cbSort.EndUpdate;
  end;
end;

procedure TFrame1.ShowItem(const aItem: RItem);
var
  Item : RpropertyValue;
  Prop : RProperty;
begin
  laItemName.Text := aItem.name;
  laItemProperties.Height := Length(aItem.property_values)*20;
  laItemProperties.Text := '';
  for Item in aItem.property_values do
  begin
    Prop := PropertiesList.Get.Filter(Item.property_id);
    laItemProperties.Text := laItemProperties.Text+Prop.name+'  :  '+ Item.value+sLineBreak;
  end;
end;

procedure TFrame1.SwitchToItem;
begin
  layItem.Visible := True;
  layList.Visible := False;
end;

procedure TFrame1.SwitchToList;
begin
  layItem.Visible := False;
  layList.Visible := True;
end;

procedure TFrame1.UpdateList(const aItems: RItems);
var
  Index : Integer;
  Founded : Boolean;
  aItem : RItem;
  I: Integer;
  Item : TMyListItem;
  J: Integer;
begin

  if CurrentPage.Get=1 then
  begin
    bsManager.Images.CancelAttach;
    ListBox1.OnViewportPositionChange := nil;
    ListBox1.Clear;
    ListBox1.ScrollBy(ListBox1.HScrollBar.Value,ListBox1.VScrollBar.Value);
    ListBox1.OnViewportPositionChange := ListBox1ViewportPositionChange;
  end;
  if Length(aItems)=0 then
  begin
    bsManager.Images.CancelAttach;
    ListBox1.OnViewportPositionChange := nil;
    ListBox1.Clear;
    ListBox1.ScrollBy(ListBox1.HScrollBar.Value,ListBox1.VScrollBar.Value);
    ListBox1.OnViewportPositionChange := ListBox1ViewportPositionChange;
    Exit;
  end;

  ListBox1.BeginUpdate;
  try
    Index := 0;
    while Index<ListBox1.Count do
    begin
      aItem := TMyListItem(ListBox1.ItemByIndex(Index)).Value;
      Founded := False;
      for I := 0 to Length(aItems)-1 do
      begin
        if aItem.id=aItems[I].id then
        begin
          Founded := True;
          TMyListItem(ListBox1.ItemByIndex(Index)).Value := aItems[I];
          ListBox1.ItemByIndex(Index).Text := aItems[I].name;
          break;
        end;

      end;

      if Founded then
        Inc(Index) else
        ListBox1.Items.Delete(Index);

    end;


    for I := 0 to Length(aItems)-1 do
    begin
      Founded := False;
      for J := 0 to ListBox1.Items.Count-1 do
      begin
        aItem := TMyListItem(ListBox1.ItemByIndex(J)).Value;
        if aItem.id=aItems[I].id then
        begin
          Founded := True;
          break;
        end;
      end;
      if not Founded then
      begin
        Item := TMyListItem.Create(ListBox1);
        Item.OnClick := ItemClick;
        Item.Parent := ListBox1;
        Item.Value := aItems[I];
        Item.Text := aItems[I].name;
        Item.Height := 50;
        if aItems[I].isgroup then
        begin
          Item.StyleLookup := 'lbiGroup';
          Item.Height := 50;
        end else begin
          Item.StyleLookup := 'lbiItem';
          Item.Height := 70;
          Item.StylesData['price'] := aItems[I].PriceStr;
          if not aItems[I].image.IsEmpty then
            bsManager.Attach(aItems[I].image, Item);
        end;
      end;
    end;

//    ListBox1.Sort()
  finally
    ListBox1.EndUpdate;
  end;
end;

end.
