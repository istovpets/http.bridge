unit http.bridge.rx;

interface

uses
    System.SysUtils,
    System.Classes,
    System.Contnrs,
    System.Rtti,
    System.TypInfo,
    System.SyncObjs,
    System.Generics.Collections,
    System.Generics.Defaults;

type

  SchedulersType = (MainThread = 1 , IO, Compute, NewTask);

  TFunc<T,T1,TResult> = reference to function (const Arg1: T; const Arg2 : T1): TResult;
  TFunc<T,TResult> = reference to function (const Arg1: T): TResult;
  TProc<T> = reference to procedure (const Arg1: T);
  TVarProc<T> = reference to procedure (var Arg1: T);
  TProc<T1,T2> = reference to procedure (const Arg1: T1;const Arg2: T2);

  TObservable<T,T1>= class;
  TObservable<T>= class;
  TObservable= class;
  TExceptionProc = TProc<Exception>;

  Tf = TFunc<TValue, TObservable,TValue>;

  IEmmiter = interface
    procedure OnNext(const Value : TValue); overload;
  end;

  IDisposer = interface
    ['{A988CCCC-2CF6-4439-BEC4-055E9FBA1808}']
    procedure Terminate;
  end;

  ISchedulersInternalItem = interface
    ['{029F4B13-8EC6-4709-9F9E-E6F5DE42AF86}']
    procedure Attach(Item : TObservable);
    procedure Detach(Item : TObservable);
    procedure Pulse;
  end;

  IConveyor = interface
    ['{DA4BBC43-5857-4E60-82B0-4D1483CDFA4A}']
    procedure Terminate;
    function GetTerminating: Boolean;
    procedure SetTerminating(const Value: Boolean);
    property Terminating: Boolean read GetTerminating write SetTerminating;
    function GetIsEmmiterSet: Boolean;
    procedure SetIsEmmiterSet(const Value: Boolean);
    property IsEmmiterSet: Boolean read GetIsEmmiterSet write SetIsEmmiterSet;
    function GetIsError: Boolean;
    procedure SetIsError(const Value: Boolean);
    property IsError: Boolean read GetIsError write SetIsError;
    function GetIsSubscriberSet: Boolean;
    procedure SetIsSubscriberSet(const Value: Boolean);
    property IsSubscriberSet: Boolean read GetIsSubscriberSet write SetIsSubscriberSet;
    function GetIsRelayEmmiterSet: Boolean;
    procedure SetIsRelayEmmiterSet(const Value: Boolean);
    property IsRelayEmmiterSet: Boolean read GetIsRelayEmmiterSet write SetIsRelayEmmiterSet;
    function GetIsFreeOnComplete: Boolean;
    procedure SetIsFreeOnComplete(const Value: Boolean);
    property IsFreeOnComplete: Boolean read GetIsFreeOnComplete write SetIsFreeOnComplete;
    function GetCurrentScheduller: ISchedulersInternalItem;
    procedure SetCurrentScheduller(const Value: ISchedulersInternalItem);
    property CurrentScheduller: ISchedulersInternalItem read GetCurrentScheduller write SetCurrentScheduller;
    function GetErrorObservable: TObservable;
    procedure SetErrorObservable(const Value: TObservable);
    property ErrorObservable: TObservable read GetErrorObservable write SetErrorObservable;
    function GetBeforeEmmierStart: TProc;
    procedure SetBeforeEmmierStart(const Value: TProc);
    property BeforeEmmierStart: TProc read GetBeforeEmmierStart write SetBeforeEmmierStart;
    function GetRoot: TObservable;
    procedure SetRoot(const Value: TObservable);
    property Root: TObservable read GetRoot write SetRoot;



    procedure ObserveOn( sch : SchedulersType);
    procedure SubscribeOn( sch : SchedulersType);
    function Active : Boolean;
    function IsEmpty : Boolean;
    procedure TryStart;
    procedure CheckForFree;
    procedure FreeConveyor;
    procedure StopConveyor;
    procedure OnError(E : Exception);
    procedure DisposeChildren;
    procedure RemoveDisposer(const aDisposer : IDisposer);
    procedure AddDisposer(const aDisposer : IDisposer);
  end;

  IEmmiter<T> = interface (IEmmiter)
    procedure OnNext(const Value : T);
    procedure OnComplete;
    procedure OnError(E : Exception);
  end;

  IBuffer = Interface
    procedure Put(const Value : TValue); 
    function Extract(out Value : TValue) : Boolean;
    function Get(out Value : TValue) : Boolean;
    function Count : Integer;
    function Items(const Index : Integer) : TValue;
    procedure SetItem(const Index : Integer; Item : TValue);
    procedure Clear;

    procedure Lock;
    procedure Unlock;
  end;

  IDoubleValue<T,T1> = interface
    function GetValue1: T;
    function GetValue2: T1;
  end;
  ITripleValue<T,T1,T2> = interface
    function GetValue1: T;
    function GetValue2: T1;
    function GetValue3: T2;
  end;
  IQuadripleValue<T,T1,T2,T3> = interface
    function GetValue1: T;
    function GetValue2: T1;
    function GetValue3: T2;
    function GetValue4: T3;
  end;


  ISubscribersList<T> = interface
    ['{ED3325B0-96C5-4FE4-B75F-7511AA0C46FA}']
    function Observable : TObservable<T>;
    procedure OnNext(const Value : T);
    function Subscribe(Proc: TProc<T>; sch : SchedulersType = SchedulersType.MainThread): TObservable<T,T>;
  end;

  ICombine<T, T1> = interface(ISubscribersList<IDoubleValue<T, T1>>)
  end;
  ICombine<T, T1,T2> = interface(ISubscribersList<ITripleValue<T, T1, T2>>)
  end;
  ICombine<T, T1, T2, T3> = interface(ISubscribersList<IQuadripleValue<T, T1, T2, T3>>)
  end;

  IObservableInfo = interface
    ['{FC0A25F9-4CF0-4B02-A6BA-1D8E5BA0102D}']
    function GetSubItemType : TRttiType;
  end;


  IRelay<T> = interface(ISubscribersList<T>)
    ['{1E8D141E-9720-4C73-A312-E316DCAE97F8}']
    procedure Accept(const Value : T);
    function Get : T;
  end;

  Observable = class
    class function Single<T>(Proc : TProc<IEmmiter<T>>) : TObservable<T,T>; overload;
    class function Single(tp : TRttiType; Proc : TProc<IEmmiter<TValue>>) : TObservable; overload;
    class function FromIterrable<T>(const Source : TArray<T>) : TObservable<T,T>; overload;
    class function FromIterrable<T>(const Source : TList<T>) : TObservable<T,T>; overload;
    class function Interval(Delay, Period, RepeatCount : Cardinal) :  TObservable<Integer>;
    class function Relay<T>(const DefValue : T) : IRelay<T>; overload;
    class function Relay<T> : IRelay<T>; overload;
    class function CombineLatest<T,T1>(Value1 : TObservable<T>; Value2 : TObservable<T1>) : ICombine<T,T1>; overload;
    class function CombineLatest<T,T1>(Value1 : IRelay<T>; Value2 : IRelay<T1>) : ICombine<T,T1>; overload;
  end;


  TObservable = class(TComponent, IEmmiter, IObservableInfo)
  type
    TMetadataType= (mtBeginEmmiter, mtEndEmmiter, mtBeginList, mtEndList, mtExeption);
    TMetadata = record
      Metadata : TMetadataType;
      Data : TValue;
      class function New(aMetadata : TMetadataType) : TValue; static;
    end;
  private
    CorrectDispose : Boolean;
    Conveyor : IConveyor;
    fLastQuantResult : Boolean;
    [Volatile] Executing : Boolean;
    function InternalQuant : Boolean; virtual; abstract;
    function InternalNeedProcess: Boolean; virtual; abstract;
    function InternalIsSchedulerSet : Boolean; virtual; abstract;
    procedure InternalSetScheduller(Value : ISchedulersInternalItem); virtual; abstract;
    procedure Quant;
    function NeedProcess : Boolean;
    function IsSchedulerSet : Boolean;
    function GetNext : TObservable; virtual; abstract;
    procedure SetScheduller(Value : ISchedulersInternalItem);
    procedure OnNext(const Value : TValue);  overload; virtual; abstract;
    procedure OnInput(const Value : TValue); virtual; abstract;
    procedure Stop;
  protected
    Stopped : Boolean;
    Method : String;
    fBuffer, fDebounceBuffer : IBuffer;
    [volatile ]OnInputEvent : Boolean;
    FRoot : Boolean;
    [volatile]fActive : Boolean;
    FDestroyProc : TProc;
    BlockedValue : TValue;
    destructor Dispose;
    function GetSubItemType : TRttiType; virtual; abstract;
    function Emmiters(Proc : TProc<IEmmiter<TValue>>) : TObservable; virtual; abstract;
  public
    destructor Destroy; override;
    procedure AfterConstruction; override;
    function GetDisposer : IDisposer;
  end;

  TObservable<T, T1>= class(TObservable, IEmmiter<T>,  IEmmiter<TValue>, IComparer<T1>)
  private
    fFlagStart : Boolean;
    fProc : Tf;
    fError : TExceptionProc;
    FComplite : TProc<TObservable>;
    fEmmitersProc : TProc<IEmmiter<T>>;
    FCompare : TFunc<T1,T1,Integer>;
    FMetadataProc : TProc<TObservable.TMetadata, TObservable>;
    fArray : TArray<T1>;
    [volatile]Complite : Boolean;
    fSchedulerItem : ISchedulersInternalItem;
    fDebounceInterval : Cardinal;
    [volatile]fDebounceTimeout : Cardinal;
    fDebouceTimer : TThread;
    [volatile] IsDebounced, db1, db2 : Integer;
  protected
    fNext : TObservable<T, T1>;

    //IComparer<T1>
    function Compare(const Left, Right: T1): Integer;

    procedure Pulse;
    function IsEmpty : Boolean;
    function IsSchedullerSet : Boolean;
    function InternalQuant : Boolean; override;
    function InternalNeedProcess : Boolean; override;
    function InternalIsSchedulerSet : Boolean; override;
    procedure InternalProcessMetadata(const Value : TValue);

    procedure InternalComplite;
    function GetNext : TObservable; override;
    procedure InternalSetScheduller(Value : ISchedulersInternalItem); override;
    function New<Tt1, Tt2>(const aMethodName : String) : TObservable<Tt1, Tt2>;
    procedure OnNext(const Value : TValue);  overload; override;
    procedure OnNext(const Value : T); overload;
    procedure OnComplete;
    procedure OnError(E : Exception);
    procedure PreparetoList;
    procedure PrepareToSort;
    procedure PrepareToDebounce;
    procedure PreparetoInterval;
    procedure PreparetoFromIterrable;
    procedure PreparetoGetBlocked;

    function GetSubItemType : TRttiType; override;
    procedure OnInput(const Value : TValue); override;
    procedure OnInputError(const Value : Exception);
    procedure Clear;

    function Emmiters(Proc : TProc<IEmmiter<TValue>>) : TObservable; overload; override;
    function Emmiters(Proc : TProc<IEmmiter<T>>) : TObservable<T,T1>; reintroduce; overload;

    function InternalGetBlocked : T;
  public
    procedure AfterConstruction; override;
    procedure BeforeDestruction; override;

    function ObserveOn( sch : SchedulersType) : TObservable<T,T1>;
    function SubscribeOn( sch : SchedulersType) : TObservable<T,T1>;
    function Map<T2>(Proc : TFunc<T,T2>) : TObservable<T2,T1>;
    function toList<TT> : TObservable<TT,T>;
    function FromIterrable<TT> : TObservable<TT,TT>;
    function Sort(Proc :TFunc<T1, T1, Integer>) : TObservable<T,T1>;
    function Subscribe(Proc: TProc<T>) : TObservable<T,T1>;
    function DoNext(Proc: TVarProc<T>) : TObservable<T,T1>;
    function SubscribeStart(Proc: TProc) : TObservable<T,T1>;
    function Filter(Proc : TFunc<T,Boolean>) : TObservable<T,T1>;
    function SubscribeError(Proc : TExceptionProc) : TObservable<T,T1>;
    function Debounce(const Interval : Cardinal) : TObservable<T,T1>;
    function DistinctUntilChanged  : TObservable<T,T1>;
    function FreeAfterComplete : TObservable<T,T1>;
    function GetBlocked : T;

  end;

  TObservable<T> = class(TObservable<T,T>)
  end;

  TObservableSubscribersList<T> = class (TInterfacedObject, ISubscribersList<T>)
  private
    Emmiters : TList<TObservable<T>>;
    function Subscribe(Proc: TProc<T>; sch : SchedulersType = SchedulersType.MainThread): TObservable<T,T>;
    function Observable : TObservable<T>;
    procedure OnNext(const Value : T);
    procedure ClearSubscribers;
  public
    procedure AfterConstruction; override;
    procedure BeforeDestruction; override;
  end;


  TObservableRelay<T> = class (TObservableSubscribersList<T>, IRelay<T>)
  private
    Value : T;
    procedure Accept(const Value : T);
    function Get : T;
  public
    procedure AfterConstruction; override;
    procedure BeforeDestruction; override;
  end;

  TDoubleValue<T,T1> = class(TInterfacedObject, IDoubleValue<T,T1>)
    fValue1 : T;
    fValue2 : T1;
    constructor New(const aValue1 : T; const aValue2 : T1);
  private
    function GetValue1: T;
    function GetValue2: T1;
  end;

  TCombine<T, T1> = class(TObservableSubscribersList<IDoubleValue<T,T1>>,  ICombine<T, T1>)
    Value1 : T;
    Value1Set : Boolean;
    Value2 : T1;
    Value2Set : Boolean;
    procedure Attach(aValue1 : TObservable<T>; aValue2 : TObservable<T1>);
    procedure TryNext;
  public
    procedure AfterConstruction; override;
  end;


  function ____NewConveyor: IConveyor;
  function ____NewBuffer: IBuffer;

