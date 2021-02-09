unit rest.rio;

interface

uses
  System.TypInfo,
  System.SysUtils,
  System.Classes,
  System.NetEncoding,
  System.Generics.Collections,
  System.Variants,
  System.Rtti,
{$ifdef MSWindows}
  Data.Win.ADODB,
  Winapi.ADOInt,
{$endif}
  XSuperJSON,
  XSuperObject,
  IdURI;

const
  str_defaultPostfixName = 'default';
  IID_CanBeRemoteInterface  = '{A2CD8D1F-E445-4A6E-84F1-B9BCE0A2CA18}';

type

  ICanBeRemoteInterface = interface(IInvokable)
    [IID_CanBeRemoteInterface]
  end;

  ERioException = Exception;

  TSerializeParse = class
  type
    TContext = class(TObjectList<TObject>)
    protected
      procedure Notify(const Value: TObject; Action: TCollectionNotification); override;
    end;
  class var
    SyncObj : TObject;
    GarbageCollectorIgnoreClasses : TList<TClass>;
  class threadvar
    Context : TContext;
  private
    class var FGenericsCache: TObjectDictionary<TClass, TGenericsInfo>;
    class function GetAttribute(AttributeType: TAttributeClass; Attributes: TArray<TCustomAttribute>): TCustomAttribute;
    class procedure GetAliasName(const Attributes: TArray<TCustomAttribute>; var Result: String);
    class function  GetREVAL(const Attributues: TArray<TCustomAttribute>): REVAL;
    class function  IsDisabled(const Attributes: TArray<TCustomAttribute>): Boolean; inline;
    class function  IsDisabledRead(const Attributes: TArray<TCustomAttribute>): Boolean; inline;
    class function  IsDisabledWrite(const Attributes: TArray<TCustomAttribute>): Boolean; inline;
    class function  PropGetterType(Prop: TRttiProperty): TPropertyGetterType;
    class function  IsGarbageCollectorIgnoreClass(Value : TClass) : Boolean;
    class constructor Create;
    class destructor Destroy;
  public
    class function IsGenerics(Cls: TRttiType): Boolean; overload;
    class function IsGenerics(Cls: TClass): Boolean; overload;
    class function IsCollection(Cls: TRttiType): Boolean; overload;
    class function IsCollection(Cls: TClass): Boolean; overload; inline;
    class function GetGenericType(Cls: TClass): TGenericsType;
    class function GetGenericsCreateArgs(Cls: TRttiType): TArray<TValue>;

    // ** Read
    class procedure ReadStream(AStream: TStream; IResult: IJSONAncestor);
{$ifdef MSWindows}
    class procedure ReadAdoDataSet(ADataSet: TCustomADODataSet; IResult: IJSONAncestor);
{$endif}
    class procedure ReadGeneric(AObject: TObject; IResult: ISuperArray);
    class procedure ReadCollection(ACollection: TCollection; IResult: ISuperArray);
    class procedure ReadObject(AObject: TObject; IResult: ISuperObject);
    class procedure ReadRecord(Info: PTypeInfo; ARecord: Pointer; IResult: ISuperObject);
    class function  ReadRecordEx<T>(Rec: T): ISuperObject;
    class procedure ReadMembers(Data: Pointer; aType: TRttiType; IJsonData: ISuperObject);
    class procedure ReadMember<T, Typ>(Member: Typ; RType: PTypeInfo; MemberValue: TValue; IJsonData: IBaseJSON<T, Typ>);

    class procedure ReadSet(Val: TValue; IJsonData: ISuperArray);
    class procedure ReadVariantOfArray(Val: Variant; IJsonData: ISuperArray);
    class procedure ReadTValueOfArray(Val: TValue; IJsonData: ISuperArray);
    class procedure ReadVariantOfObject(Val: Variant; const Name: String; IJsonData: ISuperObject);

    // ** Write
    class procedure WriteStream(AStream: TStream; IData: IJSONAncestor);
{$ifdef MSWindows}
    class procedure WriteAdoDataSet(ADataSet: TCustomADODataSet; IResult: IJSONAncestor);
{$endif}
    class procedure WriteGeneric(AObject: TObject; IData: ISuperArray);
    class procedure WriteCollection(ACollection: TCollection; IData: ISuperArray);
    class procedure WriteObject(AObject: TObject; IData: ISuperObject);
    class procedure WriteRecord(Info: PTypeInfo; ARecord: Pointer; IData: ISuperObject);
    class procedure WriteRecordEx<T>(Rec: T; IData: ISuperObject);
    class procedure WriteMembers(Data: Pointer; aType: TRttiType; IJsonData: ISuperObject);
    class procedure WriteMember<T, Typ>(Data: Pointer; Member: Typ; RType: PTypeInfo; MemberValue: TRttiObject; IJsonData: IBaseJSON<T, Typ>; ArrayRawData : Pointer);
    class procedure WriteSet(Data: Pointer; Member: TRttiObject; IJSONData: ISuperArray);
    class procedure SetValue<Typ>(var Data: Pointer; Member: TRttiObject; MIdx: Typ; Val: TValue; ArrayRawData : Pointer);
    class function  GetValue<Typ>(Data: Pointer; Member: TRttiObject; MIdx: Typ; ArrayRawData : Pointer): TValue;
    class function  GetMemberTypeInfo(Member: TRttiObject; const GetArray: Boolean; ArrayRawData : Pointer): PTypeInfo; inline;
    class function  GetMemberType(Member: TRttiObject; const GetArray: Boolean; ArrayRawData : Pointer): TRttiType; //inline;

    class function  ObjectConstructorParamCount(Instance: TClass): Integer;
    class function  ObjectConstructor(Instance: TClass): TObject;
    class function  CheckObject<Typ>(Data: Pointer; Member: TRttiObject; MIdx: Typ; var Obj: TObject; ArrayRawData : Pointer): Boolean;

    class property  GenericsCache: TObjectDictionary<TClass, TGenericsInfo> read FGenericsCache;

    class function DeSerialize(FTypeInfo: PTypeInfo; JSON: ISuperObject; Source : TValue; aContext : TContext = nil): TValue;
    class function Serialize(Value: TValue): ISuperObject; overload;


    class procedure Enter;
    class procedure Leave;
  end;

implementation

var GenericsUnit : String;
    TypeInfoCashe : TDictionary<String,PTypeInfo>;

function InterfaceTypeInfoOfGUID(const AGUID : TGUID) : PTypeInfo;
var
  Context : TRttiContext;
  ItemType : TRttiType;
begin
  for ItemType in Context.GetTypes do
  begin
    if ItemType is TRTTIInterfaceType then
    begin
      if TRTTIInterfaceType(ItemType).GUID = AGUID then
        exit(TRTTIInterfaceType(ItemType).Handle);
    end
  end;
  Result := nil;
end;

procedure RIOGarbageCollector(Obj : TObject);
begin
  if Assigned(Obj) and (Assigned(TSerializeParse.Context)) then
   TSerializeParse.Context.Add(Obj)
end;

procedure RIOGarbageCollectorIgnore(Obj : TClass);
begin
  if Assigned(TSerializeParse.GarbageCollectorIgnoreClasses) then
   TSerializeParse.GarbageCollectorIgnoreClasses.Add(Obj)
