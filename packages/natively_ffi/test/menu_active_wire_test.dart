import 'dart:typed_data';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:test/test.dart';

void main() {
  // Independently specified ABI v8 header + 0x10, node 42, owner 7, true.
  final golden = Uint8List.fromList([
    0x4e,
    0x41,
    0x54,
    0x56,
    8,
    0,
    0,
    0,
    1,
    0,
    0,
    0,
    18,
    0,
    0,
    0,
    0x10,
    42,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    7,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1,
  ]);
  const command = MenuActiveMutation(
    id: NativeNodeId(42),
    owner: 7,
    active: true,
  );

  test('MENU_ACTIVE literal fixture encodes and decodes canonically', () {
    expect(
      const BinaryMutationBatchEncoder().encode(MutationBatch([command])),
      golden,
    );
    expect(
      const BinaryMutationBatchDecoder().decode(golden).mutations.single,
      command,
    );
  });

  test(
    'MENU_ACTIVE rejects invalid bool, zero/oversized owner and truncation',
    () {
      for (final offsetValue in [(33, 2), (25, 0), (32, 128)]) {
        final invalid = Uint8List.fromList(golden)
          ..[offsetValue.$1] = offsetValue.$2;
        expect(
          () => const BinaryMutationBatchDecoder().decode(invalid),
          throwsA(isA<Exception>()),
        );
      }
      expect(
        () => const BinaryMutationBatchDecoder().decode(
          Uint8List.sublistView(golden, 0, 33),
        ),
        throwsA(isA<Exception>()),
      );
    },
  );
}
