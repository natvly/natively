// Stack-related enumerations for Natively layout.
//
// Conforms to docs/LAYOUT.md, docs/NODE_MODEL.md, and Flutter 3.47.2 compatibility baseline.

/// How to size the non-positioned children of a [StackLayoutNode] or [Stack].
enum StackFit {
  /// The constraints passed to the non-positioned children are loosened
  /// (minWidth and minHeight are set to 0.0).
  loose,

  /// The constraints passed to the non-positioned children are tightened to the
  /// maximum size allowed by the parent constraints.
  expand,

  /// The constraints passed to the non-positioned children are passed through
  /// unmodified from the parent constraints.
  passthrough,
}
