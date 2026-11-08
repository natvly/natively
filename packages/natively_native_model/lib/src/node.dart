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
class NativeViewType implements Comparable<NativeViewType> {
  const NativeViewType(this.value)
    : assert(value.length > 0, 'viewType value must not be empty');

  final String value;

  /// Internal hosting admission shared by every AppBar slot. Unknown types fail.
  bool get isPassiveLeaf =>
      value == 'UIImageView' ||
      value == 'UILabel' ||
      value == 'NativeParagraph' ||
      value == 'NativeCircularProgress';

  bool get isPassiveContent => switch (value) {
    'UIView' ||
    'UIImageView' ||
    'UILabel' ||
    'NativeParagraph' ||
    'NativeCircularProgress' => true,
    _ => false,
  };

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
/// Immutable collections are retained across [copyWith] when unchanged so a
/// property-only or frame-only update does not clone child/event collections.
class NativeNode {
  NativeNode({
    required this.id,
    required this.viewType,
    Rect this._frame = Rect.zero,
    Map<String, NativeValue>? properties,
    Set<String>? eventTypes,
    List<NativeNodeId>? children,
    this.parentId,
  }) : properties = _validateProperties(properties),
       eventTypes = eventTypes == null
           ? const {}
           : Set.unmodifiable(Set<String>.from(eventTypes)),
       children = children == null
           ? const []
           : List.unmodifiable(List<NativeNodeId>.from(children));

  /// System-managed route chrome or a bar item, without Dart-owned geometry.
  ///
  /// There is deliberately no rectangle, including no placeholder zero frame.
  NativeNode.nativeItem({
    required this.id,
    required this.viewType,
    Map<String, NativeValue>? properties,
    Set<String>? eventTypes,
    this.parentId,
    List<NativeNodeId>? children,
  }) : _frame = null,
       properties = _validateProperties(properties),
       eventTypes = eventTypes == null
           ? const {}
           : Set.unmodifiable(Set<String>.from(eventTypes)),
       children = children == null
           ? const []
           : List.unmodifiable(List<NativeNodeId>.from(children));

  NativeNode._shared({
    required this.id,
    required this.viewType,
    required this._frame,
    required this.properties,
    required this.eventTypes,
    required this.children,
    required this.parentId,
  });

  final NativeNodeId id;
  final NativeViewType viewType;

  /// Dart geometry for views; absent for system-managed items.
  final Rect? _frame;

  Rect? get dartFrame => _frame;

  /// Existing view geometry access fails explicitly for a native item.
  Rect get frame =>
      _frame ?? (throw StateError('Native item $id has no Dart frame.'));

  bool get hasNativeOwnedGeometry => _frame == null;

  /// Platform-neutral desired properties applied to this native node.
  ///
  /// `NativeNullValue` is mutation-only. Omit a key for unset/default state.
  final Map<String, NativeValue> properties;

  final Set<String> eventTypes;
  final List<NativeNodeId> children;
  final NativeNodeId? parentId;

  /// Returns a copy of this node while structurally sharing unchanged immutable
  /// collections. Only explicitly replaced collections are copied/validated.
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
    if (hasNativeOwnedGeometry && frame != null) {
      throw ArgumentError('Native items cannot receive a Dart frame.');
    }
    return NativeNode._shared(
      id: id ?? this.id,
      viewType: viewType ?? this.viewType,
      frame: frame ?? _frame,
      properties: properties == null
          ? this.properties
          : _validateProperties(properties),
      eventTypes: eventTypes == null
          ? this.eventTypes
          : Set.unmodifiable(Set<String>.from(eventTypes)),
      children: children == null
          ? this.children
          : List.unmodifiable(List<NativeNodeId>.from(children)),
      parentId: clearParent ? null : (parentId ?? this.parentId),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! NativeNode) return false;
    if (other.id != id ||
        other.viewType != viewType ||
        other._frame != _frame ||
        other.parentId != parentId) {
      return false;
    }
    if (!identical(other.children, children)) {
      if (other.children.length != children.length) return false;
      for (var i = 0; i < children.length; i++) {
        if (children[i] != other.children[i]) return false;
      }
    }
    if (!identical(other.eventTypes, eventTypes) &&
        (other.eventTypes.length != eventTypes.length ||
            !other.eventTypes.containsAll(eventTypes))) {
      return false;
    }
    if (!identical(other.properties, properties)) {
      if (other.properties.length != properties.length) return false;
      for (final entry in properties.entries) {
        if (other.properties[entry.key] != entry.value) return false;
      }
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
      _frame,
      parentId,
      Object.hashAll(children),
      eventsHash,
      propsHash,
    );
  }

  @override
  String toString() =>
      'NativeNode($id, type: $viewType, frame: $_frame, children: ${children.length}, props: ${properties.length}, events: ${eventTypes.length})';
}
