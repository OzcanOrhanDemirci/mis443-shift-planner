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

String _$planViewHash() => r'd07b74ba54489655b9bddde98689224fb0023601';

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

String _$publishedViewHash() => r'5f0032717669b4a3f35e7f0a2ebd918fd24d1bc9';
