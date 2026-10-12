# Stage 2 screen composition architecture review

**Status: informational owner review; AppBar recommendation BLOCKED by retained-child
geometry/fitting. Implementation is not approved.**

The 2026-10-11 project-owner **single AppBar** decision supersedes the prior
String/item and NativeAppBar/NativeAppBarAction recommendations. The current
[API/ownership gate](stage_2_native_app_bar_api_preimplementation.md) contains the
complete pinned audit, bounded native probes and exact unresolved contract.
Historical accepted evidence and unrelated candidates below remain unchanged.

Reviewed 2026-10-11 on `phase/15-theme-adaptive-design`, at checkpoint
`f8d944a98ded8e5f46eae1cd2f0918b5bd11a6b5`. This is an informational,
documentation-only review under the [pre-implementation gate](../PRE_IMPLEMENTATION_GATE.md).
It neither changes accepted contracts nor assigns another numbered subphase.

Evidence labels used throughout:

- **Platform:** verified primary platform documentation or public platform source.
- **Repository:** inspected current Natively implementation; availability is not acceptance.
- **Accepted:** existing accepted project contract or completed evidence.
- **Recommendation:** proposed mapping or inference, requiring owner review.
- **Probe:** a specific unresolved empirical question; none ran during the original review. The subsequent AppBar gate records disposable native probes separately.

## 1. Executive findings

**Accepted / Repository:** Natively already has optional generic Scaffold slots,
both body-extension flags, floating content, retained native controls, ordered
projection, route-local environment, native page/sheet presentation and scoped
retirement. Body extension does **not** depend on introducing native chrome: that
contract is already complete for the approved experimental scope. Native bar,
menu, alert and tab-controller widget mappings are missing.

**Platform:** A standalone UIKit navigation bar and Android Toolbar can be controls
within an existing slot. A controller-owned navigation bar, UITabBarController,
popover or DialogFragment has additional container/presentation responsibilities.
Treating all of these as ordinary children would lose those responsibilities.
Sources and qualifications are in Sections 3–4.

**Recommendation:** First resolve a single native **AppBar** with nullable
Widget title/actions and a nullable finite-height policy, placed in Scaffold.appBar.
Its existing Text/Button Elements and views must remain mounted while native
item hosts own internal layout. The mapping is **BLOCKED**, not an ordinary
leaf-factory addition. Keep the iOS controller bar hidden. Separately, the
previously reviewed flat **MenuButton** remains a later candidate with its own
unresolved dismissal contract; this correction does not begin that investigation.
Neither capability requires a new navigation owner or the other's implementation.

**Recommendation:** Defer controller-integrated headers/toolbars, retained tab
branches, arbitrary popovers, modal alerts and general coordinated overlays until
their exact ownership contracts are approved. Existing in-tree visual layers
need no new owner or public Overlay API. Do not add a global overlay coordinator.

**Accepted:** [ADR-0036](../adr/0036-ios-keyboard-following-geometry.md) remains
**Proposed/BLOCKED**. Keyboard animation, focus-commit ordering and actual-hidden
scroll cleanup cannot be assumed available to either candidate. Root NATE v3
192 bytes, route NATE v2 176 bytes, mutation ABI v5 and
`Rebuild → Layout → Materialise → Commit` remain unchanged.

## 2. Current implemented ownership and capability inventory

**Repository**, with acceptance qualified in the final column:

