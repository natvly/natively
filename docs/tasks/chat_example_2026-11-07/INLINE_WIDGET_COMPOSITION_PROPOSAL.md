# Native inline widget composition proposal

Production approval is pending for ordinary inline widgets and for terminal
placement. Chat continues to use its current private paragraph layout while
these contracts are evaluated.

## Ordinary inline placement

A passive native widget between two text runs is the first proposed use of
Flutter's constructor shape:

```dart
Text.rich(
  TextSpan(
    children: [
      const TextSpan(text: 'Reported by '),

      WidgetSpan(
        alignment: .baseline,
        baseline: .alphabetic,

        child: PublicationBadge(key: ValueKey(publication.id)),
      ),

      const TextSpan(text: ' on Tuesday'),
    ],
  ),
)
```

The paragraph reserves the measured child rectangle and wraps the placeholder
as a unit. UIKit or Android shapes, breaks, and orders the text. Natively would
retain and place the existing child view, using geometry returned by the same
native paragraph configuration that renders the text. Dart owns the widget
tree, child layout, and retained identity. This passive scope does not establish
a contract for selecting through, focusing, or editing an attachment.

### Native probes

| Probe | Result |
| --- | --- |
| Mounted Android API 37 `TextView` with two `ReplacementSpan`s | Native draw positions matched independently created `StaticLayout` line baselines and horizontal positions in eight combinations. This covered LTR and mixed Arabic/numerals, widths 115 and 280 px, font sizes 16 and 29 px, and both placement within a line and wrapping. The span drew a box of fixed measured size. A separately retained native child was outside this probe. |
| Android accessibility tree | The native node exposed U+FFFC in its text with individual attachment descriptions at offsets 12 and 20. The public description API starts at API 30. An explicit whole-paragraph label exposed the expanded sentence once as the node's content description. The node still exposed the raw placeholder text through its text property. Actual speech and older Android remain unverified. |
| Mounted iOS 26.4 `UILabel` and read-only TextKit 1 `UITextView` | Native text painted both attachment images at the declared size. Detached TextKit's horizontal results matched the rendered bounds to within 0.3 pt. In the narrow mixed RTL case at size 29, the vertical comparison missed by up to 4.08 pt in the label and 4.41 pt in the text view. This does not establish authoritative vertical geometry for a widget overlaid on the current native paragraph. |
| UIKit accessibility tree | The stock label exposed “Reported by  on Tuesday”, dropping the attachment. An explicit grouped static label with the decorative child and the underlying visual label hidden from accessibility exposed “Reported by City Desk on Tuesday” once. The grouped variant demonstrates a passive reading alternative at tree level. Spoken output and independent child semantics remain unverified. |

A fixed rectangle with an accessible grouped label is a candidate for passive
content. Admission still requires correct mounted UIKit geometry, proof that a
retained native child can occupy the returned rectangle, and ordered spoken
output without duplicates or replacement characters on the declared runtime
range. Interactive and nested widgets require their own ownership and
accessibility assessment.

### Flutter API verified

