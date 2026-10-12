# Stage 2 — Button variants and AppBar dependency review

2026-10-11, `phase/15-theme-adaptive-design`, reviewed HEAD
`f8d944a98ded8e5f46eae1cd2f0918b5bd11a6b5`.
**Investigation only. READY FOR OWNER REVIEW for the state-only first slice in
Section 10. Widget-child button admission and native AppBar remain BLOCKED.**
No implementation, exports, supported-surface changes or architectural approval
are supplied by this record. No new numbered subphase is created.

Evidence labels: **Source** = inspected current repository or pinned upstream
source; **Platform** = documented public platform API/installed SDK declaration;
**Previous probe** = retained disposable native evidence; **Inference** = proposed
mapping derived from those facts; **Unverified** = requirement without public
Natively runtime acceptance. A platform capability is not a Natively test pass.

## 1. Executive findings and recommended order

**Source:** the existing Button is a string-title native leaf, not a Flutter
Material button facade. Its constructor is still
`Button({Key? key, required String title, required void Function() onPressed})`.
It has no disabled API, Widget content, styling API or intrinsic button measure.

**Platform:** UIKit configurations and the already installed Android Material
Components library supply native button appearances and state feedback. They can
reuse Natively's native-control owner. They do not supply Natively's missing
mounted-child projection/measurement contract.

**Inference — recommend Option 2, state first:** make only the existing Button's
required callback nullable, derive native enabled state and reuse its current
events, frames and native objects. This is independently useful for disabled
application actions and has a concrete mapping on both platforms. Preserve its
string `title` API and current appearance. Admit no style enum or Flutter button
class in this first slice. This is a prerequisite capability, not completion of
the requested family.

Subsequent decisions can address retained native appearance and button content
separately. TextButton is the smallest eventual Widget-child family member, but
cannot be implemented safely by extracting `Text.data`. Icon variants additionally
need a real admitted icon/resource surface. AppBar waits for its own native
item-hosting geometry contract; disabled buttons do not resolve it.

Authority reviewed: [AGENTS](../../AGENTS.md), its complete required sequence,
[implementation gate](../PRE_IMPLEMENTATION_GATE.md),
[API fidelity](../API_FIDELITY.md), [baseline](../COMPATIBILITY_BASELINE.md),
[runtime lifecycle](../RUNTIME_LIFECYCLE.md), [animations](../ANIMATIONS.md),
[platform capabilities](../PLATFORM_CAPABILITIES.md),
[text-input focus boundary](../TEXT_INPUT.md), [definition of done](../DEFINITION_OF_DONE.md)
and [Phase 15 roadmap](../ROADMAP.md).
Accepted decisions inspected: [0001](../adr/0001-layout-in-dart-no-yoga.md),
[0003](../adr/0003-single-mutation-pipeline.md),
[0007](../adr/0007-native-animation-execution.md),
[0012](../adr/0012-native-text-measurement-and-styling.md),
[0014](../adr/0014-stack-layout-and-parent-data.md),
[0016](../adr/0016-environment-viewport-insets-and-directionality.md),
[0017](../adr/0017-native-backed-scrolling.md),
[0023](../adr/0023-native-navigation-and-routing.md),
[0024](../adr/0024-ios-no-chrome-interactive-page-pop.md),
[0025](../adr/0025-scoped-navigator-retirement.md) and
[0035](../adr/0035-layout-local-descendant-configuration.md).

## 2. Current Button, owners and limitations

**Source — existing abstractions inspected:**

| Existing owner | Reusable responsibility / exact gap |
|---|---|
| [Button](../../packages/natively_widgets/lib/src/button.dart) | `title: String`, non-null callback, native type `UIButton`, one string property and `onPressed` registration. No child constructor argument, disabled value, style or font/media lookup. Keep `title`; Flutter's `.icon` `label` is a Widget, not an alternative String parameter. |
| [NativeControl / NativeControlElement](../../packages/natively_widgets/lib/src/native_control.dart) | Ordinary Widget/Element updates, child mounting where supported, context-derived properties, current callback lookup, native ID allocation/registration and unmount. Its generic optional child does not establish that every native leaf can contain that child. |
| NativeControlRoot, in the same file | Nearest native parent/child projection, parent-relative resolved Dart frame, full/incremental materialisation, activity-gated latest callback dispatch. Presentation roots have an accepted navigation exception; buttons/items have none. |
| [NativeNode](../../packages/natively_native_model/lib/src/node.dart), [NativeDiffer](../../packages/natively_engine/lib/src/diff.dart) | One desired parent, child list, frame, properties and event set per ID; canonical unregister/remove/delete/create/frame/property/register/attach ordering. Retained view-type changes are rejected. NativeNode's low-level default `Rect.zero` is not permission to materialise a child without real layout. |
| [Intrinsic contract](../../packages/natively_layout/lib/src/intrinsic_measurement.dart), [cache](../../packages/natively_layout/lib/src/measurement_cache.dart), [FFI measurement](../../packages/natively_ffi/lib/src/transport/ffi_measurement_transport.dart) | Native text measurement/cache exists. Production NATM v1 admits TEXT, not BUTTON or arbitrary properties. Text metrics cannot include UIButton/MaterialButton padding, image, shape or minimums. NativeLeafLayoutNode requires finite tight width **and** height; it has no intrinsic fitting path. |
| [Text](../../packages/natively_widgets/lib/src/text.dart), [TextStyle](../../packages/natively_widgets/lib/src/text_style.dart) | Mounted native text; metric identity includes size/weight/style/family and scale, colour is property-only. Text has media/direction/semantics handling. A Button title is not a mounted Text. TextStyle has five fields, not Flutter's complete style. |
| [Widget exports](../../packages/natively_widgets/lib/natively_widgets.dart), [DecorationImage / ImageProvider](../../packages/natively_widgets/lib/src/decoration_image.dart) | No public Icon, IconData, Icons, IconTheme or Image Widget is exported. AssetImage/NetworkImage and URI/scale resolution exist for decoration images; they are reusable resource work, not a mounted icon/content contract or button image property. No new icon API is implicit in this review. |
| [Theme / ThemeData](../../packages/natively_widgets/lib/src/native_theme.dart), [MediaQuery](../../packages/natively_widgets/lib/src/media_query.dart) | Existing granular inherited aspects/environment transforms. ThemeData has brightness plus nullable background/accent/text tokens. NativeControl.computeProperties can consume these; current Button does not. No ButtonStyle, IconTheme or Material colour scheme is admitted here. |
| [FocusNode / FocusClient](../../packages/natively_widgets/lib/src/focus_node.dart), root activity dispatch | Current explicit focus/traversal is editor-oriented. Button is not a FocusClient. Native focus/accessibility can exist without claiming Flutter focusNode/autofocus/onFocusChange support. Covered-page `onPressed` already passes through the existing activity gate. |
| [iOS host](../../native/ios/Sources/NativelyIos/NativelyIosHost.swift) | Factory creates `UIButton(type: .system)` without configuration. `title` updates the normal-state title. `touchUpInside` target dispatches registered events; last-event removal removes the target. `enabled` currently validates/applies only to editors. Font/text-colour validation excludes UIButton. |
| [Android host](../../native/android/src/main/kotlin/com/natively/android/NativelyAndroidHost.kt) | Factory creates framework `android.widget.Button`, zeroes its padding, not MaterialButton. Native OnClickListener dispatches registered events; removal clears it. Enabled setter exists but its validator excludes Button. Button is excluded from the ordinary TextView brightness-refresh loop and text-style property admission. |

