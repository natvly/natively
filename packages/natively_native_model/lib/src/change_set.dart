// Platform-neutral native change representation for Natively.
//
// Conforms to docs/NODE_MODEL.md, docs/PERFORMANCE_ARCHITECTURE.md, and ARCHITECTURE.md.

import 'id.dart';

/// Platform-neutral description of localized changes occurring between
/// native tree snapshots.
///
/// Enables incremental diffing and materialisation to perform work
/// proportional primarily to affected state rather than requiring an entire-tree scan.
class NativeChangeSet {
  /// Creates an immutable [NativeChangeSet].
  NativeChangeSet({
    Set<NativeNodeId>? addedNodeIds,
    Set<NativeNodeId>? removedNodeIds,
    Set<NativeNodeId>? frameChangedNodeIds,
    Set<NativeNodeId>? propertyChangedNodeIds,
    Set<NativeNodeId>? eventChangedNodeIds,
    Set<NativeNodeId>? structureChangedParentIds,
    this.isFullRebuild = false,
  }) : addedNodeIds = addedNodeIds == null
           ? const {}
           : Set.unmodifiable(Set.from(addedNodeIds)),
       removedNodeIds = removedNodeIds == null
           ? const {}
           : Set.unmodifiable(Set.from(removedNodeIds)),
       frameChangedNodeIds = frameChangedNodeIds == null
           ? const {}
           : Set.unmodifiable(Set.from(frameChangedNodeIds)),
       propertyChangedNodeIds = propertyChangedNodeIds == null
           ? const {}
           : Set.unmodifiable(Set.from(propertyChangedNodeIds)),
       eventChangedNodeIds = eventChangedNodeIds == null
           ? const {}
           : Set.unmodifiable(Set.from(eventChangedNodeIds)),
       structureChangedParentIds = structureChangedParentIds == null
           ? const {}
           : Set.unmodifiable(Set.from(structureChangedParentIds));

  /// An empty change set indicating that no native state changed.
  static const NativeChangeSet empty = NativeChangeSet._empty();

  /// A change set indicating that a full tree diff/scan is required.
  static const NativeChangeSet full = NativeChangeSet._full();

  const NativeChangeSet._empty()
    : addedNodeIds = const {},
      removedNodeIds = const {},
      frameChangedNodeIds = const {},
      propertyChangedNodeIds = const {},
      eventChangedNodeIds = const {},
      structureChangedParentIds = const {},
      isFullRebuild = false;

  const NativeChangeSet._full()
    : addedNodeIds = const {},
      removedNodeIds = const {},
      frameChangedNodeIds = const {},
      propertyChangedNodeIds = const {},
      eventChangedNodeIds = const {},
      structureChangedParentIds = const {},
      isFullRebuild = true;

  /// Node IDs added in this transition.
  final Set<NativeNodeId> addedNodeIds;

  /// Node IDs removed in this transition.
  final Set<NativeNodeId> removedNodeIds;

  /// Node IDs whose layout frames changed.
  final Set<NativeNodeId> frameChangedNodeIds;

  /// Node IDs whose properties may have changed.
  final Set<NativeNodeId> propertyChangedNodeIds;

  /// Node IDs whose event registrations may have changed.
  final Set<NativeNodeId> eventChangedNodeIds;

  /// Parent node IDs whose child order or membership changed.
  final Set<NativeNodeId> structureChangedParentIds;

  /// Whether this change set requires a full tree comparison fallback.
  final bool isFullRebuild;

  /// Whether this change set specifies no changes.
  bool get isEmpty =>
      !isFullRebuild &&
      addedNodeIds.isEmpty &&
      removedNodeIds.isEmpty &&
      frameChangedNodeIds.isEmpty &&
      propertyChangedNodeIds.isEmpty &&
      eventChangedNodeIds.isEmpty &&
      structureChangedParentIds.isEmpty;

