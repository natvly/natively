# Circular progress: complete pre-implementation API audit

**Status: repeated after implementation, 2026-11-03.** A means implemented
experimental admission within ADR-0046, conditional on the report's remaining
acceptance. D means deferred to the named subsystem; N means not admitted.
Every baseline parameter/property below remains classified; no extra constructor
entry was introduced during implementation.

Flutter API verified: `CircularProgressIndicator` unnamed constructor (15 entries),
`.adaptive` (14 entries), inherited ProgressIndicator fields, relevant static
properties, State/type relationships; complete AppBar inventory reused/rechecked
below. The local baseline checkout's HEAD was verified as
`d3b14c876900e553bc736ca19295fc09e3853e8e`.

Flutter baseline: **3.47.2 / Dart 3.13.2**. Source:
[pinned progress_indicator.dart](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/progress_indicator.dart),
read locally at `packages/flutter/lib/src/material/progress_indicator.dart` in
the pinned SDK. Inspected SHA-256:
`3227834938a84fcf50ba2f3989231d18a0fdf65d31775abe3ea98e6cf8f46daf`.
Signatures at source lines865–919, inherited fields64–129, additional
properties927–1054, behavior1092–1203. The pinned source includes `controller`;
an inventory copied from older Flutter documentation would omit it incorrectly.

## Unnamed constructor: every entry and corresponding property

| Entry/type | Classification and exact mapping |
| --- | --- |
| key: Key? | A: ordinary compatible keyed Element/native identity |
| value: double? | A: null indeterminate both platforms; Android finite non-null clamped [0,1], native determinate circular control. iOS finite non-null A as owner-approved native activity fallback, with no visual or inferred accessible percentage. NaN/infinity rejected intentionally |
| backgroundColor: Color? | A Android native trackColor; explicit non-null on iOS A as documented no-op (activity has no track); omitted/cleared native default |
| color: Color? | A: Android indicatorColor / UIKit activity color; omitted/cleared current native defaults |
| valueColor: Animation<Color?>? | N: no approved native mapping of Flutter animation objects; would require Dart animation driving/subscription. Constant explicit colors use color |
| strokeWidth: double? | A Android native trackThickness, positive finite logical units within native supported diameter; valid explicit iOS input A as documented no-op. No forced platform stroke |
| strokeAlign: double? | N: Flutter painter path alignment, including arbitrary doubles, has no approved native control mapping |
| semanticsLabel: String? | A: native label; explicit empty excludes decorative leaf. In passive action composition, contributes to generic status summary. Null retains native accessibility defaults, a stated deviation from Flutter's semantics tree |
| semanticsValue: String? | A: native value/state description; Android determinate default rounded percentage when absent. Explicit empty label excludes leaf/value. No automatic announcement timer |
| strokeCap: StrokeCap? | N: MDC radius setters do not establish Flutter butt/round/square semantics in all modes; UIKit exposes none. Not approximated by radius or custom paint |
| constraints: BoxConstraints? | A: existing Dart ConstrainedBox around native leaf, parent constraints authoritative. Null uses native intrinsic extent, not Flutter's minimum36 |
| trackGap: double? | A Android native indicatorTrackGapSize >=0 finite; valid explicit iOS input A as documented no-op; omitted/cleared themed default. Geometry/pixel rounding is native |
| year2023: bool? (deprecated) | N: switches Flutter Material painter generations, not native framework appearance. Natively keeps current UIKit/MDC Expressive defaults |
| padding: EdgeInsetsGeometry? | A: existing Dart Padding outside constraints, directional resolution retained. Null adds no synthetic Flutter theme padding; native internal insets stay native |
| controller: AnimationController? | N: Flutter cycle/phase ownership and shared controller duration cannot be promised through native spinner internals. No custom ticker/controller bridge |

The public fields retained in Natively have these same names/types and scopes.
Unsupported entries are omitted from the constructor, not silently accepted.
`key` is inherited; composition adds no `size`, `loading`, `platform`, `style`,
`start`, `stop`, `isAnimating` or `decorative` convenience parameter.

## Adaptive constructor: all 14 entries

The constructor itself is N in this slice. Flutter's adaptive path uses Cupertino
partially-revealed progress for non-null value, takes tick color from
backgroundColor, and ignores several material/semantic properties. Substituting
UIActivityIndicatorView would not establish that contract. The unnamed Natively
constructor already chooses native platform controls under an explicit deviation.