type
  TIntervalTimer = class
  private type
    TIntervalItem = class
      Emmiter : IEmmiter<Integer>;
      Delay, Period, RepeatCount : Cardinal;
      Value, Increment : Integer;
      NextTime : Cardinal;
    end;
  private class var aInstance : TIntervalTimer;
  private class var List : TList<TIntervalItem>;
  private
    th : TThread;
    class constructor Create;
    class destructor Destroy;
    procedure Lock;
    procedure UnLock;
    procedure Loop;
    procedure Clear;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Add(Delay, Period, RepeatCount : Cardinal; StartValue, Increment : Integer; Emmiter : IEmmiter<Integer>);
    procedure Remove(Emmiter : IEmmiter<Integer>);
    class function CurrentInstance : TIntervalTimer;
  end;

implementation

type
  Loop = (MainLoop, ThreadLoop);


  Schedullers = class
    class var fIO : ISchedulersInternalItem;
    class var fMainThread : ISchedulersInternalItem;
    class constructor Create;
    class destructor Destroy;
    class function GetSchedulerByType (st : SchedulersType) : ISchedulersInternalItem;
  end;

  TWorkerListItem = class
    [volatile]Item : TObservable;
    [volatile]Deleted : Boolean;
    [volatile]Destroyed : Boolean;
    constructor Create(aItem : TObservable);
    destructor Destroy; override;
    procedure MakeDeleted;
    function Active : Boolean;
    procedure Lock;
    function TryLock : Boolean;
    procedure Unlock;
  end;

  TSchedulersInternalItem = class;
  
  TWorker = class(TThread)
    fLooper : Loop;
    Waiter : TEvent;
    Owner : TSchedulersInternalItem;
    constructor Create(Looper : Loop; aOwner : TSchedulersInternalItem);
    destructor Destroy; override;
    procedure Execute; override;
    procedure Pulse;
  end;


  TSchedulersInternalItem = class(TInterfacedObject, ISchedulersInternalItem)
    Workers : TArray<TWorker>;
    List : TObjectList<TWorkerListItem>;
    [volatile] CurrentIndex : Integer;
    [volatile] Destroing : Boolean;
    constructor Create(Looper : Loop; const aCount : Integer);
    destructor Destroy; override;
    function GetItem(out Item : TWorkerListItem) : Boolean;
    procedure Attach(Item : TObservable);
    procedure Detach(Item : TObservable);
    procedure Pulse;
  end;

  TBuffer = class(TInterfacedObject, IBuffer)
  private
    List : TList<TValue>;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Put(const Value : TValue); overload;
    function Extract(out Value : TValue) : Boolean;
    function Get(out Value : TValue) : Boolean;
    function Count : Integer;
    function Items(const Index : Integer) : TValue;
    procedure SetItem(const Index : Integer; Item : TValue);
    procedure Clear;

    procedure Lock;
    procedure Unlock;
  end;

  TConveyor = class(TInterfacedObject, IDisposer, IConveyor)
  private
    fIsEmmiterSet : Boolean;
    fIsSubscriberSet : Boolean;
    fIsRelayEmmiterSet : Boolean;
    fIsError : Boolean;
    fRoot : TObservable;
    fScheduller : SchedulersType;
    fSubscriberrScheduller : ISchedulersInternalItem;
    fCurrentScheduller : ISchedulersInternalItem;
    FErrorObservable :  TObservable<Exception, Integer>;
    List : TList<ISchedulersInternalItem>;
    iSelf : IDisposer;
    fBeforeEmmierStart : TProc;
    fTerminator : TThread;
    FIsFreeOnComplete: Boolean;
    FOwner : IConveyor;
    DisposersList : TThreadList<IDisposer>;
    [volatile]IsTerminateChildren, fTerminating : Boolean;
    [volatile] class threadvar Current : IConveyor;

    function GetTerminating: Boolean;
    procedure SetTerminating(const Value: Boolean);
    property Terminating: Boolean read GetTerminating write SetTerminating;
    function GetIsEmmiterSet: Boolean;
    procedure SetIsEmmiterSet(const Value: Boolean);
    property IsEmmiterSet: Boolean read GetIsEmmiterSet write SetIsEmmiterSet;
    function GetIsError: Boolean;
    procedure SetIsError(const Value: Boolean);
    property IsError: Boolean read GetIsError write SetIsError;

    function GetIsSubscriberSet: Boolean;
    procedure SetIsSubscriberSet(const Value: Boolean);
    property IsSubscriberSet: Boolean read GetIsSubscriberSet write SetIsSubscriberSet;

    function GetIsRelayEmmiterSet: Boolean;
    procedure SetIsRelayEmmiterSet(const Value: Boolean);
    property IsRelayEmmiterSet: Boolean read GetIsRelayEmmiterSet write SetIsRelayEmmiterSet;

    function GetIsFreeOnComplete: Boolean;
    procedure SetIsFreeOnComplete(const Value: Boolean);
    property IsFreeOnComplete: Boolean read GetIsFreeOnComplete write SetIsFreeOnComplete;

    function GetCurrentScheduller: ISchedulersInternalItem;
    procedure SetCurrentScheduller(const Value: ISchedulersInternalItem);
    {$HINTS OFF}
    property CurrentScheduller: ISchedulersInternalItem read GetCurrentScheduller write SetCurrentScheduller;
    {$HINTS ON}

    function GetErrorObservable: TObservable;
    procedure SetErrorObservable(const Value: TObservable);
    {$HINTS OFF}
    property ErrorObservable: TObservable read GetErrorObservable write SetErrorObservable;
    {$HINTS ON}

    function GetBeforeEmmierStart: TProc;
    procedure SetBeforeEmmierStart(const Value: TProc);
    {$HINTS OFF}
    property BeforeEmmierStart: TProc read GetBeforeEmmierStart write SetBeforeEmmierStart;
    {$HINTS ON}

    function GetRoot: TObservable;
    procedure SetRoot(const Value: TObservable);
    {$HINTS OFF}
    property Root: TObservable read GetRoot write SetRoot;
    {$HINTS ON}

    
    function Active : Boolean;
    function IsEmpty : Boolean;
    constructor Create;
    destructor Destroy; override;
    procedure ObserveOn( sch : SchedulersType);
    procedure SubscribeOn( sch : SchedulersType);
    procedure TryStart;
    procedure CheckForFree;
    procedure FreeConveyor;
    procedure StopConveyor;
    procedure OnError(E : Exception);
    procedure DisposeChildren;
    procedure RemoveDisposer(const aDisposer : IDisposer);
    procedure AddDisposer(const aDisposer : IDisposer);
    procedure Terminate;
  end;


