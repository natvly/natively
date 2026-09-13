import 'dart:convert';
import 'dart:ffi';
import 'dart:typed_data';

import 'package:natively_native_model/natively_native_model.dart';

import 'bindings.dart';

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

class FfiEventBridge {
  FfiEventBridge({required this.bindings, required this.onEvent}) {
    _callable = NativeCallable<NativeEventCallback>.isolateLocal(
      _nativeCallback,
    );
    bindings.registerEventDispatcher(_callable.nativeFunction);
  }

  final NativelyFfiBindings bindings;
  final void Function(NativeEventDescriptor descriptor, [Object? payload])
  onEvent;
  late final NativeCallable<NativeEventCallback> _callable;
  bool _closed = false;

  void _nativeCallback(
    int nodeId,
    Pointer<Char> eventTypePtr,
    Pointer<Uint8> payloadPtr,
    int payloadLen,
  ) {
    if (_closed) return;
    final descriptor = NativeEventDescriptor(
      nodeId: NativeNodeId(nodeId),
      eventType: _readCString(eventTypePtr),
    );
    Object? payload;
    if (payloadPtr != nullptr && payloadLen > 0) {
      payload = Uint8List.fromList(payloadPtr.asTypedList(payloadLen));
    }
    onEvent(descriptor, payload);
  }

  int triggerEvent(int nodeId, String eventType) {
    final encoded = utf8.encode(eventType);
    final ptr = _posixMalloc(encoded.length + 1);
    try {
      for (var i = 0; i < encoded.length; i++) {
        ptr[i] = encoded[i];
      }
      ptr[encoded.length] = 0;
      return bindings.triggerEvent(nodeId, ptr.cast<Char>());
    } finally {
      _posixFree(ptr.cast<Void>());
    }
  }

  static String _readCString(Pointer<Char> ptr) {
    if (ptr == nullptr) return '';
    final units = <int>[];
    var address = ptr.cast<Uint8>().address;
    while (true) {
      final value = Pointer<Uint8>.fromAddress(address).value;
      if (value == 0) break;
      units.add(value);
      address++;
    }
    return utf8.decode(units);
  }

  void close() {
    if (_closed) return;
    _closed = true;
    // Native must stop retaining the callback pointer before Dart releases it.
    bindings.registerEventDispatcher(nullptr);
    _callable.close();
  }
}
