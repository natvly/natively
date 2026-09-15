// ParentData abstractions for Natively layout.
//
// Conforms to docs/NODE_MODEL.md and docs/LAYOUT.md.

import 'package:natively_geometry/natively_geometry.dart';

import 'flex_enums.dart';

/// Base class for parent data stored on child layout nodes by their parent.
abstract class ParentData {
  /// Called when the child is detached from its parent.
  void detach() {}
}

/// Parent data used by box layout algorithms to position children.
class BoxParentData extends ParentData {
  /// The offset at which the child should be placed relative to its parent.
  Offset offset = Offset.zero;

  @override
  String toString() => 'BoxParentData(offset: $offset)';
}

/// Parent data used by [FlexLayoutNode] to communicate flex factors and fit.
class FlexParentData extends BoxParentData {
  int _flex = 0;

  /// The flex factor for this child. Must be non-negative.
  int get flex => _flex;
  set flex(int value) {
    assert(value >= 0, 'flex factor must be non-negative: $value');
    _flex = value;
  }

  /// How this flexible child should size itself along the main axis.
  FlexFit fit = FlexFit.loose;

  @override
  String toString() =>
      'FlexParentData(offset: $offset, flex: $flex, fit: $fit)';
}
