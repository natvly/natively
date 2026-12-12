// Canonical semantic mutation model for Natively.
//
// Conforms to ADR-0003, docs/FFI_ABI.md, and ARCHITECTURE.md.

import 'package:natively_geometry/natively_geometry.dart';

import 'id.dart';
import 'navigation.dart';
import 'node.dart';
import 'property.dart';
import 'publication.dart';

/// Sealed base class for all canonical platform-neutral native mutations.
///
/// Mutations describe the semantic changes required to advance the native host's
/// visual/control state from a previous committed state to the next desired state.
sealed class NativeMutation {
  const NativeMutation();
}

/// Opens a visual hold on the currently published old projection.
///
/// This canonical mutation does not advance the published snapshot.
final class PublicationOpenMutation extends NativeMutation {
  PublicationOpenMutation({
    required this.identity,
    required this.oldRootId,
    required this.scopeKind,
    List<NativeNodeId> additionalExitRootIds = const [],
  }) : additionalExitRootIds = List.unmodifiable(additionalExitRootIds);

  final NativePublicationIdentity identity;
  final NativeNodeId oldRootId;

  /// 0: retained native ancestor; 1: externally owned application root.
  final int scopeKind;

  /// Immutable snapshot of canonical ascending exit roots (ADR-0026).
  final List<NativeNodeId> additionalExitRootIds;

  @override
  bool operator ==(Object other) =>
      other is PublicationOpenMutation &&
      other.identity == identity &&
      other.oldRootId == oldRootId &&
      other.scopeKind == scopeKind &&
      other.additionalExitRootIds.length == additionalExitRootIds.length &&
      Iterable<int>.generate(additionalExitRootIds.length).every(
        (index) =>
            other.additionalExitRootIds[index] == additionalExitRootIds[index],
      );

  @override
  int get hashCode => Object.hash(
    identity,
    oldRootId,
    scopeKind,
    Object.hashAll(additionalExitRootIds),
  );
}

/// One route presentation whose staged native content must be drawable.
final class PublicationRequiredPresentation {
  const PublicationRequiredPresentation({
    required this.navigatorNodeId,
    required this.presentationId,
    required this.contentRootId,
    required this.metricsGeneration,
  });

  final NativeNodeId navigatorNodeId;
  final int presentationId;
  final NativeNodeId contentRootId;
  final int metricsGeneration;

  @override
  bool operator ==(Object other) =>
      other is PublicationRequiredPresentation &&
      other.navigatorNodeId == navigatorNodeId &&
      other.presentationId == presentationId &&
      other.contentRootId == contentRootId &&
      other.metricsGeneration == metricsGeneration;

  @override
  int get hashCode => Object.hash(
    navigatorNodeId,
    presentationId,
    contentRootId,
    metricsGeneration,
  );
}

/// Applies canonical mutations to an unpublished candidate revision.
///
/// A successful stage leaves the engine's published snapshot unchanged.
final class PublicationStageMutation extends NativeMutation {
  const PublicationStageMutation({
    required this.identity,
    required this.stageRevision,
    required this.requiredPresentations,
    required this.mutations,
  });

  final NativePublicationIdentity identity;
  final int stageRevision;
  final List<PublicationRequiredPresentation> requiredPresentations;
  final List<NativeMutation> mutations;
}

/// Publishes the exact drawable stage using the ordinary canonical final diff.
///
/// The host adopts matching staged nodes; this record alone does not advance
/// the engine's published snapshot until matching PUBLISHED evidence arrives.
final class PublicationPublishMutation extends NativeMutation {
  const PublicationPublishMutation({
    required this.identity,
    required this.stageRevision,
    required this.mutations,
  });

  final NativePublicationIdentity identity;
  final int stageRevision;
  final List<NativeMutation> mutations;
}

/// Revokes one unpublished candidate without restoring its old Dart subtree.
final class PublicationAbortMutation extends NativeMutation {
  const PublicationAbortMutation({
    required this.identity,
    required this.reason,
  });

  final NativePublicationIdentity identity;

  /// 0: failure; 1: superseded; 2: slot removed.
  final int reason;
}

/// Requests exact native evidence for one publication identity.
final class PublicationQueryStatusMutation extends NativeMutation {
  const PublicationQueryStatusMutation({required this.identity});

