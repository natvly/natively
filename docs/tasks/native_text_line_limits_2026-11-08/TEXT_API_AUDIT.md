# Text and Text.rich — complete pinned API audit

8 November 2026. Current implementation inventory, not a claim of complete Text
compatibility. This supersedes the Text-related Phase 12 classifications only
where explicitly stated. Historical checks and their hashes remain historical.

Flutter API verified: Text and Text.rich constructors and public fields;
TextStyle and TextSpan constructor fields; relevant InlineSpan, DefaultTextStyle,
TextScaler and RenderParagraph behavior.

Flutter baseline: 3.47.2 / Dart 3.13.2, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`.
Local independent source: `/tmp/natively-review-flutter3472`.

Status vocabulary: **implemented** means admitted experimentally in Natively,
with the bounded mapping below; **deferred** identifies a plausible public
native path and named work, without asserting it is admitted; **not admitted**
identifies a contract that has no approved mapping. A missing Dart field is never
evidence that the platform cannot implement it. Proposed changes are in the
single [approved A/C amendment](TEXT_CONTRACT_DECISION.md), not in this inventory.

## Complete Text / Text.rich inventory

Pinned source: `packages/flutter/lib/src/widgets/text.dart:507–573` and
`576–815`. Both constructors have the same named fields. Plain Text takes a
String and sets textSpan to null; rich takes InlineSpan and sets data to null.

| Parameter / corresponding field | Current classification | Exact current mapping or named remaining work |
| --- | --- | --- |
| positional `data` / `textSpan` | Implemented | String or flattened UTF-16 attributed runs. Retained NativeParagraph allocation root with passive UITextView on iOS, TextView on Android; native paragraph measurement and mounted paint share the resolved configuration. Only TextSpan descendants are admitted. Full content remains accessible. |
| `key` | Implemented | Existing Element/native identity. Plain↔rich and paragraph-option updates retain the same native owner. |
| `style` | Implemented, bounded | Five native visual fields plus inherit/overflow below. DefaultTextStyle merges when local style is absent or inherit:true; TextSpan ancestry also merges native visual fields. No implicit Material/Theme typography. |
| `strutStyle` | Not admitted | Flutter strut can force line boxes independently of glyph ascent/descent. Native min/max line-height and Android LineHeightSpan are alternatives, but forcing strut across fallback fonts/emoji has no accepted mapping. Named work: native typography / strut and height assessment. |
| `textAlign` | Implemented, partial enum | left/right/center/start/end; explicit→DefaultTextStyle→native natural alignment. Directional values resolve against effective direction. Measurement and paint receive the same value. Justify remains deferred to native paragraph alignment, including API24–25 assessment. |
| `textDirection` | Implemented, bounded | Explicit→Directionality→Natively LTR fallback. Both native paragraph measurement and paint receive the resolved base direction. This does not claim identical platform glyph metrics or every bidi fixture. |
| `locale` | Deferred | Named native text-locale work: public Locale value, inherited resolution, UIKit/CoreText language attributes for shaping, Android textLocale(s), native font fallback, cache and accessibility language. accessibilityLanguage alone would not establish shaping. |
| `softWrap` | Implemented | Explicit→DefaultTextStyle→true. False uses native unwrapped width while retaining explicit newlines; parent constraints still bound allocation. Same retained native paragraph on both hosts. |
| `overflow` | Implemented, native paragraph mapping | Explicit→resolved TextStyle.overflow→DefaultTextStyle→clip. Clip, native ellipsis, text-only native fade and visible paint share a retained bounded allocation. See [accepted production contract](TEXT_CONTRACT_DECISION.md#c-accepted-bounded-overflow-production-amendment). |
| deprecated `textScaleFactor` | Implemented | Explicit linear scalar overrides ambient scaling; exclusive with textScaler. Clearing restores inherited MediaQuery scale. |
| `textScaler` | Implemented | Explicit strategy applied to each effective native root/run font size, including nonlinear scaling; never an estimated average. Same resolved sizes enter metrics and paint. Clearing restores ambient linear scale. |
| `maxLines` | Implemented | Positive signed-32-bit integer. Explicit→DefaultTextStyle→unlimited. Clearing restores inheritance; replacing the inherited scope with null clears its cap. The resolved overflow mode controls paint beyond the visible allocation; identity and full accessibility text remain. |
| `semanticsLabel` | Implemented | Whole native control accessibilityLabel/contentDescription; null removal restores full underlying text. Does not replace per-span speech/identity. |
| `semanticsIdentifier` | Deferred | Named native accessibility identity work. UIKit accessibilityIdentifier and Android AccessibilityNodeInfo resource-name/delegate mapping need a reusable namespace/clearing contract; a tag or contentDescription is not an equivalent implementation. |
| `textWidthBasis` | Not admitted pending paragraph-width contract | Flutter parent vs longestLine has explicit intrinsic sizing semantics; neither is established by a native label merely fitting. Native line-used rectangles are available. Named work: native paragraph allocation using those metrics, constrained/unbounded and alignment tests. |
| `textHeightBehavior` | Not admitted pending typography contract | First/last ascent/descent application and leading distribution are not equivalent to removing all native font padding. Named work: same native typography assessment as strutStyle. |
| `selectionColor` | Not admitted | Ordinary Text is nonselectable. Flutter uses this only through an enclosing SelectionArea/SelectionContainer, not by turning each Text into SelectableText. No admitted cross-widget native selection registrar exists. Adding a native tint would silently change the contract. |

Relevant public properties `data` and `textSpan` are nullable, mutually exclusive
as above; every remaining public Text field corresponds to a row above. Flutter's
createElement/build and diagnostic overrides are framework/diagnostic methods,
not an additional native Text rendering API. The existing Widget/Element API is
unchanged. Text.rich does not admit WidgetSpan merely because its argument is
typed InlineSpan.

### Inherited defaults and precedence

Pinned Text.build resolves style by merging DefaultTextStyle when style is null
or inherit:true. MediaQuery.boldText can override weight; line-height, letter-
and word-spacing accessibility overrides apply to styles. TextScaler takes
precedence over deprecated explicit scalar, then ambient MediaQuery.textScaler;
supplying both explicit forms rejects. textAlign is explicit→DefaultTextStyle;
direction is explicit→Directionality; locale is explicit→Localizations.
softWrap is explicit→DefaultTextStyle.softWrap; overflow is explicit→resolved
TextStyle.overflow→DefaultTextStyle.overflow; maxLines is explicit→DefaultTextStyle.
textHeightBehavior can also inherit DefaultTextHeightBehavior. textWidthBasis
inherits DefaultTextStyle. selectionColor matters only with the selection owner.

Pinned DefaultTextStyle constructor fields are key, required style, textAlign,
softWrap=true, overflow=clip, maxLines=null, textWidthBasis=parent,
textHeightBehavior, required child. Its fallback has an empty TextStyle. `merge`
inherits null fields; replacing the scope (rather than merge) can clear an
ancestor maxLines. Key/style/align/wrap/all overflow modes/maxLines/child/fallback/of/maybeOf/merge are implemented. textWidthBasis and textHeightBehavior remain not admitted pending the named typography/allocation contracts.
Existing MediaQuery/Directionality are the appropriate dependency owners;
Theme tokens are explicitly consumed under the accepted Phase15 contract and
must not be silently turned into automatic text inheritance.

Natively currently uses font size14, weight400, normal face, native system family,
native foreground, unlimited word wrapping, nearest MediaQuery scalar and native
label alignment when textAlign is absent. Removal restores these defaults.
These are intentional native defaults, not Flutter Material typography.

Ambient bold-text and accessibility line-height/letter/word-spacing overrides are
**deferred** to the named native accessibility typography work. The current
MediaQuery owner exposes a linear text scale; these additional inherited values
are not silently treated as implemented. Native system fallback typography and
explicit TextScaler behavior are the admitted mappings.

## TextOverflow — independent assessment of every value

Pinned enum: `painting/text_painter.dart:47`; sizing/painting:
`rendering/paragraph.dart:880–1035`. Layout width is finite when softWrap is true
**or overflow is ellipsis**, otherwise unbounded; the parent still constrains
allocation. Overflow is detected independently from the final allocated size.

| Value | Current classification | Native comparison and exact remaining boundary |
| --- | --- | --- |
| clip | Implemented | Same passive native paragraph for plain/rich, wrapped/unwrapped explicit newlines; parent allocation clips independently of native intrinsic measurement. Retained options/clearing, zero size and native measurement/display comparisons pass. |
| ellipsis | Implemented | Finite native paragraph truncation. Null cap derives the first overflowing explicit paragraph from native unwrapped fragments; fitting preceding paragraphs remain. Finite caps hide later explicit paragraphs without inventing an ellipsis. Independent pinned line-count fixtures and native measurement/mounted comparisons cover this mapping. |
| fade | Implemented | Native CAGradientLayer / Canvas DST_IN text-only mask, horizontal trailing edge before vertical overflow; root-font native ellipsis metrics set fade extent. Allocation, full accessibility and ancestor clips remain bounded. |
| visible | Implemented | Retained native text child paints beyond its constrained root. Layout/touch/accessibility allocation does not expand; ancestor clips still apply. No editor, selection or scroll owner is introduced. |

Oracle matrix: plain/rich × wrap true/false × four modes × null/1/2 lines,
mixed Hebrew/Arabic/emoji plus explicit newline; four unbounded cases and
inherited precedence. Two independent tests pass. Example nowrap null:
clip/fade/visible retain two explicit lines (height32 in the fixture font),
ellipsis stops on the first overflow (height16). These are fixture semantics,
not universal native pixel metrics. Initial failed oracle assertions assumed
every fade case overflowed; corrected fixture history is retained in provenance.

Native comparison: 18 UILabel configurations and 12 read-only UITextView
configurations, plus Android wrapping/ellipsis/line-limit combinations. The
public text-container width must be configured after UITextView construction;
construction changes it. Both first candidate and corrected probe are retained.
No production mapping is inferred from the first candidate.

## Associated TextStyle — every pinned constructor field

Pinned source: `painting/text_style.dart:480–515`. Five native visual fields apply
equally to plain/rich, native measurement and mounted rendering. Nullable run
fields inherit from TextSpan ancestors and the resolved root/default style.

| Field(s) | Current classification | Mapping / named work |
| --- | --- | --- |
| color | Implemented | Native text foreground; paint-only; does not invalidate metric cache. |
| fontSize | Implemented | Logical native font size, ambient scalar; per-run size in attributed measurement/display. |
| fontWeight | Implemented | Native face/weight resolver, cached metric identity. |
| fontStyle | Implemented | Native normal/italic face, cached metric identity. |
| fontFamily | Implemented, native resolution | One native family name with platform fallback. No packaged Flutter font resolver. |
| inherit | Implemented | True/default merges the root DefaultTextStyle; false suppresses that merge while preserving TextSpan ancestry. |
| backgroundColor | Deferred | Native attributed background colors exist. Named attributed styling work must establish plain/rich clearing and native paint equivalence. |
| letterSpacing | Deferred | UIKit kern / Android letterSpacing or span metrics; must carry effective units in run measurement and display, not paint only. Named attributed metric styling. |
| wordSpacing | Deferred | Android wordSpacing exists; UIKit paragraph/native typesetting path needs equivalent proof. Named attributed metric styling. |
| textBaseline | Not admitted | Flutter's alphabetic/ideographic paragraph baseline selection is not established by current single native baseline output. Named native typography/baseline work. |
| height | Deferred | Native paragraph line-height controls / Android LineHeightSpan exist, but multiplier, fallback glyph and first/last-line behavior need native typography contract. |
| leadingDistribution | Not admitted | No approved native contract for Flutter even/proportional leading distribution. Same typography work, not arbitrary padding. |
| locale | Deferred | Same public locale/shaping work as Text.locale; span language must survive flattening. |
| foreground, background | Not admitted | Arbitrary Flutter Paint is renderer-owned. Native foreground/background color does not implement shader/filter/blend Paint semantics. |
| shadows | Deferred | Native text shadows exist; rich multi-shadow ordering needs native attributed-paint evidence. |
| fontFeatures | Deferred | CoreText font feature settings / Android fontFeatureSettings; named native font-feature model and cache work. |
| fontVariations | Deferred | CoreText variation axes / Android API26 variation settings; named variable-font contract with API24–25 native fallback assessment. |
| decoration | Deferred | Native underline/strike attributes exist; combined types and clearing require attributed decoration work. |
| decorationColor | Deferred | Native decoration color paths differ across Android runtimes; same decoration work. |
| decorationStyle | Deferred | Flutter solid/double/dotted/dashed/wavy must be assessed independently; native underline is not proof of all values. |
| decorationThickness | Deferred | Native thickness/units and mixed spans need independent measurement/paint tests. Same decoration work. |
| debugLabel | Not admitted | Diagnostic metadata has no native visual semantics; omission is not an OS limitation. |
| fontFamilyFallback | Deferred | Named native asset/font-resolution contract; platform system fallback is not a caller-ordered family list. |
| package | Deferred | Pinned Flutter prefixes family names with packages/<package>/; needs managed font assets/resolver, not a family string rename. |
| overflow | Implemented | All four modes participate in explicit Text→resolved style→scope precedence and retained clearing. |

Relevant TextStyle getters color/font/etc correspond to these fields. merge,
copyWith/equality/hash include the five visual fields plus inherit/overflow;
diagnostics do not expand the supported surface. No Flutter Paint, paragraph-
builder conversion or interpolation contract is implicitly admitted.

## InlineSpan / TextSpan and scaling

InlineSpan.style and TextSpan's text, children, style are implemented for nested
TextSpan only. Native UTF-16 ranges preserve mixed scripts and emoji; color-only
run boundaries coalesce for measurement. Full pinned TextSpan fields:

| Field | Current classification | Reason / named work |
| --- | --- | --- |
| text, children, style | Implemented, bounded | Shared flattened attributed runs and the five style fields above. |
| recognizer | Not admitted | Arbitrary Flutter GestureRecognizer requires a native span interaction contract; no Dart hit-testing replacement is admitted. Native links are a possible different API, not automatic fidelity. |
| mouseCursor, onEnter, onExit | Not admitted | No admitted mobile-native per-range pointer tracking contract. |
| semanticsLabel | Deferred | Native per-range speech attribution needs proof independent of whole-label semantics. Named native attributed accessibility. |
| semanticsIdentifier | Deferred | Native stable per-range accessibility identity is not equivalent to whole-view identity. Same accessibility work. |
| locale | Deferred | Native attributed language/shaping work above. |
| spellOut | Deferred | Native speech attributes exist but inherited per-range behavior/clearing need spoken acceptance. Same accessibility work. |

WidgetSpan is not admitted: existing native attributed text cannot host arbitrary
retained widget trees in glyph runs. Native attachment APIs are a concrete
alternative needing an inline-native-subtree measurement/identity contract.
InlineSpan's renderer paragraph-builder/hit-testing/traversal machinery is not a
source-compatibility promise for the native attributed model.

Pinned TextScaler has abstract const construction, linear(factor), noScaling,
scale(fontSize), deprecated estimated textScaleFactor and clamp(minScaleFactor=0,
maxScaleFactor=infinity). Custom nonlinear strategies are possible. These public
TextScaler members are implemented for Text/Text.rich. Linear clamp retains the
unchanged strategy and returns a linear strategy when bounded. Custom nonlinear
strategies are clamped per font; Text never reads their deprecated estimate.
Invalid bounds/results reject before native publication. Existing ambient
MediaQuery remains linear; this does not extend SelectableText or TextField scaling.

## Existing owners and current acceptance

Existing abstractions inspected:
- Text, TextStyle, FlattenedText/TextSpan; NativeControlRootElement dependencies.
- IntrinsicLeafLayoutNode, MeasurementRequest, TextRunMetrics and MeasurementCache.
- Existing FFI canonical text request and configured ParagraphMeasurementRequest.
- UILabel/NativelyLabel, native attributed resolver and TextKit measurement.
- NativelySelectableTextView and Android TextView/StaticLayout paragraph owner.
- TextWithTrailing and native button/AppBar plain-text projections.
- MediaQuery, Directionality, explicit Theme text tokens and native semantics.

Reason a new abstraction is necessary: maxLines/defaults/scaling extend existing
owners. Section C additionally needs one internal NativeParagraph allocation root
with a passive native text child, because a text viewport alone cannot both bound
accessibility/touch and expose overflow paint or a text-only mask. This is native
leaf composition, not structural layout, a second cache or a second renderer.

Ownership analysis:
- Dart owns immutable text configuration, dependency resolution, parent
  constraints and canonical metric/cache identity.
- Natively owns validation, translation and retained native publication.
- Native platform owns glyph shaping, bidi, line breaking, font fallback,
  intrinsic glyph/line measurement, glyph rendering and accessibility speech.

Platform requirement being satisfied: native controls need identical resolved
text/runs/line options during fitting and display. Why existing ownership is
insufficient: the former ordinary request lacked paragraph direction and
overflow configuration; UILabel could not express unwrapped explicit multiline
content. The approved kind6 record and passive native owner correct those gaps. This is a configuration/mapping gap, not justification for Dart text
measurement, a synchronization service or native scroll/keyboard changes.

The approved A/C surface is implemented, including maxLines inheritance and all
four overflow modes. Independent native and Flutter
tests, retained widget/cache tests and actual Chat narrow-title acceptance are
listed in [README](README.md) and its provenance ledger. The whole Text surface
is **not complete**. Older-runtime execution, spoken accessibility and the deferred/not-admitted audit
rows are not implied by those passes.
