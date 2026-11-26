// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The device's preferences, read once at start (main.dart); null in tests
/// that build the app without them.

@ProviderFor(devicePrefs)
final devicePrefsProvider = DevicePrefsProvider._();

/// The device's preferences, read once at start (main.dart); null in tests
/// that build the app without them.

final class DevicePrefsProvider
    extends
        $FunctionalProvider<
          SharedPreferences?,
          SharedPreferences?,
          SharedPreferences?
        >
    with $Provider<SharedPreferences?> {
  /// The device's preferences, read once at start (main.dart); null in tests
  /// that build the app without them.
  DevicePrefsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'devicePrefsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$devicePrefsHash();

  @$internal
  @override
  $ProviderElement<SharedPreferences?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  SharedPreferences? create(Ref ref) {
    return devicePrefs(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SharedPreferences? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SharedPreferences?>(value),
    );
  }
}

String _$devicePrefsHash() => r'ba53788ad90a9a94ea6c3b590c98c3beb58f7df3';

@ProviderFor(backend)
final backendProvider = BackendProvider._();

final class BackendProvider
    extends $FunctionalProvider<Backend, Backend, Backend>
    with $Provider<Backend> {
  BackendProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'backendProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$backendHash();

  @$internal
  @override
  $ProviderElement<Backend> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  Backend create(Ref ref) {
    return backend(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Backend value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Backend>(value),
    );
  }
}

String _$backendHash() => r'1659a8b7d111e3548b0a1c3e2250f61c52e79f52';

@ProviderFor(Auth)
final authProvider = AuthProvider._();

final class AuthProvider extends $NotifierProvider<Auth, Session?> {
  AuthProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'authProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$authHash();

  @$internal
  @override
  Auth create() => Auth();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Session? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Session?>(value),
    );
  }
}

String _$authHash() => r'b4a25a42f536b7fdc8e387d413f4cfbf20df539b';

abstract class _$Auth extends $Notifier<Session?> {
  Session? build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<Session?, Session?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<Session?, Session?>,
              Session?,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}

/// "Now" for the live views. A DEMO_NOW define pins it; the sample club
/// without servers pins it to a peak-season Friday afternoon.

@ProviderFor(Clock)
final clockProvider = ClockProvider._();

/// "Now" for the live views. A DEMO_NOW define pins it; the sample club
/// without servers pins it to a peak-season Friday afternoon.
final class ClockProvider extends $NotifierProvider<Clock, DateTime> {
  /// "Now" for the live views. A DEMO_NOW define pins it; the sample club
  /// without servers pins it to a peak-season Friday afternoon.
  ClockProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'clockProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$clockHash();

  @$internal
  @override
  Clock create() => Clock();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DateTime value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DateTime>(value),
    );
  }
}

String _$clockHash() => r'ecc7d02d9c96eca2d9eedf0e35960527ec249a15';

/// "Now" for the live views. A DEMO_NOW define pins it; the sample club
/// without servers pins it to a peak-season Friday afternoon.

abstract class _$Clock extends $Notifier<DateTime> {
  DateTime build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<DateTime, DateTime>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<DateTime, DateTime>,
              DateTime,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}

/// Bumps whenever the backend reports a record change (realtime).

@ProviderFor(recordChanges)
final recordChangesProvider = RecordChangesProvider._();

/// Bumps whenever the backend reports a record change (realtime).

final class RecordChangesProvider
    extends $FunctionalProvider<AsyncValue<String>, String, Stream<String>>
    with $FutureModifier<String>, $StreamProvider<String> {
  /// Bumps whenever the backend reports a record change (realtime).
  RecordChangesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'recordChangesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$recordChangesHash();

  @$internal
  @override
  $StreamProviderElement<String> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<String> create(Ref ref) {
    return recordChanges(ref);
  }
}

String _$recordChangesHash() => r'964d87e0cce3ea8745dfcdef6ad395da9141db3c';

@ProviderFor(club)
final clubProvider = ClubProvider._();

final class ClubProvider
    extends $FunctionalProvider<AsyncValue<Club>, Club, FutureOr<Club>>
    with $FutureModifier<Club>, $FutureProvider<Club> {
  ClubProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'clubProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$clubHash();

  @$internal
  @override
  $FutureProviderElement<Club> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<Club> create(Ref ref) {
    return club(ref);
  }
}

String _$clubHash() => r'3bde4507125f0712360e4145b5f2b1c3606db097';

@ProviderFor(Schedules)
final schedulesProvider = SchedulesProvider._();