  final NativePublicationIdentity identity;
}

/// Creates a new native platform control with the specified [id] and [viewType].
///
/// Must be executed before inserting the node as a child into a parent.
final class CreateNodeMutation extends NativeMutation {
  const CreateNodeMutation({required this.id, required this.viewType});

  final NativeNodeId id;
  final NativeViewType viewType;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CreateNodeMutation &&
          other.id == id &&
          other.viewType == viewType);

  @override
  int get hashCode => Object.hash(id, viewType);

  @override
  String toString() => 'CreateNodeMutation($id, $viewType)';
}

/// Deletes a native platform control with the specified [id].
///
/// Must be executed after the node has been removed from its parent and all
/// event registrations on it have been unregistered.
final class DeleteNodeMutation extends NativeMutation {
  const DeleteNodeMutation({required this.id});

  final NativeNodeId id;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is DeleteNodeMutation && other.id == id);

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'DeleteNodeMutation($id)';
}

/// Inserts an existing native child node [childId] into [parentId] at [index].
final class InsertChildMutation extends NativeMutation {
  const InsertChildMutation({
    required this.parentId,
    required this.childId,
    required this.index,
  }) : assert(index >= 0, 'index must be non-negative: $index');

  final NativeNodeId parentId;
  final NativeNodeId childId;
  final int index;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is InsertChildMutation &&
          other.parentId == parentId &&
          other.childId == childId &&
          other.index == index);

  @override
  int get hashCode => Object.hash(parentId, childId, index);

  @override
  String toString() =>
      'InsertChildMutation(parent: $parentId, child: $childId, index: $index)';
}

/// Moves an existing child node [childId] within [parentId] to [newIndex].
final class MoveChildMutation extends NativeMutation {
  const MoveChildMutation({
    required this.parentId,
    required this.childId,
    required this.newIndex,
  }) : assert(newIndex >= 0, 'newIndex must be non-negative: $newIndex');

  final NativeNodeId parentId;
  final NativeNodeId childId;
  final int newIndex;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MoveChildMutation &&
          other.parentId == parentId &&
          other.childId == childId &&
          other.newIndex == newIndex);

  @override
  int get hashCode => Object.hash(parentId, childId, newIndex);

  @override
  String toString() =>
      'MoveChildMutation(parent: $parentId, child: $childId, newIndex: $newIndex)';
}

/// Removes a child node [childId] from [parentId].
final class RemoveChildMutation extends NativeMutation {
  const RemoveChildMutation({required this.parentId, required this.childId});

  final NativeNodeId parentId;
  final NativeNodeId childId;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RemoveChildMutation &&
          other.parentId == parentId &&
          other.childId == childId);

  @override
  int get hashCode => Object.hash(parentId, childId);

  @override
  String toString() =>
      'RemoveChildMutation(parent: $parentId, child: $childId)';
}

/// Updates the resolved geometric [frame] of the native control [id].
final class SetFrameMutation extends NativeMutation {
  const SetFrameMutation({required this.id, required this.frame});

  final NativeNodeId id;
  final Rect frame;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SetFrameMutation && other.id == id && other.frame == frame);

  @override
  int get hashCode => Object.hash(id, frame);

  @override
  String toString() => 'SetFrameMutation($id, frame: $frame)';
}

/// Updates or clears a typed platform-neutral property [name] on [id].
final class SetPropertyMutation extends NativeMutation {
  const SetPropertyMutation({
    required this.id,
    required this.name,
    required this.value,
  });

  final NativeNodeId id;
  final String name;
  final NativeValue value;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SetPropertyMutation &&
          other.id == id &&
          other.name == name &&
          other.value == value);

  @override
  int get hashCode => Object.hash(id, name, value);

  @override
  String toString() => 'SetPropertyMutation($id, $name: $value)';
}

/// Registers an event listener of type [eventType] on native control [id].
final class RegisterEventMutation extends NativeMutation {
  const RegisterEventMutation({required this.id, required this.eventType});

  final NativeNodeId id;
  final String eventType;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RegisterEventMutation &&
          other.id == id &&
          other.eventType == eventType);

  @override
  int get hashCode => Object.hash(id, eventType);

  @override
  String toString() => 'RegisterEventMutation($id, "$eventType")';
}