**Source:** compatible callback replacement already preserves the native ID and
emits no native change in [native_controls_test.dart](../../packages/natively_widgets/test/native_controls_test.dart).
[Existing examples](../../examples/counter/lib/environment_surface.dart) explicitly
provide finite height/width constraints rather than intrinsic button sizing.
Changing Button's native factory, padding, naming, default style or measurement
would affect those applications; none is proposed for the state-only slice.

Reason a new abstraction is necessary: **none for that slice**. Extend Button's
configuration and the two existing host property allowlists/applicators. Reuse
NativeBoolValue, property/event diffs, root dispatch and existing test layers.
No content adapter, additional view owner, scheduler or layout node is justified.

## 3. Complete pinned Flutter button-family API audit

**Source:** inspected the actual checkout at framework revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`; cached version metadata confirms
**Flutter 3.47.2 / Dart 3.13.2**. The six authoritative files are
[TextButton](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/text_button.dart),
[FilledButton](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/filled_button.dart),
[OutlinedButton](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/outlined_button.dart),
[ElevatedButton](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/elevated_button.dart),
[IconButton](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/icon_button.dart)
and [ButtonStyleButton](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/button_style_button.dart).
Supplemental transitive declarations:
[ButtonStyle](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/button_style.dart),
[WidgetState](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/widgets/widget_state.dart)
and [Material aliases](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/material_state.dart).

Local audit classifications, **not changes to the supported surface**:
**A** = admitted existing capability only; **D** = deferred to the named native
button state, appearance or interaction slice with the mapping stated below;
**N** = not admitted under current contracts, requiring a separate approved
mapping. N does not mean permanently impossible. No new Flutter button class,
constructor or helper is admitted now. Deferred styling never waives the N
Widget-content prerequisite.

### Constructor and property inventory

All four text-labelled classes share these ten entries (group **C**):

| Entry / corresponding public property | Exact type, requirement/default | Decision and mapping |
|---|---|---|
| `key` | `Key?`, null | A: ordinary Widget/Element reconciliation. |
| `onPressed` | required `VoidCallback?` | D: native-button state slice; native enabled and current onPressed dispatch. Existing Button currently requires non-null. |
| `onLongPress` | `VoidCallback?`, null | D: separate native-button interaction slice, native recogniser/long-click and existing event transport; enablement must include this callback for these four classes. |
| `onHover`, `onFocusChange` | `ValueChanged<bool>?`, null | D: separate native-button interaction slice, platform event ingress; not string-only press callbacks and not supplied by current Button. |
| `style` | `ButtonStyle?`, null | N: complete state-resolved Flutter style facade has no approved native mapping. Native appearance can be a smaller separately approved contract. |
| `focusNode` | `FocusNode?`, null | D: native-button focus slice, extend existing FocusClient/root integration; don't simulate platform focus. |
| `autofocus` | `bool`, false | D: same focus slice; genuine native request/eligibility lifecycle required. |
| `clipBehavior` | `Clip?`, constructor differences below | N: no approved mapping of Flutter clipping/layer builders onto native button internals. |
| `statesController` | `MaterialStatesController?`, null | N: external WidgetStatesController resolution/lifetime is not a native state setter. |

Every constructor entry is C plus the row's additions; there are no omitted
constructors. Unspecified C defaults are identical across rows.

| Constructor | Additional entries | Constructor clip default / const |
|---|---|---|
| `TextButton` | required `Widget child`; `bool? isSemanticButton` inherited default true | null; const |
| `TextButton.icon` | `Widget? icon` null; required `Widget label`; `IconAlignment? iconAlignment` null | Clip.none; non-const |
| `FilledButton` | required `Widget? child` through super parameter | Clip.none; const |
| `FilledButton.icon` | same icon/label/alignment additions as TextButton.icon | Clip.none; non-const |
| `FilledButton.tonal` | required `Widget? child` through super parameter | Clip.none; const |
| `FilledButton.tonalIcon` | same icon/label/alignment additions | Clip.none; non-const |
| `OutlinedButton` | required `Widget? child` through super parameter | null; const |
| `OutlinedButton.icon` | same icon/label/alignment additions | null; non-const |
| `ElevatedButton` | required `Widget? child` through super parameter | null; const |
| `ElevatedButton.icon` | same icon/label/alignment additions | Clip.none; non-const |

**N:** all `child`, `icon`, `label` entries need actual mounted-content ownership
(Section 7); `isSemanticButton` needs a native role mapping, not silent omission.
**D:** `.icon` `iconAlignment` can map native leading/trailing image placement in
a later native-content slice once resources and lifecycle are approved.
`.tonalIcon` is the upstream spelling; there is no `.tonal.icon` constructor.
An absent icon uses the actual label Widget alone. Nullable required `child`
in the three super-parameter classes is an upstream type fact, not permission
to discard non-null content.

**Source:** inherited public properties on these classes are all C properties,
`Widget? child`, `bool? isSemanticButton`, deprecated `IconAlignment? iconAlignment`,
`String? tooltip`, and computed `bool enabled`. Even though TextButton's default
constructor tightens child to Widget, its inherited property type is Widget?.
`tooltip` is N: no approved cross-platform Flutter long-press/hover tooltip
contract; it is not exposed by these four concrete constructors. Base
`iconAlignment` is deprecated and ignored upstream; do not add it for that reason.
`enabled` is D: upstream is `onPressed != null || onLongPress != null`.

`ButtonStyleButton` itself has one abstract const constructor: `key`; required
nullable `onPressed`, `onLongPress`, `onHover`, `onFocusChange`, `style`,
`focusNode`, `clipBehavior`; required bool `autofocus`; optional
`statesController`; `isSemanticButton = true`; deprecated `iconAlignment`;
`tooltip`; required `Widget? child`. The classifications above cover every entry.
Do not introduce this Flutter implementation base class into Natively.

`IconButton`, `IconButton.filled`, `IconButton.filledTonal` and
`IconButton.outlined` each have the **same 26 entries**, all const constructors.
All defaults are null except autofocus=false;
`splashRadius` asserts null or positive. Their public fields, excluding inherited
key, are exactly these 25 entries:

| Entries | Types | Decision / native path |
|---|---|---|
| `icon` | required `Widget` | N: mounted content/resource mapping absent. |
| `onPressed` | required `VoidCallback?` | D: native state/press; IconButton disabled when this alone is null. |
| `onHover`; `onLongPress` | `ValueChanged<bool>?`; `VoidCallback?` | D: native-button interaction slice. M3 passes long press only when onPressed is non-null. |
| `iconSize` | `double?` | D: native image/symbol configuration once resource ownership is approved. |
| `padding`; `alignment` | `EdgeInsetsGeometry?`; `AlignmentGeometry?` | D: native content insets/gravity, resolved direction plus measured frame contract, future native-content slice. |
| `visualDensity`; `constraints` | `VisualDensity?`; `BoxConstraints?` | N: exact Flutter visual/hit-density combination has no native button sizing contract yet. |
| `splashRadius` | `double?` | N: Flutter ink radius, not a generic native press setting. |
| `color`, `disabledColor` | `Color?` | D: native-button appearance slice, image tint/state colour resources. |
| `focusColor`, `hoverColor`, `highlightColor`, `splashColor` | `Color?` | N: exact Flutter ink/state overlays are not native ripple/configuration equivalence. |
| `mouseCursor` | `MouseCursor?` | N: no approved cross-platform cursor API. |
| `focusNode`; `autofocus` | `FocusNode?`; `bool` | D: separate native-button focus slice. |
| `tooltip` | `String?` | N: full tooltip semantics are unapproved. |
| `enableFeedback` | `bool?` | N: no approved equivalence for Flutter Feedback and platform interaction feedback. |
| `style`; `statesController` | `ButtonStyle?`; `MaterialStatesController?` | N: same style/controller gaps. |
| `isSelected`; `selectedIcon` | `bool?`; `Widget?` | D for native selected/checkable state in future icon-button slice; N for selected Widget projection. Null isSelected means non-toggle; true selects selectedIcon if supplied. |

Key is A. No TextButton-style `onFocusChange`, text `child`, text `label` or
constructor `iconAlignment` exists on these IconButton constructors.

### Relevant methods and transitive style surface

**Source:** each of TextButton/FilledButton/OutlinedButton/ElevatedButton exposes
`static ButtonStyle styleFrom(...)` with exactly **29** nullable optional entries,
all default null. This complete list groups only identical types:

| Exact entries | Type | Decision |
|---|---|---|
| `foregroundColor`, `backgroundColor`, `disabledForegroundColor`, `disabledBackgroundColor`, `shadowColor`, `surfaceTintColor`, `iconColor`, `disabledIconColor`, `overlayColor` | `Color?` | D for native foreground/background/icon enabled/disabled resource mapping in appearance slice; N for exact Flutter shadow/surface/overlay semantics. |
| `iconSize`, `elevation` | `double?` | D native image size / Android platform elevation; N for a cross-platform Material elevation promise. |
| `iconAlignment` | `IconAlignment?` | D future native content placement. |
| `textStyle` | `TextStyle?` | D for admitted native font metrics/tokens; N for complete Flutter TextStyle compatibility. |
| `padding` | `EdgeInsetsGeometry?` | D future native content geometry. |
| `minimumSize`, `fixedSize`, `maximumSize` | `Size?` | N until native button fitting/constraint/hit contract is approved. |
| `side`, `shape` | `BorderSide?`, `OutlinedBorder?` | D for native stroke/corner intentions in appearance slice; N for arbitrary Flutter border/path semantics. |
| `enabledMouseCursor`, `disabledMouseCursor` | `MouseCursor?` | N |
| `visualDensity`, `tapTargetSize` | `VisualDensity?`, `MaterialTapTargetSize?` | N |
| `animationDuration`, `enableFeedback` | `Duration?`, `bool?` | N: native transition/feedback ownership is retained. |
| `alignment` | `AlignmentGeometry?` | D future native content placement. |
| `splashFactory` | `InteractiveInkFeatureFactory?` | N: Flutter ink renderer. |
| `backgroundBuilder`, `foregroundBuilder` | `ButtonLayerBuilder?` | N: arbitrary Material layer subtrees. |

`IconButton.styleFrom` has **26** entries: `foregroundColor`, `backgroundColor`,
`disabledForegroundColor`, `disabledBackgroundColor`, `focusColor`, `hoverColor`,
`highlightColor`, `shadowColor`, `surfaceTintColor`, `overlayColor` (Color?);
`elevation`, `iconSize` (double?); `minimumSize`, `fixedSize`, `maximumSize` (Size?);
`side` (BorderSide?); `shape` (OutlinedBorder?); `padding` (EdgeInsetsGeometry?);
`enabledMouseCursor`, `disabledMouseCursor` (MouseCursor?); `visualDensity`
(VisualDensity?); `tapTargetSize` (MaterialTapTargetSize?); `animationDuration`
(Duration?); `enableFeedback` (bool?); `alignment` (AlignmentGeometry?);
`splashFactory` (InteractiveInkFeatureFactory?). Same classifications above;
focus/hover/highlight are N for exact Flutter overlays. It has no textStyle,
iconColor, disabledIconColor, iconAlignment or layer-builder argument.
**N:** all five whole styleFrom methods are unadmitted, even where individual
native intentions have a deferred mapping.

**Source:** ButtonStyle's const constructor, public fields and copyWith use
exactly these **25** names: `textStyle`, `backgroundColor`, `foregroundColor`,
`overlayColor`, `shadowColor`, `surfaceTintColor`, `elevation`, `padding`,
`minimumSize`, `fixedSize`, `maximumSize`, `iconColor`, `iconSize`, `iconAlignment`,
`side`, `shape`, `mouseCursor`, `visualDensity`, `tapTargetSize`,
`animationDuration`, `enableFeedback`, `alignment`, `splashFactory`,
`backgroundBuilder`, `foregroundBuilder`. All default null. The first thirteen
listed fields, plus side/shape/mouseCursor, are nullable
`WidgetStateProperty<T?>`; remaining fields have the direct nullable types above.
It also exposes merge, static lerp, equality/hashCode and diagnostic methods.
ButtonLayerBuilder is `Widget Function(BuildContext, Set<WidgetState>, Widget?)`.
Whole class/methods are N. This inventory is not a proposal to implement them.

ButtonStyleButton's protected `defaultStyleOf(BuildContext)` returns ButtonStyle;
`themeStyleOf(BuildContext)` returns ButtonStyle?. Both concrete overrides on the
four text classes are N as Natively API. `createState`/`debugFillProperties` are
ordinary framework/diagnostic overrides, not new button capabilities. Public
base helpers `allOrNull<T>(T?) -> WidgetStateProperty<T>?`,
`defaultColor(Color?, Color?) -> WidgetStateProperty<Color?>?`, and
`scaledPadding(EdgeInsetsGeometry, EdgeInsetsGeometry, EdgeInsetsGeometry, double)
-> EdgeInsetsGeometry` are N as exported compatibility helpers. The last clamps
to the 1x padding through scale 1, interpolates 1–2 and 2–3, then clamps to 3x.
IconButton exposes build/debugFillProperties/styleFrom, not public defaultStyleOf
or themeStyleOf extension points.

**Source — behaviour, independently of signatures:** style resolves widget,
component theme, then defaults, including per-state non-null fallback.
MaterialStatesController is the deprecated WidgetStatesController alias;
WidgetState enumerates hovered, focused, pressed, dragged, selected,
scrolledUnder, disabled and error, with static any constraint. Upstream creates
an internal controller when absent, switches listeners on replacement, clears
pressed when disabled and disposes only its owned controller. No native style
configuration is interchangeable with that public lifecycle.

Widget children actually mount below padding/alignment/semantics/InkWell/Material
composition; `.icon` uses a private Widget subtree and directional placement.
TextScaler affects content and default padding. Visual bounds, constrained
min/fixed/max size and input padding are distinct (default padded hit extent
48 plus density adjustment). M2/M3 defaults differ, including TextButton's 64×36
versus 64×40 visual minimum. Native bounded Button is not that sizing contract.
Material shape/elevation/theme animations and ink run through Flutter; Natively
keeps native feedback/animations and will not reproduce that renderer.

Compatibility conclusions: **source** compatibility needs the types/required
entries above; String title cannot masquerade as Widget child. **Behaviour**
compatibility needs enabled rules, actual mounting, current state, focus/input,
scale and fitting tests. **Visual** compatibility may intentionally use native
configurations/resources; matching class names does not promise Material pixels,
Flutter ink, elevation timing or WidgetState resolution.

## 4. Verified UIKit capabilities

**Platform:** installed iPhoneOS27.0 SDK `UIButton.h` / `UIButtonConfiguration.h`
and current [UIButton.Configuration documentation](https://developer.apple.com/documentation/uikit/uibutton/configuration-swift.struct)
confirm plain, filled, tinted, gray, borderless, bordered, borderedTinted and
borderedProminent configurations from iOS 15. The native package deploys to iOS
16; Counter's project has iOS 15 settings. Neither floor needs raising.

**Platform:** the names require care:
[bordered](https://developer.apple.com/documentation/uikit/uibutton/configuration-swift.struct/bordered())
is an alias for gray;
[borderedTinted](https://developer.apple.com/documentation/uikit/uibutton/configuration-swift.struct/borderedtinted())
for tinted; [borderedProminent](https://developer.apple.com/documentation/uikit/uibutton/configuration-swift.struct/borderedprominent())
for filled. None proves Flutter OutlinedButton or ElevatedButton equivalence.

Configuration owns native title/attributedTitle, image/image placement and
padding, contentInsets, buttonSize and cornerStyle. Updating the same button's
configuration can retain its view and target; it need not recreate a control.
`automaticallyUpdatesConfiguration` defaults true, using updated(for:) on native
state changes. configurationUpdateHandler / setNeedsUpdateConfiguration provide
the public update path; do not call updateConfiguration as an external layout
loop. Legacy content/image/title edgeInsets are ignored once configuration is
non-null. [Configuration updates](https://developer.apple.com/documentation/uikit/uibutton/automaticallyupdatesconfiguration)
remain UIKit-owned, not a Dart press-state scheduler.

**Platform:** SDK availability marks glass, prominentGlass, clearGlass and
prominentClearGlass at iOS 26. Allow the system's real native material where an
approved selected configuration supplies it. Guard explicit 26-only calls and
use an approved older native configuration as fallback. No fake glass, new SDK
floor or blanket promise that every filled/plain button becomes glass.
[Native glass configuration](https://developer.apple.com/documentation/uikit/uibutton/configuration-swift.struct/glass()).

**Platform:** UIControl.isEnabled, native highlighted/selected state, UIKit focus
and UIButton accessibility are the state/input owners. Configuration title/image
is native internal content, not an arbitrary mounted Natively child UIView.
UIButton is a UIView and can contain subviews, but that fact does not establish
content layout, accessibility grouping or hit routing for such children.

Dynamic Type needs preferred/scaled fonts and the appropriate adjustment flag;
assigning an arbitrary fixed font is insufficient.
[Automatic font scaling](https://developer.apple.com/documentation/uikit/scaling-fonts-automatically)
and [adjustsFontForContentSizeCategory](https://developer.apple.com/documentation/uikit/uicontentsizecategoryadjusting/adjustsfontforcontentsizecategory)
establish this. **Unverified:** current Natively Button has no explicit Dynamic
Type/local MediaQuery override contract or button fitting measurement. Text's
existing measurement does not resolve the button's internal layout.

## 5. Verified Android capabilities

**Source:** [Counter dependencies](../../examples/counter/android/app/build.gradle.kts)
already contain Material Components **1.13.0**; its cached POM brings AppCompat
**1.7.0**. Actual pinned FlutterExtension supplies compile/target 36 and min 24.
[MainActivity](../../examples/counter/android/app/src/main/kotlin/com/natively/counter/MainActivity.kt)
is FragmentActivity. [Day theme](../../examples/counter/android/app/src/main/res/values/styles.xml)
and [night theme](../../examples/counter/android/app/src/main/res/values-night/styles.xml)
use framework NoTitleBar themes, not Material/AppCompat themes.

**Platform / Source:** [MaterialButton](https://developer.android.com/reference/com/google/android/material/button/MaterialButton)
supports text/icon, tint/state colour lists, stroke/shape, ripple and elevation.
Its [1.13.0 implementation](https://github.com/material-components/material-components-android/blob/1.13.0/lib/java/com/google/android/material/button/MaterialButton.java)
extends AppCompatButton, **not ViewGroup**; its constructor wraps the local theme
and invokes [ThemeEnforcement](https://github.com/material-components/material-components-android/blob/1.13.0/lib/java/com/google/android/material/internal/ThemeEnforcement.java).
Instantiating it directly under the current framework theme is not an approved
mapping. The installed AAR contains Theme.Material3.DayNight.NoActionBar.

**Inference:** a per-control
[ContextThemeWrapper](https://developer.android.com/reference/android/view/ContextThemeWrapper)
with a complete compatible light/dark theme, then MaterialButton with the chosen
native style resource, can meet constructor requirements without changing the
Activity theme/class or dependencies. Programmatic native controls need the
required theme attributes; no AppCompatActivity transition is established as
necessary by this source. This is a concrete construction path, **not yet tested
as a retained Natively button**.

**Source:** [1.13.0 native resources](https://github.com/material-components/material-components-android/blob/1.13.0/lib/java/com/google/android/material/button/res/values/styles.xml)
contain Widget.Material3.Button, .UnelevatedButton, .TonalButton, .TextButton,
.OutlinedButton, .ElevatedButton and .IconButton, .IconButton.Filled,
.IconButton.Filled.Tonal, .IconButton.Outlined, plus text-with-icon padding
variants. These existing native styles supply colours, typography, padding,
minimums, ripple and state-list animation; do not manually copy their pixels or
start an Expressive catalogue. Do not replace MaterialButton's owned background
drawable with a framework decoration to simulate a variant.

**Platform:** View.isEnabled, native click/focus/accessibility, ColorStateList,
RippleDrawable and StateListAnimator own state/feedback. Android recommends a
48dp touch target; native visual minimum/padding does not prove the Dart frame
or tappable extent meets it. TextView/Button resources use sp; Android 14+ has
nonlinear scaling, so raw configuration.fontScale multiplication is not a full
native typography oracle.
[Font scaling](https://developer.android.com/about/versions/14/features#non-linear-font-scaling),
[accessible targets](https://developer.android.com/guide/topics/ui/accessibility/apps#touch-targets).

**Source / Previous probe:** ContextThemeWrapper.setTheme is not a retained-view
restyling operation. The earlier Toolbar probe retained Button identity while
changing its context theme but did not reapply its appearance; an explicit
setTextColor proved only that setter. A retained variant needs a finite,
specified set of public MaterialButton/TextView resource reapplications (tint,
text appearance, stroke/shape/insets and state animator as relevant), preserving
its listener and object. **Unverified:** complete retained brightness/style/font
updates. Avoid replacing framework Button with MaterialButton on an existing ID:
NativeDiffer rejects changed native entity types, and preserving an ID alone
would not preserve the actual object.

## 6. Native style/state mapping and intentional differences

**Inference — future mapping candidates, not admitted constructors:**

| Flutter intention | UIKit native candidate | Android existing native candidate | Missing decision |
|---|---|---|---|
| TextButton | plain configuration | Material3 .TextButton | Mounted child, intrinsic/frame and retained appearance. |
| FilledButton | filled / borderedProminent | Material3 Button / .UnelevatedButton | Same; explicit native defaults rather than Material pixel equivalence. |
| FilledButton.tonal | tinted / borderedTinted | .TonalButton | Same; Natively Theme has no Material tonal colour scheme. |
| OutlinedButton | Bordered is gray, **not an outline guarantee**. Public native background stroke configuration is a possible separate mapping. | .OutlinedButton | Approve UIKit native outline intention/defaults, plus common content requirements. |
| ElevatedButton | No equivalent Material elevation contract. A prominent native button is a possible intentional visual deviation. | .ElevatedButton with native elevation/state animator | Owner must accept a UIKit semantic/visual mapping before admission; don't emulate Material shadows/press animation. |
| IconButton variants | Native configured image + plain/filled/tinted/stroke intention | Native .IconButton resource variants | Actual icon/image resources, selected content, lifecycle, hit region and accessibility label. |
| Existing Button, state-only | Existing system UIButton.isEnabled | Existing framework Button.isEnabled | Nullable callback/property admission only; native appearance unchanged. |

Shared owner does not imply shared native factory or a public style facade.
Switching appearance later must not swap the mounted control's class silently.
Theme token lookup can use NativeControl.computeProperties and inherited aspects;
font metric changes must use existing measurement/layout invalidation. Colours
should change only affected properties; unrelated Theme/Media aspects remain
isolated. Those are requirements for a later appearance/content admission, not
capabilities of current Button.

**Intentional deviations proposed now:** Button remains Natively-specific;
string title and tight finite frame; native default visual/press/focus behaviour;
no Flutter ButtonStyle, Material theme, general focus/hover/long-press API or
automatic Dart text-style/scale inheritance. A nullable callback gives only the
press/disabled rule; it is not equivalence to ButtonStyleButton's long-press OR
rule. No rename to label, compatibility alias, new Icon or custom rendering.

## 7. Widget-child ownership and geometry analysis

**Source:** ordinary NativeControlElement can mount/reconcile child Elements.
Its ProxyLayoutNode forwards constraints and child size. NativeControlRoot then
projects nearest native children, physical parent ID and each resolved Dart
frame. Both paths treat frames as authoritative. Android InsertChild validation
requires isContainerType, which explicitly excludes Button; MaterialButton is
not a ViewGroup either. UIKit's ordinary insertSubview can attach a UIView, but
its button internals have no corresponding Natively content contract.

### A. Native control with real retained native child hosting

**Inference:** ordinary Element mounting can preserve keys, State, inherited
dependencies and existing child IDs. Logical parent would be the button Element;
native parent must be an explicitly admitted button content host represented in
the same model, not a secret platform reparent. Dart would constrain/measure the
content and write its frame; native leaf measurement would return button fitting
information only. Native platform retains press, disabled and focus behaviour.
Root dispatch/removal/differ remain owners of callbacks and lifetime.

**BLOCKED:** Android Button cannot contain the child; introducing a native
container around/instead of MaterialButton changes containment, semantics and hit
routing. On UIKit a label child does not automatically become configured button
content. Native insets/minimums/fitting are not available in NATM v1. Platform
control layout and Dart SET_FRAME would compete if left unspecified. The existing
ABI expresses ordinary resolved-child edges, not a native-owned button content
role/frame exception. No approved extension mapping has been demonstrated.

### B. Lifecycle-preserving native content configuration

**Inference:** UIKit title/image and MaterialButton text/icon can own their
internal geometry naturally. A legitimate content capability would still have
to mount the actual child through normal Elements, retain its keys/State and
inherited rebuilds, derive current admitted content properties before commit,
and give semantics/events/removal one owner.

**BLOCKED:** mounting current Text also registers/materialises a separate native
label with a Dart frame. Suppressing that label and assigning its state to the
button would require a specified alternate native projection, intrinsic measure
and identity contract. There is no such owner today. Mounting and discarding a
Text view, flattening Text.data, duplicating label/button accessibility, or
maintaining an independent projection scheduler is not a solution. Which child
types qualify and what their native identity means remain unapproved. Existing
primitive property transport can express text, not this lifecycle contract.

### C. Existing in-tree Dart content with native press surface

**Source:** Stack/Row/NativeView can mount content, retain its logical parentage
and IDs, and write genuine Dart frames in one commit. A button can be a sibling
native press surface under an ordinary native container; text/icon measurement
can remain with their own owners.

**BLOCKED for Flutter-native button admission:** placing content over a native
button may intercept input, duplicate its label/semantics or prevent the native
control from owning content/state appearance. Replacing it with a general
container/tap handler loses native button behaviour. An approved explicit
containment/accessibility/hit contract would be needed; no hidden reparenting or
extra hit tester is allowed. This composition is useful for application layouts,
not evidence that TextButton's native-content contract exists.

None of A/B/C currently proves all child requirements. Native intrinsic
contentSize/sizeThatFits or Android measurement can supply information, but must
enter through the existing intrinsic owner under an approved measurement
contract; native structural layout cannot take over Dart constraints. No probe
was run: the missing piece is an architectural projection decision, not uncertain
availability of native views.

## 8. Reuse with the blocked single AppBar

The settled proposal remains one
`AppBar({Key? key, Widget? title, List<Widget>? actions, double? toolbarHeight})`.
Reuse the [single-AppBar record](stage_2_native_app_bar_api_preimplementation.md)
and [composition review](stage_2_screen_composition_architecture_review.md).
Do not resume implementation or create an AppBar-specific public button.

**Previous probe:** iOS titleView/UIBarButtonItem(customView:) and Android
Toolbar child/MenuItem.actionView host retained text/button objects and genuine
input. Their results establish native capability only: iOS 1 test/19.142s;
Android 1 test/28.781s, seven samples. The iOS 42-point constrained case protruded
outside the bar; Android setTheme did not restyle the retained child; clearing
native containment/listeners was observed, complete deallocation was not proven.
Manual font changes were not OS Dynamic Type acceptance. Keep those limitations.

**Inference:** an eventual action should keep its existing Element, State, key,
registered control, current callback, enabled state and accessibility, attached
through an admitted native item role. Any context appearance must update that
same view by a defined native mapping; it cannot replace TextButton with an
unrelated string-based UIBarButtonItem/MenuItem. Native bar controls may render
differently from an ordinary filled button; that needs explicit semantics and
retained Android reapplication, not a new public class.

**Unverified / still BLOCKED:** logical/native parent edges and role projection;
NativeNode/differ/validator agreement; actual fitting without invented tight
rectangles; native item frame authority versus SET_FRAME; cleanup and retained
identity; larger-text UIKit containment/accessibility; Android retained
brightness/font appearance. Standalone native button internals and AppBar's
outer item layout are distinct geometry levels. A future intrinsic button measure
and native property/state capability are reusable, but do not establish the bar
item-layout exception. There is no proven shared geometry extension yet.

The first AppBar proposal remains conditional on separate item hosting, using
direct existing Button as its originally bounded action input; do not silently
replace that with TextButton or demand a whole family first. State-only Button
helps enabled actions but introduces **no AppBar integration gate or pass**.

## 9. Alternatives and risks

| Order | Assessment |
|---|---|
| Option 1 — TextButton first | Attractive smallest family member, but String substitution would break source/child lifecycle semantics. Native content, fitting and focus/style subset are not admitted. Higher ownership risk than the existing leaf state change. |
| **Option 2 — existing Button state first** | **Recommended.** Two native enabled APIs, one existing leaf/property/event path, no new measurement or geometry exception. Defer appearance until retained style/default policy is concrete; don't claim variants delivered. |
| Option 3 — shared retained-child geometry first | Could be needed for a future Widget-child mapping. Not yet shown to serve Android button content and native bar item layout without separate contracts. Do not invent a general host role/layout system solely to unblock these parameters. |

Reject simultaneous family admission, reading Text.data without mounting,
unmodelled native child reparenting, ignored SET_FRAME, fabricated tight frames,
global native registries, Dart press animations, copied Material drawing,
unnecessary Activity theme/dependency changes and unsupported parameters silently
accepted. No general LayoutBuilder or additional flush is justified by a
string-title state property. ADR-0035 scoped layout configuration stays as accepted.

Architectural risk is low for the selected existing property/event extension,
material for child projection and native item frame authority. No ADR is drafted
prematurely. If implementation discovers changed native ownership, measurement
ABI or reconciliation rules, stop for a narrow ADR/owner decision.

## 10. Smallest independently approvable implementation slice

**Proposal only — exact public surface:**

```dart
const Button({
  Key? key,
  required String title,
  required void Function()? onPressed,
});
```

Corresponding fields remain final String title and become final
void Function()? onPressed. No additional enabled parameter/getter, style,
child, label alias or named variant. Existing non-null callers continue compiling;
code reading/invoking Button.onPressed must now handle null. This is a public
type-widening decision requiring explicit approval.

**Proposal only — application use:**

```dart
SizedBox(
  width: 200,
  height: 56,
  child: Button(
    title: 'Save',
    onPressed: canSave ? save : null,
  ),
)
```

**Concrete existing-owner sequence, after approval:**

1. Add independent deterministic enabled/disabled/retained-ID/event-diff cases
   to native_controls_test and affected bootstrap/activity fixtures. Keep the
   current non-null callback/no-native-change case as reusable evidence.
2. Button derives `enabled = onPressed != null` and always emits existing
   `enabled: NativeBoolValue`; registers onPressed only when non-null. Extend only
   Button eligibility in the two host enabled validators. iOS applies UIButton
   isEnabled; Android uses its existing View.isEnabled setter. Editor semantics
   and other property allowlists stay unchanged.
3. NativeControlElement's normal update replaces widget configuration, marks
   property/event changes and retains ID. Root dispatch reads the current map:
   an event delivered while disabled has no callback; re-enabled callbacks are
   current. Reuse activity rejection. Do not add event epochs/replay queues.
4. Existing rebuild/layout/materialisation/NativeDiffer/commit carries one
   transaction; enabled-only updates need no new structural measurement. Native
   whole-batch validation still precedes application. Unregister precedes
   removal; disabling doesn't remove the control. Test host state/property
   eligibility and target/listener restoration through existing native suites.
5. Add one small shared public Dart stateful demo component (dedicated widget
   classes), with retained keyed Button, disable/re-enable, latest callback,
   title replacement and removal. Run one genuine public-runtime flow per native
   platform; update API fidelity/supported surface only after those passes.

**Ownership analysis:** Dart owns immutable callback/title configuration and
finite structural rectangles. Natively owns Elements/State/IDs, latest callback
dispatch, dependency/activity gates and one mutation transaction. Native platform
owns enabled interaction eligibility, press/highlight, actual focus/accessibility,
control contents and animation. Platform requirement being satisfied: disabled
native controls must not activate. Existing ownership is sufficient; only Button
public configuration and property eligibility are missing.

Boundaries: native factories and default styles remain current. No Button
intrinsic support, local Dart text-scale/font token API, general button focus
API, Icon/resource subsystem, AppBar or automatic Material theming. No native
geometry channel. Root NATE v3 **192 bytes**, route NATE v2 **176 bytes** and
mutation ABI **v5** remain unchanged. Existing SET_PROPERTY bool and event
registration can carry this slice; no wire-shape amendment is required.

## 11. Finite acceptance and stopping conditions

**Proposed checks, not run by this investigation.** One selected healthy API 36
Android emulator and one existing iOS simulator suffice; no device/version
cross-product. Both run the same small public Dart demo through the real runtime.
Native-only tests supplement it, never substitute for it.

| Requirement | Exact existing evidence layer to extend | Finite expected observation |
|---|---|---|
| Signature / arguments | natively_widgets native_controls_test plus analyser fixture | Required title and callback entry; null accepted, wrong types/omitted required fields rejected; existing non-null application compiles. No invented title validation. |
| Widget lifetime / identity | NativeControlRoot mounted deterministic cases; each platform's mounted inspector | Keyed Button Element and parent State/IDs persist across title and enabled updates; same UIKit/Android objects. **Widget child mount/remove is N/A**, since this first slice admits no child. Removal/reinsert follows existing incompatible identity rules. |
| State/events/current closure | native_controls_test, existing engine full/incremental diff tests | Enabled→disabled removes registration and sets false without create/delete; disabled ingress doesn't invoke; re-enable dispatches latest callback once; replacing only closure emits no property/event mutation. |
| Native enabled/state admission | NativelyIos host tests; NativelyAndroidHostTest | Existing bool property validates for Button and sets native enabled state; invalid types/other inappropriate control properties remain rejected. Last listener/target removal and re-registration correct. |
| Canonical projection / failure | Real bootstrap transaction fixture and NativeDiffer full/incremental oracle | Same desired snapshot and ordered batch; one commit, no parallel path. Injected validation failure produces no partial native apply; existing pending-work/failure guarantees reused. |
| Theme/media/style isolation | Mounted inherited-aspect cases, existing Theme/Media tests | Parent can derive the nullable callback from an explicit existing aspect; dependent update changes state, unrelated changes do not. Button's appearance/font remain native defaults; no automatic new Theme/Media token consumption or style API is claimed. |
| Real press and hit region | CounterAcceptanceTest-style Android public flow; iOS external ControlTests + mounted RunnerTests inspector | Measured uncovered point in an adequately sized finite Button receives genuine input; enabled count once, disabled unchanged, re-enabled current count once. Capture native pressed/highlight/ripple evidence where provided; no Dart feedback layer or pixel-equivalence assertion. |
| Accessibility/focus | Same two native public flows/inspectors using platform accessibility and normal focus/input | Native button label/role/enabled flag are current, title updates announced in inspected tree, disabled native activation fails. Exercise platform-supported focus/activation path without claiming Dart FocusNode or an unavailable iOS touch-simulator keyboard-focus mode. If screen-reader spoken/gesture behaviour is claimed, genuine platform input is required, not tree inspection alone. |
| Scale / intrinsic / containment | Same flows, native title/font/frame observations; deterministic finite-constraint cases | One documented larger-text setting per platform, before/after state toggle, with generous measured frame: state change retains native typography and containment. Record actual default scaling/fitting and limits; do not claim Dynamic Type/local Media override support from it. Tight finite dimensions unchanged; loose/unbounded layout still fails explicitly. Button intrinsic sizing remains N/A, not a new default fallback. |
| Cleanup / coverage | Mounted root activity/removal cases; same native public flows | Covered-page action rejected by existing gate; unregister/delete removes target/listener/physical view. Removed ID cannot activate; compatible body/native siblings retained. No extra navigation acceptance programme. |

No AppBar integration tests belong to this state-only slice: there is no shared
new child geometry. A future admitted child slice must separately prove real
child mount/update/remove, const inherited consumers, child State/keys/native
identity, semantics grouping, measurement, frame authority and attachment
agreement. A future AppBar slice additionally needs the blocked item/fitting/
cleanup/retained appearance checks in its existing record.

**Source — preserved evidence:** use the completed
[15A theme record](phase_15a_theme_foundation_preimplementation.md),
[15B record](phase_15b_scaffold_preimplementation.md),
[15C evidence](phase_15c_evidence/README.md),
[15D evidence](phase_15d_evidence/README.md) and
[15E evidence](phase_15e_evidence/README.md) for unchanged environment, layout,
scroll/keyboard, presentation, identity, scoped dependencies and transaction
contracts. Their native input passes do not establish disabled Button behaviour.
The accepted 211 affected Dart cases and Android 15E one-test/zero-failure
28.289s/17-checkpoint result are retained, not rerun or counted as new tests.
Historical API 37 ANR, sheet-dismissal overflow and Proposed/BLOCKED
[ADR-0036](../adr/0036-ios-keyboard-following-geometry.md) remain outside scope.

Stop after the bounded checks pass and affected formatting, analysis,
architecture, API inventory, documentation and hygiene gates pass. Stop earlier
if a real native state/input failure needs a changed ownership model; preserve
the failure and request review. No repeated completed platform programmes,
speculative performance tests, SDK upgrades or assertion weakening.

## 12. Exact owner decisions and review verification

1. Approve or revise **Option 2's state-only Button slice** and its exact nullable
   callback signature. Existing title/default appearance/tight-frame semantics
   remain Natively-specific; no new getter or renamed parameter.
2. If Widget-child buttons are desired next, approve an independently specified
   content/projection/measurement mapping before TextButton admission. Current
   A/B/C alternatives are unresolved; no automatic permission for a content
   adapter or native-owned frame exception follows from this review.
3. Before future appearance admission, decide UIKit outline/elevated intention
   and native defaults, retained Android reapplication and any actual native
   glass selection/fallback. Those decisions do not block the state-only slice
   and do not authorise a whole ButtonStyle/Material/WidgetState surface.

No architectural amendment is needed for the proposed state property/event
mapping. Public approval is required; AppBar remains BLOCKED under its existing
record. No ADR is drafted/accepted here. The mandatory implementation gate has
passed with accepted limitations, but this investigation does not authorise code.

Flutter API verified: all ten text-family constructors, four IconButton
constructors, ButtonStyleButton's abstract constructor, inherited/public fields,
styleFrom/helper/extension methods and transitive state/style contracts above.
Flutter baseline: 3.47.2 / Dart 3.13.2 at the pinned revision.
Intentional deviations: existing string-title native Button and proposed native
disabled state only; native appearances/feedback, finite explicit geometry and
unadmitted Widget-child/Material style/focus/animation semantics remain explicit.

Review checks: local Markdown links, exact upstream inventory coverage,
whitespace and entry-state preservation are checked for this record. No
production code, tests, exports, hosts, engine, ABI, dependencies or existing
evidence are modified. No acceptance/probe programme is rerun. The pending
AppBar/motion records, `.gitignore`, HEAD and index are preserved. Of 2,149
entry-hashed files, 2,148 match; the ignored concurrent navigation demo's
`example/navigation/lib/src/pages/auth/signup/signup.page.dart` changed during
the investigation. This task did not edit, incorporate or revert that change.
New file remains uncommitted; stop for owner review.
