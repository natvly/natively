# AppBar avatar slice: API-fidelity audit

Status: scoped ADR-0045 approval recorded 2026-11-03; repeated after implementation.
New composition is **experimental**, with execution evidence and limits in the
[task report](../tasks/app_bar_avatar_2026-11-03/README.md). No public avatar widget.

Flutter API verified: complete `AppBar` constructor/stored properties,
`preferredSize`, `preferredHeightFor`; `IconButton`, `.filled`, `.filledTonal`,
`.outlined`, their stored properties and `styleFrom`. Source inspected directly
with `git show` from the locally available pinned Flutter commit, without changing
the installed checkout.

Flutter baseline: **3.47.2 / Dart 3.13.2**, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`.

Sources: pinned [AppBar](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/app_bar.dart),
[IconButton](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/icon_button.dart),
current `packages/natively_widgets/lib/src/app_bar.dart` and `icon_button.dart`,
[prior complete inventory](../tasks/stage_2_native_app_bar_api_preimplementation.md#2-pinned-flutter-contract-and-complete-inventory),
and accepted amendments in ADRs 0037/0038/0041/0042/0044. Historical restrictions
in the earlier audit are superseded only where an accepted amendment says so.

Classification: **A** = admitted now on the existing path; **E** = admitted now
as the restricted experimental ADR-0045 client, verified on iOS 26.4/27.0 and
Android API 36 as detailed in the report; **D** = deferred to the named subsystem;
**N** = not admitted. Older-runtime execution remains deferred verification,
not an assertion of platform impossibility. These are API classifications, not
unqualified Flutter-conformance claims.

## AppBar: all 34 constructor entries and corresponding properties

| Entry | Classification and exact scope |
| --- | --- |
| key | A: existing keyed Element/native identity |
| leading | A: existing projected native buttons; E: passive subtree or composed IconButton content via reusable root |
| automaticallyImplyLeading (true) | A: existing native back/up precedence; no drawer inference is added |
| title | A: existing mounted plain Text/component projection; E: passive standard compact subtree replacing native title/subtitle |
| actions | A: existing native button items; E: composed IconButton with one named primary action and native semantic overflow |
| automaticallyImplyActions (true) | D: drawer/end-drawer action inference subsystem |
| flexibleSpace | D: separately specified native flexible/expanded composition subsystem; existing plain native large title is not this API |
| bottom | D: bottom/accessory slot and PreferredSizeWidget admission |
| elevation | D: native bar appearance; exact Flutter Material elevation N |
| scrolledUnderElevation | D: native scroll-linked appearance; exact Material elevation N |
| notificationPredicate (defaultScrollNotificationPredicate) | D: native scroll/header event integration; no new scroll-notification pipeline here |
| shadowColor | D: native bar appearance; exact Material shadow N |
| surfaceTintColor | N: no approved shared Material surface-tint mapping |
| shape | N: arbitrary ShapeBorder has no approved native bar mapping |
| backgroundColor | D: shared native bar appearance API; not introduced by child composition |
| foregroundColor | D: scoped native bar appearance/inheritance API |
| iconTheme | D: bar icon theme/inheritance subsystem |
| actionsIconTheme | D: bar action icon theme/inheritance subsystem |
| primary (true) | N as an inner native-bar safe-area switch; existing Scaffold/native controller owns safe area |
| centerTitle | D: shared platform-placement API; existing explicit Android style and experimental custom-child gravity do not add this shared parameter |
| excludeHeaderSemantics (false) | D: native header accessibility compatibility subsystem; native descendants' accessibility is retained |
| titleSpacing | D: public native title-margin/placement mapping |
| toolbarOpacity (1.0) | N: no approved Flutter toolbar fading owner |
| bottomOpacity (1.0) | N: no admitted bottom/fading mapping |
| toolbarHeight | A: existing Android standard explicit/intrinsic contract; rejected on UIKit managed chrome and medium/large. Composed title does not change it |
| leadingWidth | D: explicit native leading-size contract; existing declared property still rejects non-null, not silently ignored |
| toolbarTextStyle | D: native toolbar typography/inheritance API |
| titleTextStyle | D: native title typography API; explicit child Text styles remain available |
| systemOverlayStyle | D: existing window/environment owner's public style integration |
| forceMaterialTransparency (false) | N: no approved equivalent native Material transparency contract |
| useDefaultSemanticsOrder (true) | D: explicit native accessibility-order mapping; no custom traversal order added |
| clipBehavior | N as a Flutter Material-internal switch; host allocation clipping is a separate containment contract |
| actionsPadding | D: public native action-margin/spacing mapping |
| animateColor (false) | N: no approved Flutter Material color-animation contract |

Additional relevant public members: `preferredSize`, static `preferredHeightFor`,
`PreferredSizeWidget` implementation and Flutter AppBar `StatefulWidget` subtype
compatibility remain D to the preferred-size/API compatibility subsystem.
Natively's native-control implementation does not claim those protocols.
Existing `createElement` follows Natively's own Element contract; this task adds
no Flutter public State type or lifecycle override.

Natively-only existing fields: `subtitle`, `search`, `ios`, `android`, `titleSize`
retain their accepted contracts. E changes only title/subtitle coexistence:
custom title + external subtitle is rejected; compose status inside custom title.
`AndroidAppBarStyle`'s three fields and `IOSAppBarStyle`/`IOSBarActionGroup` retain
their current surface; custom standard title uses native custom-child compact
gravity and rejects medium/large. No expandedTitle or avatar-specific field.

## IconButton: all 26 entries, for each of four constructors

The four pinned constructors have the same entries. Natively's existing `ios`
extension is additional and unchanged. Existing projected controls retain all
currently admitted behavior; the E column concerns only newly composed content.

| Entry | Existing classification; experimental composed-content behavior |
| --- | --- |
| key | A; E uses normal keyed lifecycle |
| iconSize | A for glyphs; E documented no effect on image/initials content, as it does not contain Icon. D for nested Icon size/tint inheritance to the icon-inheritance subsystem; reject that composed mode pending its mapping, rather than ignore the request |
| visualDensity | A; E retains existing whole-button sizing resolver/native minima |
| padding | A; E native content insets plus Dart child constraints |
| alignment | A; E existing native content alignment inside the control |
| splashRadius | N: Flutter ink radius has no approved native mapping |
| color | A for projected icon; N for explicit tint of new arbitrary composed content without a supported projection; style descendants explicitly |
| focusColor | A on existing native-control background/effect path; E only where existing native background mapping applies |
| hoverColor | A on existing native-control background/effect path; E only where existing native background mapping applies |
| highlightColor | A on existing native-control background/effect path; E only where existing native background mapping applies; no content fade synthesized |
| splashColor | N: Flutter ink painting has no approved native mapping |
| disabledColor | A for projected icon; N for implicit tint/recoloring of arbitrary composed descendants |
| required nullable onPressed | A; E one current native callback; null disables visible and overflow representations |
| onHover | A per existing hosted configuration; E observes visible native control only, not a simulated overflow hover |
| onLongPress | A per existing hosted configuration; N for new composed actions in this slice because native overflow has only a primary-action representation |
| mouseCursor | N: no approved Flutter cursor mapping |
| focusNode | A per existing native focus path; E addresses visible native control, no guarantee that a toolbar control can gain focus while overflowed |
| autofocus (false) | A per existing native focus path; E same visibility limitation |
| tooltip | A native help/accessibility; E requires nonempty value as overflow/accessibility name, not a new semanticLabel parameter |
| enableFeedback | A native sound/haptic flags where mapped; E same; does not suppress system accessibility or manufacture press feedback |
| constraints | A; E existing native whole-button constraints, including native minima and explicit supported bounds |
| style | A for existing admitted ButtonStyle entries; E same background/border/corner/size/insets mapping, with explicit unsupported foreground projection rejected |
| isSelected | A; E native control/menu selection state; no automatic mutation of arbitrary child colors |
| selectedIcon | A projected glyph; E ordinary mounted passive subtree replacement; compatible key/class retains identity |
| statesController | A native-state observation/configuration contract; E same, never a replay of stale pressed/hover/focus state |
| required icon | A projected Icon; E passive native-backed composed subtree only in AppBar hosting; arbitrary standalone composition remains D to ADR-0037 H4 |

The matching public fields have the same classifications. `isSelected == null`
remains nonselectable; selection is application state, not auto-toggle behavior.
Theme lookup and unchanged constructor/profile choice remain native-first.
Nested Icon content in the new composed button mode is deferred/rejected until
button-provided size/tint inheritance has a verified mapping. This does not limit
existing direct projected Icons or passive title/leading Icons.

`IconButton.styleFrom`: all 26 pinned nullable entries are classified:

| Entries | Classification |
| --- | --- |
| foregroundColor, disabledForegroundColor | A for projected controls; N for arbitrary composed foreground projection without a native mapping |
| backgroundColor, disabledBackgroundColor, focusColor, hoverColor, highlightColor, overlayColor | A existing native background/effect mappings; E same applicable mappings, no Flutter ink |
| minimumSize, fixedSize, maximumSize, iconSize, side, shape, padding, visualDensity, tapTargetSize, enableFeedback, alignment | A within existing native bounds/style restrictions; E same outer-control contract; iconSize does not create arbitrary child scaling |
| shadowColor, surfaceTintColor, elevation, enabledMouseCursor, disabledMouseCursor, animationDuration, splashFactory | N: existing unsupported shadow/Material ink/cursor/animation execution |

Do not reinterpret a style with unsupported composed foreground entries as a
successful silent no-op. Validate the requested new mode before publication.
Clearing supported style properties returns the factory's native defaults.
Clearing child decoration/Text properties uses those primitives' existing paths.

## Unchanged primitive surface and deliberate deviations

No constructors/properties of Text, SizedBox, ClipOval, DecoratedBox,
DecorationImage/providers, Row/Column/Flexible/Center are extended. Use their
existing admitted subsets, validation and conformance fixtures. In particular,
there is no public Image widget/loadingBuilder/errorBuilder in this slice,
and unsupported clip quality, rich content or image-direction behavior does not
become supported merely by appearing in a toolbar.

Intentional deviations: native toolbar geometry/overflow, native outer-control
feedback and minima, bounded/clipped composed title height (Flutter's title
height itself is unconstrained), no arbitrary large-title transition, explicit
accessible action names, primary-action-only overflow, no UIKit foreground fade
for passive content, no general inherited foreground tint, and hosted-only
composition admission initially. These are the scoped approved deviations; native evidence is recorded separately.

Fresh pinned-oracle tests establish compatible keyed State, current callbacks,
removal, loose/tight SizedBox constraints and explicit empty Text semantics
independently (three tests). They do
not establish native toolbar geometry or Flutter visual parity. Independently
constructed UIKit/MDC references establish fitting; application input establishes
the normal event paths. No new claim is made for button-provided Icon inheritance
or arbitrary expanded title composition.

Composed button foreground restrictions include every state of local/themed
ButtonStyle.foregroundColor, iconColor and textStyle, and IOSButtonStyle foreground
configuration. These fail before native publication, including inactive-state
values. Explicit descendant Text styles remain available. Native background,
border, insets/bounds and clearing use the existing configured-control path.

The follow-up also rechecked both complete17-entry pinned `Text` / `Text.rich`
constructors and stored properties against the existing
[Phase12 classification](../API_FIDELITY.md#text--textrich-constructor-audit-relevant-to-phase-12).
All classifications remain unchanged: admitted key/content/style subset/alignment/
direction/whole-control semantics; per-widget scaling deferred; remaining paragraph,
locale/strut, accessibility identifier and selection paint requests not admitted.
No omitted Text parameter is inferred to be supported by toolbar composition.

Follow-up repeats the same complete constructor/property audit; no public avatar,
text fitting or interaction API was added. A third pinned Flutter oracle confirms
existing Text.semanticsLabel empty/cleared behavior. Native text paths now exclude
decorative empty-label initials and restore accessibility when cleared. Existing
constraints/State/callback classifications are unchanged. UIKit nominal button
insets are no longer misreported as the final allocation: matched fitting reserves
preferred image extent and uses the native public imageView frame. Both32-point
avatars remain square inside actual56×36 native controls in the admitted cases.

Fresh acceptance covers AndroidAPI 24/36, actual native identity/release across VM
reload/restart on Android and iOS 26.4, TalkBack traversal/input/disabled/restoration,
and already-open overflow. Android updates visible rows; UIKit's native snapshot
refreshes on reopening, independently reproduced without Natively. Stale rows
cannot activate disabled/removed actions; current callbacks fire once. No public
promise of live UIKit menu-row refresh or composed foreground effects is added.

Remaining verification: iOS 16–25 execution and full VoiceOver traversal/input/focus
restoration. No executable Live Dev consumer exists; production FFI and shared
mutation/event bytes are verified. The slice remains experimental; the owner
authorized scoped local packaging with these acceptance gaps open. Broader
composition and Phase 15 remain open. See the
[follow-up report](../tasks/app_bar_avatar_2026-11-03/README.md) for fresh/reused
validation, native title clipping limits and exact reproduction.
