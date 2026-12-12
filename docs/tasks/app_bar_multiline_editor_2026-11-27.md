# Issue #25 · Sheet editor under a native AppBar

The coordinating reviewer approved the scope on 27 November 2026 under
the owner's delegated authority.

The [issue recording](https://github.com/binemmanuel/natively/issues/25)
shows the autofocus keyboard opening over a sheet with no visible placeholder,
then a long pasted note and manual scrolling under the Add Note title.

The exact public Dart composition reproduces the placeholder failure. At rest
with the keyboard visible, the window-relative editor starts at y=62 and ends
at y=611. The native AppBar ends at y=136. The editor observes all 74 points of
top safe area, but its adjusted top inset is zero. Its 16-point document
padding puts the hint around y=79. The route association currently admits only
NativelyScrollView, so UIKit does not treat this UITextView as its content scroll.

The isolated public UIKit association probe nominated the same retained editor
via `setContentScrollView(_:for: .top)` and `.automatic`. UIKit set the
adjusted top inset to 74 and the resting offset to −74. The hint moved to y=153
without moving the editor's outer frame. On the next host update, the original
route graph cleared the undeclared association, reproducing the original
placement. This proves the mapping is viable and must travel through the
existing route association.

The wrapped control is a separate issue. A real native paste inserted
2,645 UTF-16 units into the growing editor. Its outer scroll view correctly
kept the resting offset at −74, but the caret settled at y=1278 with the
keyboard clipping the view at y=611. The existing reveal targets the whole
editor rectangle. That rectangle is taller than the available viewport and
already starts at its visible top. Revealing it cannot keep the caret visible.
The standalone editor's paste also left the caret below the clipped viewport
in the unassociated baseline.

## Approved scoped mapping

- On iOS, a direct unbounded multiline TextField in a Scaffold body under
  a managed AppBar may nominate its retained UITextView as the existing top
  content scroll view. Nomination is independent of keyboard visibility.
  UIKit derives the adjusted inset and the resting offset from the existing
  native viewport. The outer frame stays edge-to-edge. Explicit
  `extendBodyBehindAppBar: true` keeps the current raw underlap even at rest.
  An outer scroll view continues to own its own viewport. Other Scaffold
  bodies, text-field decorations, single-line fields and Android keep their
  existing mapping.
- For an internally scrolling standalone editor, first test UIKit's normal
  reveal on the retained association. If real edit or viewport changes still
  leave an insertion caret out of view, ask the existing UITextView to reveal
  its current native caret at that point. Skip when it is already visible,
  unfocused, composing, selecting a range, or under native scroll gestures.
  No Dart selection replay, persistent correction or wrapper is needed.
- For a wrapped focused multiline editor that cannot fit inside its outer
  scroll viewport, refine the existing ensure-visible request to the current
  native caret of the attached editor matching the request rectangle. A
  fully fitting field still uses its whole rectangle and padding. Reuse the
  existing scroll host clamping, animation and interaction guard. A reveal
  is a response to edit/growth or viewport changes. Manual scrolling is
  never itself a reason to reposition.

The investigation used Scaffold's local body configuration,
NativelyPrimaryScrollScope, the retained `contentScrollView` designation,
`NativelyTextView` and its native edit callbacks, and EnsureVisibleMutation.
Dart owns allocation, explicit edge policy and timing of existing outer
reveal requests. Natively declares the current viewport and matches the
existing reveal target. UIKit owns safe-area insets, edit selection and
native scrolling. No new native scroll surface or layout owner is proposed.

The approval covers the viewport designation and the target of oversized
editor reveals. Standalone caret assistance is conditional on independent
failure evidence after the retained association is in place.

## Ownership and compatibility

The widget layer owns the direct-body policy and the canonical designation.
The iOS route host owns attachment and retirement of the designated view.
UIKit owns the adjusted inset, text layout, selection, IME and both native
scroll offsets. For a freshly pasted note, TextKit first reported the caret
115 points above its settled position. The editor requests layout for the
range between the native viewport and the caret. If UIKit's old scroll
extent still clamps the reveal, the editor retries once when UIKit expands
that extent, provided the same insertion point remains eligible.

Flutter API verified against Flutter 3.47.2 / Dart 3.13.2 at
`d3b14c876900e553bc736ca19295fc09e3853e8e`. The existing complete
[TextField inventory](../API_FIDELITY.md#phase-13-api-fidelity-closure-native-text-input)
and [Scaffold inventory](phase_15b_scaffold_preimplementation.md#3-verified-references-and-pinned-api-audit)
retain their classifications. The pinned Scaffold allocates its default body
below its AppBar, and pinned EditableText reveals its insertion point after
layout. Natively keeps the iOS viewport behind the translucent AppBar and
uses UIKit adjusted insets and caret geometry. The wrapped path continues
to use the existing `scrollPadding` value. The widget API keeps its existing
constructors, properties and classifications.

## Verification

The mounted fixture used the issue's Add Note sheet and an existing iPhone 17
Pro Max simulator on iOS 26.4. XCTest opened the sheet, observed the software
keyboard, pasted 45 synthetic lines through the UIKit edit menu, inserted one
more character and dragged the document back to its first line. The fixture
also resigned and restored native focus to resize the actual viewport with the
keyboard. The native samples use window coordinates in points.

| Native observation | Before | With the correction |
| --- | --- | --- |
| Standalone hint with the AppBar ending at y=136 | y=79 | y=153 |
| Standalone caret after paste with the viewport ending at y=611 | y=761–782 | y=590–611 |
| Wrapped caret after paste with the outer viewport ending at y=611 | y=1278–1299 | y=575–596 |
| First line after dragging back to the top | Covered by the bar in the standalone editor | y=151 in both paths. The designated scroll view rests at −74. |
| Explicit edge-to-edge hint | y=79 | y=79 |

Both viewports expanded to y=956 when the keyboard closed and returned to
y=611 when it reopened. The selection remained collapsed at UTF-16 offset
2645 throughout that cycle. The wrapper's native scroll offset moved to
reveal the caret while the inner editor's offset stayed zero. Manual dragging
could move either document behind the bar and did not pull it back to the
caret.

The scoped Dart suites passed 354 tests. They exercised Scaffold and AppBar
projection, editor focus and editing, and ABI encoding. The projection
regression covers native identity on retirement and reselection, wrapped
scroll ownership, an older host capability and Android. The analyzer
reported no issues in the changed Dart sources.

Seven scoped XCTest cases passed on the same existing simulator. They covered
host association and retirement, an actual UIKit editor after an edit and
resize, a wrapped oversized editor and selected-range protection, and existing
AppBar and scroll behavior. The mounted UI run supplied separate evidence
about the exact sheet, native paste and geometry. Native device evidence is
limited to iOS 26.4 Simulator. Android was verified in Dart, and older iOS
behavior was checked through the capability fixture.

All 12 mounted geometry assertions passed. The disposable fixture, raw
recording, logs, XCTest bundles and test-only builds were removed. The
simulator was returned to shutdown.
