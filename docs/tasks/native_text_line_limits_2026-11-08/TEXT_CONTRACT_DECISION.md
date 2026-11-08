# ADR-0012 amendment: native paragraph configuration and overflow

8 November 2026. **Sections A and C approved for implementation; Section B’s
bounded independent comparisons are complete.** The owner explicitly approved
Section C’s native paragraph allocation/paint boundary and capability version2.
This preserves the earlier keyboard, navigation and Chat approvals. The staged
decisions below retain their chronology; Section C supersedes A’s initial
clip-only, whole-control mapping. Approval and actual acceptance remain distinct.

The [complete pinned API inventory](TEXT_API_AUDIT.md) distinguishes implemented,
deferred and not-admitted fields. No omitted TextStyle or InlineSpan field is
implicitly admitted by this proposal.

## A. Concrete implementation decision: resolved, clipped native paragraphs

Admit nullable `Text.softWrap`, `Text.overflow`, `Text.textScaleFactor` and
`Text.textScaler` on both constructors; `TextStyle.inherit` and
`TextStyle.overflow`; and the bounded DefaultTextStyle scope below. Introduce the
pinned TextOverflow enum with all four values, but initially admit only clip.
Requests for the other values reject clearly as outside the admitted contract;
they never silently become clip. This rejection is independent of OS version.
Section B describes the remaining work needed to admit those values.

Implemented Section A application code (experimental):

```dart
DefaultTextStyle(
  style: const TextStyle(fontSize: 16),
  softWrap: true,
  overflow: TextOverflow.clip,
  maxLines: 2,

  child: Text.rich(
    const TextSpan(
      text: 'Garden ',
      children: [
        TextSpan(
          text: 'שלום 👩🏽‍🌾',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ],
    ),
    softWrap: false,
    textScaler: TextScaler.linear(1.6),
  ),
)
```

### Defaults, inheritance and clearing

- Resolve root style against DefaultTextStyle when style is null or inherit:true;
  false suppresses that merge, not TextSpan ancestry. A missing scope retains
  current Natively defaults: size14, weight400, normal/system face and native
  foreground. No automatic Theme-token or Material typography is introduced.
- Resolve alignment explicit→scope→native default; direction
  explicit→Directionality→current LTR fallback. Carry effective direction and
  alignment to measurement as well as publication. Preserve existing admitted
  left/right/center/start/end. Justify remains separately deferred.
- Resolve softWrap explicit→scope→true; overflow
  explicit→resolved TextStyle.overflow→scope→clip; maxLines
  explicit→scope→unlimited. Positive signed-32-bit validation remains. Removing a
  local maxLines inherits again; replacing a DefaultTextStyle scope with null
  maxLines clears that scope's cap. Do not give null a second sentinel meaning.
- Resolve scaler explicit TextScaler, otherwise explicit deprecated scalar,
  otherwise nearest existing MediaQuery linear scale. Both explicit forms reject
  together. Add the pinned TextScaler constructor/linear/noScaling/scale/clamp
  and deprecated estimated-factor surface; apply scale to each effective font
  size, including rich spans, rather than reducing nonlinear strategies to one
  estimated scalar. Native keys contain resulting font/run sizes. Reject
  nonfinite/negative resolved sizes before publication; zero is intentionally
  empty paint/metrics, not a fallback font size.
- Clearing any override recomputes the inherited/default configuration on the
  retained Element and native control. Color-only changes remain paint-only.
- DefaultTextStyle initially admits key, required style/child, textAlign,
  softWrap=true, overflow=clip, maxLines=null and merge for these fields. Its
  pinned textWidthBasis/textHeightBehavior fields remain explicitly not admitted;
  do not expose ignored parameters. The complete constructor audit stays linked.
- Locale/shaping language, strut, line-height behavior, selection registration,
  semanticsIdentifier and the remaining associated style/span fields retain the
  precise classifications in the inventory. Full whole-control semanticsLabel
  and native text accessibility remain unchanged.

### Existing owners and exact internal change

Dart owns resolution, constraints and metric identity; native owns shaping,
bidi, line fragments and glyph painting. Extend the existing IntrinsicLeafLayoutNode,
MeasurementRequest/cache and configured paragraph path, not a second service.

