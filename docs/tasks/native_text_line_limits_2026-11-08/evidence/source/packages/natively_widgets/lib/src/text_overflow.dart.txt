/// How text outside its allocated native bounds is presented.
///
/// Native paragraph paint uses a retained child inside a bounded allocation.
/// Overflow never expands touch/accessibility bounds and respects ancestor clips.
enum TextOverflow {
  /// Clip native glyph paint to the constrained allocation.
  clip,

  /// Mask overflowing native glyphs at the trailing edge, or bottom for vertical
  /// overflow. The fade extent uses the root font's native ellipsis metrics.
  fade,

  /// Use native tail truncation. Without a line cap, retain fitting explicit
  /// paragraphs and stop at the first overflowing paragraph.
  ellipsis,

  /// Allow native glyphs outside the allocation, subject to ancestor clipping.
  /// Layout, touch and accessibility bounds remain constrained.
  visible,
}
