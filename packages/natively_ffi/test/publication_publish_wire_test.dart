import 'dart:io';
import 'dart:typed_data';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:test/test.dart';

void main() {
  const identity = NativePublicationIdentity(
    sessionEpoch: 1,
    boundaryNodeId: NativeNodeId(2),
    publicationId: 3,
    expectedPublishedGeneration: 0,
    candidateRootId: NativeNodeId(4),
  );
  const publish = PublicationPublishMutation(
    identity: identity,
    stageRevision: 1,
    mutations: [
      RemoveChildMutation(parentId: NativeNodeId(2), childId: NativeNodeId(5)),
      DeleteNodeMutation(id: NativeNodeId(5)),
      CreateNodeMutation(
        id: NativeNodeId(4),
        viewType: NativeViewType('UIView'),
      ),
      InsertChildMutation(
        parentId: NativeNodeId(2),
        childId: NativeNodeId(4),
        index: 0,
      ),
    ],
  );

  test('PUBLISH matches the literal Android ABI-v9 fixture', () {
    final fixture =
        File('test/fixtures/publication_publish_v9.hex').existsSync()
        ? File('test/fixtures/publication_publish_v9.hex')
        : File(
            'packages/natively_ffi/test/fixtures/publication_publish_v9.hex',
          );
    final literal = fixture
        .readAsStringSync()
        .trim()
        .split(RegExp(r'\s+'))
        .map((byte) => int.parse(byte, radix: 16))
        .toList();
    final encoded = const BinaryMutationBatchEncoder().encode(
      MutationBatch([publish]),
    );
    expect(encoded, literal);
    final data = ByteData.sublistView(encoded);
    expect(data.getUint8(17), 3);
    expect(data.getUint32(18, Endian.little), 120);
    expect(data.getUint32(70, Endian.little), 4);
    expect(data.getUint32(74, Endian.little), 64);

    final decoded = const BinaryMutationBatchDecoder().decode(encoded);
    final result = decoded.mutations.single as PublicationPublishMutation;
    expect(result.identity, identity);
    expect(result.stageRevision, 1);
    expect(result.mutations, publish.mutations);
  });

  test(
    'PUBLISH rejects truncation, malformed lengths, and nested publication',
    () {
      final encoded = const BinaryMutationBatchEncoder().encode(
        MutationBatch([publish]),
      );
      for (var length = 0; length < encoded.length; length++) {
        expect(
          () => const BinaryMutationBatchDecoder().decode(
            Uint8List.sublistView(encoded, 0, length),
          ),
          throwsFormatException,
          reason: 'Accepted prefix of length $length',
        );
      }
      final malformed = Uint8List.fromList(encoded)..[74] = 0;
      expect(
        () => const BinaryMutationBatchDecoder().decode(malformed),
        throwsFormatException,
      );
      expect(
        () => const BinaryMutationBatchEncoder().encode(
          MutationBatch([
            PublicationPublishMutation(
              identity: identity,
              stageRevision: 1,
              mutations: [
                PublicationOpenMutation(
                  identity: identity,
                  oldRootId: const NativeNodeId(5),
                  scopeKind: 0,
                ),
              ],
            ),
          ]),
        ),
        throwsArgumentError,
      );
    },
  );
}