function ____NewConveyor: IConveyor;
begin
  Result := TConveyor.create;
end;

function ____NewBuffer: IBuffer;
begin
  Result := TBuffer.Create;
end;



{ TBuffer<T> }

procedure TBuffer.Clear;
begin
  List.Clear;
end;

function TBuffer.Count: Integer;
begin
  Result := List.Count;
end;

constructor TBuffer.Create;
begin
  Inherited Create;
  List := TList<TValue>.Create;
end;

destructor TBuffer.Destroy;
begin
  FreeAndNil(List);
  inherited;
end;

function TBuffer.Extract(out Value: TValue): Boolean;
begin
  Result := False;
  Value := nil;
  if List.Count>0 then
  begin
    TMonitor.Enter(self);
    try
      Value := List.Items[0];
      List.Delete(0);
      Result := True;
    finally
      TMonitor.Exit(self);
    end;
  end;
end;

function TBuffer.Get(out Value: TValue): Boolean;
begin
  Value := nil;
  Result := False;
  Lock;
  try
    if List.Count>0 then
    begin
      Value := List.Items[0];
      Result := True;
    end;
  finally
    Unlock;
  end;
end;

function TBuffer.Items(const Index: Integer): TValue;
begin
  Result := List.Items[Index];
end;

procedure TBuffer.Lock;
begin
  TMonitor.Enter(self);
end;

procedure TBuffer.Put(const Value: TValue);
begin
  TMonitor.Enter(self);
  try
    List.Add(Value);
  finally
    TMonitor.Exit(self);
  end;
end;

procedure TBuffer.SetItem(const Index: Integer; Item: TValue);
begin
  List.Items[Index] := Item;
end;

procedure TBuffer.Unlock;
begin
  TMonitor.Exit(self);
end;

{ TWorker }

constructor TWorker.Create;
begin
  fLooper := Looper;
  Waiter := TEvent.Create(nil, False, False, '', False);
  Owner := aOwner;
  Inherited Create(False);
end;

destructor TWorker.Destroy;
begin
  Terminate;
  Pulse;
  inherited;
  FreeAndNil(Waiter);
  Owner := nil;
end;

procedure TWorker.Execute;
var
  Item: TWorkerListItem;
  NeedSleep : Boolean;
begin
  inherited;
  while not Terminated do
  begin
    NeedSleep := True;

    if Owner.GetItem(Item) then
    begin
      try
        if fLooper=MainLoop then
        begin
          TThread.Synchronize(self, Item.Item.Quant);
          if not Item.Deleted then
            NeedSleep := NeedSleep and not Item.Item.fLastQuantResult;
        end else
        begin
          Item.Item.Quant;
          if not Item.Deleted then
            NeedSleep := NeedSleep and not Item.Item.fLastQuantResult;
        end;
      finally
        Item.Unlock;
      end;
    end;

    if NeedSleep and (not Terminated) then
    begin
      Waiter.WaitFor(1000);
    end;
  end;
end;


procedure TWorker.Pulse;
begin
  Waiter.SetEvent;
end;

{ TSchedulersInternalItem }

procedure TSchedulersInternalItem.Attach(Item: TObservable);
begin
  if Destroing then
    Exit;
  TMonitor.Enter(List);
  try
    List.Add( TWorkerListItem.Create(Item));
  finally
    TMonitor.Exit(List);
  end;
end;

constructor TSchedulersInternalItem.Create(Looper : Loop; const aCount : Integer);
var
  I: Integer;
begin
  Inherited Create;
  CurrentIndex := 0;
  Destroing := False;
  List := TObjectList<TWorkerListItem>.Create;
  Workers := [];
  for I := 0 to aCount-1 do
    Workers := Workers + [TWorker.Create(Looper, Self)];
end;

destructor TSchedulersInternalItem.Destroy;
var
  Worker: TWorker;
begin
  Destroing := True;
  for Worker in Workers do
  begin
    Worker.Free;
  end;
  FreeAndNil(List);
  Workers := [];
  inherited;
end;

procedure TSchedulersInternalItem.Pulse;
var
  Worker: TWorker;
begin
  if Destroing then
    Exit;
  for Worker in Workers do
  begin
    Worker.Pulse;
  end;
end;

procedure TSchedulersInternalItem.Detach(Item: TObservable);
var
  aItem: TWorkerListItem;
begin
  if Destroing then
    Exit;
  TMonitor.Enter(List);
  try

    for aItem in List do
    begin
      if aItem.Item=Item then
      begin
        aItem.MakeDeleted;
        Pulse;
        break;
      end;
    end;

  finally
    TMonitor.Exit(List);
  end;
end;

function TSchedulersInternalItem.GetItem(out Item: TWorkerListItem): Boolean;
var
  aItem: TWorkerListItem;
  aIndex, aCurrent : Integer;
  S : String;