/// Unregisters an event listener of type [eventType] from native control [id].
final class UnregisterEventMutation extends NativeMutation {
  const UnregisterEventMutation({required this.id, required this.eventType});

  final NativeNodeId id;
  final String eventType;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is UnregisterEventMutation &&
          other.id == id &&
          other.eventType == eventType);

  @override
  int get hashCode => Object.hash(id, eventType);

  @override
  String toString() => 'UnregisterEventMutation($id, "$eventType")';
}

/// Scrolls a native scroll container [id] to the specified logical [offset].
///
/// Can execute immediately without animation ([animated] = false) or with
/// platform-native smooth scrolling animation ([animated] = true).
/// When [animated] is true, [duration] specifies the animation length and
/// [curveId] specifies the native curve identifier (0: linear, 1: ease,
/// 2: easeIn, 3: easeOut, 4: easeInOut).
final class ScrollToMutation extends NativeMutation {
  const ScrollToMutation({
    required this.id,
    required this.offset,
    this.animated = false,
    this.duration = Duration.zero,
    this.curveId = 0,
  }) : assert(offset >= 0.0, 'offset must be non-negative: $offset'),
       assert(
         curveId >= 0 && curveId <= 4,
         'curveId must be between 0 and 4: $curveId',
       );

  final NativeNodeId id;
  final double offset;
  final bool animated;
  final Duration duration;
  final int curveId;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ScrollToMutation &&
          other.id == id &&
          other.offset == offset &&
          other.animated == animated &&
          (!animated ||
              (other.duration == duration && other.curveId == curveId)));

  @override
  int get hashCode => Object.hash(id, offset, animated, duration, curveId);

  @override
  String toString() => animated
      ? 'ScrollToMutation($id, offset: $offset, animated: true, duration: $duration, curveId: $curveId)'
      : 'ScrollToMutation($id, offset: $offset, animated: false)';
}

/// Shifts a native scroll container [id]'s current offset by [delta] logical
/// pixels, together with the content geometry in the same batch.
///
/// Unlike [ScrollToMutation], this is not a jump: it is relative to whatever
/// physical offset the host has when the batch applies, and native momentum
/// continues (ADR-0018, leading-measurement correction). A host never stops a
/// deceleration, fling or animation to apply it.
final class CorrectScrollOffsetMutation extends NativeMutation {
  const CorrectScrollOffsetMutation({required this.id, required this.delta});

  final NativeNodeId id;
  final double delta;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CorrectScrollOffsetMutation &&
          other.id == id &&
          other.delta == delta);

  @override
  int get hashCode => Object.hash(id, delta);

  @override
  String toString() => 'CorrectScrollOffsetMutation($id, delta: $delta)';
}

/// Asks a native scroll host to reveal a descendant using its actual physical
/// scroll position.
///
/// [descendantRect] is expressed in the scroll host's Dart-computed content
/// coordinate space. [scrollPadding] is the caller's requested margin around
/// that rectangle. [viewportInsets] describes the portion of the native
/// viewport currently unavailable because it lies outside the unobscured root
/// viewport. The host owns the visibility decision, temporary keyboard scroll
/// range, clamping, and animation.
final class EnsureVisibleMutation extends NativeMutation {
  const EnsureVisibleMutation({
    required this.id,
    required this.descendantRect,
    required this.scrollPadding,
    required this.viewportInsets,
    this.animated = true,
    this.duration = const Duration(milliseconds: 250),
    this.curveId = 3,
  }) : assert(
         curveId >= 0 && curveId <= 4,
         'curveId must be between 0 and 4: $curveId',
       );

  final NativeNodeId id;
  final Rect descendantRect;
  final EdgeInsets scrollPadding;
  final EdgeInsets viewportInsets;
  final bool animated;
  final Duration duration;
  final int curveId;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is EnsureVisibleMutation &&
          other.id == id &&
          other.descendantRect == descendantRect &&
          other.scrollPadding == scrollPadding &&
          other.viewportInsets == viewportInsets &&
          other.animated == animated &&
          (!animated ||
              (other.duration == duration && other.curveId == curveId)));

  @override
  int get hashCode => Object.hash(
    id,
    descendantRect,
    scrollPadding,
    viewportInsets,
    animated,
    animated ? duration : null,
    animated ? curveId : null,
  );

  @override
  String toString() =>
      'EnsureVisibleMutation($id, descendantRect: $descendantRect, '
      'scrollPadding: $scrollPadding, viewportInsets: $viewportInsets, '
      'animated: $animated, duration: $duration, curveId: $curveId)';
}