| Responsibility | Actual owner / extension point | Current capability and boundary |
|---|---|---|
| Screen slots | [scaffold.dart](../../packages/natively_widgets/lib/src/scaffold.dart): `Scaffold`, `_ScaffoldSlotsElement`, `_ScaffoldBody`, `_ScaffoldBar`, `_ScaffoldFloatingAction` | Experimental/accepted: generic `Widget?` appBar, bottomNavigationBar and action; body optional. No native bar inference or route requirement. |
| Measured allocation | [multi_child_layout_node.dart](../../packages/natively_layout/lib/src/multi_child_layout_node.dart): `MultiChildLayoutNode.measuredSlots`, `performLayout`; [layout_owner.dart](../../packages/natively_layout/lib/src/layout_owner.dart): `LayoutOwner` | Bars measured before body under current finite local constraints; Dart owns rectangles and overflow diagnostics. |
| Measured descendant configuration | `scaffold.dart`: `_configureBody`, `_ScaffoldBodyBoundaryElement.configure`; [multi_child_layout_widget.dart](../../packages/natively_widgets/lib/src/multi_child_layout_widget.dart): `MultiChildLayoutElement.configureChild`; [layout_element.dart](../../packages/natively_widgets/lib/src/layout_element.dart): `LayoutElement` attachment/invalidation | Accepted ADR-0035 scoped completion updates retained media consumers before body layout. No second rebuild/layout phase. |
| Media dependencies | [media_query.dart](../../packages/natively_widgets/lib/src/media_query.dart); [inherited_model.dart](../../packages/natively_framework/lib/src/inherited_model.dart); [inherited_widget.dart](../../packages/natively_framework/lib/src/inherited_widget.dart) | Aspect dependencies, residual padding/viewPadding/viewInsets, local transforms and root appearance provenance. No occupied-interior-region registry. |
| Theme and text | [native_theme.dart](../../packages/natively_widgets/lib/src/native_theme.dart): `Theme`, `ThemeData`; [text.dart](../../packages/natively_widgets/lib/src/text.dart), [text_style.dart](../../packages/natively_widgets/lib/src/text_style.dart) | Accepted experimental Theme/ThemeData; native text measurement and distinct metric/property invalidation. Bar-specific public styling is absent. |
| Native control identity | [native_control.dart](../../packages/natively_widgets/lib/src/native_control.dart): `NativeControlElement.mount/update/unmount`, `NativeControlRootElement` | Compatible updates retain Element/native ID; registry holds latest callbacks. Property, geometry and structure invalidation are distinct. |
| Measurement | [intrinsic_measurement.dart](../../packages/natively_layout/lib/src/intrinsic_measurement.dart): `IntrinsicMeasurementService`; [ffi_measurement_service.dart](../../packages/natively/lib/src/ffi_measurement_service.dart): `FfiMeasurementService` | Production measurement is **text**, not arbitrary native-control sizing. Arbitrary measurement properties fail. `NativeLeafLayoutNode` requires finite tight constraints. |
| Canonical transaction | [dirty_queue.dart](../../packages/natively_engine/lib/src/dirty_queue.dart): `ProductionDirtyQueue`; [engine.dart](../../packages/natively_engine/lib/src/engine.dart): `NativelyEngine`; [materializer.dart](../../packages/natively_engine/lib/src/materializer.dart) | Rebuild/layout precede platform-neutral materialisation and one commit. ADR-0035 work remains transaction/scoped; failure must prevent stale publication. |
| Native creation/update | [NativelyIosHost.swift](../../native/ios/Sources/NativelyIos/NativelyIosHost.swift): `createPlatformView`, `applyDecodedMutations`; [NativelyAndroidHost.kt](../../native/android/src/main/kotlin/com/natively/android/NativelyAndroidHost.kt): `createPlatformView`, `applyMutations`, `isSupportedViewType`, `isValidEventForType` | Text/editing/button/container/scroll mappings and retained frame/property updates. No toolbar/tab/menu/alert mapping. Host validation must admit a mapping explicitly; an arbitrary type name is not sufficient. |
| Projection and stacking | `NativeControlRootElement.materialize`; [stack.dart](../../packages/natively_widgets/lib/src/stack.dart): `StackElement`, `Positioned` | Virtual unclipped Stack, optional native clipping container, ordered UIKit insertion/Android addView. Navigation owns presentation-root parent edges separately. |
| Touch and accessibility | [NativelyViewGroup.kt](../../native/android/src/main/kotlin/com/natively/android/NativelyViewGroup.kt): `dispatchTouchEvent`; [NativelyRouteFragment.kt](../../native/android/src/main/kotlin/com/natively/android/NativelyRouteFragment.kt): `setCoveredByPresentation`; iOS host `PublicationHitShield` and native controller presentation | Android explicitly blocks covered-page input/focus/accessibility; iOS publication shielding excludes held content and UIKit owns presentation coverage. Dart action delivery also checks route activity. Transparent native containers do not imply touch passthrough or a modal barrier. |
| Page identity/results | [navigator.dart](../../packages/natively_widgets/lib/src/navigation/navigator.dart), [router.dart](../../packages/natively_widgets/lib/src/navigation/router.dart), [transaction.dart](../../packages/natively_widgets/lib/src/navigation/transaction.dart) | Accepted logical route lifetime, presentation identity, settlement and results; no tab-branch or general popup/alert topology. |
| Measured page content | [presentation_root.dart](../../packages/natively_widgets/lib/src/navigation/presentation_root.dart): `NavigationPresentationRoot` | Native-measured finite route viewport becomes Dart constraints/media. Root-device geometry cannot substitute for a smaller presentation. |
| iOS navigation/back | [NativelyPageNavigation.swift](../../native/ios/Sources/NativelyIos/NativelyPageNavigation.swift): initializer, `setInteractiveBackEnabled`, `eligiblePagePop`, `accessibilityPageBack`, `retire`; `NativelyRouteViewController` | Contained UINavigationController, bar hidden; built-in/native no-chrome edge/content-pop selection under ADR-0024. Modal presentation and native controller lifecycle remain platform-owned. |
| Android navigation/back | [NativelyPageNavigation.kt](../../native/android/src/main/kotlin/com/natively/android/NativelyPageNavigation.kt); host `refreshPrimaryNavigationOwner` | Existing FragmentManager scope and primary-navigation projection select the active back owner. Do not install a toolbar-owned back stack/dispatcher. |
| Native sheets | iOS page owner; [NativelySheetFragment.kt](../../native/android/src/main/kotlin/com/natively/android/NativelySheetFragment.kt) | Accepted native route sheets. Android DialogFragment/ComponentDialog and Material BottomSheetBehavior own sheet interaction; API 34+ native predictive callbacks, older dispatcher path. This is not an arbitrary dialog API. |
| Coverage/action delivery | [activity.dart](../../packages/natively_widgets/lib/src/navigation/activity.dart): `NavigationActivity`; root `dispatchEvent` | `onPressed`/`onTap` check current route activity; other new user-action event names would require the same policy. Generic callback transport alone does not guarantee exclusion. |
| Retirement/reload/restart | Native page `retire`, Dart Navigator retirement leases; [RUNTIME_LIFECYCLE.md](../RUNTIME_LIFECYCLE.md) | Accepted scoped native release, compatible reload identity and full restart reset. No accepted independent transient-overlay retirement/restoration contract. |

**Accepted:** Relevant authority is [ADR-0001](../adr/0001-layout-in-dart-no-yoga.md),
[ADR-0003](../adr/0003-single-mutation-pipeline.md),
[ADR-0007](../adr/0007-native-animation-execution.md),
[ADR-0012](../adr/0012-native-text-measurement-and-styling.md),
[ADR-0014](../adr/0014-stack-layout-and-parent-data.md),
[ADR-0015](../adr/0015-box-decoration-and-container-composition.md),
[ADR-0016](../adr/0016-environment-viewport-insets-and-directionality.md),
[ADR-0017](../adr/0017-native-backed-scrolling.md),
[ADR-0023](../adr/0023-native-navigation-and-routing.md),
[ADR-0024](../adr/0024-ios-no-chrome-interactive-page-pop.md),
[ADR-0025](../adr/0025-scoped-navigator-retirement.md) and
[ADR-0035](../adr/0035-layout-local-descendant-configuration.md).

## 3. Verified UIKit contracts

