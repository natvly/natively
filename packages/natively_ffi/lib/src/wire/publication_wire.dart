import 'dart:typed_data';

import 'package:natively_native_model/natively_native_model.dart';

/// The fixed ABI-v5 publication event. Status is evidence, never a commit.
typedef NativePublicationEvent = ({
  NativePublicationIdentity identity,
  int stageRevision,
  int tag,
  int phase,
  int error,
});

abstract final class NativePublicationCodec {
  static NativePublicationEvent decodeEvent(
    Uint8List bytes, {
    required int expectedBoundaryId,
  }) {
    if (bytes.length != 60) {
      throw const FormatException('Invalid publication event length.');
    }
    final data = ByteData.sublistView(bytes);
    final tag = data.getUint8(2);
    final phase = data.getUint8(55);
    final error = data.getInt32(56, Endian.little);
    if (data.getUint16(0, Endian.little) != 1 ||
        data.getUint32(3, Endian.little) != 53 ||
        tag < 1 ||
        tag > 5 ||
        phase > 8 ||
        (tag == 1 && phase != 2) ||
        (tag == 2 && phase != 4) ||
        (tag == 3 && phase != 5 && phase != 6) ||
        (tag == 4 && phase != 7) ||
        (tag == 4 && error >= 0) ||
        (tag != 4 && error != 0)) {
      throw const FormatException('Invalid publication event tag or phase.');
    }

    final epoch = data.getUint64(7, Endian.little);
    final boundary = data.getUint64(15, Endian.little);
    final publication = data.getUint64(23, Endian.little);
    final generation = data.getUint64(31, Endian.little);
    final candidate = data.getUint64(39, Endian.little);
    final revision = data.getUint64(47, Endian.little);
    const maxId = 0x7FFFFFFFFFFFFFFF;
    if ([
          epoch,
          boundary,
          publication,
          generation,
          candidate,
          revision,
        ].any((value) => value > maxId) ||
        epoch == 0 ||
        boundary != expectedBoundaryId ||
        publication == 0 ||
        (tag == 1 && revision == 0) ||
        (tag == 2 && revision == 0) ||
        (tag == 5 && phase == 8 && revision != 0)) {
      throw const FormatException('Invalid publication event identity.');
    }

    return (
      identity: NativePublicationIdentity(
        sessionEpoch: epoch,
        boundaryNodeId: NativeNodeId(boundary),
        publicationId: publication,
        expectedPublishedGeneration: generation,
        candidateRootId: NativeNodeId(candidate),
      ),
      stageRevision: revision,
      tag: tag,
      phase: phase,
      error: error,
    );
  }

  static ({NativePublicationIdentity identity, int stageRevision})
  decodePublished(Uint8List bytes, {required int expectedBoundaryId}) {
    final event = decodeEvent(bytes, expectedBoundaryId: expectedBoundaryId);
    if (event.tag != 2) {
      throw const FormatException('Expected PUBLISHED event.');
    }
    return (identity: event.identity, stageRevision: event.stageRevision);
  }

  static ({NativePublicationIdentity identity, int stageRevision})
  decodeDrawable(Uint8List bytes, {required int expectedBoundaryId}) {
    final event = decodeEvent(bytes, expectedBoundaryId: expectedBoundaryId);
    if (event.tag != 1) {
      throw const FormatException('Expected DRAWABLE event.');
    }
    return (identity: event.identity, stageRevision: event.stageRevision);
  }
}