/// Navigation uses the canonical mutation stream; acceptance is not settlement.
final class NavigationMutation extends NativeMutation {
  const NavigationMutation(this.command);
  final NativeNavigationCommand command;
  @override
  bool operator ==(Object other) =>
      other is NavigationMutation && command == other.command;
  @override
  int get hashCode => command.hashCode;
}

/// An immutable, ordered batch of canonical platform-neutral mutations.
///
/// Per ADR-0003, exactly one canonical mutation stream is produced by the engine,
/// and all transports (FFI, development, fake host) consume this same batch.
class MutationBatch {
  /// Creates an immutable [MutationBatch] containing a defensive copy of
  /// [mutations].
  MutationBatch([Iterable<NativeMutation> mutations = const []])
    : mutations = List<NativeMutation>.unmodifiable(mutations),
      detachedRemovalRoot = null;

  /// Requires native proof that this ordinary removal is still off screen.
  MutationBatch.detachedRemoval(
    Iterable<NativeMutation> mutations, {
    required NativeNodeId oldRoot,
  }) : mutations = List<NativeMutation>.unmodifiable(mutations),
       detachedRemovalRoot = oldRoot;

  const MutationBatch._empty()
    : mutations = const [],
      detachedRemovalRoot = null;

  /// An empty mutation batch.
  static const MutationBatch empty = MutationBatch._empty();

  /// The ordered sequence of mutations in this batch.
  final List<NativeMutation> mutations;

  /// Guard for the commit boundary. The canonical mutation records are unchanged.
  final NativeNodeId? detachedRemovalRoot;

  /// Whether this batch contains no mutations.
  bool get isEmpty => mutations.isEmpty;

  /// Whether this batch contains at least one mutation.
  bool get isNotEmpty => mutations.isNotEmpty;

  /// The number of mutations in this batch.
  int get length => mutations.length;

  /// Retrieves the mutation at [index].
  NativeMutation operator [](int index) => mutations[index];

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! MutationBatch) return false;
    if (other.detachedRemovalRoot != detachedRemovalRoot) return false;
    if (other.mutations.length != mutations.length) return false;
    for (var i = 0; i < mutations.length; i++) {
      if (mutations[i] != other.mutations[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode =>
      Object.hash(detachedRemovalRoot, Object.hashAll(mutations));

  @override
  String toString() {
    if (isEmpty) return 'MutationBatch(empty)';
    final buffer = StringBuffer('MutationBatch(\n');
    for (final mutation in mutations) {
      buffer.writeln('  $mutation,');
    }
    buffer.write(')');
    return buffer.toString();
  }
}

/// Consumer of canonical [MutationBatch]es (e.g. FFI transport, fake host).
///
/// Consumption is atomic: if [consume] throws, the consumer must leave its
/// observable host state exactly as it was before the call. This guarantees
/// that the engine can safely retain its previous committed snapshot and
/// retry from that snapshot later.
abstract interface class MutationConsumer {
  /// Atomically consumes and applies the given [batch].
  void consume(MutationBatch batch);
}

/// Explicit native-search activity intent. Never replayed by property sync.
final class SearchActiveMutation extends NativeMutation {
  const SearchActiveMutation({required this.id, required this.active});

  final NativeNodeId id;
  final bool active;

  @override
  bool operator ==(Object other) =>
      other is SearchActiveMutation && id == other.id && active == other.active;

  @override
  int get hashCode => Object.hash(id, active);
}

/// One-shot native menu intent for a current MenuAnchor association.
final class MenuActiveMutation extends NativeMutation {
  const MenuActiveMutation({
    required this.id,
    required this.owner,
    required this.active,
  });

  final NativeNodeId id;
  final int owner;
  final bool active;

  @override
  bool operator ==(Object other) =>
      other is MenuActiveMutation &&
      id == other.id &&
      owner == other.owner &&
      active == other.active;

  @override
  int get hashCode => Object.hash(id, owner, active);
}