Ordinary Text uses the existing passive read-only UITextView owner on iOS and
TextView on Android from initial mount for **all** plain/rich configurations.
This replaces ordinary iOS UILabel mapping; it must not switch native type when
softWrap/maxLines/style changes. It is the additional mapping decision sought
here. Existing native selection remains disabled; no editor/focus behavior is
introduced. Plain↔rich and every compatible update retain native identity.
Changing the framework mapping itself during hot reload can require a one-time
native leaf replacement; do not describe that upgrade as retained-label evidence.

UITextView uses its native text container with zero inset/fragment padding and
explicit line cap; noWrap uses an unbounded container width while retaining
explicit newlines and clipping to the parent allocation. Configure the container
after UITextView construction (the independent probe demonstrates why).
Android uses TextView/StaticLayout with matching noWrap, maxLines and paragraph
direction. No view scrolls, accepts focus, or becomes selectable. Native metrics
may differ from the former UILabel mapping; this must be checked against ordinary
AppBars/buttons and actual Chat before acceptance, not hidden by fixed heights.

Keep the existing canonical v2 text record for content/font/runs. Add one typed
paragraph-options record to the existing measurement family: request kind6 in
NATM/NATR v25, the same 16-byte envelope and length-delimited records. Body is
the canonical v2 text record followed by int32 alignment (-1/native,0/left,
1/right,2/center), int32 direction (0/RTL,1/LTR), uint32 softWrap (0/1), uint32
overflow (0/clip at this admission). Response is the existing 28-byte size/baseline
record inside the typed response envelope. Add capability
`text_paragraph_options_version=1`; no change to old v1/v2 or v24 kind5 records,
mutation ABI, transport selection or TextWithTrailing's existing contract.
Unknown modes/invalid fields reject atomically. The matching native properties
use these same values and nullable clearing. Request/cache identity includes the
resolved paragraph options plus canonical text identity; colors stay excluded.

All supported iOS16+ and Android24+ runtimes have these public native paragraph
APIs. No newer-runtime-only no-op or animation fallback is proposed. Actual
older-runtime execution remains unavailable until a suitable target is approved.

Single-line plain Text projections into native buttons/AppBar titles retain their
existing native owner, accept only configurations they can represent, and reject
unadmitted multi-line/paragraph options before mutation. A composed AppBar.title
subtree uses ordinary Text normally. TextWithTrailing remains untruncated/plain;
this decision must not silently broaden that separate approved composition.

## B. Remaining overflow boundary: bounded native paint assessment

This section requests **focused probes only**, not production paint architecture
or a promise that A completes TextOverflow. Existing public native truncation and
viewport controls have demonstrated differences from the pinned baseline:

| Mode | Exact outstanding requirement and narrow native alternative |
| --- | --- |
| ellipsis | Preserve native glyph clusters and full accessibility text. The additional pinned oracle establishes that a null cap stops at the first overflowing explicit paragraph, after any fitting explicit lines; it is not universally a one-line cap. A hidden later newline paragraph does not itself require an ellipsis. Native finite-cap TextKit and StaticLayout remain viable; unlimited native truncation alone does not establish the null-cap rule. Do not truncate strings in Dart. |
| fade | A text-only native opacity mask must preserve glyph colors, allocation and ancestor clipping. Compare CoreAnimation/native layer gradient masks and Android saveLayer/DST_IN around native text paint, with extent derived from native ellipsis glyph metrics and correct RTL/vertical edge. Existing decoration backgrounds and scroll fading edges do not satisfy this. |
| visible | Native glyphs must paint outside the constrained allocation without expanding layout, hit area or accessibility bounds, still respecting ancestor clips. UILabel clips its own draw even with clipsToBounds=false; UITextView is a viewport. Establish whether a native overflow paint child/layer managed solely inside the leaf can reuse the same native paragraph without a second shaping path. This is a new leaf-paint responsibility and is not approved production architecture. |

A successful probe must identify the smallest exact production amendment before
implementation; a failed probe records the remaining limitation and concrete
alternative. This is not authority to introduce a custom Dart renderer, a second
text-measurement algorithm, arbitrary geometry, per-frame synchronization,
selection emulation, a new dependency or a separate development rendering path.
Stop each probe once its implementation-relevant question is answered. Preserve
the already recorded negative candidates and checksums.

## C. Accepted bounded overflow production amendment

The owner approved this exact boundary, including capability version2. It is
implemented through the retained native paragraph owner. Independent oracle,
native and mounted-application evidence is recorded in README and the provenance
ledger. No failed mode silently becomes clip.

