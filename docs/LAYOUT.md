# Layout Specification

## Status

This specification defines how Natively computes sizes and positions for a
widget tree before applying that geometry to native views.

## Fundamental rule

```text
Constraints go down.
Sizes go up.
Parents set positions.
```

More formally:

1. A parent supplies `BoxConstraints` to each child it lays out.
2. A child returns a `Size` satisfying those constraints.
3. The parent chooses the child's position.
4. The parent returns its own constrained `Size`.
5. Only after layout is resolved is geometry converted into native mutations.

## Layout is not rendering

Natively computes positions and sizes in Dart. UIKit and Android apply that
geometry and handle rendering, compositing, accessibility and control behavior.

```text
Dart layout:
Rect(x, y, width, height)

Native host:
apply that rectangle to UIView / Android View
```

### Native sheet layout

Android sheet presentation roots apply ADR-0023's 2026-11-19 measurement
amendment: a real native parent offer supplies tight width and finite loose
height. Ordinary Dart layout returns the content extent through the existing
frame mutation. The observed clipped viewport and insets remain separate
MediaQuery observations, not the maximum for future content growth. Native
Material owns sheet positioning and interaction; ordinary page/modal and other
presentation roots keep their tight native bounds. No layout algorithm depends
on FFI or performs a second intrinsic traversal to size a sheet.

The Android content stop and the iOS content detent use that independent offer.
When a content-sized child fills the offer, Material keeps it at the full
position even if the native full position applies additional status-bar
padding. Android fixed, fractional and full stops without a content stop
give Dart a tight, visible viewport. UIKit and Material still measure and
apply system chrome and keyboard insets.

For a content-only Android sheet or an iOS sheet with a sole supported
content detent, the outer Scaffold fits its measured AppBar and body within
that offer. Only the height is loose. The body can still expand under the
finite maximum. On Android, SafeArea uses the route's residual overlap after
Material applies panel padding. On iOS, default placement reserves the
observed UIKit top inset for a body without an automatic content scroll and
consumes that region in descendant media. Explicit extension and UIKit's
designated primary scroll retain under-bar placement. Multiple or omitted
positions use existing sheet sizing, as does the iOS 15 native-large fallback.

## Canonical units

Natively layout uses logical units.

- iOS host maps logical units to points.
- Android host maps logical units to density-independent units and converts to pixels at the host boundary.

Platform density must not change Dart layout semantics.

## BoxConstraints

Conceptually:

```dart
class BoxConstraints {
  final double minWidth;
  final double maxWidth;
  final double minHeight;
  final double maxHeight;
}
```

Invariant:

```text
0 <= minWidth <= maxWidth
0 <= minHeight <= maxHeight
```

Maximum values may be infinity when the axis is unbounded.

NaN is always invalid.

Negative minima are invalid.

## Constraint satisfaction

Every successful layout result MUST satisfy:

```text
minWidth <= size.width <= maxWidth
minHeight <= size.height <= maxHeight
```

for finite maxima.

The engine should provide assertion helpers that validate this invariant in debug and test mode.

## Tight constraints

A constraint is tight on an axis when min equals max.

A tightly constrained child does not choose a different size on that axis.

## Loose constraints

Loose constraints generally have zero minimum and finite or infinite maximum.

## Constrain operation

All explicit preferred sizes are requests, not commands.

For example, a `SizedBox(width: 100)` under a tight width of 80 resolves to 80.

The incoming constraint remains authoritative.

## Parent positioning

A child does not assign its own position in its parent's coordinate system.

The parent writes child parent data:

```text
child.offset = Offset(...)
```

or equivalent.

This is crucial for:

- Row
- Column
- Stack
- Align
- Center
- Padding

## Single-child algorithm pattern

Typical single-child layout:

```text
derive child constraints
    |
    v
layout child
    |
    v
choose own constrained size
    |
    v
choose child offset
```

## Multi-child algorithm pattern

Typical multi-child layout:

```text
inspect incoming constraints
    |
    v
layout non-flex/intrinsic children
    |
    v
allocate remaining space
    |
    v
layout constrained/flex children
    |
    v
choose own size
    |
    v
position children
```

## Structural layout must be pure

Structural layout MUST NOT call:

- FFI transport
- UIKit
- Android View APIs
- JNI
- MethodChannel
- development bridge
- native mutation commit

The only permitted platform-derived input is through a narrow measurement interface for intrinsic native leaf content.

## Native intrinsic measurement

Native measurement is allowed when the native control owns content metrics that Dart cannot reproduce reliably.

Primary examples:

- text
- editable text
- certain native controls with intrinsic size