begin
  Result := False;
  Item := nil;
  S := '';
  if Destroing then
    Exit;
  TMonitor.Enter(List);
  try

    if CurrentIndex>=List.Count then
      CurrentIndex := 0;

    aCurrent :=  CurrentIndex;
    if aCurrent<0 then
    begin
      aCurrent := List.Count;
    end;

    while List.Count>0 do
    begin

      aItem := List.Items[CurrentIndex];
      S := S+','+ CurrentIndex.ToString;
      Inc(CurrentIndex);
      if aItem.Active and aItem.Item.NeedProcess then
      begin
        if aItem.TryLock then
        begin
          Result := True;
          Item := aItem;
          break;
        end;
      end;

      if CurrentIndex>=List.Count then
      begin
        CurrentIndex := 0;
      end;

      if CurrentIndex=aCurrent then
      begin
        Item := nil;
        break;
      end;

    end ;

    aIndex := 0;
    while aIndex<List.Count do
    begin
      if not List.Items[aIndex].Active then
        List.Delete(aIndex)
      else begin
       Inc(aIndex);
      end;
    end;


  finally
    TMonitor.Exit(List);
  end;
end;

{ T___O1 }

procedure TObservable.AfterConstruction;
begin
  inherited;
  Stopped := False;
  FDestroyProc := nil;
  OnInputEvent := False;
end;

destructor TObservable.Destroy;
begin
  if not CorrectDispose then
    raise Exception.Create('Invalid attempt free. Use Disposer for terminate queue.');
  inherited;
end;

destructor TObservable.Dispose;
begin
  CorrectDispose := True;
  inherited Destroy;
end;

function TObservable.GetDisposer: IDisposer;
begin
  Conveyor.QueryInterface(IDisposer, Result);
end;

function TObservable.IsSchedulerSet: Boolean;
begin
  Result := InternalIsSchedulerSet;
end;

function TObservable.NeedProcess: Boolean;
begin
  Result := InternalNeedProcess;
end;

procedure TObservable.Quant;
var
  tmp : IConveyor;
begin
  tmp := TConveyor.Current;
  TConveyor.Current := Conveyor;
  try
    fLastQuantResult := InternalQuant;
  finally
    TConveyor.Current := tmp;
  end;
end;

procedure TObservable.SetScheduller(Value: ISchedulersInternalItem);
begin
  InternalSetScheduller(Value);
end;

procedure TObservable.Stop;
begin
  Stopped := True;
  if Assigned(FDestroyProc) then
    FDestroyProc();
  while Executing do
  begin
    TThread.Yield;
    if System.MainThreadID=TThread.Current.ThreadID then
       CheckSynchronize(0);
  end;
end;

{ TSchedulersInternal }

class constructor Schedullers.Create;
var
  Worker: TWorker;
  Index : Integer;
begin
  fIO := TSchedulersInternalItem.Create(ThreadLoop, 10);
  Index := 0;
  for Worker in TSchedulersInternalItem(fIO).Workers do
  begin
    TThread.NameThreadForDebugging('IO #'+Index.ToString, Worker.ThreadID);
    Inc(Index);
  end;
  fMainThread := TSchedulersInternalItem.Create(MainLoop, 1);
  TThread.NameThreadForDebugging('MainThread', TSchedulersInternalItem(fMainThread).Workers[0].ThreadID);
end;

class destructor Schedullers.Destroy;
begin
  fIO := nil;
  fMainThread :=nil;
end;

class function Schedullers.GetSchedulerByType(
  st: SchedulersType): ISchedulersInternalItem;
begin
  Result := nil;
  case st of
    MainThread: Result := fMainThread;
    IO:  Result := fIO;
    NewTask: begin
      Result := TSchedulersInternalItem.Create(ThreadLoop, 1);
      TThread.NameThreadForDebugging('NewTask', TSchedulersInternalItem(Result).Workers[0].ThreadID);
    end;
  end;
end;

{ TObservable<T> }

procedure TObservable<T,T1>.AfterConstruction;
begin
  inherited;
  fFlagStart := True;
  db1 := 0;
  db2 := 0;
  fDebouceTimer := nil;
  fProc :=  function (const Value : TValue; const Context : TObservable) : TValue begin Result := Value end;
  fEmmitersProc := nil;
  fBuffer := ____NewBuffer;
  fDebounceBuffer := ____NewBuffer;
  Complite := False;
  FComplite := nil;
  FCompare := nil;
  fDebounceInterval := 0;
  IsDebounced := 0;
  FMetadataProc :=
    procedure (const metadata : TMetadata; const Context : TObservable)
    begin
      OnNext(TValue.From<TMetadata>(metadata));
    end;
  fArray := [];
end;

procedure TObservable<T,T1>.BeforeDestruction;
begin
  if Assigned(fDebouceTimer) then
  begin
    fDebouceTimer.FreeOnTerminate := False;
    fDebouceTimer.Free;
  end;
  TThread.Yield;
  if Assigned(fSchedulerItem) then
    fSchedulerItem.Detach(Self);
  fBuffer := nil;
  fDebounceBuffer := nil;
  inherited;
end;

procedure TObservable<T,T1>.Clear;
begin
  fBuffer.Clear;
  fArray := [];
end;

function TObservable<T, T1>.Compare(const Left, Right: T1): Integer;
begin
  Result := 0;
  if Assigned(FCompare) then
    Result := FCompare(Left, Right);
end;

function TObservable<T, T1>.Debounce(
  const Interval: Cardinal): TObservable<T, T1>;
begin
  Result := New<T,T1>('Debounce');
  Result.fDebounceInterval := Interval;
  Result.PrepareToDebounce;
end;

function TObservable<T, T1>.DistinctUntilChanged: TObservable<T, T1>;
begin

end;

function TObservable<T, T1>.DoNext(Proc: TVarProc<T>): TObservable<T, T1>;
var
  Fn : Tf;
  Vl : TValue;
begin
  Fn := function(const Vl1 : TValue; const Context : TObservable) : TValue
  var
    Vl : T;
  begin
    Vl := Vl1.AsType<T>;
    Proc(Vl);
    Context.OnNext(TValue.From<T>(Vl));
    Result := Vl1;
  end;
  Result := New<T, T1>('DoNext');
  Result.fProc := Fn;
end;

function TObservable<T,T1>.Emmiters(Proc: TProc<IEmmiter<TValue>>): TObservable;
var
  fn :  TProc<IEmmiter<T>>;
  em : IEmmiter<TValue>;
begin
  Method := 'Emmiter';
  em := self;
  fn := procedure(const Emmiter : IEmmiter<T>)
  begin
    Proc(em);
  end;
  fEmmitersProc := fn;
  Conveyor.IsEmmiterSet := True;
  Result := self;
end;

function TObservable<T,T1>.Emmiters(Proc: TProc<IEmmiter<T>>): TObservable<T, T1>;
begin
  Method := 'Emmiter';
  fEmmitersProc := Proc;
  Conveyor.IsEmmiterSet := True;
  Result := self;
end;

function TObservable<T,T1>.Filter(Proc: TFunc<T, Boolean>): TObservable<T, T1>;
var
  Fn : Tf;
  Vl : TValue;
begin
  Fn := function(const Vl1 : TValue; const Context : TObservable) : TValue
  var
    Bl : Boolean;
  begin
    Bl := Proc(Vl1.AsType<T>);
    if Bl then
      Context.OnNext(Vl1);
    Result := Vl1;
  end;

  Result := New<T, T1>('Filter');
  Result.fProc := Fn;
end;

function TObservable<T,T1>.FreeAfterComplete: TObservable<T,T1>;
begin
  Conveyor.IsFreeOnComplete := True;
  Result := self;
end;

function TObservable<T, T1>.FromIterrable<TT>: TObservable<TT, TT>;
var
  Vl : TValue;
  TI : PTypeInfo;
begin
  TI := TypeInfo(T);
  if TI.Kind<>tkDynArray then
    raise Exception.Create('Тип списка должен быть TArray<T>');

  Result := New<TT, TT>('FromIterrable');
  Result.PreparetoFromIterrable;
end;

function TObservable<T, T1>.GetBlocked: T;
var
  Vl : TValue;
  Res : TObservable<T,T1>;
begin
  Res :=New<T, T1>('GetBlocked');
  Res.PreparetoGetBlocked;
  Result := Res.InternalGetBlocked;
end;

function TObservable<T,T1>.GetNext: TObservable;
begin
  Result := fNext;
end;

