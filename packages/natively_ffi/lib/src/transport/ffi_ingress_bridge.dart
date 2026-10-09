import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

typedef _NotificationC = Void Function(Uint64 epoch);
typedef _VersionC = Uint32 Function();
typedef _ReadC =
    Int32 Function(
      Uint64 epoch,
      Pointer<Uint64> record,
      Pointer<Uint8> uri,
      Uint32 capacity,
    );
typedef _BindC =
    Int32 Function(
      Uint64 epoch,
      Pointer<NativeFunction<_NotificationC>> notify,
    );
typedef _AckC =
    Int32 Function(Uint64 epoch, Uint64 incarnation, Uint64 sequence);
typedef _UnbindC = Void Function(Uint64 epoch);

/// The original OS URI and stable native delivery identity, before route mapping.
final class NativeIngressDelivery {
  const NativeIngressDelivery({
    required this.hostIncarnation,
    required this.sequence,
    required this.sessionEpoch,
    required this.originalUri,
  });

  final int hostIncarnation;
  final int sequence;
  final int sessionEpoch;
  final String originalUri;
}

/// Ingress-only C ABI transport. It never resolves routes or owns settlement.
final class FfiIngressBridge {
  FfiIngressBridge._(this._library, this.epoch) {
    final prefix = Platform.isAndroid ? 'natively_android' : 'natively_ios';
    final version = _library.lookupFunction<_VersionC, int Function()>(
      '${prefix}_ingress_abi_version',
    );
    if (version() != 1) {
      throw StateError('Unsupported native ingress ABI version.');
    }
    _initial = _library
        .lookupFunction<
          _ReadC,
          int Function(int, Pointer<Uint64>, Pointer<Uint8>, int)
        >('${prefix}_ingress_initial');
    _next = _library
        .lookupFunction<
          _ReadC,
          int Function(int, Pointer<Uint64>, Pointer<Uint8>, int)
        >('${prefix}_ingress_next');
    _bind = _library
        .lookupFunction<
          _BindC,
          int Function(int, Pointer<NativeFunction<_NotificationC>>)
        >('${prefix}_ingress_bind');
    _ack = _library.lookupFunction<_AckC, int Function(int, int, int)>(
      '${prefix}_ingress_ack',
    );
    _unbind = _library.lookupFunction<_UnbindC, void Function(int)>(
      '${prefix}_ingress_unbind',
    );
  }

  factory FfiIngressBridge.fromPlatform(int epoch) {
    final library = Platform.isAndroid
        ? DynamicLibrary.open('libnatively_android.so')
        : DynamicLibrary.process();
    return FfiIngressBridge._(library, epoch);
  }

  static final _process = DynamicLibrary.process();
  static final _malloc = _process
      .lookupFunction<
        Pointer<Uint8> Function(IntPtr),
        Pointer<Uint8> Function(int)
      >('malloc');
  static final _free = _process
      .lookupFunction<
        Void Function(Pointer<Void>),
        void Function(Pointer<Void>)
      >('free');

  final DynamicLibrary _library;
  final int epoch;

  late final int Function(int, Pointer<Uint64>, Pointer<Uint8>, int) _initial;
  late final int Function(int, Pointer<Uint64>, Pointer<Uint8>, int) _next;
  late final int Function(int, Pointer<NativeFunction<_NotificationC>>) _bind;
  late final int Function(int, int, int) _ack;
  late final void Function(int) _unbind;

  NativeCallable<_NotificationC>? _notification;
  bool _closed = false;

  NativeIngressDelivery? readInitial() => _read(_initial);

  NativeIngressDelivery? readNext() => _read(_next);

  NativeIngressDelivery? _read(
    int Function(int, Pointer<Uint64>, Pointer<Uint8>, int) operation,
  ) {
    if (_closed) throw StateError('Native ingress bridge is closed.');
    final record = _malloc(32).cast<Uint64>();
    final uri = _malloc(8192);
    if (record == nullptr || uri == nullptr) {
      if (record != nullptr) _free(record.cast<Void>());
      if (uri != nullptr) _free(uri.cast<Void>());
      throw const OutOfMemoryError();
    }

    try {
      final result = operation(epoch, record, uri, 8192);
      if (result == 1) return null;
      if (result == -3 || result == -4) {
        throw const FormatException('Invalid native ingress envelope.');
      }
      if (result != 0) {
        throw StateError('Native ingress read failed: $result');
      }

      final incarnation = record[0];
      final sequence = record[1];
      final recordEpoch = record[2];
      final length = record[3];
      if (incarnation == 0 ||
          sequence == 0 ||
          recordEpoch != epoch ||
          length == 0 ||
          length > 8192) {
        throw const FormatException('Invalid native ingress envelope.');
      }
      final originalUri = utf8.decode(uri.asTypedList(length));
      return NativeIngressDelivery(
        hostIncarnation: incarnation,
        sequence: sequence,
        sessionEpoch: recordEpoch,
        originalUri: originalUri,
      );
    } finally {
      _free(record.cast<Void>());
      _free(uri.cast<Void>());
    }
  }

  void bind(void Function() onWarmAvailable) {
    if (_closed || _notification != null) {
      throw StateError('Native ingress bridge cannot bind twice.');
    }
    final callable = NativeCallable<_NotificationC>.listener((int signalEpoch) {
      if (!_closed && signalEpoch == epoch) onWarmAvailable();
    });
    _notification = callable;
    final result = _bind(epoch, callable.nativeFunction);
    if (result != 0) {
      _unbind(epoch);
      _notification = null;
      callable.close();
      throw StateError('Native ingress bind failed: $result');
    }
  }

  void acknowledge(NativeIngressDelivery delivery) {
    if (_closed || delivery.sessionEpoch != epoch) {
      throw StateError('Native ingress acknowledgement has a stale epoch.');
    }
    final result = _ack(epoch, delivery.hostIncarnation, delivery.sequence);
    if (result != 0) {
      throw StateError('Native ingress acknowledgement failed: $result');
    }
  }

  void close() {
    if (_closed) return;
    _closed = true;
    final callable = _notification;
    _unbind(epoch);
    _notification = null;
    callable?.close();
  }
}
