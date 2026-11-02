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

  PublicationStageMutation stage({
    List<PublicationRequiredPresentation> required = const [],
    List<NativeMutation> mutations = const [],
  }) => PublicationStageMutation(
    identity: identity,
    stageRevision: 1,
    requiredPresentations: required,
    mutations: mutations,
  );

  test(
    'STAGE body carries canonical nested records without a packet header',
    () {
      final encoded = const BinaryMutationBatchEncoder().encode(
        MutationBatch([
          stage(
            required: const [
              PublicationRequiredPresentation(
                navigatorNodeId: NativeNodeId(4),
                presentationId: 7,
                contentRootId: NativeNodeId(8),
                metricsGeneration: 1,
              ),
            ],
            mutations: const [
              CreateNodeMutation(
                id: NativeNodeId(4),
                viewType: NativeViewType('UIView'),
              ),
              SetFrameMutation(
                id: NativeNodeId(4),
                frame: Rect.fromLTWH(0, 0, 50, 60),
              ),
            ],
          ),
        ]),
      );
      final fixture =
          File('test/fixtures/publication_stage_v8.hex').existsSync()
          ? File('test/fixtures/publication_stage_v8.hex')
          : File(
              'packages/natively_ffi/test/fixtures/publication_stage_v8.hex',
            );
      final literal = fixture
          .readAsStringSync()
          .trim()
          .split(' ')
          .map((byte) => int.parse(byte, radix: 16))
          .toList();
      expect(encoded, literal);
      final bytes = ByteData.sublistView(encoded);
      expect(bytes.getUint8(16), 0x0d);
      expect(bytes.getUint8(17), 2);
      expect(bytes.getUint16(70, Endian.little), 1);
      expect(bytes.getUint32(104, Endian.little), 2);
      expect(
        bytes.getUint32(18, Endian.little),
        90 + bytes.getUint32(108, Endian.little),
      );

      final decoded = const BinaryMutationBatchDecoder().decode(encoded);
      final result = decoded.mutations.single as PublicationStageMutation;
      expect(result.identity, identity);
      expect(result.stageRevision, 1);
      expect(
        result.requiredPresentations.single.navigatorNodeId,
        const NativeNodeId(4),
      );
      expect(result.requiredPresentations.single.presentationId, 7);
      expect(
        result.requiredPresentations.single.contentRootId,
        const NativeNodeId(8),
      );
      expect(result.requiredPresentations.single.metricsGeneration, 1);
      expect(result.mutations.first, isA<CreateNodeMutation>());
      expect(result.mutations.last, isA<SetFrameMutation>());
      expect(result.mutations.length, 2);
    },
  );

  test('STAGE rejects nested publication and unsorted manifest', () {
    final encoder = const BinaryMutationBatchEncoder();
    expect(
      () => encoder.encode(
        MutationBatch([
          stage(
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
    expect(
      () => encoder.encode(
        MutationBatch([
          stage(
            required: const [
              PublicationRequiredPresentation(
                navigatorNodeId: NativeNodeId(5),
                presentationId: 1,
                contentRootId: NativeNodeId(6),
                metricsGeneration: 1,
              ),
              PublicationRequiredPresentation(
                navigatorNodeId: NativeNodeId(4),
                presentationId: 1,
                contentRootId: NativeNodeId(7),
                metricsGeneration: 1,
              ),
            ],
          ),
        ]),
      ),
      throwsArgumentError,
    );
  });
}