final class SchedulesProvider
    extends $AsyncNotifierProvider<Schedules, List<Schedule>> {
  SchedulesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'schedulesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$schedulesHash();

  @$internal
  @override
  Schedules create() => Schedules();
}

String _$schedulesHash() => r'4f64e20468b43afa6119a25301b2dc3fa442ed4c';

abstract class _$Schedules extends $AsyncNotifier<List<Schedule>> {
  FutureOr<List<Schedule>> build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<AsyncValue<List<Schedule>>, List<Schedule>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<List<Schedule>>, List<Schedule>>,
              AsyncValue<List<Schedule>>,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}

@ProviderFor(Requests)
final requestsProvider = RequestsProvider._();

final class RequestsProvider
    extends $AsyncNotifierProvider<Requests, List<ShiftRequest>> {
  RequestsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'requestsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$requestsHash();

  @$internal
  @override
  Requests create() => Requests();
}

String _$requestsHash() => r'12da71e81464e41736ab6174305e00e3e9afdf0e';

abstract class _$Requests extends $AsyncNotifier<List<ShiftRequest>> {
  FutureOr<List<ShiftRequest>> build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref =
        this.ref as $Ref<AsyncValue<List<ShiftRequest>>, List<ShiftRequest>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<List<ShiftRequest>>, List<ShiftRequest>>,
              AsyncValue<List<ShiftRequest>>,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}

@ProviderFor(overtimeLog)
final overtimeLogProvider = OvertimeLogProvider._();

final class OvertimeLogProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<OvertimeEntry>>,
          List<OvertimeEntry>,
          FutureOr<List<OvertimeEntry>>
        >
    with
        $FutureModifier<List<OvertimeEntry>>,
        $FutureProvider<List<OvertimeEntry>> {
  OvertimeLogProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'overtimeLogProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$overtimeLogHash();

  @$internal
  @override
  $FutureProviderElement<List<OvertimeEntry>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<OvertimeEntry>> create(Ref ref) {
    return overtimeLog(ref);
  }
}

String _$overtimeLogHash() => r'6ad98333a259715a1df3470dca110d964f6631f6';

/// The plan week on screen; null means "the week of the latest schedule".

@ProviderFor(SelectedWeek)
final selectedWeekProvider = SelectedWeekProvider._();

/// The plan week on screen; null means "the week of the latest schedule".
final class SelectedWeekProvider
    extends $NotifierProvider<SelectedWeek, DateTime?> {
  /// The plan week on screen; null means "the week of the latest schedule".
  SelectedWeekProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'selectedWeekProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$selectedWeekHash();

  @$internal
  @override
  SelectedWeek create() => SelectedWeek();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DateTime? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DateTime?>(value),
    );
  }
}

String _$selectedWeekHash() => r'73217379e8272e589416ca46ca5439ea106411a4';

/// The plan week on screen; null means "the week of the latest schedule".

abstract class _$SelectedWeek extends $Notifier<DateTime?> {
  DateTime? build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<DateTime?, DateTime?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<DateTime?, DateTime?>,
              DateTime?,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}

/// Weeks that have at least one schedule, oldest first.

@ProviderFor(planWeeks)
final planWeeksProvider = PlanWeeksProvider._();

/// Weeks that have at least one schedule, oldest first.

final class PlanWeeksProvider
    extends $FunctionalProvider<List<DateTime>, List<DateTime>, List<DateTime>>
    with $Provider<List<DateTime>> {
  /// Weeks that have at least one schedule, oldest first.
  PlanWeeksProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'planWeeksProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$planWeeksHash();

  @$internal
  @override
  $ProviderElement<List<DateTime>> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  List<DateTime> create(Ref ref) {
    return planWeeks(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<DateTime> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<DateTime>>(value),
    );
  }
}

String _$planWeeksHash() => r'b9a2832fcf96877cf23008b9c154441da9c0aea8';

/// The week on screen: the selected one, else the one containing today,
/// else the latest planned week.

@ProviderFor(activeWeek)
final activeWeekProvider = ActiveWeekProvider._();

/// The week on screen: the selected one, else the one containing today,
/// else the latest planned week.

final class ActiveWeekProvider
    extends $FunctionalProvider<DateTime?, DateTime?, DateTime?>
    with $Provider<DateTime?> {
  /// The week on screen: the selected one, else the one containing today,
  /// else the latest planned week.
  ActiveWeekProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'activeWeekProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$activeWeekHash();

  @$internal
  @override
  $ProviderElement<DateTime?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  DateTime? create(Ref ref) {
    return activeWeek(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DateTime? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DateTime?>(value),
    );
  }
}

