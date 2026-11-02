import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:typed_data';

import 'package:natively_native_model/natively_native_model.dart';

import 'bindings.dart';
import '../wire/environment_wire.dart';

const String _nativeDiagnosticEventType = '__natively_diagnostic__';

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

/// Bridges asynchronous and synchronous native events across the C FFI boundary.
///
/// Manages the lifecycle of a [NativeCallable] isolate-local callback pointer
/// registered with the native host. When an event fires in the native host,
/// the C callback converts raw pointers into platform-neutral [NativeEventDescriptor]
/// objects and invokes [onEvent].
///
/// Threading & Lifetime Invariants:
/// - The native callback executes on the platform UI thread.
/// - The callback must be unregistered from the native host before closing the
///   [NativeCallable] to prevent dangling function pointer invocations.
class FfiEventBridge {
  /// Creates an event bridge and registers its [NativeCallable] with [bindings].
  FfiEventBridge({required this.bindings, required this.onEvent}) {
    _callable = NativeCallable<NativeEventCallback>.isolateLocal(
      _nativeCallback,
    );
    try {
      bindings.registerEventDispatcher(_callable.nativeFunction);
    } catch (_) {
      // Registration may have stored the pointer before reporting failure.
      bindings.registerEventDispatcher(nullptr);
      _callable.close();
      rethrow;
    }
  }

  /// Low-level FFI bindings to the native host.
  final NativelyFfiBindings bindings;

  /// Dispatch handler receiving decoded native events.
  final void Function(NativeEventDescriptor descriptor, [Object? payload])
  onEvent;

  late final NativeCallable<NativeEventCallback> _callable;
  bool _closed = false;
  int _dispatchCount = 0;

  /// Number of non-diagnostic native events delivered to [onEvent].
  int get dispatchCount => _dispatchCount;

  /// Internal C callback entry point invoked by the native host.
  void _nativeCallback(
    int nodeId,
    Pointer<Char> eventTypePtr,
    Pointer<Uint8> payloadPtr,
    int payloadLen,
  ) {
    if (_closed) return;
    final eventType = _readCString(eventTypePtr);
    final payload = payloadPtr != nullptr && payloadLen > 0
        ? Uint8List.fromList(payloadPtr.asTypedList(payloadLen))
        : null;

    if (eventType == _nativeDiagnosticEventType) {
      if (payload != null && payload.isNotEmpty) {
        // Native platform logs are not guaranteed to be attached to the
        // managed runtime process. Re-emit the diagnostic from Dart so it is
        // consistently visible in `natively run` on Android and iOS.
        print(utf8.decode(payload, allowMalformed: true));
      }
      return;
    }

    final descriptor = NativeEventDescriptor(
      nodeId: NativeNodeId(nodeId),
      eventType: eventType,
    );
    _dispatchCount++;
    try {
      onEvent(descriptor, eventType == 'searchEnvironment' && payload != null
          ? NativeEnvironmentCodec.decodeRoot(payload) : payload);
    } catch (error, stack) {
      // An exception cannot cross this isolate-local native callback; it would
      // be lost. Report it as an ordinary uncaught error so the original cause
      // (for example a build failure during a native-requested frame) stays
      // visible instead of only its downstream consequences.
      Zone.current.handleUncaughtError(error, stack);
    }
  }

  /// Programmatically triggers an event via the native host test entry point.
  ///
  /// Allocates a temporary null-terminated C string for [eventType] and frees it
  /// immediately upon return.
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

  /// Unregisters the callback from the native host and closes the [NativeCallable].
  ///
  /// Guarantees that the native host will not call a closed callable pointer.
  void close() {
    if (_closed) return;
    _closed = true;
    // Native must stop retaining the callback pointer before Dart releases it.
    bindings.registerEventDispatcher(nullptr);
    _callable.close();
  }
}