The pinned baseline is Flutter 3.47.2 at
`d3b14c876900e553bc736ca19295fc09e3853e8e`. The existing
[Text and InlineSpan inventory](../../API_FIDELITY.md#phase-12-api-fidelity-closure-text-textrich-selectabletext-and-selectabletextrich)
covers the unchanged `Text.rich` constructor. The Flutter `WidgetSpan`
constructor and inherited public properties are classified below for this
proposal. Flutter's rendering and traversal methods are outside the native
model's public compatibility scope.

| Surface | Pinned Flutter behavior | Natively disposition |
| --- | --- | --- |
| `child` | Required. The widget participates in paragraph-width layout and contributes its own semantics. Flutter can lay out interactive children and recursively nested spans. | Passive child deferred to native inline-composition admission. Independent child semantics, interactive children and recursive widget attachments are not admitted in this proposal. |
| `alignment` | Defaults to `PlaceholderAlignment.bottom`. Also supports `top`, `middle`, `baseline`, `aboveBaseline` and `belowBaseline`. | All deferred. Alphabetic baseline is the probed candidate. Before accepting the Flutter constructor, validate its default bottom alignment against real line descent. Defer the remaining alignments to the native placeholder-geometry follow-up. |
| `baseline` | Optional for non-baseline placement and required for the three baseline-relative modes. Flutter supports alphabetic and ideographic baselines. | Alphabetic deferred to the native geometry gate. Ideographic deferred to baseline-specific CJK native geometry and conformance. |
| `style`, inherited from `InlineSpan` | Applied to the placeholder through the paragraph builder. The inherited span font size affects inline child scaling with the active scaler. The child still provides its own widget styling. | Deferred to the inline text-style and text-scaling audit. Acceptance requires a verified mapping for inheritance and scaling. |
| `TextSpan.children` and `Text.rich` | Support this span among text runs. Selection-enabled text has additional selection and semantics behavior. | Existing text-only behavior remains supported. Widget children are deferred by the gates above. Selectable and editable attachments are not admitted here. |

The grouped spoken label is an intentional candidate deviation from Flutter's
independent descendant semantics. There is no production API or compatibility
claim in this proposal.

## Terminal placement

Chat's footer needs a paragraph placement rule. After native shaping sets the
final line, lay out the child against the directional trailing edge. Place it on
the last line when the occupied text has enough space for the child and the
minimum horizontal separation. Otherwise, place it at the same directional edge
on the next line with independent vertical spacing. Chat currently uses 6 logical
pixels for each value. If the child has no alphabetic baseline, the current
Chat rule aligns its bottom edge to the final line bottom.

A terminal child can be laid out entirely outside shaping, with native text
receiving the existing attributed string. It needs plain final-line geometry and
the child's measured size and optional baseline. Ordinary `WidgetSpan` would
instead need attachment geometry from shaping. Requiring a final `WidgetSpan`
for the terminal rule would add a dependency on that unresolved public subsystem
and require special handling for the final span of a nested tree.

The delegated design review initially chose the plain `Text` constructor on
18 November 2026. The owner subsequently paused implementation for comparison
with the inline-reservation proposal. The earlier `SelectableText` option was
declined. The Dart work in progress is preserved outside production sources.
The static paragraph and one passive, independently retained child share a
composite allocation. The child follows the paragraph in accessibility reading
order in either position. The existing paragraph's full text or `semanticsLabel`
and the child's accessible content each appear once.

```dart
Text(
  message.text,
  style: TextStyle(fontSize: 16, color: colors.text),
  textAlign: .start,
  trailingInlineGap: 6,
  trailingWrappedSpacing: 6,

  trailing: MessageStatus(message: message),
)
```

The experimental candidate adds `Widget? trailing`, `double trailingInlineGap`
and `double trailingWrappedSpacing`. Each gap defaults to zero and must be
finite and nonnegative. A supplied child requires bounded width. The child
receives ordinary loose constraints up to that width. The inline branch uses
the occupied final-line bounds at the allocated width. Baseline alignment that
would put the child above the paragraph wraps it to the next row. The composite
constrains its required height using the existing structural sizing and overflow
rules. A height shortfall preserves positions and follows ancestor clipping.
The slot adds no clipping, scaling or shrink-to-fit behavior.

The candidate uses inline placement for compatible native metrics, resolved
wrapping with no line cap, clip overflow and a positive resolved text size.
Resolved line caps, no-wrap, other overflow modes and zero scale retain their
ordinary paint behavior with the child on the next row. For visible overflow,
wrapped placement must leave room for the native paint extent. In particular,
a parent height constraint cannot be used as the body height when native paint
extends beyond that allocation. Hosts that lack matching
final-line metrics also deliberately wrap. That fallback preserves content and
trailing alignment, with an extra row even when the final line has room.
`Text.rich` and interactive trailing children are outside this proposal.
Native text-only projections such as button labels need to reject a trailing
subtree explicitly because their existing projection accepts text alone.

In a product card, a passive “In stock” badge can finish a two-line title and
move to the next trailing edge when a longer translation fills the final line.
In an article index, a small publication badge can finish a wrapped headline
without leaving an empty column alongside every earlier line. In a transit
notice, a localized “Updated 08:34” status can follow a mixed-direction Arabic
paragraph and still use the paragraph's trailing edge on either path. All three
use the same sizing, reading order and two spacing inputs. The same contract
would cover Chat's timestamp and delivery indicator. Interactive controls
require a separate focus and accessibility contract.

`Row`, `Column` and `Stack` lay out rectangular children. Flutter's
`Wrap` would also allocate the paragraph as one rectangular child. None owns
occupied final-line bounds or baseline geometry. Extending a general box
container would expose paragraph-specific layout to callers. A paragraph policy
can use the existing native measurement internally without moving that work back
into Chat. It still needs its own API and acceptance review. In particular,
validation must cover reading order, truncation, final blank lines, RTL,
inline and wrapped spacing, and directional alignment at narrow widths.

On iOS 26.4 an `NSTextTab` followed by an `NSTextAttachment` wrapped a
40-unit child to x=0 at width 260 and size 16. Android API 37
`StaticLayout` with a `TabStopSpan` and `ReplacementSpan` gave the same
result. The required LTR position was x=220. Android also placed the wrapped
RTL child at x=60 at width 100, where the required position was x=0. A tab
stop cannot provide the directional edge after wrapping. The existing native
final-line metrics provide a viable separate boundary. UIKit compared occupied
bounds and baselines with mounted TextKit across 224 plain-text combinations,
including bidi, blank final lines and text scaling. Those results establish
plain-text geometry for this rule. Ordinary placeholder geometry remains a
separate capability.

### Ordinary Text measurement and compatibility

The final-line evidence above used the passive `UITextView` path. Ordinary
iOS `Text` now paints with a retained `UILabel` under ADR-0050. The current
`UILabel.textRect` measurement gives the whole paragraph's drawing rectangle.
The older final-line wire response describes the separate `UITextView` owner.
A native geometry candidate must match the mounted label before the inline
placement contract can be implemented on iOS. Android can inspect final-line
bounds and baseline on the `Layout` produced by its existing ordinary `Text`
configuration. Reuse those existing native paragraph owners and keep the
result internal. [ADR-0050](../../adr/0050-ios-text-paints-with-uilabel.md) ·
[UILabel textRect](https://developer.apple.com/documentation/uikit/uilabel/textrect(forbounds:limitedtonumberoflines:)) ·
[Android Layout](https://developer.android.com/reference/android/text/Layout)

On the iOS 26.4 simulator, the disposable probe mounted `NativelyParagraph`
with its actual `NativelyParagraphLabel` and used the native ordinary paragraph
measurement to allocate it. An independent 3× pixel scan isolated the last ink
band of the mounted label. Five plain strings included the Chat text, wrapped
Latin, mixed Arabic and numerals, fallback glyphs, and explicit newlines. The
matrix used widths 112, 174 and 278 points, sizes 16 and 25.6 points, and left,
right and center alignment.

| Check | Observed result |
| --- | --- |
| Raw Core Text frame final origin against mounted label paint | 42 of 90 differed by more than one point. Maximum discrepancy 7 points. |
| Core Text final line anchored to ordinary label height minus native line descent | All 90 mounted ink bounds within one point. |
| Empty text and trailing newline with a separately mounted marker fixture | All 36 preserved ordinary allocated height exactly and were within one point vertically. The marker left the preceding ink bounds unchanged. |
| Visible paint, with and without wrap, LTR and RTL, line caps unlimited, one and two | All 12 kept the following footer band clear when using full native paragraph height. |
| Positive control for insufficient body height | At a forced 10-point body allocation, the 92-point no-wrap `UILabel` painted into the footer band. |

Wrapped placement therefore needs the full ordinary paragraph height before
constraining the composite. A tight parent height constrains the composite and
uses normal ancestor overflow behavior. It must not compress the body's
measurement and place the footer inside that shorter paint area. The visible
overflow result above covers mounted UIKit. Inline admission still needs exact
placement and no overlap at the fit boundary, natural alignment, broader fonts
and runtimes, retained child identity and spoken reading order.

The withdrawn measurement candidate used NATM/NATR v27, kind 6, flags 0.
It retains the v25 request body, restricted to plain text with finite width,
positive resolved font size, no line cap, soft wrapping and clip overflow. Its
success response used the 84-byte geometry shape of v24 with kind 6. Ordinary
text options capability 3 selected it. A narrow implementation tested the
configured `UILabel` and ordinary Android `TextView` measurements through that
wire. The reviewer withdrew the candidate after the iOS probe below. Both
hosts and Dart have reverted to the existing v24/v25 contracts. The optional
correlated native diagnostics remain in the existing transport. [ADR-0012](../../adr/0012-native-text-measurement-and-styling.md#trailing-child-measurement-decision--18-november-2026)

The production Android v27 probe on the API 37 foldable emulator checked 192
ordinary mounted `TextView` configurations at density 2.4375. The returned
left/right edges and baseline matched native `Layout` in every case. A separate
bitmap scan tested 434 child-width decisions within one physical pixel of the
six-point gap measured from the actual ink edge. No inline choice crossed that
gap. In 278 comparisons the native line bounds required a wrap with unused ink
space, so the bitmap test verifies safety rather than equivalence to a glyph
pixel threshold. All 12 wrap/no-wrap, LTR/RTL and capped/uncapped visible-text
cases left the following band clear when using full native paragraph height.
The intentionally undersized control painted into that band. The complete
composed paragraph and child still need constraint and identity tests.

The production iOS v27 query returned a record in all 192 configurations on
iOS 26.4. The independent mounted label threshold test rejected the inline
candidate. It found 35 actual ink overlaps and 63 minimum-gap misses in 968
decisions at zero- and six-point gaps. For one 112-point, natural RTL, 16-point
Latin paragraph, visible ink started at x=1 point while the candidate reported
the occupied interval starting at x=23.1875 points. Explicit alignment also
produced single-pixel failures. The two native wire and retained v24 display
tests passed. A stable wire format and the earlier baseline probe do not make
this final-line geometry valid for placement. No widget uses it. Chat's interim
layout remains until the replacement can preserve inline placement on the
required platforms. The approved wrapped behavior remains available as the
design fallback when compatible final-line geometry is absent.

### Composition-only passive text view candidate

Chat's interim body already uses `NativelyPassiveTextView` on iOS and the
passive native `TextView` on Android. Existing v24 fitting uses those platforms'
read-only text-view line geometry. The new candidate projects the plain `Text`
options onto that owner only when a trailing child is supplied, the paragraph
qualifies for inline placement and the host supports the matching geometry.
Eligible bodies use the same passive owner in both the inline and wrapped
branches. Ordinary `Text` and ineligible or legacy compositions retain their
ordinary paint owner and use wrapped placement when a child is present.

Adding or removing the child, or an inherited configuration change crossing
eligibility, changes whether that passive paint adapter is selected. Conditional
paint ownership and the affected identity boundary require an explicit decision.
Compatible updates and width changes in either eligible branch must retain the
body and child. The proposed static text semantics must carry the same full label
and present before the child. A test must compare actual paint and reading order,
including mixed-direction text and a tight parent. Current Chat provides an
existing passive-view performance baseline. Probe-only approval neither changes
ordinary Text nor admits this conditional paint owner.

The iOS 26.4 independent pixel scan of the actual `NativelyPassiveTextView`
against existing v24 TextKit fitting passed 990 threshold decisions across
192 configurations. There were zero overlaps and zero misses of the minimum
gap at zero and six points. The matrix covered mixed Arabic and numerals,
natural/start/end/center alignment, two font sizes, and widths from 112 to 278
points. In 645 decisions native logical bounds required wrapping although there
was enough space from the ink edge alone. The retained UIKit pair kept both
view identities through two inline and two wrapped updates. Under a 10-point
composite height limit the body retained its full native height and the child
started six points below that full height.

Adding the static-text trait directly to the passive text view did not expose
the required static text to XCTest. The refined native fixture retained the
usual static `NativeParagraph` allocation root, kept the passive paint child out
of accessibility, and exposed body and footer in that order through the
containing view. The actual XCTest accessibility tree showed the full body label
and `11:43, sent` once each in that order at 300 points inline and 115 points
wrapped. A separate ordinary paragraph still had its native `UILabel` paint
child. This is accessibility tree evidence. Spoken VoiceOver and TalkBack are
open for the composed API.

Across nine paired native samples of 80 alternating width updates, the median
was 122.63 ms with the current Chat paint owner and layout, and 120.82 ms with
the candidate accessibility setup. This measures fitting and layout in the
fixture. It does not measure a Dart structural wrapper or full Chat scrolling.
The ordinary Text Dart tests separately covered defaults, scaling and direction.

The renderer amendment proposed for review retains one `NativeParagraph`
allocation and accessibility identity. Only the private paint child changes
when adding or removing a trailing slot or crossing inline eligibility on iOS.
An eligible composition retains its passive paint child across width changes
and either placement. Ineligible compositions and ordinary `Text` keep the
standard label path. Android can reuse its already-retained passive paint owner.
The composite keeps the same retained trailing child wherever the caller
continues to supply it. Native type, accessibility order and structural
composition still need verification in the actual widget. The proposed
renderer ownership change is pending review.

Flutter API verified against both pinned `Text` constructors and their public
fields. The baseline is Flutter 3.47.2 and Dart 3.13.2 at framework revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`. All existing classifications remain
in the complete ordinary text audit. The three proposed names are intentional
Natively extensions. Neither Flutter constructor exposes this slot or its
spacing parameters. [Complete audit](../native_text_line_limits_2026-11-08/TEXT_API_AUDIT.md) ·
[Pinned Flutter source](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/widgets/text.dart#L486-L549)

## Exposure and ownership

- `TextWithTrailing` and `TrailingTextLayoutNode` remain withdrawn.
- Chat still uses a private layout node and reads `NativeParagraphLayoutNode`
  in `message_paragraph.dart`. This interim policy violates the intended app
  boundary. Remove the private layout and the app's layout-package dependency
  when the approved ordinary `Text` path passes native placement, retained
  identity and accessibility validation.
- The internal `NativeParagraphLayoutNode` also supports ordinary wrapping and
  overflow. Keep that consumer and narrow the app-facing exposure after an
  approved replacement. Keep final-line metrics internal if the selected
  paragraph policy consumes them.
- Audit the paragraph request, metrics, measurement capability, FFI records and
  cache before changing their exports. Existing Text behavior and wire
  compatibility depend on the necessary internal plumbing.

## Owner review — empty inline reservation and bottom-end overlay

The proposed `Stack` contains `Text.rich` with an empty final inline rectangle
and one separate `MessageStatus` at the directional bottom end. This preserves
the idea of ordinary text with formatted spans and delegates the line break to
the native paragraph. It avoids making the `Text` constructor own a status
child. The physical position of the overlay belongs to the Stack. The position
and metrics of the inline rectangle belong to native text layout.

### Pinned Flutter semantics

Flutter 3.47.2 lays out a `WidgetSpan`'s actual child with the paragraph's
available width, gets the baseline when requested, supplies its dimensions to
the text engine, then positions the same child in the returned placeholder box.
The default alignment is `PlaceholderAlignment.bottom`. Baseline-relative
alignments require a `TextBaseline`. Flutter also scales the child according to
the surrounding span's font and includes its semantics at the placeholder's
logical position. A fixed-size empty rectangle plus a separate sibling only
exercises one narrow shaping case. It cannot establish `WidgetSpan` child,
alignment, scaling, hit-testing or semantics support. [WidgetSpan](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/widgets/widget_span.dart) ·
[RenderParagraph](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/rendering/paragraph.dart)

Flutter's default `StackFit.loose` gives each non-positioned child the same
loosened constraints. It takes their maximum width and height and then applies
alignment. Neither child's measured size configures another child. Full-width
paragraph allocation needs an explicit width constraint. Expanding all Stack
children also affects the status, unless the status is separately aligned or
positioned. A shrink-wrapped message uses the paragraph's actual final
allocation, which can differ from its maximum width. [RenderStack](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/rendering/stack.dart#L585-L648)

### What the call site requires

The empty rectangle needs the real mounted status size before native text
shapes. `Stack` and `Text.rich` expose no way to supply the measured size or
baseline of that separate sibling in the same layout. Chat's status width and
height vary with timestamp text, localized digits and suffixes, font scale,
and the delivery glyph. Its baseline also includes the time label's offset in
the status row. A literal width, a previous frame's size or a second hidden
status widget changes the contract. An actual `WidgetSpan(child: status)`
provides the one-child sizing path, but occupies the native placeholder's
logical position. Passing the already scaled size of an overlaid sibling back
into a Flutter-shaped `WidgetSpan` would also need to account for the span's
own automatic child scaling.

A fixed inline reservation affects the same native line ascent and descent
whether it fits or wraps. It cannot independently apply a horizontal gap only
beside inline text and a vertical gap only above a wrapped status. Padding the
reservation changes the inline line height as well. A bottom-end overlay also
aligns to the paragraph allocation's bottom rather than the final alphabetic
baseline. Bidi can move the logical reservation away from that physical edge.
Placement of the status inside the actual measured rectangle would be the
ordinary `WidgetSpan` contract, with no physical trailing-edge guarantee.

The reservation can coexist with bold or other already admitted attributed
runs. Natively's current plain and rich text contract excludes interactive
per-run link activation and its accessibility semantics. The presence of a
native link attribute in a fixture does not establish a link feature. [Pinned Text audit](../native_text_line_limits_2026-11-08/TEXT_API_AUDIT.md)

### Mounted comparison

The SDK-independent controls used the actual ordinary paragraph paint owners
and a single separately mounted status fixture measured before shaping. They
used the Chat time font and spacing, localized time strings and a fixed-size
glyph proxy for the delivery asset. This deliberately gives the overlay
experiment its true status size without claiming that the Stack call can
produce it. UIKit measured the status baseline using the label's native
baseline anchor. Android read the mounted `TextView` baseline. The matrices
covered LTR, RTL, mixed text, formatted runs, a trailing blank line, standard
and 1.6× text scale, widths near the fit threshold and a narrow control. Half
the decisions used full width and half used a fitted shrink-wrapped width.

| Observation | Mounted UILabel, iOS 26.4 | Mounted TextView, Android API 37 at 2.4375× |
| --- | --- | --- |
| Visible overlap or minimum horizontal gap miss with reservation | 0 of 480 | 0 of 480 |
| Visible overlap with the reservation removed | 124 of 480 | 102 of 480 |
| Status size range | 28–88 × 14–22 pt | 66–217 × 32–72 physical px |
| Inline alignment from measured status baseline | 216 same-row cases differed from the native reservation marker by more than one physical pixel. Maximum 1.67 pt. | 200 of 240 same-line cases differed from the native line baseline by more than one physical pixel. Maximum 29 px. |
| Wrapped vertical spacing excluding explicit final blank lines | All 168 below-ink cases missed the target of 6 pt by more than one physical pixel. Measured gap 5–9 pt. | 124 of 144 wrapped cases missed the target of 15 px by more than one pixel. Measured gap 8–23 px. |
| Changed allocated height with a final explicit blank line | 0 | 32 |
| Native reservation more than one status width from the overlay | 148 | 181 |
| Default Natively paragraph accessibility label contains U+FFFC | 480 of 480 | 480 of 480 |

The status uses the physical trailing edge in every fixture. Separation of
the reservation and the status is expected with this overlay. The visible
failures are the measured inline baseline and wrapped vertical spacing. The
owner can decide if that spacing and alignment should be relaxed. The current
Chat contract keeps them independent. The body and its `UILabel` were retained
as UIKit probe widths changed. Dynamic caption, scale and delivery sizes were
sampled, and the proposed Dart composition's retained body and status across
dynamic updates remain unverified.

The earlier stock UIKit label omitted its attachment from the accessible name.
The actual Natively paragraph root obtains the default label from the rich
string and exposed U+FFFC in these fixtures. An explicit clean body label
produced clean Android native node text in all 480 cases. The overlay has a
separate status node. This supplies neither an ordered accessibility-tree pass
for the exact reservation Stack nor spoken VoiceOver/TalkBack evidence. The
separate passive-owner probe above verified its explicit body/footer order at
tree level. Neither probe supplies spoken acceptance for a public API.

### Recommendation and call site

Keep both public designs under review. The exact reservation Stack cannot use
the actual status metrics without additional composition ownership and did
not preserve the required vertical placement with the measured inputs. The
existing Stack, Row, Column and Scaffold layout owners have no supported
mechanism for measuring a sibling and feeding its result into an immutable
`Text.rich` span. A general implementation of passive `WidgetSpan` could
measure and place the status once as a real inline child if logical placement
is acceptable. That is a separate admission and still needs native placement,
retention and spoken semantics. An empty fixed-size rectangle cannot establish
that support.

If the owner accepts a status on its own row, the developer can already use
ordinary composition with the actual measured child and formatted body.

```dart
Column(
  mainAxisSize: .min,
  crossAxisAlignment: .end,

  children: [
    Text.rich(TextSpan(text: message.text)),

    MessageStatus(message: message),
  ],
)
```

This call site always puts status below the body. It preserves the directional
edge and avoids guessing, duplicate status layout or low-level app code. It is
not the current Chat inline behavior. Keep the interim Chat layout while the
owner chooses between preserving exact terminal placement and changing that
contract. Do not bring back the withdrawn `TextWithTrailing` widget under a
different name.

No comparable physical Chat A/B was ready. The iPhone 14 Pro Max was offered
and left unused because no reservation build met the required layout and
one-measurement dependency. ADR-0050's 100,000-row thumb-drag comparison on
that phone remains historical. It measured 2.1 s for 240 `UILabel` frames and
3.8 s for 240 passive `UITextView` frames in that text-heavy list. The passive
native fixture above measures a different workload. Neither establishes
current Chat scrollbar performance. [ADR-0050](../../adr/0050-ios-text-paints-with-uilabel.md)

[Flutter WidgetSpan source](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/widgets/widget_span.dart)
· [UIKit attachment geometry](https://developer.apple.com/documentation/uikit/nstextattachmentlayout)
· [Android ReplacementSpan](https://developer.android.com/reference/android/text/style/ReplacementSpan)

## Owner review and follow-up measurements

The owner withdrew the reservation Stack and chose `Text` as the API location.
Plain `Text` and `Text.rich` are both in scope, including the existing supported
rich spans. The separate `TextWithTrailing` widget remains withdrawn. Current
Chat placement still requires 6 points of horizontal clearance when the
status fits and 6 points of vertical separation when it wraps. One zero-default
gap can express both. The placement calculations remain independent. A second
public value would need a supported use case that requires different gaps.
The API and production implementation remain pending measured acceptance.
Acceptance still covers bidi, text scaling, supported rich spans, the
alphabetic baseline and wrapped spacing to within one physical pixel,
retained body and trailing-child identity, and spoken VoiceOver and TalkBack
behavior.

### Natural alignment on iOS 26.4

A disposable v27 replay used the mounted `NativelyParagraphLabel` as the paint
reference on the released iOS 26.4 simulator. The threshold matrix compared all
192 paragraph configurations and 968 placement decisions at 3×. The only code
change resolved Core Text natural alignment to explicit left or right using
the paragraph's configured base writing direction. Horizontal edges came from
that Core Text frame. The original frame still supplied the vertical mapping
and final-line range, and the mounted reference was identical between runs.

| Paragraph alignment | Overlaps | Minimum gap misses, including overlaps |
| --- | ---: | ---: |
| Natural | 21 | 36 |
| Explicit left | 0 | 0 |
| Explicit right | 9 | 18 |
| Explicit center | 5 | 9 |
| All 968 decisions | 35 | 63 |

All 192 edge pairs and all 968 decisions reproduced the original result.
There were also 150 conservative wraps when the measured paint left enough
room. At 112 pt width with a 16 pt font, the Latin final line under an RTL base
direction painted at x = 3–267 physical pixels with natural alignment. The
prediction was x = 69.56–334.41 px, identical to the explicit-right prediction.
The mounted explicit-left case painted at x = 2–266 px and the mounted
explicit-right case at x = 69–334 px. The largest edge error with explicit
alignment was 1.9993 px. These are independent remaining failures at the
placement threshold.

A zero-height witness constrained to the mounted label's
`lastBaselineAnchor` measured each final alphabetic baseline. Its difference
from the retained prediction was 0.42–0.48 physical pixels and was at most one
physical pixel in all 192 configurations. The natural-alignment change leaves
the horizontal mismatch in place. The results establish the limit of the tested
Core Text mapping to the mounted label. A v27 replay alone cannot establish the
availability of accurate geometry from UIKit. The experiment was isolated
from production code. [UIKit lastBaselineAnchor](https://developer.apple.com/documentation/uikit/uiview/lastbaselineanchor)

### Matched native paint workload on iPhone 14 Pro Max

A disposable release build on iOS 27.2.1 used the same binary for both Chat
variants. A launch argument replaced the passive message-body `UITextView`
with the existing ordinary paragraph host and its `UILabel`. The Dart message
tree, placement query, list, footer, theme, text scale, assets and recycling
categories were shared. The 4,096 archived messages reused Chat fixture
content, including mixed scripts, multiline messages, quotes and outgoing
delivery status. Both runs started with the same 430 × 846 pt history viewport
and identical native allocation frames for the newest body and its footer.
UIKit's shaping, paint and accessibility element types still differ between
the two owners.

The scripted test used two held center drags, an upward fling, and a
bottom-right indicator drag using the same coordinates and velocity. Both
variants used a single probe-only `flashScrollIndicators()` call to keep the
native indicator visible after XCTest's settle wait. Arrival in the archived
rows verified the large seek. Instruments Animation Hitches was recorded
device-wide after direct attachment failed, then filtered by the QA app's
process and the driver's two recorded motion windows. The counts below are
unique late swap IDs. Duration is the sum of the matching Instruments hitch
events. The windows include the pauses between the driver's gestures.

| Paint owner | Scripted gesture | Window | Late frames | Total hitch time | Hitch time per second | Longest hitch |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| Passive `UITextView` | Center drags and fling | 7.12 s | 5 | 45.9 ms | 6.4 ms/s | 12.5 ms |
| `UILabel` | Center drags and fling | 7.07 s | 5 | 58.4 ms | 8.3 ms/s | 25.0 ms |
| Passive `UITextView` | Native thumb seek | 6.50 s | 9 | 341.9 ms | 52.6 ms/s | 66.7 ms |
| `UILabel` | Native thumb seek | 6.41 s | 15 | 196.0 ms | 30.6 ms/s | 25.0 ms |

The passive run had 145.9 ms more hitch time in the thumb window even though
it had fewer late frames. Five of its late frames clustered near the end of
the thumb movement and accounted for 296.1 ms. The same seek coordinates
landed at archive rows 950–960 with `UITextView` and 1435–1447 with `UILabel`.
Ordinary scrolling had the same late-frame count with either owner. The one
pair shows a thumb-drag difference worth checking against a repeat with
matched travel. It leaves both the size of a repeatable difference and its
attribution to the paint owner open. [Apple Animation Hitches](https://developer.apple.com/videos/play/tech-talks/10855/)

### Owner-driven UILabel reference

The owner used center drags, an upward flick and the native scrollbar thumb.
The captured viewport showed rows 1963–1973 fully visible and row 1974
partly clipped below. Direct attachment captured 28 late frames and 362.7 ms
of total hitch time over 21.53 seconds of app activity, or 16.8 ms/s. The
longest hitch was 25.0 ms. The window ran from the first to the last sustained
app updates after the Go signal. This is a standalone human reference. The
owner requested a scripted pair at the same archive location for the
comparison between paint owners.

### Scripted repeat around row 1968

The repeat used the same release executable, seed and initial frames as the
first scripted pair. Both sessions used the same shorter vertical thumb
stroke from (426, 822) to (426, 520) at 550 pt/s. The driver used the same
center flick to reveal the native indicator and the same one-second press
and 0.8-second hold after moving. Center scrolling was outside this repeat's
scope. Both sessions used the same device-wide Animation Hitches settings
and per-app filtering.

| Paint owner | Visible archive rows | Window | Late frames | Total hitch time | Hitch time per second | Longest hitch |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| Passive `UITextView` | 1907–1917 | 6.866 s | 12 | 408.7 ms | 59.5 ms/s | 66.7 ms |
| `UILabel` | 2015–2027 | 6.859 s | 17 | 392.0 ms | 57.2 ms/s | 37.5 ms |

The midpoints were 56 and 53 rows from 1968, respectively. They differed
by 109 rows from one another. The gesture windows were within 8 ms. The
first passive attempt missed the thumb, stayed near the newest rows, and
was excluded. The retry used the same binary and gesture.

The passive view's thumb hitch-time excess fell from 145.9 ms in the first
pair to 16.6 ms in the closer repeat. Its longest single hitch was 66.7 ms
in each pair. The longest label hitch rose from 25.0 to 37.5 ms. Both owners
showed substantial hitch time during this thumb workload. This sample
leaves a passive-view worst-hitch concern and does not establish a
repeatable material regression in total hitch time attributable to the
body paint owner. The two scripted pairs used different thumb strokes, so
the change between pairs includes the workload change and run variation.
The owner-driven reference remains separate.

The QA app and its runner were removed from the phone. Both existing Chat
installations were verified afterward. Only compact measurement exports
were retained. Production Chat layout and the public API were left as
they were before the probes.

### Repeated steady and irregular thumb trials

The iPhone 14 Pro Max ran five valid trials per renderer for each workload
on iOS 27.2.1. One signed release executable supplied both body renderers.
The 4,096 archived messages, Chat fixture messages, theme, text scale, and
gesture coordinates were shared. Each trial cold-launched the app. The
history started at a vertical offset of 229,312.333 pt in a 430 × 846 pt
viewport with a 230,158.469 pt content height. Archive row 4094 started
111.861 pt below the viewport origin, and rows 4086–4096 were prepared.

| Workload | Body renderer | Median total hitch time (range) | Median longest hitch (range) | Median hitch time per second (range) |
| --- | --- | ---: | ---: | ---: |
| Steady thumb | Passive `UITextView` | 471.3 ms (450.4–812.9) | 62.6 ms (62.6–266.7) | 66.6 ms/s (64.5–112.5) |
| Steady thumb | `UILabel` | 408.7 ms (392.0–454.6) | 33.4 ms (25.0–37.5) | 58.8 ms/s (56.5–64.8) |
| Irregular thumb and six-second coast | Passive `UITextView` | 663.1 ms (646.4–734.0) | 87.6 ms (62.6–95.9) | 23.4 ms/s (22.7–26.0) |
| Irregular thumb and six-second coast | `UILabel` | 1,042.2 ms (808.8–1,083.9) | 133.4 ms (125.0–141.7) | 36.7 ms/s (28.9–38.5) |

The centre-scroll control recorded 33.4 ms for passive `UITextView` in
7.07 seconds and 25.0 ms for `UILabel` in 6.84 seconds. Each control's
longest hitch was 8.3 ms, and neither recorded a large tracked relocation.
The two earlier thumb recordings measured passive totals of 341.9 and
408.7 ms, each with a 66.7 ms maximum. The label totals were 196.0 and
392.0 ms, with maxima of 25.0 and 37.5 ms.

The steady trials used one fixed right-edge stroke. Their windows ended
when the gesture driver returned. The irregular tests used three separate
grabs, reversed direction on the second stroke, and released immediately
after the faster third stroke. The timed windows included six seconds
after that release. The trial ledger retains missed thumb grabs, failed
recorder attachments, and unmatched captures. Two irregular pairs used
app-attached recording. Three used the same Animation Hitches template
device-wide after repeated process-lookup failures. Both renderers in each
pair shared the recording scope. Only benchmark app swap IDs were scored.

The variants' final tracked irregular offsets were within 156 pt in every
pair. After the last tracked relocation, the passive runs travelled another
122,850–141,174 pt and settled at archive rows 1–328. The label runs
travelled 92,471–111,909 pt and settled at rows 523–869. The label snapshots
covered 180–194 distinct archive rows, compared with 125–139 in the passive
snapshots. `UILabel` had less hitch time within the driver's irregular
stroke windows. The six seconds after release contributed a median 600.2 ms
for `UILabel` and 83.4 ms for passive `UITextView`. That direction held in
both recorder scopes. The motion divergence and the extra hitch time fell
in the coast, where the two paths prepared different row ranges.

All 264 large tracked relocations completed inside the prepared window
and preserved the offset UIKit requested. The steady tracked relocation
intervals still contained eight hitches in every passive run and fourteen
in every label run. This preserves the observed Phase 15 tracked-offset
invariant alongside the shared thumb-hitch problem. Coarser scroll snapshots
provide limited coverage of transient offset snaps.
[Tracked relocation contract](../../adr/0043-synchronous-lazy-layout-preparation.md#proposed-decision)

Four separate Time Profiler and signpost runs attributed representative
late swaps. The passive steady profile reproduced the 266.7 ms hitch near
release. Its matching app update was 259.7 ms, with 56.3 ms overlapping
native measurement, 162.9 ms overlapping native mutation, and 33.6 ms
overlapping view setup. The render and GPU stages were 12.4 and 4.6 ms.
The irregular label profile recorded a 125.0 ms coast hitch. Its app
update was 125.5 ms, including overlap with 56.4 ms of native measurement,
28.8 ms of native mutation, and 2.8 ms of view setup. Its render and GPU
stages were 12.3 and 4.7 ms. Both samples included Dart AOT stacks. The
profiles identify mixed application work without isolating exclusive Dart
time. Matching a swap associates overlapping intervals, which cannot be
added as a breakdown of hitch duration.
[Apple app-update attribution](https://developer.apple.com/videos/play/tech-talks/10856/)

This workload leaves paint-owner clearance open. The observed costs vary
across tracked and coasting phases and the renderers cover different row
ranges. The placement, rich-text, identity, and spoken accessibility gates
remain part of the reviewed `Text` API decision.

**Chat Thumb Benchmark** remains installed on the iPhone 14 Pro Max along
with both existing Chat apps. The app opens to a renderer selector. A
fresh launch is needed when switching renderers if Back leaves the
conversation body blank. Recording bundles and the test driver were
removed after compact export.
