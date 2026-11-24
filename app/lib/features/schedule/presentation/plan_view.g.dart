// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'plan_view.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(planView)
final planViewProvider = PlanViewProvider._();

final class PlanViewProvider
    extends $FunctionalProvider<PlanView?, PlanView?, PlanView?>
    with $Provider<PlanView?> {
  PlanViewProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'planViewProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$planViewHash();

  @$internal
  @override
  $ProviderElement<PlanView?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  PlanView? create(Ref ref) {
    return planView(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PlanView? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PlanView?>(value),
    );
  }
}

String _$planViewHash() => r'b6e74fe32f956dfd068bce305afe0dba857d9217';

/// The published plan of the week, for employee screens.

@ProviderFor(publishedView)
final publishedViewProvider = PublishedViewProvider._();

/// The published plan of the week, for employee screens.

final class PublishedViewProvider
    extends $FunctionalProvider<PlanView?, PlanView?, PlanView?>
    with $Provider<PlanView?> {
  /// The published plan of the week, for employee screens.
  PublishedViewProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'publishedViewProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$publishedViewHash();

  @$internal
  @override
  $ProviderElement<PlanView?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  PlanView? create(Ref ref) {
    return publishedView(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PlanView? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PlanView?>(value),
    );
  }
}

String _$publishedViewHash() => r'cfac3eebfd1580475bcaa1b10160e571a9a42fef';
