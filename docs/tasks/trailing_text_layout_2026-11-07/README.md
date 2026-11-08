# Trailing text layout

7 November 2026. **Approved for bounded implementation.** The owner approved
the concrete H/B/T/K contracts, including T’s read-only native text view and the
responsive Chat header. Relocation changes neither approval nor scope.
Implementation and integrated acceptance remain in progress.

This folder owns the reusable framework contract and its evidence. Chat-specific
composition and reference acceptance remain in [the Chat checklist](../chat_example_2026-11-07/REMAINING_WORK.md).
See [approval provenance](../app_bar_supplementary_content_2026-11-07/APPROVALS.md),
[reproduction](REPRODUCTION.md), [historical proposal](CONTRACT_ORIGIN.md) and
[evidence inventory](EVIDENCE_FILES.txt). Historical “proposed” / “before approval”
wording below records the investigated contract; the approval above supersedes its
status, without broadening its boundaries.

**Exact proposed public API:** the Natively extension `TextWithTrailing` in
CONTRACT_ORIGIN.md: required existing `Text text`, required passive
`Widget trailing`, optional nonnegative finite `double gap` default **0** (Chat
explicitly supplies 6), plus key. No Flutter WidgetSpan compatibility claim.
The existing Text API/defaults remain unchanged. The extension initially admits
untruncated plain Text; rich spans/truncation need explicit later native fixtures.

**Ownership and internal contract:** existing intrinsic measurement owns shaping;
Dart owns only constrained allocation/positions. Add optional native final-line
metrics to the existing cached measurement result: paragraph size, first baseline,
last-line occupied interval/top/bottom/baseline and resolved direction. Include the
request's typography, scale, width, alignment, direction and native metric identity
in its existing cache key. Never key by string/length alone. The new layout owner
can use that native occupied interval to place metadata at ambient trailing edge,
or on the next line if it cannot fit. Last-line direction and bubble placement are
separate. A trailing newline is a real empty final line, not the preceding glyph line.

The composed body reuses the existing SelectableText native owner with
enableInteractiveSelection:false: passive, read-only UITextView on iOS and
TextView on Android. It carries the supplied plain Text's data/style/alignment,
direction and semantics label. A private dedicated body widget adds the optional
paragraph query to that existing owner; it does not change SelectableText's public
API or ordinary measurement. No new native view kind, text editor, mutation or
selection event is needed. The body remains that same native type throughout
updates, even when the footer wraps. Ordinary Text remains UILabel on iOS.
This opt-in display mapping is an explicit part of T's requested contract.

The current generic LayoutNode does not expose a baseline, and Flex explicitly
rejects baseline alignment. A generic trailing widget therefore needs a **bounded
internal baseline query**, not a guessed TextStyle ascent: Text returns its retained
native MeasurementResult.baseline, transparent proxies translate it by child offset,
and Row reports the first baseline-bearing child with its actual cross offset.
No-baseline trailing content bottom-aligns to the native final-line box. This query
does not admit CrossAxisAlignment.baseline or the complete Flutter RenderBox API.
This is part of T's requested layout-contract amendment, not already-approved work.

**Exact candidate wire representation for decision:** retain the existing measure
function/16-byte NATM/NATR envelope. Allocate next free measurement version **24**
(current inventory ends at 23), record kind **5**, flags 0. Request: u32 record
length, u16 kind, u16 flags, u32 embedded existing v2 text-record byte length,
the unchanged canonical v2 text-record bytes (without its batch envelope), i32
text alignment (−1 natural, 0 left, 1 right, 2 center), i32 direction (0 RTL, 1 LTR,
matching existing native node encoding).
Response: u32 length, u16 kind, u16 flags, i32 status; success then f64 width,
height, firstBaseline, finalLeft, finalRight, finalTop, finalBottom, finalBaseline,
i32 resolvedDirection (−1/+1), u32 reserved zero. Success length 84, error length
12. All numbers finite, dimensions/intervals valid; UTF-8/span/length validation
continues through the v2 decoder. Optional capability
`natively_{ios,android}_paragraph_metrics_version()` returns 1; absent/0 rejects
only TextWithTrailing before request. Ordinary v1/v2 text remains unchanged.
Recheck the unallocated number before implementation because concurrent work must
not be overwritten. Amend ADR-0012, layout/native-model and FFI specifications
before code, after explicit approval. No additional transport path or renderer.