  /// Whether this change set contains at least one change.
  bool get isNotEmpty => !isEmpty;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! NativeChangeSet) return false;
    if (other.isFullRebuild != isFullRebuild) return false;
    if (other.addedNodeIds.length != addedNodeIds.length ||
        !other.addedNodeIds.containsAll(addedNodeIds)) {
      return false;
    }
    if (other.removedNodeIds.length != removedNodeIds.length ||
        !other.removedNodeIds.containsAll(removedNodeIds)) {
      return false;
    }
    if (other.frameChangedNodeIds.length != frameChangedNodeIds.length ||
        !other.frameChangedNodeIds.containsAll(frameChangedNodeIds)) {
      return false;
    }
    if (other.propertyChangedNodeIds.length != propertyChangedNodeIds.length ||
        !other.propertyChangedNodeIds.containsAll(propertyChangedNodeIds)) {
      return false;
    }
    if (other.eventChangedNodeIds.length != eventChangedNodeIds.length ||
        !other.eventChangedNodeIds.containsAll(eventChangedNodeIds)) {
      return false;
    }
    if (other.structureChangedParentIds.length !=
            structureChangedParentIds.length ||
        !other.structureChangedParentIds.containsAll(
          structureChangedParentIds,
        )) {
      return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    isFullRebuild,
    Object.hashAllUnordered(addedNodeIds),
    Object.hashAllUnordered(removedNodeIds),
    Object.hashAllUnordered(frameChangedNodeIds),
    Object.hashAllUnordered(propertyChangedNodeIds),
    Object.hashAllUnordered(eventChangedNodeIds),
    Object.hashAllUnordered(structureChangedParentIds),
  );

  @override
  String toString() {
    if (isFullRebuild) return 'NativeChangeSet(fullRebuild)';
    if (isEmpty) return 'NativeChangeSet(empty)';
    return 'NativeChangeSet(added: ${addedNodeIds.length}, removed: ${removedNodeIds.length}, '
        'frame: ${frameChangedNodeIds.length}, prop: ${propertyChangedNodeIds.length}, '
        'events: ${eventChangedNodeIds.length}, structure: ${structureChangedParentIds.length})';
  }
}

/// Accumulator for building a [NativeChangeSet] incrementally.
class NativeChangeSetBuilder {
  final Set<NativeNodeId> _addedNodeIds = {};
  final Set<NativeNodeId> _removedNodeIds = {};
  final Set<NativeNodeId> _frameChangedNodeIds = {};
  final Set<NativeNodeId> _propertyChangedNodeIds = {};
  final Set<NativeNodeId> _eventChangedNodeIds = {};
  final Set<NativeNodeId> _structureChangedParentIds = {};
  bool _isFullRebuild = false;

  /// Marks that a node was added.
  void markNodeAdded(NativeNodeId id) {
    _addedNodeIds.add(id);
  }

  /// Marks that a node was removed.
  void markNodeRemoved(NativeNodeId id) {
    _removedNodeIds.add(id);
  }

  /// Marks that a node's frame changed.
  void markFrameChanged(NativeNodeId id) {
    _frameChangedNodeIds.add(id);
  }

  /// Marks that a node's properties may have changed.
  void markPropertyChanged(NativeNodeId id) {
    _propertyChangedNodeIds.add(id);
  }

  /// Marks that a node's event registrations changed.
  void markEventChanged(NativeNodeId id) {
    _eventChangedNodeIds.add(id);
  }

  /// Marks that a parent's child list structure or ordering changed.
  void markStructureChanged(NativeNodeId parentId) {
    _structureChangedParentIds.add(parentId);
  }

  /// Marks that this transition requires a full tree rebuild/diff.
  void markFullRebuild() {
    _isFullRebuild = true;
  }

  /// Builds an immutable [NativeChangeSet].
  NativeChangeSet build() {
    if (_isFullRebuild) {
      return NativeChangeSet.full;
    }
    if (_addedNodeIds.isEmpty &&
        _removedNodeIds.isEmpty &&
        _frameChangedNodeIds.isEmpty &&
        _propertyChangedNodeIds.isEmpty &&
        _eventChangedNodeIds.isEmpty &&
        _structureChangedParentIds.isEmpty) {
      return NativeChangeSet.empty;
    }
    return NativeChangeSet(
      addedNodeIds: _addedNodeIds,
      removedNodeIds: _removedNodeIds,
      frameChangedNodeIds: _frameChangedNodeIds,
      propertyChangedNodeIds: _propertyChangedNodeIds,
      eventChangedNodeIds: _eventChangedNodeIds,
      structureChangedParentIds: _structureChangedParentIds,
    );
  }
}