**Platform:** [UINavigationController](https://developer.apple.com/documentation/uikit/uinavigationcontroller)
owns its controller stack, navigation bar, optional toolbar and navigation
transitions. Its bar's frame/delegate are not application layout extension
points. [UINavigationBar](https://developer.apple.com/documentation/uikit/uinavigationbar)
also supports standalone embedding. Content is configured using
[UINavigationItem](https://developer.apple.com/documentation/uikit/uinavigationitem)
and [UIBarButtonItem](https://developer.apple.com/documentation/uikit/uibarbuttonitem),
rather than arbitrary insertion of widget subviews. A standalone bar's item
stack is distinct from a controller stack.

**Recommendation:** A slot control must keep one navigation item, with no pushed
item history, inferred back button or delegate replacement on the existing
navigation controller. A true native route header must instead extend that
existing controller owner and revisit ADR-0024 visibility/gesture selection.

**Platform:** [UIToolbar](https://developer.apple.com/documentation/uikit/uitoolbar)
is an action bar; [UITabBar](https://developer.apple.com/documentation/uikit/uitabbar)
is a selection control and supports standalone use. Neither alone owns retained
application destinations. [UITabBarController](https://developer.apple.com/documentation/uikit/uitabbarcontroller)
owns selected child-controller presentation; its navigation/More/adaptive
behaviour cannot be obtained by replacing a bottom widget.

**Platform / Recommendation:** Current toolbar documentation specifically directs
controller-presented applications to `UIViewController.toolbarItems` for system
transitions when using the current glass presentation. That makes a directly
embedded bottom UIToolbar a poor first cross-platform promise under Natively's
UINavigationController. Leave this integration separate. System-drawn current
appearance is platform behaviour; no custom Liquid Glass implementation is proposed.

**Platform:** [UIView.safeAreaInsets](https://developer.apple.com/documentation/uikit/uiview/safeareainsets)
and [additionalSafeAreaInsets](https://developer.apple.com/documentation/uikit/uiviewcontroller/additionalsafeareainsets)
reflect container/visible-view geometry. Descendant residuals depend on placement.
Do not add controller safe insets for a slot already allocated in Dart. Appearance
objects such as [UIBarAppearance](https://developer.apple.com/documentation/uikit/uibarappearance)
permit scoped configuration; global appearance proxies would cross widget scopes.
Current bar documentation discourages overriding system glass backgrounds.

**Repository / Platform:** [Package.swift](../../native/ios/Package.swift) declares
iOS 16 for the native package; the example
[project.pbxproj](../../examples/counter/ios/Runner.xcodeproj/project.pbxproj)
still contains deployment target 15.0. This existing metadata discrepancy is not
resolved here. Base navigation/bar/item APIs predate either floor; safe-area APIs
are iOS 11+, appearance objects iOS 13+, UIButton menus/primary menu action iOS
14+. No recommendation requires a floor increase or iOS 26-only public API.
Do not claim iOS 15 package coverage from the example setting.

**Platform:** [UIPopoverPresentationController](https://developer.apple.com/documentation/uikit/uipopoverpresentationcontroller)
(iOS 8+) is created by UIKit for a presented popover controller. `sourceView`/
`sourceRect` or a bar item anchor, presentation margins, optional passthrough
views and compact-size adaptation are presentation contracts. It is not a
general Stack portal. [UIAlertController](https://developer.apple.com/documentation/uikit/uialertcontroller)
(iOS 8+) provides native modal alert/action presentation, not a freely laid-out
custom widget container.

**Platform:** A narrower menu can use [UIButton.menu](https://developer.apple.com/documentation/uikit/uibutton/menu),
[showsMenuAsPrimaryAction](https://developer.apple.com/documentation/uikit/uicontrol/showsmenuasprimaryaction)
and UIActions. The public [contextMenuInteraction](https://developer.apple.com/documentation/uikit/uicontrol/contextmenuinteraction)
and [dismissMenu()](https://developer.apple.com/documentation/uikit/uicontextmenuinteraction/dismissmenu())
provide an explicit dismissal path. No private menu-window access is needed.
Native animations, placement and accessibility remain UIKit-owned.

## 4. Verified Android contracts

**Platform:** [Android's app-bar guide](https://developer.android.com/develop/ui/views/components/appbar)
and [AndroidX Toolbar](https://developer.android.com/reference/androidx/appcompat/widget/Toolbar)
distinguish a view embedded in an application hierarchy from an Activity action
bar installed with `setSupportActionBar`. Toolbar owns title/menu/internal content
layout; its content insets are not system WindowInsets. Embedding it need not
make it an Activity navigation owner.

**Repository:** [MainActivity.kt](../../examples/counter/android/app/src/main/kotlin/com/natively/counter/MainActivity.kt)
uses FragmentActivity, not AppCompatActivity. [build.gradle.kts](../../examples/counter/android/app/build.gradle.kts)
already pins Activity 1.10.1, Fragment 1.9.1, Transition 1.5.1 and Material 1.13.0.
The cached Material 1.13.0 POM includes AppCompat 1.7.0 transitively. No additional
library is demonstrated necessary. The configured Flutter Zero `FlutterExtension.kt`
resolves minSdk 24, compileSdk/targetSdk 36; these values are delegated in the
example Gradle file. They are the inspected runtime configuration, not new floors.

**Platform / Repository:** [MaterialToolbar](https://developer.android.com/reference/com/google/android/material/appbar/MaterialToolbar)
adds Material appearance features. Material availability does not establish
theme compatibility: the example [day styles](../../examples/counter/android/app/src/main/res/values/styles.xml)
and [night styles](../../examples/counter/android/app/src/main/res/values-night/styles.xml)
use framework NoTitleBar themes, not Theme.AppCompat/Theme.MaterialComponents.
**Recommendation:** First use AppCompat Toolbar with a locally scoped compatible
theme via [ContextThemeWrapper](https://developer.android.com/reference/androidx/appcompat/view/ContextThemeWrapper),
selected from effective application brightness. Do not replace the Activity or
global theme. Construction/appearance on that context is an admission check;
MaterialToolbar and extensive style-token mapping remain deferred.

**Platform:** [NavigationBarView](https://developer.android.com/reference/com/google/android/material/navigation/NavigationBarView)
provides selection/reselection/menu semantics; BottomNavigationView and
[NavigationRailView](https://developer.android.com/reference/com/google/android/material/navigationrail/NavigationRailView)
are native visual controls. They do not retain Fragment branches or choose their
back-stack identity automatically. Adaptive bar/rail changes require a separately
specified selection and layout policy, rather than a new native navigation stack.

**Platform:** Pinned [Material 1.13.0 bottom-navigation documentation](https://github.com/material-components/material-components-android/blob/1.13.0/docs/components/BottomNavigation.md)
describes five items, while its [public source](https://github.com/material-components/material-components-android/blob/1.13.0/lib/java/com/google/android/material/bottomnavigation/BottomNavigationView.java)
sets `MAX_ITEM_COUNT = 6`. Do not freeze a public count from the prose. The same
source automatically adds bottom/start/end window insets and consumes touches
over the bar. These are concrete obstacles to treating it as an unqualified
generic bottom child. A future mapping must report its actual occupied rectangle
and choose one inset owner before admission.

**Platform:** [Edge-to-edge guidance](https://developer.android.com/develop/ui/views/layout/edge-to-edge)
separates system-bar, cutout, gesture and IME insets; some Material views handle
insets automatically. Sibling dispatch after consumption differs on API 29 and
earlier. **Recommendation:** Do not copy native automatic padding into an already
consumed Dart rectangle or globally consume WindowInsets to fix one control.
Preserve the existing host sampling and route-local transformation.

**Platform:** [PopupMenu](https://developer.android.com/reference/android/widget/PopupMenu)
(API 11+) provides native anchored menu selection/dismissal. General
[PopupWindow](https://developer.android.com/reference/android/widget/PopupWindow)
has separate focus, outside-touch, input-method and touch-modal policies;
`setTouchModal` is API 29+, so arbitrary passthrough cannot be promised uniformly
at minSdk 24. [DialogFragment](https://developer.android.com/guide/fragments/dialogs)
owns dialog lifecycle and cancel/dismiss callbacks; a parent's child
FragmentManager supplies scoped restoration. Its automatic restoration must not
reopen stale Dart presentations or settle a result twice.

## 5. Lessons from existing frameworks

**Platform precedent:** [React Native Screens](https://github.com/software-mansion/react-native-screens)
exposes native containers; its native-stack uses UINavigationController and
Fragments. Its optional freezing/attachment policies and FullWindowOverlay are
framework-specific features, not universal platform requirements. Natively
already has retained Elements and native containers; adding Screens or a
window-wide overlay layer would duplicate existing responsibilities.

**Platform precedent:** [React Navigation native-stack](https://reactnavigation.org/docs/native-stack-navigator/)
and [Expo Router Stack](https://docs.expo.dev/router/advanced/stack/)
associate native-header configuration with native screens. Large-title/search
integration also couples to scroll inset behaviour. **Recommendation:** Reuse
the lesson of route-scoped header configuration for a future controller header;
do not import their header option catalogue, retained-tab policy or automatic
scroll insets into the current Scaffold. ADR-0017's scroll ownership still applies.

**Accepted baseline / Repository audit:** The
[compatibility baseline](../COMPATIBILITY_BASELINE.md) pins Flutter **3.47.2 /
Dart 3.13.2**. The inspected local oracle at
`/tmp/natively-phase15-flutter-oracle` is revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`; the runtime substrate is separate
and is not the conformance oracle.

**Platform precedent:** Pinned [Scaffold](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/scaffold.dart)
allocates generic bottom-navigation content without an implicit SafeArea; its
body constraints/`_BodyBuilder` carry measured bar exclusions and extension
padding. Natively already implements its admitted common semantics through
ADR-0035. No Flutter render object or builder lifecycle should be added.

**Platform precedent:** Pinned [Overlay](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/widgets/overlay.dart)
is an ordered widget-entry composition mechanism. OverlayEntry's `opaque` and
`maintainState` affect building/retention, not an automatic native modal barrier;
entry removal/disposal and portal scope differ. Pinned
[Navigator](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/widgets/navigator.dart)
uses those entries for Flutter-rendered routes. **Recommendation:** Borrow explicit
ordering/scope/cleanup requirements, not a second route rendering implementation.
No Overlay, OverlayEntry or OverlayPortal API is proposed for admission here.

## 6. Native chrome options and ownership risks

| Capability | Existing-owner composition | Page-owner integration | Decision / risk |
|---|---|---|---|
| Title/action top bar | **Platform / Recommendation:** standalone UINavigationBar with one item; Toolbar in appBar slot with retained native child hosting conditional on the API/ownership gate | **Repository:** would instead configure existing UINavigationController/controller navigation item and Android route header | Recommend explicit slot capability first; native control internals own title/actions. No automatic back, large-title collapse or controller bar visibility change. |
| Native route back header | **Recommendation:** an application callback button is possible, but cannot claim controller-native back transitions/history | **Accepted / Recommendation:** existing page owner must configure visible controller bar and existing Android back admission; revise ADR-0024 deliberately | Deferred. Never turn standalone item push/pop into parallel route history. Requires architectural approval. |
| Bottom action toolbar | **Platform:** native action control exists; current UIKit guidance qualifies embedding under UINavigationController | **Recommendation:** controller toolbarItems, page transitions and occupied region would use existing owner | Defer until controller integration is approved; do not silently change generic bottomNavigationBar. |
| Bottom destination selector | **Platform:** UITabBar / BottomNavigationView can report selection | **Recommendation:** application-controlled selected ID can initially remain application state; a full tab container needs route/branch policy | A selector is not a retained-tab shell. Future native measurement, inset, item/image and selection API approval needed; not in the two recommended slices. |
| Retained tabs and nested stacks | **Repository:** no accepted branch-selection/restoration owner; hiding a Stack branch is insufficient | **Platform / Recommendation:** UITabBarController and existing Fragment scopes could provide container primitives, but their hierarchy/active owner needs an ADR | BLOCKED on ownership, active back target, branch retention, results and restoration contract. Never treat deselection as route retirement. |
| Rail/adaptive navigation | **Platform:** Android rail exists; no shared UIKit rail contract has been admitted | **Recommendation:** must preserve selected identity across visual substitution and define actual local occupied side region | Deferred; no speculative cross-platform adaptive policy or Stage 3 component catalogue. |

**Recommendation:** Native chrome remains opt-in widget or page configuration.
Custom application bars continue to work. A future controller-owned bar cannot
also be independently framed as a Scaffold child: either the measured route
viewport/safe area already excludes it, or one explicit local occupied-region
mapping accounts for it. Never subtract it in both owners.

## 7. Overlay classifications and ownership risks

The following is an ownership analysis, **not** an admitted overlay API.

| Category | Configuration / native owner and container | Order, input, dismissal/back | Geometry, focus/accessibility, cleanup/results |
|---|---|---|---|
| **A. In-tree visual layers** | **Repository:** keyed widgets/Elements in existing Stack/Positioned; native children in the same presentation root, optionally a clipping container | Native child order determines local layering. A layer inside Scaffold body remains beneath later slot bars; a Stack around Scaffold can layer over it within that page. No automatic outside dismissal, back interception or passthrough contract. | Dart uses measured local constraints and explicitly chosen media/SafeArea. Native focus/IME/accessibility remain ordinary view behaviour. Unmount/route retirement removes normal descendants; State follows existing reconciliation. No separate result/restoration lifecycle. Already sufficient for badges and bounded nonmodal floating visuals. |
| **B. Anchored transient content** | **Platform / Recommendation:** stable native anchor ID plus immutable items; UIButton menu / PopupMenu for a flat menu. Arbitrary content needs UIKit popover presenter or explicitly configured PopupWindow, not generic native child insertion | Native transient presentation is above its anchor page; native outside/back dismissal precedes page back. Passthrough and compact adaptation vary. Dismiss/cancel on anchor removal or route coverage rather than draw above an unrelated sheet. | Anchor bounds must come from actual retained view in its presentation space, including scrolling. Native API chooses placement/keyboard/accessibility interaction. Dismiss through public APIs before native release; callback checks current anchor/item/page activity. Selection settles once; cancellation cannot pop a route. No automatic restart/process restoration is proposed. Arbitrary popover/tooltip contract deferred. |
| **C. Modal dialogs/alerts** | **Platform:** UIAlertController with current presenter; DialogFragment under owning route's FragmentManager. **Repository:** existing native route sheet is separately accepted, not an alert implementation | Platform modal window/controller owns blocking, outside/cancel policy, accessibility isolation and back/dismiss animation. Existing terminal modal/sheet topology cannot silently become an arbitrary additional modal stack | Native presentation defines safe area/keyboard/content constraints. Covered-page input/focus/accessibility exclusion, native dismissal completion, result cancellation and restoration must join existing page lifetime/retirement. Return must not replay stale focus or reopen keyboard. Deferred and BLOCKED on an approved presentation mapping. |
| **D. Route-coordinated overlays** | **Recommendation:** association uses existing navigator/route lifetime/presentation identity; visual child uses A, anchored control uses B, modal presentation uses C | Must be below another route's sheet/modal and inactive when parent is covered. Page-wide ordering is not window-wide ordering. Native owner controls active interactions/back; no extra global back dispatcher | Cleanup must finish before ADR-0025 native release; replace/cancel/reload/restart must not target stale lifetime or double-settle. Existing page owners are the extension point. Cross-root portals, new modal topology and transient restoration require a narrow approved contract; no universal coordinator is established necessary. |

**Repository / Recommendation:** Native insertion order alone cannot guarantee a
modal barrier, screen-reader focus trap, outside-tap handling or transparency
passthrough. A clipped Stack changes wrapper projection; do not promise identical
native wrapper identity when changing clipping topology. Compatible ordinary
child identities remain governed by existing reconciliation.

**Probe:** Before a menu slice, a single retained native-button check per platform
must answer whether dismissing an open menu on page coverage/anchor removal leaves
an active transient interaction, and when it is safe to release the anchor.
UIKit exposes dismissal but documents no cross-platform completion equivalence.
Do not invent a global queue/epoch to hide uncertainty. If native dismissal needs
asynchronous retention, extend the existing scoped retirement lease only after
architectural approval. Arbitrary modal/compact-popover probes are unnecessary
until those separate capabilities are selected.

## 8. Interaction with accepted Scaffold and navigation behaviour

**Accepted / Repository:** The current finite local geometry is:

```text
H = current measured local height
T = measured top slot outer height, including its explicit composition
D = measured bottom slot outer height; no implicit bottom SafeArea
K = resize ? local viewInsets.bottom : 0
E = max(0, H - max(K, D))
bottom bar ends at H; ordinary fitting rectangle is [H-D, H]
body top = 0 when extendBodyBehindAppBar and a top slot are present, else T
body end = H when extendBody and a bottom slot are present and K <= D, else E
floating-action pocket ends at unextended E
```

The fitting qualification matters: existing finite-shortage overflow diagnostics
remain. Current [15E geometry/media examples](phase_15e_bottom_body_extension_preimplementation.md)
define shortage, overrides, consumed ancestor insets and absent/zero slots.
Do not assume `padding = max(viewPadding-viewInsets,0)` after local overrides.

**Accepted:** Top slot composition currently avoids top/side safe edges. Bottom
slot media removes top padding, retains residual bottom information and restores
bottom viewPadding as padding for resize=false while IME is present. Body removes
only accounted slot padding and resized bottom obstruction; independent extension
synthesis uses measured T/D and residual padding. Action media is captured before
bottom synthesis. Appearance provenance survives all transforms. Explicit SafeArea
and automatic ListView/GridView padding remain distinct consumers.

**Recommendation:** The first bar control consumes **no additional system inset**
inside the already transformed top slot. It uses finite width and declared content
height; slot measurement supplies T. With extension, synthetic top padding reports
that actual occupied outer height through ADR-0035, even for a retained const body.
No new native geometry channel is needed for this rectangle. Translucency must
remain native appearance; no cross-platform blur/opacity emulation is promised.

**Accepted / Recommendation:** Interior transient menus are not edge insets.
Do not encode a popup rectangle as MediaQuery padding/viewInsets. Native menu
placement handles its own transient surface; any future custom overlay requiring
focused-field reveal around arbitrary interior occlusion needs a separately
approved contract. Current focus/scroll limitations remain; automatic scroll
padding alone is not a new generic-bar-aware focus guarantee.

**Accepted:** Navigator owns pages/results/back, Scaffold owns slot allocation,
native owners manage transitions/gestures, and route roots carry measured
presentation coordinates. A smaller sheet must use its actual local viewport,
not device H or root safe insets. Toolbar actions do not automatically issue a
navigation command. A native menu cannot install a competing route back handler.

**Accepted:** Reuse [15A](phase_15a_theme_foundation_preimplementation.md),
[15B](phase_15b_scaffold_preimplementation.md),
[15C evidence](phase_15c_evidence/README.md),
[15D evidence](phase_15d_evidence/README.md),
[accepted keyboard policy](phase_15_scaffold_bottom_bar_keyboard_policy_preimplementation.md)
and [keyboard evidence](phase_15_scaffold_keyboard_policy_evidence/README.md),
and [15E evidence](phase_15e_evidence/README.md). The latter records 211 distinct
affected Dart cases and Android 1 test / 0 failures / 28.289 seconds / 17
checkpoints / API 36, alongside independent iOS and pinned Flutter results.
These are preserved passes, not runs performed for this review. Older
above-keyboard/implicit-bottom-SafeArea records describe superseded history.
Historical API 37 ANR and nonfatal shrinking-sheet overflow remain separate;
physical/all-version coverage is not claimed.

## 9. Architecture comparison and rejected alternatives

**Recommendation**, grounded in the owners/platform contracts above:

| Option | Fidelity / lifecycle / identity | Cost, overhead and testability | Appropriate use |
|---|---|---|---|
| Extend native-backed widget composition | Native primitive interaction/internal appearance, existing key/Element/node identity; declared Dart rectangle. Does not acquire controller chrome transitions or modal lifecycle | One native control plus native item objects, ordinary property/event updates, no additional scheduler/crossing per frame. Deterministic projection plus public native testing | Standalone AppBar; flat anchor menu after cleanup approval; existing in-tree layers |
| Extend existing page/presentation owner | Native container transitions/back/coverage, existing logical lifetime; requires an explicit occupied-region/visibility contract | Greater coupling to presentation/root readiness and retirement; targeted native lifecycle tests required. No duplicate stack | Real route header/toolbar, modal alert/popover, retained branch container after ADR |
| Narrow existing-owner extension | AppBar needs explicit retained-child item roles and inner geometry authority; transient controls separately need approved lifetime | Item hosting must preserve ordinary Elements/registry; no competing public action records or global ordering graph | AppBar adapter/model/host mapping after its blocker; MenuItem configuration and any proven dismissal extension remain separate |

Rejected: a controller-created bar also framed as a Scaffold child; a native item
stack mirroring Navigator; a second tab route stack; always creating a popup
window for visual layers; rendering native alerts in Dart Stack; globally
consuming native insets; inferring modal behaviour from transparency; replacing
platform transitions with Dart animation; measuring chrome through a text-only
wire payload; guessed native heights followed by post-commit correction; and a
universal overlay scheduler/registry before a specific missing requirement exists.

**Recommendation:** A nullable toolbarHeight can resolve to a finite Dart
allocation; it cannot establish native fitting. General intrinsic chrome sizing
is not supplied by the text measurement service. For retained AppBar children,
current materialisation and both NativeDiffer paths always require/send Dart
frames; native title/action hosts need an explicit inner geometry/parent mapping.
Existing wire scalar properties may carry role configuration, but this does not
prove ABI-v5 frame semantics are already sufficient. Resolve the precise model/
adapter/validator boundary before an ADR or implementation. No NATE or ABI change
is authorised. Candidate 2's prior flat-item transport finding remains separate.

## 10. Recommended minimal slices and their ordering

### Candidate 1 — single AppBar with retained native child hosting

**Recommendation: first useful target, currently BLOCKED.** The owner has settled
the public name: only AppBar, with no NativeAppBar/NativeAppBarAction or future
competing bar. Proposed constructor and usage, **not declarations or exports**:

```dart
// AppBar({Key? key, Widget? title,
//   List<Widget>? actions, double? toolbarHeight})
Scaffold(
  appBar: AppBar(
    title: const Text('Details'),
    actions: [Button(title: 'Save', onPressed: save)],
  ),
  body: const DetailsBody(),
);
```

**Recommendation:** Null title has no child; null/empty actions has none.
Initially target direct plain Text plus zero/one existing Button, retaining all
child configuration, native IDs, keyed reconciliation and latest callbacks.
Reject other compositions before materialisation until their retained-child
mapping is verified. Future icons, leading, richer content and multiple actions
extend this same API. Nullable toolbarHeight proposes explicit finite-positive
height or Dart allocation 56; ThemeData has no height/AppBarTheme token. This is
an allocation policy, not a universal native fit. No PreferredSize protocol is
added; the accepted Scaffold measures its Widget slot.

**Platform / Recommendation:** A registered UILabel may be UINavigationItem.titleView;
a registered UIButton may be UIBarButtonItem.customView and handles its own action.
Android's registered TextView may be a Toolbar custom child; registered Button
may be an inline MenuItem.actionView with Toolbar-owned layout parameters.
Use public native hosting and local AppCompat theming. Never flatten Widget
fields, reparent behind materialisation, install an Activity action bar, show
controller chrome or acquire back/overflow lifecycle.

**Repository blocker:** NativeControlRoot._node/_elementFrame and NativeDiffer
currently impose resolved Dart frames on every child; Button's native leaf
requires tight constraints. Neither a type check nor MultiChildLayoutElement's
keyed reconciliation changes that ownership. A private retained-child adapter
must extend the existing native model/host boundary explicitly for logical
item roles, native inner measurement/frames, validated batch ordering and cleanup.
No source-level mapping is safely established yet. Keep one canonical transaction.

**Probe evidence:** The linked gate's UIKit flow retains bar/item/title/button
objects through updates and real taps, but 42-point text in a 56-high allocation
escapes the outer rectangle and immediate detached-child release was not proved.
Android evidence and locally scoped appearance limitations are recorded there.
These disposable controls are not Natively runtime acceptance or blanket fitting
approval. No further acceptance programme runs until the contract is resolved.

**Flutter API verified:** The [complete 34-entry pinned inventory and preferred-size
contracts](stage_2_native_app_bar_api_preimplementation.md#2-pinned-flutter-contract-and-complete-inventory)
classify the four proposed members and all remaining entries. **Baseline:**
Flutter 3.47.2 / Dart 3.13.2, revision d3b14c876900e553bc736ca19295fc09e3853e8e.
**Intentional limitations:** bounded mounted Text/Button subset, native title/
item placement/appearance/accessibility, no inferred back, no AppBarTheme/Material
styling or PreferredSize protocol. Constructor types remain Widget?/List<Widget>?/
double?; broader Widget acceptance is deferred, not silently emulated.

**Superseded history:** This review originally proposed required String title,
required toolbarHeight and AppBarAction records. The subsequent gate recommended
NativeAppBar/NativeAppBarAction to distinguish records from mounted Widgets.
Both avoided an unresolved native child-layout boundary; the owner rejected the
two-public-bar remedy. [Historical rationale](stage_2_native_app_bar_api_preimplementation.md#9-superseded-recommendation-history)
is preserved. No accepted Scaffold/navigation evidence is replaced.

### Candidate 2 — flat native MenuButton anchored to its retained control

**Recommendation:** Consider separately after the first review/acceptance boundary,
because it introduces transient interaction cleanup rather than structural chrome.
Proposed exact signature inventory:

```dart
// Proposals only:
// MenuButton({Key? key, required String title, required List<MenuItem> items,
//   required void Function(String id) onSelected})
// MenuItem({required String id, required String title})

SizedBox(
  width: 120,
  height: 44,
  child: MenuButton(
    title: 'Actions',
    items: const [MenuItem(id: 'share', title: 'Share')],
    onSelected: selectAction,
  ),
);
```

**Recommendation:** Nonempty immutable flat items, unique nonempty IDs, title-only
enabled items; no size default (existing finite-tight native-control contract).
Selection returns the ID once; dismissal returns no selection and creates no
Navigator result. No persistent selected state, open-controller API, arbitrary
widget content, icons, nesting, tooltip, custom outside/back policy or restoration.
This is a Natively-specific menu contract, not Flutter PopupMenuButton or a new
adaptive Button/rich-content Stage 3 implementation.

**Platform / Recommendation:** UIKit UIButton/UIMenu/UIAction with primary menu
action; Android Button + PopupMenu. Reuse native control identity, validated
properties, latest callback registry and current page-activity gate. Native
platform chooses placement, dismissal, accessibility, focus and animation. A
popup does not change Scaffold constraints/media or consume another safe edge.
No new dependency or window-wide rendering owner is needed.

**Recommendation:** The minimum missing mechanism is a control-scoped native
transient reference plus dismissal on anchor removal, page coverage and reset,
using existing host/page lifecycle extension points. Selection must revalidate
item ID and active route at delivery; a new `onSelected` event needs explicit
activity gating since only onPressed/onTap currently receive it automatically.
Never replace UIKit's menu delegate or Android page back callbacks. Compatible
widget updates retain anchor identity; cancel an open obsolete item set rather
than replay stale selection/configuration into an active menu.

**BLOCKED for implementation:** A narrow native-interaction/retirement ADR and
the bounded Section 7 dismissal check must establish whether existing release
timing suffices. No extra transaction epoch/scheduler is justified yet. The public
signatures/cancellation policy require separate approval. Existing wire types
can describe items and IDs; validation/event semantics still need tests. Flutter
PopupMenuButton, MenuAnchor and general Overlay remain deferred to separately
audited native menu/popup contracts; their builder, geometry and interaction
catalogues are not promised by MenuButton.

## 11. Finite verification and acceptance strategy

**Historical review scope:** No simulator, native probe, production test or
completed acceptance programme ran during the original review. The subsequent
single-AppBar gate records bounded disposable native probes, not runtime
acceptance. Its [finite plan](stage_2_native_app_bar_api_preimplementation.md#7-finite-future-implementation-and-acceptance)
adds retained-child geometry/lifetime checks before any AppBar implementation.
After explicit slice approval, the following integration structure remains;
preserve accepted 15A–15E evidence where ownership/behaviour is unchanged.

| Requirement | Deterministic existing layer to extend | Genuine public-runtime evidence / stopping criterion |
|---|---|---|
| AppBar declared height, slot T, residual media and both body flags | `packages/natively_widgets/test/scaffold_test.dart`, `scaffold_body_extension_test.dart`, `scaffold_bottom_body_extension_test.dart`; independent fake leaf/expected rectangles | One fitting root and one smaller native sheet on each platform. Independently measure native bar frame, content/touch bounds and body media; no second safe inset. Stop if an undeclared region escapes the declared rectangle. |
| Bar/item properties, callbacks, identity and coverage | `packages/natively_widgets/test/native_controls_test.dart`, `navigation_environment_lifetime_test.dart`; assert minimal projection deltas/current callback/no inactive action | Native title/action updates, real action tap and covered-page rejection; retain bar/body/editor/scroll objects across update, push/pop and sheet return. No direct callback fixture in place of native input. |
| Native mapping and validator rejection | iOS `native/ios/Tests/NativelyIosTests/NativelyIosTests.swift`; Android `example/counter/android/app/src/test/kotlin/com/natively/android/NativelyAndroidHostTest.kt`, wire tests | Host-unit tests prove validation/property mapping, not screen interaction. Use actual runtime for appearance/measurement/input. Malformed/unknown IDs/types must fail before an unintended batch is applied. |
| Bar brightness, text scale, accessibility and local theme | Existing theme/media deterministic cases plus new control configuration cases | Same public flow: effective light/dark update, one larger text setting, accessible title/actions and native hit targets. Report fixed-height clipping/overflow limits honestly; require visible usable actions in the demo. No OS/version cross-product. |
| Keyboard and existing navigation integration | Reuse accepted geometry fixtures/ADR-0035 families; add only new bar projection cases | Same flow with full docked software keyboard and hide, real focus/scroll, one native page back and smaller sheet. Assert accepted E/bottom-bar/action behaviour and no new gesture owner. Do not require ADR-0036 motion. |
| Menu descriptors/selection/lifetime | `native_controls_test.dart`, existing navigation activity/retirement tests; duplicate IDs, current callback, stale item rejection, covered/released anchor, at-most-once selection | Separate approved menu flow on both platforms: open/select, outside cancel, native dismissal/back where platform offers it, page coverage/removal, keyboard-present anchor and sheet-local anchor. Assert next page back still belongs to Navigator; no orphan transient UI or stale callback. Stop at first cleanup failure. |
| Reload/restart and failed transaction | Existing engine dirty-queue/lifecycle, NativeControlRoot and navigation retirement test layers | Add affected deterministic cases: reload retains compatible anchor/bar State/ID; restart removes transient native resources and stale callbacks. No new native reload programme unless those cases reveal unproven native cleanup. Failure cannot commit stale geometry. |
| API/conformance and final gate | Complete pinned AppBar inventory above, [API_FIDELITY.md](../API_FIDELITY.md), [DEFINITION_OF_DONE.md](../DEFINITION_OF_DONE.md), architecture/hygiene/analysis/format/link checks | Use pinned Flutter oracle only for common admitted outer composition/height/media semantics; do not claim Material-title/action equivalence. Complete experimental supported-surface entries only after both native flows pass. |

**Recommendation:** The shared demo belongs in
[example/counter/lib/scaffold_demo.dart](../../examples/counter/lib/scaffold_demo.dart)
using dedicated widget classes. Extend the existing iOS mounted inspection in
[RunnerTests.swift](../../examples/counter/ios/RunnerTests/RunnerTests.swift) and
external-input [ControlTests.swift](../../tool/ios_navigation_control/ControlTests.swift);
Android evidence belongs in
[CounterAcceptanceTest.kt](../../examples/counter/android/app/src/androidTest/kotlin/com/natively/android/CounterAcceptanceTest.kt).
One bounded public flow per affected platform/slice is sufficient; recorded native
object inspection supplements genuine measured-uncovered taps/drags. Successful
builds or a native-only fixture do not prove the public capability.

**Recommendation:** Ordered work after approval: (1) settle public/native mapping
and any required ADR; (2) independent focused Dart/validator fixtures; (3) extend
existing widget/native control owners; (4) affected deterministic/conformance
checks; (5) shared public demo and one independent native flow per platform;
(6) final API audit, experimental classification and evidence manifest. For menu,
resolve scoped dismissal before step 3. Stop on new ownership, ABI/dependency
requirements, stale materialisation, unsafe release, identity loss or native
interaction conflict. Do not weaken assertions or add another lifecycle owner.

## 12. Exact project-owner decisions required

**Recommendation — decisions for review, no approval inferred:**

1. The single AppBar name is settled. Before public admission, resolve its
   retained title/action projection and inner geometry/fitting/lifetime contract
   in the exact existing owners identified by the API gate. The four proposed
   nullable members, direct Text/Button subset, default allocation 56 and native
   custom-title placement need bounded semantic approval after that resolution.
   Controller-native back/large titles remain outside the standalone candidate.
2. Only once the mapping is demonstrated, draft the narrow ownership/public API
   ADR for adapter/model/differ/host validation, local appearance and cleanup.
   It is not approval to ignore child SET_FRAME, use placeholder geometry,
   change the ABI, replace the Activity theme or introduce native height feedback.
3. Separately approve Candidate 2's MenuButton signatures, no-selection-on-cancel
   semantics and control/page-scoped dismissal contract. Its implementation
   remains **BLOCKED** until the release-timing question is resolved and any
   necessary narrow interaction/retirement ADR is accepted.
4. Before selecting controller headers, retained tabs or modal/portal overlays,
   approve their specific page/container/occupied-region/restoration mapping.
   These are deferred capabilities, not prerequisites imposed on Candidate 1.

**Repository finding:** iOS package/example floor metadata differs (16 versus
15). No automatic correction is authorised; any future lower-floor support claim
must resolve that discrepancy explicitly. This does not force a new floor for
the proposed primitives and is not permission for unrelated tooling work.

**Existing abstractions inspected:** Scaffold measured slots/body boundaries;
Stack/Positioned; NativeControl/NativeControlRoot; native host property/event
validators; LayoutOwner/ProductionDirtyQueue/NativelyEngine; inherited media;
text measurement; Navigator/Router/presentation roots/activity/retirement;
UIKit navigation controller and Android Fragment/sheet owners.

**Reason a new abstraction is necessary:** AppBar lacks an explicit item-role and
inner native geometry mapping for retained child Elements/views. Extend the
existing widget adapter/model/host owners only after that boundary is resolved;
no public bar-action record or parallel lifecycle. Menu item/lifetime mapping is
separate. No global scheduler, environment channel, navigation owner, renderer
or overlay service is justified.

**Ownership analysis:** Dart owns immutable configuration, keys/State, outer
rectangles, dependencies and the canonical transaction. Natively maps retained
controls/items/events and enforces existing page activity and release lifetimes.
UIKit/Android own primitive internals, transient UI, native focus/IME/accessibility,
presentation, gestures and animation. Existing owners are reusable, but their
current always-Dart child-frame contract is insufficient for AppBar item hosting.
They also lack an approved transient-dismissal-before-release contract for menus
and container mapping for full native tabs/modal overlays.

**Platform requirement being satisfied:** A standalone bar's outer allocation
must coexist with its native internal layout. A transient native menu must not
outlive its anchor or remain interactive over a subsequently covering page.

**Why existing ownership is insufficient:** Nullable height can resolve the outer
allocation, but current projection frames every hosted child from Dart and Button
has no intrinsic layout. Native internal measurement/frames, role attachment and
item cleanup require a narrow explicit decision; fitting is not established by
56. Existing control/page cleanup also has no verified open-menu release ordering,
hence Candidate 2's separate blocker. Neither gap justifies a new global owner.

**Original review verification:** Relative documentation/source links and whitespace are
checked for this file. HEAD/index and all 15 pre-existing modified/untracked file
hashes are preserved; accepted evidence is not rewritten. Only this review is
created, uncommitted. ADR-0036 stays Proposed/BLOCKED. Stop here for explicit
project-owner approval; no numbered next phase, production API, new ADR or
implementation is started.

**Current single-AppBar correction:** Only this review's proposed recommendations
and the linked API gate are revised. Current link/whitespace and HEAD/index/
protected-file preservation results are recorded in the API gate. No ADR is drafted,
no public surface is admitted, and neither candidate begins implementation.
