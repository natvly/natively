// Native to Dart event bridge for Natively.
//
// Conforms to docs/FFI_ABI.md, docs/RUNTIME_LIFECYCLE.md, and ARCHITECTURE.md.

import 'dart:convert';
import 'dart:ffi';

import 'package:natively_native_model/natively_native_model.dart';

import 'bindings.dart';

// POSIX memory allocation for event simulation
final DynamicLibrary _processLib = DynamicLibrary.process();
final Pointer<Uint8> Function(int) _posixMalloc = _processLib
    .lookupFunction<
      Pointer<Uint8> Function(IntPtr),
      Pointer<Uint8> Function(int)
    >('malloc');
final void Function(Pointer<Void>) _posixFree = _processLib
    .lookupFunction<Void Function(Pointer<Void>), void Function(Pointer<Void>)>(
      'free',
    );

/// Bridges native platform events from the iOS host back into Dart.
class FfiEventBridge {
  FfiEventBridge({required this.bindings, required this.onEvent}) {
    _callable = NativeCallable<NativeEventCallback>.isolateLocal(
      _nativeCallback,
    );
    bindings.registerEventDispatcher(_callable.nativeFunction);
  }

  /// The active C ABI bindings.
  final NativelyFfiBindings bindings;

  /// Dart callback invoked when a native event arrives.
  final void Function(NativeEventDescriptor descriptor, [Object? payload])
  onEvent;

  late final NativeCallable<NativeEventCallback> _callable;

  void _nativeCallback(
    int nodeId,
    Pointer<Char> eventTypePtr,
    Pointer<Uint8> payloadPtr,
    int payloadLen,
  ) {
    final eventType = _readCString(eventTypePtr);
    final descriptor = NativeEventDescriptor(
      nodeId: NativeNodeId(nodeId),
      eventType: eventType,
    );
    onEvent(descriptor);
  }

  /// Simulates/triggers an event on the native host for testing.
  int triggerEvent(int nodeId, String eventType) {
    final encoded = utf8.encode(eventType);
    final ptr = _posixMalloc(encoded.length + 1).cast<Uint8>();
    try {
      for (var i = 0; i < encoded.length; i++) {
        ptr[i] = encoded[i];
      }
      ptr[encoded.length] = 0; // NUL terminator
      return bindings.triggerEvent(nodeId, ptr.cast<Char>());
    } finally {
      _posixFree(ptr.cast<Void>());
    }
  }

  static String _readCString(Pointer<Char> ptr) {
    if (ptr == nullptr) return '';
    final codeUnits = <int>[];
    var p = ptr.cast<Uint8>();
    while (p.value != 0) {
      codeUnits.add(p.value);
      p = Pointer.fromAddress(p.address + 1);
    }
    return utf8.decode(codeUnits);
  }

  /// Closes the native callable and cleans up resources.
  void close() {
    _callable.close();
  }
}