function TObservable<T,T1>.GetSubItemType: TRttiType;
var
  ctxRtti  : TRttiContext;
  typeRtti : TRttiType;
  atrbRtti : TCustomAttribute;
  methodRtti: TRttiMethod;
  parameterRtti: TRttiParameter;
  pt : PTypeInfo;
  Vl : TValue;
begin
  ctxRtti  := TRttiContext.Create;
  pt := PTypeInfo(TypeInfo(T));
  result := ctxRtti.GetType(pt);
  ctxRtti.Free;
end;

function TObservable<T,T1>.Map<T2>(Proc: TFunc<T,T2>): TObservable<T2,T1>;
var
  Fn : Tf;
  Vl : TValue;
begin
  Fn := function(const Vl1 : TValue; const Context : TObservable) : TValue
  var
    Res : T2;
  begin
    Res := Proc(Vl1.AsType<T>);
    Context.OnNext(TValue.From<T2>(Res));
    Result := Vl1;
  end;

  Result := New<T2, T1>('Map');
  Result.fProc := Fn;





{  Result := New<T1>;
  Result.fProc := PTf(Addr(Proc))^;
  Result.Method := 'Map';
  fNext := TObservable<T>(Result);
}
(*
    Vl2 := Observable.Value<Integer>(10);

    i := pf^(IInterface(Vl2));
    Pointer(Vl1) := Pointer(i);
    Pointer(i) := nil;

*)
//  P := fProc;
//  Proc(10);
//  Result := TObservable<T1>.Create(nil);
//  Result.OnNext(Proc(10));
end;

function TObservable<T,T1>.New<Tt1, Tt2>(const aMethodName : String): TObservable<Tt1, Tt2>;
begin
  Result := TObservable<Tt1, Tt2>.Create(nil);
  Result.Method := aMethodName+' @'+Format('%p', [Addr(Result)]);
  Result.Conveyor := Conveyor;
  Result.SetScheduller(Conveyor.CurrentScheduller);
  fNext := TObservable<T, T1>(Result);
end;

function TObservable<T,T1>.ObserveOn(sch: SchedulersType): TObservable<T, T1>;
begin
  Conveyor.ObserveOn(sch);
  Result := TObservable<T, T1>(Self);
end;

procedure TObservable<T,T1>.OnComplete;
begin
  Complite := True;
  InternalComplite;
  if Assigned(fEmmitersProc) then
  begin
    Conveyor.CheckForFree;
  end;
  OnNext(TMetadata.New(mtEndEmmiter));
end;

procedure TObservable<T,T1>.OnError(E: Exception);
begin

end;

procedure TObservable<T,T1>.OnInput(const Value: TValue);
var
  Timeout : Cardinal;
  I: Integer;
begin
  if Assigned(fError) then
    Exit;
  if Conveyor.IsError then
    Exit;
  if Assigned(fProc) then
  begin

    if fDebounceInterval>0 then
    begin
      fDebounceBuffer.Lock;
      try
        if Value.IsType<TMetadata>(False) then
        begin
          fDebounceBuffer.Put(Value);
        end else
        begin
          if fDebounceTimeout=0 then
          begin
            fDebounceBuffer.Put(Value);
            fDebounceTimeout := TThread.GetTickCount + fDebounceInterval;
          end else
          begin
            for I := 0 to fDebounceBuffer.Count-1 do
            begin
              if not fDebounceBuffer.Items(I).IsType<TMetadata>(False) then
              begin
                fDebounceBuffer.SetItem(I, Value);
                fDebounceTimeout := TThread.GetTickCount + fDebounceInterval;
              end;
            end;
          end;
        end;
      finally
        fDebounceBuffer.UnLock;
      end;
    end else
    begin
      fBuffer.Put(Value);
      if Assigned(fSchedulerItem) then
        fSchedulerItem.Pulse;
    end;
  end else
  begin
    if Assigned(fNext) then
      fNext.OnInput(Value);
  end;
end;

procedure TObservable<T,T1>.OnInputError(const Value: Exception);
begin
  if Assigned(fError) then
  begin
    fBuffer.Put(TValue.From<Exception>(Value));
    if Assigned(fSchedulerItem) then
      fSchedulerItem.Pulse;
  end;
end;


procedure TObservable<T, T1>.OnNext(const Value: T);
begin
  if Assigned(fNext) then
    fNext.OnInput(TValue.From<T>(Value));
end;

procedure TObservable<T,T1>.OnNext(const Value: TValue);
begin
  if Assigned(fNext) then
    fNext.OnInput(Value);
end;


function TObservable<T, T1>.Sort(Proc: TFunc<T1, T1, Integer>): TObservable<T, T1>;
var
  Vl : TValue;
  TI : PTypeInfo;
begin
  TI := TypeInfo(T);
  if TI.Kind<>tkDynArray then
    raise Exception.Create('Тип списка должен быть TArray<T>');

  Result := New<T, T1>('Sort');
  Result.fCompare := Proc;
  Result.PrepareToSort;
end;

function TObservable<T,T1>.Subscribe(Proc: TProc<T>): TObservable<T, T1>;
var
  Fn : Tf;
  Vl : TValue;
begin
  Fn := function(const Vl1 : TValue; const Context : TObservable) : TValue
  begin
    Proc(Vl1.AsType<T>);
    Context.OnNext(Vl1);
    Result := Vl1;
  end;
  Result := New<T, T1>('Subscribe');
  Result.fProc := Fn;
  Conveyor.IsSubscriberSet := True;
  Conveyor.TryStart;

end;

function TObservable<T,T1>.SubscribeError(Proc: TExceptionProc): TObservable<T, T1>;
begin
  Result := TObservable<T, T1>(New<Exception, Integer>('SubscribeError'));
  Result.fProc :=
    function (const Exc : TValue; const Context : TObservable) : TValue
    begin
      Proc(Exc.AsType<Exception>);
      Exc.AsType<Exception>.Free;
    end;
  Result.fError := Proc;
  Result.Conveyor := Conveyor;
  Conveyor.ErrorObservable := TObservable<Exception, Integer>(Result);
  Conveyor.TryStart;
end;

function TObservable<T,T1>.SubscribeOn(sch: SchedulersType): TObservable<T, T1>;
begin
  Conveyor.SubscribeOn(sch);
  Result := TObservable<T, T1>(Self);
end;

function TObservable<T,T1>.SubscribeStart(Proc: TProc): TObservable<T, T1>;
begin
  Conveyor.BeforeEmmierStart := Proc;
  Result := TObservable<T, T1>(self);
end;

function TObservable<T,T1>.toList<TT>: TObservable<TT, T>;
var
  Vl : TValue;
  TI : PTypeInfo;
begin
  TI := TypeInfo(TT);
  if TI.Kind<>tkDynArray then
    raise Exception.Create('Тип списка должен быть TArray<T>');

  Result := New<TT, T>('toList');
  Result.PreparetoList;
end;

procedure TObservable<T,T1>.InternalComplite;
begin
  if Assigned(FComplite) then
    FComplite(Self);
end;

function TObservable<T, T1>.InternalGetBlocked: T;
var
  Vl : TValue;
begin
  while not OnInputEvent do
  begin
    sleep(100);
    if System.MainThreadID=TThread.CurrentThread.ThreadID then
      CheckSynchronize(1);
  end;
  Result := BlockedValue.asType<T>;
end;

function TObservable<T,T1>.InternalIsSchedulerSet: Boolean;
begin
  Result := Assigned(fSchedulerItem);
end;

function TObservable<T,T1>.InternalNeedProcess: Boolean;
begin
  Result := Conveyor.Active or not Stopped;
  if not Result then
    Exit;
  Result := (not IsEmpty) or (Assigned(fEmmitersProc) and (not Complite));
end;

procedure TObservable<T, T1>.InternalProcessMetadata(const Value: TValue);
begin
  if Assigned(FMetadataProc) then
    FMetadataProc(Value.AsType<TMetadata>, self);
end;

function TObservable<T,T1>.InternalQuant: Boolean;
var
  Vl1, Vl2 : TValue;
  er : TValue;
  e : Exception;
  pr : TProc;
