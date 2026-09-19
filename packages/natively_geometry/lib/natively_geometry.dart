/// Natively Geometry library.
///
/// Architecturally owns the scalar geometry primitives, rectangles, offsets, insets, and alignments.
///
/// See `docs/MODULE_BOUNDARIES.md` and `ARCHITECTURE.md`.
library;

export 'src/alignment.dart' show Alignment;
export 'src/alignment_directional.dart' show AlignmentDirectional;
export 'src/alignment_geometry.dart' show AlignmentGeometry, MixedAlignment;
export 'src/border_radius.dart' show BorderRadius;
export 'src/edge_insets.dart' show EdgeInsets;
export 'src/edge_insets_directional.dart' show EdgeInsetsDirectional;
export 'src/edge_insets_geometry.dart' show EdgeInsetsGeometry, MixedEdgeInsets;
export 'src/matrix4.dart' show Matrix4;
export 'src/offset.dart' show Offset;
export 'src/radius.dart' show Radius;
export 'src/rect.dart' show Rect;
export 'src/size.dart' show Size;
