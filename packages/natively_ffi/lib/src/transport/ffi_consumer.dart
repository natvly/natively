// Production FFI mutation consumer for Natively.
//
// Conforms to docs/FFI_ABI.md, docs/MUTATION_ORDERING.md, and ARCHITECTURE.md.

import 'dart:ffi';
import 'dart:typed_data';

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

    final result = _send(bytes, (pointer, length) {
      _commitCallCount++;
      if (batch.detachedRemovalRoot case final oldRoot?) {
        final guardedApply = bindings.applyDetachedOrdinaryRemoval;
        if (guardedApply == null) {
          throw NativelyHostException(
            NativeHostErrorCode.errorPublicationPlatformUnavailable.code,
            'The host does not support guarded detached removal.',
          );
        }
        return guardedApply(pointer, length, oldRoot.value);
      }
      return bindings.applyMutations(pointer, length);
    });
    if (result != NativeHostErrorCode.ok.code) {
      final oldRoot = batch.detachedRemovalRoot;
      throw NativelyHostException(
        result,
        oldRoot == null
            ? null
            : 'Guarded detached ordinary removal for node ${oldRoot.value}.',
      );
    }
  }

  bool applyStandaloneAccessoryFrames(
    MutationBatch batch,
    NativeApplyMutationsFn apply,
  ) {
    return batch.isNotEmpty &&
        _send(encoder.encode(batch), apply) == NativeHostErrorCode.ok.code;
  }

  static int _send(Uint8List bytes, int Function(Pointer<Uint8>, int) send) {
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
      return send(ptr, bytes.length);
    } finally {
      _free(ptr);
    }
  }
}