### Observations and bounded interpretation

- The pinned Flutter explicit-newline oracle passes 18 cases. `One\nTwo` with
  maxLines:1 hides Two without an ellipsis; with no cap both fitting lines remain.
  With no cap, a fitting first explicit paragraph remains before the first
  overflowing paragraph is truncated. This corrects the earlier overly broad
  statement that null always means one line. The old observations/logs remain.
- Eight independent CoreText comparisons establish attributed glyph truncation,
  not paragraph fidelity. Nine TextKit cases establish finite-cap explicit-line
  behavior. Android's independent StaticLayout matrix covers 24 plain/rich,
  LTR/RTL and cap combinations. No second CoreText renderer is necessary.
- On-screen UIKit comparisons demonstrate native horizontal LTR/RTL and vertical
  masks, finite-cap ellipsis, and glyphs outside a constrained allocation. Android
  native-Skia comparisons demonstrate mask/overflow feasibility. The native text
  children keep full content; the allocation remains the sole accessibility and
  hit-test region. These are independent probes, not actual Natively overflow
  acceptance. Earlier blank offscreen UIKit snapshots establish no paint result.

### Exact public behavior

No additional public constructor, enum, widget or property. Admit the three
remaining values of the existing `TextOverflow` on Text/Text.rich, TextStyle and
DefaultTextStyle. Keep Section A precedence, null clearing, style/run resolution,
scaling and constraints unchanged. Default remains clip on every runtime.

```dart
Text.rich(
  const TextSpan(
    text: 'Garden ',
    children: [
      TextSpan(text: 'שלום 👩🏽‍🌾', style: TextStyle(fontWeight: FontWeight.bold)),
    ],
  ),
  maxLines: 2,
  overflow: TextOverflow.ellipsis,
)
```

- **ellipsis:** finite layout width even when softWrap:false. Finite positive
  maxLines caps native paragraph lines and uses native tail truncation only when
  that visible line itself overflows. Null retains fitting explicit paragraphs
  and ends at the first overflowing one, as established by the oracle. Derive
  that effective native cap from native unwrapped explicit-line fragments, then
  use the same configured native paragraph for measurement and display. Never
  trim UTF-16 strings, insert tokens into the accessible text, or shape in Dart.
- **fade:** retain the native untruncated paragraph and bounded allocation.
  Overflowing paint clips to that allocation and receives a text-only native
  opacity mask. Prefer horizontal overflow when both axes overflow, at the
  effective direction's trailing edge; otherwise fade at the bottom. The fade
  extent derives from the configured native ellipsis glyph width, or half its
  native height for the vertical edge. Clamp the fade region to the allocation.
  No scroll fading edges, marquee, background gradient or animation.
- **visible:** paint the native paragraph beyond its allocation while preserving
  that allocation for layout, hit testing and accessibility. Respect ancestor
  clips, including native scroll viewports; this does not promise paint through
  a clipping ancestor. Finite maxLines still limits native lines. Unwrapped width
  and explicit newlines remain native metrics, never a screen-size fallback.

Native fonts, shaping and line metrics intentionally differ from Flutter's
renderer. Ellipsis token/placement follows the native paragraph system. No
identical-glyph-pixel claim. All mappings use public APIs available on supported
iOS16+ and Android24+; there is no runtime-specific dropped mode or no-op.
Older-runtime execution and spoken accessibility still need available targets.

### Exact owners and internal representation requested

Existing abstractions inspected: Text/ResolvedText, NativeParagraphLayoutNode,
configured kind6 request/cache, UITextView/TextKit, NativelySelectableTextView,
native attributed resolvers, native leaf factory/validation and AppBar passive
subtree admission. SelectableText and editable controls retain their own owners.

Reason a new abstraction is necessary: a UITextView/TextView's allocated viewport
cannot simultaneously remain bounded for layout/hit testing and expose the
unbounded native paint required by visible. A general structural layout wrapper
or decoration background cannot provide a text-only mask. The probe's allocation
and paint child are the minimum native-leaf responsibility, not a new Dart
layout system or service.

