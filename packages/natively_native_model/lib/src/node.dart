// Platform-neutral native node descriptor for Natively.
//
// Conforms to docs/NODE_MODEL.md, docs/FFI_ABI.md, and ARCHITECTURE.md.

import 'package:natively_geometry/natively_geometry.dart';

import 'id.dart';
import 'property.dart';

Map<String, NativeValue> _validateProperties(
  Map<String, NativeValue>? properties,
) {
  if (properties == null || properties.isEmpty) {
    return const {};
  }

  for (final entry in properties.entries) {
    if (entry.value is NativeNullValue) {
      throw ArgumentError.value(
        entry.value,
        'properties[${entry.key}]',
        'NativeNullValue is a mutation-only clear sentinel and cannot appear '
            'in desired NativeNode state. Omit the property instead.',
      );
    }
  }

  return Map.unmodifiable(Map<String, NativeValue>.from(properties));
}

/// Semantic type of a platform-neutral native view or control.
///
/// Abstract view types (e.g., 'view', 'label', 'button') identify the desired
/// native control category to the host without referencing UIKit or Android View
/// classes directly.
class NativeViewType implements Comparable<NativeViewType> {
  /// Creates a [NativeViewType] with the given string [value].
  const NativeViewType(this.value)
    : assert(value.length > 0, 'viewType value must not be empty');

  /// The string identifier for this view type.
  final String value;

  @override
  int compareTo(NativeViewType other) => value.compareTo(other.value);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NativeViewType && other.value == value);

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'NativeViewType("$value")';
}

/// Platform-neutral desired state for a single native node.
///
/// A [NativeNode] answers:
/// "Which real native entity should exist, and what should its observable native
/// properties, geometry, events, and child relationships be?"
///
/// Invariants:
/// - Must NOT contain UIKit pointers (`UIView*`), Android View references (`jobject`),
///   Swift/Kotlin handles, or FFI pointers.
/// - Must NOT contain `Element` or `LayoutNode` lifecycle implementations.
/// - Immutable value object suitable for diffing across framework flushes.
class NativeNode {
  /// Creates an immutable [NativeNode].
  NativeNode({
    required this.id,
    required this.viewType,
    this.frame = Rect.zero,
    Map<String, NativeValue>? properties,
    Set<String>? eventTypes,
    List<NativeNodeId>? children,
    this.parentId,
  }) : properties = _validateProperties(properties),
       eventTypes = eventTypes == null
           ? const {}
           : Set.unmodifiable(Set.from(eventTypes)),
       children = children == null
           ? const []
           : List.unmodifiable(List.from(children));

  /// The stable logical identifier for this native node.
  final NativeNodeId id;

  /// The semantic native view/control type.
  final NativeViewType viewType;

  /// The resolved logical frame (position and size in parent coordinates).
  final Rect frame;

  /// Platform-neutral desired properties applied to this native node.
  ///
  /// `NativeNullValue` is not valid here; omit a key to represent unset/default
  /// desired state.
  final Map<String, NativeValue> properties;

  /// Semantic event types registered on this native node.
  final Set<String> eventTypes;

  /// Ordered list of logical child [NativeNodeId]s.
  final List<NativeNodeId> children;

  /// The logical parent [NativeNodeId], or `null` if this is a root node.
  final NativeNodeId? parentId;

  /// Returns a copy of this [NativeNode] with the given fields replaced.
  NativeNode copyWith({
    NativeNodeId? id,
    NativeViewType? viewType,
    Rect? frame,
    Map<String, NativeValue>? properties,
    Set<String>? eventTypes,
    List<NativeNodeId>? children,
    NativeNodeId? parentId,
    bool clearParent = false,
  }) {
    return NativeNode(
      id: id ?? this.id,
      viewType: viewType ?? this.viewType,
      frame: frame ?? this.frame,
      properties: properties ?? this.properties,
      eventTypes: eventTypes ?? this.eventTypes,
      children: children ?? this.children,
      parentId: clearParent ? null : (parentId ?? this.parentId),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! NativeNode) return false;
    if (other.id != id ||
        other.viewType != viewType ||
        other.frame != frame ||
        other.parentId != parentId) {
      return false;
    }
    if (other.children.length != children.length) return false;
    for (var i = 0; i < children.length; i++) {
      if (children[i] != other.children[i]) return false;
    }
    if (other.eventTypes.length != eventTypes.length ||
        !other.eventTypes.containsAll(eventTypes)) {
      return false;
    }
    if (other.properties.length != properties.length) return false;
    for (final entry in properties.entries) {
      if (other.properties[entry.key] != entry.value) return false;
    }
    return true;
  }

  @override
  int get hashCode {
    var propsHash = 0;
    for (final entry in properties.entries) {
      propsHash ^= Object.hash(entry.key, entry.value);
    }
    var eventsHash = 0;
    for (final event in eventTypes) {
      eventsHash ^= event.hashCode;
    }
    return Object.hash(
      id,
      viewType,
      frame,
      parentId,
      Object.hashAll(children),
      eventsHash,
      propsHash,
    );
  }

  @override
  String toString() =>
      'NativeNode($id, type: $viewType, frame: $frame, children: ${children.length}, props: ${properties.length}, events: ${eventTypes.length})';
}