String _$activeWeekHash() => r'227e701f533b2eccea1ec006c07313ac53d6429f';

/// The latest version of the active week (drafts only for the manager;
/// the backend already hides drafts from employees).

@ProviderFor(currentSchedule)
final currentScheduleProvider = CurrentScheduleProvider._();

/// The latest version of the active week (drafts only for the manager;
/// the backend already hides drafts from employees).

final class CurrentScheduleProvider
    extends $FunctionalProvider<Schedule?, Schedule?, Schedule?>
    with $Provider<Schedule?> {
  /// The latest version of the active week (drafts only for the manager;
  /// the backend already hides drafts from employees).
  CurrentScheduleProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'currentScheduleProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$currentScheduleHash();

  @$internal
  @override
  $ProviderElement<Schedule?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  Schedule? create(Ref ref) {
    return currentSchedule(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Schedule? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Schedule?>(value),
    );
  }
}

String _$currentScheduleHash() => r'5085c295f615a3408f3d6fb5120aa0ef0be52439';

/// The published version of the active week, if any.

@ProviderFor(publishedSchedule)
final publishedScheduleProvider = PublishedScheduleProvider._();

/// The published version of the active week, if any.

final class PublishedScheduleProvider
    extends $FunctionalProvider<Schedule?, Schedule?, Schedule?>
    with $Provider<Schedule?> {
  /// The published version of the active week, if any.
  PublishedScheduleProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'publishedScheduleProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$publishedScheduleHash();

  @$internal
  @override
  $ProviderElement<Schedule?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  Schedule? create(Ref ref) {
    return publishedSchedule(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Schedule? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Schedule?>(value),
    );
  }
}

String _$publishedScheduleHash() => r'1036c9efb083398be926dbc6c5b3029af416b716';

/// Ask once per schedule revision, including in-place edits to a draft.

@ProviderFor(planFatigue)
final planFatigueProvider = PlanFatigueFamily._();

/// Ask once per schedule revision, including in-place edits to a draft.

