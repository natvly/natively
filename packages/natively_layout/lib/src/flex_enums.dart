// Flex layout enums for Natively layout.
//
// Conforms to docs/LAYOUT.md, docs/NODE_MODEL.md, and Flutter 3.47.2 compatibility baseline.

/// The two cardinal layout axes.
enum Axis {
  /// Left-to-right (or right-to-left) horizontal axis.
  horizontal,

  /// Top-to-bottom (or bottom-to-top) vertical axis.
  vertical,
}

/// How a flexible child should size itself along the main axis.
enum FlexFit {
  /// The child is forced to expand to fill the allocated space.
  tight,

  /// The child is permitted to be as small as it wants up to the allocated space.
  loose,
}

/// How much space should be occupied along the main axis by a [Flex] layout.
enum MainAxisSize {
  /// Minimize the amount of free space along the main axis, subject to incoming constraints.
  min,

  /// Maximize the amount of free space along the main axis, subject to incoming constraints.
  max,
}

/// How children should be placed along the main axis in a [Flex] layout.
enum MainAxisAlignment {
  /// Place the children as close to the start of the main axis as possible.
  start,

  /// Place the children as close to the end of the main axis as possible.
  end,

  /// Place the children as close to the middle of the main axis as possible.
  center,

  /// Place the free space evenly between the children.
  spaceBetween,

  /// Place the free space evenly between the children as well as half of that
  /// space before the first and after the last child.
  spaceAround,

  /// Place the free space evenly between the children as well as before the
  /// first and after the last child.
  spaceEvenly,
}

/// How children should be aligned along the cross axis in a [Flex] layout.
enum CrossAxisAlignment {
  /// Place the children with their start edge aligned with the start side of the cross axis.
  start,

  /// Place the children with their end edge aligned with the end side of the cross axis.
  end,

  /// Place the children so their centers align with the middle of the cross axis.
  center,

  /// Require the children to fill the cross axis.
  stretch,

  /// Align the children along their text baseline.
  ///
  /// NOTE: Unsupported in Phase 7. Fails loudly if passed to Flex layout.
  baseline,
}

/// The direction in which vertical layout flows.
enum VerticalDirection {
  /// Layout starts at the bottom and proceeds upwards.
  up,

  /// Layout starts at the top and proceeds downwards.
  down,
}

/// The direction in which horizontal text or layout flows.
enum TextDirection {
  /// The text flows from right to left (e.g. Arabic, Hebrew).
  rtl,

  /// The text flows from left to right (e.g. English, French).
  ltr,
}

/// The physical edge on which a Flex overflow extends.
enum FlexOverflowEdge { left, right, top, bottom }
