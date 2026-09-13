import 'dart:ffi';

typedef _AbiVersionC = Uint32 Function();
typedef NativeAbiVersionFn = int Function();

typedef _ApplyMutationsC = Int32 Function(Pointer<Uint8> bytes, Size length);
typedef NativeApplyMutationsFn = int Function(Pointer<Uint8> bytes, int length);

typedef NativeEventCallback =
    Void Function(
      Uint64 nodeId,
      Pointer<Char> eventType,
      Pointer<Uint8> payload,
      Size payloadLen,
    );

typedef _RegisterEventDispatcherC =
    Void Function(Pointer<NativeFunction<NativeEventCallback>> callback);
typedef NativeRegisterEventDispatcherFn =
    void Function(Pointer<NativeFunction<NativeEventCallback>> callback);

typedef _SetRootViewC = Void Function(Pointer<Void> hostView);
typedef NativeSetRootViewFn = void Function(Pointer<Void> hostView);

typedef _MountContentRootC = Int32 Function(Uint64 nodeId);
typedef NativeMountContentRootFn = int Function(int nodeId);

typedef _ResetC = Void Function();
typedef NativeResetFn = void Function();

typedef _GetViewC = Pointer<Void> Function(Uint64 nodeId);
typedef NativeGetViewFn = Pointer<Void> Function(int nodeId);

typedef _ViewCountC = Size Function();
typedef NativeViewCountFn = int Function();

typedef _TriggerEventC = Int32 Function(Uint64 nodeId, Pointer<Char> eventType);
typedef NativeTriggerEventFn =
    int Function(int nodeId, Pointer<Char> eventType);

class NativelyFfiBindings {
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

  final NativeAbiVersionFn abiVersion;
  final NativeApplyMutationsFn applyMutations;
  final NativeRegisterEventDispatcherFn registerEventDispatcher;
  final NativeSetRootViewFn setRootView;
  final NativeMountContentRootFn mountContentRoot;
  final NativeResetFn reset;
  final NativeGetViewFn getView;
  final NativeViewCountFn viewCount;
  final NativeTriggerEventFn triggerEvent;
}