| Entry | Classification for `.adaptive` |
| --- | --- |
| key | N for this constructor; existing unnamed keyed mechanism available |
| value | N: Cupertino partial-reveal semantics unavailable from UIKit activity |
| backgroundColor | N: Cupertino tick-color contract differs from admitted unnamed track-color mapping |
| valueColor | N: native animation ownership; not an ignored accepted field |
| strokeWidth | N: no admitted adaptive constructor/no UIKit stroke mapping |
| semanticsLabel | N for this constructor; unnamed native semantic mapping implemented experimentally |
| semanticsValue | N for this constructor; unnamed native semantic mapping implemented experimentally |
| strokeCap | N: no approved full native mapping |
| strokeAlign | N: no native path-alignment mapping |
| constraints | N for this constructor; existing unnamed structural mapping available |
| trackGap | N for this constructor; existing Android-only unnamed mapping available |
| year2023 | N: Flutter painter appearance selector |
| padding | N for this constructor; unnamed structural mapping available |
| controller | N: Flutter animation-phase/cycle contract |

There is **no `color` parameter** in the pinned adaptive constructor. Do not add
one from memory. Rejection of this constructor is not rejection of indeterminate
native loading on iOS16+.

## Other relevant public surface

| Member/relationship | Classification |
| --- | --- |
| inherited value/backgroundColor/color/valueColor/semanticsLabel/semanticsValue | Classified individually above; overriding backgroundColor getter adds no second field/semantics |
| strokeAlignInside=-1, strokeAlignCenter=0, strokeAlignOutside=1 | N: associated strokeAlign API is not admitted; no unused constants advertised |
| defaultAnimationDuration | N: native components own their cycle duration; do not export Flutter's2222/1333-derived period |
| ProgressIndicator abstract superclass | N as a public Natively abstraction in this slice: no second family needs it; private native leaf + ordinary widget composition suffice |
| StatefulWidget subtype / createState() | N as Flutter subtype compatibility; Natively uses a StatelessWidget wrapper/private NativeControl and ordinary Natively lifecycle. No public custom progress State type |
| Diagnostic overrides/toString helpers/runtimeType/hashCode | Existing Natively Widget/Object diagnostics only; no new Flutter Diagnosticable compatibility claim |
| ProgressIndicatorTheme/ThemeData.progressIndicatorTheme | D to a separate native progress-theme subsystem: concrete native color/thickness/resource setters exist, but a complete theme API/inheritance audit is outside this slice. Native system/theme defaults are available now through current native contexts |

No deferred claim is made for UIKit determinate circular rendering or Flutter
controller phase control: neither has an approved native path. UIKit visual determinate rendering remains N; valid numeric input instead has the approved activity fallback, not a promise of later determinate drawing. A separate native progress-theme subsystem is the
only deferred API in this inventory.

The pinned documentation describes a percentage default, but the actual pinned
`_buildSemanticsWrapper` supplies the rounded number as a string (for example
`'25'`), with progressBar role and min/max0/100. The oracle must assert that exact
semantic data, not manufacture a `'25%'` Flutter expectation from the prose.
Natively's Android native range plus human-readable percentage/state description
is a native accessibility mapping, not string-for-string Flutter semantics-tree
compatibility. Actual announcements require native accessibility evidence.

## AppBar: complete 34-entry audit, task delta

The [accepted/repeated avatar inventory](../../reports/appbar-avatar-api-audit-2026-11-03.md)
was read against current AppBar. Its complete Flutter constructor inventory and
relevant preferred-size/type members are reused. This task changes only actions
admission and the set of generically registered passive native leaves; no AppBar
constructor parameter/property or IconButton signature changes.

