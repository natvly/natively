// Production FFI mutation consumer for Natively.
//
// Conforms to docs/FFI_ABI.md, docs/MUTATION_ORDERING.md, and ARCHITECTURE.md.

import 'dart:ffi';

import 'package:natively_native_model/natively_native_model.dart';

import '../wire/encoder.dart';
import '../wire/protocol.dart';
import 'bindings.dart';

final _malloc = DynamicLibrary.process()
    .lookupFunction<
      Pointer<Uint8> Function(IntPtr),
      Pointer<Uint8> Function(int)
    >('malloc');

final _free = DynamicLibrary.process()
    .lookupFunction<Void Function(Pointer), void Function(Pointer)>('free');

/// Production [MutationConsumer] that encodes canonical [MutationBatch]es into
/// the binary wire format and transmits them across the C ABI via a single
/// synchronous commit call.
class FfiMutationConsumer implements MutationConsumer {
  FfiMutationConsumer({
    required this.bindings,
    this.encoder = const BinaryMutationBatchEncoder(),
  });

  /// The active C ABI bindings.
  final NativelyFfiBindings bindings;

  /// The binary wire encoder.
  final BinaryMutationBatchEncoder encoder;

  int _commitCallCount = 0;

  /// Number of render-boundary commit calls made across this consumer's lifetime.
  int get commitCallCount => _commitCallCount;

  int _lastEncodedByteSize = 0;

  /// Byte size of the most recently encoded mutation batch.
  int get lastEncodedByteSize => _lastEncodedByteSize;

  /// Resets the commit call counter (used by tests and benchmarks).
  void resetCommitCallCount() {
    _commitCallCount = 0;
  }

  @override
  void consume(MutationBatch batch) {
    // Empty batches are no-ops from the framework's perspective and do not
    // perform unnecessary boundary work per docs/FFI_ABI.md.
    if (batch.isEmpty) {
      _lastEncodedByteSize = 0;
      return;
    }

    final bytes = encoder.encode(batch);
    _lastEncodedByteSize = bytes.length;

    final ptr = _malloc(bytes.length);
    if (ptr == nullptr) {
      throw NativelyHostException(
        NativeHostErrorCode.errorNullPointer.code,
        'Failed to allocate native memory for mutation batch',
      );
    }

    try {
      final nativeBytes = ptr.asTypedList(bytes.length);
      nativeBytes.setAll(0, bytes);

      _commitCallCount++;
      final result = bindings.applyMutations(ptr, bytes.length);

      if (result != NativeHostErrorCode.ok.code) {
        throw NativelyHostException(result);
      }
    } finally {
      _free(ptr);
    }
  }
}