end;

function FindTypeInfo(_Type : Integer; const TypeName : String) : PTypeInfo;
var
  ctx : TRttiContext;
  t : TRttiType;
  S : String;
begin
  Result := nil;
  S := TypeName+'_'+_Type.ToString;
  TMonitor.Enter(TypeInfoCashe);
  try
    if TypeInfoCashe.TryGetValue(S, Result) then
      Exit;
  finally
    TMonitor.Exit(TypeInfoCashe);
  end;

  ctx := TRttiContext.Create;
  try
    for T in ctx.GetTypes do
    begin
      if  T.TypeKind=TTypeKind(_Type) then
        if (T.Name=TypeName) then
        begin
          Result := T.Handle;
          TMonitor.Enter(TypeInfoCashe);
          try
            TypeInfoCashe.AddOrSetValue(S, Result);
          finally
            TMonitor.Exit(TypeInfoCashe);
          end;
          break;
      end;
    end;

  finally
    ctx.Free;
  end;
end;


{ TSerializeParse }

class procedure TSerializeParse.ReadMembers(Data: Pointer; aType: TRttiType; IJsonData: ISuperObject);
var
  Prop: TRttiProperty;
  Field: TRttiField;
  MemberName: String;
  RevalAttribute: REVAL;
  Value: TValue;
  Attributes: TArray<TCustomAttribute>;
begin
  for Prop in aType.GetProperties do
  begin
    if (not (Prop.Visibility in TSerializeParseOptions.Visibilities))
       {$IFDEF AUTOREFCOUNT} or (Prop.Parent.AsInstance.MetaclassType = TObject){$ENDIF}
       or (Prop.Parent.AsInstance.MetaclassType = TCollectionItem) then Continue;

    MemberName := Prop.Name;
    Attributes := Prop.GetAttributes;
    // * Read Disable
    if IsDisabled(Attributes) or IsDisabledWrite(Attributes) then
       Continue;

    if (not Prop.IsReadable) or (not Prop.IsWritable) then
      Continue;

    // * Read Alias Name
       GetAliasName(Attributes, MemberName);

    Value := Prop.GetValue(Data);

    // * Read Reval Attribute
       RevalAttribute := GetREVAL(Attributes);
       if (RevalAttribute <> Nil) and (RevalAttribute.CheckEQ(Value)) then
           Value := TValue.FromVariant(RevalAttribute.Value);

    ReadMember<IJSONObject, String>(MemberName, Prop.PropertyType.Handle, Value, IJSonData);
  end;

  for Field in aType.GetFields do
  begin
    if not (Field.Visibility in TSerializeParseOptions.Visibilities) then Continue;

    MemberName := Field.Name;
    Attributes := Field.GetAttributes;
    // * Read Disable
    if IsDisabled(Attributes) or IsDisabledWrite(Attributes) then
       Continue;

    // * Read Alias Name
      GetAliasName(Field.GetAttributes, MemberName);

    Value := Field.GetValue(Data);

    // * Read Reval Attribute
       RevalAttribute := GetREVAL(Field.GetAttributes);
       if (RevalAttribute <> Nil) and (RevalAttribute.CheckEQ(Value)) then
           Value := TValue.FromVariant(RevalAttribute.Value);

    ReadMember<IJSONObject, String>(MemberName, Field.FieldType.Handle, Value, IJSonData);
  end;
end;

class procedure TSerializeParse.ReadObject(AObject: TObject; IResult: ISuperObject);
var
  Ctx: TRttiContext;
  Typ: TRttiType;
begin
  if AObject is TStream then begin
     IResult.S['stream'] := '';
     ReadStream(TStream(AObject), IResult.Ancestor['stream']);
     Exit;
  end;

{$ifdef MSWINDOWS}
  if AObject is TCustomADODataSet then begin
     IResult.S['ADODataSet'] := '';
     ReadAdoDataSet(TCustomADODataSet(AObject), IResult.Ancestor['ADODataSet']);
     Exit;
  end;
{$endif}

  Ctx := TRttiContext.Create;
  try
    Typ := Ctx.GetType(AObject.ClassType);
    if not Assigned(Typ) then Exit;
    ReadMembers(AObject, Typ, IResult) ;
  finally
    Ctx.Free;
  end;
end;

class procedure TSerializeParse.ReadRecord(Info: PTypeInfo; ARecord: Pointer; IResult: ISuperObject);
var
  Ctx: TRttiContext;
  Typ: TRttiRecordType;
begin
  Ctx := TRttiContext.Create;
  try
    Typ := Ctx.GetType(Info).AsRecord;
    if not Assigned(Typ) then Exit;
    ReadMembers(ARecord, Typ, IResult) ;
  finally
    Ctx.Free;
  end;
end;

class function TSerializeParse.ReadRecordEx<T>(Rec: T): ISuperObject;
var
  IResult: ISuperObject;
begin
  try
    IResult := TSuperObject.Create;
    with TValue.From<T>(Rec) do
      ReadRecord(TypeInfo, GetReferenceToRawData, IResult);
  finally
    Result := IResult;
  end;
end;

class function TSerializeParse.CheckObject<Typ>(Data: Pointer;
  Member: TRttiObject; MIdx: Typ; var Obj: TObject; ArrayRawData : Pointer): Boolean;
var
  rtype: TRttiType;
  rawData: Pointer;
  Val, ArrVal: TValue;
begin
  Obj := Nil;
  rawData := ArrayRawData;
  rtype := GetMemberType(Member, True, ArrayRawData);
   if rawData <> nil then
  begin
    Obj := GetValue<Typ>(rawData, Member, MIdx, ArrayRawData).AsObject;
    if (Obj = Nil) and (ObjectConstructorParamCount(rtype.AsInstance.MetaclassType) = 0 ) then
    begin
      Obj := ObjectConstructor(rtype.AsInstance.MetaclassType);
      TValue.Make(@Obj, rtype.Handle , Val);
      if Member.ClassType = TRttiDynamicArrayType then begin
         TValue.Make(rawData, TRttiDynamicArrayType(Member).Handle, ArrVal);
         rawData := ArrVal.GetReferenceToRawArrayElement(PInteger(@MIdx)^)

      end else if Member.ClassType = TRttiArrayType then begin
         TValue.Make(rawData, TRttiArrayType(Member).Handle, ArrVal);
         rawData := ArrVal.GetReferenceToRawArrayElement(PInteger(@MIdx)^)

      end;

      SetValue<Typ>(rawData, Member, MIdx, Val, ArrayRawData);
    end;
  end
  else
  begin
    Obj := GetValue<String>(Data, Member, '', ArrayRawData).AsObject;
    if (Obj = Nil) and (ObjectConstructorParamCount(rtype.AsInstance.MetaclassType) = 0 ) then
    begin
      Obj := ObjectConstructor(rtype.AsInstance.MetaclassType);
      TValue.Make(@Obj, rtype.Handle , Val);
      SetValue<String>(Data, Member, '', Val, ArrayRawData);
    end;
  end;
  Result := Obj <> nil;
end;