Propose one internal passive native leaf type, `NativeParagraph`, for ordinary
Text/Text.rich in **all** modes from mount. Its retained allocation root owns the
native text child and optional native mask. UIKit: noninteractive UIView root
plus passive UITextView/TextKit child and CAGradientLayer. Android: noninteractive
native ViewGroup leaf plus TextView/StaticLayout child and text-only native
saveLayer/DST_IN masking. The native child frame follows native paragraph metrics;
Dart supplies only the constrained root frame and resolved configuration. This
is a leaf, not native Row/Column/Flex layout. Do not expose the child as a Dart
node or a second accessibility control. Root contentDescription/accessibilityLabel
keeps full content or explicit semanticsLabel; child interaction/AX stays disabled.

Keep one Element/NativeNodeId/root/child across plain↔rich, all overflow modes,
updates and clearing. A framework upgrade from Section A's UITextView mapping
can require a one-time native replacement; that is not compatible-update proof.
Do not change SelectableText, TextField, TextWithTrailing or native single-line
button/plain-AppBar-title projections. Composed titles may contain the passive
paragraph leaf under the existing composition admission. Existing AppBar/host
validation must recognize that passive leaf without admitting interactive content.

Reuse NATM/NATR v25 kind6 and its existing overflow field with pinned values
clip0/fade1/ellipsis2/visible3. Raise the existing
`text_paragraph_options_version` capability from 1 to 2; requests for nonclip
require version2, while clip remains compatible with version1. No new opcode,
transport, asynchronous work, lifecycle queue or wire envelope. Mutation
validation admits the new leaf and enum values atomically. Cache identity keeps
resolved overflow/options and native sizes; color-only changes remain paint-only.

Ownership analysis:
- Dart owns immutable configuration, inheritance, constraints and cache identity.
- Natively owns the one native leaf allocation/paint relationship, validation and
  publication through the existing pipeline.
- UIKit/Android own native paragraph shaping, glyph paint, masks and accessibility.

Platform requirement being satisfied: bounded native hit/accessibility allocation
with independently overflowing or masked native glyph paint.
Why existing ownership is insufficient: the current whole-control viewport owns
both allocation and clipping, so disabling ancestor clipping alone cannot work.
No active interaction or scrolling ownership changes are requested.

### Acceptance before admission

Add failing-before regressions for all four modes and retained mode/style/scope
clearing, native root and paint-child identity, full accessibility text and
bounded hit regions. Reuse pinned semantic fixtures, adding first-overflow
explicit-paragraph/null-cap and finite-height cases. Compare independent native
measurement and mounted paint for plain/rich, caps null/1/2, wrap true/false,
newlines, mixed scripts/emoji, RTL, larger/nonlinear text, zero/unbounded/tight
constraints and ancestor clipping. Check token-edge style/metrics separately.

Run wire capability/malformed/unknown-mode atomicity tests, layout/cache tests
and both native integrations. Inspect actual Natively rendered modes on both
approved devices, ordinary body/composed title/button projections and Chat's
280-unit native bar. Preserve keyboard/composer/reader behavior; reuse unchanged
motion evidence explicitly. Passing independent probe pictures alone cannot
admit these modes or mark Text complete. All other audit rows remain explicit.

## Acceptance required after any implementation

Pinned Flutter3.47.2 oracle versus independent native behavior remain separate.
Run plain/rich, maxLines null/1/2, explicit newlines, soft wrapping, bounded and
unbounded width/height, mixed scripts/emoji, LTR/RTL and larger text; inherited
precedence, explicit clearing, nonlinear per-run scaling, color-only cache reuse,
metric invalidation, Element/native identity and full accessibility content.
Run wire malformed/unknown/capability tests plus native display-versus-measurement
checks. Inspect actual rendered output on both approved targets, body/composed
AppBar/button projections and the 280-unit native Chat bar. Retain all composer,
keyboard/viewport/reader tests. Spoken accessibility and unavailable older
runtimes remain explicitly unverified. No global Text-complete claim is allowed
while the audit contains deferred fields or unverified modes.

Primary APIs inspected: pinned Flutter text.dart/text_painter.dart/paragraph.dart;
[NSTextContainer](https://developer.apple.com/documentation/uikit/nstextcontainer),
[lineBreakMode](https://developer.apple.com/documentation/uikit/nstextcontainer/linebreakmode),
[Android TextView](https://developer.android.com/reference/android/widget/TextView#setHorizontallyScrolling(boolean)).
The independent oracle/native sources, failed candidates and final results are
retained in [framework provenance](evidence/PROVENANCE.json).
