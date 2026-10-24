import 'dart:ffi';

import 'bindings.dart';

/// Owns registration and lifetime of ADR-0043's optional isolate-local callback.
/// The same scalar handler may be used by a synchronous development transport.
class FfiLazyRangeBridge {
  FfiLazyRangeBridge({required this.bindings, required this.onPrepare}) {
    final version = bindings.lazyRangePreparationAbiVersion?.call();
    if (version != 1 || bindings.setLazyRangePreparer == null) return;
    final callable = NativeCallable<NativePrepareVisibleRange>.isolateLocal(
      _prepare,
      exceptionalReturn: 6,
    );
    try {
      bindings.setLazyRangePreparer!(callable.nativeFunction);
      _callable = callable;
    } catch (_) {
      bindings.setLazyRangePreparer!(nullptr);
      callable.close();
      rethrow;
    }
  }

  final NativelyFfiBindings bindings;
  final int Function(int, double, double, double, double, double) onPrepare;
  NativeCallable<NativePrepareVisibleRange>? _callable;
  bool _closed = false;

  bool get available => _callable != null && !_closed;

  int _prepare(
    int id,
    double offset,
    double width,
    double height,
    double start,
    double end,
  ) => _closed ? 3 : onPrepare(id, offset, width, height, start, end);

  void close() {
    if (_closed) return;
    _closed = true;
    final callable = _callable;
    if (callable == null) return;
    // Unregister before freeing the function pointer. A failed unregister must
    // retain the callable so the host can never invoke freed executable memory.
    bindings.setLazyRangePreparer!(nullptr);
    callable.close();
    _callable = null;
  }
}