final class PlanFatigueProvider
    extends
        $FunctionalProvider<
          AsyncValue<Map<String, FatigueReading>>,
          Map<String, FatigueReading>,
          FutureOr<Map<String, FatigueReading>>
        >
    with
        $FutureModifier<Map<String, FatigueReading>>,
        $FutureProvider<Map<String, FatigueReading>> {
  /// Ask once per schedule revision, including in-place edits to a draft.
  PlanFatigueProvider._({
    required PlanFatigueFamily super.from,
    required (String, int, DateTime?) super.argument,
  }) : super(
         retry: null,
         name: r'planFatigueProvider',
         isAutoDispose: false,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$planFatigueHash();

  @override
  String toString() {
    return r'planFatigueProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $FutureProviderElement<Map<String, FatigueReading>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<Map<String, FatigueReading>> create(Ref ref) {
    final argument = this.argument as (String, int, DateTime?);
    return planFatigue(ref, argument.$1, argument.$2, argument.$3);
  }

  @override
  bool operator ==(Object other) {
    return other is PlanFatigueProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$planFatigueHash() => r'6bc15027809d2cf42df545026ba8dabacfa21cd7';

/// Ask once per schedule revision, including in-place edits to a draft.

final class PlanFatigueFamily extends $Family
    with
        $FunctionalFamilyOverride<
          FutureOr<Map<String, FatigueReading>>,
          (String, int, DateTime?)
        > {
  PlanFatigueFamily._()
    : super(
        retry: null,
        name: r'planFatigueProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: false,
      );

  /// Ask once per schedule revision, including in-place edits to a draft.

  PlanFatigueProvider call(String id, int version, DateTime? updated) =>
      PlanFatigueProvider._(argument: (id, version, updated), from: this);

  @override
  String toString() => r'planFatigueProvider';
}

/// Approved absences that are the person's own sick leave, as
/// "employee id|yyyy-mm-dd". The plan stores every approved absence as the
/// same leave cell; why it was given is on the request. Only these cells
/// read "Rapor", any other approved absence reads "İzin". A viewer who
/// cannot see a colleague's request sees "İzin", which is all they need.

@ProviderFor(sickLeaves)
final sickLeavesProvider = SickLeavesProvider._();

/// Approved absences that are the person's own sick leave, as
/// "employee id|yyyy-mm-dd". The plan stores every approved absence as the
/// same leave cell; why it was given is on the request. Only these cells
/// read "Rapor", any other approved absence reads "İzin". A viewer who
/// cannot see a colleague's request sees "İzin", which is all they need.

final class SickLeavesProvider
    extends $FunctionalProvider<Set<String>, Set<String>, Set<String>>
    with $Provider<Set<String>> {
  /// Approved absences that are the person's own sick leave, as
  /// "employee id|yyyy-mm-dd". The plan stores every approved absence as the
  /// same leave cell; why it was given is on the request. Only these cells
  /// read "Rapor", any other approved absence reads "İzin". A viewer who
  /// cannot see a colleague's request sees "İzin", which is all they need.
  SickLeavesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'sickLeavesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$sickLeavesHash();

  @$internal
  @override
  $ProviderElement<Set<String>> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  Set<String> create(Ref ref) {
    return sickLeaves(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Set<String> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Set<String>>(value),
    );
  }
}

String _$sickLeavesHash() => r'5bca526da6f9d17fe48bfce7029ba4ac70a4c9f0';

/// Season overtime per employee before the active week: published plans of
/// earlier weeks plus hand-entered overtime (overtime_log).

@ProviderFor(seasonOvertime)
final seasonOvertimeProvider = SeasonOvertimeProvider._();

/// Season overtime per employee before the active week: published plans of
/// earlier weeks plus hand-entered overtime (overtime_log).

final class SeasonOvertimeProvider
    extends
        $FunctionalProvider<
          Map<String, double>,
          Map<String, double>,
          Map<String, double>
        >
    with $Provider<Map<String, double>> {
  /// Season overtime per employee before the active week: published plans of
  /// earlier weeks plus hand-entered overtime (overtime_log).
  SeasonOvertimeProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'seasonOvertimeProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$seasonOvertimeHash();

  @$internal
  @override
  $ProviderElement<Map<String, double>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  Map<String, double> create(Ref ref) {
    return seasonOvertime(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Map<String, double> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Map<String, double>>(value),
    );
  }
}

String _$seasonOvertimeHash() => r'0fa74c0d2b2d8357f976b9642c56eaa50efeeecb';

/// UI language: Turkish by default, English as the second locale; the
/// choice is kept on the device.

@ProviderFor(AppLocale)
final appLocaleProvider = AppLocaleProvider._();

/// UI language: Turkish by default, English as the second locale; the
/// choice is kept on the device.
final class AppLocaleProvider extends $NotifierProvider<AppLocale, Locale> {
  /// UI language: Turkish by default, English as the second locale; the
  /// choice is kept on the device.
  AppLocaleProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appLocaleProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appLocaleHash();

  @$internal
  @override
  AppLocale create() => AppLocale();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Locale value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Locale>(value),
    );
  }
}

String _$appLocaleHash() => r'ead50790afadab724dc356260b84cba1d1aa3713';

/// UI language: Turkish by default, English as the second locale; the
/// choice is kept on the device.

abstract class _$AppLocale extends $Notifier<Locale> {
  Locale build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<Locale, Locale>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<Locale, Locale>,
              Locale,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}

/// Every staff record, inactive ones included (settings screen).

@ProviderFor(staff)
final staffProvider = StaffProvider._();

/// Every staff record, inactive ones included (settings screen).

final class StaffProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Employee>>,
          List<Employee>,
          FutureOr<List<Employee>>
        >
    with $FutureModifier<List<Employee>>, $FutureProvider<List<Employee>> {
  /// Every staff record, inactive ones included (settings screen).
  StaffProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'staffProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$staffHash();

  @$internal
  @override
  $FutureProviderElement<List<Employee>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<Employee>> create(Ref ref) {
    return staff(ref);
  }
}

String _$staffHash() => r'd9bbdd2e26d0b9f2400689ae8b1d8daa08cbe2d6';

/// Staff id -> e-mail of their account.

@ProviderFor(staffAccounts)
final staffAccountsProvider = StaffAccountsProvider._();

/// Staff id -> e-mail of their account.

final class StaffAccountsProvider
    extends
        $FunctionalProvider<
          AsyncValue<Map<String, String>>,
          Map<String, String>,
          FutureOr<Map<String, String>>
        >
    with
        $FutureModifier<Map<String, String>>,
        $FutureProvider<Map<String, String>> {
  /// Staff id -> e-mail of their account.
  StaffAccountsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'staffAccountsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$staffAccountsHash();

  @$internal
  @override
  $FutureProviderElement<Map<String, String>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<Map<String, String>> create(Ref ref) {
    return staffAccounts(ref);
  }
}

String _$staffAccountsHash() => r'792ea3a7f0df43c8ce8b6cc48928c3e2fb78dd2c';
