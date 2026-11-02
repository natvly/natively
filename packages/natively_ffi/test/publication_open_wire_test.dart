import 'dart:io';
import 'dart:typed_data';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:test/test.dart';

Uint8List _literalFixture() {
  final local = File('test/fixtures/publication_open_v8.hex');
  final fixture = local.existsSync()
      ? local
      : File('packages/natively_ffi/test/fixtures/publication_open_v8.hex');
  final hex = fixture.readAsStringSync().trim();

  return Uint8List.fromList([
    for (var offset = 0; offset < hex.length; offset += 2)
      int.parse(hex.substring(offset, offset + 2), radix: 16),
  ]);
}

void main() {
  test(
    'OPEN snapshots caller-owned exit roots before equality and encoding',
    () {
      const identity = NativePublicationIdentity(
        sessionEpoch: 1,
        boundaryNodeId: NativeNodeId(2),
        publicationId: 3,
        expectedPublishedGeneration: 0,
        candidateRootId: NativeNodeId(0),
      );
      final source = [const NativeNodeId(7), const NativeNodeId(11)];
      final mutation = PublicationOpenMutation(
        identity: identity,
        oldRootId: const NativeNodeId(5),
        scopeKind: 0,
        additionalExitRootIds: source,
      );
      final equivalent = PublicationOpenMutation(
        identity: identity,
        oldRootId: const NativeNodeId(5),
        scopeKind: 0,
        additionalExitRootIds: [const NativeNodeId(7), const NativeNodeId(11)],
      );
      final encoder = const BinaryMutationBatchEncoder();
      final before = encoder.encode(MutationBatch([mutation]));
      final hashBefore = mutation.hashCode;
      final set = {mutation};

      source
        ..clear()
        ..add(const NativeNodeId(99));

      expect(mutation.additionalExitRootIds, [
        const NativeNodeId(7),
        const NativeNodeId(11),
      ]);
      expect(mutation, equivalent);
      expect(mutation.hashCode, hashBefore);
      expect(set.contains(equivalent), isTrue);
      expect(encoder.encode(MutationBatch([mutation])), before);
      expect(
        () => mutation.additionalExitRootIds.add(const NativeNodeId(13)),
        throwsUnsupportedError,
      );
    },
  );

  final open = PublicationOpenMutation(
    identity: const NativePublicationIdentity(
      sessionEpoch: 1,
      boundaryNodeId: NativeNodeId(2),
      publicationId: 3,
      expectedPublishedGeneration: 0,
      candidateRootId: NativeNodeId(4),
    ),
    oldRootId: const NativeNodeId(5),
    scopeKind: 0,
  );

  test(
    'PUBLICATION OPEN matches the literal ABI-v8 cross-language fixture',
    () {
      final fixture = _literalFixture();
      final encoded = const BinaryMutationBatchEncoder().encode(
        MutationBatch([open]),
      );

      expect(encoded, fixture);
      final decoded = const BinaryMutationBatchDecoder().decode(fixture);
      expect(decoded.mutations, [open]);
      expect(ByteData.sublistView(fixture).getUint32(4, Endian.little), 8);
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

  test('exit manifest is explicit, canonical and fully framed', () {
    final removal = PublicationOpenMutation(
      identity: const NativePublicationIdentity(
        sessionEpoch: 1,
        boundaryNodeId: NativeNodeId(2),
        publicationId: 3,
        expectedPublishedGeneration: 0,
        candidateRootId: NativeNodeId(0),
      ),
      oldRootId: const NativeNodeId(5),
      scopeKind: 0,
      additionalExitRootIds: [const NativeNodeId(7), const NativeNodeId(11)],
    );
    final bytes = const BinaryMutationBatchEncoder().encode(
      MutationBatch([removal]),
    );
    final data = ByteData.sublistView(bytes);
    // Header 16, action prefix 6, fixed OPEN prefix 49, count 2, roots 16.
    expect(bytes.length, 89);
    expect(data.getUint32(18, Endian.little), 67);
    expect(data.getUint16(71, Endian.little), 2);
    expect(data.getUint64(73, Endian.little), 7);
    expect(data.getUint64(81, Endian.little), 11);
    expect(const BinaryMutationBatchDecoder().decode(bytes).mutations, [
      removal,
    ]);

    for (final offset in [73, 81]) {
      final invalid = Uint8List.fromList(bytes);
      ByteData.sublistView(
        invalid,
      ).setUint64(offset, offset == 73 ? 0 : 7, Endian.little);
      expect(
        () => const BinaryMutationBatchDecoder().decode(invalid),
        throwsA(isA<NativelyWireFormatException>()),
      );
    }
    for (final count in [1, 3, 65535]) {
      final invalid = Uint8List.fromList(bytes);
      ByteData.sublistView(invalid).setUint16(71, count, Endian.little);
      expect(
        () => const BinaryMutationBatchDecoder().decode(invalid),
        throwsA(isA<NativelyWireFormatException>()),
      );
    }
    for (var length = 73; length < bytes.length; length++) {
      expect(
        () => const BinaryMutationBatchDecoder().decode(
          Uint8List.sublistView(bytes, 0, length),
        ),
        throwsA(isA<NativelyWireFormatException>()),
      );
    }
  });

  test('mutation version 7 is rejected rather than guessing OPEN framing', () {
    final bytes = Uint8List.fromList(_literalFixture());
    ByteData.sublistView(bytes).setUint32(4, 7, Endian.little);
    expect(
      () => const BinaryMutationBatchDecoder().decode(bytes),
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
      final records = [
        PublicationOpenMutation(
          identity: identity,
          oldRootId: const NativeNodeId(5),
          scopeKind: 0,
        ),
        const PublicationStageMutation(
          identity: identity,
          stageRevision: 1,
          requiredPresentations: [],
          mutations: [],
        ),
        const PublicationPublishMutation(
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
    final records = [
      PublicationOpenMutation(
        identity: identity,
        oldRootId: const NativeNodeId(0),
        scopeKind: 0,
      ),
      const PublicationStageMutation(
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
      const PublicationPublishMutation(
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
