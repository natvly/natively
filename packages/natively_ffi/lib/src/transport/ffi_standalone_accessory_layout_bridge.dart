import 'dart:ffi';

import '../wire/environment_wire.dart';

typedef _Prepare = Int32 Function(Uint64, Uint64, Pointer<Uint8>, Uint64);
typedef _RegisterNative = Void Function(Pointer<NativeFunction<_Prepare>>);
typedef _Register = void Function(Pointer<NativeFunction<_Prepare>>);
typedef _ApplyNative = Int32 Function(Uint64, Uint64, Pointer<Uint8>, Uint64);
typedef _Apply = int Function(int, int, Pointer<Uint8>, int);

/// Owns ADR-0057's optional isolate-local allocation callback.
final class FfiStandaloneAccessoryLayoutBridge {
  FfiStandaloneAccessoryLayoutBridge({
    DynamicLibrary? library,
    required this.prepare,
  }) {
    library ??= DynamicLibrary.process();
    const versionName = 'natively_ios_standalone_accessory_layout_abi_version';
    const registerName =
        'natively_ios_set_standalone_accessory_layout_preparer';
    const applyName = 'natively_ios_apply_standalone_accessory_frames';
    if (!library.providesSymbol(versionName) ||
        !library.providesSymbol(registerName) ||
        !library.providesSymbol(applyName) ||
        library.lookupFunction<Uint32 Function(), int Function()>(
              versionName,
            )() !=
            1) {
      return;
    }
    final register = library.lookupFunction<_RegisterNative, _Register>(
      registerName,
    );
    _register = register;
    _apply = library.lookupFunction<_ApplyNative, _Apply>(applyName);
    final callable = NativeCallable<_Prepare>.isolateLocal(
      _prepare,
      exceptionalReturn: 4,
    );
    try {
      register(callable.nativeFunction);
      _callable = callable;
    } catch (_) {
      register(nullptr);
      callable.close();
      rethrow;
    }
  }

  final int Function(int footer, int root, NativeEnvironmentSnapshot offer)
  prepare;
  NativeCallable<_Prepare>? _callable;
  _Register? _register;
  _Apply? _apply;
  bool _closed = false;

  int _prepare(int footer, int root, Pointer<Uint8> bytes, int length) {
    if (_closed || footer <= 0 || root <= 0 || footer == root) return 2;
    if (bytes == nullptr || length != NativeEnvironmentCodec.rootPacketSize) {
      return 3;
    }
    try {
      final offer = NativeEnvironmentCodec.decodeRoot(
        bytes.asTypedList(length),
      );
      return prepare(footer, root, offer);
    } on FormatException {
      return 3;
    }
  }

  int apply(int footer, int root, Pointer<Uint8> bytes, int length) {
    if (_closed || _apply == null) return -13;
    return _apply!(footer, root, bytes, length);
  }

  void close() {
    if (_closed) return;
    _closed = true;
    final callable = _callable;
    if (callable == null) return;
    // The host must release the executable pointer before the isolate.
    _register!(nullptr);
    callable.close();
    _callable = null;
  }
}
