# ADR-0050: iOS `Text` paints with UILabel

- **Status:** Accepted — owner approved in conversation on 2026-11-09
  ("Yes, UILabel + ADR") after on-device measurements.
- **Date:** 2026-11-09
- **Amends:** the iOS mapping in
  [TEXT_CONTRACT_DECISION.md](../tasks/native_text_line_limits_2026-11-08/TEXT_CONTRACT_DECISION.md)
  Section A ("Ordinary Text uses the existing passive read-only UITextView
  owner on iOS ... for **all** plain/rich configurations").
- **Preserves:** ADR-0001 (Dart layout), ADR-0003 (single mutation pipeline),
  the `NativeParagraph` view type, its properties, the kind6 paragraph-options
  measurement record (NATM/NATR v25) and capability, retained native identity,
  and every admitted Text parameter. Android is unchanged (TextView).

## Context

The Text line-limit work made every iOS `Text` a `NativelyParagraph` whose
glyphs were painted by a passive, read-only `UITextView`, and measured kind6
paragraphs with the same TextKit configuration.

On the owner's iPhone 14 Pro Max (120 Hz), dragging the scrollbar thumb of a
100 000-row list dropped to roughly half the frame rate. Measured with an
in-app frame probe over 240 frames (ideal 2.0 s):

| Same text-heavy row list | 240 frames |
| --- | --- |
| Nov 7 build, Text as UILabel | 2.1 s (≈120 fps) |
| UITextView Text, after removing redundant layout passes | 3.8 s (≈63 fps) |

Time Profiler traces on the device showed the main thread spent in TextKit:
every `UITextView` setter (text, font, colour, alignment) re-runs line layout,
setting its content offset recomputes the visible range with a full layout,
and each text view carries scroll-view, tiled-layer and accessibility
machinery. UIKit's own lists and cells paint static text with `UILabel`.

Natively does not own text layout. The question is only which UIKit view
paints static, non-selectable glyphs. The reason for choosing UITextView
(one native owner whose TextKit container supports wrapping, a line cap and
truncation without switching native type) is equally met by UILabel for every
admitted mode.

## Decision

On iOS, `NativelyParagraph` paints with one retained, top-aligned
`NativelyParagraphLabel` (a `UILabel`). The label is not an accessibility
element and receives no touches; the paragraph root keeps its role, allocation
and full accessibility text. Native type never changes when options change.

One shared `NativelyParagraph.configure(label, ...)` serves both detached kind6
measurement (a reused measurement label) and mounted paint, so measurement and
paint use the same text engine and configuration:

- The paragraph style carries alignment, the Dart base direction and word
  wrapping; ellipsis uses tail truncation. The label's own `lineBreakMode` is
  set to match, because UILabel applies it to the last line.
- `maxLines` maps to `numberOfLines`. A wrapped, clipped Text capped at one
  line lays out unlimited and clips to its first wrapped line, because a
  one-line UILabel never wraps.
- noWrap lays out at the widest explicit line, so only explicit newlines
  break; the allocation clips. An ellipsis without a cap stops at the first
  explicit line that overflows (the pinned-baseline rule, unchanged).
- Width and height are the label's `textRect`. The baseline is the first
  line's ascent (CoreText for mixed fonts). Empty text occupies one line.
- Fade keeps its gradient mask on the paint child; visible keeps the paint
  child unclipped by the paragraph.

`SelectableText`, `TextWithTrailing` (kind5) and editable text are unchanged:
they still use UITextView where selection or line-fragment geometry is
required.

## Consequences

- iOS Text returns to UILabel's cost profile while keeping every admitted
  option. Line metrics follow UILabel: a wrapped line's width excludes its
  trailing whitespace (TextKit's used rect included it), which changes some
  widths by a space.
- Tests compare paragraph metrics with an independent label or TextKit
  oracle measuring the drawn lines.
- `docs/SUPPORTED_SURFACE.md` records the UILabel paint child.

## Proposed amendment under reconsideration — Text with a trailing child

The coordinating reviewer initially approved the composition-only exception.
The owner paused implementation on 18 November 2026 pending comparison with an
empty inline reservation and an overlay. The following is the paused design.
Plain `Text` may supply one passive trailing
child and independent nonnegative inline and wrapped spacing. An eligible
composition keeps `NativelyParagraph` as the retained allocation and static
accessibility root. Its private paint child is the existing noninteractive
`NativelyPassiveTextView`, with matching v24 TextKit final-line measurement.
Width and placement updates retain that paint child. Adding or removing the
slot, or changing resolved eligibility, can replace the private paint child
while preserving the allocation, full body label and any surviving footer.

The Dart structural layout chooses the position from occupied native line
geometry and owns both child allocations. It lays out the full painted body
height before constraining the composition. The native group exposes the body
before the footer while keeping the passive paint child out of accessibility.
Ordinary text without a child still paints with the retained label. Ineligible
options and older matched hosts retain ordinary paint and use wrapped placement.
Android reuses its native `TextView` paint owner.

The paused design would extend the existing ordinary text options export with
additive capability 3 for the paint-owner and ordered-group properties. v25 keeps its ordinary
measurement meaning and v24 keeps its existing configured line geometry; no
new measurement packet is introduced. New native properties are scoped to
`NativeParagraph` paint mode and the containing `UIView`'s child accessibility
order. Existing native structural layout and accessibility roles stay in use.

[Native ownership evidence and API](../tasks/chat_example_2026-11-07/INLINE_WIDGET_COMPOSITION_PROPOSAL.md#composition-only-passive-text-view-candidate)
