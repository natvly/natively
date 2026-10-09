import 'dart:io';
import 'dart:typed_data';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:test/test.dart';

Uint8List _literalFixture() {
  final local = File('test/fixtures/publication_open_v5.hex');
  final fixture = local.existsSync()
      ? local
      : File('packages/natively_ffi/test/fixtures/publication_open_v5.hex');
  final hex = fixture.readAsStringSync().trim();

  return Uint8List.fromList([
    for (var offset = 0; offset < hex.length; offset += 2)
      int.parse(hex.substring(offset, offset + 2), radix: 16),
  ]);
}

void main() {
  const open = PublicationOpenMutation(
    identity: NativePublicationIdentity(
      sessionEpoch: 1,
      boundaryNodeId: NativeNodeId(2),
      publicationId: 3,
      expectedPublishedGeneration: 0,
      candidateRootId: NativeNodeId(4),
    ),
    oldRootId: NativeNodeId(5),
    scopeKind: 0,
  );

  test(
    'PUBLICATION OPEN matches the literal ABI-v5 cross-language fixture',
    () {
      final fixture = _literalFixture();
      final encoded = const BinaryMutationBatchEncoder().encode(
        MutationBatch([open]),
      );

      expect(encoded, fixture);
      final decoded = const BinaryMutationBatchDecoder().decode(fixture);
      expect(decoded.mutations, [open]);
      expect(ByteData.sublistView(fixture).getUint32(4, Endian.little), 5);
    },
  );

  test('OPEN rejects malformed scope and duplicate old/candidate identity', () {
    final badScope = Uint8List.fromList(_literalFixture());
    badScope[70] = 1;
    expect(
      () => const BinaryMutationBatchDecoder().decode(badScope),
      throwsA(isA<NativelyWireFormatException>()),
    );

    final sameRoot = Uint8List.fromList(_literalFixture());
    ByteData.sublistView(sameRoot).setUint64(62, 4, Endian.little);
    expect(
      () => const BinaryMutationBatchDecoder().decode(sameRoot),
      throwsA(isA<NativelyWireFormatException>()),
    );
  });

  test('OPEN rejects every truncated literal fixture prefix', () {
    final fixture = _literalFixture();
    for (var length = 0; length < fixture.length; length++) {
      final prefix = Uint8List.sublistView(fixture, 0, length);
      expect(
        () => const BinaryMutationBatchDecoder().decode(prefix),
        throwsA(isA<NativelyWireFormatException>()),
        reason: 'Accepted truncated OPEN at $length bytes',
      );
    }
  });

  test(
    'no-slot removal preserves zero candidate across OPEN, STAGE and PUBLISH',
    () {
      const identity = NativePublicationIdentity(
        sessionEpoch: 1,
        boundaryNodeId: NativeNodeId(2),
        publicationId: 3,
        expectedPublishedGeneration: 0,
        candidateRootId: NativeNodeId(0),
      );
      const records = [
        PublicationOpenMutation(
          identity: identity,
          oldRootId: NativeNodeId(5),
          scopeKind: 0,
        ),
        PublicationStageMutation(
          identity: identity,
          stageRevision: 1,
          requiredPresentations: [],
          mutations: [],
        ),
        PublicationPublishMutation(
          identity: identity,
          stageRevision: 1,
          mutations: [
            RemoveChildMutation(
              parentId: NativeNodeId(2),
              childId: NativeNodeId(5),
            ),
            DeleteNodeMutation(id: NativeNodeId(5)),
          ],
        ),
      ];

      final encoded = const BinaryMutationBatchEncoder().encode(
        MutationBatch(records),
      );
      final decoded = const BinaryMutationBatchDecoder().decode(encoded);
      expect(decoded.mutations, hasLength(3));
      expect(decoded.mutations[0], records[0]);
      final stage = decoded.mutations[1] as PublicationStageMutation;
      expect(stage.identity, identity);
      expect(stage.stageRevision, 1);
      expect(stage.requiredPresentations, isEmpty);
      expect(stage.mutations, isEmpty);
      final publish = decoded.mutations[2] as PublicationPublishMutation;
      expect(publish.identity, identity);
      expect(publish.stageRevision, 1);
      expect(
        publish.mutations,
        (records[2] as PublicationPublishMutation).mutations,
      );
    },
  );

  test('insertion preserves zero old root across OPEN, STAGE and PUBLISH', () {
    const identity = NativePublicationIdentity(
      sessionEpoch: 1,
      boundaryNodeId: NativeNodeId(2),
      publicationId: 3,
      expectedPublishedGeneration: 0,
      candidateRootId: NativeNodeId(4),
    );
    const records = [
      PublicationOpenMutation(
        identity: identity,
        oldRootId: NativeNodeId(0),
        scopeKind: 0,
      ),
      PublicationStageMutation(
        identity: identity,
        stageRevision: 1,
        requiredPresentations: [],
        mutations: [
          CreateNodeMutation(
            id: NativeNodeId(4),
            viewType: NativeViewType('UIView'),
          ),
        ],
      ),
      PublicationPublishMutation(
        identity: identity,
        stageRevision: 1,
        mutations: [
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
      ),
    ];

    final encoded = const BinaryMutationBatchEncoder().encode(
      MutationBatch(records),
    );
    final decoded = const BinaryMutationBatchDecoder().decode(encoded);
    expect(decoded.mutations, hasLength(3));
    expect(decoded.mutations[0], records[0]);
    final stage = decoded.mutations[1] as PublicationStageMutation;
    expect(stage.identity, identity);
    expect(stage.stageRevision, 1);
    expect(stage.requiredPresentations, isEmpty);
    expect(stage.mutations, (records[1] as PublicationStageMutation).mutations);
    final publish = decoded.mutations[2] as PublicationPublishMutation;
    expect(publish.identity, identity);
    expect(publish.stageRevision, 1);
    expect(
      publish.mutations,
      (records[2] as PublicationPublishMutation).mutations,
    );
  });
}
