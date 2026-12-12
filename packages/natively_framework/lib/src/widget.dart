// Widget abstraction for Natively.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 compatibility baseline.

import 'package:natively_foundation/natively_foundation.dart';

import 'element.dart';

/// Describes the configuration for an [Element].
///
/// Widgets are the central class hierarchy in the Natively framework. A widget
/// is an immutable description of part of a user interface. Widgets can be
/// inflated into elements, which manage the underlying tree.
///
/// Widgets themselves have no mutable state (all their fields must be final).
/// If you wish to associate mutable state with a widget, consider using a
/// [StatefulWidget], which creates a [State] object (via
/// [StatefulWidget.createState]) whenever it is put into the tree and inflated
/// to an element.
@pragma('track-creation-locations')
abstract class Widget {
  /// Initializes [key] for subclasses.
  const Widget({this.key});

  /// Controls how one widget replaces another widget in the tree.
  ///
  /// If the [runtimeType] and [key] properties of the two widgets are
  /// equal according to [operator ==], respectively, then the new widget replaces
  /// the old widget by updating the underlying element (i.e., by calling
  /// [Element.update] with the new widget). Otherwise, the old element is
  /// removed from the tree, the new widget is inflated into an element, and the
  /// new element is inserted into the tree.
  /// Shared across native platforms and runtimes. Null uses unkeyed positional
  /// reconciliation; any Key is valid. Changing or clearing a key can replace
  /// Element/State and native identity. Keys have no visual native default.
  final Key? key;

  /// Inflates this configuration to a concrete instance.
  ///
  /// A given widget can be included in the tree zero or more times. In
  /// particular a given widget can be placed in the tree multiple times. Each
  /// time a widget is placed in the tree, it is inflated into an [Element].
  Element createElement();

  /// Whether the [newWidget] can be used to update an [Element] that currently
  /// has the [oldWidget] as its configuration.
  ///
  /// An element that uses a given widget as its configuration can be updated to
  /// use another widget as its configuration if, and only if, the two widgets
  /// have [runtimeType] and [key] properties that are equal according to
  /// [operator ==].
  static bool canUpdate(Widget oldWidget, Widget newWidget) {
    return oldWidget.runtimeType == newWidget.runtimeType &&
        oldWidget.key == newWidget.key;
  }

  /// A short, textual description of this widget.
  String toStringShort() {
    final type = '$runtimeType';
    return key == null ? type : '$type-$key';
  }

  @override
  String toString() => toStringShort();
}