The contract is:

```dart
abstract interface class IntrinsicMeasurementService {
  MeasurementResult measure(MeasurementRequest request);
}
```

The request must include every property capable of changing measurement.

For text, that includes at least:

- content
- font family or resolved platform font identity
- font size
- font weight
- style
- line height if controlled
- max lines
- wrapping mode
- locale where relevant
- text scale/accessibility scale
- maximum width
- platform environment version if required

The host returns logical-unit metrics.

## Native measurement does not own layout

Correct:

```text
Row asks Text leaf to layout under maxWidth 200
Text leaf asks native measurement service:
"measure this text under maxWidth 200"
service returns Size(173, 42)
Text leaf constrains result
Row continues layout
```

Incorrect:

```text
Row tells UILabel to Auto Layout itself
UIKit decides Row geometry
Dart reads resulting frames
```

## Measurement cache

Native measurement should be cached by a deterministic request key.

The cache must invalidate when any measurement-relevant input changes.

Do not cache merely by text string.

## Text

Natively MUST NOT maintain a hand-calibrated character-width table as the production source of truth for native text.

Text geometry must come from:

- native measurement, or
- a deliberately chosen independent text engine documented by ADR

If native UILabel/TextView rendering is used, native measurement is the preferred default.

## Row and Column

Row and Column are Flex specialisations.

They must define:

- main axis
- cross axis
- main-axis size policy
- cross-axis alignment
- main-axis alignment
- child order
- flex allocation
- overflow/error behaviour

## Flex

Flex layout must explicitly distinguish:

- inflexible children
- flexible loose children
- flexible tight children

Parent-specific flex data belongs in flex parent data.

Example:

```dart
class FlexParentData extends BoxParentData {
  int flex;
  FlexFit fit;
}
```

## Unbounded flex

Tight flex on an unbounded main axis is an error unless a future explicit semantic rule defines otherwise.

Do not:

- silently skip the flex child
- assign zero size
- substitute screen size
- use a magic fallback

The error must explain:

- which axis is unbounded
- which child requested tight flex
- likely structural cause

## Padding

Padding:

1. deflates incoming constraints for the child
2. lays out the child
3. adds padding back to child size
4. constrains its own result
5. positions child at the inset

Padding values must be non-negative unless an explicit API supports negative insets.

## SizedBox

Without a child, SizedBox chooses the requested constrained size.

With a child, its explicit dimensions tighten the constraints passed to the child where specified.

Incoming parent constraints remain authoritative.

## Align / Center

Align may loosen child constraints depending on width/height factors and must position the child based on alignment.

Center is an Align specialisation.

Do not implement Center as a hard-coded device-centre calculation.

## AspectRatio / FractionallySizedBox

Both widgets reuse the Dart single-child layout owner from ADR-0001.
`AspectRatio` chooses a finite parent-constrained size and gives the child tight
constraints at that size. Parent minima and maxima take precedence when there
is no size satisfying the requested ratio. A positive finite ratio and at least
one bounded axis are required.

`FractionallySizedBox` gives each axis with a factor a tight child size equal to
the bounded incoming maximum multiplied by that factor. An unset factor keeps
the full incoming constraints on its axis. The parent box constrains the child
size and positions the child using resolved alignment. A factor greater than
one can place child content outside the parent allocation. This structural
widget adds no clip. A set factor requires a finite nonnegative number and a
bounded axis. The widgets do not add intrinsic measurement or native placement.

## Wrap

Wrap measures each child with a loose main-axis maximum and an unbounded
cross axis. It groups consecutive children into rows or columns while they
fit the main-axis limit. The parent constrains the largest run extent and the
sum of run thicknesses and gaps. Main-axis alignment, run alignment, and
within-run cross-axis alignment use this final allocation and resolve
directions independently. Finite negative spacing can overlap children.

The default Wrap is virtual. When an application requests a supported
rectangular clip, the existing native clip boundary stays mounted across
layout changes and receives the clip property when the runs overflow. Dart
layout produces the overflow fact. Native views own drawing and hit testing.

## Container

`Container` should not become a monolithic layout algorithm.

Its implementation should compose smaller behaviours:

- constraints
- padding
- alignment
- decoration/native styling
- child

If compatibility requires complex Container precedence rules, specify them with tests rather than accumulating branches in one render object.

## Stack / Positioned

Stack owns child positions.

Positioned data is parent data associated with a child of Stack.

A Positioned wrapper must not simply disappear while losing positional metadata.

Required cases include:

- left/top
- right/bottom
- opposing edges defining size
- explicit width/height
- non-positioned children
- alignment
- partially unbounded Stack constraints

