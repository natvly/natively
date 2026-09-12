// ParentData abstractions for Natively layout.
//
// Conforms to docs/NODE_MODEL.md and docs/LAYOUT.md.

import 'package:natively_geometry/natively_geometry.dart';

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