| Entry | Classification retained or implemented delta |
| --- | --- |
| key | Existing A, keyed identity |
| leading | Existing experimental passive/button subtree hosting; new registered passive progress leaf under same contract |
| automaticallyImplyLeading | Existing A, no new inference |
| title | Existing experimental standard compact passive subtree; progress allowed by registered passive trait. Native medium/large restrictions retained |
| actions | Existing A/experimental buttons; A experimental generic passive status subtree with nonempty semantic overflow summary and no activation |
| automaticallyImplyActions | D drawer/end-drawer inference |
| flexibleSpace | D native flexible/expanded composition |
| bottom | D native accessory/PreferredSizeWidget subsystem |
| elevation | D native appearance; exact Flutter elevation N |
| scrolledUnderElevation | D native scroll-linked appearance; exact Flutter elevation N |
| notificationPredicate | D native header/scroll event subsystem |
| shadowColor | D native appearance; exact Material shadow N |
| surfaceTintColor | N unapproved Material tint contract |
| shape | N arbitrary ShapeBorder/native bar mapping |
| backgroundColor | D native bar appearance |
| foregroundColor | D native bar inheritance |
| iconTheme | D bar icon inheritance |
| actionsIconTheme | D bar action icon inheritance |
| primary | N inner safe-area switch; existing Scaffold/controller owns it |
| centerTitle | D shared placement API |
| excludeHeaderSemantics | D native header accessibility compatibility; passive status does not add this switch |
| titleSpacing | D native margins/placement |
| toolbarOpacity | N Flutter fading ownership |
| bottomOpacity | N no admitted bottom/fading owner |
| toolbarHeight | Existing A Android standard restrictions; UIKit/medium/large rejection retained |
| leadingWidth | D explicit native allocation contract, non-null still rejected |
| toolbarTextStyle | D native typography inheritance |
| titleTextStyle | D native title typography; explicit Text remains existing |
| systemOverlayStyle | D existing window/environment style integration |
| forceMaterialTransparency | N native Material transparency mapping |
| useDefaultSemanticsOrder | D explicit native accessibility order; no custom traversal introduced |
| clipBehavior | N Flutter Material-internal switch; existing native slot containment retained |
| actionsPadding | D native action margins |
| animateColor | N Flutter Material color animation |

`preferredSize`, `preferredHeightFor`, `PreferredSizeWidget` and Flutter's
StatefulWidget subtype remain D/N exactly as the linked accepted audit records.
Existing Natively-only subtitle/search/ios/android/titleSize retain their accepted
contracts. New custom title still cannot coexist with external subtitle. Existing
IconButton constructors, parameters, tooltip, current callbacks and composed
foreground-feedback restrictions are untouched; an explicitly wrapped button
keeps one real native action. Raw passive status never gets its own callback.

## Executed oracle and intentional deviations

The retained [pinned oracle](reference/flutter_progress_oracle_test.dart.txt) passed
2 tests. It verifies finite clamping (2→100, −.5→0), explicit numeric semantic
value, empty-label behavior, retained keyed State across value/mode changes and
disposal, directional Padding outside constraints and parent-bound authority.
[Results](evidence/flutter-oracle.txt) record the fresh run; source/revision/hash
above were rechecked against the pinned checkout. Native geometry is established
separately by independently constructed UIKit/MDC controls, not Flutter painting.

Flutter's progressBar semantic role validates a numeric explicit semanticsValue.
The approved native mapping also accepts meaningful textual values such as
'Step 2'. This is an intentional native accessibility deviation, not a passing
Flutter arbitrary-string oracle. Flutter retains value '25' with an empty label;
Natively's explicit empty label intentionally hides the decorative leaf entirely.

Intentional deviations: native appearance/default size/padding/color/animation;
Android determinate visual quantization; UIKit numeric activity fallback without
inferred percentage; platform styling no-ops; finite-only values; native accessibility tree and empty
label decoration; no Flutter animation controllers/adaptive constructor/abstract
ProgressIndicator type; existing native toolbar allocation/overflow and UIKit menu
snapshot lifetime. Flutter does not establish the new native overflow mapping:
verify it with independent UIKit/MDC controls and actual accessibility/input.

The implementation/report records fresh native, wire, application, VM lifecycle
and TalkBack results separately from reused hosting evidence. Full VoiceOver and
older-runtime acceptance remain open; these classifications do not assert broad
Flutter progress compatibility or Phase 15 completion.

## Approved native options and compatibility correction (3 November 2026)

The two nullable fields androidVariant (flat/wavy) and iosStyle (medium/large) are admitted experimental Natively extensions; opposite-platform choices are intentional no-ops. Neither exists in the pinned Flutter surface. The owner also approved iOS numeric activity fallback and valid Android styling no-ops; these supersede earlier rejection classifications. Complete field/default/update/runtime/error contracts are beside the Dart API and in [the public platform table](../../CIRCULAR_PROGRESS.md). All15 unnamed/14 adaptive entries and additional members above remain classified. AppBar34-entry audit is unchanged. Native visual determinate UIKit progress, linear progress and Flutter controller/painter APIs are still not admitted.