class constructor TSerializeParse.Create;
begin
  FGenericsCache := TObjectDictionary<TClass, TGenericsInfo>.Create([doOwnsValues]);
  SyncObj := TObject.Create;
  GarbageCollectorIgnoreClasses := TList<TClass>.Create;
end;

class function TSerializeParse.DeSerialize(FTypeInfo: PTypeInfo;
  JSON: ISuperObject; Source : TValue; aContext : TContext = nil): TValue;
var
  Obj : TObject;
  Ctx: TRttiContext;
  Typ: TRttiType;
  Method :TRttiMethod;
  Params : TArray<TRttiParameter>;
  _Array: ISuperArray;
type PTime = ^TTime;


function ReadRecord(JSON: ISuperObject): TValue;
var
  P: Pointer;
begin
  TValue.Make(nil, FTypeInfo, Result);
  P := IValueData(TValueData(Result).FValueData).GetReferenceToRawData;
  TSerializeParse.WriteRecord(Result.TypeInfo, P, JSON);
end;

function GetExceptionConstructor(Value : TRttiType) : TRttiMethod;
var
  Rt : TRttiMethod;
  Params : TArray<TRttiParameter>;
begin
  Result := nil;
  for Rt in Value.GetMethods do
  begin
    if SameText(Rt.Name, 'Create') then
    begin
      Params := Rt.GetParameters;
      if Length(Params)=1 then
      begin
        if Params[0].ParamType.Handle.Kind=tkUString then
        begin
          Result := Rt;
          break;
        end;
      end;

    end;
  end;
end;


begin
  Context := aContext;
  TValue.Make(nil, FTypeInfo, Result);
  Ctx := TRttiContext.Create;
  try
    Typ := Ctx.GetType(FTypeInfo);
    if not Assigned(Typ) then
       Exit;

    if Typ.IsRecord then
       Result := ReadRecord(JSON)

    else if Typ.IsInstance then begin
       if JSon.Cast.DataType=dtNull then begin
         exit;
       end else begin
         Obj := nil;
         if (Source.TypeInfo<>nil) and (Source.TypeInfo.Kind=TTypeKind.tkClass) then
           Obj := Source.AsObject;

         if Obj<>nil then
           Result := Obj else
         begin

           if Typ.AsInstance.MetaclassType.InheritsFrom(Exception) then
           begin
             Method := GetExceptionConstructor(Typ);
             Result := Method.Invoke(Typ.AsInstance.MetaclassType, ['']);
           end else begin
             Method := Typ.GetMethod('Create');
             Params := Method.GetParameters;
             if Length(Params)=0 then
             begin
               Result := Method.Invoke(Typ.AsInstance.MetaclassType, []);
             end else begin
               if (Length(Params)=1) and (TRttiParameter(Params[0]).ParamType.Handle.Kind=tkClass) then
               begin
                 Result := Method.Invoke(Typ.AsInstance.MetaclassType, [nil]);
               end else
                 raise ERioException.Create('Invalid constructor');
             end;
           end;
         end;

         if Assigned(Context) and not IsGarbageCollectorIgnoreClass(Result.AsObject.ClassType) then
           Context.Add(Result.AsObject);
         TSerializeParse.WriteObject(Result.AsObject, JSON);
       end;

    end else if Typ.Handle = TypeInfo(TDateTime) then begin
       PDateTime(Result.GetReferenceToRawData)^ := JSON.Cast.AsDateTime

    end else if Typ.Handle = TypeInfo(TDate) then begin
       PDate(Result.GetReferenceToRawData)^ := JSON.Cast.AsDate

    end else if Typ.Handle = TypeInfo(TTime) then begin
       PTime(Result.GetReferenceToRawData)^ := JSON.Cast.AsTime

    end else if Typ.Handle = TypeInfo(Boolean) then begin
       PBoolean(Result.GetReferenceToRawData)^ := JSON.Cast.AsBoolean

    end else begin
       case Typ.TypeKind of
         tkInteger:
            PInteger(Result.GetReferenceToRawData)^ := Integer(JSON.Cast.AsInteger);

         tkVariant:
            PVariant(Result.GetReferenceToRawData)^ := JSON.Cast.AsVariant;

         tkFloat:
            PDouble(Result.GetReferenceToRawData)^ := JSON.Cast.AsFloat;

         tkInt64:
            PInt64(Result.GetReferenceToRawData)^ := JSON.Cast.AsInteger;

         tkString:
           {$IFDEF NEXTGEN}
            PString(Result.GetReferenceToRawData)^ := JSON.Cast.AsString;
           {$ELSE}
            PAnsiString(Result.GetReferenceToRawData)^ := AnsiString(JSON.Cast.AsString);
           {$ENDIF}

         tkDynArray, tkArray: begin
            _Array := JSON.AsArray;
            TSerializeParse.WriteMember<IJSONArray, Integer>(
                                Result.GetReferenceToRawData,
                                0,
                                Typ.Handle,
                                Typ,
                                _Array, nil);
         end;

         tkUString:
            PString(Result.GetReferenceToRawData)^ := JSON.Cast.AsString;

    tkInterface:
      begin
         if Typ.Handle.Name = 'ISuperObject' then
            Result :=  TValue.From<ISuperObject>(JSON)
         else if Typ.Handle.Name = 'ISuperArray' then
            Result :=  TValue.From<ISuperArray>(JSON.AsArray);
      end;
      end;
    end;
  except
    Ctx.Free;
    raise;
  end;
end;

class destructor TSerializeParse.Destroy;
begin
  FGenericsCache.Free;
  FreeAndNil(SyncObj);
  FreeAndNil(GarbageCollectorIgnoreClasses);
end;

class procedure TSerializeParse.Enter;
begin
  MonitorEnter(SyncObj);
end;

class function TSerializeParse.GetAttribute(AttributeType: TAttributeClass; Attributes: TArray<TCustomAttribute>): TCustomAttribute;
var
  Attr: TCustomAttribute;
begin
  for Attr in Attributes do
      if Attr is AttributeType then
         Exit(Attr);
  Result := Nil;
end;

class function TSerializeParse.GetGenericsCreateArgs(Cls: TRttiType): TArray<TValue>;
var
  Info: TGenericsInfo;
begin
  SetLength(Result, 0);
  if FGenericsCache.TryGetValue(Cls.AsInstance.MetaclassType, Info) then
     Result := Info.CreateArgs
  else
  if Cls.AsInstance.MetaclassType.InheritsFrom(TStringStream) then
  begin
     SetLength(Result, 3);
     Result[0] := TValue.From<String>('');
     Result[1] := TValue.From<TEncoding>(TEncoding.UTF8);
     Result[2] := TValue.From<Boolean>(True)
  end;

end;

class function TSerializeParse.GetGenericType(Cls: TClass): TGenericsType;
var
  Temp: String;
begin
  Temp := Cls.ClassName;
  if Copy(Temp, 1, 6) = 'TList<' then
     Result := gtList
  else if Copy(Temp, 1, 12) = 'TObjectList<' then
     Result := gtObjectList
  else
     Result := gtNil
end;

