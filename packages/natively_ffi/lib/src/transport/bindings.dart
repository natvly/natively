import 'dart:ffi';

/// Native C function signature for querying the host ABI version.
typedef _AbiVersionC = Uint32 Function();

/// Dart signature for querying the host ABI version.
typedef NativeAbiVersionFn = int Function();

/// Native C function signature for applying a contiguous mutation buffer.
/// Uses fixed-width [Uint64] length parameter.
typedef _ApplyMutationsC = Int32 Function(Pointer<Uint8> bytes, Uint64 length);

/// Dart signature for applying a contiguous mutation buffer.
typedef NativeApplyMutationsFn = int Function(Pointer<Uint8> bytes, int length);

/// Native C callback signature for event dispatching from native host to Dart.
/// Uses fixed-width [Uint64] payload length parameter.
typedef NativeEventCallback =
    Void Function(
      Uint64 nodeId,
      Pointer<Char> eventType,
      Pointer<Uint8> payload,
      Uint64 payloadLen,
    );

/// Native C function signature for registering an event dispatcher callback.
typedef _RegisterEventDispatcherC =
    Void Function(Pointer<NativeFunction<NativeEventCallback>> callback);

/// Dart signature for registering an event dispatcher callback.
typedef NativeRegisterEventDispatcherFn =
    void Function(Pointer<NativeFunction<NativeEventCallback>> callback);

/// Native C function signature for setting the externally owned platform root view.
typedef _SetRootViewC = Void Function(Pointer<Void> hostView);

/// Dart signature for setting the externally owned platform root view.
typedef NativeSetRootViewFn = void Function(Pointer<Void> hostView);

/// Native C function signature for explicitly mounting a logical node as content root.
typedef _MountContentRootC = Int32 Function(Uint64 nodeId);

/// Dart signature for explicitly mounting a logical node as content root.
typedef NativeMountContentRootFn = int Function(int nodeId);

/// Native C function signature for resetting all host state.
typedef _ResetC = Void Function();

/// Dart signature for resetting all host state.
typedef NativeResetFn = void Function();

/// Native C function signature for inspecting a registered view pointer.
typedef _GetViewC = Pointer<Void> Function(Uint64 nodeId);

/// Dart signature for inspecting a registered view pointer.
typedef NativeGetViewFn = Pointer<Void> Function(int nodeId);

/// Native C function signature for querying the host registry view count.
/// Uses fixed-width [Uint64] return type.
typedef _ViewCountC = Uint64 Function();

/// Dart signature for querying the host registry view count.
typedef NativeViewCountFn = int Function();

/// Native C function signature for injecting a test event.
typedef _TriggerEventC = Int32 Function(Uint64 nodeId, Pointer<Char> eventType);

/// Dart signature for injecting a test event.
typedef NativeTriggerEventFn =
    int Function(int nodeId, Pointer<Char> eventType);

/// Direct FFI bindings to the canonical Natively C host ABI.
///
/// Encapsulates all dynamic function lookups from the native host library
/// (e.g. `libNativelyIos.dylib` or process symbols on iOS).
/// All length and count parameters use fixed-width 64-bit integer types
/// to preserve cross-platform ABI stability.
class NativelyFfiBindings {
  /// Resolves all C ABI function pointers from [library].
  NativelyFfiBindings(DynamicLibrary library)
    : abiVersion = library.lookupFunction<_AbiVersionC, NativeAbiVersionFn>(
        'natively_ios_abi_version',
      ),
      applyMutations = library
          .lookupFunction<_ApplyMutationsC, NativeApplyMutationsFn>(
            'natively_ios_apply_mutations',
          ),
      registerEventDispatcher = library
          .lookupFunction<
            _RegisterEventDispatcherC,
            NativeRegisterEventDispatcherFn
          >('natively_ios_register_event_dispatcher'),
      setRootView = library.lookupFunction<_SetRootViewC, NativeSetRootViewFn>(
        'natively_ios_set_root_view',
      ),
      mountContentRoot = library
          .lookupFunction<_MountContentRootC, NativeMountContentRootFn>(
            'natively_ios_mount_content_root',
          ),
      reset = library.lookupFunction<_ResetC, NativeResetFn>(
        'natively_ios_reset',
      ),
      getView = library.lookupFunction<_GetViewC, NativeGetViewFn>(
        'natively_ios_get_view',
      ),
      viewCount = library.lookupFunction<_ViewCountC, NativeViewCountFn>(
        'natively_ios_view_count',
      ),
      triggerEvent = library
          .lookupFunction<_TriggerEventC, NativeTriggerEventFn>(
            'natively_ios_trigger_event',
          );

  /// Returns the host ABI version.
  final NativeAbiVersionFn abiVersion;

  /// Commits a binary mutation buffer atomically to the host.
  final NativeApplyMutationsFn applyMutations;

  /// Registers or unregisters the native event dispatcher callback.
  final NativeRegisterEventDispatcherFn registerEventDispatcher;

  /// Sets the host's container root view pointer.
  final NativeSetRootViewFn setRootView;

  /// Explicitly mounts an existing node as the content root.
  final NativeMountContentRootFn mountContentRoot;

  /// Resets all host state (registry, recognizers, dispatcher).
  final NativeResetFn reset;

  /// Test inspection: retrieves a native view pointer for [nodeId].
  final NativeGetViewFn getView;

  /// Test inspection: returns the count of active registered views.
  final NativeViewCountFn viewCount;

  /// Test injection: programmatically fires an event on [nodeId].
  final NativeTriggerEventFn triggerEvent;
}