**Focused findings:** standalone TextKit line fragments exist, but are not a safe
drop-in for current UILabel geometry. At 1.6× Arabic, boundingRect height=30.55
and UILabel fit=30.667, while a bare NSLayoutManager reports 31.8. Mixed text at
120 width similarly reports 61.1 versus 62.35. Copying those metrics silently
would change fitting/baselines. The refined probe's native display-only UITextView
configured with zero container inset/padding reports used heights matching current
UILabel/boundingRect across these 24 cases; its **own** layout manager is the
candidate native metric owner. Bare CoreText also differs in rounding/line breaks
and is not admitted as a replacement. Merely setting usesFontLeading does not
remove the fallback-font difference.

The subsequent paint comparison rejects measurement-only substitution: in 11 of
24 cases the top-aligned label and native text view differ at more than 8/255 in
at least one RGB component. For example 1.6× Arabic differs at 1,752 pixels of a
42,120-pixel canvas. The paired 120-wide/1.6× PNGs in `evidence/native-contracts/ios/paint/` were inspected;
the canvases use the current NativelyLabel top-alignment override, white background
and 3× native rendering. `text-paint.json` retains every result and actual native
text-view line/baseline geometry. Pixel differences are not a claim of broken
UIKit rendering; they reject borrowing one control's metrics for another.

Consequently the revised bounded T proposal uses the existing read-only native
text-view display owner above, and configures its measurement twin identically.
Its own layout manager supplies the geometry of the control that actually paints.
This avoids a new native display type and avoids adjusting metrics in Dart.
Before admission, compare the measurement twin's line fragments/baselines with
the retained display text view after actual allocation, including explicit and
trailing newlines, bidi, emoji and accessibility scale. The earlier candidate that
kept UILabel while borrowing UITextView metrics is withdrawn.

Android TextView.getLayout supplies final line geometry, baseline and direction
directly, including a blank trailing-newline line; use the existing TextView /
StaticLayout measurement policy and font-padding/fallback spacing. Fresh 24-case
native results are evidence of availability, not completed trailing composition.
Acceptance also requires final-line fit/wrap, natural short/quoted widths, both
directions, large/narrow constraints, retained body/footer native IDs and ABI
malformed/old-host tests. No spaces, glyph estimates or always-own-line substitute.

## Evidence ownership and limits

Evidence is under `evidence/native-contracts/`. Original captures, JSON and logs were moved
byte-for-byte. The combined native harness is retained once in
[AppBar probe support](../app_bar_supplementary_content_2026-11-07/probes/shared/); its text/stretch outputs are partitioned into
their respective task folders. Harness bundle identifiers and historical temporary
paths remain unchanged to preserve provenance. They are not framework feature names.
The shared [relocation ledger](../app_bar_supplementary_content_2026-11-07/RELOCATION.json) maps
every old path to its current location and records the unchanged SHA-256.

## Existing abstractions and ownership

Existing abstractions inspected:
- Text/SelectableText, MeasurementResult and the intrinsic measurement LRU.
- Existing canonical v2 text records and configured measurement envelopes.
- Native UITextView/TextKit and Android TextView/StaticLayout.
- LayoutNode, transparent proxies and Row baseline information.

Reason a new abstraction is necessary:
- A dedicated composition widget is needed because TextSpan cannot hold an
  arbitrary passive native accessory. Its private layout slice consumes native
  final-line geometry rather than estimating glyph widths. Existing native text
  display, measurement and transport owners are reused.

Ownership analysis:
- Dart owns structural constraints and body/accessory positions.
- Natively owns cached native metrics, retained identities and native adaptation.
- UIKit/Android own text shaping, line breaking, baselines and painting.

Platform requirement being satisfied: metadata must fit the actual painted final
line. Existing size/baseline-only results cannot express that occupied interval;
the approved bounded measurement record supplies it.

Flutter API verified: TextWithTrailing is a Natively extension, not WidgetSpan.
The existing Text audit remains applicable; ordinary Text semantics are unchanged.
Flutter baseline: 3.47.2, pinned commit
`d3b14c876900e553bc736ca19295fc09e3853e8e`.
Intentional deviations: initially plain untruncated text and passive trailing
content only; no complete WidgetSpan or CrossAxisAlignment.baseline admission.
