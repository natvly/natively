# Single AppBar — API and native child-ownership investigation

**Status: BLOCKED — child frame/measurement ownership and fitting are not yet safely mapped.**

Revised 2026-10-11 on `phase/15-theme-adaptive-design`, HEAD
`f8d944a98ded8e5f46eae1cd2f0918b5bd11a6b5`. The owner's **single public AppBar**
decision supersedes the previous NativeAppBar/NativeAppBarAction recommendation
and approval. Neither name is a current or future public candidate. Historical
reasoning is preserved in [Section 9](#9-superseded-recommendation-history).
This investigation changes only this record and the proposed recommendations in
[the screen-composition review](stage_2_screen_composition_architecture_review.md).
No public API, production implementation or ADR is added or approved here.

Authority: [AGENTS](../../AGENTS.md), mandatory documentation order, accepted
Phase 15A–15E contracts/evidence, [API fidelity](../API_FIDELITY.md),
[baseline](../COMPATIBILITY_BASELINE.md), [gate](../PRE_IMPLEMENTATION_GATE.md),
[definition of done](../DEFINITION_OF_DONE.md),
[runtime lifecycle](../RUNTIME_LIFECYCLE.md), [animations](../ANIMATIONS.md), and ADRs
[0001](../adr/0001-layout-in-dart-no-yoga.md),
[0003](../adr/0003-single-mutation-pipeline.md),
[0007](../adr/0007-native-animation-execution.md),
[0012](../adr/0012-native-text-measurement-and-styling.md),
[0016](../adr/0016-environment-viewport-insets-and-directionality.md),
[0023](../adr/0023-native-navigation-and-routing.md),
[0024](../adr/0024-ios-no-chrome-interactive-page-pop.md),
[0025](../adr/0025-scoped-navigator-retirement.md) and
[0035](../adr/0035-layout-local-descendant-configuration.md).
**Source** means inspected repository/pinned source; **Platform** means public
primary documentation; **Probe** means the disposable native evidence below;
**Proposal** is an unapproved implementation contract. None implies runtime admission.

## 1. Single public API and initial subset

**Proposal only — no declaration or export:**

```dart
AppBar({
  Key? key,
  Widget? title,
  List<Widget>? actions,
  double? toolbarHeight,
});

Scaffold(
  appBar: AppBar(
    title: const Text('Details'),
    actions: [Button(title: 'Save', onPressed: save)],
  ),
  body: const DetailsBody(),
);
```

The proposed corresponding properties retain these nullable types. Null title
means no title child/item, not a fabricated empty Text. Null/empty actions means
no actions. Snapshot non-null actions as immutable configuration; initially
zero/one direct existing Button. Title initially supports direct plain Text,
including its existing key, style, direction/alignment and semantics properties.
Text.rich has an existing native attributed-text path but its hosted fitting is
deferred. Arbitrary Row/Padding, application State/Stateless wrappers, icons,
TextButton/IconButton and multiple actions are not initially admitted. Those
widgets must never be flattened or silently ignored. Validate unsupported child
kinds/cardinality before materialisation; fail with a descriptive development
error, leaving the previous native batch untouched. No overflow fallback.

This is the **smallest useful target**, not a safe production admission yet.
The native probes retain real UILabel/TextView and UIButton/Button objects;
Natively's current child-frame contract cannot yet place those objects in native
item hosts safely. An empty-bar-only implementation would avoid that question
but would not establish the requested title/action capability. Do not start it
as a substitute for resolving the blocker.

Future leading, richer titles, icon buttons and additional inline actions extend
this same AppBar through separately verified retained-child capabilities. Normal
application wrappers can be admitted later only by mounting them through ordinary
updateChild/updateChildren, validating their resulting native subtree and retaining
State/dependencies. No second bar, action-record API, conversion wrapper or alias.
Existing generic Scaffold.appBar remains available for custom application bars.

## 2. Pinned Flutter contract and complete inventory

**Flutter API verified:** AppBar's complete constructor/properties, preferredSize,
static preferredHeightFor, PreferredSizeWidget and PreferredSize. **Flutter
baseline:** Flutter 3.47.2 / Dart 3.13.2, revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`, from the pinned checkout/version metadata.
The installed default Flutter executable is not the reference.

[Upstream AppBar](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/app_bar.dart)
is StatefulWidget implements PreferredSizeWidget. Title/actions are mounted
Widget children; title and actions are nullable, toolbarHeight is nullable, and
there are **34 constructor entries including key**. Explicit height wins over
AppBarTheme.toolbarHeight, then 56. The stored preferredSize initially uses
`(toolbarHeight ?? 56) + (bottom?.preferredSize.height ?? 0)`;
static preferredHeightFor consults theme height when constructor height is null.
[Flutter Scaffold](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/scaffold.dart)
accepts PreferredSizeWidget? and includes top padding for a primary bar.

**P** = proposed initial member, blocked pending the stated mapping;
**D** = deferred to the named native subsystem on the same AppBar;
**N** = exact member/semantics not admitted without an approved native mapping.
These are complete proposal decisions, not supported-surface classifications.
Omitted named parameters produce an unknown-argument error, not an ignored value.

| Flutter constructor/property | Pinned type/default | Proposed decision and mapping |
|---|---|---|
| `key` | `Key?`, null | P: ordinary keyed Element/native identity; no second item-ID API. |
| `leading` | `Widget?`, null | D: retained leading child hosting in this same AppBar, after the title/action boundary is resolved. |
| `automaticallyImplyLeading` | `bool`, true | D: approved route/header/back policy through Navigator; no automatic back/drawer inference in the first subset. |
| `title` | `Widget?`, null | P: nullable mounted Widget; initially direct plain Natively Text only, conditional on the ownership/fitting gate below. No string conversion. |
| `actions` | `List<Widget>?`, null | P: nullable mounted Widget list; initially zero/one direct existing Button, conditional on the ownership/fitting gate. No action-record API. |
| `automaticallyImplyActions` | `bool`, true | D: route/header action inference; no inferred end-drawer action now. |
| `flexibleSpace` | `Widget?`, null | D: bounded retained content hosting/collapsing-header subsystem; no native mapping approved for arbitrary flexible composition now. |
| `bottom` | `PreferredSizeWidget?`, null | D: composed header content/preferred-size follow-up; current generic Scaffold.appBar can already hold application composition. |
| `elevation` | `double?`, null | D: native header appearance; exact Material elevation N. |
| `scrolledUnderElevation` | `double?`, null | D: scroll-linked native header appearance; exact Material elevation N. |
| `notificationPredicate` | `ScrollNotificationPredicate`, `defaultScrollNotificationPredicate` | D: scroll-linked header integration via existing native scroll owner, not a new subscription now. |
| `shadowColor` | `Color?`, null | D: public native bar appearance where supported; exact Material shadow semantics N. |
| `surfaceTintColor` | `Color?`, null | N: no approved shared Material surface-tint mapping. |
| `shape` | `ShapeBorder?`, null | N: no approved native bar mapping for arbitrary ShapeBorder. |
| `backgroundColor` | `Color?`, null | D: scoped native appearance; no new automatic Theme colour policy in this subset. |
| `foregroundColor` | `Color?`, null | D: scoped native item appearance; explicit child Text properties remain authoritative. |
| `iconTheme` | `IconThemeData?`, null | D: native icon/resource plus retained child styling in this same AppBar; no IconTheme invented now. |
| `actionsIconTheme` | `IconThemeData?`, null | D: same native icon/action subsystem. |
| `primary` | `bool`, true | N as an inner native-bar safe-area switch; current Scaffold top slot already owns residual safe-edge consumption. |
| `centerTitle` | `bool?`, null | D: public platform placement mapping; native title placement initially. |
| `excludeHeaderSemantics` | `bool`, false | N pending a verified native accessibility mapping; do not suppress child semantics. |
| `titleSpacing` | `double?`, null | D: public native placement/margin mapping. |
| `toolbarOpacity` | `double`, 1.0 | N: no approved mapping for Flutter toolbar-specific fading. |
| `bottomOpacity` | `double`, 1.0 | N: no admitted inner bottom component/fading mapping. |
| `toolbarHeight` | `double?`, null | P: nullable double, proposed explicit height or finite Dart default 56; native fitting remains BLOCKED, no AppBarTheme height lookup. |
| `leadingWidth` | `double?`, null | D: retained leading-slot sizing after its native mapping. |
| `toolbarTextStyle` | `TextStyle?`, null | D: native bar typography defaults without replacing child configuration. |
| `titleTextStyle` | `TextStyle?`, null | D: scoped native title typography; current explicit Text.style remains intact. |
| `systemOverlayStyle` | `SystemUiOverlayStyle?`, null | D: existing window/environment owner, separately from a child bar. |
| `forceMaterialTransparency` | `bool`, false | N: no approved equivalent native Material transparency contract. |
| `useDefaultSemanticsOrder` | `bool`, true | N pending a native accessibility-order mapping; platform child accessibility retained. |
| `clipBehavior` | `Clip?`, null | N as a Flutter Material-internal clipping toggle; native outer containment must be resolved independently. |
| `actionsPadding` | `EdgeInsetsGeometry?`, null | D: platform-supported native action spacing; no Dart replacement of native item layout. |
| `animateColor` | `bool`, false | N: no approved Flutter Material colour-animation equivalent; no new animation path. |

[Preferred-size source](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/widgets/preferred_size.dart):
PreferredSizeWidget implements Widget and exposes Size get preferredSize;
PreferredSize's const constructor has key, required Size preferredSize and
required Widget child, with matching public properties. Its build returns the
child without imposing size. All of these protocol/wrapper members, AppBar's
preferredSize and static preferredHeightFor are **deferred** to a preferred-size
compatibility gate, not silently reproduced by SizedBox. No protocol is required
by the accepted measured Widget? Scaffold slot. Public AppBar's StatefulWidget
subtype/createState compatibility is likewise not promised by this four-member
proposal; a private retained-child adapter must use ordinary Element lifecycles.

**Intentional limitations:** bounded direct Text/Button content, no inferred
leading/actions, native item placement/typography/accessibility instead of
Material internals, no AppBarTheme or preferred-size protocol, and no automatic
Material styling/animation. Proposed finite-positive height validation is also
stricter than Flutter's constructor, which has no toolbarHeight assertion and
allows zero-sized allocation. The constructor types are preserved; arbitrary
Flutter composition is not yet supported. Existing Button remains a
Natively-specific API, not TextButton/IconButton. Import migration works only
for corresponding admitted Natively types; Flutter and Natively Widget/Key
objects are nominally distinct. This is not a claim of complete AppBar conformance.

## 3. Existing owners and exact missing contract

**Existing abstractions inspected:**

| Responsibility / source | Reuse and precise boundary |
|---|---|
| [Widget/Element](../../packages/natively_framework/lib/src/element.dart), keyed updateChild/updateChildren, State and inherited dependencies | Create/update/deactivate every title/action Element normally. Compatible keys retain State; current widget precedes rebuild/callback lookup. No child lifecycle substitute. |
| [NativeControl/NativeHostElement/root](../../packages/natively_widgets/lib/src/native_control.dart) | NativeControlElement creates/registers each real child node/view; root allocateId/registerControl/unregisterControl already accepts NativeHostElement. NativeControlElement itself has only one child; it cannot host two roles just by adding a factory. |
| [MultiChildLayoutElement](../../packages/natively_widgets/lib/src/multi_child_layout_widget.dart), [LayoutElement](../../packages/natively_widgets/lib/src/layout_element.dart) | Existing keyed child reconciliation/layout attachment are reusable adapter entry points. ADR-0035 configureChild/runLayoutConfiguration updates measured body media, not native-owned child layout. It grants no frame-ownership exception. |
| [Text](../../packages/natively_widgets/lib/src/text.dart), [Button](../../packages/natively_widgets/lib/src/button.dart), [measurement](../../packages/natively_layout/lib/src/intrinsic_measurement.dart) | Text supplies its own native properties, semantics, media scale/direction and intrinsic text measurement. Button supplies its own title/callback and requires finite tight constraints; it has no intrinsic button sizing or text-scale property. Text-only measurement cannot stand in for native button fitting. |
| [Theme](../../packages/natively_widgets/lib/src/native_theme.dart), [MediaQuery](../../packages/natively_widgets/lib/src/media_query.dart) | Existing aspect subscriptions/environment provenance. ThemeData has brightness/background/accent/textStyle only; no AppBarTheme/toolbarHeight. Text does not implicitly consume Theme textStyle. |
| [NativeNode](../../packages/natively_native_model/lib/src/node.dart), [NativeDiffer](../../packages/natively_engine/lib/src/diff.dart) | One logical parent and ordered children; native root _node/_elementFrame/_frame requires resolved Dart geometry for every control. Full and incremental diff both produce SET_FRAME for created/changed children. No native item-role or child-frame authority distinction. |
| [iOS host](../../native/ios/Sources/NativelyIos/NativelyIosHost.swift) | Registry and whole-batch validation are reusable. INSERT/MOVE/REMOVE currently use ordinary view containment; SET_FRAME writes UIView.frame. Navigation-item hosting/lifetime is absent. |
| [Android host](../../native/android/src/main/kotlin/com/natively/android/NativelyAndroidHost.kt), [NativelyViewGroup](../../native/android/src/main/kotlin/com/natively/android/NativelyViewGroup.kt) | Registry/validators/event routing reusable. Ordinary child attachment and Dart-frame LayoutParams conflict with Toolbar/action-view-owned layout parameters and measurement. No item host adapter exists. |
| ProductionDirtyQueue / LayoutOwner / NativelyEngine | Existing Rebuild → Layout → Materialise → Commit remains canonical; no layout-time native feedback, second drain or commit needed by the desired outer allocation. |
| Navigator/activity/presentation/retirement | Existing acceptsNativeAction and latest child callback lookup, route coverage and scoped retirement must remain authoritative. Neither a bar nor its items owns navigation. |

**Reason a new abstraction is necessary:** An explicit, narrow item-slot projection
is missing. Reusing native creation alone is insufficient: logical child membership,
physical title/action hosting, native internal frame/measurement authority and
item cleanup must be represented together by the existing adapter/model/host
owners. No second registry, scheduler, environment channel or renderer is justified.

**Ownership analysis:** Dart owns configuration, keyed State/dependencies and the
bar's structural rectangle; Natively owns canonical projection, validated logical
parentage, callback routing and retirement; UIKit/Android should own internal
native item measurement/positions, hit testing/accessibility and interaction.
**Platform requirement being satisfied:** public item-hosting APIs fit/layout
retained native views. **Why existing ownership is insufficient:** it currently
requires independently resolved Dart frames for those same children. Silently
ignoring their SET_FRAME, assigning placeholder geometry, or reparenting after
commit would violate ADR-0001/0003 and the native-node/ABI contracts.

## 4. Concrete strategies and canonical ordering

| Strategy | Platform/repository result | Decision |
|---|---|---|
| A. Retained child-view hosting | UIKit titleView/customView and Toolbar child/actionView can host real retained native objects. Normal Elements/registry/events are reusable. Native-owned inner geometry and physical-host edges are absent from the current projection contract. | Preferred direction, **BLOCKED** pending a precise existing-owner extension. |
| B. Lifecycle-preserving native item adaptation | Reading Text.data/Button.title without mounting discards lifecycle/identity/semantics. Mounting them but replacing their views with string-based items would split identity, callback and property ownership. A legitimate capability adapter still needs an explicit projection/geometry/lifetime contract. | No smaller demonstrated solution; reject flattening/duplicate native items. Reconsider only if all child guarantees can be proven through existing owners. |
| C. In-tree native child composition | Existing Row/Stack/NativeView can retain and frame Text/Button. It would make Dart arrange the title/actions or fight the bar's internal layout. | Already available for generic custom bars; does not satisfy this native AppBar. |

Candidate A's required execution sequence, **not an implemented mechanism**:

1. Rebuild mounts/updates the AppBar and role branches through ordinary keyed
   reconciliation. Keep title/action node IDs, properties and callbacks registered
   in NativeControlRootElement; a private multi-child adapter can use the existing
   NativeHostElement registration entry point. No child strings are extracted.
2. Layout resolves only the outer finite bar allocation under current local
   constraints. Its measured T feeds existing Scaffold/ADR-0035 body configuration.
   Before this can be approved, specify how hosted Text/Button LayoutElements
   participate without fabricating tight child rectangles or invoking Button's
   unsupported intrinsic layout. Their normal outside-bar layout must remain intact.
3. Materialise must express title/action logical membership and **explicit inner
   geometry authority**. _node/_elementFrame and full/incremental NativeDiffer must
   agree; no ordinary child SET_FRAME may race native item layout. NativeNode's
   current always-Dart frame contract needs a concrete decision, not an unnoticed
   per-type native-host exception.
4. The same host batch validates the final roles/cardinality/types, parent edges,
   geometry authority, properties/events and removal ordering before application.
   Only then does it create/update existing registry views and attach them via
   public item APIs. Platform layout occurs inside the allocated bar after current
   fonts/content are applied. No native fitted height returns to Dart.
5. Native child actions retain their existing node ID event route, latest callback
   and route-activity gate. Removal clears the item's strong custom/title view
   reference and child event binding, then uses ordinary registry/retirement
   cleanup; page teardown must cover items as well as their logical view nodes.
   Compatible property/height/brightness changes retain bar/child objects.

This names the actual extension points but **does not yet establish a safe source
mapping** for steps 2–4. Root NATE v3/192, route NATE v2/176 and mutation v5 remain
unchanged. Existing scalar properties might encode an item role, but unchanged
bytes do not approve changed SET_FRAME/parent semantics. No ABI change is
recommended or demonstrated necessary; its sufficiency remains an architectural
question at the model/differ/validator boundary. Do not draft an ADR until that
question and the child-sizing contract are settled. A new scheduler cannot solve it.

## 5. Platform mappings, sizing and appearance

**UIKit:** standalone [UINavigationBar](https://developer.apple.com/documentation/uikit/uinavigationbar)
with exactly one UINavigationItem. Set the registered UILabel on
[titleView](https://developer.apple.com/documentation/uikit/uinavigationitem/titleview)
and registered UIButton on [UIBarButtonItem(customView:)](https://developer.apple.com/documentation/uikit/uibarbuttonitem/init(customview:)).
The bar may resize a title view; the custom button handles its own touch/action,
not UIBarButtonItem.target/action. Keep item/view references in per-bar host state,
never by inspecting private subviews. Do not enable the controller navigation bar,
set controller navigationItem, or push/pop native items as a route history.

**Android:** standalone [AppCompat Toolbar](https://developer.android.com/reference/androidx/appcompat/widget/Toolbar)
using current AppCompat 1.7.0/Material 1.13.0 dependencies. Registered TextView is
an explicitly owned native custom child using Toolbar.LayoutParams; it is not
silently copied into Toolbar.setTitle. Registered Button is
[MenuItem.actionView](https://developer.android.com/reference/android/view/MenuItem#setActionView(android.view.View)),
with SHOW_AS_ACTION_ALWAYS for one action, its existing native click handler and
no overflow. Use a local [ContextThemeWrapper](https://developer.android.com/reference/androidx/appcompat/view/ContextThemeWrapper)
with a compatible no-action-bar theme; no Activity theme replacement or
setSupportActionBar. Toolbar's custom-title placement is a native gravity policy,
not identical to its generated title label. This deviation needs explicit approval.

**Outer sizing proposal:** omitted/null toolbarHeight resolves in Dart to 56;
explicit finite positive height wins. No AppBarTheme exists, so Theme does not
resolve height or synthesize a hidden height token. Future verified AppBarTheme
could refine null resolution on this same API. Height excludes Scaffold's current
residual top safe padding. Under the normal finite-width generic slot, bar width
is max(0, W−P.left−P.right), leaf height h, measured slot T=P.top+h. Current parent
constraints can reduce that allocation; no device-size fallback. Outside Scaffold,
require finite width and honour actual parent constraints. No implicit SafeArea
inside AppBar, extra occupied region, keyboard subtraction or native height query.
Accepted body extension/action/keyboard policy stays unchanged.

**Native fitting is separate:** 56 is Flutter's Material default, not a UIKit or
Toolbar guarantee. Larger text, narrow width and small heights can truncate or
escape native allocations. The probe below demonstrates this, so finite-positive
validation alone is insufficient for admission. A public-API containment/hit policy,
accessible action sizing and supported scaling behaviour must be established
without private-view manipulation or native-to-Dart relayout feedback. No guessed
button width, text-only button measurement or clamp that drops semantics is approved.

**Appearance proposal:** explicitly subscribe to the nearest Theme brightness
aspect, otherwise the existing MediaQuery platformBrightness aspect when present,
otherwise native defaults. Do not subscribe to every token or restyle existing
controls globally. UIKit local overrideUserInterfaceStyle allows native dynamic
colours to resolve. Android wrapper construction alone does not restyle retained
children: decide a parent-aware creation/resource path plus public retained colour
updates, preserving explicit Text.style.color and child properties. Existing
Button has no equivalent font-scale/appearance configuration; this mapping remains
unresolved. Theme textStyle stays explicit at the application Text configuration.
No Material emulation, Liquid Glass implementation or new animation path.

Floors unchanged: Android min 24, compile/target 36; iOS package 16 with the
previously recorded Counter deployment-metadata discrepancy. Source availability
(titleView/customView since iOS 2; MenuItem.actionView since API 11) is not tested
minimum-version acceptance. The probes exercise one current OS per platform only.

## 6. Bounded native evidence and remaining uncertainties

Disposable sources/results live outside the repository at
`/tmp/natively-single-appbar-probe-20261011/`. They are **native probes, not Natively
public-runtime acceptance**. Source copies were inspected/compiled without adding
production code or dependencies to Natively. XcodeBuildMCP was unavailable;
the iOS debugger skill's shell fallback and Android emulator QA skill were used.
These temporary artifacts are not a committed/reproducibility archive; exact
observations and limitations are retained in this record.

- **iOS:** iPhone 17 Pro/iOS 26.0, UUID
  A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B. One XCUITest
  ControlTests.testStandaloneNativeHosting, 0 failures, 19.142 seconds. Real taps
  use accessible native Buttons. UINavigationBar/UINavigationItem/UILabel/UIButton
  identities remain equal through title/font/height/width/brightness updates.
  One tap adds 1; after callback-state replacement the next adds 10 exactly once.
  Removal clears the title/custom item and touch target, removes accessible action,
  and leaves count 11. **Immediate deallocation was not demonstrated:** the weak
  child-release observation remained false after one asynchronous boundary.
  UIKit retention after detachment needs a bounded lifetime decision; do not call
  this leak proof or successful registry/page-retirement cleanup.
- At default outer [0,62,402,56], title [178.833,75.5,44.333,17],
  action [346,69,36,30]. At 28-point text/80-high/240-wide, title width is reduced
  to 128 by native layout and a real action tap succeeds. At 42-point text/56-high/
  240-wide, action [131,66,89,63] ends at 129 while bar ends at 118;
  title begins at 58.833 above bar origin 62. **fitsOuter=false**, intentionally
  recorded rather than asserted as supported. Restoring light resolves UILabel's
  dynamic label colour to black, retaining objects; initial environment was dark.
  This manually changes fonts; it does not prove Dynamic Type notifications,
  minimum accessible hit sizes or arbitrary Text.style/semantics conformance.
- **Android:** responsive `emulator-5562`, AVD
  Natively_Phase15E_Pixel9Pro_API36_Control_20261011, API 36/arm64-v8a,
  image `sdk_gphone16k_arm64`, build BE2A.250530.026.F3/13894323, density 3.
  HostingTest.standaloneNativeHosting entered and passed: 1 test, 0 failures,
  28.781 seconds, seven samples. Toolbar/TextView/Button/MenuItem identities
  remain equal through updates. Real input uses current measured native bounds;
  taps produce 1 then 11. Removal clears the click listener, title parent and
  action view/menu item; the local callback-cleanup check leaves count 11.
  This proves detachment, not garbage collection or Natively route retirement.
- Android default bar [0,52,426.667,56], title [16,71.667,43,16.333], action
  [338.667,56,88,48]. At 28sp/80-high/240-wide, title wraps into a 66-high
  rectangle and action [147.667,52,92.333,56] still responds. At 42sp/56-high,
  both native measured heights are constrained to 56; containment alone does not
  establish readable/unclipped large text. No font-scale notification or TalkBack
  interaction was tested. Switching the existing local ContextThemeWrapper alone
  did not change retained action colour. Public setTextColor changed it to white;
  the probe's light-theme/resource restoration still returned white. Correct
  retained light/dark resource resolution is **not established** by this pass.
- The first Android attempt entered the method but input targeted the status-bar
  area: the disposable Activity's bar began at y=0 under API-36 edge-to-edge.
  Only that external harness was corrected to apply current system-bar insets;
  the bounded retry above passed. Initial Java compilation also needed its local
  JSON checked-exception declaration. Neither is a Natively runtime failure.
  Logs: ios-test.log, ios-hosting.xcresult, android-test.log (first input failure),
  android-test-insets.log (pass), android-observations.log (both attempts).

**Stopping point:** platform hosting is real, but these native controls do not
prove mounted Dart child lifecycles, model/differ projection, full-batch failure,
route gating, reload or page retirement. No wider probe matrix is justified.
Stop for the source-level geometry/ownership/fitting review; no production ADR,
API or native-host change is authorised.

## 7. Finite future implementation and acceptance

**After the blockers are resolved and owner approval is explicit**, use this
ordered plan: (1) finalise the narrow existing-owner mapping and proposed ADR;
(2) approve it and the four-member subset/limitations; (3) add independent
adapter/model/host tests before production; (4) implement retained item projection
and public AppBar with private dedicated widget classes; (5) one shared public
Dart demonstration and one genuine flow on each platform; (6) API-fidelity and
experimental-surface gate. No broad repository refactor or additional public type.

| Requirement | Exact existing evidence layer / stopping condition |
|---|---|
| Nullable content/height, unknown composition, complete API inventory | Existing [widgets test layer](../../packages/natively_widgets/test/scaffold_test.dart) and pinned fixture harness in tool/flutter_scaffold_oracle for shared outer/default-height semantics only; add focused AppBar cases with independent expectations. Stop on silent omission, unsupported type acceptance or guessed geometry. |
| Retained children/dependency isolation | [native_controls_test.dart](../../packages/natively_widgets/test/native_controls_test.dart) and [inherited_test.dart](../../packages/natively_framework/test/inherited_test.dart): title/action replacement/removal, equal/keyed updates, unrelated Theme/MediaQuery aspects, current text scale and callback, surrounding retained State. Stateful wrapper support tested only if separately admitted. |
| Inner-frame authority and canonical transaction | NativeControlRoot materialisation tests plus [diff_test.dart](../../packages/natively_engine/test/diff_test.dart), [diff_equivalence_test.dart](../../packages/natively_engine/test/diff_equivalence_test.dart) and [dirty_queue_test.dart](../../packages/natively_engine/test/dirty_queue_test.dart): equivalent full/incremental projection, logical roles, no stale/placeholder child frames, one commit; model/host failure rejects the whole batch before mutation. Stop if a new layout/scheduler/feedback pass is required. |
| Native item lifecycle/appearance/fitting | [NativelyIosTests.swift](../../native/ios/Tests/NativelyIosTests/NativelyIosTests.swift) and [NativelyAndroidHostTest.kt](../../examples/counter/android/app/src/test/kotlin/com/natively/android/NativelyAndroidHostTest.kt): actual registry child identity/role, ordinary outside-bar geometry unchanged, public retained appearance, removal/event cleanup and reset/retirement; bounded large-font/narrow allocation containment. Existing disposable probes are background, not these tests. |
| Genuine user/native integration | Existing example/counter public Dart demo, RunnerTests mounted inspection plus ControlTests XCUITest, and CounterAcceptanceTest Android instrumentation: one flow per platform, add/update/remove, measured uncovered real taps, accessibility, brightness/height, same native bar/child IDs, route cover gate and restoration. No direct callbacks/native-only substitute. |
| Insets/lifecycle integration | In those same flows, one smaller sheet/local viewport and both body-extension flags, one full keyboard show/hide with existing scroll/editor identity, and bounded hot reload/restart for newly mapped items. Reuse accepted arithmetic/navigation/reload foundation; stop on extra safe-area consumption or controller-bar activation. |
| Final project gates | Affected formatting/analysis, documentation links, architecture/ABI hygiene, complete 34-entry re-audit and only then supported-surface admission. Stop at the first concrete ownership/public/native failure; never weaken requirements. |

One accepted iOS runtime and responsive API 36 target suffice; no cross-product.
[15A theme evidence](phase_15a_evidence/theme_demo/README.md),
[15B final continuation](phase_15b_evidence/continuation/android_viewport/README.md),
[15C](phase_15c_evidence/README.md), [15D](phase_15d_evidence/README.md),
[keyboard policy](phase_15_scaffold_keyboard_policy_evidence/README.md) and
[15E](phase_15e_evidence/README.md) remain accepted at their recorded levels,
without reruns. 15E remains experimental COMPLETE: 211 distinct Dart cases,
Android 1 test / 0 failures / 28.289 seconds / 17 checkpoints / API 36 and
independent iOS/Flutter evidence. Historical API 37 ANR, sheet-dismissal overflow
and [ADR-0036](../adr/0036-ios-keyboard-following-geometry.md) Proposed/BLOCKED motion
remain separate. No overlays, MenuButton, tabs or Stage 3 begins.

## 8. Exact owner decisions and readiness

**Already settled:** one AppBar, Flutter-shaped nullable title/actions/height
investigation, standalone native control in generic Scaffold.appBar, no competing
public names. Do not ask to approve NativeAppBar again.

**Unresolved before a narrow ADR can be drafted:**

1. Establish the exact hosted-child geometry contract across LayoutElement,
   NativeHostElement/root, NativeNode/NativeDiffer and both validators: native inner
   measurement/positions, explicit logical-to-item attachment, frame handling and
   same-batch failure. Existing implementation cannot express this today. Do not
   approve an abstract adapter or implicitly reinterpret ABI v5.
2. Resolve platform fitting/containment, action accessibility and detached item
   lifetime using public APIs; Android child-local brightness and Button scaling
   must preserve child properties/identity. No safe general policy is proved.

**Public decisions after those findings:** approve/revise the direct Text/Button
subset and loud rejection, null height's finite 56 allocation with an honest
native-fitting limitation, native custom-title placement, scoped brightness
consumption and deferred PreferredSize/AppBarTheme semantics. These are bounded
compatibility deviations, not a request to redesign Theme or navigation.

**Readiness: BLOCKED.** Retained native child hosting is demonstrated on both
platforms with the fitting/appearance/lifetime qualifications above. Proper Dart
Widget lifecycles are available
and must be reused, but safe hosted geometry/materialisation is not demonstrated.
No useful child-bearing production slice may begin on this record alone.
The next approval must concern a concrete ownership/fitting mapping, then its ADR
and public subset; implementation needs separate explicit authorisation.

## 9. Superseded recommendation history

The previous gate recommended **Option B: NativeAppBar/NativeAppBarAction**, a
required String title, required finite positive toolbarHeight, and an immutable
zero/one native action record with ID/title/onPressed. It reserved AppBar for a
future Widget-shaped API. The preceding architecture review had instead proposed
String/item content under AppBar. Both signatures are now superseded, not aliases
or deferred competing APIs.

Original rationale: native string/item configuration fit existing retained outer
control property/event updates, while Widget title/actions required a missing
item-slot lifecycle and internal-geometry boundary. Required height avoided
claiming an unsupported native intrinsic bar query. The old gate correctly found
that extracting Text.data/Button.title or reparenting mounted views secretly was
unsafe; the remedy of two public bar APIs was rejected by the owner. Its old
READY FOR OWNER PUBLIC API DECISION status did not mean fitting or retained
appearance had passed. No native probes had run at that earlier gate.

This revision retains that ownership warning and resolves the naming/type
direction. It does not turn the old item-record shortcut into Widget composition.
Accepted prior evidence/ADRs are unchanged; the native findings here are new,
independent and explicitly limited.

## 10. Review checks and preservation

- Both records' 117 relative documentation/source links and local anchors resolve.
  All 34 constructor entries match the pinned source, in order; preferred-size
  declarations/defaults were inspected separately. No current supported-surface
  classification was changed.
- Tracked whitespace check and explicit checks of both untracked Markdown files
  are clean. Documentation-only scope needs no production analysis or completed
  acceptance rerun. Native probe results above are the only new platform runs.
- HEAD remains `f8d944a98ded8e5f46eae1cd2f0918b5bd11a6b5`. The staged index tree
  remains identical to HEAD, as at entry; nothing was staged or committed. Raw
  index-file hash changed during review, so byte-for-byte index preservation is
  not claimed. Its staged content is unchanged.
- The entry snapshot covers 2,119 files. Excluding these two permitted records,
  2,114 of 2,117 protected files remain hash-identical and none is missing. Three
  concurrent external changes were detected and left untouched: `.gitignore`,
  `example/navigation/lib/src/app.dart`, and
  `example/navigation/lib/src/pages/home/widgets/welcome.message.dart`.
  The new ignore rule hides example/navigation from ordinary status; its files
  were still checked directly. No concurrent change is incorporated into this
  recommendation or overwritten to restore an old hash.
- Only the two permitted records were edited by this investigation; both remain
  uncommitted. Existing ADR-0036, motion investigation/evidence and completed
  Phase 15 evidence retain their entry hashes. ADR-0036 remains Proposed/BLOCKED.
  No production code, exports, native hosts, ABI, dependency or public API changed.
