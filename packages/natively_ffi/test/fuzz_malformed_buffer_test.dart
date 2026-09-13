// Deterministic fuzzing tests for binary wire decoder safety.
//
// Conforms to docs/FFI_ABI.md and docs/TESTING.md.

import 'dart:math';
import 'dart:typed_data';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:test/test.dart';

void main() {
  const encoder = BinaryMutationBatchEncoder();
  const decoder = BinaryMutationBatchDecoder();

  group('Deterministic Wire Decoder Fuzzing & Safety', () {
    const seed = 1337;
    final random = Random(seed);

    final validBatch = MutationBatch([
      const CreateNodeMutation(
        id: NativeNodeId(1),
        viewType: NativeViewType('container'),
      ),
      const SetFrameMutation(
        id: NativeNodeId(1),
        frame: Rect.fromLTWH(0, 0, 320, 480),
      ),
      const SetPropertyMutation(
        id: NativeNodeId(1),
        name: 'backgroundColor',
        value: NativeValue.color(0xFF00FF00),
      ),
      const CreateNodeMutation(
        id: NativeNodeId(2),
        viewType: NativeViewType('button'),
      ),
      const SetFrameMutation(
        id: NativeNodeId(2),
        frame: Rect.fromLTWH(20, 20, 100, 50),
      ),
      const SetPropertyMutation(
        id: NativeNodeId(2),
        name: 'title',
        value: NativeValue.string('Tap Me! 🎯'),
      ),
      const RegisterEventMutation(id: NativeNodeId(2), eventType: 'tap'),
      const InsertChildMutation(
        parentId: NativeNodeId(1),
        childId: NativeNodeId(2),
        index: 0,
      ),
    ]);

    final validBytes = encoder.encode(validBatch);

    test('safe against truncation at every byte boundary', () {
      for (var cut = 0; cut < validBytes.length; cut++) {
        final truncated = validBytes.sublist(0, cut);
        try {
          decoder.decode(truncated);
        } on NativelyWireFormatException {
          // Expected controlled rejection
        } catch (e, stack) {
          fail(
            'Unexpected crash on truncation at offset $cut with seed $seed: $e\n$stack',
          );
        }
      }
    });

    test('safe against single-byte bit flips across all byte positions', () {
      for (var pos = 0; pos < validBytes.length; pos++) {
        for (var bit = 0; bit < 8; bit++) {
          final corrupted = Uint8List.fromList(validBytes);
          corrupted[pos] ^= (1 << bit);

          try {
            decoder.decode(corrupted);
          } on NativelyWireFormatException {
            // Expected controlled rejection
          } catch (e, stack) {
            fail(
              'Unexpected crash on bit flip at byte $pos, bit $bit with seed $seed: $e\n$stack',
            );
          }
        }
      }
    });

    test(
      'safe against 500 completely random payload buffers of varying lengths',
      () {
        for (var iteration = 0; iteration < 500; iteration++) {
          final length = random.nextInt(512);
          final randomBytes = Uint8List(length);
          for (var i = 0; i < length; i++) {
            randomBytes[i] = random.nextInt(256);
          }

          try {
            decoder.decode(randomBytes);
          } on NativelyWireFormatException {
            // Expected controlled rejection
          } catch (e, stack) {
            fail(
              'Unexpected crash on random buffer iteration $iteration (length $length) with seed $seed: $e\n$stack',
            );
          }
        }
      },
    );
  });
}