{$WARNINGS OFF}
class function TSerializeParse.GetMemberType(Member: TRttiObject; const GetArray: Boolean; ArrayRawData : Pointer): TRttiType;
begin
  if Member is TRttiProperty  then begin
     Result := TRttiProperty(Member).PropertyType;
     if GetArray and (ArrayRawData <> Nil) then
        if Result is TRttiArrayType then
           Result := TRttiArrayType(Result).ElementType
        else
           Result := TRttiDynamicArrayType(Result).ElementType;

  end else if Member is TRttiField then begin
     Result := TRttiField(Member).FieldType;
     if GetArray and (ArrayRawData <> Nil) then
        if Result is TRttiArrayType then
           Result := TRttiArrayType(Result).ElementType
        else
           Result := TRttiDynamicArrayType(Result).ElementType;

  end else if Member is TRttiDynamicArrayType then begin
     Result := TRttiDynamicArrayType(Member).ElementType

  end else if Member is TRttiArrayType then begin
     Result := TRttiArrayType(Member).ElementType

  end;
end;
{$WARNINGS ON}

class function TSerializeParse.GetMemberTypeInfo(
  Member: TRttiObject; const GetArray: Boolean; ArrayRawData : Pointer): PTypeInfo;
begin
  Result := GetMemberType(Member, GetArray, ArrayRawData).Handle
end;

class function TSerializeParse.GetREVAL(const Attributues: TArray<TCustomAttribute>): REVAL;
begin
  Result := REVAL(GetAttribute(REVAL, Attributues));
end;

class function TSerializeParse.PropGetterType(Prop: TRttiProperty): TPropertyGetterType;
var
  Getter: Pointer;
begin
  Result := pgtField;
  if Prop is TRttiInstanceProperty then begin
     Getter := TRttiInstanceProperty(Prop).PropInfo^.GetProc;
     if (IntPtr(Getter) and PROPSLOT_MASK) <> PROPSLOT_FIELD then
        Exit(pgtMethod);
  end;
end;

class function TSerializeParse.GetValue<Typ>(Data: Pointer;
  Member: TRttiObject; MIdx: Typ; ArrayRawData : Pointer): TValue;
begin
  if (TypeInfo(Typ) = TypeInfo(Integer) ) and ( GetMemberTypeInfo(Member, False, ArrayRawData).Kind in [tkDynArray, tkArray] ) then
      Result := GetValue<String>(ArrayRawData, Member, '', ArrayRawData).GetArrayElement(PInteger(@MIdx)^)

  else if Member is TRttiProperty  then begin
     if (TRttiProperty(Member).PropertyType.Handle.Kind = tkDynArray) and (PropGetterType(TRttiProperty(Member)) = pgtMethod) then begin
        TValue.Make(Nil, TRttiProperty(Member).PropertyType.Handle, Result);
        Exit;
     end;
     Result := TRttiProperty(Member).GetValue(Data)

  end else if Member is TRttiField then
     Result := TRttiField(Member).GetValue(Data)

  else if Member is TRttiDynamicArrayType then begin
     TValue.Make(ArrayRawData, TRttiDynamicArrayType(Member).Handle, Result);
     Result := Result.GetArrayElement(PInteger(@MIdx)^);
  end;
end;

class function TSerializeParse.IsCollection(Cls: TRttiType): Boolean;
begin
  if Cls = Nil then Exit(False);
  Result := Cls.AsInstance.MetaclassType.InheritsFrom(TCollection);
end;

class function TSerializeParse.IsCollection(Cls: TClass): Boolean;
begin
  with TRttiContext.Create do
    try
      Result := IsCollection(GetType(Cls));
    finally
      Free;
    end;
end;

class function TSerializeParse.IsDisabled(const Attributes: TArray<TCustomAttribute>): Boolean;
begin
  Result := GetAttribute(DISABLE, Attributes) <> Nil;
end;

class function TSerializeParse.IsDisabledRead(const Attributes: TArray<TCustomAttribute>): Boolean;
begin
  Result := GetAttribute(DISABLEREAD, Attributes) <> Nil;
end;

class function TSerializeParse.IsDisabledWrite(const Attributes: TArray<TCustomAttribute>): Boolean;
begin
  Result := GetAttribute(DISABLEWRITE, Attributes) <> Nil;
end;

class function TSerializeParse.IsGarbageCollectorIgnoreClass(
  Value: TClass): Boolean;
begin
  Result := GarbageCollectorIgnoreClasses.IndexOf(Value)>=0;
end;

class function TSerializeParse.IsGenerics(Cls: TClass): Boolean;
var
  Info: TGenericsInfo;
  ctx: TRttiContext;
  typ: TRttiType;
begin
  if FGenericsCache.TryGetValue(Cls, Info) then
     Result := Info.IsGeneric
  else
  begin
     Result := False;
     ctx := TRttiContext.Create;
     try
        typ := ctx.GetType(Cls);
        if typ <> Nil then
           Result := IsGenerics(typ)
     finally
       ctx.Free;
     end;
  end;
end;

class procedure TSerializeParse.Leave;
begin
  MonitorExit(SyncObj);
end;

class function TSerializeParse.IsGenerics(Cls: TRttiType): Boolean;
var
  C: TClass;
  Mtd: TRttiMethod;
  Info: TGenericsInfo;
  Gt: TGenericsType;
begin
  Result := False;
  C := Cls.AsInstance.MetaclassType;
  if FGenericsCache.TryGetValue(C, Info) then
     Exit(Info.IsGeneric);

  if C.UnitName = GenericsUnit then begin
     Gt := GetGenericType(C);
     if Gt in [gtList, gtObjectList] then begin
        Mtd := Cls.GetMethod('First');
        if (Mtd <> Nil) and (Mtd.MethodKind = mkFunction) then begin // TList<> or TObjectList<>
           Info := TGenericsInfo.Create(C, True, Mtd.ReturnType);
           if Gt = gtObjectList then begin
              SetLength(Info.CreateArgs, 1);
              Info.CreateArgs[0] := True;
           end;
           FGenericsCache.Add(C, Info);
           Exit(True);
        end
     end;
  end;
end;

class function TSerializeParse.ObjectConstructor(
  Instance: TClass): TObject;
var
  Ctx: TRttiContext;
  Typ: TRttiType;
  Mtd: TRttiMethod;
  function InEncoding(List: TArray<TRttiParameter>): Boolean;
  var
    I: Integer;
  begin
     if Length(List) <> 3 then Exit(False);
     for I := 0 to High(List) do
         if (List[I].ParamType.TypeKind = tkClass) and (List[I].ParamType.AsInstance.MetaclassType.InheritsFrom(TEncoding)) then
             Exit(True);
     Result := False;
  end;
begin
  Ctx := TRttiContext.Create;
  try
    Typ := Ctx.GetType(Instance);
    Mtd := nil;
    {$IFNDEF Android or IOS}
      if Instance.InheritsFrom(TStringStream) then begin
        for Mtd in Typ.GetMethods do
           if (CompareText(Mtd.Name, 'Create') = 0) and InEncoding(Mtd.GetParameters) then
              Break;
       Assert(Assigned(Mtd));
    end
    else
    {$ENDIF}
      Mtd := Typ.GetMethod('Create');

    Result := Mtd.Invoke(Instance, GetGenericsCreateArgs(Typ)).AsObject;
    if Assigned(Context) and not IsGarbageCollectorIgnoreClass(Result.ClassType) then
      Context.Add(Result);
  finally
    Ctx.Free;
  end;