begin
  fLastQuantResult :=False;
  if not Conveyor.Active then
    Exit;
  Executing := True;
  try
  if Assigned(fEmmitersProc) then
  begin
    if not Complite then
    begin
      try
        if fFlagStart then
        begin
          OnNext(TMetadata.New(mtBeginEmmiter));
          Pr := Conveyor.BeforeEmmierStart;
          if Assigned(pr) then
            pr;
        end;
        fEmmitersProc(self);
        fLastQuantResult :=True;
      except
        e := Exception(AcquireExceptionObject);
        Conveyor.OnError(e);
      end;
    end;
  end else
  if Assigned(fProc) then
  begin
    while fBuffer.Extract(Vl1) do
    begin
      try
        if Vl1.IsType<TMetadata>(False) then
        begin
          InternalProcessMetadata(Vl1);
          fLastQuantResult :=True;
        end else
        begin
          VL2 := fProc(Vl1, self);
          fLastQuantResult :=True;
          break;
        end;
      except
        e := Exception(AcquireExceptionObject);
        Conveyor.OnError(e);
        break;
      end;
    end;
  end else
  if Assigned(fError) then
  begin
    if fBuffer.Extract(Vl1) then
    begin
      e := VL1.AsType<Exception>;
      fError( e);
      e.Free;
      fLastQuantResult :=True;
    end;
  end;

  Result := fLastQuantResult;
  finally
    Executing := False;
  end;
  Conveyor.CheckForFree;
end;

function TObservable<T,T1>.IsEmpty: Boolean;
begin
  Result := (fBuffer.Count=0) and (not Executing) and (Length(fArray)=0) and (fDebounceBuffer.Count=0);
end;

function TObservable<T,T1>.IsSchedullerSet: Boolean;
begin
  Result := (fSchedulerItem<>nil);
end;

procedure TObservable<T, T1>.PrepareToDebounce;
begin
  fDebouceTimer := TThread.CreateAnonymousThread(
    procedure
    var
      Vl : TValue;
    begin
      while not TThread.CheckTerminated do
      begin
        fDebounceBuffer.Lock;
        try
          while fDebounceBuffer.Get(Vl) do
          begin
            if Vl.IsType<TMetadata>(False) then
            begin
              fDebounceBuffer.Extract(Vl);
                if Assigned(fNext) then
                  fNext.OnInput(Vl);
            end else begin
              if TThread.GetTickCount>fDebounceTimeout then
              begin
                fDebounceBuffer.Extract(Vl);
                  if Assigned(fNext) then
                    fNext.OnInput(Vl);
                fDebounceTimeout := 0;
              end else
                break;
            end;
          end;
        finally
          fDebounceBuffer.UnLock;
        end;
        TThread.Sleep(10);
      end;

    end);
  fDebouceTimer.Start;
end;

procedure TObservable<T, T1>.PreparetoFromIterrable;
begin
  fProc :=
    function(const Vl1 : TValue; const Context : TObservable) : TValue
    var
      Vl : TValue;
      Item : T1;
      Items : TArray<T1>;
    begin
      OnNext(TMetadata.New(TMetadataType.mtBeginList));
      Items := Vl1.AsType<TArray<T1>>;
      for Item in Items do
      begin
        Vl := TValue.From<T1>(Item);
        OnNext(Vl);
      end;
      OnNext(TMetadata.New(TMetadataType.mtEndList));
    end;
end;

procedure TObservable<T, T1>.PreparetoGetBlocked;
begin
  fProc :=
    function(const Vl1 : TValue; const Context : TObservable) : TValue
    var
      Vl : TValue;
      Item : T1;
      Items : TArray<T1>;
    begin
      Context.BlockedValue := Vl1;
      Context.OnInputEvent := True;
    end;
end;

procedure TObservable<T, T1>.PreparetoInterval;
begin
  FDestroyProc :=
    procedure
    begin
     TIntervalTimer.CurrentInstance.Remove(TObservable<Integer>(self));
    end;
end;

procedure TObservable<T,T1>.PreparetoList;
var
  Fn : Tf;
  Vl : TValue;
  TolistStarted : Boolean;
begin
  TolistStarted := False;
  Fn :=
    function(const Vl1 : TValue; const Context : TObservable) : TValue
    begin
      fArray := fArray + [Vl1.AsType<T1>];
    end;
  fProc := Fn;
  FComplite :=
    procedure (const Context : TObservable)
    begin
      Context.OnNext(TValue.From<TArray<T1>>(fArray));
      fArray := [];
    end;
  FMetadataProc :=
    procedure (const Metadata : TMetadata; const Context : TObservable)
    var
      fa : TArray<T1>;
    begin
      case Metadata.Metadata of
        mtBeginEmmiter:
        begin
          TolistStarted := True;
          fArray := [];
          Context.OnNext(TValue.From<TMetadata>(Metadata));
        end;
        mtEndEmmiter:
        begin
          if TolistStarted then
          begin
            Context.OnNext(TValue.From<TArray<T1>>(fArray));
            fArray := [];
            TolistStarted := False;
          end;
          Context.OnNext(TValue.From<TMetadata>(Metadata));
        end;
        mtBeginList:
        begin
          fArray := [];
          TolistStarted := True;
        end;
        mtEndList:
        begin
          if TolistStarted then
          begin
            fa := FArray;
            Context.OnNext(TValue.From<TArray<T1>>(fArray));
            fArray := [];
            TolistStarted := False;
          end;
        end;
      end;

    end;


end;

procedure TObservable<T, T1>.PrepareToSort;
begin

  fProc :=
    function(const Vl1 : TValue; const Context : TObservable) : TValue
    var
      Arr : TArray<T1>;
    begin
      Arr := Vl1.AsType<TArray<T1>>;
      TArray.Sort<T1>(Arr, Self);
      Result := TValue.From<TArray<T1>>(Arr);
      Context.OnNext(Result);
    end;

end;

procedure TObservable<T,T1>.Pulse;
begin
  fSchedulerItem.Pulse;
end;

procedure TObservable<T,T1>.InternalSetScheduller(Value: ISchedulersInternalItem);
begin
  if Assigned(fSchedulerItem) then
    fSchedulerItem.Detach(self);
  fSchedulerItem := Value;
  if Assigned(fSchedulerItem) then
    fSchedulerItem.Attach(Self);
end;


{ Observable }

class function Observable.CombineLatest<T, T1>(Value1: IRelay<T>;
  Value2: IRelay<T1>): ICombine<T, T1>;
var
  r1 : TObservable<T>;
  r2 : TObservable<T1>;
begin
  r1 := Value1.Observable;
  r2 := Value2.Observable;
  Result := TCombine<T, T1>.Create;
  TCombine<T, T1>(Result).Attach(r1, r2);
end;

class function Observable.FromIterrable<T>(
  const Source: TArray<T>): TObservable<T, T>;
var
  Res : TObservable<T, T>;
  Proc : TProc<IEmmiter<T>>;
  aSource : TArray<T>;
begin
  aSource := Source;
  Res := TObservable<T, T>.Create(nil);
  Res.FRoot := True;
  Res.Method := 'Emmiter';
  Res.Conveyor := ____NewConveyor;
  Res.Conveyor.Root := Res;
  Proc :=
    procedure (const Value : IEmmiter<T>)
    var
     vl : T;
    begin
      for vl in aSource do
      begin
        Value.OnNext(vl);
      end;
      Value.OnComplete;
    end;
  Res.Emmiters(Proc);
  Result := Res;
end;

class function Observable.FromIterrable<T>(
  const Source: TList<T>): TObservable<T, T>;
var
  Res : TObservable<T, T>;
  Proc : TProc<IEmmiter<T>>;
  aSource : TList<T>;
begin
  aSource := Source;
  Res := TObservable<T, T>.Create(nil);
  Res.FRoot := True;
  Res.Method := 'Emmiter';
  Res.Conveyor := ____NewConveyor;
  Res.Conveyor.Root := Res;
  Proc :=
    procedure (const Value : IEmmiter<T>)
    var
     vl : T;
    begin
      for vl in aSource do
      begin
        Value.OnNext(vl);
      end;
      Value.OnComplete;
    end;
  Res.Emmiters(Proc);
  Result := Res;
end;

class function Observable.Interval(Delay, Period,
  RepeatCount: Cardinal): TObservable<Integer>;
var
  Res : TObservable<Integer>;
begin
  Res := TObservable<Integer>.Create(nil);
  Res.FRoot := True;
  Res.Method := 'Emmiter';
  Res.Conveyor := ____NewConveyor;
  Res.Conveyor.Root := Res;
  TIntervalTimer.CurrentInstance.Add(Delay,Period,RepeatCount, 0, 1, Res);
  Res.PreparetoInterval;
  Res.Conveyor.IsEmmiterSet := True;

  Result := Res;
end;

class function Observable.Relay<T>: IRelay<T>;
begin
  Result := TObservableRelay<T>.Create;
