# Single AppBar — API and native child-ownership investigation

**Current status (2026-10-21): implementation present, acceptance OPEN.**
The three review findings of 2026-10-21 are corrected, with regression tests
([checkpoint](#review-finding-corrections--2026-10-21)). iOS managed and profile
acceptance pairs pass on iPhone 18 Pro Max / iOS 27, and the Android public
flow passes on the Pixel 9 Pro Fold (API 37). Acceptance work on 2026-10-21
found and fixed three defects
([acceptance checkpoint](#remaining-acceptance-completed--2026-10-21)). A
second review found that checkpoint overstated its theme result and CI
coverage; the Android dark-mode mismatch it missed is now fixed
([corrections](#acceptance-review-corrections--2026-10-21)). Gaps listed there
remain open except where the [generated acceptance corrections](#generated-acceptance-review-corrections--2026-10-21)
below supply new evidence. Owner decisions and owner acceptance are outstanding,
and Phase 15 is not complete.

**Status on 2026-10-13 (historical): BLOCKED — controller-managed ownership approved; initial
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
Historical 13 Oct boundary: directly presented modal/sheet controllers had no
navigation controller and rejected native AppBar. The owner-approved
[23 Oct sheet amendment](../adr/0037-button-content-projection-and-native-fitting.md#sheet-owned-native-chrome-amendment--approved-2026-10-23)
supersedes this restriction for sheets only. Full-screen modals remain ineligible;
no presentation borrows the presenting page's bar.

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

## Review-finding corrections — 2026-10-21

**Three findings confirmed and corrected; the affected iOS and Android public
flows pass.** This is a subphase checkpoint. It is not AppBar admission
or Phase 15 completion. No ADR, ABI, navigation, layout-engine or scheduling
change was made.

### Findings and corrections

| Finding | Evidence (red before the fix) | Correction and owning module |
|---|---|---|
| 1. IconButton state colours without a fallback threw on unlisted states (`color!`) | Constructor `focusColor`/`hoverColor`/`highlightColor` reach `styleFrom` → `_TextButtonOverlay.withStateColors`. Resolving the default, disabled, focused, hovered or pressed state threw a null check. | `natively_widgets/text_button.dart`: a null colour resolves to null, so the native default applies; a fallback still wins. |
| 2. A compatible update bypassed AppBar title validation | Updating to `Text.rich`, `textAlign`, `semanticsLabel` or a two-line title was accepted and published. | `natively_widgets/app_bar.dart`: one `_validateTitle` contract, applied at creation and in `_AppBarTitleTextElement.update` **before** the widget is adopted. A rejected update throws with an unchanged snapshot and no batch; a valid update keeps the node ID and creates nothing. |
| 3. iOS inset ownership differed for an AppBar extracted behind a wrapper widget | The extracted bar got the generic top slot: a (146, 0) body offset and padding instead of the direct bar's (106, 106) non-scroll result, and its primary scroll was not full-bleed. | `natively_widgets/scaffold.dart` and `primary_scroll.dart`, below. |

The correction for finding 3 reuses existing owners only:

- **`isManagedAppBarElement`** (in `primary_scroll.dart`) is the single definition of a controller-managed AppBar: an `AppBar` native control with native-owned geometry. The primary-scroll classifier already had this test inline; Scaffold now uses the same definition rather than a second one.
- **`_ScaffoldTopChrome`** keeps the top slot's widget shape constant: `SafeArea(child: content)`, with only the edge flags varying. A managed AppBar's subtree, and any wrapper's `State`, is therefore never remounted when classification changes. The slot is classified inside its own layout pass, through ADR-0035 layout-local configuration (`runLayoutConfiguration`/`configureChild`). That is the mechanism Scaffold's body and `NativelyPrimaryScroll` already use.
- **No new invalidation hook.** An iOS AppBar has no layout node, so adopting or dropping one already dirties the slot. Reclassification therefore runs in ordinary layout. A rejected first attempt dirtied the slot from Scaffold's own `performLayout` and orphaned the flag; it was removed. The self-switching regression test covers this path.
- **`invalidateNativelyPrimaryScrolls` is unchanged.** Phase 11's primary-scroll contract was not reopened.

**Existing abstractions inspected:** `NativelyPrimaryScroll` `_isAutomatic`,
`hostsManagedAppBar`, Scaffold `_configureBody`/`_ScaffoldBar`, SafeArea,
ADR-0035 `MultiChildLayoutElement.configureChild`, `LayoutNode.markNeedsLayout`
and `NativeControlElement.hasNativeOwnedGeometry`.

**Reason a new abstraction is necessary:** Only the private
`_ScaffoldTopChrome` slot is new. A plain SafeArea cannot know whether its
mounted descendant is a managed bar until that descendant exists, and switching
widget shapes at build time would remount wrapper State. No public type,
registry, layout engine or navigation coordinator was added.

**Ownership analysis:**

- **Dart owns** the AppBar configuration and the Scaffold slot widgets.
- **Natively owns** classifying a mounted descendant as managed, and the Scaffold slot geometry.
- **The native platform owns** the bar: UINavigationController owns the iOS bar, its height and the safe-area adjustment (`contentInsetAdjustmentBehavior = .automatic`).

**Platform requirement satisfied:** UIKit, not Dart, insets content under a
controller-owned bar. A wrapped bar is the same native bar.

**Why the existing ownership was insufficient:** the classification looked only
at the direct `appBar` widget type, not at the mounted element.

### Tests

**Dart, written first.** The `review findings 2026-10-21` group in
`icon_button_app_bar_test.dart` covers:

- state-colour overlays in all states, ordinary and disabled;
- the constructor path;
- invalid and valid title updates;
- extracted bars with non-scroll bodies (extend behind false and true);
- primary-scroll full-bleed;
- chrome changes, with wrapper State retained and a generic-bar contrast;
- a bar that switches itself.

Final suites: natively_widgets 801, natively 105, natively_engine 93,
natively_ffi 93, all passing; analysis clean.

**iOS, iPhone 18 Pro Max / iOS 27, paired observer and driver,
`-parallel-testing-enabled NO`:**

| Pair | Result |
|---|---|
| `testManagedAppBarPublicInspection` + `testNativelyManagedAppBarPublicFlow` | Passed: observer 61.391 s, driver 45.829 s; heldFrames 10; failures 0. Observed: adjusted, cancelled-back, detail, disabled, extended, interactive-back, no-chrome, removed, reordered, restored, rtl, scrolled, selected, sheet. |
| `testIconButtonAppBarPublicInspection` + `testNativelyIconButtonAppBarPublicFlow` | Passed: observer 61.965 s, driver 46.961 s. Covers four profiles with genuine contact, retained UIKit items, reorder/removal, sheet/restore, disabled/selected, contact update and held bar items. |

Fixture orchestration was corrected; no assertion was weakened:

- **Managed observer.** Its "normal" state, an allocated body under the bar, is unreachable under the approved primary-scroll contract. It was replaced by a stricter check: the viewport must be full-bleed (`minY <= 0`, otherwise an identity failure), with UIKit automatic adjustment covering the top safe area ("adjusted"). The non-scroll allocated body, which "normal" approximated, is covered only by the Dart (106, 106) cases; native coverage of it remains open.
- **Profile pair.** It predated controller ownership, when the bar was a registry view. The root bar is now found through the heading's `navigationController`. The iOS sheet is ineligible for a managed bar, so the driver waits for "Bare sheet" rather than "Icon sheet". Android still asserts its native "Icon sheet" Toolbar.

**Android, Pixel_9_Pro_Fold, API 37: passing after two harness corrections.**
Evidence is in [stage_3_appbar_evidence/android_2026-10-21](stage_3_appbar_evidence/android_2026-10-21/README.md).

Before the corrections, `CounterAcceptanceTest.iconButtonAppBarPublicDemo`
passed the four profiles, feedback captures, focus/RTL, the held style update
and the cancelled drag. It then failed at "Removed action cleaned up"
(35.6–35.7 s): one Gradle run, one direct run and two unmodified reruns. One run
with a temporary pause passed, which showed timing sensitivity but no cause.

State-only diagnostics, with no added waits, separated the hypotheses:

- **Dart callback:** never ran (no toggle log; Dart still built three actions). This rules out a missed native update (H3).
- **Toolbar:** the same object was shown throughout, with three items. This rules out a stale-Toolbar read (H4).
- **Scroll position:** `NativelyScrollView` moved from `scrollY` 129 to 134 between the injected DOWN and UP, with no MOVE events.

The preceding cancelled drag (150 px in about 190 ms) had started a native fling,
and the tap arrived 7 ms after its release. Android's scroll view consumes a DOWN
during a fling to stop the fling, so no click reaches the child. That is
platform-owned behaviour, and Natively's state was correct throughout (H1, a
missed tap).

**Correction 1 (harness).** `reach` now measures a target only once its bounds
are equal across consecutive polls (at rest). This is a condition wait, not a
fixed delay.

The flow then stopped at "Dismiss sheet". The sheet's lazy ListView (ADR-0026
lazy viewport entries) had materialised rows only up to "Toggle selection", and
`reach` required a target to exist before it would scroll. The harness predates
lazy entries, which explains why the flow passed on Pixel 10 on 2026-10-13.

**Correction 2 (harness).** After a 2 s grace period, `reach` scrolls the shown
route's vertical scroll forward until the target is materialised. Existing
covered-target scrolling is unchanged. The single earlier full pass with a pause
presumably had the row materialised; that run's sheet state was not captured.

No assertion was weakened or removed, and no product code or scheduling was
changed. After both corrections: two consecutive passes, 1 test, 0 failures,
26.739 s and 26.720 s, each logging
`STAGE3_ICON_APPBAR_PUBLIC_COMPLETE retainedProfiles=4 reorderedReplacement=1`.

A UiAutomator server of unknown ownership (`com.wetest.uia2.Main` from
`/data/local/tmp/u2.jar`) had held the device's UiAutomation connection. It
blocked runs but did not cause the removal failure. With the owner's approval it
was stopped; nothing else on the emulator was changed.

### Acceptance gates: coverage and open items

| Gate | Covered by | Status |
|---|---|---|
| Standalone profiles, state, feedback, callbacks, hit targets | iOS profile pair; Android `iconButtonAppBarPublicDemo` | Passed on both platforms. |
| Hosted actions; title/action updates, reorder and removal | iOS managed and profile pairs (retained UIKit items); Android demo (affected-only replacement, removed item ID); Dart title-update tests | Passed on both platforms. |
| Direction (RTL) | iOS managed "rtl"; Android RTL step | Passed on both platforms. |
| Scrolling and insets, behind on/off, wrapped bars | Managed "adjusted", "extended" and "scrolled"; Dart extracted-bar cases | iOS scroll body passed. The non-scroll native case is Dart-only (open). |
| Mixed routes, swipes and sheets | Managed "no-chrome", "interactive-back", "cancelled-back", "sheet" and "restored"; 2026-10-20 swipe re-verification; Android sheet Toolbar and restored root | Passed on both platforms. Android has no back-swipe or no-chrome flow in this demo (open). |
| Accessibility | Profile-pair traits/labels; hosted tooltip as the item label | Partial: no VoiceOver/TalkBack navigation pass. |
| Fallbacks (older native appearance) | — | Open: only the iOS 27 runtime was run. |
| UIKit reference comparison (`testManagedAppBarReferenceAppearance`, `testManagedAppBarNativeDirectionMapping`, `testManagedAppBarTitleAttributesPreserveNativeAppearance`) | See the [acceptance checkpoint](#remaining-acceptance-completed--2026-10-21) | Superseded: the reference app was repaired for iOS 27 and compared numerically against Natively on the same device. |
| Theme (light/dark), text scale, rotation/fold posture | — | Open. |
| Route replace, nested Navigator, scoped retirement (ADR-0025) | — | Open. |
| Hot reload/restart of mapped items | — | Open. |
| Android API 36 target | — | Open (only API 37 was run). |
| Owner visual and interaction acceptance | — | Owner's decision; a demonstration is to be prepared. |

API fidelity: the [2026-10-21 re-audit](../API_FIDELITY.md#review-finding-re-audit--2026-10-21)
classifies every pinned entry of IconButton (four constructors), `styleFrom`,
IconButtonTheme/Data, AppBar and Scaffold. No admission was widened.

The next documented scope, not started, is the remaining
[§7 acceptance](#7-finite-future-implementation-and-acceptance) for this same
AppBar/IconButton surface: the open gates above. After that comes admission in
the supported surface.

## Remaining acceptance completed — 2026-10-21

**Three defects were found and fixed. This checkpoint's original claim that the
executable gates were complete was overstated:** its Android theme row established
configuration and identity only, a dark-mode foreground/background mismatch
remained, and CI did not select the new tests' fixtures. See the
[corrections](#acceptance-review-corrections--2026-10-21). This is a
subphase checkpoint, not supported-surface admission or Phase 15 completion. No
ADR, ABI, navigation-model, layout-engine or scheduling change was made.

Devices: iPhone 18 Pro Max / iOS 27.0 simulator and the `Pixel_9_Pro_Fold` AVD
(API 37). Captures are in
[stage_3_appbar_evidence/acceptance_2026-10-21](stage_3_appbar_evidence/acceptance_2026-10-21/README.md).

### Defects found and fixed

| Defect | Evidence | Correction and owning module |
|---|---|---|
| Recreating a nested Navigator stalled publication | The lifecycle observer never saw the recreated nested route, and the screen stayed on "Nested retired". The app logged `StackElement has no native node` from `_candidateNativeIds`, which `_resolvePublicationBoundary` calls. | `natively_widgets/native_control.dart`: `_candidateNativeIds` and `_immediateNativeRoots` now skip node-less hosts (`isNativeContainer`), as materialisation already does. An unclipped Stack, which Scaffold composes, is layout-only. These traversals came from the ADR-0026 publication work, which is why the Phase 14B recreation evidence predates the defect. A unit-level reproduction was attempted and dropped: route pages build only after the native route mounts, which the unit harness does not simulate. The native observer is the red/green regression. |
| Android: default AppBar action icons had no theme tint | On a cold start in night mode the three action icons were invisible (dark on dark): an item without an explicit Dart colour got no tint. | `NativelyAndroidHost`: an item without a Dart colour takes the bar's Material 3 `colorOnSurfaceVariant`. The explicit colour is recorded on the item's node and always wins. |
| Android: live night switch left the Toolbar stale | The Activity handles `uiMode` itself, so the Toolbar's creation-time theme never re-resolved, while Natively text did. | The host's existing brightness block in `updateEnvironment` (already re-resolving unstyled TextViews) now re-resolves the Toolbar title colour and default icon tints from a fresh DayNight context. This applies the platform default only; it is not a Theme colour policy, so `backgroundColor`/`foregroundColor` stay deferred. Host test `appBarDefaultColoursFollowLiveNightModeAndKeepExplicitTint` takes its expected values from the fixed Material 3 Light/Dark themes, and failed (null tint) before the fix. |

Test tooling was also repaired. The pure-UIKit reference app trapped at launch on
iOS 27 (`_UIApplicationEvaluateRuntimeIssueForNoSceneLifecycleAdoption`), so its
earlier passes were iOS 26 only. It now adopts the scene lifecycle: a small
`ControlSceneDelegate` installs the root that `AppDelegate` prepares, plus the
generated scene manifest. Its reference behaviour is unchanged.

The fixtures were given proper padding. The demo's list sits in a horizontal
SafeArea with a 16 pt minimum, which also clears landscape cut-outs; vertical
insets are unchanged. The two new fixtures pad 16 pt inside their SafeArea, and
the tests assert that offset explicitly.

### Ownership analysis for the corrections

- **Dart owns** the widget tree, keyed identity and publication candidates.
- **Natively owns** the publication traversal and the host's live environment re-resolution.
- **UIKit/Android own** bars, keyboards, rotation and appearance resolution.

The traversal fix restores an existing convention; it adds no mechanism. The
Android colour fix reuses the host's existing live-brightness owner. No guard,
queue or state machine was added.

**Existing abstractions inspected:** `NativeHostElement.isNativeContainer` and
the materialisation traversals; `updateEnvironment`'s brightness block and
`currentTextColors`; the brightness-scoped themed contexts in
`NativelyMeasurementHost`; `makeAppBar`/`applyBarItem`.

**Reason a new abstraction is necessary:** none was added. A private
`appBarDefaults` helper and one node field hold the existing data.

### Gate reconciliation

| Gate (source) | Status | Evidence |
|---|---|---|
| Non-scrolling iOS body, direct and extracted (finding 3) | **Passed, new** | `testManagedAppBarPlainBodyInspection` with `managed_app_bar_body_acceptance.dart`, all five phases (direct/extracted × behind off/on, then direct again): media top 116 = UIKit safe top = bar bottom; padded content at 132; label and wrapper State retained. With Scaffold's old direct-type classification restored, the extracted phases fail (media 0, content under the bar). |
| Keyboard show/hide with editor identity (§7 insets) | **Passed, new** | Same observer: UIKit focus on the native field, keyboard (0, 609, 440, 347) shown then hidden; bar, item, label and editor retained; content stays at safe + 16. No keyboard-motion assertions (ADR-0036 not started). |
| Replace, nested Navigator, scoped retirement (controller-managed isolation/lifecycle) | **Passed after fix 1** | `testManagedAppBarLifecycleInspection` with `managed_app_bar_lifecycle_acceptance.dart`: A replaced by B (same controller, one route, A's controller released); nested managed bar on its own controller; retirement releases it (one owner); recreation shows a new nested bar; outer bar and item unchanged. |
| Hot reload / restart (§7, isolation/lifecycle) | **Passed, iOS** | `natively run` on the lifecycle fixture with SIGUSR1/SIGUSR2: an edited nested title reloaded in place (`Reloaded 1 of 198 libraries`) with stage-2 state retained; restart reset to route A and replayed the sequence. Captures `ios-hot-reload.png`, `ios-hot-restart.png`. Android reload/restart for AppBar was not run; Android ownership is unchanged and 14B's Android reload/restart evidence is reused. |
| Theme (light/dark), text scale, rotation (task brief, §7 brightness) | **Overstated; corrected below.** The checks established identity, configuration delivery, insets and text scaling only. Android light/dark appearance failed (pale foreground on white after a live switch) and is fixed in the [corrections](#acceptance-review-corrections--2026-10-21). | iOS `testManagedAppBarEnvironmentInspection` (public UIKit trait/geometry APIs). Android `iconButtonAppBarEnvironment` (`cmd uimode night`, `font_scale 1.5`, rotation 90°; no Activity recreation). Identity retained in every phase; insets track the bar; text rescales (iOS 24 → 52.6 pt, Android 58.5 → 87.75 px). |
| Reference comparison (controller-managed geometry/appearance) | **Passed, new** | Same device, before the padding change: UIKit reference and Natively both report safe (116, 0, 34, 0), bar (0, 62, 440, 54), scroll (0, 0, 440, 956) as the route's content scroll, adjusted (116, 0, 34, 0), offset (0, −116), no appearance overrides. After padding, the demo's scroll is inset 16 horizontally; all vertical quantities are unchanged. Non-scroll: UIKit content at the safe-area top equals Natively's measured edge. Visuals: `ios-uikit-reference-*.png` against `ios-baseline.png` and `ios-natively-scrolled.png`. |
| Public flows after all changes | **Passed** | iOS managed pair (14 checkpoints, heldFrames 9, failures 0) and profile pair. Android `iconButtonAppBarPublicDemo` 26.725 s (after the host fix) and 25.406 s (after padding). |
| Accessibility (§7: labels, traits, enabled/selected) | **Covered by existing evidence** | iOS pairs assert labels and traits; Android asserts content descriptions and enabled/checked state. A full VoiceOver/TalkBack navigation pass is not a documented requirement and was not added. |
| Android back-swipe, no-chrome, fold posture | **Not required by this scope** | The native-navigation gate is iOS controller-managed; Android's §7 requirement is the one flow above, with sheet restoration. |
| Older iOS fallback appearance (< 26) | **Owner decision** | No iOS runtime older than 27.0 is installed. |
| Android API 36 target (§7) | **Owner decision** | Your device rule limits Android runs to the API 37 Fold. |
| Owner visual/interaction acceptance | **Owner** | Evidence pack prepared; see the README in the evidence folder. |

### Owner decisions

1. **Android live night switch: window background.** Without a `Theme`,
   Scaffold paints no background. The Activity handles `uiMode` itself, so the
   window background stays light after a live switch, while Natively text, the
   profiles and (now) the Toolbar switch (`android-dark.png`). A cold start is
   consistent (`android-cold-dark.png`). This belongs to the window/environment
   owner (Phase 15A), not AppBar. Decide whether to take it into a 15A follow-up.
2. **`IconButtonTheme.of` fallback.** See the
   [re-audit](../API_FIDELITY.md#review-finding-re-audit--2026-10-21): add
   `ThemeData.iconButtonTheme` to match TextButton, or accept the deviation.
3. **Older iOS fallback.** Install an iOS 18 runtime for one profile-pair run,
   or record older-system fallbacks as not established.
4. **Android API level.** Accept API 37 (Fold) in place of the documented API 36
   target, or name an API 36 AVD you allow.
5. **Visual/interaction acceptance** of the demo on both platforms.

Earlier full-suite results remain valid for unchanged code. After these fixes:
natively_widgets 802 and natively 105 Dart tests, and 204 Android host unit tests,
all passing; analysis clean.

## Acceptance review corrections — 2026-10-21

**Four review findings are corrected. Acceptance remains open.** No ADR, ABI,
navigation-model, layout-engine or scheduling change was made. Nothing is staged
or committed.

### 1. Native regression selection in CI

**Root cause:** the iOS acceptance runner sends every RunnerTest it doesn't map to
a fixture into the shared native-only `main.dart` launch. The three new
application tests were unmapped, so CI would have run them against the wrong app.

**Correction (requested replacement):** the Python runner
(`tool/test_generated_ios.py`) and its reporter checks
(`tool/test_generated_ios_report.py`) are replaced and removed:

- `tool/src/ios_acceptance_selection.dart` holds the fixture map, inventory partition and outcome classification.
- `tool/test_generated_ios.dart` keeps the same options and environment variables, per-fixture CLI builds, `build-for-testing`/`test-without-building`, `xcresulttool` summaries, per-selection log/JSON/xcresult artifacts, `outcomes.json` and explicit SKIP/BLOCKED/FAIL reporting.
- `test/tool/ios_acceptance_selection_test.dart` ports the reporter cases and adds a zero-selected-tests case. Zero selected tests and inventory mismatches fail.
- CI (`platform-ci.yaml`) runs the test file, then the Dart runner. XCTest and xcodebuild remain the execution layer.

The three tests are mapped to `managed_app_bar_body_acceptance.dart`,
`managed_app_bar_lifecycle_acceptance.dart` and `icon_button_app_bar_demo.dart`.
A RunnerTest documented with `/// Runs with \`lib/<fixture>.dart\`` must select
exactly that fixture, or selection fails before any build. The regression proves
this by removing a mapping (fails, naming the native-only group), mismatching one
(fails), and checking that selections partition the whole inventory.

Checks:

- **Dart `--list`:** identical to the corrected Python output before removal (native 78; each new test on its fixture).
- **Focused tests:** 13 pass.
- **End to end:** `--only testManagedAppBarPlainBodyInspection` through the real runner on iPhone 18 Pro Max: PASS, with all artifacts.
- **Hardening:** the runner no longer copies `natively_links.json` onto itself when the app is `examples/counter`.

**Not corrected at the time (both since superseded):**

- *Superseded:* the four older AppBar observers (`testManagedAppBarPublicInspection`, `testManagedAppBarInitialFrame`, `testIconButtonAppBarDirectionInspection`, `testIconButtonAppBarPublicInspection`) fell into the native group. Every RunnerTest is now classified explicitly. These four select `icon_button_app_bar_demo.dart`, and three run with their paired ControlTests drivers. See the [generated acceptance corrections](#generated-acceptance-review-corrections--2026-10-21).
- *Superseded:* Android CI ran all 28 `CounterAcceptanceTest` methods against the generated `main.dart`. The Dart Android runner now selects explicit per-fixture groups (`main.dart`: 14; `icon_button_app_bar_demo.dart`: 2) and reports 12 other fixture-dependent methods as deferred. See the same section.

### 2. Android live dark-mode foreground/background mismatch

**Root cause:** the Activity handles `uiMode` itself, so nothing re-applies its theme
on a live switch. Natively text, the profiles and the Toolbar (earlier fix)
re-resolve, but three platform defaults were fixed when created:

- **Route background:** `NativelyRouteFragment.onCreateView` resolves `android:colorBackground` from the Activity theme once. This is the background visible behind content; with no Theme background colour, Scaffold paints none.
- **System-bar icons:** `MainActivity.applySystemBarAppearance` hard-coded light-background (dark) icons. They were invisible on the night cold start.
- **Root background:** `MainActivity` hard-coded the root `NativelyViewGroup` to white.

**Correction through those owners:**

- `NativelyRouteFragment.onConfigurationChanged` re-resolves `colorBackground` from the same Activity theme style under the new configuration, only when night mode changes. Creation is unchanged.
- `MainActivity.applyThemeDefaults` resolves the root background from the same theme attribute and sets system-bar icon appearance from the current night mode. It runs at creation and on every handled configuration change.
- Light mode is unchanged (theme background white).
- Explicit application colours (Scaffold `backgroundColor`, containers, item tints) paint above these defaults and are untouched.
- No new theme mechanism, and no demo-only background.

**Ownership analysis:**

- **Dart owns** explicit colours and Theme brightness.
- **Natively owns** the route viewport (ADR-0023 containment) and the generated app shell.
- **Android owns** theme resolution for the configuration.

The correction keeps each platform default with its existing creator and only
removes its creation-time freeze. The default system-bar appearance now follows
night mode; per-screen `systemOverlayStyle` stays deferred.

**Existing abstractions inspected:** `MainActivity` (root, edge-to-edge, system
bars, `onConfigurationChanged`), `NativelyViewGroup.onConfigurationChanged`,
`NativelyRouteFragment` viewport creation, `NativeApp` Theme selection, Scaffold
`DecoratedBox` background, `ThemeData.backgroundColor`, and the host's
`updateEnvironment` brightness block.

**Verification:** `iconButtonAppBarEnvironment` now drives light → dark → light
explicitly, whatever the start. At each state it checks, by independent WCAG
contrast:

- body text against the actual route background, at least 4.5:1;
- the Toolbar title, at least 4.5:1;
- the default action icon, at least 3:1;
- the background's luminance class;
- a painted margin pixel from a real screenshot matching the route background;
- status-bar icon appearance;
- the explicit red tint, preserved through both transitions;
- the same Toolbar, MenuItems, profiles and body label.

Results:

- **Unfixed product:** fails at the first transition (the device started in night mode; the background stayed dark under day configuration).
- **Fixed product:** passes (6.089 s, then 7.127 s with the theme fallback). Light: white background, text 12.8:1. Light → dark: black, 11.3:1. Dark → light: white, 12.8:1.
- **Captures:** `android-light.png`, `android-light-to-dark.png`, `android-dark-to-light.png` in the [evidence folder](stage_3_appbar_evidence/acceptance_2026-10-21/README.md).
- **Other affected checks:** all 204 Android unit tests pass, and the AppBar public flow passes (22.699 s, in dark mode).

A Robolectric test of the live switch was not added: with no manifest, the
Activity has no app theme, so it would exercise only the platform default style.

### 3. Device settings in the Android test

**Root cause:** the earlier version assumed a light, scale 1.0, auto-rotating
portrait device and restored those fixed values.

**Correction:** the test reads `cmd uimode night`, `font_scale`,
`accelerometer_rotation` and `user_rotation` before changing anything, and
restores exactly those in `finally`. The font change is relative (×1.5), and
rotation checks that the root's dimensions swap. Both the failing and the passing
runs restored the device's actual starting state: night yes, scale 1.0,
auto-rotate 0, rotation 0.

### 4. What the evidence now establishes, and what remains open

**Established on Android:**

- light ↔ dark readability and painted background;
- explicit-colour preservation;
- identity across night mode, font scale and rotation.

**Established on iOS:**

- identity, insets and text scaling across dark, large text and landscape;
- appearance by visual capture only. No contrast assertions were made; UIKit resolves the bar and dynamic colours itself.

**Open:**

- **`IconButtonTheme.of` fallback:** add `ThemeData.iconButtonTheme` or accept the deviation. Not implemented here.
- **Platform runtimes:** iOS below 26 (no runtime installed) and the documented Android API 36 target (only the API 37 Fold is allowed).
- **Android hot reload/restart:** not run for AppBar; Phase 14B evidence reused.
- **Adaptive icons:** SF Symbols / Material Icons mapping is not started, and is not claimed by glyphs rendering inside native controls.
- **CI fixture selection:** the two gaps in item 1.
- **Owner visual and interaction acceptance.**

## Generated acceptance review corrections — 2026-10-21

Current subphase only; framework code and adaptive icon mapping are unchanged.
The generated iOS driver targeting and Android application-flow isolation
findings are corrected. All three iOS AppBar observer/driver pairs pass against
the generated bundle ID (six XCTest passes). The direction observer also now
locates the UIKit-owned bar through its navigation controller, retaining its RTL
assertion.

Android's isolated public and environment flows each pass; the main selection
passes all 14 tests including the night-aware edge-to-edge check. The feedback
failure reproduced with direct instrumentation as well as Gradle: native
animations were disabled. Enabling animator scale on the same APK restored
visible feedback for all four profiles. CI now leaves animations enabled, and
the public test reports a missing animation prerequisite explicitly. No visual
assertion was removed or relaxed.

The focused Dart selection/classification tests pass 26 tests and Dart analysis
is clean. Detailed results, expected negative evidence and ownership analysis
are in [the generated acceptance evidence](stage_3_appbar_evidence/generated_ci_2026-10-21/README.md).
These are local generated-runner results, not a hosted GitHub Actions pass.
The 15 iOS and 12 Android deferred tests, older platform coverage, owner
acceptance and other unclosed gates remain open. Phase 15 is not complete.

**Initial-frame observer and AppBar spacing (2026-10-21, same subphase).**

`testManagedAppBarInitialFrame` failed through the Dart runner. It waited only for
the heading to enter the native registry, but the first frame stays staged until
publication. At that point the heading had no route controller in its responder
chain, and the bar was still hidden. The test now waits for the published heading
(attached to a window). It passes through the Dart runner on iPhone 18 Pro Max:
route (0, 0, 440, 956), safe top 116, bar (0, 62, 440, 54), heading at y = 116.
No assertion was relaxed.

The AppBar's horizontal spacing on iOS is UIKit's iOS 26/27 navigation-bar
layout: a leading-aligned title at the standard margin, and trailing actions in
a floating glass group inset from the edge. The independent UIKit reference on
the same device lays out identically. A scrolled capture shows the bar's
scrolled-under effect spanning the full width despite the demo's 16 pt list
inset. No change was made: this placement is platform-owned.

CI integration remains locally verified only: no hosted GitHub Actions run has
passed with these runners. The review findings on CI selection should not be
treated as closed until such a run passes.

## Adaptive native icons — pre-implementation stop (2026-10-21)

**Stopped for approval before implementation. Nothing is implemented.** The
adaptive-icon subphase belongs to Phase 15 Stage 3 (adaptive controls: icon
button content and platform-adaptive defaults) and continues ADR-0037's glyph
resources.

Rendering admitted `Icons.*` as SF Symbols on iOS requires a new compatibility
promise: Flutter draws the Material glyph on every platform, and its only
adaptive icons (`Icons.adaptive`) choose Material variants. It also reverses
ADR-0037's explicit "no glyph substitution with SF Symbols" rule, and needs
either a measurement-ABI change or a host-owned semantic mapping. Per AGENTS.md,
[ADR-0038](../adr/0038-adaptive-native-icons.md) is drafted as Proposed, with the
platform contracts, the complete pinned audit of the affected API, options and a
recommendation (host-owned mapping keyed on immutable glyph identity, no ABI
change).

Android already renders Material Icons through the bundled MaterialIcons font,
and has no platform Material Icons API to switch to; no Android change is
proposed.

API-fidelity classifications and the supported surface are unchanged until the
ADR is decided.

### Adaptive icons — revised proposal (2026-10-21, later the same day)

**ADR-0038 is back to Proposed (revision 2) and awaits owner approval. Nothing
from revision 2 is implemented.**

History, preserved:

1. Revision 1 proposed an automatic host-owned mapping of built-in `Icons.*`
   to SF Symbols (option C).
2. The owner approved it with "no implicit Material fallback". A narrow
   RTL probe ran (recorded in the ADR), and implementation began.
3. The owner then superseded that direction with explicit pairing:
   `Icon.adaptive(material:, sfSymbol:)`, `SFSymbols` as a Natively extension,
   an actionable iOS error for plain built-in Material icons, and SF Symbols
   carried as an explicit resource kind (measurement v6).

**Automatic-mapping work already made (uncommitted, kept pending decision):**
`NativelyTextStyleResolver.swift` gained a built-in symbol table, symbol
resolution and rasterisation, and automatic branches in `glyphLabel` and
`bundledGlyph`. The `Icon` leaf caller in `NativelyIosHost.swift` was not
updated, so **the iOS app currently fails to build** (`NativelyIosHost.swift:6978–6979`).
Nothing else was changed; no tests, demos, Dart code or Android code were touched.
The ADR's history section lists which parts could be reused and which must not ship.

The proposal, audit, ABI analysis and decisions requested are in
[ADR-0038](../adr/0038-adaptive-native-icons.md). API-fidelity classifications
and the supported surface are unchanged until it is decided.

### Adaptive icons — revision 3 (2026-10-21)

The owner approved the explicit-pairing direction, but not revision 2 as a
complete implementation contract. [ADR-0038](../adr/0038-adaptive-native-icons.md)
remains **Proposed**, now at revision 3. Nothing is implemented.

- **Symbol weight:** specified consistently. It is carried in the leaf
  descriptor, `buttonIconFontWeight` and the v6 weight field, and keyed in the
  image cache and metrics, with explicit non-admission as the alternative.
- **RTL evidence qualified:** the first probe (offscreen; `UIImageView` and
  `UIButton` only) no longer stands alone. Two further probes used the real
  containers (bar item, configured button, label attachment) in a window, with
  direction set as Natively sets it:
  - With `semanticContentAttribute` alone, no live symbol mirrored.
  - With the container's trait `layoutDirection` also set (iOS 17+), the
    directional `arrow.backward` followed direction in all three containers.
  - The revision now recommends live symbols with native trait direction, a
    `directional` flag verified per catalogue symbol, and a decision for iOS 16.
- **Selections are independent:** Material and SF Symbol choices are not
  paired or enforced; the three combinations are examples only.

Revision 1's paused edits are unchanged. The iOS app still fails to build at
`NativelyIosHost.swift:6978–6979`. The ADR's history section lists which edits
are removed or replaced when the approved implementation starts.

### Adaptive icons — revision 4: RTL boundary (2026-10-21)

The owner accepted revision 3's weight and independent-selection rules, and
asked only for the RTL boundary to be resolved. [ADR-0038](../adr/0038-adaptive-native-icons.md)
remains **Proposed** (revision 4); nothing is implemented.

- **Below iOS 17:** no per-view trait mechanism fits the ownership model. The
  only existing containment hook (`setOverrideTraitCollection` on the
  UINavigationController's existing parent) would change the bar and all route
  content together. Per-icon use would need a controller wrapped around each
  icon, which is ruled out. iOS 16 behaviour is unverified: no iOS 16 runtime is
  installed.
- **Per-icon AppBar direction:** a bar item has no trait API on any version, and
  a bar override changes all siblings. The revision therefore resolves each
  icon's direction in Dart into a fixed live symbol. On iOS 27.0,
  `arrow.backward` in LTR matched `arrow.left` byte for byte, and in RTL
  matched `arrow.right` to within antialiasing. An action's own `textDirection`
  changes only its own image; the bar, item order and siblings are untouched.
- **Claims narrowed:** findings are now stated as iOS 27.0 observations in the
  three probed containers, not as general platform facts.
- **Remaining limitation, stated exactly:** Apple lists `arrow.left` and
  `arrow.right` as legacy flippable. If iOS 16 flips them, then on iOS 16 an
  `SFSymbols.arrowBackward` icon resolved to RTL would point left instead of
  right. The owner chooses whether to verify on an iOS 16 runtime, require
  iOS 17, or accept it as documented.

All probe code was temporary. `ControlTests.swift`, `AppDelegate.swift` and
`RunnerTests.swift` were restored byte-for-byte. Revision 1's paused resolver
edits are unchanged, and the iOS app still fails to build at
`NativelyIosHost.swift:6978–6979`.


### Adaptive icons — implementation (2026-10-21, accepted approach)

Owner acceptance covers explicit pairing, independent selections, symbol weight
and per-icon fixed-symbol selection. It does not cover unverified cross-version
behaviour. The surface is **experimental**, and neither this subphase nor
Phase 15 is complete.

**Superseded edits replaced.** Revision 1's automatic-mapping edits were removed:
`NativelyTextStyleResolver.swift` was restored from HEAD, dropping the mapping
table, `GlyphLabel` and the rasteriser. Kind 3 was then added as below. The iOS
host builds again.

**What was implemented.**

- **Dart (`natively_widgets/icon.dart`):**
  - `SFSymbol` (private constructor) and `SFSymbols`, a three-entry
    *validation set*;
  - `Icon.adaptive(material:, sfSymbol:)` and `Icon.sfSymbol`;
  - per-icon resolution: `textDirection` ?? `Directionality` ?? LTR, giving a
    fixed variant;
  - the actionable iOS error for plain built-in Material icons;
  - an explicit `StateError` without a native platform.
  - `natively` exports `SFSymbol` and `SFSymbols`.
- **Buttons (`text_button.dart`):** kind 3 is used for standalone `IconButton`
  and hosted AppBar actions. The hosted-action property filter now forwards
  `buttonIconSymbol`; the new AppBar test caught it being dropped.
- **Wire:** measurement v6 (mappingVersion 4) in `natively_layout`,
  `natively_ffi` and `natively`. Only the iOS host advertises 6.
- **iOS host:**
  - `systemSymbol` / `systemSymbolLabel` / `symbolWeight`;
  - v6 decoding;
  - bar-item and configured-button kind 3;
  - an `Icon` leaf `systemSymbol` attachment tinted by the label colour, which
    fails closed on an unavailable name and clears on null.
- **Examples:** `app_bar_example`, `icon_button_app_bar_demo`,
  `text_button_demo` and `managed_app_bar_lifecycle_acceptance` now use
  `Icon.adaptive`. `examples/navigation` uses its own vendored SDK and is
  unchanged.

**Tests and evidence.**

- **Dart:** `natively_widgets` 817 (including 15 new adaptive-icon tests),
  `natively_layout` 290, `natively_ffi` 94 (including a v6 wire test with
  independent byte offsets) and `natively` 105, all passing; the analyzer is
  clean.
- **Repository:** `test/tool/sf_symbols_availability_test.dart` checks every
  catalogue name, and each fixed variant, against Apple's CoreGlyphs metadata
  and the iOS 16 minimum. It passes.
- **iOS native unit (iPhone 18 Pro Max, iOS 27.0):** 126 tests, 1 skipped,
  0 failures. New coverage:
  - symbol resolution and weight against UIKit images;
  - closed failures;
  - bar-item kind 3 and its rejections;
  - leaf attachment tint in both property orders;
  - fixed variants in label and button containers under an RTL trait (0
    differing bytes against 1,824 and 5,280 for the mirrored variant).
  - The bar-item container cannot be pixel-captured in the package runner
    (`layer.render` misses iOS 27 bar content). Its direction is checked in the
    hosted direction flow instead.
- **Hosted flows (runner paths `tool/test_generated_ios.dart` and
  `tool/test_generated_android.dart`):**
  - iOS on the iPhone 18 Pro Max (iOS 27.0) passed all seven AppBar/IconButton
    selections:
    - plain body, lifecycle, environment and initial frame;
    - the managed, IconButton and direction pairs, each with its XCUITest
      driver.
  - The direction flow now checks the back action's bar item image. It logged
    `seen=["arrow.left", "arrow.right"] mismatches=0` as the public
    `Directionality` change reached the bar.
  - Android on the Pixel 9 Pro Fold (`emulator-5554`) passed the public demo
    and the environment flow. The wire is unchanged there.

**Implementation finding (since approved; see the next section).** In buttons and bar items UIKit
fits the live symbol at its natural bounds (for example 28 × 22 for
`arrow.left` at 24 points), not a 24 × 24 square. Button fitting on iOS can
therefore differ by a few points from Android and from kind-1 glyphs. The
`Icon` leaf keeps the square. Squaring the symbol would need rasterisation or a
padded image, which is excluded, so the divergence is recorded in ADR-0038 and
not compensated.

**Catalogue expansion (planned step, not implemented).** The three symbols and
three Material icons are a validation set; they do not complete the icon
capability. ADR-0038 *Catalogue expansion* sets out the plan:

- generated `SFSymbols` with per-symbol availability, recorded inputs and a
  `--check` mode;
- ordinary, directional, restricted, alias and locale classes;
- newer symbols excluded by the minimum (recommended), with the runtime-check
  alternative left to the owner;
- generated `Icons` from pinned Flutter, preserving identities;
- integrity and sweep validation instead of per-symbol tests;
- a licensing review before any generated catalogue is committed.

**Remaining for this subphase.**

1. Open acceptance gate: directional symbols on iOS versions other than 27.0
   (ambient LTR/RTL and both explicit overrides across `Icon`, `IconButton` and
   AppBar actions), once a compatible runtime, device or CI environment exists.
2. *(Resolved in the next section: native sizing approved.)*
3. Catalogue expansion for `SFSymbols` and `Icons`, with its newer-symbol and
   licensing decisions.
4. Owner acceptance of the experimental surface.

### Adaptive icons — native sizing, SF Symbols only on iOS (2026-10-21)

**Owner decisions applied.**

- Native SF Symbol sizing is approved for iOS buttons and AppBar items. Size is
  the symbol configuration's point size: no square bounds and no identical
  cross-platform button dimensions. It is recorded as an intentional deviation.
- iOS icons are SF Symbols only, superseding the custom-font exception.

**Changes.**

- **Dart (`icon.dart`, `text_button.dart`):**
  - On iOS every non-null font-backed `IconData` fails with an actionable
    `UnsupportedError` (built-in, application and package fonts), in a
    standalone `Icon`, `IconButton` (even at size 0) and AppBar actions.
  - `Icon(null)` stays an empty square (kind 2).
  - The v6 capability check moved into the shared resolution, so a standalone
    `Icon.adaptive` on an iOS host below mapping version 4 now fails as buttons
    already did.
- **iOS host:**
  - Removed the leaf `fontGlyph` property, kind 1 in button, bar-item and v5/v6
    measurement requests (the wire answers -103), and the glyph renderers
    (`glyphLabel`, `bundledGlyph`, the glyph image cache).
  - Packaged-font registration and identity stay, for text fonts.
  - The leaf attachment now has explicit bounds equal to the configured image;
    it had been drawn at the label font's size.
- **CLI (`asset_sync.dart`):** the iOS bundle and manifest omit
  `natively_widgets`' MaterialIcons font. Application and other package fonts are
  still bundled; Android is unchanged.
- **Examples:** none used font icons on iOS after the `Icon.adaptive`
  migration. One runner message was updated.

**Evidence.**

- **Dart:** `natively_widgets` passes 828 tests, 27 of them adaptive-icon tests,
  covering:
  - rejection of three font kinds across leaf, IconButton and AppBar on iOS;
  - Android rendering;
  - empty icons;
  - the standalone v6 check;
  - an explicit padded tap target with a symbol;
  - identical constraint application.
- **CLI:** `natively_cli` passes 80 tests, including the iOS font-omission test.
- **iOS native tests:**
  - measurement and configured-button rendering share one symbol configuration
    (equal fitted and allocated sizes, identical images);
  - kind-1 rejection in the leaf, configured buttons, bar items and the v5 wire.
- **Standalone leaf, measured separately (iOS 27.0).** Native button fitting
  does not establish this case.
  - At 24/48 points, drawn ink matches the configured symbol to within 2 px of
    antialiasing: `checkmark` 22×21 against 21×21, and `arrow.left` 23×19
    against 22×18.
  - `square.and.arrow.down`'s ink is taller than the square at 16/24/48 (17,
    26 and 51 points). `UILabel` clips it to the square (16, 24 and 48), and the
    reported geometry is the square.
  - An expected-failure native test records this clipping.

**Open for this subphase.**

1. Standalone-leaf clipping when symbol ink exceeds the square. This needs an
   owner decision:
   - a non-square leaf layout box from native symbol measurement (measurement
     ownership and ABI; needs an ADR amendment), or
   - another approved rule.
   A reduced point size would contradict the approved sizing.
2. Directional symbols on iOS versions other than 27.0 (open acceptance gate).
3. Catalogue expansion for `SFSymbols` and `Icons`, with its newer-symbol and
   licensing decisions.
4. Owner acceptance of the experimental surface. Neither this subphase nor
   Phase 15 is complete.


### Adaptive icons — owner-approved natural leaf bounds (2026-10-21)

The owner approved **natural symbol bounds**, closing the decision in item 1
of the preceding checkpoint. The preceding square-clipping evidence remains
history; the implementation and regression below supersede that limitation.

**Implementation and ownership.** `natively_widgets` resolves the resource and
owns the leaf layout; `natively_layout` defines intrinsic requests/cache identity;
`natively` adapts those requests to `natively_ffi`; the iOS measurement host
resolves the live symbol and returns `UIImage.size`. Dart applies constraints.
No layout-to-FFI dependency, native structural layout, rasterized production
image, or second rendering path is introduced. A zero-size icon skips the
query. Empty icons and Android glyphs retain their square semantics.

Existing abstractions inspected:
- `IntrinsicMeasurementService`, `MeasurementKey`, and the shared measurement cache.
- `ConfiguredButtonMeasurementContext`, the existing synchronous FFI exchange,
  NATM/NATR framing, and bounded decoding.
- `Icon` / `NativeControlElement`, layout invalidation, and native context updates.
- `NativelyTextStyleResolver.systemSymbol` and the existing live label attachment.

Reason a new abstraction is necessary:
- A symbol's intrinsic image bounds are neither text metrics nor whole-button
  fitting. One typed metric request and v6 record kind 2 express that distinction
  through the existing service and transport. A private element/layout node
  retains leaf identity across updates and applies parent constraints.

Ownership analysis:
- Dart owns: explicit pairing, direction selection, constraints and placement.
- Natively owns: resource validation, transport, cache identity and invalidation.
- Native platform owns: live symbol resolution, intrinsic metrics and rendering.
Platform requirement being satisfied: configured symbols can have non-square
natural bounds; point size is not their image rectangle.
Why existing ownership is insufficient: the old square leaf discarded native
intrinsic geometry. No new lifecycle/synchronization mechanism is required.

**Validation.** Widgets 832, layout 292, FFI 97, composition 105 and tool tests 30
pass. Scoped analysis passes. Seven focused native tests pass, including
independent UIKit geometry/ink comparisons and wire rejection. The standalone
hosted fixture passes at 16/24/48 points through Dart, FFI and UIKit. All five
local iOS selections pass, including the AppBar public and direction observer/driver
pairs. This is local runner evidence, not hosted GitHub Actions verification. Source,
commands, retained evidence and hosted AppBar results are recorded in the
[natural-bounds evidence](stage_3_appbar_evidence/symbol_natural_bounds_2026-10-21/README.md).
The earlier CLI 80-test pass remains applicable; CLI code was not changed in
this amendment. Root analysis has unrelated navigation example lints.

The first hosted assertion checked attachment bounds after UIKit readback, which
reports zero even in the passing native rendering probe. The final regression
compares actual drawn ink against independently configured UIKit images instead.
The original native button comparison failure was a fixture mismatch (zero
padding versus platform default); equivalent native padding now passes without
changing product fitting or weakening geometry checks.

Flutter API verified: the complete 14-entry pinned `Icon` constructor/property
inventory was rechecked; this amendment adds no public constructor parameters.
Flutter baseline: 3.47.2 / Dart 3.13.2,
`d3b14c876900e553bc736ca19295fc09e3853e8e`.
Intentional deviations: explicit `Icon.adaptive` / `SFSymbols` extensions, SF
Symbols-only iOS icons, and natural iOS symbol bounds instead of a Flutter square.
Existing deferred/not-admitted API classifications remain unchanged.

**Still open:** older-iOS directional acceptance; generated catalogue expansion
and its availability/licensing decisions; owner acceptance. The three symbols
remain a validation set. Neither this subphase nor Phase 15 is complete. No
staging, commit, push or PR is part of this work.


## Icon catalogue expansion — 2026-10-21

This supersedes the preceding checkpoint's **planned catalogue expansion** and
pending newer-symbol choice. The owner approved exposing newer symbols with
explicit availability errors. The catalogue implementation is complete within
its recorded admission classes; remaining acceptance gates below are not closed.

- Generated all 8,825 pinned Material constants, with unchanged identities,
  mirror flags and Android font bytes. The full font cmap covers every scalar.
- Generated 6,171 SF Symbols with introduction versions. Recorded inputs,
  provenance hashes, deterministic generators and `--check` support reviewed
  updates without depending on the CI runner's current OS metadata.
- Listed all 3,353 exclusions and reasons. No implicit mapping or fallback was
  introduced; no additional directional classes were admitted by inference.
- Shared native resolution now checks recorded availability and emits a
  symbol/version diagnostic before rejecting unavailable selections. UIKit
  lookup must still succeed. The existing v6 status remains unchanged.
- Added the upstream Flutter BSD-3 notice for generated identities; copied no
  Apple artwork or proprietary implementation. No release licence was chosen.

Existing abstractions inspected:
- `IconData`, `Icons`, `SFSymbol`, shared `Icon.resolveResource`, and the existing
  private Material diagnostic-name table.
- `NativelyTextStyleResolver.systemSymbol`, shared button/bar/leaf consumers,
  native measurement failure statuses, and the opaque resource identity.
- Existing generator tools, `tool/format.dart`, catalogue availability tests,
  and the pinned Flutter source/font.
Reason a new abstraction is necessary:
- Generated part files extend the existing catalogue classes. The native
  generated data table and small availability error value support the shared
  resolver; no new renderer, service, transport or lifecycle mechanism exists.

Ownership analysis:
- Dart owns: explicit independent selection and per-icon direction.
- Natively owns: catalogue admission, metadata and explicit resource validation.
- Native platform owns: actual OS availability, image resolution and geometry.
Platform requirement being satisfied: symbols introduced later do not exist on
older iOS versions.
Why existing ownership is insufficient: UIImage lookup already failed closed,
but the new catalogue needs version-aware diagnostics. The shared resolver is
extended; no ownership transfer or ABI change is needed.

Flutter API verified: all 8,825 constant identities and mirror flags against the
pinned inventory; the existing full Icon/IconData audit remains unchanged.
Flutter baseline: 3.47.2 / Dart 3.13.2,
`d3b14c876900e553bc736ca19295fc09e3853e8e`.
Intentional deviations: package font namespace, SF-only iOS rendering, explicit
adaptive pairing, native symbol bounds, SFSymbols and introducedIn extensions.

Validation: 34 adaptive-widget/catalogue tests pass; eight native tests pass,
including a 6,173-resource sweep against UIKit. Scoped analysis, module boundaries
and repository hygiene pass. Evidence and exact limits are in
[the catalogue record](stage_3_appbar_evidence/icon_catalogues_2026-10-21/README.md).
Previously passing hosted flows were not repeated because their rendering and
transport are unchanged. CI now runs catalogue integrity checks; a new hosted
GitHub Actions result is not claimed.

Deferred: Icons.adaptive's 20 getters and additional directional/locale classes.
Not admitted: restricted identities, aliases as separate identities, and all iOS
icon fonts. Still open: older-iOS directional acceptance and owner visual
acceptance. The surface remains experimental; Phase 15 is not marked complete.
Nothing is staged, committed, pushed or packaged as a PR.

### Native button-default correction — 21 October 2026

Owner requested implementation after comparing the demo with SwiftUI glass
buttons. The correction stays in this AppBar/IconButton subphase. Phase 15 is
not complete and no new public control-size API was introduced.

Root cause: projection replaced an omitted iOS symbol size with Flutter's
24-point leaf default. The iOS profile mapping also imposed distinct tonal/
outlined treatments, including an implicit outline. Omission now survives as
v7/mapping-5 icon kind 4; UIKit chooses the symbol default and fits the control.
Explicit icon sizes retain kind 3. Standard/tonal/outlined use glass and filled
uses prominent glass on iOS 26+, with plain/filled on older systems. Explicit
borders remain honored. Android Material rendering and profiles are unchanged.

Existing abstractions inspected:
- Icon resource resolution and configured-button projection in the widget layer.
- ConfiguredButtonMeasurementContext, request/cache identity and measurement wire.
- NativelyMeasurementHost configuration/fitting and shared symbol resolver.
- Native button interaction ownership and paired public-flow observers/drivers.

Reason a new abstraction is necessary:
- No new class or rendering path was needed. A distinct resource tag and version
  are necessary to distinguish native-default sizing from explicit zero/empty
  icons and explicit point sizes across the existing boundary.

Ownership analysis:
- Dart owns application state, explicit style inputs, constraints and placement.
- Natively owns resource transport, capability validation and intrinsic requests.
- UIKit owns intrinsic control defaults, glass appearance and transient feedback.
Platform requirement being satisfied: native control configuration must remain
native when the application has not supplied an override.
Why existing ownership is insufficient: projection erased that distinction by
inventing a default point size before UIKit received the control.

Modules: natively_widgets projection, natively_layout intrinsic request contract,
natively_ffi wire/capabilities, and the iOS host. The example Xcode project now
includes the existing generated symbol catalogue, which its source list omitted.

Flutter API verified: existing full inventories for all four IconButton
constructors (26 parameters each), styleFrom (26), and composed Icon behavior;
no new public parameter is introduced. Pinned IconButton source was rechecked.
Flutter baseline: 3.47.2, d3b14c876900e553bc736ca19295fc09e3853e8e.
Intentional deviations: native iOS button defaults/profile appearance, SF Symbols
only on iOS, natural symbol geometry. No Flutter rendering parity claim.

Validation: widgets 834; layout 292; FFI 98 plus the four standalone-symbol wire
tests after v7 coverage was added; analysis clean. Independent native fitting
covers all profiles, and explicit-size parity plus standalone v6/v7 rejection
pass. The paired real-touch public flow passes and captures visible glass
feedback while preserving identity. No separate touch-delivery defect was
established; no custom animation was added. Evidence and captures:
[Native button defaults](stage_3_appbar_evidence/native_button_defaults_2026-10-21/README.md).

The direction observer's old 24-point reference failed after the intentional
native-default change. Its independent reference was updated, preserving exact
image/direction assertions; rerun status follows below.

Remaining: older-iOS native appearance verification, owner visual/interaction
acceptance and previously open phase gates. This does not claim SwiftUI and
UIKit choose identical defaults, or that Android's hosted flow was rerun here.

Direction rerun: PASS through the Dart runner; observer and real-touch driver
both passed on iOS 27.0. Exact fixed-symbol images were observed in both LTR
and RTL with zero mismatches. Results:
`/tmp/natively-button-default-direction3/outcomes.json`.


### 22 October 2026 — UIKit sizing and quick-tap comparison

Owner clarified that UIKit, rather than SwiftUI visual parity, is the iOS
button acceptance reference. The current native-default correction matches
independent UIKit fitting, and a new explicit 25-point symbol regression passes
for save/plus in regular/semibold. Paired real-touch recordings confirm ordinary
quick-tap and held feedback; no mounted configuration replacement occurred.
Sparse preview frames initially missed the brief animation; full recording
analysis corrected that diagnosis. No production animation or sizing override
was added. Temporary observer/driver probes were restored byte-for-byte.

See [controlled comparison evidence](stage_3_appbar_evidence/uikit_button_comparison_2026-10-22/README.md).
This closes the current-runtime investigation, not owner visual acceptance,
older-runtime verification, or Phase 15 as a whole.

### Independent iOS control size — 22 October 2026

Owner authorized `iosControlSize` while retaining independent symbol size and
unchanged Android Material sizing. ADR-0038 was amended before implementation.
The existing IconButton projection, intrinsic request/cache, measurement wire,
and UIKit configured-button path were extended. No demo source was changed.

Existing abstractions inspected:
- IconButton / TextButton projection and hosted AppBar validation.
- NativeConfiguredButtonRequest and intrinsic measurement cache identity.
- Existing content measurement protocol and UIKit ButtonConfiguration.
Reason a new abstraction is necessary:
- Only a public enum is added to express UIKit's four preferred control sizes;
  no new layout, renderer, lifecycle, or synchronization abstraction is added.

Ownership analysis:
- Dart owns immutable selection and parent constraints.
- Natively owns transport, validation, cache identity and applying measured sizes.
- UIKit owns control fitting, appearance and press feedback.
Platform requirement being satisfied: UIButton.Configuration.buttonSize is
independent of explicit symbol point size. Existing ownership is sufficient.

Flutter API verified: four IconButton constructors, 26 baseline parameters each.
Flutter baseline: pinned 3.47.2. Intentional deviations: iosControlSize is a
Natively extension, iOS-only and rejected for hosted AppBar items. Existing
baseline dispositions remain unchanged.

Verification: 36 adaptive-icon widget tests and 18 affected wire tests pass.
The independent UIKit control-size comparison passes on iOS 27.0, showing all
four preferred sizes with unchanged explicit 25-point symbol dimensions.
The retained property update/reset test checks the real native configuration.
The production analyzer is clean. Android request/property equality and legacy
v5 wire bytes are tested; no Android implementation change was made.

Deferred: older iOS runtime verification and existing broader acceptance gates.
Not admitted: overriding native AppBar item size with iosControlSize.
No phase completion, staging, commit, or PR is implied.

Final native verification: the v8 binary request is decoded by the iOS host and
its measured result matches an independent UIKit glass button with a 25-point
semibold plus symbol and large control size. Invalid size 5 is rejected.
Native mutation property admission, typed rejection, AppBar exclusion, retained
update and clearing are covered. Three focused native tests pass in total.
Logs: `/tmp/natively-ios-control-size.log`,
`/tmp/natively-ios-control-final.log`, `/tmp/ios-control-widgets.log`,
`/tmp/ios-control-wire.log`, `/tmp/ios-control-analyze.log`.
The working-tree whitespace check reports only the existing user demo line
`size: `; it was preserved rather than edited as part of this task.

### Explicit symbol scale correction — 22 October 2026

Owner requested a controlled SwiftUI/UIKit/Natively comparison and correction
without forcing UIKit to imitate SwiftUI. The shared iOS symbol resolver left
scale unspecified at explicit point sizes: a 40-point plus had an original
42.333 × 39 image but a 54 × 50.667 displayed image in the glass button. Explicit
medium symbol scale removes that contextual enlargement. UIKit's own control
fitting and feedback remain authoritative; Android and transport are unchanged.
ADR-0038 was amended before the resolver correction.

The new displayed-image regression failed before the change; all 28 affected
native tests pass afterwards. A rebuilt foreground comparison app verifies the
production resolver against independent UIKit and SwiftUI controls. The user's
example remains untouched, including its proposed iosStyle call. No claim of
older-iOS verification, phase completion or identical SwiftUI/UIKit button bounds.
See [evidence and ownership/API report](stage_3_appbar_evidence/symbol_scale_2026-10-22/README.md).

### Approved platform styling separation — 22 October 2026

Implemented ADR-0038's owner-approved opt-in IOSIconButtonStyle, retaining the
existing IOSControlSize vocabulary. natively_widgets owns selection and validation;
Android's existing Material request and native properties compare equal before
and after adding iosStyle. iOS excludes Material style/theme sources only when
opted in. Icon.size retains precedence. Native defaults, clearing and retained
node identity are covered; invalid top-level combinations and hosted usage fail.

Existing abstractions inspected: IconButton._localStyle, ButtonStyle,
IconButtonTheme, shared projected button resolver and configured measurement.
Reason a new abstraction is necessary: a small immutable value explicitly selects
platform configuration; no new renderer, layout owner or lifecycle mechanism.
Dart owns style selection and constraints, Natively resolves existing measurement
inputs, UIKit owns fitting/rendering/feedback. Existing ownership is sufficient.
No native, Android, wire or ABI changes. Existing native evidence reused.

Flutter API verified: complete pinned 3.47.2 IconButton constructor/property
inventory rechecked; existing classifications retained. Intentional deviations:
iosStyle and its two fields are Natively extensions, and opting in excludes the
shared Material style/theme on iOS. Further iOS appearance fields remain outside
this admitted slice; AppBar style overrides remain not admitted.

Validation: 843 widget tests pass; package analysis clean. No phase-completion
claim, staging, commit or user example edits.

### Expanded UIKit styling — 22 October 2026

This supersedes the preceding two-field scope limitation. At the owner's request,
ADR-0038 was amended before implementation and the complete UIKit configuration,
background configuration, button and symbol boundaries were audited. The existing
IOSIconButtonStyle now exposes 13 fields: native appearance, control size, symbol
size/weight, base/state colors, insets, corner style/radius and border color/width.
UIKit owns fitting and transient state feedback; Android remains unchanged.

Measurement v9/mapping 7 carries the new fitting selectors. Applications must
rebuild their iOS host. AppBar item overrides remain outside this style's scope.
Existing abstractions, API-fidelity classifications, ownership, test results and
remaining deferred/not-admitted behavior are recorded in the
[full audit and implementation checkpoint](ios_icon_button_style_audit.md).

845 full widget tests and the later 44-test focused suite passed; layout 292,
FFI 102 and public package 105 passed, with clean analysis. Focused native tests
verify 72 independent UIKit appearance/corner combinations, fitting, symbol
pixels, state palette updates/clearing, canonical properties and v9 wire rules.
Android's complete resolved request/properties are unchanged in regression tests.
These are local iOS 27.0 results, not hosted CI or older-runtime acceptance.

No user example changes, staging, commits or Phase 15 completion claim. The style
remains experimental, with remaining platform/device gates explicitly open.

### Adaptive-icon review corrections — 22 October 2026

Addressed the five owner-supplied findings within ADR-0038, preserving unrelated
working-tree edits. No staging, commit, push or completion claim.

- Standalone symbols reject parent maxima smaller than their native natural
  bounds, with an actionable error. They are never silently clipped or shrunk.
  Larger parent minima remain valid; Android and empty icons are unchanged.
- Empirically reproduced the small-symbol attachment-line defect. A live,
  zero-origin attachment with a zero-size attributed text font removes UILabel's
  unrelated line metrics. The native regression covers four symbols at six sizes,
  including 8/12/14, using frames produced by actual Dart layout from recorded
  independent UIKit metrics and applied through SET_FRAME. Ink must fit inside
  the frame and preserve the independent reference's extents.
- Weight-only iosStyle uses the existing symbol-weight field on mapping 6 and
  emits no buttonIOSNativeStyle property.
- Content-host version 10 negotiates client version 9, preserving resource
  capabilities; request validation uses the same supported-version ceiling.
- Removed the generated Material-name error lookup; rejection identifies the
  code point and directs developers to Icon.adaptive. All 8,825 identities remain.

Existing abstractions inspected: Icon._fontIconOnIos, _IconLayoutNode, intrinsic
symbol measurement/cache, UILabel systemSymbol apply, IOSIconButtonStyle native
style selection, FfiMeasurementTransport and the Material generator.
Reason a new abstraction is necessary: none; existing owners are corrected.
Ownership analysis: Dart owns constraints and layout rejection; Natively carries
resource/measurement records; UIKit owns live symbol rendering. No new ownership,
ABI shape, renderer or interaction mechanism is introduced.
Flutter API verified: existing complete Icon/IconButton classifications in
API_FIDELITY remain; baseline Flutter 3.47.2. Intentional deviations: standalone
SF Symbol natural bounds and explicit rejection of undersized parents; iOS
font-icon errors still require explicit adaptive pairing.

Validation: layout 292, FFI 103, public package 105, widgets 848 and CLI 80 tests
pass. Changed-package analysis is clean; generator --check passes. The full native
iOS suite on simulator 394B2939-328F-412D-9199-74C45E9164E6 passed 139 tests with
one existing clipboard skip and zero failures. No XCTestDevices clones remained.
The tool suite ran: 29 pass, four failures caused by a pre-existing stale
`testButtonControlledComparison` classification absent from RunnerTests.swift.
The requested catalogue test passes independently (four tests). The unrelated
selection entry is preserved rather than changing CI scope in this task.

Evidence and frame provenance:
[review evidence](stage_3_appbar_evidence/adaptive_icon_review_2026-10-22/README.md).
Older-runtime and hosted acceptance remain open; neither this subphase nor
Phase 15 is marked complete.


### IconButton control-size consolidation — 23 October 2026

Owner authorized removing the experimental top-level `iosControlSize`. All four
constructors now use only `IOSIconButtonStyle.controlSize`; the internal
measurement field and native ABI are unchanged. Examples and focused tests use
the platform style. Android retains the existing Material branch. Historical
top-level API checkpoints above are superseded by this public API consolidation.

Existing abstractions inspected: IconButton, IOSIconButtonStyle and
_ButtonConfiguration.resolve. No new abstraction is necessary.
Flutter API verified: existing complete four-constructor inventory remains
unchanged; the removed field is a Natively extension absent from the pinned
Flutter 3.47.2 baseline. Intentional deviations: explicit iOS styling remains
experimental. No subphase or Phase 15 completion is claimed.

Validation: focused adaptive-icon tests 46, full widgets suite 848, and public
package suite 106 pass, including the public style export and rejection of the
removed constructor parameter. Physical-device owner confirmed the example
became functional after delayed startup. Debugger attachment remains separate:
the wireless VM service returns HTTP 403 `forbidden origin` for its advertised
LAN host, while the identical authenticated getVM request with a localhost Host
header succeeds. No runtime security checks were disabled; this tooling issue
is not recorded as fixed.

### 23 October 2026 — wireless debugger correction (ADR-0039)

Owner approved ADR-0039. The earlier wireless 403 was a Flutter Zero tooling
address mismatch: wildcard VM-service bind versus the advertised device Host.
The approved narrow patch uses the requested CoreDevice's specific tunnel address
for binding and connection, retaining existing mDNS port/token discovery and all
Dart authentication/origin enforcement. It is provisioned as a separate verified
runtime generation; the old generation is preserved.

Final verification used `examples/counter/lib/icon_button.dart` on the owner's
wireless iPhone 14 Pro Max (iOS 27.0.1). Normal `natively run` attached; a real
one-library source change hot-reloaded in 696 ms, then the original example was
restored and reloaded. Valid authenticated requests returned 200; missing/wrong
tokens, foreign Origin and unrelated Host returned 403. No security setting was
disabled. CLI: 80 existing plus five new tests pass, analysis clean. Pinned runtime
launch/device tests: 109 pass. See ADR-0039 for scope and integrity checks.

Existing abstractions inspected: RuntimeManifest, RuntimeCache, RunCommand,
Flutter Zero IOSDevice, IOSCoreDeviceControl and MDnsVmServiceDiscovery.
Reason a new abstraction is necessary: none; existing provisioning and launch
owners are extended, with a checked-in exact patch constant.

Ownership analysis:
- Dart VM owns authentication and Host/origin enforcement.
- Natively CLI owns verified runtime provisioning and activation.
- Flutter Zero owns debugger launch/discovery/reload; Apple CoreDevice supplies
  the paired-device tunnel address and transport.
Platform requirement being satisfied: the debugger connects using the concrete
address to which the VM service is bound.
Why existing ownership is insufficient: ownership is already correct; the pinned
tool's wildcard address mapping was incorrect and is corrected in that owner.

Open limitations: wireless discovery/installation can still be slow; older
non-CoreDevice wireless devices are outside this correction. No UI/framework
semantics or Android paths changed. Phase 15 remains in progress. Nothing staged,
committed or pushed.

### 23 October 2026 — explicit iOS style precedence

Owner approved platform-specific overrides over shared Icon configuration. This
supersedes the earlier checkpoint's child-Icon precedence for opted-in iOS styles.
Explicit symbolSize, symbolWeight and foregroundColor now override Icon.size,
Icon.fontWeight and Icon.color on iOS. Null fields retain the shared Icon value,
then the existing native default. Explicit foreground state colors are no longer
suppressed by Icon.color; UIKit retains their state priority and transformations.
Text scaling applies once after size selection. Android remains unchanged.

Existing abstractions inspected:
- Icon.resolvedSize (shared scaling and validation)
- _ButtonConfiguration.resolve (platform style selection and native projection)
- IOSIconButtonStyle and the existing configured-button request/properties

Reason a new abstraction is necessary: none; existing resolvers were extended.
The change belongs to natively_widgets. No native host, ABI, layout ownership or
interaction mechanism changed. AppBar's existing rejection of iosStyle remains.
Flutter API verified: existing Icon/IconButton surface classifications retained;
no constructor/property was added. Flutter baseline: 3.47.2. Intentional deviation:
IOSIconButtonStyle is a Natively extension with explicit iOS override precedence.

Evidence: the two size-conflict regressions failed before implementation; all
850 widget tests pass after the change and analysis reports no issues. New checks
cover conflicting size/weight/color, state color with an explicit child color,
clearing overrides, retained identity, exactly-once scaling and identical Android
measurement requests/properties with conflicting iOS values. Native behavior and
ABI are unchanged; no new device/native acceptance is claimed. Existing deferred
acceptance gates remain open. Neither this subphase nor Phase 15 is complete.

### 23 October 2026 — Flutter versus iOS override clarification

Owner confirmed retaining IOSIconButtonStyle precedence and Flutter behavior on
Android. ADR-0038, API_FIDELITY and SUPPORTED_SURFACE now distinguish explicit
platform overrides from Flutter's inherited icon styling. Android child size/color
win over styleFrom; null child values inherit the button style. On iOS with
iosStyle supplied, Material style/theme do not participate. No production code
changed in this clarification. Existing widget fixture/projection tests were
extended; no new abstraction was needed.

Pinned Flutter API verified: 3.47.2 Icon size/color resolution and Material 3
IconButton/ButtonStyleButton theme propagation. The iOS override remains an
intentional Natively extension. The new Android regression checks conflicting
child/style values, fallback after clearing child values and retained identity,
with iosStyle present throughout. All 49 adaptive-icon tests pass; widget-package
analysis is clean. Earlier full-suite evidence remains separate; no new native
acceptance or phase completion is claimed. Nothing staged or committed.

### 23 October 2026 — preserve native button background spacing

Owner accepted native spacing differences. ADR-0038, API_FIDELITY and
SUPPORTED_SURFACE now distinguish Row's measured-frame gap from painted edges,
and explicitly record Android's native rendering deviation from Flutter for
larger icons. No production code, native insets or user example changed.

Existing abstractions inspected:
- Row/FlexLayoutNode child positioning.
- Configured-button intrinsic measurement and the adaptive-icon test fixture.
- Android MaterialButton's native icon-button styles and UIKit button frames.
Reason a new abstraction is necessary: none. Existing tests accept independent
intrinsic sizes and verify both platform branches preserve those bounds, leave
10 logical units between them, and send no padding override.

Ownership analysis:
- Dart owns Row constraints and placement.
- Natively owns projection and transport of measured bounds.
- UIKit/Android own background geometry and native interaction.
Platform requirement being satisfied: preserve native fitting and drawable insets.
Why existing ownership is insufficient: it is sufficient; only the compatibility
documentation and regression coverage needed clarification.

Flutter API verified: existing IconButton/Row behavior, with no surface additions.
Flutter baseline: 3.47.2; isolated probe executed on 3.47.6 with identical relevant
button sources. Intentional deviation: native Android background insets persist
where Flutter's larger button surface fills its layout bounds. ADR-0038 records
the live iOS/Android measurements and Flutter 24/40-size comparison separately.

Validation: all 51 adaptive-icon tests pass; natively_widgets analysis is clean.
The two new layout/projection regressions use synthetic intrinsic inputs, not
native paint assertions. The previous live native measurements and passing
Flutter comparison remain the visual/compatibility evidence; unaffected native
suites were not repeated. Platform/library-specific dimensions are observations,
not universal guarantees. Existing acceptance gaps remain open; neither the
subphase nor Phase 15 is marked complete. Nothing staged, committed or pushed.

### 23 October 2026 — runtime verification review correction (ADR-0039)

Verified the independent review's Git-output dependency and leftover staging
tooling.patch. Fixed canonical diff formatting and cleanup on success/failure;
native icon/button behavior and unrelated edits are untouched.

Existing abstractions inspected: RuntimeCache._toolingMatches/_applyToolingPatch,
runtime_tooling_patch.dart and the synthetic runtime transaction fixture.
Reason a new abstraction is necessary: none; internal patch helpers were factored
into the existing tooling-patch module for direct regression testing.
Owner module: natively_cli. Existing generation activation remains authoritative;
the embedded patch and its digest, VM authentication/origin checks and device
discovery behavior are unchanged. Value equality and the extra device query were
outside this scoped fix and remain unmodified.

Evidence: all 92 CLI tests pass, including seven new regression cases; CLI
analysis is clean. The actual installed approved patch verifies with conflicting
Git settings in a read-only check. Existing native/device evidence was not
repeated for this provisioning-only change. No phase completion, staging or commit.

### Scaffold body wrapper replacement on reassembly — 23 October 2026

The reported `IconButton` → `Center(child: IconButton)` reload reproduced
`Coupled removal changed retained native structure` on both platform mappings.
Scaffold put the body directly in its Stack child list. Reconciliation removed
an incompatible unmatched unkeyed child before inserting its replacement; that
intermediate removal opened a no-slot publication admission. The non-lazy entry
guard then correctly rejected the new body under that removal-only admission.

Scaffold now retains a private stateless body-content slot, matching its existing
floating-action slot composition. Body changes use ordinary single-child
replacement inside that slot. There is no extra native container or layout node,
publication exemption, ABI change, or retained State across incompatible bodies.
This repairs Scaffold composition, not general list publication semantics.

Existing abstractions inspected: Scaffold measured slots, `_ScaffoldBody`,
`_ScaffoldFloatingAction`, Element `updateChild`/`updateChildren`, root publication
admission and engine materialization. A private widget represents the existing
fixed body slot; the floating-action widget has different media/layout duties.
Dart owns configuration/reconciliation, Natively owns projection/publication,
and the platform continues to own native controls and interactions. No native
platform requirement forces the erroneous removal admission.

`scaffold_body_replacement_test.dart` reproduced the exact pre-fix exception.
It exercises production engine rebuild/layout/materialization with publication
enabled on both platform mappings: repeated wrapping/unwrapping, unchanged
reassembly, centered geometry, one native replacement, retained floating-action
identity. All 855 widget tests and 106 public-package tests passed; widget
analysis is clean. These are in-memory reassembly checks, not new device or
simulator VM-hot-reload evidence. Public API and ADR contracts are unchanged;
Phase 15 and its outstanding acceptance gates remain incomplete. No commit.

### Android example: unavailable Material font weight — 23 October 2026

Owner-reported `lib/icon_button.dart` launch failed with native error -12.
A temporary Android descriptor diagnostic reproduced the exact cause on
`emulator-5554`: `Unknown bundled glyph face:
["natively_widgets","MaterialIcons",600,"normal"]`, from `barItemImage`.
Both AppBar actions requested `Icon.fontWeight.w600`; the packaged manifest
contains only MaterialIcons-Regular at weight 400. This was not iOS style
leaking into Android. The diagnostic was removed and the Android host restored
byte-for-byte to its pre-probe content.

The example now selects weight 600 only on iOS, preserving its SF Symbol
appearance, and leaves Android on the registered regular face. The existing
`IconData.selector` rejects non-400 weights for this bundled Material resource
with an actionable Dart error before transport. Custom font selectors retain
their declared weights. No synthetic bolding, fallback, ABI or ownership change.
The owning module is natively_widgets. Existing abstractions inspected:
IconData.selector, Icon.resolveResource, projected button configuration,
Android barItemConfiguration and bundledGlyph. No new abstraction was needed.

Validation: three new regression cases (leaf, standalone button, AppBar action)
failed before the guard and pass after it; a fourth checks custom static-face
selection remains intact. Corrected an existing fake-measurement Android test
that requested an unavailable Material weight 300: it now uses 400 while still
proving iOS styling has no effect on Android. Full widget suite: 859 passing;
analyzer clean for natively_widgets and the example. Rebuilt and launched
`lib/icon_button.dart` on emulator-5554: both native toolbar items and both body
buttons are present in the native hierarchy and visible on the folded display;
no host exception in the new run. Evidence: `/tmp/natively-android-icon-probe.log`,
`/tmp/natively-android-icon-fixed.log`, `/tmp/natively-icon-fixed-cover.png`,
`/tmp/natively-material-weight-suite.log`.

Flutter API verified: the existing Icon/IconData audit; no public signature or
parameter admission changed. Baseline remains Flutter 3.47.2 (`d3b14c87`).
Intentional deviation remains ADR-0037's declared-static-face resource contract;
this change reports the missing built-in face earlier. iOS was not rerun because
its symbol path is unchanged. AppSpacer.fixed remains future work; no spacer
implementation or phase-completion claim is made.

## A + D keyed iOS AppBar grouping — 23 October 2026

Owner approved implementation with ADR-first documentation, Android unchanged,
and no commit. ADR-0038 was amended before source changes. Reused AppBar's
mounted projection, hosted IconButton filtering, generic SET_PROPERTY transport,
Phase A validation and retained UINavigationItem/UIBarButtonItem registry.
The three new configuration value types express group keys and native sharing;
no widget, renderer, item node, measurement version or lifecycle owner was added.

Dart owns ordered key-partition validation. Natively owns stable item identity,
callbacks and atomic property application. UIKit owns shared backgrounds,
geometry and interaction. Group separators use fixedSpace; item styling uses
sharesBackground. A false sharing setting inside a multi-item declared group is
rejected. Standalone IOSIconButtonStyle is not admitted on hosted actions.
Android's MenuItem path receives no new properties and its native files were
not edited for this work.

Flutter API verified: existing complete AppBar 34-entry and four IconButton
26-entry inventories and styleFrom 26-entry inventory, pinned Flutter 3.47.2
(d3b14c876900e553bc736ca19295fc09e3853e8e). No baseline admission changed.
Intentional deviations: the iOS-only grouping and per-item style are Natively
extensions, explicitly inactive on Android, requiring iOS 26+ native support.

Evidence: widgets 863 tests pass, followed by the expanded 31-test AppBar suite
(including an additional keyed regroup/reorder regression); public package 106
tests pass, followed by the expanded four-test public API suite including the new
exports. Analysis is clean.
Full existing native iOS suite: 140 tests, one skip, zero failures. Added native
grouping test passes separately on iPhone 18 Pro Max iOS 27.0. It compares actual
symbol frames with an independent UIKit navigation bar in both directions,
checks retained action/separator identity, validates atomic invalid-batch
rejection and verifies regrouping and clearing preserve actions and restore defaults.
The initial probe attempted to
find UIView accessibility labels, but UIKit keeps the labels on its bar items;
the corrected comparison measures UIImageView frames and checks item identity
and configuration directly. No production behavior was altered to satisfy that
probe. Logs: /tmp/natively-groups-{dart,widgets,analysis,native,native-focused,public}.log.

Remaining: iOS 26 and pre-26 device execution, owner visual acceptance, and
existing Phase 15 acceptance gates. Android expressive-group/overflow work is
not admitted by this change. Nothing staged or committed; phase remains open.


## Native AppBar in iOS sheets — 23 October 2026

Owner approved amending ADR-0037 and implementing sheet-owned native chrome.
The old -20 failure was the explicit page-only `navigationItem(forRoot:)`
restriction: a sheet had no navigation controller to own its AppBar. Each sheet
now retains a UINavigationController around its existing route, with the bar
hidden when no AppBar is configured. The existing owner resolves presentation,
rollback, native dismissal and release through that container. Page chrome is
independent. Full-screen modals remain outside this admission.

A failed replacement regression exposed an intermediate disappearance callback
being mistaken for completed restoration. The existing `restoringPreparation`
flag now spans UIKit dismissal and re-presentation completion. No extra state
machine, queue, ABI or Dart Navigator was introduced.

Existing abstractions inspected:
- `NativelyPageNavigation`, its route controller and existing preparation,
  native dismissal, rollback, acknowledgement and scoped retirement paths.
- Native host AppBar association and `Scaffold` managed-chrome/SafeArea rules.
- Existing scene-hosted retirement tests and UIKit control touch driver.

Reason a new abstraction is necessary:
- No new production abstraction is needed. Existing navigation ownership gains
  native UINavigationController containment keyed by the same presentation ID.
- Dedicated fixture widget classes isolate test composition from the owner's
  actively edited example, following AGENTS.md widget composition rules.

Ownership analysis:
- Dart owns route configuration and structural body layout.
- Natively owns native identity correlation, content readiness and release
  acknowledgement through the existing navigation transaction.
- Native platform owns sheet presentation/dismissal, detents, bar layout and
  aggregate safe areas.
- Platform requirement being satisfied: UINavigationItem needs a containing
  navigation controller; sheet detents belong to the presented controller.
- Why existing ownership is insufficient: directly presenting the route supplied
  no native navigation-bar owner. It must not borrow the presenting page's bar.

Flutter API verified: unchanged AppBar/Scaffold admission from the existing full
inventory; no new public parameters. Flutter baseline: pinned 3.47.2.
Intentional deviations: native chrome geometry, zero structural AppBar slot and
explicit SafeArea for non-scrolling content remain. No Flutter-painted geometry
claim is added. Android production code and native insets are unchanged.

Validation fixture: `examples/counter/lib/app_bar_sheet_main.dart`.
The user's `icon_button.dart` remains intact; its current page AppBar action
contains `IOSIconButtonStyle(backgroundColor: Colors.green)`, which the existing
hosted-action validation rejects before the sheet opens. This separate styling
restriction is not widened by the sheet change.

Verification (iPhone 18 Pro Max, iOS 27.0, simulator
`394B2939-328F-412D-9199-74C45E9164E6`):
- Full `NativelyIos` native suite after the rollback correction: 141 tests,
  one skipped, zero failures (`/tmp/natively-sheet-native-final.log`).
- New scene-hosted ownership/native-dismissal, programmatic-dismissal and
  failed-preparation rollback regressions all pass. Existing scoped-retirement
  regressions exercised alongside the initial sheet checks also pass.
- `ControlTests/testNativelySheetAppBar`: passes in 25.338 seconds. Real touches
  exercise a short cancelled downward drag, expansion from medium to large,
  button dismissal, swipe dismissal and repeated presentation. The driver checks
  explicit SafeArea body placement below the native bar and the presenting page's
  usable Add action after each dismissal (`/tmp/natively-sheet-public-final.log`).
- `dart test test/tool`: 33 passing. Analyzer on the new fixture and updated
  selection: clean. `git diff --check`: clean.

Remaining limits: runtime evidence is iOS 27.0 only; older iOS runtime execution
was not performed. Full-screen modal AppBars remain unsupported. The independent
hosted-action styling restriction noted above remains unchanged. This is local
verification, not a hosted CI or Phase 15 completion claim. Nothing committed.
# Sheet navigation ownership review — 2026-10-23

[ADR-0040](../adr/0040-sheet-navigation-containment-and-recovery.md) is **Proposed,
awaiting owner review**. It records the per-sheet UINavigationController ownership
mapping, alternatives, presentation/dismissal/release identity and all ten Phase
14 audit questions for `restoringPreparation`. Classification: keep the observation
guard, conditional on resolving the asynchronous liveness gate. ADR-0037's feature
approval does not stand in for this navigation audit.

No production behavior changed. The main navigation delegate remains off sheet
wrappers: it handles main-stack page preparation/pop and its custom no-chrome
animator. Sheet chrome is applied directly, route appearance owns readiness, and
the outer presentation-controller delegate owns dismissal observation.

**Still open:** no reachable skipped-completion case was reproduced, but neither
Apple's documented successful completion ordering nor the passing rollback test
proves it impossible. The async restoration flag has no independent fault path
if completion never arrives. Do not mark this finding closed or add speculative
timers/state machines. Owner review of ADR-0040 is the requested stop point.

Validation: full native suite 141 executed / 1 skipped / 0 failures; tool suite
33 passed; three scene-hosted sheet tests passed, including failed replacement
restoration; ControlTests `testNativelySheetAppBar` passed. **Runtime evidence is
iOS 27.0 only.** XCTestDevices was empty after testing. Exact selections and logs
are in the [review evidence](stage_3_appbar_evidence/sheet_navigation_review_2026-10-23/README.md).
Nothing was staged, committed or pushed; Phase 15 remains incomplete.


## 2026-10-23 — ADR-0040 option 2 interruption evidence checkpoint

Evidence collection only; containment approval and the open recovery gate are
unchanged. Runtime evidence is **iOS 27.0 only** on
`394B2939-328F-412D-9199-74C45E9164E6`. The existing failed replacement-sheet
scenario retained page 1, original sheet 2 and transaction 5/revision 2; both
restoration calls remained `animated: false`.

| Interruption | Target leg | Observed classification | Placement / reachability evidence | Log |
| --- | --- | --- | --- | --- |
| App background | Dismiss | Ordinary completion | Request at 156084.397; deactivation at 156084.509; dismiss completion at 156085.105 while inactive. Background arrived at 156085.318 during the following re-presentation, whose completion arrived at 156085.539 while backgrounded. Foreground/activation followed normally. Full background during dismissal was not reached. | [log](stage_3_appbar_evidence/sheet_recovery_interruptions_2026-10-23/BackgroundDismiss-resumed.log) |
| App background | Re-present | Ordinary completion | Request at 156098.198; deactivation at 156098.312; completion at 156098.418 while inactive. Background at 156099.109 was after completion; foreground/activation followed. This targeted attempt did not background during the leg; the dismiss-targeted repeat above did. | [log](stage_3_appbar_evidence/sheet_recovery_interruptions_2026-10-23/BackgroundPresent-resumed.log) |
| Scene disconnect | Dismiss | Ordinary completion; disconnect not reached | UIKit refused scene destruction: UISceneErrorDomain 0, current device does not support multiple scenes. No disconnect notification or owner closure. | [log](stage_3_appbar_evidence/sheet_recovery_interruptions_2026-10-23/DisconnectDismiss.log) |
| Scene disconnect | Re-present | Ordinary completion; disconnect not reached | Same UIKit refusal; no disconnect notification or owner closure. | [log](stage_3_appbar_evidence/sheet_recovery_interruptions_2026-10-23/DisconnectPresent.log) |
| Presenter leaves window | Dismiss | Ordinary completion; detachment not reached | The active owner rejected scoped-retirement admission (action 6, epoch 1, navigator 9, transaction 7, revision 2). Presenter remained attached. No forced hierarchy removal. | [log](stage_3_appbar_evidence/sheet_recovery_interruptions_2026-10-23/WindowDismiss.log) |
| Presenter leaves window | Re-present | Ordinary completion; detachment not reached | Same admission rejection with restoringPreparation true. Presenter remained attached. | [log](stage_3_appbar_evidence/sheet_recovery_interruptions_2026-10-23/WindowPresent.log) |
| Rotation | Dismiss | Ordinary completion; rotation not reached | Geometry request rejected: UISceneErrorDomain 101, requested landscapeLeft; controller supports portrait. End orientation remained portrait, 440 × 956. | [log](stage_3_appbar_evidence/sheet_recovery_interruptions_2026-10-23/RotationDismiss.log) |
| Rotation | Re-present | Ordinary completion; rotation not reached | Same geometry refusal; portrait bounds unchanged. This does not establish behavior during an actual rotation. | [log](stage_3_appbar_evidence/sheet_recovery_interruptions_2026-10-23/RotationPresent.log) |

Every attempt delivered the ordinary callbacks and one replacement terminal;
no cancellation, fault or live pending “neither” case was reproduced. Final
projection retained the original sheet and its detents, detached the failed
replacement and cleared `restoringPreparation`. Event order and coordinator
identity matter: the dismiss-time coordinator belonged to incoming presentation,
not demonstrably dismissal. The corrected background repeat observed re-presentation
complete while backgrounded, followed by foreground activation.

[Full evidence and limits](stage_3_appbar_evidence/sheet_recovery_interruptions_2026-10-23/README.md)
and [restoration verification](stage_3_appbar_evidence/sheet_recovery_interruptions_2026-10-23/restoration.txt).
Scene disconnect, live presenter detachment and actual rotation were not reached;
background during dismissal also remains unobserved. No forced hierarchy mutation,
orientation override or synthetic scene callback was substituted. No older runtime
was tested or downloaded.

Against option 2's exit criterion, recommend retaining the open gate for owner
acceptance of these limits or a separately scoped admitted follow-up fixture.
These results neither authorize a production correction nor prove all-version
liveness. Instrumented source/test files were restored byte for byte; only the
requested documentation and evidence remain. No staging, commit, push, subphase
completion or Phase 15 completion.


### ADR-0040 scoped option 2 follow-up — 2026-10-23

Evidence only, **iOS 27.0 only**. Original failed replacement identities and
nonanimated dismiss/re-present paths preserved. Existing iPad Pro 11-inch (M5)
used with disposable multiple-scene plist configuration; original iPhone used
for rotation. No runtimes/devices created or downloaded.

| Case | Dismiss target | Re-present target |
| --- | --- | --- |
| Real owning-scene disconnect | Ordinary completions and one terminal before disconnect | Ordinary completions and one terminal before disconnect |
| Actual rotation | In-leg request refused; actual settled-sheet rotation succeeds | In-leg request refused; actual settled-sheet rotation succeeds |

No live pending “neither” case, cancellation or navigation fault was reproduced.
The iPad tests lost the host process after real disconnect and are not passing
XCTest cases. Owner was open but restoration complete at disconnect; owner
closure and callbacks into a closed owner remain unobserved. Actual rotation
preserved original wrapper identity, medium/large detents and selected large.
Two rotation cases plus a portrait-cleanup repeat passed. No production portrait
restriction was found: the same fixture rotates before setup and after recovery,
but UIKit rejects its in-leg requests. No production orientation override added.

[Detailed results, logs and limits](stage_3_appbar_evidence/sheet_recovery_interruptions_2026-10-23/README.md#scoped-follow-up--real-scene-disconnect-and-rotation)
and [restoration verification](stage_3_appbar_evidence/sheet_recovery_interruptions_2026-10-23/followup-restoration.txt).
Actual interruption overlap remains unreached. Against option 2's exit criterion,
keep the recovery gate open for owner acceptance of timing/OS limits; no evidence
supports a speculative production correction. ADR decisions are unchanged.
Probe source and configuration restored byte for byte; no staging, commit, push
or phase/subphase completion.

### ADR-0040 recovery gate — owner decision (2026-10-23)

The owner accepted the tested iOS 27.0 scope and documented reachability limits
under option 2's exit criterion, and closed the recovery liveness gate. No live,
still-pending owner case was reproduced, so no recovery correction is made.
Recovery liveness on iOS 16–26 is recorded as an untested, accepted exception
(ADR-0040, SUPPORTED_SURFACE). The gate reopens on a reproducible pending case
or contradicting iOS 16–26 evidence. Documentation only; no production change,
staging or commit. This does not complete the subphase or Phase 15.


### Input-driven build recovery and prominent-colour rejection — 2026-10-23

Owner approval of ADR-0035's amendment is recorded with its explicit condition:
all new native commits for the engine are withheld while a build failure remains
unresolved. Healthy State can advance, but publishes only after recovery. Native
interactions retain platform ownership; operations requiring new Dart publication
wait. Debug/release behavior is identical. This intentionally differs from
Flutter's ErrorWidget replacement and independent healthy-subtree updates.

Part B implementation extends Element, ProductionDirtyQueue, NativelyEngine and
RuntimeSession. Failed builds/configuration callbacks wait for real affected
input rather than repeatedly requesting frames. Pending failure does not produce
a successful frame acknowledgement. Existing scope, budget, layout and native
commit retry behavior remains separately tested. The former automatic retry
fixtures now supply real recovery input while retaining identity/publication
assertions. RUNTIME_LIFECYCLE.md and ADR-0035 are aligned.

Part A correction rejects explicit Icon.color, IconButton.color and projected
textColor on prominent AppBar actions on both platforms. The error directs callers
to ios: IOSBarItemStyle.prominent(fill: ...); UIKit chooses glyph contrast.
Six regressions cover the three sources on iOS and Android. Valid Android output
and native rendering are unchanged. ADR-0038 and SUPPORTED_SURFACE are updated.

Existing abstractions inspected: Element/ElementScheduler,
DeterministicScheduler/ProductionDirtyQueue, LayoutOwner, NativelyEngine,
RuntimeSession, IconButton hosted validation and TextButton hosted projection.
Reason a new abstraction is necessary: none; existing owners are extended.
Dart owns configuration/invalidation, Natively owns eligibility and atomic
publication, and UIKit/Android own existing native interactions. No platform
requires retrying invalid Dart builds. The old scheduling conflated retained
unresolved work with immediately runnable work.

Flutter API verified: existing IconButton/AppBar inventories in API_FIDELITY;
Flutter baseline 3.47.2 (d3b14c87). No Flutter public API added. Intentional
deviations: iOS styling extensions and whole-engine publication withholding
instead of ErrorWidget fallback. The full inventory classifications are unchanged.

[Evidence, live probe and validation](stage_3_appbar_evidence/build_recovery_2026-10-23/README.md).
The counter example reports one error per failed attempt; independent State is
withheld visibly, then commits after correction. Hot reload preserves State.
Temporary source/configuration/logging changes are restored byte for byte and
XCTestDevices has no clones. Native runtime evidence is iOS 27.0 only; no release
or physical-device run, or new interaction-specific probe, was performed.

Separate open finding: the initial TextButton probe sent buttonMappingVersion 8,
which the iOS button configuration validator currently rejects (accepts through
7). This happened before the injected build failure. The recovery probe used Text
to isolate this task; the unrelated TextButton host issue remains unchanged.
No staging, commit, push or Phase 15 completion.


### 2026-10-23 — ADR-0041 approved leading slot

Owner approved decisions 1–4, conditional on future pop veto covering Android up
through the same path as system/predictive back. Recorded in ADR-0041 and the
PopScope API-fidelity entry. Disposable hidesBackButton probes on iOS 27.0 and
26.4 both preserve native no-swipe behavior; no compensation or ownership change.

Implemented separate retained AppBar.leading, native implied page back, explicit
leading callbacks, and leadingWidth rejection. Trailing groups exclude leading.
The existing guarded Navigator.pop handles Android up; no queue or gesture owner
was added. Sheets and nested roots do not infer an outer page-back item.

[Validation and evidence](stage_3_appbar_evidence/leading_swipes_2026-10-23/README.md):
both full iOS suites 142/1 skip/0 failures, both real Natively swipe flows pass,
Fold up/custom/system/edge-back flow passes, Android 205 tests pass, widgets 921,
natively 109, engine 95, framework 55 and tool 33 pass; analyzer clean. Additional
mounted scope tests pass. SUPPORTED_SURFACE/API_FIDELITY/FFI_ABI updated after
validation. Drawer/CloseButton inference and arbitrary leading remain deferred or
not admitted as specified. No Phase 15 completion, staging, commit or push.


### 2026-10-23 — ADR-0042 stage 1 implemented and verified

Recorded owner approval for decisions 1/2/3/5; decision 4 remains deferred to
separate Android collapsing stage-2 approval. Independent Fold probe established
static MDC medium/large without body ownership or nested scrolling. UIKit fresh
non-scroll and controller-trait RTL probes passed on 26.4/27.0; real scrolling
acceptance exposed and resolved the insufficient bar-only direction boundary.

Implemented titleSize and typed/equatable platform tuning, cross-platform conflict
validation, fixed Android 112/152 dp leaf slots and retained Toolbar, UIKit native
large titles, explicit route modes and primary-scroll validation. Standard behavior
and existing navigation owners remain. Updated domain specs and admitted the
experimental surface only after validation.

[Stage-1 evidence](stage_3_appbar_evidence/large_titles_stage1_2026-10-23/README.md):
both iOS full suites 142/1 skip/0 failures; both real-touch flows plus larger-text
hidden-back/sheet checks pass; independent standard/large grouped/prominent item
comparison passes. Fold light/dark flows pass, Android host 206 tests, widgets926,
natively109, tool33, analysis clean. Probe sources removed, simulator settings
restored, XCTest clones cleaned. Existing user changes preserved; no staging,
commit, push or Phase 15 completion. iOS16–25 remains unverified; automatic/inline,
competing scroll compositions and Android stage2 remain outside this admission.


### 2026-10-24 — status-bar ownership and registry follow-up

Implemented the approved ADR-0018 status-bar-only ownership exception on top of
the existing direct native lookup and active-touch remap fixes. Both iOS native
suites pass (148 tests each, one skip); distant real-touch status-bar runs reach
the first row and retain it for the 1.2-second observation on iOS 27.0 and 26.4.
Transient unprepared frames were observed and are recorded, not hidden. Browser-driven real touches interrupted the animation on both iOS 27.0 and
26.4 with no Natively offset write; the delegate regression also verifies
resumption of normal prepared-window protection. See the [full evidence and limits](stage_3_appbar_evidence/status_bar_scroll_to_top_2026-10-24/README.md).

Separately, seven PageNavigation single-ID reads now use `nativeView(_:)`; the
structural guard covers all production Swift sources. No navigation ownership
or behavior changed. No Phase 15 completion claim is made.


## ADR-0043 status-top implementation checkpoint — 2026-10-24

Part A: owner-approved status-bar-only v1 preparation implemented; shared scoped
pipeline, acknowledged visible range including under chrome, coalesced listener
delivery and existing offset ownership preserved. Both iOS native suites pass
(149 tests, one skipped, zero failures each), six Dart suites pass and analysis is
clean. Normal and reversed real status-bar taps pass on iOS 27.0 and 26.4; corrected
UITableView baseline and Natively videos have zero screened missing-row bands.
Mid-animation touch overlap was not established by the attempted synthesized
selection and remains open. See
[full evidence and limits](stage_3_appbar_evidence/status_top_sync_2026-10-24/README.md).

Part B: release Time Profiler/Animation Hitches attribution and the production
comparator are deferred because the owner directed simulator-only work. No device
was used for this implementation pass. General synchronous touch preparation is
still unapproved. No subphase or Phase 15 completion is claimed.


## Status-bar preparation lifetime correction — 2026-10-24

Owner-requested ADR-0043 scope correction: no exception is entered at or above
the adjusted physical top, including reversed logical lists; touchesBegan ends
the exception without requiring a drag or didScrollToTop. The existing ending
helper discards pending prepared offsets and adopts UIKit's position. No new
state, timer or touch preparation path.

Independent UIKit real-touch probes on iOS 27.0 and 26.4 delivered neither
status-top delegate callback at physical top. Interrupted animations delivered
didScrollToTop immediately before touchesBegan, without a drag. Omitted
completion was not reproduced; a direct regression omits it deliberately.
The two regression cases failed on the previous host (nine assertions), then
full native suites passed 151 tests, one skipped and zero failures on each
runtime. Real Natively touches interrupted at y=1,841.33 (27.0) and y=3,046
(26.4), with no Natively offset writes, no synchronous requests after ending and
normal asynchronous finger scrolling afterward. This closes the earlier
real-touch overlap limitation, not release-performance or general-touch gates.

[Evidence, exact callback ordering, scope and restoration](stage_3_appbar_evidence/status_top_lifetime_2026-10-24/README.md).
Disposable fixture edits restored byte for byte; unrelated work preserved.
No stage, commit or Phase 15 completion.


## Scroll geometry / Scaffold identity review — 2026-10-25

Fixed the pre-batch baseline for relative corrections on both hosts, retained
Scaffold body identity across title-size mode changes, and preserved/checked the
actual Dart-requested envelope body dimensions during insertion and reattachment.
Initial validation: widgets 946, layout 292, engine 105, framework 55, natively
110; Android host 231; four Fold collapse flows passed. The initial full iOS
runs failed on stale ABI-v5 fixture headers introduced by b34f006. These were
subsequently repaired without a production decoder change. Fresh validation of
the scoped commit tree and remaining limits are recorded in the
[commit validation](stage_3_appbar_evidence/scroll_geometry_review_2026-10-25/commit-validation.md).
This checkpoint does not mark Phase 15 complete.

[Evidence and acceptance limits](stage_3_appbar_evidence/scroll_geometry_review_2026-10-25/README.md).
Indicator-scrubbing investigation is separate and not accepted by these results.

## Indicator scrub diagnosis / ownership stop — 2026-10-25

Exact b34f006 versus its parent, with the same owner fixture on iOS 27.0:
21/168 versus 0/169 encoded frames screened as blank body viewports during an
acquired downward indicator scrub. Current checkout on iOS 26.4: 16/196.
These are variable-rate encoded frame counts, not display refresh/hitch counts.
Clamp lag exists on the parent. Leading corrections introduce a pending-target /
prepared-range coordinate mismatch on HEAD; native position can be shifted
outside the rows just committed. Both root and exact-HEAD builds reproduce it.

Fold's edge gesture was ordinary pan on both builds, not an equivalent native
interactive fast-scroll feature. No Android scrub acceptance claim is made.
Probe edits restored; owner example preserved. No production scrub fix applied:
ADR-0018 now contains a Proposed amendment, because lag-free readiness would
extend ADR-0043 beyond its approved status-bar-only scope. Owner review is the
next step. Existing leading measurement/overlap fixes remain intact.

[Comparison, correlated excerpts, frame sheets and limits](stage_3_appbar_evidence/scroll_indicator_scrub_2026-10-25/README.md).


## Indicator scrub coordinate-consistency fix — 2026-10-25

Implemented the owner's narrow ADR-0018 decision: each relative correction also
translates the existing pending prepared destination on both hosts. Prepared
admission and release now use the same content coordinates as Dart's corrected
rows. This narrow fix adds no new state, ABI or synchronous scope; the existing
clamp lag is retained. The earlier geometry-baseline change separately added
`batchInitialLogicalOffset` and is not part of this translation.

Encoded blank-viewport candidates: iOS 27.0 fixed downward 0/194, upward 0/246
(previous HEAD downward 21/168; parent 0/169); iOS 26.4 fixed downward 0/226,
upward 0/382 (previous checkout downward 16/196; parent not measured). These
counts mean zero complete blank-body candidates detected in the recorded fixed
runs, not universal absence of blanks. They exclude partial gaps and are not
display-refresh/hitch/latency evidence.

All 11 Dart package suites pass (widgets 947); Android unit suite 232 passes;
full iOS suites each execute 157 tests, one skipped, zero failures. Analysis clean.
Host regressions fail before/pass after. The pure Dart coverage passes before
too: it verifies emitted coordinates, not the host's pending destination.
At that checkpoint the extra root tool run had 30 passes/3 failures from two
correction RunnerTests missing classification in HEAD. The review follow-up
below supersedes that result with the classification repair and fresh validation.

[Traces, counts, live checks and limits](stage_3_appbar_evidence/scroll_indicator_scrub_2026-10-25/README.md#approved-coordinate-consistency-fix).
No staging, commit or Phase 15 completion.

## Pending-destination review follow-up — 2026-10-25

Extended each host regression to eight axis/reverse/LTR/RTL configurations × four
positive/negative correction cases. Expected physical positions use independent
extent-minus-viewport arithmetic. Two half-corrections accumulate; the following
empty batch must remain stable. Removing only pending-destination translation
fails the Swift test on iOS 27.0 (32 cases, 128 assertions) and the Kotlin test
(first assertion: expected 20,300, actual 800). Production files restored byte
for byte before final green suites. This narrow fix adds no new state; the earlier
geometry-baseline field remains a separate change.

Reproduced the original root tool result (30 pass / 3 fail): two self-contained
native correction RunnerTests were unclassified. Verified and retained the
checkout's two-entry native classification repair, added a focused regression,
and kept the complete-inventory/duplicate/wrong-fixture checks intact. No tests
excluded. Fresh root tool result: 34 passed.

Fresh full suites: iOS 27.0 and 26.4 each 157 executed / 1 existing pasteboard skip /
0 failures; Android host 232 passed; widgets 947; layout 292. Analysis of these
Dart packages and selection tooling is clean. No unexpected final failures.
Existing video evidence is reused: zero complete blank-body candidates detected
in the recorded fixed runs, not universal absence of blanks. Clamp lag and
physical-device cost/latency remain unmeasured here; Android interactive fast-scroll
is not admitted. No production behavior changed in this follow-up.

[Evidence, commands, removal controls and limits](stage_3_appbar_evidence/scroll_indicator_scrub_2026-10-25/README.md#review-follow-up--2026-10-25),
[file/hunk inventory](stage_3_appbar_evidence/scroll_indicator_scrub_2026-10-25/review-follow-up-inventory.md).
Unrelated geometry/Scaffold/AppBar/example changes preserved. The separate next
task is owner-approved physical-device clamp-lag measurement, without silently
broadening synchronous preparation. Phase 15 stays open; no staging or commit.

## Existing buttons in AppBar.actions — proposal checkpoint, 2026-10-25

Inventoried the current public constructors: Button, TextButton, TextButton.icon,
IconButton, IconButton.filled, IconButton.filledTonal and IconButton.outlined.
Separate FilledButton, OutlinedButton and ElevatedButton families do not exist
here and are not part of this request. Rechecked the complete pinned Flutter
3.47.2 constructor/style inventories and AppBar.actions contract: IconButtons
are typical actions, not a required Widget type. Existing representable rich
title runs, icon/title content and non-layout component wrappers are in scope;
arbitrary action Widgets and unsupported label layouts are not.

The icon-only restriction is intentional and enforced in scoped inflation,
hosted configuration filtering, event admission and both native item paths.
Accepted ADR-0037 section I explicitly requires failure rather than customView
substitution. Complete existing button styling and interaction support needs
an amendment to that contract; widening the Dart type check alone loses data.

The [ADR-0038 amendment, subsequently approved and expanded below](../adr/0038-adaptive-native-icons.md#approved-amendment--native-buttons-in-appbarleading-and-actions-2026-10-25)
records the audit, owners, exact representation/constraint/capability proposal,
native fitting/grouping probe gates and per-constructor validation plan.
System items remain for representable default icons; existing native controls
in UIKit customView / Android actionView are proposed for the other cases.
The toolbar owns placement and bounded action-row fitting; mounted projection,
existing configured-button construction and event routing remain authoritative.
The historical Android zero-width action-view result is an explicit probe
blocker, not claimed resolved or generalized to all action views.

At this proposal checkpoint (superseded by the approval below), awaiting owner
approval of the AppBar.actions-only custom-control mapping,
native constrained hosted fitting, versioned capability and corresponding
iOS style/grouping amendment. No production code or supported-surface
admission changed; no native/runtime acceptance tests ran for this proposal.
The owner's example is preserved. No scrolling changes, staging, commit,
push or Phase 15 completion.


### Native button hosting — owner approval, 2026-10-25

The owner approved ADR-0038's two-mode hosting, constrained native fitting and
versioned capability, expanding the earlier actions-only proposal to both
AppBar.leading and AppBar.actions. The seven current constructors define the
validation slice, not a permanent variant whitelist. ADR-0041's navigation and
slot identity rules remain. Native fitting/placement probes for both slots must
precede production implementation. Runtime admission and Phase 15 remain open.
No implementation or new runtime evidence is claimed by this approval record.


### Native button hosting — executed probe gate, 2026-10-25

Approval is recorded in ADR-0038 for both leading and actions. Focused native
probes exercised all seven existing construction cases, two widths, LTR/RTL and
text scales 1/2 on each runtime: 56 configurations / 112 controls. iOS 27.0: one
test passes. Android Fold: one instrumentation test passes finite allocation,
visibility and local input checks. iOS 26.4: one test has 16 assertion failures
from four narrow text/image trailing controls detaching; 108/112 controls pass.
Independent public UIKit construction, empty title, group separation and a
flexible-constraint wrapper reproduce the narrow failure.

[Evidence, exact matrix and limitations](stage_3_appbar_evidence/button_hosting_2026-10-25/README.md).
This establishes neither impossibility of UIKit hosting nor a complete supported
configuration contract. Per-button fitting alone did not establish a safe
complete-bar capacity rule. ADR-0038 records the specific proposed aggregate
allocation/admission boundary for owner review, without treating it as approved.
Its native-probe stop condition applies; no production hosting was implemented,
no capability version emitted, and supported-surface admission is unchanged.
No scrolling or navigation changes. Disposable probes are removed after evidence
collection; the owner's example stays intact. No physical device use, staging,
commit, push or Phase 15 completion.

Post-probe restoration: both disposable native test sources removed; owner
example hash unchanged; Android .kotlin cache removed and no XCTestDevices
clones remain. `dart test test/tool`: 34 passed; `git diff --check`: clean.
Only ADR/index/task/evidence changes from this task remain beside the owner
example edit; nothing staged. Production suites and end-to-end hosting flows
remain outstanding because implementation is blocked at the probe gate.


### Native button hosting — focused iOS fitting follow-up, 2026-10-25

The requested narrow investigation is complete; production remains paused, with
no new surface admitted. [Report and retained probe sources](stage_3_appbar_evidence/button_hosting_2026-10-25/fitting-followup.md)
separate final observations from preliminary samples. The settled package probe
records 56 configurations / 112 controls on each runtime: independent widths,
Add/no Add, direct/wrapper, independent plain UIKit/Natively factory, LTR/RTL,
and 14/28-point text. Each observational test completed; failed-fit cells remain
in the matrix rather than being called acceptance passes.

In the 260-point iOS 26.4 wrapper fixture, the last tested attached/hittable
combined widths are 200 points without Add and 144 with Add; one point more
detaches Share. Those are fixture observations, not platform constants. Direct
hosting and native intrinsic fitting also fail natural-size combinations on
both runtimes. The independent narrow real-app attempt fails Share hittability
and settles with UIKit ellipsis. This is not admitted overflow. Wider 440-point
real-input tests pass six configurations and 14/14 callbacks per runtime:
iOS 26.4, 43.624 s; iOS 27.0, 57.181 s. Larger text/RTL captures are retained.
Subview rectangles are measured; they are not a glyph-ink containment proof.

ADR-0038 replaces the vague aggregate-width suggestion with a **Proposed** strict
native-capacity admission policy: native per-control fitting and UIKit placement,
no Natively width division or fixed cap; reject an unusable complete candidate
rather than shrink, drop or invent overflow. Available geometry, explicit
constraints, title/system items, resizing/RTL/scaling and cannot-fit behavior
are specified. Owner approval and proof of a faithful public pre-publication
measurement method remain required. The earlier package/app discrepancy is an
explicit limit. Accepted two-mode/both-slot decisions remain unchanged.

Disposable package probe removed; both Control files restored byte for byte,
and owner example unchanged. No production, Android, inheritance or scrolling
changes; no phone use, staging, commit, push or Phase 15 completion. Follow-up
validation/restoration checks are recorded in the evidence report.

Follow-up checks: `dart test test/tool` 34 passed; `git diff --check` clean.
Control source hashes and owner example hash match the pre-probe baseline;
disposable source absent, index empty and no XCTestDevices clones. Native probe
completion is not full-suite or full-hosting acceptance. Only documented evidence
and the Proposed capacity-policy clarification are retained from this follow-up.


### Native button hosting — narrow overflow check, 2026-10-25

Owner directed a brief menu-integration check instead of capacity-admission work.
[Evidence and disposable source](stage_3_appbar_evidence/button_hosting_2026-10-25/overflow-integration.md):
explicit fixed-group menu representation passes current label, disabled/enabled
and callback updates on iOS 26.4 (1/0, 18.974 s) and 27.0 (1/0, 21.402 s).
Custom-view/item-only attempts failed on 26.4; the standard reference worked.
27.0 required extra system items to acquire overflow. The strict capacity proposal
is superseded. Menu presentation adapts the custom button to a semantic native
menu action; full hosted-button implementation and acceptance remain open.
Disposable Control files restored byte-for-byte; example preserved; no production,
staging, commit, push or physical-device operation. Phase 15 stays open.

### Shared AppBar button hosting implementation — 2026-10-25

The owner-approved both-slot, two-mode hosting and UIKit-owned overflow are now
implemented. This supersedes the preceding implementation-paused checkpoints.
All seven current constructors reuse existing configuration, native factories,
fitting, content projection and events. System-representable default icons keep
the system-item path. Native controls retain supported styles/interactions while
visible; explicit iOS group menu representations expose synchronized primary
actions using native menu appearance. No aggregate admission allocator, scrolling,
inheritance or navigation-coordination change was made. Hosting capability v1 is
an optional export; existing measurement records and mutation opcodes are unchanged.

[Evidence, reproduction sources, excerpts and limits](stage_3_appbar_evidence/button_hosting_2026-10-25/implementation.md):
widgets 979; natively/ffi/layout/tool combined 546; fresh tool 34; analysis clean;
12-package architecture and six hygiene suites clean. Native iOS 27.0: 158 tests,
1 skipped, zero failures (24.441 s); iOS 26.4: 158, 1 skipped, zero failures
(19.671 s). Android host: 233 passed. Both iOS real-touch seven-constructor flows
and overflow flows pass; Fold instrumentation passes (13.031 s). A disabled
accessibility-state defect found by live input was independently reproduced in
a native regression and corrected through the shared button path.

Automatic leading precedence, custom callback behavior, keyed identity, updates,
removal, disabled state, RTL, sizing and composed rich-label/event projection are
covered. Runtime evidence is iOS 26.4/27.0 and the Fold; full accessibility,
exhaustive visual combinations and hosted CI wiring for the new fixture drivers
remain unverified. Native overflow does not promise custom backgrounds/layout or
long-press/hover/focus equivalence. Owner example and unrelated changes preserved;
no physical phone, staging, commit or push. Phase 15 remains open.

### Reopened mixed-button acceptance and shared-style proposal — 2026-10-25

The focused review reproduced loss of a neighboring prominent item's fill when
custom-control hosting projected one multi-item UIKit group. Independent UIKit
controls reproduced it. The host now isolates explicit prominent/non-sharing
items within native groups and clears custom menu groups when the final custom
control is removed, retaining ordinary item identity. No API, ABI, placement
allocator, navigation or scrolling change was introduced by this correction.

[Reacceptance evidence](stage_3_appbar_evidence/button_hosting_2026-10-25/reacceptance.md):
the regression failed before correction. Fresh full native suites: iOS 27.0,
158 tests/1 skipped/0 failures (21.952 s); iOS 26.4, 158/1/0 (21.660 s).
Real mixed camera/Add/prominent-plus input passes on each runtime, including RTL,
removing/restoring Add and single callback counts. Root tool tests: 34 passed.
Earlier valid seven-constructor/leading/overflow evidence was reused.

The current default text/image toolbar presentation is still not visually
accepted. TextButton lacks the equivalent explicit iOS configuration available
to IconButton. ADR-0038 now proposes a shared configuration/style/appearance API
with compatibility aliases, existing platform precedence and representation-
specific color restrictions, awaiting owner approval before implementation.
An independent iOS 27 configured-control color probe does not establish all
factories/states or iOS 26.4 behavior.

Crowded Fold input found overlapping leading/action hit regions: pressing the
action's center invoked leading. This is not accepted narrow-width behavior and
requires a concrete native policy decision, not an aggregate allocator or an
invented overflow subsystem. Open-menu live metadata, large-text ink/hit coverage
and owner visual acceptance remain open. Disposable Control sources restored
byte-for-byte; owner example left in place; no physical-device use or Git writes.
Phase 15 remains open.

### Shared styling, hosted press foreground and Android overflow — 2026-10-25

Supersedes the preceding proposal/open mapping defects following owner approval
of shared IOSButtonConfiguration/Style/Appearance, compatibility aliases and
existing explicit-platform precedence, plus Android native IF_ROOM overflow.
Both AppBar slots reuse shared native construction/fitting/events. Default hosted
text/image uses plain configuration and adaptive foreground; explicit colors and
styles, isolated prominent system items and system/custom transitions remain.
A highlighted-state standalone blue fallback was reproduced and removed through
dynamic native foreground configuration, retaining UIKit feedback and standalone
defaults. Android native menu measurement plus constrained natural leading fixes
the reproduced overlap/wrong-target activation without aggregate allocation.

[Fresh evidence and limitations](stage_3_appbar_evidence/button_hosting_2026-10-25/shared-styling-followup.md):
Dart widgets/natively/ffi/layout 981/110/110/292 pass; tool 34 pass. Analysis has
no errors/warnings and six informational compatibility-alias deprecations. Full
iOS 27.0 suite 158 tests/1 skip/0 failures (24.176 s); iOS 26.4 158/1/0
(21.990 s). Seven-constructor/shared-style flows, mixed actions and real default/
override/cleared press sequences pass across both runtimes/light/dark. Android
host 234 pass; real Fold 320 dp crowded LTR/RTL input passes with current and
distinct callbacks, disabled overflow and no leading/action overlap or wrong target.

Open-menu metadata refresh/removal, complete narrow/large-text ink and accessibility
acceptance, older iOS and new-driver CI wiring remain unverified. Owner visual
acceptance and Phase 15 remain open. Owner example/unrelated work preserved; no
physical-device operation, inheritance refactor, scrolling change or Git write.

### Prominent text hosting and Android primary-only overflow — 2026-10-25

Owner-approved ADR-0038 mapping now accepts prominent text/image controls in
leading and actions through the shared native prominentGlass configuration,
including explicit fill and configured foreground precedence. Compatible icon
system items retain their separate prominent mapping. Android menu enabled state
now additionally requires a registered current primary callback; visible
long-press-only controls remain enabled. No new ABI, state or ownership change.

[Evidence and limits](stage_3_appbar_evidence/button_hosting_2026-10-25/two-button-followup.md):
widgets 990, natively 110, FFI 110, tool 34 pass; Android host 235 pass and focused
Fold input passes. Full native iOS 27.0 and 26.4: each 158 tests, 1 skip, 0 failures.
Analysis has no errors/warnings, six existing compatibility-alias infos. Prominent
text/image input in both slots passes on both runtimes, with fill/foreground,
plain/restored, disabled, RTL and neighboring system-item checks. One earlier
26.4 run observed an extra Add activation; no cause was proven, and the failed
run remains documented alongside strengthened per-control passing repeats.
Visual inspection is representative, not owner acceptance or exhaustive transient
pixel/ink coverage. Known unrelated golden/native-library failures were not
repaired or called passing. Owner example/current unrelated edits preserved;
no physical-device, inheritance, scrolling or Git-write work. Phase 15 stays open.

### Configured prominent toolbar background correction — 2026-10-25

The rejected nested capsule came from the configured control and its enclosing
bar item both drawing glass. The existing iOS projection now suppresses the
bar-item background for configured prominent appearances and keeps those items
in singleton groups; clearing restores the ordinary background setting without
replacing identities. System prominent items remain unchanged. No API/ABI,
layout, interaction or Android change.

[Evidence and limits](stage_3_appbar_evidence/button_hosting_2026-10-25/outer-background-correction.md):
test-first reproduction failed six missing-suppression assertions. Fresh native
navigation-host checks pass: 22 on iOS 27.0 and 22 on iOS 26.4. Representative
captures show the outer capsule removed. Real input passes on 27.0 (102.048 s);
26.4 fails after its text-only appearance phases, with 5/5/6 rather than 6/6/6
and both configured controls disabled after the re-enable/RTL sequence. Cause
not established; that input gate remains open. Prior passing suites are reused
where code is unchanged, not reported as rerun. Example and unrelated work
preserved; no physical device or Git write. Phase 15 stays open.

### Native toolbar appearance and interaction correction — 2026-10-25

The owner rejected standalone prominent press behavior after the outer capsule
correction. Semantic text/image `IOSBarItemStyle.prominent` now uses content-only
configured UIButton content inside a prominent UIBarButtonItem. UIKit owns the
background, fill and press interaction. Explicit configured glass appearances and
foreground overrides remain effective; clearing retains item/control identity.
No API/ABI, navigation, scrolling or Android production change.

[Evidence, source scope and limits](stage_3_appbar_evidence/button_hosting_2026-10-25/toolbar-context-followup.md):
full native suites on iOS 27.0 and 26.4 each ran 158 tests, 1 skipped, 0 failures.
Three real-input ControlTests passed on each runtime, covering foreground press
behavior, mixed items and prominent text/image controls in both slots. Independent
UIKit probes passed on both. Dart widgets 990, natively 110 and tool 34 passed;
analysis has six existing compatibility-alias deprecation infos, no errors/warnings.
The current owner example was rebuilt and visually checked on both runtimes; this
task did not edit it. A concurrent change is identified in the evidence manifest.
Prior intermittent 26.4 input failures remain recorded without an invented cause.
Disposable sources restored; owner example and unrelated changes preserved; no
physical device or Git write. Phase 15 and owner visual acceptance remain open.


### IconButton constructors / status-bar-return investigation — 2026-10-26

Implemented owner-approved explicit iOS appearance precedence for ordinary,
filled, filledTonal and outlined IconButtons, both AppBar slots. Shared configured
content and native system appearance are reused; Android Material profiles remain
unchanged. Avoided unchanged group/menu projection using transaction differences.
No new state, ABI or ownership change. Validation: widgets 998, natively 110,
FFI 110, layout 292, tool 34; Android unit 235/input 2; each iOS native suite
158 with one skip/no failures; each hosted/mixed ControlTests selection 2 passed.
Analyzer has only six pre-existing natively alias infos.

Deep status-bar returns reached stable Item 0, but recorded blanks persist on
26.4/27.0, mixed and system-only toolbars, with and without unchanged projection.
Scope-refused requests plus zero attached-row intersections explain immediate
coverage failure; ancestor layout invalidation origin remains unproven. No scroll
fix or broader synchronous preparation is claimed. Example/probes restored;
no physical device, staging, commit or push. Owner visual acceptance/Phase 15 open.
[Evidence, source inventory and limits](stage_3_appbar_evidence/button_hosting_2026-10-25/icon-variants-scroll-return-followup.md).


### Status-bar return layout-boundary correction — 2026-10-26

Follow-up resolves the earlier unproven invalidation origin: row/viewport work
propagated through loose cross-axis constraints to the tight 440 × 956 body
Column, although children cannot affect viewport size. The lazy viewport now
uses the existing relayout boundary on that constraint-sizing fact. Genuine
ancestor size changes still refuse scoped preparation. No native scrolling,
ABI, engine admission or ownership change; no broader synchronous scope.

[Evidence and exact source inventory](stage_3_appbar_evidence/button_hosting_2026-10-25/status-return-layout-boundary.md):
fail-before/pass-after regression; layout 293, widgets 999, engine 105, framework
55, natively 110, tool 34 passed. Both full iOS native suites: 158 tests, one
skipped, zero failures each. Four deep returns per runtime pass; post-preparation
coverage samples 384/384 (27.0) and 383/383 (26.4) complete with no uncovered
vertical interval. Zero complete blank-body candidates detected in the recorded
runs; partial-row/display-refresh coverage and release costs are not established.
Real-touch interruption and ordinary finger scrolling pass on both runtimes.
Six existing analysis infos, no errors/warnings. These results came from the
combined diagnostic checkout. The isolated scoped snapshot subsequently passed
434 layout/visible-range/engine/tool tests and layout/widgets analysis with no
issues; no excluded toolbar/native/ABI change is required.

Temporary diagnostics/fixtures restored; owner example and unrelated work
preserved. No agent-operated physical-device run occurred during diagnostics or
packaging. Historical introducing commit unproven. The owner subsequently verified status-bar
scroll-to-top on their physical iPhone in profile mode (2026-10-26). This is owner
interaction testing, not an instrumented release-performance measurement.
Toolbar visual acceptance and Phase 15 remain open.

### Default filled-button background completion — 2026-10-26

**Superseded:** the owner rejected the retained standalone capsule. This checkpoint
records the prior implementation, not accepted default toolbar presentation. The
contextual correction below replaces its filled-default mapping.

The existing shared-background suppression missed `IconButton.filled`'s implicit
prominent-glass factory. Native construction and the shared leading/actions
projection now use the same effective appearance after constructor defaults and
explicit overrides. Semantic bar prominence retains its bar-owned background;
plain overrides restore shared hosting and clearing restores the filled default.
No new state, public API, ABI, Android or scrolling change.

[Focused evidence and reproducible disposable sources](stage_3_appbar_evidence/button_hosting_2026-10-25/filled-background-followup.md):
the expanded regression failed 10 assertions before the correction. Both full
native suites passed: 158 tests, one existing skip, zero failures on each of iOS
27.0 and 26.4. One focused real-input flow passed per runtime, covering both slots,
style clearing, disabled/re-enabled state, callback updates and RTL. Resting and
held captures show a single configured prominent surface, ordinary shared hosting
after a plain override, and retained green bar-owned semantic prominence. The 34
tool tests passed. Native identity and menu regressions passed; no fresh crowded
overflow interaction, dark-mode or physical-device measurement is claimed.

Disposable fixture removed and driver restored byte for byte; owner example and
unrelated work preserved. No staging, commit or push. Phase 15 and owner visual
acceptance remain open.


### Contextual filled toolbar mapping — 2026-10-26

**Superseded for simple default selection/geometry:** the subsequent consistency
checkpoint corrects the still-divergent implicit configured-control selection.
Prior observations are retained; they do not establish equivalent default sizing.

Owner-requested correction supersedes the preceding standalone-capsule result.
Default `IconButton.filled` in either AppBar slot now uses content-only configured
content and the existing prominent UIBarButtonItem surface. Explicit button/bar
appearances win; clearing restores this toolbar default. Colors, configured
identity, callbacks and menu representation keep their existing paths. Other
constructor defaults, standalone buttons and Android output are unchanged.
No new native mechanism, public API, ABI, scrolling or interaction state.

[Focused report, reproducible sources and captures](stage_3_appbar_evidence/button_hosting_2026-10-25/filled-toolbar-default-followup.md):
widgets 1,001, natively 110 and root tool 34 tests passed; changed-package analysis
is clean. Focused native hosting regression passed on each runtime. Four real-input
runs passed (one light and one dark on each of iOS 26.4 and 27.0), covering both
slots, expanded/collapsed bars, held states, plain overrides/clearing, green semantic
fill, disabled/re-enabled state, current callbacks and RTL. Agent visually compared
the captures with the retained native bar-prominence reference. Initial 26.4
zero-test invocations were excluded and rerun with fresh test discovery.
The previous full native suite evidence is reused, not claimed as a fresh run.
No fresh crowded-overflow interaction or physical-device result is claimed.

Disposable fixture removed and ControlTests restored byte for byte. Owner example,
Xcode project and unrelated changes preserved. No staging, commit or push.
Phase 15 and owner visual acceptance remain open.


### Equivalent implicit/explicit filled toolbar hosting — 2026-10-26

The contextual style is now resolved before representation selection. Simple
icon-only `IconButton.filled` uses the existing system prominent UIBarButtonItem
in both slots, whether prominence is implicit or explicit. Explicit fill is the
only projected-property difference. Real sizing, style and secondary-interaction
requests retain configured hosting; clearing them restores the system path on the
same native node. No native production, standalone, Android, ABI or scrolling
change was made in this follow-up.

[Focused report and reproducible evidence](stage_3_appbar_evidence/button_hosting_2026-10-25/filled-hosting-consistency.md):
the two direct slot comparisons failed before correction. Fresh results: widgets
1,005, natively 110, tool 34, focused Dart file 143; analysis clean. Two focused
native hosting/group tests passed per runtime. Four real-input flows passed
(light/dark on each of iOS 27.0 and 26.4), with the exact house-symbol examples,
expanded/collapsed bars, held states, clearing, current callbacks and disabled
state. Both slots measured 36 × 36 point accessibility item frames in every phase;
agent-inspected resting/held captures show circular toolbar surfaces, without the
default capsule. These frames do not measure the complete painted glass or hit
region. Previous full native-suite evidence is reused, not a fresh full run.
No fresh crowded overflow, RTL, Android-native or physical-device run is claimed.

Disposable fixture removed; ControlTests and Xcode project match their starting
bytes. The owner example was not edited by this task; concurrent owner edits were
preserved. Existing native changes remain intact. No staging, commit or push.
Owner visual acceptance and Phase 15 remain open.

### Prominent image-and-text foreground — 2026-10-26

The configured prominent title already defaulted to white, but its template
image inherited adaptive bar tint. The shared native resolver now supplies the
missing image-color default independently, preserving explicit symbol, text-only
and shared overrides. System icon-item hosting, prior filled selection, standalone
defaults, Android and scrolling are unchanged.

[Focused report, source patches and close-ups](stage_3_appbar_evidence/button_hosting_2026-10-25/prominent-foreground-followup.md):
fresh full native suites on iOS 26.4 and 27.0 each passed 158 tests with 1 skip;
final focused regressions passed on both after an extra disabled-state assertion.
The focused Dart AppBar file passed 143 tests; root tool tests passed 34.
Widget-package analysis is clean. Real-input flows on both runtimes
kept one mounted route through default, independent/shared overrides and clearing,
each light → dark → light, including held/released/disabled states and current
callbacks in both slots. Agent-inspected captures show consistent white default
symbol/text, adaptive plain controls and native press feedback. Explicit colors
remain configurable; exact composited image/text RGB parity is not established.

Disposable ControlTests restored byte-for-byte; separate fixture retained as a
patch and removed. Concurrent owner example edits and the Xcode project were
preserved. No physical-device operations, staging, commit or push. Owner visual acceptance and Phase 15 stay open.


### Hosted presentation dimming — 2026-10-26

The title's base foreground allowed UIButton to replace it with a tint-derived
color while the image retained its separately resolved input. The existing hosted
title transformer now carries that input explicitly, including state-palette
updates. No sheet replay, interaction observer, hosting-selection, Android or
scrolling change. Rich attributed content retains its own attributes.

[Report and independent UIKit comparisons](stage_3_appbar_evidence/button_hosting_2026-10-25/presentation-dimming-followup.md):
new dimmed-title regression fails before the correction; five focused native tests
pass on each of iOS 26.4 and 27.0. Real-input flows pass on both, with both slots,
default/independent/shared/cleared colors, same-mounted light → dark → light,
pressed and disabled states, repeated sheets and current callbacks. Annotated
captures show the anomalous default dark-green title corrected. Native inherited
blue prominence dims grey on iOS 27.0 but not 26.4 in the exact reference; explicit
fills and explicit-color composition differ legitimately. No universal identical
image/text RGB or new full-suite claim.

Disposable fixtures restored/removed; owner example, Xcode project and unrelated
work preserved. No physical-device operation, staging, commit or push. Owner
visual acceptance and Phase 15 stay open.

### Independent public button widgets and separate grouping correction — 2026-10-26

Owner-approved ADR-0038 subtype removal is implemented: IconButton and TextButton
independently use NativeControl and the same configured element through private
inputs. Generic Button no longer synthesizes TextButton; IconButton no longer
mounts empty Text. Constructor/property APIs remain, except approved subtype
assignability; native configuration, fitting, focus/state/events and identity
owners are reused. The accepted singleton group rule is separately corrected for
effective prominent text/image-text/generic actions on both platforms; ordinary
configured glass is not newly isolated.

[Report, API audit, ownership and limits](stage_3_appbar_evidence/button_hosting_2026-10-25/public-button-separation.md):
1,017 widget tests, 110 natively tests and 34 tool tests passed. Focused native
selections passed 20 tests each on iOS 26.4/27.0; Android host/measurement classes
passed 126. Analysis has only six existing deprecated-alias informational notices.
Failing-before characterization/grouping regressions and mounted selected-icon
State tests protect the changed boundary. Prior native visual evidence is reused;
no fresh real-touch, full-suite, physical-device or final visual acceptance claim.
Owner example/Xcode changes preserved. No staging, commit or push. Phase 15 open.


### Repeated managed asset image scrolling — 2026-10-26

The equal-geometry disposable image/empty fixture confirmed repeated independent
UIImage file loads on mounting. The managed resolver now reuses UIKit's named
resource cache with full-path identity; no Natively cache, async loader, image
resampling, scrolling or toolbar change. Owner example and Xcode edits preserved.

[Report, source probes and limitations](stage_3_appbar_evidence/image_scroll_2026-10-26/README.md):
Release native probe retained 120 image backings before vs one with resource
reuse. Debug simulator image-mode completed clamp holds on iOS 27 had descriptive
p95 70.894 ms before vs 7.806 ms after; not physical finger latency or device
release timing. iOS 26.4 fixed p95 8.849 ms. No RSS reduction demonstrated; no
complete blank-body candidates detected at 10 fps in the recorded runs, without
a universal coverage claim. Exact Dart/event attribution remains unmeasured.

New resource sharing regression fails before and passes after. Final focused
Release native selections passed 8 each on iOS 27.0/26.4; tool tests 34 passed.
Real-input empty/image, acquired scrub/reversal and status-bar return flows passed
on both runtimes. Disposable instrumentation restored; no physical operations,
staging, commits or pushes. No full-suite or Phase 15 completion claim.

### Expressive foundation and static fitting proposal — 2026-10-26

Owner-approved Android foundation migration uses MDC Views 1.14.0 and
Theme.Material3Expressive.DayNight.NoActionBar consistently in construction,
fitting, example and generated projects. The owner subsequently excludes arbitrary
Android button-shape inputs: reject explicitly, retain native stateful shapes and
native identity; iOS unchanged. Removing static template-shape copying fixes a
second source of animation loss on ordinary updates. No control replacement or
restricted API is used. Generic Button's public policy remains a separate decision.

[Migration evidence, reproduction, API audit and limits](stage_3_appbar_evidence/expressive_foundation_2026-10-26/README.md):
1,020 widget tests, 237 Android unit tests, 34 tool tests and six CLI generation
tests pass; analysis clean. Independent native real-input shape comparison passes
for five profiles, and two hosted-button flows pass. A generated project builds
and responds after normal managed-asset sync. Debug emulator evidence only.

The initial AppBar acceptance was **3 passed / 2 failed** (superseded by the
focused follow-up below), not complete: independent MDC fitting
is 116.513/125.949 dp against 112/120 dp resource minima, and a downward-fling
assertion settles at 197.333 dp instead of zero. The latter is not established as
pre-existing/unrelated. No scrolling compensation or weakened assertion applied.

At owner request, [ADR-0042's static fitting proposal](../adr/0042-native-appbar-large-titles.md#accepted-amendment--static-expressive-appbar-intrinsic-fitting-2026-10-27)
separates content intrinsic height from system insets, retains Dart constraints and
structural layout, and originally described cache-only layout / unresolved-measurement publication.
That lifecycle proposal is superseded by the ADR-0012 correction below. **The new
AppBar capability/wire contract is Proposed and unimplemented.** Static sizing remains in this migration, not
accepted as deferred completion. Bounded iOS acceptance and broader Android
visual/accessibility gates remain open. Owner example/Xcode work preserved;
no physical operations, staging, commits or pushes. Phase 15 remains open.


### Expressive static-fitting revision and native fling diagnosis — 2026-10-26

The owner corrected the earlier synchronous-FFI premise: ADR-0012 permits an
immediate native intrinsic query through the platform-neutral measurement service
on a cache miss. ADR-0042's Proposed static fitting amendment now extends that
existing service/cache/transport path. It proposes content-only width-dependent
height, a separately advertised static-AppBar capability and NATM/NATR v12 kind 3,
without increasing content-button mapping. No layout suspension, withheld
publication or resumption mechanism is needed or implemented. New ABI approval
remains required; static sizing is unresolved within this migration, not deferred
as complete. Insets remain outside the metric and Dart retains constraints and
structural layout.

[Independent fling comparison and fresh results](stage_3_appbar_evidence/expressive_foundation_2026-10-26/fling-followup.md):
with identical starting child/bar offsets, viewport/range and recorded input,
Natively and a plain MDC reference both finish at zero for a 159 ms downward
stroke and both stop at 397.1282 dp for a 341 ms stroke. The historical 197.333 dp
endpoint itself was not reproduced. The fixed-zero fling assertion was invalid;
finite native velocity does not guarantee the endpoint. Retained acceptance now
observes settlement, asserts child-first return/range invariants, and retains the
controlled-drag zero endpoint check. No production scrolling change.

Five focused AppBar input checks pass (60.872 s), including the formerly blocked
rapid flicks and large-title RTL/LTR, dark/light status bars, rotation/body
agreement and navigation. Two disposable matched-input native comparisons pass.
The envelope title-height expectation now uses an independent MDC fit rather than
a resource minimum. This does not repair the separately observed static slot.
Fresh root tool checks pass (34), CLI generator checks pass (6), and analysis of
the changed CLI test is clean. Generated iOS plists have no legacy-appearance
opt-in; runtime and accessibility acceptance is not inferred from that assertion.
Older passing native-shape, hosted-button and generated Android evidence remains
valid and is reused. No new iOS production behavior or complete iOS settings
acceptance is claimed. Generic Button policy, broader platform acceptance and
Phase 15 remain open. Owner example/Xcode changes preserved; no physical-device
operations, staging, commits or pushes.


### Approved static Expressive AppBar fitting — 2026-10-27

The owner approved the revised ADR-0042 intrinsic extension, independent Android
capability 1 and NATM/NATR v12 kind 3. This supersedes the earlier Proposed status
above. Public leadingWidth remains rejected; fixed button sizing resolves into
existing nested v5 min/max fields through the mounted resolver. No scheduling,
suspension, public API or structural ownership change is introduced.

Implemented through the existing measurement service/cache/transport and detached
native factories. Dart applies constraints and positions the body; the native
metric excludes system insets. Static and collapsing acceptance were run separately.
[Implementation, fresh validation and limitations](stage_3_appbar_evidence/expressive_foundation_2026-10-26/static-fitting.md):
layout 296, FFI 113, natively 111, widgets 1,023, root tool 34; Android host 242.
An additional parent-minimum-height test passes in the 12-test AppBar selection.
Static and generated-project real-input checks pass, as do five collapsing checks.
The latter reuse the independently justified finite-fling correction without
changing production scrolling. iOS 26.4 and 27.0 each pass a mounted toolbar flow
with increased contrast and accessibility-extra-large text. No fresh full iOS
native suite or physical-device result is claimed.

Android default-palette contrast, broader accessibility/system configurations and
generated-iOS runtime acceptance remain open. Generic Button policy remains a
separate owner decision. Owner example/Xcode changes preserved; no physical
operations, staging, commits or pushes. Phase 15 remains open.


### Expressive default-palette correction and acceptance — 2026-10-27

The low-contrast static dark capture was independently traced to the separate
fixture's local forced-light Theme over dark native surfaces, not missing native
resource invalidation. Removed that fixture override; owner example is unchanged.
No production framework theme, fitting, scrolling or ABI change in this follow-up.
[Report and contrast method](stage_3_appbar_evidence/expressive_foundation_2026-10-26/dark-mode-contrast.md):
23 native unit tests, two static and two seven-constructor/overflow live checks,
two generated Android checks plus one generated scale-2 palette check pass.
Enabled text samples measure 6.12:1 light and 10.91:1 dark; native state lists,
explicit override/clearing, callbacks and retained identity are independently checked.
These are emulator/debug functional results, not release or physical measurements.
Generic Button policy and broader platform/accessibility acceptance remain open;
Phase 15 remains open. No staging, commits or pushes.

Fresh bounded iOS follow-up: one disposable accessibility probe passes on each of
26.4 (102.597 s) and 27.0 (115.060 s), separately enabling Reduce Transparency and
Reduce Motion around the existing mixed-toolbar input/color-clear flow. Settings
and test source restored; compact captures/source patch retained in the report.
This closes those specific unchecked settings, not all accessibility acceptance;
no motion-performance, generated-iOS or iOS 16–25 coverage is claimed.


### 27 October 2026 — native dimensions and button typography follow-up

[Native default-sizing report](stage_3_appbar_evidence/expressive_foundation_2026-10-26/native-default-sizing.md):
standard/static medium/large/pinned-row defaults now come from native intrinsic
queries through existing service/cache/v12 owners (independent capability 2).
Dart applies constraints and structural placement; insets counted once; explicit
standard height and clearing retained. Independent native geometry/partial-title
checks, 247 Android units and focused Fold static/title/collapsing flows pass.
Dart widgets 1,025, layout 297, FFI 114 and natively 111 pass at the recorded snapshot;
final focused widgets 169 pass. No fresh physical or iOS suite claim.

[Button typography diagnosis](stage_3_appbar_evidence/expressive_foundation_2026-10-26/button-native-typography.md):
independent MDC light/dark references have weight 500 while the unstyled configured
control receives 400. No hardcoded replacement is admitted. Optional weight/size/style
is lost in the shared resolver and legacy records cannot preserve it.
ADR-0037's capability/v13/marked-property amendment is Proposed pending owner review;
implementation and default/explicit/clearing acceptance remain required within the
migration. Generic Button policy remains separate. Phase 15 remains open.
Owner example/Xcode preserved; no staging, commits, pushes or physical operations.

Final documentation/tool check: root test/tool 34 pass; git diff --check clean.
Diagnostic test restored byte for byte; owner example and Xcode SHA-256 values
match the starting snapshot; index remains empty.


### 27 October 2026 — approved native-default typography implementation

Supersedes the earlier Proposed/pending status above. Owner approved ADR-0037's
independent Android typography capability 1, NATM/NATR v13 and marked mounted
properties on 2026-10-27. Implemented through existing button/projection, cache,
transport and themed factory/updater owners. Omitted typography remains optional;
explicit 400/700 and partial overrides are honored; clearing restores the current
native component default without replacing the mounted control. Ordinary Text,
iOS, button mapping and independent AppBar capability remain unchanged.

[Fresh report and evidence](stage_3_appbar_evidence/expressive_foundation_2026-10-26/button-native-typography.md):
layout 299, FFI 119, widgets 1,027, natively 111, tool 34 and Android host 253 pass.
Analysis has no errors/warnings (six existing compatibility-alias infos).
Real Dart/JNI Fold flow passes: three controls across standalone/leading/actions,
light → dark → light, default/400/700/partial/clear, pressed/disabled and 117 current
callback increments. Independent native references cover all five native profiles,
measurement/rendering and scale-once semantics. No new physical, older-runtime,
generated-v13, focus-traversal or shape-animation-recording claim.

### 27 October 2026 — native collapsing-title animation correction

Removed forced SCALE and obsolete cross-fade explanation; no replacement mode
assignment. Medium/large and theme reconstruction inherit the themed MDC default.
No accepted ADR mandated scale; ADR-0042 records this scoped owner correction,
separately from the typography ABI approval. No scrolling coordination change.

[Report, compact clip and native comparison](stage_3_appbar_evidence/expressive_foundation_2026-10-26/native-title-transition.md):
independent regression fails with the old override; 12 focused tests pass after
removal, full Android host suite 253 passes. Paired native medium/large controls,
scale 1.3, default/explicit 22 dp title, light → dark → light, partial/full collapse,
reversal and expansion: 84 settled bitmap pairs, zero differing pixels, four real
action taps once each. Two matching real-Dart list tests pass (37.871 s), covering
collapse/expand, rapid flicks, RTL, retained toolbar, insets and live dark mode.
Visual inspection confirms native title fading rather than imposed scaling, with
no additional duplicate/clipping against the reference in these cases.
The paired fixture is not whole-toolbar dark-palette or frame-performance acceptance.

Owner example/Xcode hashes preserved; index remains empty. No physical operations,
staging, commits or pushes. Generic Button policy and remaining migration/platform
acceptance stay open; Phase 15 is not complete.


### 2026-10-27 — hosted native icon defaults, contract review

Confirmed Android shared-button size/gap default forcing against independent MDC
1.14.0 controls: text component native 20/8 vs Dart 24 and scale-dependent 8→4;
icon profiles presently match 24/0, without authorizing framework tokens. Two
small native probe tests pass; compiled probe removed and source retained.
[Evidence](stage_3_appbar_evidence/expressive_foundation_2026-10-26/button-native-icon-metrics.md).
Owner subsequently approved ADR-0037's separate icon-metrics capability 1 / v14
amendment on 27 October. Implemented optional size/gap and icon-local scaling
through existing shared configuration, measurement/cache/transport and native
factory/update paths. Native defaults resolve before glyph construction; explicit
size and clearing use the same retained button/background. Content ABI/mapping,
iOS, standalone Icon and scrolling remain unchanged.

Fresh final validation: widgets 1,029, layout 301, FFI 123, natively 111, tool 34 and
Android host 257 pass. Analysis has no errors/warnings (six existing alias infos).
Thirty independent native metric/fitting comparisons cover five profiles × two
themes × scales 1/1.5/2; retained repeated override/clear tests cover 75 activations.
A fresh generated Android project passes the combined v14/v13 real-input fixture:
standalone/leading/actions, light → dark → light, native/30/36/clear, pressed and
disabled, retained controls/backgrounds, 117 current callback increments (1 test,
21.290 s). Compact captures inspected; detailed report distinguishes historical
v13 evidence, fresh results and unverified older Android/iOS/accessibility cases.

Owner example/Xcode hashes preserved, index empty, no physical operations/staging/
commits/pushes. Generic Button policy and broader platform acceptance stay open;
this does not complete the migration or Phase 15.


### 2026-10-27 — joint AppBar audit and native-alternative policy

Base `0566e9c`. [Joint capability matrix and sources](../reports/joint_appbar_capability_audit_2026-10-27.md)
separate existing native defaults from missing subtitle/alignment/search content.
Fresh focused checks: Android one Robolectric test / 12 matched lift-state samples;
iOS one route content-scroll/default-appearance comparison on each of 26.4 and
27.0 / two presentation observations each. No fresh rendered scroll-under or
search/subtitle acceptance is claimed. [Probe sources and excerpts](stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/README.md)
are retained; disposable test changes restored. No production correction to current
scroll-under/edge wiring is justified by these results. Corrected the stale
supported-surface claim that all Android lift-on-scroll association is deferred.

Owner approved a framework-wide native-alternative-before-rejection policy:
COMPATIBILITY is authoritative; PLATFORM_CAPABILITIES admission and AGENTS refer
there; accepted ADR-0006 amendment records the decision. Absence of a new API alone
cannot justify rejection. Applied to both stacks in this audit. UIKit legacy
native titleView/prompt candidates require semantic/ownership/accessibility
assessment; an iOS-26-only subtitle exception is not presumed. No iOS 16–25 runtime
is installed, so legacy fallback validation remains open rather than impossible.
Android Toolbar/CTL public subtitles already provide native mappings.

ADR-0042 subtitle/alignment/measurement amendment and separate ADR-0044 adaptive
search are **Proposed**. Neither public API/wire extension nor a new title-view or
search lifecycle mapping is implemented or approved. Existing accepted decisions,
owner example/Xcode changes and native scrolling remain intact. Full AppBar and
Phase 15 acceptance remain open. No physical operations, staging, commit or push.


Same-day policy reconciliation: re-read the updated AGENTS Public API policy.
Explicit documented/tested no-ops are valid compatibility behavior alongside native
fallbacks. Reconciled COMPATIBILITY, PLATFORM_CAPABILITIES and ADR-0006 accordingly;
ADR-0042/0044 and the audit now distinguish optional alignment/placement no-ops from
silently dropping subtitle/search content. Older-host transport safety remains
separate from OS API availability. No automatic runtime exception is proposed,
and no new fallback/no-op is claimed tested or admitted. Existing completed probes
were reused; new public/ABI proposals remain Proposed pending owner review.

Fresh documentation follow-up validation: all 34 root tool tests pass; diff checks
and linked-evidence paths pass. Probe restoration and owner example/Xcode hashes
were rechecked; index empty, no XCTestDevices directory. No native suites rerun for
these documentation-only changes; native probe results above retain their limits.

### 2026-10-27 — joint AppBar six-area continuation, rendered/input evidence

[One progress matrix](../reports/joint_appbar_capability_audit_2026-10-27.md#single-progress-matrix--all-six-agreed-areas)
now tracks subtitle, alignment, wrapping, adaptive search, native scroll-under and
existing actions separately across support/proposal/implementation/validation/open
decisions. Whole-scope acceptance remains open.

Fresh existing-behavior evidence: one real-input test per iOS runtime (27.0
31.589 s; 26.4 26.905 s), actual Counter medium bar and independent UIKit reference,
edge → compact → return, Save input; one API-37 Fold native input/rendering test
(28.818 s), standard/static medium/static large/collapsing medium/collapsing large,
15 zero-difference settled bar pairs and ten Save activations. Fixed surfaces are
not claimed linked lift-on-scroll. Android return is programmatic. iOS captures
are dark/qualitative; fresh standard/light/theme-transition and animation-frame
coverage is not claimed. [Sources, excerpts, compact inspected captures and limits](stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/README.md#rendered-and-real-input-follow-up--same-day-full-scope-continuation).

ADR-0042 now makes the Proposed subtitle mapping concrete: native prompt on older
iOS retains text with different placement and optional-style no-op, pending owner
review and unavailable legacy-runtime validation. Preferred iOS attributed content
must update/clear both compact and large attributed subtitles. Android alignment
and independent capability/v15 remain unapproved. Resolved wrapping assessment:
selected native defaults remain; no exact-line-count/forced-newline API proposed
in this slice, given restricted MDC runtime setters and UIKit managed-title limits.
This is a concrete scope recommendation, not a platform-wide impossibility claim.

Separate Proposed ADR-0044 now specifies query/controller events, native focus/IME,
submission/dismissal/back, removal/teardown/accessibility and the Android modal
containment decision. No new navigation lifecycle or search wire implemented.
Existing accepted native hosting, prominence/grouping/overflow and navigation
remain unchanged. Framework-wide compatibility policy is accepted; it does not
approve these APIs or v15. Disposable probes restored; no production changes,
physical operations, staging, commit or push. Phase 15 remains open.


### Checkpoint — approved subtitle/alignment first slice, 27 October 2026

Owner approved the scoped ADR-0042 public/content projection and intrinsic v15
extension, including iOS 16–25 whole-subtitle no-op. Replaced the proposed prompt
mapping. Implemented shared plain-Text subtitle, optional partial metric intent,
Android compact/expanded alignment and clear-to-native defaults. Fixed nested v15
format to v14 kind-1 records; independent typography/icon capabilities are required
only when hosted buttons exist. No heuristic version inference or button upgrade.

Fresh validation and limits are recorded in
[subtitle-alignment evidence](stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/subtitle-alignment.md).
The [single six-area matrix](../reports/joint_appbar_capability_audit_2026-10-27.md)
keeps search Proposed and distinguishes first-slice implementation from remaining
large-text/accessibility/generated-project/older-runtime coverage. Existing native
scrolling, actions, grouping, prominence and overflow owners are reused. This
checkpoint does not complete the overall AppBar task or Phase 15.


### Checkpoint — Android retained subtitle theme/style correction, 27 October 2026

The retained Toolbar subtitle now refreshes its current native text appearance and
ColorStateList through the existing theme path. Expanded same-text span updates
and clearing use CTL's public setter to invalidate its character-only cache. No
new capability, ABI, scheduler or ownership change. Two independently expected
regressions fail before correction. Final focused native suite: 13 passed; actual
Dart → capability negotiation → v15 intrinsic → mounted Android application tests:
two passed (41.583 s), API-37 Fold/debug. Same-mounted static/collapsing theme
cycles, style/clear/removal, alignment, RTL and current callbacks are covered.
[Follow-up evidence and limitations](stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/subtitle-theme-followup.md).
No full accessibility/older-runtime/Phase 15 completion claim.


### Checkpoint — native-default decision and combined subtitle review, 27 October 2026

Owner accepts the exact documented iOS 26.4 transition-legibility limitation and
requires native defaults, with no hard-edge workaround. ADR-0042 and current
acceptance summaries now distinguish that decision from a correction: no native
default-preserving remedy was established; the independent UIKit reproduction also
fails without subtitles under the tested backdrop. Matched 27.0 frames remained
readable. No new production workaround or navigation mechanism is retained.

[Combined subtitle/alignment commit review](stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/subtitle-alignment-commit-review.md)
covers projection/capabilities, v15 framing and cache semantics, Android retained
subtitle theme/style corrections, tests, required untracked files and exclusions.
Prior passing implementation/input evidence is reused; this continuation changes
documentation only. A commit is not a claim of full transition, legacy-runtime,
generated-project, accessibility or search acceptance. The six-area task and
Phase 15 remain open. Nothing staged, committed or pushed.


### Checkpoint — implementation-ready adaptive-search proposal, 27 October 2026

[Proposed ADR-0044](../adr/0044-adaptive-native-appbar-search.md) now specifies required
application results inside native search content, retained results State/root and
local environment, exact controller/activity/editor-only styling semantics,
platform/runtime mapping and an independently negotiated, unallocated wire and
intrinsic-record extension. No new production architecture or ABI was implemented.

[Focused native evidence](stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/README.md):
five passing disposable probe executions across iPhone 26.4/27.0, iPad 27.0 and
API-37 Fold; actual results/query input, native back, root/publication preservation,
UIKit active removal/sheet close and interrupted activity signals. Actual system
predictive back, screen-reader focus restoration, Android page/sheet teardown,
legacy execution and full Dart results/static/collapsing integration are not
claimed. The iPad fixture overlap is retained as a limit, not visual acceptance.

The single six-area matrix remains authoritative for overall progress. Owner
review is required for the public composition, results-local environment and
independent capability/wire boundary. Accepted subtitle/alignment and unfixed
26.4 native legibility limitation remain intact; no hard-edge workaround. Control
fixtures restored byte-for-byte and protected example/project hashes unchanged.
No physical device, staging, commit or push. Phase 15 remains open.


### Checkpoint — proposed Android search theme identity exception, 28 October 2026

ADR-0044's original scoped search decisions are accepted and implementation is in
progress. The owner authorized **preparation only** of the
[construction-theme amendment](../adr/0044-adaptive-native-appbar-search.md#accepted-amendment--android-construction-theme-refresh-28-october-2026).
It proposes search-native component replacement while retaining Dart controller,
results State/root and registry IDs. Native-editor identity, IME-session restart
and settling theme-interrupted motion are explicit review points. No replacement
exception, new ABI or scheduling mechanism is implemented by this amendment.

[Comparison and current blockers](stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/android-theme-amendment.md):
one independent MDC 1.14.0/Robolectric SDK34 characterization confirms retained
light surfaces differ from fresh dark controls despite public update attempts.
Separately, actual asynchronous Dart results replacement on API37 fails the
existing coupled-removal publication guard. That integration issue is unresolved;
do not infer acceptance from the 224 affected Dart checks or two focused native
iOS tests per runtime (26.4/27.0). These validation results are reused, not rerun
for the documentation amendment. The six-area matrix is updated, Phase 15 and
visual acceptance stay open, and protected example/project hashes are unchanged.
No physical device, staging, commit or push.


### Checkpoint — Android search theme correction and draft-only results admission, 28 October 2026

Supersedes the previous preparation-only theme checkpoint: the owner approved the
ADR-0044 construction-theme exception, including composition restart and settling
interrupted native motion. The existing native owner now rebuilds only its
SearchBar/SearchView/editor on effective construction-resource changes. Actual
text/selection and the same results-root/toolbar survive; ordinary updates retain
native identity. Old application listeners are retired while MDC may finish the
detached pair's animation. Nulling that pair's SearchBar association caused a
native closing-animation crash; retaining the internal pair fixes that tested case.
No new scheduler, observer, queue or ABI is introduced by the theme correction.

[Fresh evidence and exact limitations](stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/android-theme-amendment.md):
5 Android unit tests and 1 mounted API37 emulator test pass. The mounted test covers
dark/light for closed, editing, keyboard-dismissed, opening and closing, with
actual editor InputConnection text/selection/composition checks. It is native-owner
integration, not complete Dart results publication or real IME/TalkBack/predictive
back acceptance. Inspected editor crops are retained; native-only results styling
and closed-page arrangement have explicit fixture limits. No complete visual
acceptance claim.

Real application bootstrap reproduces the same publication rejection for Android
and iOS search contexts **and ordinary non-search content**: loading removal changes
children inside a retained scroll descendant. The full bootstrap test file has
**83 passes and 3 new failing reproductions**; targeted analysis has no issues.
The existing direct-boundary lazy suffix exception does not admit this structure.
At the owner's instruction, [ADR-0026 contains a Proposed nested-entry amendment](../adr/0026-coherent-native-replacement-publication.md#proposed-amendment--nested-ordinary-entries-during-coupled-removal-2026-10-28),
including scope, atomic hold/publication, unchanged-framing proposal and required
host validation. **Draft only: guard and native validators remain unchanged pending
approval.** Async results are not fixed or accepted.

Historical 224 affected Dart checks and iOS native search 2 per runtime are reused,
not rerun or generalized to these failing cases. All six AppBar areas remain in
the progress matrix. Protected example/project hashes match baseline. No physical
device, staging, commit or push. Complete search acceptance and Phase 15 stay open.

### Approved nested-entry publication implementation — 2026-10-28

ADR-0026's restricted fresh nested ordinary-entry admission is implemented using the existing Dart scoped projection and both native validators. The three full-bootstrap reproductions pass; exact-PUBLISHED baseline promotion and prior projection preservation remain enforced. Fresh validation: bootstrap 88/88, focused widget admission 25/25, Android host 111/111, iOS nested regression 1/1 on each of 26.4 and 27.0. Pre-extension Android/iOS validators reject the newly admitted batch before effects, satisfying the conditional unchanged-ABI-7 decision for those tested implementations.

Real initial results, result input and close/reopen reached on all three runtimes. A later 6→1 results update removes retained rows together with loading and is still rejected, as restriction 1 requires. Two bootstrap negatives protect this boundary; no broader admission was implemented. All three complete async application checks therefore **fail**, and empty/subsequent-removal/teardown acceptance remains incomplete. Theme correction's native-owner checks do not establish real IME/predictive-back/accessibility or matched transition acceptance. [Excerpts, sources, visuals and exact remaining decision](stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/nested-publication-followup.md). Phase 15 remains open.

**Retained-exit follow-up — 2026-10-28:** owner authorized a draft only; the [bounded ADR-0026 proposal](../adr/0026-coherent-native-replacement-publication.md#proposed-amendment--ordinary-retained-exits-under-retained-scroll-descendants-2026-10-28) is Proposed, with the production guard and two negative regressions unchanged. Complete asynchronous-results acceptance remains blocked; no exit, framing or lifecycle extension has been implemented.


### Executed retained-exit / originating-page comparison checkpoint — 2026-10-28

Supersedes the draft-only retained-exit checkpoint above. The owner approved the
restricted ordinary exits and separately ABI8 OPEN additional-exit manifest.
Existing scoped projection/differ and native hold/validators now publish loading
removal, eligible obsolete rows, fresh entries and coupled geometry atomically,
retiring removed controls before handoff and preserving survivors. Exact PUBLISHED
promotion, active-interaction rejection and all unrelated guards remain.

Fresh wire15, selected full-bootstrap6, final Android manifest1, iOS nested/exit2
per runtime pass; preceding ABI7 decoders reject ABI8 before effects. Real async
results acceptance passes on API37, iOS26.4 and27.0, including subsequent fewer,
empty/restored and actual callbacks. [Detailed evidence and limits](stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/retained-exit-publication-followup.md).
Historical full-suite/theme results are identified as reused, not rerun.

[Originating AppBar/ListView comparison](stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/originating-page-search-geometry.md):
four clean UIKit/Natively tests on26.4/27.0 plus recorded transition inspection.
The common top-bar/inset/offset changes restore after dismissal; no extra geometry
fix retained. Existing keyboard-resize differences and unverified configurations
are explicit. No compensating offset, frozen transition or scrolling change.

Complete search, native-motion, actual IME/accessibility/predictive-back and
older-runtime gates remain open. All six AppBar areas remain in the audit matrix.
Example hash unchanged; Xcode changed externally during this task and its latest
contents were preserved without restoring an old hash. Disposable probes restored
and compact sources retained. No physical-device operations, staging, commit or
push; Phase15 remains open.


### Adaptive search remaining-acceptance checkpoint — 2026-10-28

ABI-8 OPEN snapshots caller-owned exit roots; 45 affected wire/engine tests pass
without a publication expansion. Fresh real Android IME/candidate and back
cancellation checks pass in the native-owner fixture. Actual software-keyboard
comparisons ran on iOS 26.4/27.0; the underlying Scaffold resize follows its
existing keyboard policy and differs from UIKit's table-inset model. No geometry
workaround was added. Actual iPad asynchronous application results pass.
TalkBack swipe traversal failed; VoiceOver/focus restoration, older-runtime
execution and complete matched-motion acceptance remain open. Normal unsigned
profile Counter compile and generated permanent Swift inclusion pass.
See [full status matrix, sources, visuals and exact limitations](stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/remaining-acceptance-followup.md).
Search and Phase 15 are not complete. No physical-device operations, staging,
commits or pushes. The externally edited owner example was not restored.


### Explicit search-placement implementation checkpoint — 2026-10-30

The owner-approved automatic/appBar option, independent capability 1 and scoped
NATM/NATR v17 AppBar fitting extension are implemented using existing search,
assembly, measurement/cache and transport owners. Automatic remains the default.
Android uses MDC 1.14.0's Expressive AppBarWithSearch overlay and direct Toolbar
entry; UIKit adapts its integrated preference. Narrow compact headings have no
persistent visibility guarantee; only Android integrated medium/large subtitle-only
bars are excluded. ABI 8, publication, navigation and results lifetime rules are
unchanged.

Fresh retained-theme evidence exposed and fixed the enclosing Android surface's
stale background. The static acceptance fixture's inset error was corrected using
Scaffold's existing static slot, with no production geometry change. Focused unit,
codec, measurement and native checks pass. Full-Dart input passes on Android API37,
iOS26.4/27.0 and iPad27.0; mounted light/dark updates, active placement/style
clearing, default disposal/retention, RTL/text scaling, static fitting and crowded
overflow have bounded fresh evidence. Exact tests, sources, visuals and limits are
in the [implementation matrix](stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/appbar-placement-2026-10-30/implementation/README.md).

Earlier native/lifecycle/accessibility evidence is reused where unchanged. Older
runtime execution is owner-deferred; Live Dev excluded; the accepted iOS26.4
native transition-legibility limitation remains unfixed. No physical-device
operations, staging, commits or pushes. Broader search and Phase15 remain open.
