import 'dart:io';
import 'dart:typed_data';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:test/test.dart';

void main() {
  const identity = NativePublicationIdentity(
    sessionEpoch: 11,
    boundaryNodeId: NativeNodeId(12),
    publicationId: 13,
    expectedPublishedGeneration: 9,
    candidateRootId: NativeNodeId(14),
  );

  test('ABORT and QUERY_STATUS use the accepted action lengths', () {
    for (var reason = 0; reason < 3; reason++) {
      final mutation = PublicationAbortMutation(
        identity: identity,
        reason: reason,
      );
      final bytes = const BinaryMutationBatchEncoder().encode(
        MutationBatch([mutation]),
      );
      final data = ByteData.sublistView(bytes);
      expect(bytes.length, 63);
      expect(data.getUint8(16), 0x0d);
      expect(data.getUint8(17), 4);
      expect(data.getUint32(18, Endian.little), 41);
      expect(data.getUint8(62), reason);
      final decoded = const BinaryMutationBatchDecoder().decode(bytes);
      final actual = decoded.mutations.single as PublicationAbortMutation;
      expect(actual.identity, identity);
      expect(actual.reason, reason);
    }

    final bytes = const BinaryMutationBatchEncoder().encode(
      MutationBatch([const PublicationQueryStatusMutation(identity: identity)]),
    );
    final data = ByteData.sublistView(bytes);
    expect(bytes.length, 62);
    expect(data.getUint8(16), 0x0d);
    expect(data.getUint8(17), 5);
    expect(data.getUint32(18, Endian.little), 40);
    final decoded = const BinaryMutationBatchDecoder().decode(bytes);
    final actual = decoded.mutations.single as PublicationQueryStatusMutation;
    expect(actual.identity, identity);
  });

  test('recovery actions match the cross-language ABI-v6 fixtures', () {
    List<int> fixture(String name) {
      final local = File('test/fixtures/$name.hex');
      final file = local.existsSync()
          ? local
          : File('packages/natively_ffi/test/fixtures/$name.hex');
      return file
          .readAsStringSync()
          .trim()
          .split(RegExp(r'\s+'))
          .map((byte) => int.parse(byte, radix: 16))
          .toList();
    }

    const sharedIdentity = NativePublicationIdentity(
      sessionEpoch: 1,
      boundaryNodeId: NativeNodeId(2),
      publicationId: 3,
      expectedPublishedGeneration: 0,
      candidateRootId: NativeNodeId(4),
    );
    final abort = const BinaryMutationBatchEncoder().encode(
      MutationBatch([
        const PublicationAbortMutation(identity: sharedIdentity, reason: 1),
      ]),
    );
    final query = const BinaryMutationBatchEncoder().encode(
      MutationBatch([
        const PublicationQueryStatusMutation(identity: sharedIdentity),
      ]),
    );

    expect(abort, fixture('publication_abort_v6'));
    expect(query, fixture('publication_query_status_v6'));
  });

  test('ABORT rejects invalid reason and mismatched body length', () {
    final encoded = const BinaryMutationBatchEncoder().encode(
      MutationBatch([
        const PublicationAbortMutation(identity: identity, reason: 0),
      ]),
    );
    final invalidReason = Uint8List.fromList(encoded)..[62] = 3;
    final invalidLength = Uint8List.fromList(encoded)..[18] = 40;
    expect(
      () => const BinaryMutationBatchDecoder().decode(invalidReason),
      throwsFormatException,
    );
    expect(
      () => const BinaryMutationBatchDecoder().decode(invalidLength),
      throwsFormatException,
    );
    expect(
      () => const BinaryMutationBatchEncoder().encode(
        MutationBatch([
          const PublicationAbortMutation(identity: identity, reason: 3),
        ]),
      ),
      throwsArgumentError,
    );
  });

  test('publication events require exact tag, phase, error and identity', () {
    Uint8List event(int tag, int phase, {int error = 0, int revision = 2}) {
      final bytes = Uint8List(60);
      final data = ByteData.sublistView(bytes);
      data.setUint16(0, 1, Endian.little);
      data.setUint8(2, tag);
      data.setUint32(3, 53, Endian.little);
      data.setUint64(7, 11, Endian.little);
      data.setUint64(15, 12, Endian.little);
      data.setUint64(23, 13, Endian.little);
      data.setUint64(31, 9, Endian.little);
      data.setUint64(39, 14, Endian.little);
      data.setUint64(47, revision, Endian.little);
      data.setUint8(55, phase);
      data.setInt32(56, error, Endian.little);
      return bytes;
    }

    for (final (tag, phase, error) in [
      (1, 2, 0),
      (2, 4, 0),
      (3, 5, 0),
      (3, 6, 0),
      (4, 7, -29),
      (5, 0, 0),
      (5, 1, 0),
      (5, 2, 0),
      (5, 4, 0),
      (5, 5, 0),
      (5, 6, 0),
      (5, 7, 0),
      (5, 8, 0),
    ]) {
      final decoded = NativePublicationCodec.decodeEvent(
        event(tag, phase, error: error, revision: phase == 8 ? 0 : 2),
        expectedBoundaryId: 12,
      );
      expect(decoded.identity, identity);
      expect(decoded.tag, tag);
      expect(decoded.phase, phase);
      expect(decoded.error, error);
    }

    for (final bytes in [
      event(3, 4),
      event(4, 7),
      event(4, 7, error: 1),
      event(5, 8, revision: 2),
    ]) {
      expect(
        () => NativePublicationCodec.decodeEvent(bytes, expectedBoundaryId: 12),
        throwsFormatException,
      );
    }
  });
}