end;

class function Observable.CombineLatest<T, T1>(Value1: TObservable<T>;
  Value2: TObservable<T1>): ICombine<T, T1>;
begin
  Result := TCombine<T, T1>.Create;
  TCombine<T, T1>(Result).Attach(Value1, Value2);
end;

class function Observable.Relay<T>(const DefValue : T): IRelay<T>;
begin
  Result := TObservableRelay<T>.Create;
  TObservableRelay<T>(Result).Value := DefValue;
end;

class function Observable.Single(tp : TRttiType;
  Proc: TProc<IEmmiter<TValue>>): TObservable;
var
  ps : TClass;
  o : TObservable;
begin
  Result := nil;
  if tp.Handle^.Kind<>tkClass then
    exit;

  ps := TRttiInstanceType(tp).MetaclassType;
  o := TObservable(ps.Create);
  if o.InheritsFrom(TObservable) then
  begin

    Result := o;
    Result.Conveyor := TConveyor.Create;
    TConveyor(Result.Conveyor).FRoot := Result;
    Result.Emmiters(Proc);
  end else
    o.Free;
end;

class function Observable.Single<T>(Proc: TProc<IEmmiter<T>>): TObservable<T, T>;
var
  Res : TObservable<T, T>;
begin
  Res := TObservable<T, T>.Create(nil);
  Res.FRoot := True;
  Res.Method := 'Emmiter';
  Res.Conveyor := ____NewConveyor;
  Res.Conveyor.Root := Res;
  Res.Emmiters(Proc);
  Result := Res;
end;



{ TConveyor }

function TConveyor.Active: Boolean;
begin
  Result := IsSubscriberSet and IsEmmiterSet and not Terminating;
end;

procedure TConveyor.AddDisposer(const aDisposer: IDisposer);
var
  List : TList<IDisposer>;
begin
  if IsTerminateChildren then
    Exit;

  List := DisposersList.LockList;
  try
    List.Add(aDisposer);
  finally
    DisposersList.UnLockList;
  end;
end;

procedure TConveyor.CheckForFree;
var
  Term : Boolean;
begin
  Term := Terminating;
  if not Term then
  begin
    if Assigned(fOwner) then
      Term := fOwner.Terminating;
  end;
  if Term then
    Exit;
  TMonitor.Enter(self);
  try
  if IsFreeOnComplete and IsEmpty and not IsRelayEmmiterSet and not Assigned(fTerminator) then
  begin
    fTerminator := TThread.CreateAnonymousThread(
      procedure
      begin
        Terminate;
      end);
    fTerminator.Start;
  end;
  finally
    TMonitor.Exit(self);
  end;
end;

constructor TConveyor.Create;
begin
  Inherited Create;
  Terminating := False;
  IsTerminateChildren := False;
  DisposersList := TThreadList<IDisposer>.Create;
  FOwner := nil;
  IsEmmiterSet := False;
  fTerminator := nil;
  IsSubscriberSet := False;
  IsFreeOnComplete := False;
  IsRelayEmmiterSet := False;
  IsError := False;
  fBeforeEmmierStart := nil;
  fScheduller := SchedulersType(0);
  fCurrentScheduller := nil;
  List := TList<ISchedulersInternalItem>.Create;
  iSelf := Self;
  FOwner := TConveyor.Current;
  if Assigned(FOwner) then
  begin
    FOwner.AddDisposer(self);
  end;
end;

destructor TConveyor.Destroy;
begin
  FreeAndNil(List);
  FreeAndNil(DisposersList);
  inherited;
end;

procedure TConveyor.DisposeChildren;
var
  item : IDisposer;
  List : TList<IDisposer>;
begin
  IsTerminateChildren := True;
  List := DisposersList.LockList;
  try
    for item in List do
    begin
      item.Terminate;
    end;
    List.Clear;
  finally
    DisposersList.UnlockList;
    IsTerminateChildren := False;
  end;
end;

procedure TConveyor.FreeConveyor;
var
  Item, Item2 : TObservable<Integer, Integer>;
begin
  Item := TObservable<Integer, Integer>(FRoot);
  while Item<>nil do
  begin
    Item2 := TObservable<Integer, Integer>(Item.getNext);
    Item.Dispose;
    Item := Item2;
  end;
  iSelf := nil;
end;

function TConveyor.GetBeforeEmmierStart: TProc;
begin
  Result := FBeforeEmmierStart;
end;

function TConveyor.GetCurrentScheduller: ISchedulersInternalItem;
begin
  Result := FCurrentScheduller;
end;

function TConveyor.GetErrorObservable: TObservable;
begin
  Result := FErrorObservable;
end;

function TConveyor.GetIsEmmiterSet: Boolean;
begin
  Result := fIsEmmiterSet;
end;

function TConveyor.GetIsError: Boolean;
begin
  Result := fIsError;
end;

function TConveyor.GetIsFreeOnComplete: Boolean;
begin
  Result := FIsFreeOnComplete;
end;

function TConveyor.GetIsRelayEmmiterSet: Boolean;
begin
  Result := FIsRelayEmmiterSet;
end;

function TConveyor.GetIsSubscriberSet: Boolean;
begin
  Result := fIsSubscriberSet;
end;

function TConveyor.GetRoot: TObservable;
begin
  Result := FRoot;
end;

function TConveyor.GetTerminating: Boolean;
begin
  Result := fTerminating;
end;

function TConveyor.IsEmpty: Boolean;
var
  Item : TObservable<Integer, Integer>;
begin
  Result := True;
  Item := TObservable<Integer, Integer>(FRoot);
  while Item<>nil do
  begin
    Result := Result and Item.isEmpty;
    Item := TObservable<Integer, Integer>(Item.GetNext);
  end;
end;

procedure TConveyor.ObserveOn(sch: SchedulersType);
begin
  fCurrentScheduller := Schedullers.GetSchedulerByType(sch);
  if sch=NewTask then
    List.Add(fCurrentScheduller);
end;

procedure TConveyor.OnError(E: Exception);
var
  Item : TObservable<Integer, Integer>;
begin
  isError := True;
  Item := TObservable<Integer, Integer>(FRoot);
  while Item<>nil do
  begin
    Item.Clear;
    Item := TObservable<Integer, Integer>(Item.getNext);
  end;
  if Assigned(fErrorObservable) then
    fErrorObservable.OnInputError(E);
end;

procedure TConveyor.RemoveDisposer(const aDisposer: IDisposer);
var
  List : TList<IDisposer>;
begin
  if IsTerminateChildren then
    Exit;

  List := DisposersList.LockList;
  try
    List.Remove(aDisposer);
  finally
    DisposersList.UnLockList;
  end;
end;

procedure TConveyor.SetBeforeEmmierStart(const Value: TProc);
begin
  FBeforeEmmierStart := Value;
end;

procedure TConveyor.SetCurrentScheduller(const Value: ISchedulersInternalItem);
begin
  FCurrentScheduller := Value;
end;

procedure TConveyor.SetErrorObservable(const Value: TObservable);
begin
  FErrorObservable := TObservable<Exception, Integer>(Value);
end;

procedure TConveyor.SetIsEmmiterSet(const Value: Boolean);
begin
  fIsEmmiterSet := Value;
end;

procedure TConveyor.SetIsError(const Value: Boolean);
begin
  fIsError := Value;
end;

procedure TConveyor.SetIsFreeOnComplete(const Value: Boolean);
begin
  if Assigned(FOwner) then
    FIsFreeOnComplete := False else
    FIsFreeOnComplete := Value;

end;

procedure TConveyor.SetIsRelayEmmiterSet(const Value: Boolean);
begin
  FIsRelayEmmiterSet := Value;
end;

procedure TConveyor.SetIsSubscriberSet(const Value: Boolean);
begin
  fIsSubscriberSet := Value;
end;

procedure TConveyor.SetRoot(const Value: TObservable);
begin
  FRoot := Value;
end;

procedure TConveyor.SetTerminating(const Value: Boolean);
begin
  fTerminating := Value;
end;

procedure TConveyor.StopConveyor;
var
  Item : TObservable<Integer, Integer>;
begin
  Item := TObservable<Integer, Integer>(FRoot);
  while Item<>nil do
  begin
    Item.Stop;
    Item := TObservable<Integer, Integer>(Item.getNext);
  end;
end;

procedure TConveyor.SubscribeOn(sch: SchedulersType);
var
  Item : TObservable;
