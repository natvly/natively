// BuildContext interface for Natively.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 compatibility baseline.

import 'widget.dart';

/// A handle to the location of a widget in the widget tree.
///
/// This interface is implemented by [Element].
abstract interface class BuildContext {
  /// The current configuration of the [Element] that is this [BuildContext].
  Widget get widget;

  /// Whether the [Widget] this context is associated with is currently
  /// mounted in the widget tree.
  bool get mounted;
}
