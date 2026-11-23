// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'plan_actions.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Manager actions on the week's plan: build it with the engine, publish
/// it (the manager's approval), and hand edits checked by /validate.

@ProviderFor(PlanActions)
final planActionsProvider = PlanActionsProvider._();

/// Manager actions on the week's plan: build it with the engine, publish
/// it (the manager's approval), and hand edits checked by /validate.
final class PlanActionsProvider
    extends $NotifierProvider<PlanActions, PlanActionState> {
  /// Manager actions on the week's plan: build it with the engine, publish
  /// it (the manager's approval), and hand edits checked by /validate.
  PlanActionsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'planActionsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$planActionsHash();

  @$internal
  @override
  PlanActions create() => PlanActions();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PlanActionState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PlanActionState>(value),
    );
  }
}

String _$planActionsHash() => r'9a77741173ee93eef05e99f28c66885e452dfa96';

/// Manager actions on the week's plan: build it with the engine, publish
/// it (the manager's approval), and hand edits checked by /validate.

abstract class _$PlanActions extends $Notifier<PlanActionState> {
  PlanActionState build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<PlanActionState, PlanActionState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<PlanActionState, PlanActionState>,
              PlanActionState,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