begin
  if fSubscriberrScheduller=nil then
  begin
    fSubscriberrScheduller := Schedullers.GetSchedulerByType(sch);
    if sch=NewTask then
      List.Add(fSubscriberrScheduller);
    Item := fRoot;
    Item.SetScheduller(fSubscriberrScheduller);
    fCurrentScheduller :=  fSubscriberrScheduller;
  end;

end;

procedure TConveyor.Terminate;
begin
  if Assigned(FOwner) then
    FOwner.RemoveDisposer(self);
  FOwner := nil;
  Terminating := True;
  DisposeChildren;
  StopConveyor;
  FreeConveyor;
end;

procedure TConveyor.TryStart;
var
  Item : TObservable;
begin
  if Active then
  begin
  if not fRoot.IsSchedulerSet then
  begin
    Item := fRoot;
    Item.Quant;
    Item := Item.GetNext;
    while (Item<>nil) and (not Item.IsSchedulerSet) do
    begin
      Item.Quant;
      while Item.fLastQuantResult do Item.Quant;
      Item := Item.GetNext;
    end;

  end else
  begin
    fSubscriberrScheduller.Pulse;
  end;
  end;
end;

{ TObservable.TMetadata }

class function TObservable.TMetadata.New(aMetadata: TMetadataType): TValue;
var
  res : TMetadata;
begin
  res.Metadata := aMetadata;
  Result := TValue.From<TMetadata>(res);
end;

{ TWorkerListItem<TObservable> }

function TWorkerListItem.Active: Boolean;
begin
  Result := not Deleted;
end;

constructor TWorkerListItem.Create(aItem: TObservable);
begin
  inherited Create;
  Deleted := False;
  Destroyed := False;
  Item := aItem;
end;

destructor TWorkerListItem.Destroy;
begin
  Destroyed := True;
  inherited;
end;

procedure TWorkerListItem.Lock;
begin
  while not TMonitor.TryEnter(Self) do
  begin
    sleep(10);
    if System.MainThreadID = TThread.Current.ThreadId then
      CheckSynchronize(0);
  end;
end;

procedure TWorkerListItem.MakeDeleted;
begin
  Lock;
  try
    Deleted := True;
    Item := nil;
  finally
    Unlock;
  end;
end;

function TWorkerListItem.TryLock: Boolean;
begin
  Result := TMonitor.TryEnter(Self);
end;

procedure TWorkerListItem.Unlock;
begin
  TMonitor.Exit(Self);
end;

{ TObservableRelay<T> }

procedure TObservableRelay<T>.AfterConstruction;
begin
  inherited;
  Value := Default(T);
end;

procedure TObservableRelay<T>.BeforeDestruction;
begin
  inherited;
end;

function TObservableRelay<T>.Get: T;
begin
  Result := Value;
end;

function TObservableSubscribersList<T>.Observable: TObservable<T>;
var
  Res : TObservable<T>;
begin
  Res := TObservable<T>.Create(nil);
  Res.FRoot := True;
  Res.Method := 'Emmiter';
  Res.Conveyor := ____NewConveyor;
  Res.Conveyor.Root := Res;
  Res.Conveyor.IsEmmiterSet := True;
  Res.Conveyor.IsRelayEmmiterSet := True;
  Res := TObservable<T>(Res.SubscribeOn(SchedulersType.IO));
  Emmiters.Add(Res);
  Result := Res;
end;

procedure TObservableSubscribersList<T>.OnNext(const Value: T);
var
  Emmiter : TObservable<T>;
begin
  TMonitor.Enter(self);
  try
  for Emmiter in Emmiters do
  begin
    Emmiter.OnNext(TValue.From<T>(Value));
  end;
  finally
    TMonitor.Exit(self)
  end;
end;

procedure TObservableRelay<T>.Accept(const Value: T);
begin
  self.Value := Value;
  OnNext(Value);
end;

procedure TObservableSubscribersList<T>.AfterConstruction;
begin
  inherited;
  Emmiters := TList<TObservable<T>>.Create;
end;

procedure TObservableSubscribersList<T>.BeforeDestruction;
begin
  inherited;
  ClearSubscribers;
  FreeAndNil(Emmiters);
end;

procedure TObservableSubscribersList<T>.ClearSubscribers;
var
  Emmiter : TObservable<T>;
begin
  TMonitor.Enter(self);
  try
  for Emmiter in Emmiters do
  begin
    Emmiter.GetDisposer.Terminate;
  end;
  finally
    TMonitor.Exit(self)
  end;
end;

function TObservableSubscribersList<T>.Subscribe(Proc: TProc<T>;
  sch: SchedulersType): TObservable<T,T>;
begin
  Result := Observable
    .ObserveOn(sch)
    .Subscribe(Proc);
end;

{ TCombine<T, T1> }

procedure TCombine<T, T1>.AfterConstruction;
begin
  inherited;
  Value1Set := False;
  Value2Set := False;
end;

procedure TCombine<T, T1>.Attach(aValue1: TObservable<T>;
  aValue2: TObservable<T1>);
begin
  aValue1.Subscribe(
    procedure (const Vl : T)
    begin
      Value1 := Vl;
      Value1Set := True;
      TryNext;
    end);
  aValue2.Subscribe(
    procedure (const Vl : T1)
    begin
      Value2 := Vl;
      Value2Set := True;
      TryNext;
    end);
end;

procedure TCombine<T, T1>.TryNext;
begin
  if Value1Set and Value2Set  then
  begin
    OnNext(TDoubleValue<T,T1>.New(Value1, Value2));
  end;

end;

{ TDoubleValue<T, T1> }

function TDoubleValue<T, T1>.GetValue1: T;
begin
  Result := fValue1;
end;

function TDoubleValue<T, T1>.GetValue2: T1;
begin
  Result := fValue2;
end;

constructor TDoubleValue<T, T1>.New(const aValue1: T; const aValue2: T1);
begin
  inherited Create;
  fValue1 := aValue1;
  fValue2 := aValue2;
end;


{ TIntervalTimer }

procedure TIntervalTimer.Add(Delay, Period, RepeatCount: Cardinal; StartValue,
  Increment: Integer; Emmiter: IEmmiter<Integer>);
var
  Item : TIntervalItem;  
begin
  Item := TIntervalItem.Create;
  Item.Emmiter := Emmiter;
  Item.Delay := Delay;
  Item.Period := Period;
  Item.RepeatCount := RepeatCount;
  Item.Value := StartValue;
  Item.Increment := Increment;
  Item.NextTime := TThread.GetTickCount+Delay;
  Lock;
  try
    List.Add(Item);
  finally
    UnLock;
  end;
end;

class constructor TIntervalTimer.Create;
begin
  aInstance := TIntervalTimer.Create;
end;

class destructor TIntervalTimer.Destroy;
begin
  FreeAndNil(aInstance);
end;

procedure TIntervalTimer.Clear;
var
  Item : TIntervalItem;
begin
  for Item in List do
  begin
    Item.Free;
  end;
  List.Clear;
end;

constructor TIntervalTimer.Create;
begin
  inherited Create;
  List := TList<TIntervalItem>.Create;
  th := TThread.CreateAnonymousThread(
    procedure
    begin
      while not TThread.CheckTerminated do
      begin
        Loop;
        Sleep(10);
      end;
    end);
  th.Start;  
end;

class function TIntervalTimer.CurrentInstance: TIntervalTimer;
begin
  Result := aInstance;
end;

destructor TIntervalTimer.Destroy;
begin
  Clear;
  th.Terminate;
  FreeAndNil(List);
  inherited;
end;

procedure TIntervalTimer.Lock;
begin
  TMonitor.Enter(self);
end;

procedure TIntervalTimer.Loop;
var
  Item : TIntervalItem;
begin
  Lock;
  try
    for Item in List do
    begin
      if TThread.GetTickCount>Item.NextTime then
      begin
        Item.Emmiter.OnNext(Item.Value);
        Item.NextTime := Item.NextTime + Item.Period;
        Item.Value := Item.Value  + Item.Increment;
      end;
    end;
  finally
    UnLock;
  end;
end;

procedure TIntervalTimer.Remove(Emmiter: IEmmiter<Integer>);
var
  Item : TIntervalItem;
begin
  Lock;
  try
    for Item in List do
    begin
      if Item.Emmiter=Emmiter then
      begin
        List.Remove(Item);
        Item.Free;
        break;
      end;
    end;
  finally
    UnLock;
  end;
end;

procedure TIntervalTimer.UnLock;
begin
  TMonitor.Exit(self);
end;

end.
