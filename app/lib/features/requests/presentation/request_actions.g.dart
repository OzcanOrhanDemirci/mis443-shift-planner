// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'request_actions.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The request flow: message -> /parse-request -> rule check and repair
/// proposal -> (swap: counterpart accepts) -> manager approves, which
/// writes a new plan version.

@ProviderFor(RequestActions)
final requestActionsProvider = RequestActionsProvider._();

/// The request flow: message -> /parse-request -> rule check and repair
/// proposal -> (swap: counterpart accepts) -> manager approves, which
/// writes a new plan version.
final class RequestActionsProvider
    extends $NotifierProvider<RequestActions, RequestActionState> {
  /// The request flow: message -> /parse-request -> rule check and repair
  /// proposal -> (swap: counterpart accepts) -> manager approves, which
  /// writes a new plan version.
  RequestActionsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'requestActionsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$requestActionsHash();

  @$internal
  @override
  RequestActions create() => RequestActions();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RequestActionState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RequestActionState>(value),
    );
  }
}

String _$requestActionsHash() => r'19e380e8fda74efa238b38f10745f62da2da3016';

/// The request flow: message -> /parse-request -> rule check and repair
/// proposal -> (swap: counterpart accepts) -> manager approves, which
/// writes a new plan version.

abstract class _$RequestActions extends $Notifier<RequestActionState> {
  RequestActionState build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<RequestActionState, RequestActionState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<RequestActionState, RequestActionState>,
              RequestActionState,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