end;

class function TSerializeParse.ObjectConstructorParamCount(
  Instance: TClass): Integer;
var
  Ctx: TRttiContext;
  Typ: TRttiType;
  Mtd: TRttiMethod;
begin
  Result := -1;
  Ctx := TRttiContext.Create;
  try
    Typ := Ctx.GetType(Instance);
    if IsGenerics(Typ) then
       Exit(0);
    if not Assigned(Typ) then Exit;
    Mtd := Typ.GetMethod('Create');
    if not Assigned(Mtd) then Exit;
    Result := Length( Mtd.GetParameters );
  finally
    Ctx.Free;
  end;
end;

{$ifdef MSWindows}

procedure SaveToStream(ADataSet : TCustomADODataSet; Stream: TStream);
var
   AStream:_Stream;
   V:OLEVariant;
   P:Pointer;
begin
   Stream.Size :=0;
   if Assigned(ADataSet.Recordset) then
   begin
     AStream:=CoStream.Create;
     OLEVariant(ADataSet.Recordset).Save(AStream, adPersistADTG);
     AStream.Position:=0;
     V:=AStream.Read(AStream.Size);
     P:=VarArrayLock(V);
     try
       Stream.Size:=VarArrayHighBound(V,1)+1;
       Stream.Write(P^, Stream.Size);
     finally
       VarArrayUnLock(V);
     end;
   end;
end;

class procedure TSerializeParse.ReadAdoDataSet(ADataSet: TCustomADODataSet;
  IResult: IJSONAncestor);
var
  MS : TMemoryStream;
begin
  MS := TMemoryStream.Create;
  try
    SaveToStream(ADataSet, MS);
    ReadStream(MS, IResult);
  finally
    FreeAndNil(MS);
  end;
end;
{$endif}

class procedure TSerializeParse.ReadCollection(ACollection: TCollection; IResult: ISuperArray);
var
  I: Integer;
  Item: TCollectionItem;
begin
  for I := 0 to ACollection.Count - 1 do
  begin
    Item := ACollection.Items[I];
    if Item <> Nil then
       ReadObject(Item, IResult.O[I])
  end;
end;

class procedure TSerializeParse.ReadGeneric(AObject: TObject; IResult: ISuperArray);
var
  I, Len: Integer;
  Info: TGenericsInfo;
  Item: TObject;
begin
  Info := FGenericsCache[AObject.ClassType];
  Len := Info.Count(AObject);
  for I := 0 to Len - 1 do
  begin
    Item := Info.Item(AObject, I);
    if Item <> Nil then
       ReadObject(Item, IResult.O[I])
  end;
end;

class procedure TSerializeParse.ReadMember<T, Typ>(Member: Typ; RType: PTypeInfo; MemberValue: TValue; IJsonData: IBaseJSON<T, Typ>);
var
  I: Integer;
  SubVal: TValue;
  Obj: TObject;
begin
  if MemberValue.IsEmpty and not (RType.Kind in [tkArray, tkDynArray]) then
     IJSONDATA.Null[Member] := jNull
  else
  if RType = TypeInfo(TDateTime) then
     IJSonData.D[Member] := MemberValue.AsType<TDateTime>
  else
  if RType = TypeInfo(TDate) then
     IJSONData.Date[Member] := MemberValue.AsType<TDate>
  else
  if RType = TypeInfo(TTime) then
     IJsonData.Time[Member] := MemberValue.AsType<TTime>
  else
  case RType.Kind of
    tkInteger:
       IJSonData.I[Member] := MemberValue.AsInteger;

    tkInt64:
       IJSonData.I[Member] := MemberValue.AsInt64;

    tkChar, tkString, tkWChar, tkLString, tkWString, tkUString:
       IJSonData.S[Member] := MemberValue.AsString ;

    tkEnumeration:
       if MemberValue.TypeInfo = TypeInfo(Boolean) then
          IJsonData.B[Member] := Boolean( MemberValue.AsOrdinal )
       else
          IJsonData.I[Member] := MemberValue.AsOrdinal;

    tkFloat:
       IJsonData.F[Member] := MemberValue.AsExtended;

    tkSet:
       ReadSet(MemberValue, IJsonData.A[Member]);

    tkClass, tkPointer:
       if MemberValue.IsObject and (MemberValue.AsObject <> Nil) then
       begin
          Obj := MemberValue.AsObject;
          if Obj is TStream then begin
             IJSONData.S[Member] := '';
             ReadStream(TStream(Obj), IJSONData.Ancestor[Member])
          end else if IsGenerics(Obj.ClassType) then
             ReadGeneric(Obj, IJSonData.A[Member])
          else if IsCollection(Obj.ClassType) then
             ReadCollection(Obj as TCollection, IJSONData.A[Member])
          else
             ReadObject(Obj, IJSonData.O[Member]);
       end;

    tkVariant:
       if TypeInfo(Typ) = TypeInfo(String) then
          ReadVariantOfObject(MemberValue.AsVariant, PString(@Member)^, ISuperObject(IJsonData))
       else
       if TypeInfo(Typ) = TypeInfo(Integer) then
          ReadVariantOfArray(MemberValue.AsVariant, ISuperArray(IJsonData) );

    tkArray, tkDynArray:
       if not MemberValue.IsArray then
          IJSONDATA.Null[Member] := jNull
       else begin
          IJsonData.A[Member];
          with MemberValue do
              for I := 0 to GetArrayLength - 1 do begin
                  SubVal := GetArrayElement(I);
                  ReadMember<IJSONArray, Integer>( I, SubVal.TypeInfo, SubVal, IJsonData.A[Member]);
              end;
       end;

    tkRecord:
       ReadRecord(MemberValue.TypeInfo, MemberValue.GetReferenceToRawData, IJSonData.O[Member]);

    tkInterface:
      if (TypeInfo(ISuperObject) = MemberValue.TypeInfo) then
         IJsonData.O[Member] := MemberValue.AsType<ISuperObject>.Clone
      else
      if (TypeInfo(ISuperArray) = MemberValue.TypeInfo) then
         IJsonData.A[Member] := MemberValue.AsType<ISuperArray>.Clone;

  end;
end;

class procedure TSerializeParse.ReadSet(Val: TValue;  IJsonData: ISuperArray);
var
  S: TIntegerSet;
  I: Integer;
begin
  Integer(S) := TValueData(Val).FAsULong;
  for I := 0 to SizeOf(Integer) * 8 - 1 do
    if I in S then
       IJsonData.Add(I);
end;


function Base64Encode(const Bytes: TBytes): String;
begin
  Result := TNetEncoding.Base64.EncodeBytesToString(Bytes);
end;

class procedure TSerializeParse.ReadStream(AStream: TStream; IResult: IJSONAncestor);
var
  ByteArray: TBytes;
begin
  SetLength(ByteArray, AStream.Size);
  AStream.Position := 0;
  AStream.Read(ByteArray[0], AStream.Size);
  (IResult as TJSONString).Value := TNetEncoding.Base64.EncodeBytesToString(ByteArray);