## Scroll containers

A scroll container may provide an unbounded constraint along its scrolling axis.

That does not transfer structural layout ownership to the platform.

The native scroll view may own scrolling behaviour and internal viewport mechanics after Natively has defined the content/host relationship.

Lazy lists are a specialised native container and may use platform item lifecycle while preserving Natively's declarative data/update semantics.

## Root layout

The native host provides an environment snapshot:

```text
logical viewport size
safe-area/system insets
keyboard insets
text scale
display density
locale/directionality where required
```

The root layout pass starts from that snapshot.

The root must never infer device size from arbitrary child state.

## Layout invalidation

A layout node is marked dirty when an input affecting its geometry changes.

Dirty layout propagates only as far as required.

A node whose own size depends only on its incoming constraints may declare
`sizedByConstraints` (constant for the node's lifetime). It is a relayout
boundary even under loose constraints: content changes cannot change the size
used by its parent. The lazy viewport has this property; its rows affect content
extent, not viewport size. Parent constraint changes still lay out that boundary
with the new constraints and must not be admitted as viewport-only work.

Changing a colour must not trigger layout.

Changing text may trigger intrinsic remeasurement and ancestor relayout.

## Determinism

Given identical:

- widget/layout state
- constraints
- measurement results
- environment snapshot

layout output must be identical.

No time, randomness, transport state, or native view-history dependency is allowed.

## No magic constants

Platform-defined minimum touch target or native intrinsic control sizes are valid only when they are explicit semantic inputs from the native component contract.

Arbitrary correction constants are forbidden.

## Rounding

The Dart layout model keeps logical doubles.

Pixel snapping, where necessary, happens at the platform application boundary.

The host must apply a documented rounding rule.

Dart layout must not accumulate platform pixel-rounding drift through the tree.

## Required invariant tests

Every layout primitive should be tested against:

- zero constraints
- tight constraints
- loose finite constraints
- minimum-only pressure
- maximum-only pressure
- nested constraints
- child larger than desired
- child smaller than desired
- unbounded axes where valid
- invalid combinations where invalid

## Conformance

When Natively claims Flutter-compatible behaviour for a layout primitive, add a Flutter-oracle fixture.

Generated JSON fixtures are not, by themselves, proof of Flutter-oracle provenance. The repository must retain a reproducible oracle-generation path or equivalent evidence before a primitive is promoted from `experimental` to `supported`.

See `docs/TESTING.md`.

## Phase 2 Implementation Architecture

Phase 2 implements the pure Dart constraints-based layout kernel:

1. **Geometry (`natively_geometry`)**: Immutable value types `Size`, `Offset`, `Rect`, `EdgeInsets`, and `Alignment` for the documented Phase 2 compatibility surface, with zero native/platform dependencies.
2. **Constraints (`natively_layout`)**: `BoxConstraints` implementing min/max bounds invariant ($0 \le \min \le \max$), tightness, boundedness, loosen, deflate, and enforce operations.
3. **Layout Tree (`natively_layout`)**: `LayoutNode`, `SingleChildLayoutNode`, `ParentData`, and `BoxParentData` owning layout execution, sizes, constraints, and child offsets.
4. **Layout Invalidation (`natively_layout`)**: Clean subtree skipping via relayout boundaries, upward `markNeedsLayout()` propagation, and deterministic in-memory `LayoutOwner.flushLayout()` processing shallowest dirty nodes first.
5. **Intrinsic Measurement Boundary**: Platform-neutral `IntrinsicMeasurementService` and `FakeIntrinsicMeasurementService` for deterministic text/leaf measurement tests without native host code. Fake measurements are keyed by the complete `MeasurementRequest` and fail loudly when no result or handler is registered; no character-width heuristic is used.
6. **Layout Primitives**: `SizedBoxLayoutNode`, `PaddingLayoutNode`, `AlignLayoutNode`, and `CenterLayoutNode`.
7. **Framework Adapter (`natively_widgets`)**: `SingleChildLayoutWidget` and `SingleChildLayoutElement` linking `Element` lifecycle to `LayoutNode` without polluting `Element` with layout geometry.

## Optional Scaffold composition — approved Phase 15B first slice

Owner approval: 2026-10-09. Implementation and native acceptance are recorded
separately in [the Phase 15B task](tasks/phase_15b_scaffold_preimplementation.md).
`natively_widgets` retains DecoratedBox, Padding, SafeArea and stable body/bar
branches. The accepted ADR-0035 measured-slot adapter owns current bar measurement
and body configuration; there is no separate layout system or native chrome owner.

Incoming finite constraints determine the composition size. A body-only Scaffold
applies no safe padding. Owner-approved keyboard-policy revision, 2026-10-11,
supersedes whole-composition keyboard exclusion and above-keyboard bottom-bar
placement. Measure with full incoming local height H; effective resize defaults
true and K is the current local `viewInsets.bottom` when resizing, otherwise zero.
For measured bottom height D, unextended body/action content ends at
`max(0, H - max(K, D))`. Fitting bottom bars end at H, independently of K, and can
be covered by the keyboard. Preserve top-extension geometry, the existing action
residual SafeArea/margin and the zero-valued outer Padding ancestor for identity.
Do not reconstruct independent P/V/I fields or recover ancestor-consumed regions.
`appBar` consumes top/left/right padding through SafeArea over full local media.
Owner-approved revision, 2026-10-10: generic `bottomNavigationBar` has no implicit
SafeArea. Its media removes only top padding; bottom and side fields remain for
explicit child consumers. When resize is false and bottom viewInsets is nonzero,
replace only bottom padding with bottom viewPadding in that child media.
Measure the supplied child at the available width;
an explicit `SafeArea(top: false, child: ...)` contributes its own height once.
Present bars still remove top/bottom body padding through existing `removePadding`,
based on presence, even for a zero-height bottom child, then remove bottom
viewInsets only when resizing. Residual side
information remains available to explicit body consumers. Appearance provenance
and other media fields survive each existing transform.

Local-bottom anchoring and max(K,D) exclusion follow the pinned Flutter subset;
generic slots do not promise native bars or Material components. The
[approved correction](tasks/phase_15_scaffold_bottom_bar_keyboard_policy_preimplementation.md)
records the per-slot fields and independent geometry. Flex overflow/unbounded-constraint behaviour
remains explicit. No device/media-size fallback, blanket body safe padding,
floating keyboard geometry or overlay ownership is admitted. Subsequent approved
floating-action/top-extension slices retain their recorded contracts. The
[spacing review](tasks/phase_15_scaffold_bottom_spacing_keyboard_motion_review.md)
records the correction and preserves historical evidence.

Owner-approved Phase 15E additionally admits `extendBody = false` experimentally.
Let E be that unextended endpoint. With a present bottom bar and `extendBody`
true, extend the raw body endpoint to H only when K<=D; K>D retains E.
`extendBodyBehindAppBar` independently chooses body top 0 or measured T.
Body media synthesises bottom padding `max(residualPadding.bottom, extended ? D : 0)`
after existing slot/resize transforms. The action retains separate media and its
unextended E pocket, even when the body extends. Current measured constraints,
existing ADR-0035 scoped configuration, stable branches and one canonical commit
remain the owners. No host, environment or layout lifecycle change. See
[the accepted bottom-extension record](tasks/phase_15e_bottom_body_extension_preimplementation.md)
for independent geometry/media fixtures and complete native acceptance.

For an iOS 26+ standalone UIKit NavigationBar in its bottom presentation,
ADR-0053 admits automatic bottom overlap for an eligible vertical primary
scroll along the ordinary active body path, including with detached Search.
With the ordinary extension flag omitted, the measured
slot keeps the same bar size, keyboard exclusion and action pocket. It
offers the full body viewport when the scroll body is eligible and K<=D.
If laying out a nested measured Scaffold first mounts that body, the slot
resolves the changed offer within the same layout pass. The measured
footer supplies the resting content clearance. A primary scroll already
receiving UIKit bottom safe-area adjustment adds only the remaining
portion as Dart content padding, in addition to explicit app padding.
See the [standalone viewport check](tasks/phase_15_ios_standalone_tab_overlay.md).

## AppBar title sizes — ADR-0042

Android's native Expressive component supplies default intrinsic dimensions for
standard, medium and large static AppBars through the existing ADR-0012
measurement service/cache. Dart supplies the finite allocated width, applies
parent constraints and positions the leaf/body. No Dart-selected default height
or initialization placeholder is used. A parent maximum below the complete
intrinsic height fails explicitly. A larger parent minimum remains binding.
An explicit standard toolbarHeight is a developer request; medium/large reject
it. Public leadingWidth remains unsupported.

A direct Scaffold medium/large AppBar uses the approved native collapsing
envelope. Android owns bar collapse and body positioning; Dart sizes the body
using the native-measured pinned-row reservation. The native compact row is a
design constraint of that component, not a separately chosen Dart constant.
System insets stay outside content-only intrinsic metrics and are added once by
the existing Scaffold/safe-area contract. Static use does not collapse.

On iOS both expanded sizes select UIKit's single large-title appearance. UIKit
owns collapse, bar geometry and scroll inset adjustment through the existing
route content-scroll association. No observed bar height becomes a Dart constant.
Only one vertical primary scroll owner, or a non-scrolling body, is admitted.
Competing or nested horizontal primary scroll compositions fail explicitly.
Historical stage-1 fixed slots are superseded by ADR-0042's accepted amendments.

## Native slot offers and composed AppBar content — ADR-0045

The native slot owns outside toolbar geometry. Its real compact row supplies a
finite content offer. UIKit uses the compact row without subtracting nominal
configuration insets, which can compress during fitting; Android excludes its
actual native padding. Dart uses existing LayoutNodes under loose offer
constraints to compute preferred extent.
Native fitting combines that extent with existing control insets/minima/explicit
bounds; UIKit/MDC supplies final allocation. Dart lays out the same subtree under
tight allocated bounds and publishes only final local descendant frames.
Allocation-only changes do not replace the preferred size with the compressed
size. Unchanged bounds deduplicate through normal events, without another scheduler.

Initial empty reservation performs no structural child layout until a positive
offer/allocation. Hidden slots retain last valid layout; concealment is not
unmount. Route MediaQuery remains route media; slot width is a constraint. Native
text measurement uses inherited scaling. Long/large text can wrap and clip within
the finite compact row; no font shrinking, ellipsis or enlarged chrome is implied.
Fixed-size asynchronous DecorationImage changes replace pixels without changing
fitting. Layout does not depend on transport or native APIs. See
[ADR-0045](adr/0045-native-subtree-hosting-for-appbar-composition.md).

### Image intrinsic sizing (ADR-0048)

ImageLayoutNode receives oriented native pixel dimensions as immutable sizing
inputs, divided by provider scale. It makes no native measurement/FFI call. Explicit
width/height tighten the incoming constraints with parent limits preserved; pending
images use the resulting smallest size. Ready images use the pinned RenderImage
aspect-preserving shrink/grow order, then satisfy both axes' constraints. Parents
still position children. Image dimensions apply to the image child supplied to
frameBuilder; replacement widgets have ordinary layout. An outer SizedBox constrains
all branches. The retained acquisition proxy passes through its visible child's size.
Native image content fit/alignment/mirroring changes presentation within the canonical
leaf frame and never feeds native layout back into structural geometry.

### Actual keyboard occlusion (approved 7 November 2026)

During native keyboard motion, environment updates describe the observed current
local occlusion rather than a notification's future target. The existing runtime
frame service runs ordinary constrained layout after native callbacks/active
commits return. Native keyboard/scroll gestures remain platform-owned; Natively
structural layout is not delegated to native constraints. See
[interactive keyboard geometry](tasks/interactive_keyboard_geometry_2026-11-07/README.md)
and ADR-0016/0036. Integrated motion acceptance remains separately required.

### Opt-in native paragraph trailing layout (approved 7 November 2026)

Ordinary Text/Text.rich additionally use NativeParagraphLayoutNode under the
8 November ADR-0012 resolved-paragraph amendment. Resolved inheritance, per-font
scaling, alignment/direction, native wrapping, all overflow modes and maxLines participate in
the existing configured measurement/cache path. Native glyph metrics remain
intrinsic information; Dart constraints still bound allocation. No native
structural layout or Dart text-shaping algorithm is introduced. TextWithTrailing
retains its separately approved untruncated paragraph contract below.

TextWithTrailing uses native paragraph geometry from its read-only native text
view mapping. Structural layout may use the native final-line occupied interval
and baseline to place a passive trailing child; insufficient space places that
child on a subsequent line. Parent constraints remain authoritative. Internal
baseline queries return native text baselines or child-offset translations, and
Row exposes its first baseline-bearing child. This does not admit Flex baseline
alignment. Ordinary Text uses the separate resolved paragraph-options request. See
[trailing-text contract](tasks/trailing_text_layout_2026-11-07/README.md).

### Paragraph allocation versus glyph paint (approved 8 November 2026)

Ordinary Text/Text.rich's configured native paragraph result supplies intrinsic
size/baseline only. Parent constraints determine the final root size in all four
overflow modes. Visible glyph paint may exceed that size; it does not enlarge
layout, hit testing or accessibility allocation. Native paragraph owners position
their passive paint child internally from native metrics; this is leaf paint,
not UIKit/Android ownership of structural layout. Cache keys include effective
root/run font metrics, wrapping, cap, alignment/direction and overflow; colors
remain paint-only. No second text measurement or animation path is introduced.
See [ADR-0012](adr/0012-native-text-measurement-and-styling.md).
