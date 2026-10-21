# Single AppBar — API and native child-ownership investigation

**Current iOS status: BLOCKED — controller-managed ownership approved; initial
chrome/metrics/content-ready ordering requires review before production changes.**
See the [2026-10-13 correction](#controller-managed-ios-ownership-correction--2026-10-13).
The original investigation and subsequent checkpoints below remain historical.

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

## 11. Stage 3 native glass comparison — 2026-10-13

**Investigation only; AppBar remains BLOCKED.** The owner's Stage 3 direction
supersedes Section 1's historical generic Button dependency and zero/one-action
candidate. The target is one `AppBar(title: Text(...), actions: [IconButton(...)])`
with multiple real native icon actions. No IconButton or AppBar production API has
been added by this investigation. TextButton H4's outstanding Android public flow
remains separate and was not rerun.

### What the independent probes establish

On iPhone 17 Pro / iOS 26.0, a standalone `UIButton(type: .system)` supports
UIKit's `.glass()`, `.prominentGlass()` and `.clearGlass()` configurations. An
independent standalone `UINavigationBar` supports system image-based
`UIBarButtonItem`s without showing the navigation controller's hidden bar.
Both legacy and glass-configured `customView` buttons can share the bar's glass
background. **Shared background does not establish equivalent item feedback.**
The owner observed a different held appearance for the custom-glass row; review
of the running comparison and recorded intermediate frames retains that finding.
Do not use custom-view glass as proof of system-item press-feedback parity.

The bounded UIKit test passed: **1 test, 0 failures, 82.666 seconds**. It exercised
quick tap, hold/release and drag cancellation across standalone controls and bar
items, then retained updates, disable/re-enable and removal. This establishes
those probe interactions and object retention, not production acceptance, equal
hit targets, accessibility completeness, scrolling, all four IconButton variants
or older-system fallback. Measured custom legacy buttons were 36 points wide with
heights 22.333–28.667; custom glass buttons were 36 × 34.333. Those bounds must not
be described as a verified 44-point target or system-item fitting equivalence.

Primary contracts: [UIKit glass configuration](https://developer.apple.com/documentation/uikit/uibutton/configuration-swift.struct/glass%28%29),
[bar-item shared background](https://developer.apple.com/documentation/uikit/uibarbuttonitem/sharesbackground),
and [Apple's UIKit Liquid Glass session](https://developer.apple.com/videos/play/wwdc2025/284/).
The installed SDK exposes glass configurations and `sharesBackground` at iOS 26;
older iOS must use native older profiles rather than an imitation of glass.

The installed Android Material Components **1.13.0** AAR supplies
`materialIconButtonStyle`, `materialIconButtonFilledStyle`,
`materialIconButtonFilledTonalStyle` and `materialIconButtonOutlinedStyle`.
An independent API 36 probe used those four actual MaterialButton profiles and a
native Toolbar menu item. A brief existing Clock-app touch check succeeded before
the probe; no Settings visit, emulator restart or configuration change was needed.
The bounded run passed **1 test, 0 failures, 65.999 seconds**, including held
contact/release, drag cancellation, checked/enabled changes, retained objects and
Toolbar item removal. Filled, tonal and outlined held frames visibly changed;
the captured standard profile's held frame was identical in its control rectangle
to its initial frame. Therefore standard-profile visible feedback remains
**unverified**, despite its RippleDrawable and pressed flag. Toolbar input,
multiple-item grouping, accessibility and public Natively acceptance also remain
unverified. This is not evidence of a Natively defect: the probe contains no
Natively runtime.

Diagnostics, source and captures remain outside the repository under
`/tmp/natively-stage3-icon-appbar-20261013/`. No duplicate evidence directory or
completed earlier-phase acceptance programme was created.

### One recommended ownership amendment for approval

**Recommend explicit native-item projection in the existing node/mutation owners,
using system-managed items for AppBar actions.** Do not attach a hidden or duplicate
UIButton merely to satisfy today's UIView registry contract.

1. Keep ordinary keyed Widget/Element reconciliation and mounted icon/resource
   dependencies. A hosted IconButton's node ID is the event identity for exactly
   one `UIBarButtonItem` on iOS or Toolbar `MenuItem` on Android. The standalone
   representation remains one real UIButton/MaterialButton. Compatible updates
   within a representation retain that object. Changing between standalone and
   hosted representations is a different native representation, not a promise of
   preserving a UIView across conversion into an object that is not a UIView.
2. Extend [NativeNode](../../packages/natively_native_model/lib/src/node.dart) with
   explicit native-item geometry authority and no Dart rectangle for such an
   item. Only the AppBar outer node receives a Dart frame. Extend
   [NativeControlRootElement](../../packages/natively_widgets/lib/src/native_control.dart)
   materialisation and [NativeDiffer](../../packages/natively_engine/lib/src/diff.dart)
   together: full/incremental output must never emit SET_FRAME for item nodes.
   Normal controls retain their current frame contract. No placeholder Rect.zero,
   native-host ignored frame or post-commit reparenting is permitted.
3. Admit an explicit item semantic type through existing CREATE_NODE and ordered
   INSERT/MOVE/REMOVE child mutations. Both host validators must require a matching
   native AppBar parent, reject item SET_FRAME and unsupported configurations, and
   validate the complete final item list before applying it. Extend the existing
   host identity registry to distinguish view and item entries; do not create a
   second registry owner, event channel or commit path. Existing v5 framing can
   carry the type/properties, but these changed node/parent/frame semantics need
   approval and wire/host tests before being called ABI-compatible.
4. UIKit owns a local `UINavigationBar`/`UINavigationItem` and its system item
   grouping, layout, accessibility and press appearance. Android Toolbar owns its
   menu item layout, interaction and accessibility. Existing event routing delivers
   the latest Dart callback by retained node ID. Removal unregisters events and
   releases item references through existing host retirement. No extra recognizer
   is proposed to emulate system-item highlighting or expose private item views.
5. The first hosted action admission should be the native default icon action:
   real image, callback, enabled/selected state, native tint and accessibility
   label. Standalone ButtonStyle, long press, hover/focus callbacks, pressed-state
   observers and named variants do **not** automatically acquire a bar-item
   mapping. Their hosted admission needs a verified public platform mapping;
   otherwise reject them before publication. Owner approval is required for this
   contextual compatibility boundary. It must not silently limit standalone
   IconButton's separately requested variants and styling contract.

The title remains a normally mounted, limited Text projection into the bar's
native title configuration; arbitrary title composition is not implied. Dart
continues allocating the outer bar and deriving Scaffold residual media through
ADR-0035. UIKit/Toolbar fit and position title/items inside that allocation. The
bar adds no second safe-area consumption, keyboard channel, layout pass or native
height return. ADR-0024's hidden navigation-controller bar and interactive-back
owner remain unchanged.

**Approval needed:** the native-item geometry/registry/attachment amendment and
its explicit hosted-action compatibility boundary. This is one proposed extension
of existing owners, not an accepted ADR or implementation authorisation. The
historical custom-view strategy remains useful evidence but is superseded as the
recommendation for the owner's requested system AppBar press appearance.

Before implementation, finite tests must prove full/incremental diff equivalence,
zero item frames, all-or-nothing validation, latest callbacks, keyed retained item
identity, cleanup and ordinary-view regression isolation. Genuine iOS/Android
runtime acceptance must separately prove native item grouping, measured hit
targets, contact/release/cancellation, accessibility and route-local outer
geometry. Standalone IconButton and its native fitting/profile admission require
their own focused tests; ADR-0037's family=1/style=1 TextButton fitting is not a
valid substitute. No current public-surface status changes on these probes alone.

### Approved implementation checkpoint and bounded stop — 2026-10-13

The owner approved Section 11's native-item amendment and Stage 3 implementation;
the accepted mapping is now recorded in [ADR-0037 I](../adr/0037-button-content-projection-and-native-fitting.md#i-iconbutton-and-native-appbar-item-ownership--accepted-amendment).
The historical custom-view recommendation and earlier approval request above
remain historical evidence, not the current implementation direction.

**BLOCKED on one additional native-identity decision:** Android Toolbar's public
Menu API cannot move an existing MenuItem to a new order. The independent API 36
AppCompat 1.7.0 / MDC 1.13.0 test
`ToolbarOrderTest.changedOrderRequiresDifferentNativeItem` passed (one test,
zero failures, 30.428 seconds): title/enabled updates retained the native object,
but reversal through supported remove/add operations replaced the moved item
even with the same integer ID. The other item was retained. See the
[exact stop and proposed exception](../adr/0037-button-content-projection-and-native-fitting.md#android-keyed-item-reordering--accepted-exception-2026-10-13).
This is a native API constraint, not an emulator failure or proof of completed
Natively acceptance.

Recommend permitting replacement only where Android native ordering requires it,
while retaining Dart identity/node ID/current callbacks and actual objects on
unchanged or property-only updates. This exception remains unapproved. Do not
silently relax identity assertions, use private menu internals or substitute
custom action views. Native item interaction/retirement through reorder must
then pass focused acceptance.

Existing owners inspected: NativeNode/NativeTreeSnapshot, NativeDiffer,
NativeControlElement/NativeControlRootElement, StackElement's clipping boundary,
configured button/resource measurement, host registries and Phase A validation,
UIKit UINavigationBar/UIBarButtonItem and AppCompat Toolbar/Menu. No new registry,
scheduler, renderer or navigation owner is necessary or authorised.

Dart owns outer layout and compatible widget identity; Natively owns canonical
materialisation, registry/event identity and publication/retirement; UIKit and
Toolbar own item geometry, accessibility and interaction. Explicit item geometry
groundwork is present, but there are no new public IconButton/AppBar exports or
native-host implementations. Existing TextButton contents are unchanged from the
start of this task. Native probes and unfinished integration drafts are outside
the repository. Stage 3 completion and public-runtime gates remain unverified.

Focused groundwork verification: 57 Dart tests passed across native-item diff,
node/tree, native controls and existing publication sequence/admission tests.
The architecture validator passed with zero violations; edited-source analysis
reported zero errors/warnings and two initializing-formal style infos in
`NativeNode`. Relative links added by this task and whitespace checks passed.
Pre-task modified/untracked file hashes were unchanged except the deliberately
extended ADR/API-audit documents. The Git index remains empty. These results
prove only the bounded groundwork, not host item projection, retained reorder
behaviour or the new public APIs.

### Owner resolution of Android reorder stop — 2026-10-13

The project owner accepted the narrow Android exception in ADR-0037 I: preserve
Dart identity/node ID/current callbacks; replace only native MenuItems whose
ordering requires replacement through supported APIs. Unchanged, callback-only
and ordinary property updates retain native objects. Reapply current properties
and clean up replaced items. Native replacement may interrupt active press/focus;
no synthetic restoration is admitted. iOS identity rules are unchanged.
The preceding BLOCKED checkpoint is historical; implementation may continue.
Public-runtime and standard IconButton visible-feedback gates remain unverified.

### Stage 3 implementation and runtime checkpoint — 2026-10-13

**Implementation present; completion BLOCKED on native acceptance.** The owner
approved Android's affected-only MenuItem replacement exception. This checkpoint
supersedes the historical identity stop above without changing its evidence.
TextButton H4's Android public-runtime blocker remains a separate gate.

Existing abstractions inspected:
- NativeControlElement's mounted terminal configuration and inherited dependencies;
  keyed Element reconciliation and NativeControlRootElement materialisation.
- NativeNode item geometry, NativeDiffer and the canonical v5 mutation pipeline.
- Existing ButtonStyle/state resolution, bundled glyphs, native fitting and events.
- Both hosts' validation, identity registry, attachment and retirement owners.
- UINavigationBar/UINavigationItem/UIBarButtonItem and AppCompat Toolbar/MenuItem.

Reason a new abstraction is necessary: IconButton/AppBar and IconButtonTheme are
the approved public widget/configuration boundaries. Their private mounted
adapters reuse existing reconciliation and native-control owners. No second
registry, layout system, renderer, scheduler or navigation owner was introduced.

Ownership analysis:
- Dart owns keyed Widget/Element/State identity, inherited configuration, standalone
  outer constraints and Scaffold's AppBar rectangle/residual media.
- Natively owns native item semantics, sparse canonical mutations, one typed host
  registry, event routing, final-order validation and resource retirement.
- UIKit/Android own actual control/item geometry inside the allocated bar,
  native feedback, focus, accessibility and interaction. Native items have no
  fabricated Dart frame. Android replacement can interrupt active press/focus;
  no restoration is attempted. UIKit items retain exact native identity.

Platform requirement being satisfied: Toolbar item order is creation-time state;
there is no supported move-existing-item API. Why existing ownership is
insufficient: preserving every MenuItem object would prevent valid keyed
reordering. The accepted exception changes only this platform object requirement.

Implemented scope:
- Four standalone IconButton constructors and inherited IconButtonTheme styling
  use separate native fitting/profile selection. iOS 26 uses genuine native glass
  configurations; older iOS uses native fallback profiles. Android uses installed
  MDC 1.13.0 MaterialButton profiles. TextButton's configuration-nil profile remains
  unchanged. No custom glass, action view or arbitrary Widget icon hosting.
- One AppBar admits `key`, limited mounted Text `title`, multiple mounted keyed
  default IconButton `actions`, and `toolbarHeight` (native defaults 44 iOS / 56
  Android). Native title/action configuration is resolved before publication;
  unsupported hosted inputs fail loudly. Navigation remains unchanged.
- Android validates the complete final order before live mutation and retains the
  largest feasible ordered set of existing MenuItems. Only items needing a new
  order are recreated with the original integer ID/current icon, tint, enabled,
  selected and accessibility configuration. Old listeners/references are retired;
  activation accepts only the current registered item. Ordinary updates retain
  exact objects. UIKit retains system-managed UIBarButtonItems with `customView`
  unset, including keyed reorder and property updates.
- A public iOS RTL regression showed that the local bar received the new semantic
  attribute/trait but kept stale item positions. Changed direction now invalidates
  and completes that UINavigationBar's own layout. The independently verified
  native mapping uses a bar-local iOS 17+ layout-direction trait override; no new
  structural layout pass, native size return or navigation ownership is added.
- Public action removal exposed a frameless item incorrectly entering the existing
  view-publication boundary. `NativeControlRootElement` now leaves that direct item
  removal to its parent's canonical ordered item batch. View/ancestor publication
  remains unchanged. A navigation-epoch regression failed before this correction
  and passes after it; genuine iOS removal and sheet restoration also pass.

Flutter API verified: complete IconButton (four 26-entry constructors and 26-entry
styleFrom), IconButtonTheme/Data and AppBar (34 constructor entries), as recorded
in the [implementation audit](../API_FIDELITY.md#stage-3-iconbutton-and-native-appbar-implementation-audit).
Flutter baseline: 3.47.2 / Dart 3.13.2, revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`.
Intentional deviations: native fitting, profile feedback/help, native item grouping
and inner geometry, platform toolbar heights and limited title/glyph projection.
On iOS 26, standard and tonal profiles use native `.glass()`, filled uses
`.prominentGlass()`, and outlined uses `.clearGlass()` with public native stroke
configuration. Standard/tonal share the platform's base glass appearance unless
explicit styling differentiates them; this is not Material tonal rendering.
Older iOS uses `.plain()`, `.filled()` and `.tinted()` fallbacks, with native stroke
for outlined. Android's reorder identity exception is platform-specific.
Older-system fallback appearance/RTL is not established by iOS 26 evidence.

Focused verification (diagnostics/captures outside the repository under
`/tmp/natively-stage3-icon-appbar-20261013/`):

| Layer | Actual result / remaining stopping condition |
|---|---|
| Dart | 11 IconButton/AppBar and 21 existing publication cases passed together (32), including retained/fresh title dependencies, keyed action State/Element/node identity, dependency isolation, callback-only/unchanged sparse updates, theme, fitting, rejection and frameless removal under a navigation epoch. Six family-2 measurement wire cases passed. The 57 accepted frameless-node/diff/control/publication cases are reused, not added to the total as distinct cases. |
| Android host | Four focused Robolectric tests passed: affected-only reorder, IDs/current callbacks and old-item rejection; current state/tint/accessibility on replacement; ordinary retention/removal/reset cleanup; invalid-frame/final-parent rejection before mutation. These are not native input evidence. |
| iOS public RTL | Paired hosted inspection and genuine XCUI input each entered one test and passed on iPhone 17 Pro / iOS 26.0. Reordered Save/Back actual hit-target positions mirrored after a public Directionality update. |
| iOS visible feedback | Actual held public-demo frames were inspected for all four standalone profiles and the genuine system bar item. Native glass/contact feedback is visible; this does not alone prove the complete runtime flow. |
| iOS complete flow | Run 9 passed on iPhone 17 Pro / iOS 26.0: `testIconButtonAppBarPublicInspection`, one test / zero failures / 74.438 seconds; independently driven `testNativelyIconButtonAppBarPublicFlow`, one test / zero failures / 49.305 seconds. Genuine input covered callbacks, no-op rebuilds, state/tint updates, held updates, cancellation/scrolling, RTL, removal and actual sheet restoration. The observer recorded 49 frames, all four held profiles, system-item contact and zero identity failures. |
| Android public | BLOCKED before application acceptance: API 36 control emulator reported boot complete, but unrelated Home input failed (exit 20), window/input services were missing and system_server diagnostics showed watchdog/startup failure. The final bounded check independently still reported `Service input: not found` and `Can't find service: window`. No healthy independent control existed; no public runtime pass or standard-profile visible-feedback claim. Test APK build passed but is not acceptance. No wipe/configuration loop or production compensation. |

Run 8 already reached removal/restoration with zero identity failures, but its
observer checked `tintColor` instead of the configured icon's
`baseForegroundColor`, then ended the hosted app before the independent driver
could read the terminal counter. Those two test-observer errors were corrected
without weakening the requirements. Run 9's contact-update, disabled, selected,
reorder, removal, sheet and restoration observations are all true. Earlier failed
results and captures remain outside the repository alongside the passing results.

The shared public Dart entry point is
[`icon_button_app_bar_demo.dart`](../../examples/counter/lib/icon_button_app_bar_demo.dart),
with real root/sheet presentation. The Android test retains genuine input and
nonzero intermediate-pixel feedback requirements. Finite stopping criteria remain:
complete iOS and Android public flows, affected-only actual MenuItem replacement,
unchanged native identity/zero redundant updates, latest callbacks and cleanup,
four profile feedback/RTL/focus/accessibility, cancellation/scrolling and local
sheet geometry. A populated registry, build success or native state flag cannot
substitute for these gates. API admission stays pending until affected gates pass.

Final hygiene: six affected Dart source/test files analyse without issues;
formatting and whitespace checks pass; the architecture check reports 12 packages
and zero violations. Relative documentation paths resolve. The index remains
empty, and unrelated pre-existing working-tree content is preserved.

Unrelated root-analysis failures remain at
`benchmark/flex_benchmark.dart:30`,
`benchmark/text_measurement_benchmark.dart:32`, and
`test/layout/text_measurement_regression_test.dart:17`: their fake measurement
adapters lack existing button-measurement methods. They are not silently excluded
or repaired here. ADR-0036 remains Proposed/BLOCKED. No staging, commits or pushes.

### Existing Pixel 10 Android continuation — 2026-10-13

**Android public acceptance remains incomplete.** The owner's existing
`Pixel_10_Pro` was already running as `emulator-5554`; no new AVD, configuration
change, wipe or reboot was performed. It runs Android 17 / API **37**, Google Play
16 KiB arm64 image revision 6 from
`android-37.2/google_apis_playstore_ps16k/arm64-v8a`, emulator 37.2.12, with the
existing automatic graphics setting. This is not the previously required API 36
evidence, even if a complete flow eventually passes here.

The brief initial control check displayed Clock and switched to Timer through
real touch input. The current Stage 3 app and instrumentation APK built and
installed successfully; the actual public demo's initial rendered frame and
measured input targets were inspected. `iconButtonAppBarPublicDemo` entered its
test method and ran for **59.568 seconds**, one test / one failure:
`Visible native feedback for profile 1` (filled). Before that failure, genuine
input verified latest callbacks, parent rebuild retention, keyed reorder with
only Save's MenuItem replaced, retained item IDs, selected/disabled/accessibility
and tint updates. Standard-profile held feedback passed the nonzero rendered
pixel assertion and was visually confirmed against its resting capture. Those
partial results do not establish the complete flow or all four profiles.

Filled resting and held captures contained no changed pixels inside the measured
button bounds, although the native pressed assertion passed. Native configuration
inspection still maps this control to the installed MDC filled-icon resource and
managed ripple; no demonstrated correction is established. A diagnostic-only
retry retained every assertion and would record ripple state and a later held
frame on failure. It instead failed at `startActivitySync` before any interaction:
**47.563 seconds**, one test / one failure, Activity launch did not complete within
45 seconds. Its main-thread snapshot was in MaterialShapeDrawable/RippleDrawable
drawing, which alone does not prove a Natively defect.

Independent concurrent diagnostics identify System UI PID 12078 and launcher PID
6347 producing multi-second frames, system-server skipped frames, and repeated
UWB service aborts because `/dev/uwb0` cannot open. Bringing the already-running
Clock forward then took **10.875 seconds**. No ANR was reported by `lastanr`.
These establish degraded system responsiveness during the retry; the exclusive
cause of the initial filled-feedback failure remains unresolved between native
feedback/configuration and delayed frame presentation. No timing assertion was
weakened, no native workaround was introduced, and no further retry or TextButton
H4 run followed this unhealthy control result.

Diagnostics, APK/build results, input evidence and inspected frames are preserved
outside the repository at `/tmp/natively-pixel10-acceptance-20261013/`.
The temporary test diagnostic was removed, restoring the exact pre-run test
contents. Production code and acceptance requirements are unchanged. Remaining
Stage 3 gates include filled/tonal/outlined rendered feedback and the rest of the
complete flow: focus, RTL, held updates, cancellation/scrolling, removal and sheet
restoration. Completed iOS and deterministic evidence is reused unchanged.

### Feedback observation corrected — 2026-10-13

**Complete Android public flow PASS on Pixel_10_Pro / API 37:**
`iconButtonAppBarPublicDemo`, one test / zero failures / **37.174 seconds**.
This supersedes the incomplete continuation above for that device; it does not
provide API 36 acceptance or promote the public surface automatically.

The owner's live observation was correct. The previous comparison missed the
filled control's visible release transition. The existing test now captures
multiple contact and release frames in memory through UiAutomation, using real
touch input and actual measured screen bounds. Input injection does not wait
for synchronous completion during these captures; PNG encoding happens only
after the sequence. Requested/returned capture times are recorded rather than
assuming a requested offset is the actual rendered-frame time. The nonzero
rendered-pixel assertion, native pressed assertion and remaining flow are intact.
No production ripple configuration or animation was changed.

The final filled control's contact captures were unchanged; its first two
release captures changed **11,710** and **11,676** pixels within
`[428,609][584,765]`, with capture request/return offsets 18/301 and 301/669 ms
after release. The resting and intermediate rendered captures were visually
inspected and show genuine native feedback. Maximum changed-pixel counts for
standard/filled/tonal/outlined were **11,753 / 11,710 / 11,753 / 11,753**.
The full flow also passed callbacks, retained controls/backgrounds, affected-only
MenuItem replacement, keyed ordering/item IDs, selected/disabled/accessibility
configuration, focus, RTL, contact-time styling, cancellation/scrolling, removal
and actual sheet/restoration checks. Completion reports four retained profiles
and one reorder replacement.

Counter's existing Android template lacked `android:supportsRtl="true"`.
[Android ignores RTL APIs](https://developer.android.com/guide/topics/manifest/application-element#supportsRtl)
without this application capability.
The manifest now enables it; the existing project-generation test verifies its
preservation in generated apps. That focused test and analysis pass. No native
host, reconciliation or public API change was needed for RTL.

Before the complete pass, one corrected contact/release attempt failed Activity
launch at 45 seconds (**49.468 seconds**, one test / one failure) and never
reached the feedback check. Its blank frame and system latency remain historical
environment evidence, not a demonstrated button defect. No emulator
configuration, wipe or reboot was performed. The later app frame was visibly
correct before running acceptance.

Logs, trace and inspected frames are outside the repository at
`/tmp/natively-icon-feedback-timing-20261013/`, including
`stage3-release-rtl-public.txt` and `stage3-final-frames/`. Completed iOS,
Dart and focused Android native evidence is reused. TextButton H4 was run
independently and remains blocked at removal/publication; see its
[current record](stage_2_text_button_implementation.md#independent-pixel-10-h4-continuation--2026-10-13).
No staging, commits or pushes.

## Controller-managed iOS ownership correction — 2026-10-13

**Ownership direction approved; implementation BLOCKED before production edits.**
The owner rejected a standalone UINavigationBar inside Scaffold while the actual
navigation controller's bar is hidden. Genuine UIKit components alone did not
establish controller-managed geometry, safe areas, transitions or scroll-edge
behaviour. Prior standalone evidence is retained but does not satisfy this task.
Android's complete API 37 result and unaffected IconButton evidence remain valid;
TextButton H4's Android blocker remains separate.

### Existing owners and approved mapping

| Responsibility | Existing owner / correction |
| --- | --- |
| AppBar/title/action lifecycle | `AppBar`, mounted Text/icon projection, keyed Elements and current node-ID callbacks; retain these. |
| Route association | `MountedNavigationHost` and `NavigationPresentationRoot`, matched to `NativelyPageNavigation`'s navigator/presentation/controller map. Reject an absent or ambiguous eligible owner. |
| Native chrome | The existing controller's bar and each `NativelyRouteViewController.navigationItem`; no standalone iOS bar or custom action views. |
| Native items and updates | `NativeControlRootElement`, `NativeNode`, `NativeDiffer`, existing iOS registry and Phase A/B mutation owners. Retain real UIBarButtonItems; validate non-view AppBar configuration parents rather than emit placeholder frames. |
| Body geometry/media | Existing UIKit route measurement, route NATE v2, MediaQuery, Scaffold and ADR-0035 residual-media consumers. No second bar rectangle or environment channel. |
| Navigation/interaction | Existing `willShow`/`didShow`, transactions, readiness and acknowledgement. UIKit owns visible-bar transitions; ADR-0024 retains the no-chrome fallback. |

The [ADR-0024 amendment](../adr/0024-ios-no-chrome-interactive-page-pop.md#phase-15-controller-managed-chrome--approved-ownership-2026-10-13)
and [ADR-0037 Section I correction](../adr/0037-button-content-projection-and-native-fitting.md#controller-managed-ios-appbar--approved-direction-and-preparation-blocker)
record the approved direction before implementation. No new abstraction is
established as necessary. Extend existing owners only after resolving ordering.

Public API remains `AppBar(title: const Text(...), actions: [IconButton(...)])`.
On iOS, explicitly reject non-null `toolbarHeight`; the default selects UIKit's
managed geometry. Android's height and MenuItem exception remain unchanged.
The existing full Flutter 3.47.2 / Dart 3.13.2 inventory in Section 2 is reused;
controller-owned sizing and native default back affordances are intentional
native deviations, not admission of Flutter's other deferred parameters.

Visibility must follow the actual destination and restoration, including mixed
AppBar/no-AppBar push, pop, replacement and cancelled swipes. A global presence
flag is insufficient. Offscreen routes retain their own items. Removal clears
only the owning route; retirement/reload/restart use existing lifecycles.
Current directly presented modal/sheet controllers have no navigation controller
and are ineligible for native AppBar. Reject them explicitly rather than borrow
the presenter or alter their containment. Preserve bare sheet presentation and
restoration; the former sheet-AppBar fixture needs revision under this boundary.

Managed safe areas are aggregate native measurements in the actual local route
viewport. Do not add a separate status/bar height or allocate the old iOS slot
again. Preserve behind-chrome content and deliver residual top information to
explicit SafeArea/automatic scroll padding once. Exact normal/extended fixtures
must use independently measured UIKit geometry, not the old 56-point rectangle.
No production geometry or supported-surface claim is changed in this task.

### Earliest blocker and required owner decision

1. [Mounted host](../../packages/natively_widgets/lib/src/navigation/mounted_host.dart)
   omits route content until the first measured environment. AppBar cannot yet
   configure its controller before that measurement through ordinary mounting.
2. [Transaction binding](../../packages/natively_widgets/lib/src/navigation/transaction_commit.dart)
   queues content-ready and begin with the content's first materialisation batch.
3. [Route controller](../../native/ios/Sources/NativelyIos/NativelyPageNavigation.swift)
   `viewIsAppearing` publishes metrics, consumes one idle runtime frame, performs
   native layout and requires matching ready-generation before returning.
   Published phase-zero `viewDidLayoutSubviews` does not republish metrics.
4. Showing controller-managed chrome can change the measured safe area after
   body layout. `acceptsReady` compares live geometry with that generation.
   [Host application](../../native/ios/Sources/NativelyIos/NativelyIosHost.swift)
   currently validates navigation commands before application and projects bar
   configuration after its command loop; moving projection alone cannot prove
   final metrics → current body → readiness before the first frame.

The gap is established by source and the documented UIKit safe-area behaviour;
no new managed-AppBar runtime failure has been asserted. UIKit permits the
intended architecture. The conflict is Natively's initial preparation ordering.
Apple documents that [`viewIsAppearing`](https://developer.apple.com/documentation/uikit/uiviewcontroller/viewisappearing(_:))
occurs once per transition with current geometry. The
[navigation controller](https://developer.apple.com/documentation/uikit/uinavigationcontroller)
owns bar placement; manual frame/alpha repairs are not a solution.

**Exact decision required:** approve a narrowly specified change to the existing
preparation handoff that establishes route chrome before final authoritative
metrics and current-generation content-ready/begin. ADR-0023 already mandates
remeasure/re-layout when geometry changes before visibility; this request needs
its concrete bounded execution mapping in the current single-flush path. It is
not approval for another scheduler, recursive commit, layout retry loop, private
widget traversal, new navigation owner or ABI. The attached task explicitly
requires stopping for this canonical-preparation conflict. No such change has
been implemented or accepted here.

### Implementation sequence and finite gates after review

1. Resolve the preparation handoff at the existing mounted-host, transaction
   binding and route-controller boundary, with failure before stale publication.
2. Implement exact route-scoped, non-view AppBar configuration in the existing
   model/registry/validators; retain keyed UIKit items and sparse updates.
3. Integrate destination visibility and existing interaction eligibility; remove
   the standalone iOS bar and duplicate Dart geometry without changing Android.
4. Verify native-measured normal/extended body/media composition and ineligible
   owner errors; adapt the existing public demo without changing bare sheets.
5. Complete the focused gates below, then update API fidelity/supported surface.

| Gate | Existing layer and finite requirement |
| --- | --- |
| Preparation and failure | Existing navigation transaction, mounted-host and iOS host tests: initial/changed measured generation; no ready/begin for stale body; whole-batch validation; non-recursive bounded completion and coherent rollback. Expected ordering is independent of implementation. |
| Configuration and identity | Existing widget/native-item diff and iOS host tests: exact nearest eligible route, duplicate/unowned/sheet rejection, no iOS bar frame, keyed title/actions, latest callbacks, zero redundant updates, removal and retirement. Android ownership unchanged. |
| Native geometry and appearance | Existing public AppBar demo on iPhone 17 Pro/iOS 26 against an independent controller-managed UIKit app: measured normal/extended bounds and residual safe areas, real Liquid Glass grouping, intermediate held/released frames, actual body scroll and normal/scroll-edge appearance where supported. Registry presence is insufficient. |
| Native navigation | Same demo/reference: push/pop/replace between chrome/no-chrome pages, actual back-button input, edge/content-area completion and cancellation, RTL and light/dark. Assert unchanged logical stack on cancel and exactly-once terminal acknowledgement on completion. Verify built-in visible-bar interaction before choosing it. |
| Isolation/lifecycle | Existing navigation acceptance: one nested Navigator case, bare native sheet presentation/dismissal/restoration, retained callbacks/items and cleanup, compatible hot reload, restart and scoped retirement. Reuse passing cases whose ownership is unchanged; run affected managed-chrome cases only. |

Stop if the handoff cannot preserve authoritative first-frame geometry, native
interaction ownership, validation or existing acknowledgement. No guessed
geometry, fake glass, custom visible-bar animator or passing-state-only substitute
is acceptable. Actual running iOS integration remains **not implemented/not
verified**. Only these records were changed; no staging, commit or push.


## Controller-managed implementation authorised — 2026-10-13

Status: **IMPLEMENTING — native acceptance pending**. The owner has approved the
provisional-to-authoritative preparation handoff recorded in ADR-0023, ADR-0024
and ADR-0037. Earlier BLOCKED entries describe the pre-approval state. No public
API expansion is admitted: one AppBar, native title/actions, Android height
unchanged, and explicit iOS toolbarHeight rejection. The finite acceptance above
remains required; historical standalone-bar results do not establish managed-bar
visual or navigation acceptance.


## Approved primary-scroll integration — 2026-10-13

The owner approved nullable `primary` as the only added public API and UIKit
automatic scroll integration. The [complete audit](../API_FIDELITY.md#primary-scroll-correction--2026-10-13)
records the pinned signatures, unchanged omissions and intentional deviations.
The correction is present in the working tree; **owner visual/swipe acceptance
is not claimed**.

Existing abstractions inspected: Scaffold's measured child configuration;
ScrollView/BoxScrollView, SingleChildScrollView and LazyViewport; NativeControlRoot
structural invalidation; ADR-0035 scoped layout configuration; native scroll
properties and logical-offset mapping; PageNavigation's existing route registry.
The private primary-scroll widget/layout adapter is necessary to resolve the
first eligible mounted scroll before dependent lazy padding/layout. It uses
those owners and the existing Element tree, not another scheduler or registry.

Ownership analysis: Dart owns candidate selection and structural layout;
Natively transports selection and associates the exact existing route controller;
UIKit owns automatic adjusted insets, resting offset and navigation chrome.
Previous `.never` plus Dart safe padding prevented UIKit's normal integration.
The internal `contentScrollView` Boolean uses ordinary property mutations;
packet layouts and mutation framing do not change. Pop eligibility, fallback,
direction, containment and title configuration were not changed by this task.

| Property | Before (recorded extended iOS path) | Reference A | After: root / push from AppBar / push from no-AppBar |
| --- | --- | --- | --- |
| Scroll frame in route | `(0,0,402,874)`; non-extended path previously allocated top | `(0,0,402,874)` | All `(0,0,402,874)` |
| Adjustment | `.never` | `.automatic` | All `.automatic` |
| Adjusted insets | `(0,0,0,0)` | `(116,0,34,0)` | All `(116,0,34,0)` |
| Resting offset | `(0,0)` | `(0,-116)` | All `(0,-116)` |
| Route content scroll | nil | reference scroll | Each route's own scroll |
| Dart top allocation / synthetic top padding | Allocated or synthetic according to extension flag | none | Neither on managed primary path (deterministic checks) |

Evidence is outside the repository in `/tmp/natively-primary-scroll-20261013`:
`root.txt`, `from-bar.txt`, `from-plain.txt`, `dart-final.log` (32 focused cases),
`native-scroll-test.log` (one route-association/pop-ack regression, 1.246 s),
`reference-swipe.log` (XCUICoordinate edge gesture passes, 11.891 s), and
`natively-swipe.log` / `swipe-plain.log` (the same gesture fails to pop Natively).
Public push and explicit return pass after correcting scroll validation to use
the existing actual route owners, including the retiring route until its ordinary
acknowledgement. This preserves the AppBar validator's existing lifetime boundary.
No native interaction eligibility changes were made to conceal the swipe failure.

Deterministic cases cover nested scroll exclusion, sibling order, opt-out,
retained identity, controller conflict and separate presentation roots. Explicit
SafeArea non-scroll geometry is checked independently. Android runtime and owner
visual acceptance remain unverified for this correction. Existing earlier native
evidence is preserved; no broad acceptance programme was repeated.

**Incremental-update correction (2026-10-18).** The private primary-scroll
Element previously called `markNativeStructureChanged()` on every compatible
update. Any rebuild above an eligible `ListView`/`ScrollView` therefore forced full
native rematerialisation. That merged the rebuild and native-synchronisation domains.
It surfaced as the existing `native_controls_test.dart` ListView text-scale cases
failing (empty property change set). Selection depends only on candidacy and
route structure, and mount/unmount already reports structure. Re-selection
now runs only when `candidate` changes. No public API, selection rule or native
behaviour changed. The full `natively_widgets` suite (789) passes.

### Developer-facing notes example

After the integration landed in the working tree,
[`app_bar_example.dart`](../../examples/counter/lib/app_bar_example.dart) was
added under the existing `examples/counter/lib/` convention. It uses only the
admitted router, route, Navigator, Scaffold, AppBar, IconButton, Icon, ListView,
SafeArea, Padding, Column, Text, TextButton, SizedBox, key and text-style APIs.
The two icons are `Icons.save` and `Icons.check`. Native semantic foregrounds
and background are left to their defaults; margins are ordinary row padding.
There is no platform branch, bar-height adjustment, explicit scroll padding,
timer, acceptance control or extension flag.

The existing `icon_button_app_bar_demo.dart` remains at its original path with
an acceptance-fixture header. ControlTests.swift, RunnerTests, Android
CounterAcceptanceTest and existing evidence/docs refer to it. Moving it would
unnecessarily change the accepted entrypoint and its recorded commands. No
fixture behaviour or test assertions were changed for the new sample.

The actual sample ran on iPhone 17 Pro / iOS 26. Disposable XCUITests outside the
repository captured root rest, root scrolled, detail and native-back frames in
both appearances, and activated the native back button: light 9.283 s, dark
9.277 s, one test each, zero failures. Captures were visually inspected: content
is below the bar at rest, rows pass beneath it on scroll, and the non-scrolling
detail stays below it using explicit SafeArea. The screenshots and harness are
in `/tmp/natively-primary-scroll-20261013/notes-{light,dark}-*.png` and
`sample-ui/`. The original light simulator appearance was restored.

Focused analysis reports no issues; the sample's format check passes. Android,
API 36, large text sizes and the full prior acceptance programmes were not run
for this sample. The managed-AppBar edge-swipe failure above is still unresolved;
native back-button success does not supersede it. Owner visual/swipe acceptance
remains pending.


## Pre-push chrome handoff correction — 2026-10-13

The owner-approved correction is present in the working tree. Previously the
first route frame ran from `viewIsAppearing`, after `pushViewController` had
already chosen a hidden-bar transition. The real AppBar then arrived during the
push. The prior trace/reference comparison is retained outside the repository
in `/tmp/natively-appbar-transition-20261013/REPORT.md`.

Existing abstractions inspected: `NativelyPageNavigation.prepare`,
`advancePreparation` and `applyChrome`; `NativelyRouteViewController` metrics,
readiness and appearance; the host's existing AppBar registry/route binding; and
Dart's existing navigation transaction commit. No new abstraction is necessary.
The existing asynchronous preparation now consumes generation 1 through the
ordinary runtime-frame callback **before** pushing each incoming page. It uses
the current navigation-controller viewport provisionally and mounts the actual
Dart subtree, allowing the destination's real navigation item to be configured.
A route without an AppBar stays genuinely barless. `viewIsAppearing` still
publishes authoritative destination geometry as generation 2; provisional
geometry cannot admit content readiness or attachment. Bare modal/sheet
preparation retains its appearance-time provisional frame.

Ownership analysis: Dart owns widget construction and structural layout;
Natively owns preparation and binding the destination's actual chrome; UIKit
owns the bar transition, safe areas and navigation animation. UIKit needs the
correct destination configuration before the push. The former late publication
was the insufficient handoff. No offset, animation, gesture, title, containment,
Android, public API or ABI change was added. ADR-0023 and ADR-0037 record this
ordering correction; the existing ADR-0024 no-chrome fallback is preserved.

Verification uses the actual public runtime and existing XCUICoordinate edge
input. Evidence, disposable driver, recordings and pre-change source snapshots
are in `/tmp/natively-prepush-chrome-20261013`.

| Verification | iPhone 17 Pro / iOS 26.0 | iPhone 18 Pro Max / iOS 27.0 |
| --- | --- | --- |
| Native page suite | 17 tests, zero failures, 8.208 s | 16 passed; one existing failed-push rollback test failed |
| New pre-push chrome regression | Passed: visible→visible, visible→hidden, hidden→visible; real item before push; no provisional attachment | Passed, same assertions |
| Notes app: scroll, push, edge back, second push, native back button | One test, zero failures, 17.623 s | One test, zero failures, 18.665 s |
| Existing mixed-stack fixture: no-bar cancellation/pop and visible-bar pop to no-bar page | One test, zero failures, 21.514 s | One test, zero failures, 24.292 s |

The iOS 27 failure in `testProductionPagePreparationCommitAndNativePop` starts
when a deliberately unready incoming push faults rather than settling rollback;
18 assertions fail in that single test. Running that exact test against the
**pre-change** page-navigation source and tests in a disposable package reproduces
the same 18 failures (`baseline27.log` / `baseline27.xcresult`, 4.777 s). It is a
remaining pre-existing iOS 27 limitation, not a passing suite and not repaired by
this bounded handoff change. No working-tree source was reverted for comparison.

Intermediate frames from `notes26.mp4` and `notes27.mp4` were visually inspected:
the back control appears at the leading side during the push rather than being
introduced by a late bar-unhide. The notes app is left available on both
simulators. **Owner visual/swipe acceptance is not claimed.** Dark appearance,
Android, physical devices and the full modal/sheet acceptance programme were not
repeated. This task changes page preparation only and preserves earlier evidence.
Whitespace and local documentation-link checks pass. Nothing was staged,
committed or pushed.

## iOS 27 failed-preparation rollback observation — 2026-10-13

The premature rollback fault reported above is corrected through
`NativelyPageNavigation.observePreparationRollback`. A disposable trace of the
original failing test established that iOS 27 returns from the existing
`setViewControllers(previousPages, animated: false)` request with the incoming
push still active and its destination still in the stack. The observer treated
that intermediate projection as a terminal restoration failure. UIKit subsequently
applies the already-requested restoration; issuing another restoration is unnecessary.

Existing abstractions inspected: `rollbackPreparation`,
`restorePreparationProjection`, `observePreparationRollback`, route
`viewDidDisappear`, navigation `didShow`, and transaction settlement/acknowledgement.
Reason a new abstraction is necessary: none. A mismatched projection now waits
while UIKit has a transition coordinator. The existing disappearance and
`didShow` callbacks recheck it. A terminal mismatch still faults. Settlement
still requires the exact previous projection and detached failed destinations;
resource release still requires acknowledgement. No chrome, gesture, animation,
offset, timer, public API or ABI change is part of this correction.

Ownership analysis: Dart owns logical route configuration and layout; Natively
owns the restoration request, projection verification, settlement and resource
release; UIKit owns execution and timing of its in-progress transition. The
existing observer incorrectly assumed synchronous restoration. Its existing
lifecycle callbacks are sufficient to observe completion. Apple's
[`setViewControllers`](https://developer.apple.com/documentation/uikit/uinavigationcontroller/setviewcontrollers(_:animated:))
and [`didShow`](https://developer.apple.com/documentation/uikit/uinavigationcontrollerdelegate/navigationcontroller(_:didshow:animated:))
are the public APIs used; this particular deferred ordering is empirical iOS 27
evidence, not a documented timing guarantee.

Evidence is outside the repository in `/tmp/natively-rollback27-20261013`.

| Focused verification | Result |
| --- | --- |
| Native page suite, iPhone 17 Pro / iOS 26.0 | 20 tests, zero failures, 9.948 s (`native26.log`, `native26.xcresult`) |
| Native page suite, iPhone 18 Pro Max / iOS 27.0 | 20 tests, zero failures, 12.825 s (`native27.log`, `native27.xcresult`) |
| Three new regressions against pre-fix source in a disposable package | All three fail, 31 assertion failures (`regression-red27.log`, `regression-red27.xcresult`); no working-tree revert |

The new cases cover AppBar→AppBar, AppBar→no-bar and no-bar→AppBar failed pushes.
They verify retained controllers, navigation item and content identity, restored
chrome, one rollback settlement, and resource/gesture eligibility after
acknowledgement. The existing no-bar rollback/native-pop case also passes.
Earlier public-runtime and genuine-input evidence above is preserved, not rerun.

**Remaining first-visible-frame limitation:** the diagnostic trace records
`didShow` for the deliberately unready incoming page before UIKit restores the
previous page. A disposable `popToViewController` comparison showed the same
deferral and was not adopted. Recovery passing does not prove that the failed
page remained invisible. The owner subsequently accepted [ADR-0023 Option C
(2026-10-13)](../adr/0023-native-navigation-and-routing.md#accepted-correction-current-generation-readiness-and-recovery--2026-10-13):
successful push reporting and logical stack commitment require current-generation
content attached by a successful commit; failed preparation requires observed
restoration or fault, and the failed destination may be briefly visible before
recovery. The earlier first-frame requirements above apply to successful
preparation, not a guarantee of invisibility on failure. Visible failed-page
frame count remains unverified; the application-hosted iOS 27 recording is a
non-blocking verification item in that amendment. No visual acceptance is claimed.
No custom transition or compensating interaction was added. Android, modal/sheet acceptance and the broad prior programmes were not
rerun. Nothing was staged, committed or pushed.

## Re-appearance generation correction — 2026-10-19

`viewIsAppearing` used `publishMetrics(force: true)` on every appearance. A staged
route re-attached to the window therefore minted a new generation with an
unchanged environment, which invalidated its readiness and DRAWABLE proof. Only
the first authoritative appearance is now forced; it must still supersede the
provisional pre-push sample. Later appearances publish real environment changes
only. The ordering, chrome and gesture behaviour of the pre-push correction are
unchanged. Several stale RunnerTests handlers that treated provisional
generation 1 as authoritative were updated; details and evidence are in the
[TextButton record](stage_2_text_button_implementation.md#lazy-entry-amendment-implemented-and-h4-accepted--2026-10-19).
The iOS 27 Gate E staging, recovery, retirement and prepublication-sequence tests
pass, as do the page-navigation package tests.

## Managed-AppBar edge-swipe re-verification — 2026-10-20

**The edge-swipe failure recorded under the primary-scroll integration
(13 Oct) no longer reproduces.** No code was changed for this check. The
original failing logs (`/tmp/natively-primary-scroll-20261013`) no longer exist,
so the cause cannot be proven by direct comparison. The likely fix is the
later same-day [pre-push chrome handoff correction](#pre-push-chrome-handoff-correction--2026-10-13).
Before it, the destination's AppBar arrived during the push, after UIKit had
already chosen a hidden-bar transition. That correction's own evidence already
included a passing notes-app edge back.

Unchanged genuine-input XCUITests on iPhone 18 Pro Max / iOS 27.0:

| Flow | Result |
| --- | --- |
| `testNativelyNotesSwipe` (`app_bar_example.dart`, mid-height leading-edge swipe) | 1/0, 13.1 s |
| `testNativelyMixedChromeSwipes` (`icon_button_app_bar_demo.dart`; cancelled and committed swipes across no-chrome and AppBar pages) | 1/0, 24.0 s |
| `testNativelyManagedPrimaryPush` → `testNativelyManagedPrimarySwipeAndPushFromPlain` → `testNativelyManagedPrimarySwipeToPlain` (the recorded failing mid-height swipe over primary-scroll content, to root and to a no-chrome page) | 3 consecutive rounds, 7/7 passed |

A manual partial leading-edge drag on the managed AppBar page (to about 120 pt and
back) was cancelled by UIKit and settled on the same page. The page then accepted
a tap ("Rebuild parent", rebuild count 1). UIKit owns the gesture throughout; no
Natively interaction state was involved. Owner visual/swipe acceptance of the
AppBar and IconButton surface is still the owner's to give; this record only
removes the unresolved-failure blocker.