end;

class procedure TSerializeParse.ReadTValueOfArray(Val: TValue;
  IJsonData: ISuperArray);
begin

end;

class procedure TSerializeParse.ReadVariantOfArray(Val: Variant; IJsonData: ISuperArray);
begin
   IJSonData.Add(Val);
end;

class procedure TSerializeParse.ReadVariantOfObject(Val: Variant; const Name: String; IJsonData: ISuperObject);
begin
  IJsonData.SetData(Name, Val);
end;



class function TSerializeParse.Serialize(Value: TValue): ISuperObject;
var
  Ctx: TRttiContext;
  Typ: TRttiType;
  I: Integer;
  SubVal: TValue;
  _Array: ISuperArray;
begin
  Ctx := TRttiContext.Create;
  try
    Typ := Ctx.GetType(Value.TypeInfo);
    if not Assigned(Typ) then Exit(SO);

    if Typ.IsRecord then begin
       Result := TSuperObject.Create;
       TSerializeParse.ReadRecord(Value.TypeInfo, Value.GetReferenceToRawData, Result)

    end else if Typ.IsInstance then begin
      if Value.AsObject<>nil then
      begin
        Result := TSuperObject.Create;
        TSerializeParse.ReadObject(Value.AsObject, Result);
      end else begin
        Result := TSuperObject.CreateCasted(TJSONNull.Create(True));
      end;

    end else if Typ.TypeKind = tkInterface then begin
       if Typ.Handle = TypeInfo(ISuperObject) then
          Result := Value.AsType<ISuperObject>
       else if Typ.Handle = TypeInfo(ISuperArray) then
          Result := TSuperObject.CreateCasted(Value.AsType<ISuperArray>.Self)

    end else if Typ.Handle = TypeInfo(TDateTime) then begin
       Result := TSuperObject.CreateCasted(TJSONDateTime.Create(Value.AsExtended));

    end else if Typ.Handle = TypeInfo(TDate) then begin
       Result := TSuperObject.CreateCasted(TJSONDate.Create(Value.AsExtended));

    end else if Typ.Handle = TypeInfo(TTime) then begin
       Result := TSuperObject.CreateCasted(TJSONTime.Create(Value.AsExtended));

    end else if Typ.Handle = TypeInfo(Boolean) then begin
       Result := TSuperObject.CreateCasted(TJSONBoolean.Create(Value.AsBoolean));

    end else begin
       case Typ.TypeKind of
         tkInteger:
            Result := TSuperObject.CreateCasted(TJSONInteger.Create(Int64(Value.AsInteger)));

         tkVariant:
            Result := TSuperObject.CreateCasted(TJSONVariant.Create(Value.AsVariant));

         tkFloat:
            Result := TSuperObject.CreateCasted(TJSONFloat.Create(Value.AsExtended));

         tkInt64:
            Result := TSuperObject.CreateCasted(TJSONInteger.Create(Value.AsInt64));

         tkString:
            Result := TSuperObject.CreateCasted(TJSONString.Create(Value.AsString));

         tkDynArray, tkArray: begin
            Result := TSuperObject.CreateCasted(TJSONArray.Create);
            _Array := Result.AsArray;
            for I := 0 to Value.GetArrayLength - 1 do begin
                SubVal := Value.GetArrayElement(I);
                TSerializeParse.ReadMember<IJSONArray, Integer>(
                                I,
                                SubVal.TypeInfo,
                                SubVal,
                                _Array);
            end;
         end;

         tkUString:
            Result := TSuperObject.CreateCasted(TJSONString.Create(Value.AsString));
       end;

    end;
  except
    Ctx.Free;
    raise;
  end;
end;

class procedure TSerializeParse.SetValue<Typ>(var Data: Pointer; Member: TRttiObject; MIdx: Typ; Val: TValue; ArrayRawData : Pointer);
var
  RVal: REVAL;
  TI : PTypeInfo;
  Vl : TValue;
begin
  if (TypeInfo(Typ) = TypeInfo(Integer) ) then
      case GetMemberTypeInfo(Member, False, ArrayRawData).Kind of
         tkArray: begin
             Val.ExtractRawData(Data);
             Exit;
         end;

         tkDynArray: begin
             GetValue<String>(ArrayRawData, Member, '',  ArrayRawData).SetArrayElement(PInteger(@MIdx)^, Val);
             Exit;
         end;
      end;

  if Member is TRttiProperty  then begin
     RVal := GetREVAL(TRttiProperty(Member).GetAttributes);
     if (RVal <> Nil) and (RVal.CheckEQ(Val)) then
         Val := TValue.FromVariant(RVal.Value);
     TRttiProperty(Member).SetValue(Data, Val)

  end else if Member is TRttiField then begin
       RVal := GetREVAL(TRttiProperty(Member).GetAttributes);
       if (RVal <> Nil) and (RVal.CheckEQ(Val)) then
           Val := TValue.FromVariant(RVal.Value);
       TRttiField(Member).SetValue(Data, Val);

  end else begin
      if Val.IsObject then
         PPointer(Data)^ := Val.AsObject
      else
      begin
         TI := GetMemberTypeInfo(Member, False, ArrayRawData);
         case TI.Kind of
           tkUString : PString(Data)^ := PString(Val.GetReferenceToRawData)^;
{$ifdef MSWindows}
           tkLString : PAnsiString(Data)^ := PAnsiString(Val.GetReferenceToRawData)^;
           tkWString : PWideString(Data)^ := PString(Val.GetReferenceToRawData)^;
           tkString :
              begin
                Val.TryCast(TI, Vl);
                move(Vl.GetReferenceToRawData^, Data^, TI.TypeData.MaxLength);
              end
{$endif}
           else
             move(Val.GetReferenceToRawData^, Data^, Val.DataSize);
         end;

      end;
  end;

end;

{$ifdef MSWindows}

procedure LoadFromStream(ADataSet: TCustomADODataSet; Stream: TStream);
var
   AR:_Recordset;
begin
   if Stream.Size>0 then
   begin
     AR:=_Recordset(CoRecordset.Create);
     Stream.Position:=0;
     AR.Open(TStreamAdapter.Create(Stream) as IUnknown,EmptyParam,adOpenUnspecified, adLockUnspecified, -1);
     ADataSet.Recordset:=AR;
   end;
end;

class procedure TSerializeParse.WriteAdoDataSet(ADataSet: TCustomADODataSet;
  IResult: IJSONAncestor);
var
  MS : TMemoryStream;
begin
  MS := TMemoryStream.Create;
  try
    WriteStream(MS, IResult);
    LoadFromStream(ADataSet, MS);
  finally
    FreeAndNil(MS);
  end;
end;
{$endif}

class procedure TSerializeParse.WriteCollection(ACollection: TCollection; IData: ISuperArray);
var
  ItemType: TRttiType;
  Item: TCollectionItem;
  JMembers: IMember;
begin
  with TRttiContext.Create do
    try
      ItemType := GetType(ACollection.ItemClass)
    finally
      Free;
    end;

  if ItemType = Nil then
     raise ESerializeError.CreateFmt('Unknown collection item type (%s).', [ACollection.ItemClass.ClassName]);

  for JMembers in IData do
      if JMembers.DataType <> dtObject then
         Continue
      else begin
         Item := ACollection.Add;
         WriteMembers(Item, ItemType, JMembers.AsObject);
      end;
