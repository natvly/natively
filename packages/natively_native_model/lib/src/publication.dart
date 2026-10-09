import 'id.dart';

/// Identity of one scoped native publication request (ADR-0027).
final class NativePublicationIdentity {
  const NativePublicationIdentity({
    required this.sessionEpoch,
    required this.boundaryNodeId,
    required this.publicationId,
    required this.expectedPublishedGeneration,
    required this.candidateRootId,
  });

  final int sessionEpoch;
  final NativeNodeId boundaryNodeId;
  final int publicationId;
  final int expectedPublishedGeneration;
  final NativeNodeId candidateRootId;

  @override
  bool operator ==(Object other) =>
      other is NativePublicationIdentity &&
      other.sessionEpoch == sessionEpoch &&
      other.boundaryNodeId == boundaryNodeId &&
      other.publicationId == publicationId &&
      other.expectedPublishedGeneration == expectedPublishedGeneration &&
      other.candidateRootId == candidateRootId;

  @override
  int get hashCode => Object.hash(
    sessionEpoch,
    boundaryNodeId,
    publicationId,
    expectedPublishedGeneration,
    candidateRootId,
  );
}