end;

class procedure TSerializeParse.WriteGeneric(AObject: TObject; IData: ISuperArray);
var
  Info: TGenericsInfo;
  Item: TObject;
  JMembers: IMember;
begin
  if IData.DatatYpe = dtNil then
    Exit;

  Info := FGenericsCache[AObject.ClassType];
  for JMembers in IData do
      if JMembers.DataType <> dtObject then
         Continue
      else
      begin
         Item := ObjectConstructor(Info.Typ.AsInstance.MetaclassType);
         WriteMembers(Item, Info.Typ, JMembers.AsObject);
         Info.AddVal(AObject, Item);
      end;
end;

class procedure TSerializeParse.WriteMember<T, Typ>(Data: Pointer; Member: Typ;
  RType: PTypeInfo; MemberValue: TRttiObject; IJsonData: IBaseJSON<T, Typ>; ArrayRawData : Pointer);
var
  I: Integer;
  J: NativeInt;
  P: Pointer;
  V: Variant;
  SubVal: TValue;
  SubArr: ISuperArray;
  DataType: TDataType;
  Obj: TObject;
  Ancestor: IJSONAncestor;

begin
  if not IJsonData.Contains(Member) then
     Exit;

  if (RType = TypeInfo(TDateTime)) or (RType = TypeInfo(TDate)) or (RType = TypeInfo(TTime)) then
  begin
    Ancestor := IJSONData.Ancestor[Member];
    if not (Ancestor.DataType in [dtNull, dtString]) then
       SetValue<Typ>(Data, MemberValue, Member, TValue.From<TDateTime>(Ancestor.AsVariant), ArrayRawData)
  end
  else
  case RType.Kind of
    tkInteger:
       SetValue<Typ>(Data, MemberValue, Member, Integer(IJSonData.I[Member]), ArrayRawData);

    tkInt64:
       SetValue<Typ>(Data, MemberValue, Member, IJSonData.I[Member], ArrayRawData);

    tkChar,  tkWChar:
       if IJsonData.S[Member] > '' then
          SetValue<Typ>(Data, MemberValue, Member, TValue.From<Char>(IJSonData.S[Member]{$IFDEF XE2UP}.Chars[CharIndex]{$ELSE}[CharIndex]{$ENDIF}), ArrayRawData);

    tkString, tkWString, tkUString, tkLString:
       SetValue<Typ>(Data, MemberValue, Member, IJSonData.S[Member], ArrayRawData);

    tkEnumeration:
       if GetMemberTypeInfo(MemberValue, true, ArrayRawData) = TypeInfo(Boolean) then
       begin
          SetValue<Typ>(Data, MemberValue, Member, IJSONData.B[Member],ArrayRawData);
       end
       else
       begin
          TValue.Make(IJSONData.I[Member], GetMemberTypeInfo(MemberValue, true, ArrayRawData), SubVal );
          SetValue<Typ>(Data, MemberValue, Member, SubVal, ArrayRawData);
       end;


    tkFloat:
       SetValue<Typ>(Data, MemberValue, Member, IJsonData.F[Member], ArrayRawData);

    tkSet:
       WriteSet(Data, MemberValue, IJsonData.A[Member]);

    tkClass:
       begin
          if not IJSonData.Ancestor[Member].IsNull  then
          if CheckObject<Typ>(Data, MemberValue, Member, Obj, ArrayRawData) then
             if (Obj is TStream) then begin
                if IJSONData.Null[Member] = jAssigned then
                   WriteStream(TStream(Obj), IJSonData.Ancestor[Member])
             end else if IsGenerics(Obj.ClassType) then
                WriteGeneric(Obj, IJSONData.A[Member])
             else if IsCollection(Obj.ClassType) then
                WriteCollection(Obj as TCollection, IJSONData.A[Member])
             else begin
                WriteObject(Obj, IJSonData.O[Member]);
             end;
       end;

    tkVariant:
       begin
         V := IJSONData.V[Member];
         if not VarIsNull(V) then
         begin
            TValue.Make(@V, GetMemberTypeInfo(MemberValue, True, ArrayRawData), SubVal);
            SetValue<Typ>(Data, MemberValue, Member, SubVal, ArrayRawData);
         end;
       end;

    tkDynArray, tkArray:
       begin
         if IJSonData.Null[Member] = jAssigned then
         begin
             DataType := IJSONData.DataType;
             if DataType = dtArray then begin
                SubArr := IJSONData.AsArray;
                J := IJsonData.AsArray.Length;
                if RType.Kind = tkDynArray then
                   DynArraySetLength(PPointer(Data)^, RType, 1, @J);
                TValue.Make(Data, Rtype, SubVal);

             end else begin
                J := IJSonData.A[Member].Length;
                SubVal := GetValue<Typ>(Data, MemberValue, Member, Data);
                if RType.Kind = tkDynArray then begin
                   DynArraySetLength(PPointer(SubVal.GetReferenceToRawData)^, SubVal.TypeInfo, 1, @J);
                   if (MemberValue is TRttiProperty) and (PropGetterType(TRttiProperty(MemberValue)) = pgtMethod) then begin
                      WriteMember<IJSONArray, Integer>(SubVal.GetReferenceToRawData,
                                          0,
                                          RType,
                                          TRttiProperty(MemberValue).PropertyType,
                                          IJSONData.A[Member], Data);
                      SetValue<String>(Data, MemberValue,'', SubVal, Data );
                      Exit;

                   end else
                      SetValue<String>(Data, MemberValue,'', SubVal, Data );

                end;
             end;

             for I := 0 to J-1 do begin
                 if DataType <> dtArray then
                    SubArr := IJSONData.A[Member];
                 WriteMember<IJSONArray, Integer>
                            (SubVal.GetReferenceToRawArrayElement(I),
                             I,
                             GetMemberTypeInfo(MemberValue, True, Data),
                             MemberValue,
                             SubArr, Data);
             end;

             if DataType = dtArray then
                SubVal.ExtractRawData(Data)
             else SetValue<String>(Data, MemberValue,'', SubVal, Data );
         end;
       end;

    tkRecord:
       begin
         if (MemberValue.ClassType = TRttiDynamicArrayType) or (MemberValue.ClassType = TRttiArrayType) then
            WriteRecord(GetMemberTypeInfo(MemberValue, True, ArrayRawData), Data, IJSonData.O[Member])
         else begin
            P := IValueData(TValueData( GetValue<Typ>(Data, MemberValue, Member, ArrayRawData) ).FValueData).GetReferenceToRawData;
            WriteRecord(GetMemberTypeInfo(MemberValue, True, ArrayRawData), P, IJSonData.O[Member]);
            TValue.Make(P, GetMemberTypeInfo(MemberValue, True, ArrayRawData), SubVal);
            SetValue<Typ>(Data, MemberValue, Member, SubVal, ArrayRawData );
         end;
       end;

    tkInterface:
       if (TypeInfo(ISuperObject) = GetMemberTypeInfo(MemberValue, True, ArrayRawData)) And (IJsonData.Ancestor[Member].DataType = dtObject) then
           SetValue<Typ>(Data, MemberValue, Member, TValue.From<ISuperObject>(IJsonData.O[Member].Clone), ArrayRawData)
       else
       if (TypeInfo(ISuperArray) = GetMemberTypeInfo(MemberValue, True, ArrayRawData)) And (IJsonData.Ancestor[Member].DataType = dtArray) then
           SetValue<Typ>(Data, MemberValue, Member, TValue.From<ISuperArray>(IJsonData.A[Member].Clone), ArrayRawData);
  end;
end;

class procedure TSerializeParse.GetAliasName(const Attributes: TArray<TCustomAttribute>; var Result: String);
var
  Attr: Alias;
begin
  Attr := Alias(GetAttribute(Alias, Attributes));
  if Assigned(Attr) then
     Result := Attr.Name;
end;

class procedure TSerializeParse.WriteMembers(Data: Pointer; aType: TRttiType;
  IJsonData: ISuperObject);
var
  Prop: TRttiProperty;
  Field: TRttiField;
  MemberName: String;
begin
  for Prop in aType.GetProperties do
      if Prop.PropertyType <> Nil then
      begin
         if not (Prop.Visibility in TSerializeParseOptions.Visibilities) then Continue;
         MemberName := Prop.Name;
         if IsDisabled(Prop.GetAttributes) or IsDisabledRead(Prop.GetAttributes) then
            Continue;
         GetAliasName(Prop.GetAttributes, MemberName);
         WriteMember<IJSONObject, String>(Data, MemberName, Prop.PropertyType.Handle, Prop, IJSonData, nil);
      end;
  for Field in aType.GetFields do
      if Field.FieldType <> Nil then
      begin
         if not (Field.Visibility in TSerializeParseOptions.Visibilities) then Continue;
         MemberName := Field.Name;
         if IsDisabled(Field.GetAttributes) or IsDisabledRead(Field.GetAttributes) then
            Continue;
         GetAliasName(Field.GetAttributes, MemberName);
         WriteMember<IJSONObject, String>(Data, MemberName, Field.FieldType.Handle, Field, IJSonData, nil);
      end;
end;

class procedure TSerializeParse.WriteObject(AObject: TObject;
  IData: ISuperObject);
var
  Ctx: TRttiContext;
  Typ: TRttiType;
begin
  if AObject is TStream then begin
     WriteStream(TStream(AObject), IData.Ancestor['stream']);
     Exit;
  end;

{$ifdef MSWINDOWS}
  if AObject is TCustomADODataSet then begin
     WriteAdoDataSet(TCustomADODataSet(AObject), IData.Ancestor['ADODataSet']);
     Exit;
  end;
{$endif}

  Ctx := TRttiContext.Create;
  try
    Typ := Ctx.GetType(AObject.ClassType);
    if (not Assigned(Typ)) or (IData.DataType = dtNil) then Exit;
    WriteMembers(AObject, Typ, IData);
  finally
    Ctx.Free;
  end;
end;

class procedure TSerializeParse.WriteRecord(Info: PTypeInfo; ARecord: Pointer;
  IData: ISuperObject);
var
  Ctx: TRttiContext;
  Typ: TRttiType;
begin
  Ctx := TRttiContext.Create;
  try
    Typ := Ctx.GetType(Info);
    if (not Assigned(Typ)) or (IData.DataType = dtNil) then
      Exit;
    WriteMembers(ARecord, Typ, IData);
  finally
    Ctx.Free;
  end;
end;

class procedure TSerializeParse.WriteRecordEx<T>(Rec: T;
  IData: ISuperObject);
begin
   with TValue.From<T>(Rec) do
        WriteRecord(TypeInfo, GetReferenceToRawData, IData);
end;

class procedure TSerializeParse.WriteSet(Data: Pointer; Member: TRttiObject;
  IJSONData: ISuperArray);
var
  Sets: TIntegerSet;
  I: Integer;
  Val: TValue;
begin
  Sets := [];
  for I := 0 to IJSONData.Length -1 do
      Include(Sets, IJSONData.I[I]);
  TValue.Make(Integer(Sets), GetMemberTypeInfo(Member, True, nil), Val);
  SetValue<String>(Data, Member, '', Val, nil);
end;

function Base64Decode(const EncodedText: string): TBytesStream;
begin
  Result := TBytesStream.Create(TNetEncoding.Base64.DecodeStringToBytes(EncodedText));
end;

class procedure TSerializeParse.WriteStream(AStream: TStream; IData: IJSONAncestor);
var
  Setter: TBytesStream;
begin
  Setter := Base64Decode((IData as TJSONString).Value);
  try
    Setter.Position := 0;
    AStream.CopyFrom(Setter, Setter.Size);
  finally
    Setter.Free;
  end;
end;


{ TSerializeParse.TContext }

{function IsValidClass( Cls: TClass ): Boolean;
var
    i: Integer;
begin
    for i := 0 to 99 do begin
        Result := ( Cls = TObject ); // note that other modules may have a different root TObject!
        if Result then Exit;
        if IsBadReadPtr( Cls, sizeof( Pointer ) ) then Break;
        if IsBadReadPtr( Pointer( Integer( Cls ) + vmtParent ), sizeof( Pointer ) ) then Break;
        Cls := Cls.ClassParent;
    end;
    Result := False;
end;

function IsValidObject( Obj: TObject ): Boolean;
begin
    Result := not IsBadReadPtr( Obj, sizeof( Pointer ) ) and IsValidClass( Obj.ClassType ) and not IsBadReadPtr( Obj, Obj.InstanceSize );
end;}

procedure TSerializeParse.TContext.Notify(const Value: TObject;
  Action: TCollectionNotification);
begin
  if OwnsObjects and (Action = cnRemoved) then
    try
      Value.DisposeOf;
    except
    end;
end;


function GetShortStringString(const ShortStringPointer: PByte): string;
var
  ShortStringLength: Byte;
  FirstShortStringCharacter: MarshaledAString;
  ConvertedLength: Cardinal;
  UnicodeCharacters: array[Byte] of Char; // cannot be more than 255 characters, reserve 1 character for terminating null
begin
  if not Assigned(ShortStringPointer) then
    Result := ''
  else
  begin
    ShortStringLength := ShortStringPointer^;
    if ShortStringLength = 0 then
      Result := ''
    else
    begin
      FirstShortStringCharacter := MarshaledAString(ShortStringPointer+1);
      ConvertedLength := UTF8ToUnicode(
          UnicodeCharacters,
          Length(UnicodeCharacters),
          FirstShortStringCharacter,
          ShortStringLength
        );
      // UTF8ToUnicode will always include the null terminator character in the Result:
      ConvertedLength := ConvertedLength-1;
      SetString(Result, UnicodeCharacters, ConvertedLength);
    end;
  end;
end;

{ TTypeInfoHelper }

initialization

  GenericsUnit := TEnumerable<Boolean>.UnitName;
  TypeInfoCashe := TDictionary<String,PtypeInfo>.Create;
finalization
  FreeAndNil(TypeInfoCashe);

end.
