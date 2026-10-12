# Stage 2 — TextButton Widget-child ownership pre-implementation

**Status: BLOCKED — documentation-only architectural investigation, 2026-10-11.**

Branch: `phase/15-theme-adaptive-design`. Entry HEAD:
`45fa4eacf67573f661aa5d9ef2ece5edefb2ffae`; index empty.
The completed generic Button correction is checkpointed in
`29e409e1b615861bd1338130a4b3e582db353611` (implementation/tests) and
`45fa4eacf67573f661aa5d9ef2ece5edefb2ffae` (documentation/evidence).
Those commits, accepted evidence and concurrent work are preserved.

## 1. Executive finding and authority

Prefer **B: lifecycle-preserving configuration projection**, limited to a direct
plain `Text` child. Mount the real Text Element; project its resolved configuration
into one native button. UIKit/Android position the button's internal title.
Dart positions only the outer button. This is a candidate requiring approval,
not an existing capability or a complete implementation-ready mapping.

Two essential operations are missing:

1. **Widgets adapter:** `Text` cannot currently mount as a configuration-only
   Element. It inherits `NativeControl.createElement`, whose mount registers a
   physical label and attaches a LayoutNode. There is no admitted alternate Text
   role or child-to-button configuration publication operation.
2. **Measurement adapter/transport:** production measurement can measure text,
   but cannot request fitting of a configured native button. Ordinary loose
   constraints require the native button's typography, padding and minimums.
   A synchronous typed fitting request and its complete cache/wire identity are
   absent. Using guessed padding or measuring the already committed button would
   violate the intended contract.

Native factories, title styling, retained appearance and cleanup also need a
specified admission. Native API availability does not prove those mappings.
No ADR is drafted while these source-level gaps remain. Approval of a direction
would authorise resolving the narrow ADR/measurement contract, not production.

Authority: [AGENTS](../../AGENTS.md), [node model](../NODE_MODEL.md),
[reconciliation](../RECONCILIATION.md), [layout](../LAYOUT.md),
[native hosts](../NATIVE_HOSTS.md), [runtime lifecycle](../RUNTIME_LIFECYCLE.md),
[API fidelity](../API_FIDELITY.md), [implementation gate](../PRE_IMPLEMENTATION_GATE.md)
and [definition of done](../DEFINITION_OF_DONE.md). Relevant accepted decisions:
[0001](../adr/0001-layout-in-dart-no-yoga.md),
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

**Evidence labels:** Repository = inspected current source; Platform = official
public documentation/pinned open source; Previous evidence = retained task
evidence; Candidate = inference needing approval and tests. No new native probe
or acceptance programme was run. This investigation changes no accepted contract.

## 2. Verified existing owners and first blocker

**Repository:** The current pipeline is:

| Boundary | Exact owner/path | Current operation |
|---|---|---|
| Widget → Element | [widget.dart](../../packages/natively_framework/lib/src/widget.dart), [element.dart](../../packages/natively_framework/lib/src/element.dart): `Widget.canUpdate`, `Element.inflateWidget`, `updateChild`, `updateChildren` | Runtime type/key decide compatibility. Identical const Widgets can retain the Element without an update; compatible updates replace its widget first. |
| State/dependencies | [stateful_lifecycle.dart](../../packages/natively_framework/lib/src/stateful_lifecycle.dart): `StatefulElement`; [inherited_widget.dart](../../packages/natively_framework/lib/src/inherited_widget.dart), [inherited_model.dart](../../packages/natively_framework/lib/src/inherited_model.dart) | State sees current widget before lifecycle/build. Dependencies belong to mounted Elements; aspect subscriptions invalidate consumers independently of Widget identity. |
| Native registration/layout | [native_control.dart](../../packages/natively_widgets/lib/src/native_control.dart): `NativeControl.createElement`, `NativeControlElement.mount/update/unmount`; [layout_element.dart](../../packages/natively_widgets/lib/src/layout_element.dart) | Mount creates LayoutNode, allocates native ID, inserts into root `_controls`, attaches layout, then mounts any logical child. Default leaf requires finite tight width/height; child composition defaults to a proxy. |
| Text | [text.dart](../../packages/natively_widgets/lib/src/text.dart): `Text.computeProperties`, `createLayoutNode`, `updateLayoutNode`; [text_style.dart](../../packages/natively_widgets/lib/src/text_style.dart) | Text is a NativeControl of type UILabel; hosts create UILabel/TextView. Text metrics use native text measurement, distinct from render-only colour. |
| Layout/measurement | [intrinsic_measurement.dart](../../packages/natively_layout/lib/src/intrinsic_measurement.dart), [measurement_cache.dart](../../packages/natively_layout/lib/src/measurement_cache.dart), [layout_owner.dart](../../packages/natively_layout/lib/src/layout_owner.dart) | Synchronous cache-first leaf queries; constraints/sizes/positions remain Dart-owned. LayoutOwner flushes queued boundaries with bounded work and failure retention. |
| Element/Layout → NativeNode | `NativeControlRootElement._node`, `_elementFrame`, `materialise`, `materialiseIncremental` in native_control.dart; [node.dart](../../packages/natively_native_model/lib/src/node.dart) | Every registered physical control needs resolved Dart geometry, properties, native parent and child edges. Full materialisation visits `_controls`; incremental materialisation resolves affected registered IDs. |
| Diff/transaction | [diff.dart](../../packages/natively_engine/lib/src/diff.dart): `NativeDiffer.diff`; [materializer.dart](../../packages/natively_engine/lib/src/materializer.dart); [engine.dart](../../packages/natively_engine/lib/src/engine.dart): `NativelyEngine.flush` | Rebuild → Layout → Materialise → Commit. Engine rejects pending build/layout at publication, submits one batch, and advances committed snapshot only on success. |
| Native host | [iOS host](../../native/ios/Sources/NativelyIos/NativelyIosHost.swift): `applyMutations`, `createPlatformView`, `validatePropertyType`, `applyProperty`; [Android host](../../native/android/src/main/kotlin/com/natively/android/NativelyAndroidHost.kt): corresponding functions, `isContainerType` | Phase A validates the complete batch against shadow state; Phase B creates/attaches/configures views. Ordinary SET_FRAME applies the Dart rectangle. |
| Events/removal | `NativeControlRootElement.dispatchEvent`, `unregisterControl`; host `registerEvent`/`unregisterEvent` and `cleanupNodeResources` | Existing onPressed uses current callback and route activity. Deactivation unregisters dependencies; teardown removes listeners/registry entries through canonical removal. Native retirement leases can retain a branch until native release. |

**First source-level blocker:** `Text.createElement()` currently dispatches to
`NativeControl.createElement()` and returns `NativeControlElement`. Its mount
unconditionally creates/registers the physical Text node before materialisation.
There is no point at which an admitted button can select title-only participation.
Skipping a frame later does not undo that registration or layout attachment.
Setting `isNativeContainer=false` alone does not remove a registered control.

The current [Button](../../packages/natively_widgets/lib/src/button.dart) has
`label`, not `child`; a hypothetical NativeControl with a child does not fix this.
It would produce a separate label, and `_elementFrame` would require a Dart-owned
label rectangle. Android's Phase A rejects inserting children into a button:
`isContainerType` excludes buttons; Phase B attachment requires a ViewGroup.
UIKit `addSubview` is not a contract for arranging Natively's label as a
configuration title. This boundary precedes any proposed general adapter.

**Previous evidence:** [Button completion](stage_2_button_label_disabled_evidence/README.md)
proves current label/disabled/callback/identity behaviour, not Widget-child
projection or intrinsic button fitting. [15A](phase_15a_theme_foundation_preimplementation.md),
[15B](phase_15b_scaffold_preimplementation.md), [15C](phase_15c_floating_action_preimplementation.md),
[15D](phase_15d_body_extension_preimplementation.md) and
[15E](phase_15e_bottom_body_extension_preimplementation.md) remain completed for
their respective approved experimental slices. No completed programme is repeated.

## 3. Verified platform content and fitting contracts

### UIKit

**Platform:** [UIButton.Configuration](https://developer.apple.com/documentation/uikit/uibutton/configuration-swift.struct)
(iOS 15+) provides native title/image appearance and arrangement. The proposed
mapping is a system UIButton with a plain configuration. Its
[title](https://developer.apple.com/documentation/uikit/uibutton/configuration-swift.struct/title)
and [attributedTitle](https://developer.apple.com/documentation/uikit/uibutton/configuration-swift.struct/attributedtitle)
are configuration values, not independently hosted Natively views. An attributed
title can supply fonts; configuration foreground/state handling must retain
native disabled/pressed appearance. Do not modify `titleLabel` frames, private
subviews or native title/image constraints.

[Automatic configuration updates](https://developer.apple.com/documentation/uikit/uibutton/automaticallyupdatesconfiguration)
and [configurationUpdateHandler](https://developer.apple.com/documentation/uikit/uibutton/configurationupdatehandler-swift.property)
support native state changes on the retained button. A handler is native-local;
it must not call Dart or produce framework transactions for press/focus feedback.
UIKit's [isEnabled](https://developer.apple.com/documentation/uikit/uicontrol/isenabled)
owns touch suppression. Native button accessibility/focus eligibility remains
UIKit-owned; no separate label accessibility element or Dart focus simulator.

[Intrinsic content size](https://developer.apple.com/documentation/uikit/uiview/intrinsiccontentsize)
and [sizeThatFits](https://developer.apple.com/documentation/uikit/uiview/sizethatfits(_:))
are native sizing inputs. `sizeThatFits` queries without resizing; UIView's base
implementation alone does not prove UIButton fitting under every constraint.
A future query must configure a detached genuine UIButton identically to the
committed one and validate finite results. It cannot mutate a live registry view.
Dart still constrains its outer size and places it.

[Dynamic Type font scaling](https://developer.apple.com/documentation/uikit/uifontmetrics)
and [adjustsFontForContentSizeCategory](https://developer.apple.com/documentation/uikit/uicontentsizecategoryadjusting/adjustsfontforcontentsizecategory)
cannot independently rescale a font already scaled using Natively MediaQuery.
One effective font/scale must feed measurement and native configuration. Arbitrary
Natively Text fonts are not automatically full preferred-text-style semantics.
The native package declares iOS 16; Counter still has iOS 15 deployment metadata
([existing discrepancy](stage_2_screen_composition_architecture_review.md#3-verified-uikit-contracts)).
No floor increase or iOS 26-only implementation is proposed.

**Repository:** Existing iOS `createPlatformView("UIButton")` constructs a system
UIButton without Configuration. `title` uses `setTitle`; font/text property
validation is for labels/editors, not button content. These do not establish the
new configured-button mapping. Cleanup must also clear any new configuration
handler/content state when deleting/resetting the control.

### Android

**Repository:** [Counter dependencies](../../examples/counter/android/app/build.gradle.kts)
already include Material Components **1.13.0**. SDK values delegate to the installed
Flutter runtime's FlutterExtension: min 24, compile/target 36. Counter's
[day](../../examples/counter/android/app/src/main/res/values/styles.xml) and
[night](../../examples/counter/android/app/src/main/res/values-night/styles.xml)
themes are framework Theme.Light/Black.NoTitleBar, not compatible Material themes.
Current host Button is `android.widget.Button` with padding zeroed.

**Platform:** Pinned [MaterialButton 1.13.0 source](https://github.com/material-components/material-components-android/blob/1.13.0/lib/java/com/google/android/material/button/MaterialButton.java)
extends AppCompatButton, not ViewGroup. Text/icons and their internal placement
belong to that control. It reports native button/checkable accessibility according
to its configuration. Leave the first slice non-checkable. Its native background,
state lists and ripple must remain intact; the
[public reference](https://developer.android.com/reference/com/google/android/material/button/MaterialButton)
does not guarantee correctness if its managed background is replaced. Newer
reference members are not evidence that 1.13.0 provides them.

Pinned [TextButton resources](https://github.com/material-components/material-components-android/blob/1.13.0/lib/java/com/google/android/material/button/res/values/styles.xml)
provide `Widget.Material3.Button.TextButton`, text appearance, native padding,
insets, state colours and ripple. This uses the installed Material component,
not a Dart Material renderer or Material Expressive implementation.
[ThemeEnforcement](https://github.com/material-components/material-components-android/blob/1.13.0/lib/java/com/google/android/material/internal/ThemeEnforcement.java)
requires compatible theme attributes. A button-local
[ContextThemeWrapper](https://developer.android.com/reference/android/view/ContextThemeWrapper)
with a complete compatible theme and the TextButton style is the candidate;
an overlay alone cannot be assumed to repair Counter's Activity theme.

Android [View measurement](https://developer.android.com/reference/android/view/View)
and [MeasureSpec](https://developer.android.com/reference/android/view/View.MeasureSpec)
can fit a detached configured MaterialButton using current constraints. Its text
appearance/minimums/padding participate; ordinary TextView glyph measurement is
insufficient. [TextView text-size units](https://developer.android.com/reference/android/widget/TextView#setTextSize(int,float))
require one scale conversion: Natively's resolved logical font size maps to px
using density, without applying system sp scaling again.

**Previous evidence / Candidate:** The retained [variant review](stage_2_button_variants_appbar_dependency_review.md#5-verified-android-capabilities)
establishes that changing ContextThemeWrapper's theme does not restyle an existing
control. Retained MaterialButton appearance needs explicit public state-list,
text-appearance/tint configuration, including native disabled/focused/pressed
colours. Merely rebuilding its Context or replacing a background is insufficient.
No new probe claims this entire factory/update/fitting path already passes.

## 4. Options and ownership assessment

| Option | Reused owners; missing mapping and source impact | Verdict / testable failure |
|---|---|---|
| A — ordinary retained label inside button | Normal NativeControlElement, LayoutNode, NativeNode, differ. Would need a supported content-container/attachment/frame contract and likely model/ABI semantics for a native-owned child rectangle. | Reject for this slice: MaterialButton is not a ViewGroup; UIKit configuration does not arrange an arbitrary UILabel. Wrappers/overlays would change input/accessibility/content ownership. Test insertion and duplicate-label semantics; no legitimate common attachment operation exists here. |
| B — mounted Text supplies native title | Existing Element/dependencies, button leaf layout/native registry, differ/property/events/commit. Needs an explicit configuration-only Text role, publication hook, native configured-button factory and typed button fitting. | Preferred direction, BLOCKED pending those contracts. Flutter-like child lifecycle can be retained; no child native rectangle exists. Tests must prove real mounting, dependency updates, one physical label owner, fitting and failure behaviour. Mutation v5 can encode the physical result; current measurement ABI cannot express fitting. |
| C — Dart label over native press surface | Stack/layout and physical Text reuse existing frame mutations. Requires forwarding hit testing, focus/accessibility and state appearance between separate views. | Reject: default UIButton/MaterialButton internal title would be replaced or duplicated; a custom press surface would not meet genuine configured-button content semantics. Testing taps alone cannot prove native focus/disabled appearance/semantics. |
| D — existing label Button or tight-only variant | Current Button label/nullable callback, native leaf and v5 mutations. No mounted child source or intrinsic sizing. | Reject as a solution to this request. It is the accepted temporary generic Button, not a Widget-child TextButton. A tight-only API would avoid one fitting query but leave the lifecycle/native projection blocker and normal usage unmet. |

Ownership analysis:

- **Dart owns:** immutable Text/Button configuration, mounted Elements/State,
  inherited subscriptions, outer constraints/size/position and desired properties.
- **Natively owns:** explicit logical-to-physical projection, typed synchronous
  measurement transport/cache, diff/validation/one commit, IDs and event routing.
- **Native platform owns:** title/image arrangement within the button, font shaping,
  fitting inputs, appearance/state feedback, touch/focus/accessibility and animation.
- **Platform requirement:** configure real button content rather than attach an
  independently positioned label to a control that does not host it.
- **Why existing ownership is insufficient:** current Text couples its Element to
  a physical native label and Dart frame; current measurement describes glyphs only.

Existing abstractions inspected: Element/ComponentElement/StatefulElement,
InheritedElement/InheritedModel, NativeControl/NativeHostElement/root registry,
LayoutElement/LayoutOwner/intrinsic cache, NativeNode/NativeDiffer/materializer,
engine/dirty queue, host button/property/event/recycling owners and navigation leases.
Reason a new abstraction is necessary: only a **narrow button-content role and
typed fitting operation**, if approved, are missing. No second scheduler, renderer,
navigation owner, environment channel or universal native-content adapter is justified.

## 5. Candidate source-level mapping and identity rules

This section identifies where B could execute. It does **not** claim the missing
measurement/model admission is demonstrated or approved.

| Boundary | Candidate source change / required invariant |
|---|---|
| Text Widget/Element | In text.dart, separate Text's logical Element from its physical control adapter. Candidate: Text extends Widget and always creates a private Text Element; standalone role delegates to a private NativeControl leaf using current text property/measurement code. Direct TextButton-content role mounts without that leaf. Changing this supertype/createElement path requires compatibility review, not a casual factory override: current return type is NativeControlElement. |
| Role selection | In the widgets package only, a narrowly scoped internal TextButton content-owner contract connects the private button Element and direct Text Element. Select role at mount from the actual direct parent, then keep it fixed for the Element lifetime. Use an unexported internal library if cross-file access is needed; no public role parameter/general content adapter. Do not register then discard a label. |
| Child lifecycle | Private button Element uses ordinary `updateChild`/`visitChildren`; Text Element retains key/widget/dependencies, computes current admitted content during `performRebuild`, and publishes through its mounted parent owner. Standalone delegated leaf follows normal updateChild/unmount. No parent-only extraction of Text.data, fake Element or Widget-returning composition helpers. |
| Publication/invalidation | Add a narrow element-property hook around `NativeControlElement.properties`/`performRebuild` so the button's properties come from its mounted child's validated payload. Child publication synchronously marks this button's properties and, only for changed metrics/content, its layout node. It does not recursively rebuild/flush the parent. Existing update computes parent properties before updating child: the hook must handle initial empty staging and the child's final publication, rather than read a stale widget. |
| Layout | TextButton owns one native-control leaf LayoutNode attached normally through LayoutElement. The projected Text Element has no LayoutNode, no layout attachment and no child rectangle. That leaf needs the missing native fitting query through the existing injected intrinsic service. Dart constrains returned native size, rejects invalid/non-finite results, and assigns the outer frame. |
| Physical node/type | Materialise one button NativeNode with projected title/font/colour/direction/accessibility properties and existing onPressed event; no Text NativeNode/child edge. Candidate distinct internal NativeViewType `TextButton` selects the configured UIKit/Material factory without changing existing generic Button. This internal type and property whitelist are proposals. |
| Full/incremental diff | Root registry contains button, not projected Text. Its existing property/frame/event invalidation sets feed both materialisers. NativeDiffer needs no child-frame bypass or projection scheduler; both modes must yield equivalent snapshots/batches. |
| Hosts | Extend create/type/property/event validation explicitly for the proposed internal type. UIKit uses plain UIButton.Configuration title/attributed-font and native state resolution. Android uses locally themed MaterialButton TextButton resources and public text/state setters. Measurement and live configuration share the same native resolver/factory inputs. |
| Reuse/cleanup | Retain the native button on compatible updates. Initially exclude the new configured type from transaction-local physical recycling unless reset/reuse is separately proved. Both hosts currently bucket button subclasses as generic UIButton/Button; delete classification must exclude the new type too, or a configured control could contaminate a later generic Button. Use existing recycling owners/type bookkeeping, not a new lifetime system. Clear content handlers, listeners and resource state on delete/reset. |

**Logical tree:** application/State ancestors → TextButton Element → Text Element.
**Physical tree:** existing native parent → one configured UIButton/MaterialButton.
UIKit/Material may own internal title objects; they are not Natively registry nodes.
Only the button and ordinary physical ancestors receive SET_FRAME. There is no
discarded child SET_FRAME, native reparenting or duplicate logical native edge.

The Text Element has persistent logical identity; **it has no distinct native ID
in the projected role**. [NODE_MODEL](../NODE_MODEL.md#relationships-are-not-one-to-one)
already allows non-one-to-one mappings, but its native-leaf example and Text's
documented UILabel/TextView contract do not admit this exception. An owner-approved
Text-specific role clarification is required, together with reconciliation/API
documentation. Do not claim native Text-view continuity when moving between
standalone and projected roles. Ordinary local keys do not permit cross-parent
identity moves; no GlobalKey/reparenting semantics are introduced.

Text has no State; State in compatible ancestors remains under existing lifecycle
rules. Arbitrary StatefulWidget children are deferred. Converting the implementation
Element class during an already-running hot reload is not evidence of a compatible
migration: the eventual change needs an explicit restart/migration boundary and
post-admission reload/restart tests. Standalone Text behaviour/identity on ordinary
updates must remain unchanged after that migration.

## 6. Measurement and ABI proof boundary

**Repository:** [FfiMeasurementService](../../packages/natively/lib/src/ffi_measurement_service.dart)
rejects arbitrary `MeasurementRequest.properties`. It encodes content, fonts,
scale, width/height, lines and spans using
[measurement_encoder.dart](../../packages/natively_ffi/lib/src/wire/measurement_encoder.dart).
The actual [measurement protocol](../../packages/natively_ffi/lib/src/wire/measurement_protocol.dart)
is **NATM/NATR v2**, with v1 supported as legacy. The earlier variant review's v1
wording is historical; v2 adds attributed text, not button fitting. No control
kind, native style/resource configuration or configured-button fitting operation
exists. Production text height is unconstrained; cache identity deliberately
excludes maxHeight. That text cache key cannot be reused unchanged for two-axis
button fitting.

**Required missing operation:** synchronously fit a detached, identically configured
native TextButton under the current parent constraints before materialisation.
The request/cache must distinguish button kind, effective title/font/scale,
direction, native style/theme/resource inputs and relevant width/height bounds.
Include only state/appearance inputs proved to affect fitting; colour-only changes
must not evict metrics. Resolve native defaults deterministically for both query
and live button. Detached queries must not attach views, register callbacks, modify
live views, dispatch events or re-enter Dart, preserving ADR-0012's pure-query rule.

The existing service/cache/FFI measurement channel is the owner to extend. This
requires a separately approved **measurement ABI/request/cache extension**; exact
schema/version/function admission is still unresolved. Do not encode a button
request as a magic font family/string, repurpose spans or accept unwired properties.
Text measurement plus guessed native insets/minimums is not an alternative.
There is no extra asynchronous feedback/layout pass: the candidate uses one cache
miss query within the ordinary synchronous leaf layout.

**Mutation proof:** existing [ABI v5](../FFI_ABI.md) CREATE_NODE carries a type string;
SET_PROPERTY carries typed string/number/colour/attributed-text values and null
clears; SET_FRAME addresses a physical node; REGISTER/UNREGISTER_EVENT address
the button; ordinary INSERT/REMOVE_CHILD attach/detach that button to its native
container; DELETE_NODE deletes it. These operations can encode B's physical tree
without a child-content attachment opcode. A type/property admission and host
validation amendment is still required; unchanged byte sizes alone prove nothing.
No new mutation opcode, root NATE v3/192-byte or route NATE v2/176-byte change is
indicated. Measurement ABI approval is distinct from mutation ABI preservation.

## 7. Canonical transaction, updates and failures

**Candidate initial mount:**

1. **Rebuild:** prevalidate the direct plain Text subset; mount button and real
   Text Element through normal reconciliation. Text registers relevant inherited
   dependencies and publishes resolved content to the button owner. No label ID.
2. **Layout:** existing dirty drain finishes; the button leaf obtains native
   fitting for the final content/current constraints, then Dart resolves its outer
   rectangle. If mounted lazily during accepted layout work, use the existing
   bounded/scoped completion rules of ADR-0035, not a second global build phase.
3. **Materialise:** one button node contains current title/style/semantics, outer
   frame and onPressed only when enabled. Unrelated native/inherited nodes remain.
4. **Commit:** existing differ orders deletion/event removal, parent-before-child
   creation, frames/properties/event registration and attachment. Whole-batch
   validation precedes live application. Native title arrangement uses the current
   configuration within the outer frame. One canonical commit publishes the result.

| Update/removal | Required candidate behaviour |
|---|---|
| Text(currentLabel) changes | Compatible Text Element updates current widget; publish new title; invalidate button fitting and properties; existing ID/view survives. One final title/frame batch, no child CREATE/SET_FRAME. |
| Text.style changes | Size/family/weight/style change query identity and layout; colour-only updates button appearance without remeasurement. Removed overrides restore native/base defaults through explicit clear/reset semantics. No stale attributed font or colour remains. |
| Text scale/direction changes | Real Text Element's aspect subscription rebuilds even for const child; publish one effective scale/direction to fitting and appearance. Const identity cannot skip inherited updates. |
| Theme/appearance changes | Current Text does **not** read Theme/DefaultTextStyle; it reads MediaQuery scale and Directionality. Preserve that fact. Explicit Theme.textStyleOf callers rebuild normally. Any TextButton appearance subscription must be explicitly admitted and aspect-specific, with retained native state-list/configuration updates; no blanket Theme.of fan-out or silently added ambient Text styling. |
| Different child key | Old Text Element unregisters dependencies/unmounts; new Text Element mounts and supplies current configuration. Button key/type unchanged: native button survives. No orphan/old child sink survives; equal final content can produce no native mutation. |
| Disable/re-enable | onPressed null → native isEnabled=false and event removed; re-enable registers current event. Native owns pressed/focus feedback. Title geometry remains unless the native mapping proves a metric change. |
| Replace callback | Root dispatch reads latest button Element callback. Same event-name set needs no listener recreation; old closure cannot fire. |
| Remove child | Required non-null child offers no child=null operation. Actual child teardown occurs on replacement/button removal. Unsupported replacement must fail before native publication; repair/retry must not publish stale/partially resolved content. Empty Text is legitimate native title content. |
| Remove button | Post-order logical teardown removes child dependencies/sink and button registry/layout. Differ unregisters events, detaches and deletes button; host clears handlers/resources. No child view to delete. |
| Route coverage/retirement | Existing NavigationActivity blocks Dart actions; native coverage excludes input/focus/accessibility. Existing leases freeze/retain physical button until native release, then cleanup. Do not unmount or mutate retiring content through a separate role lifetime. |

**Repository / Required tests:** dirty queue transaction budgets, LayoutOwner's
non-reentrant flush and engine guards already reject recursive/unsettled work.
The candidate sink only marks work; it never flushes, posts another scheduler or
performs a native update. Coalesce repeated payloads and bound any scope work using
existing limits. Unrelated consumers keep their dependencies/IDs.

Child-resolution or fitting failure must throw before materialisation/commit,
retain dirty/layout work for repair and leave the committed snapshot/native views
unchanged. A commit rejection keeps the previous snapshot and pending-failed-commit
retry; deferred events are discarded. Engine snapshot retention alone is **not**
proof of rollback after an arbitrary Phase B native exception. In particular,
Material theme/resource construction may throw: validate predictable type, font,
theme/resource and fitting failures before live application and prove rejected
batches apply nothing. If that requires broader native rollback/lifecycle changes,
stop; they are not authorised here.

Hot reload after admission must reassemble this ordinary tree, refresh resolved
content and retain compatible State/button ID. Hot restart must use existing
session teardown/native reset before rebuilding, discard fitting cache/content
sinks and remove callbacks/handlers. `NativelyEngine.reset` alone is not native
teardown; use the [existing runtime lifecycle](../RUNTIME_LIFECYCLE.md).

## 8. Smallest proposed public subset and Flutter fidelity

**Proposal only; not implemented/exported:**

```dart
const TextButton({
  Key? key,
  required VoidCallback? onPressed,
  required Widget child,
});

TextButton(
  onPressed: save,
  child: const Text('Save'),
);
```

Constructor typing remains Widget, with an explicit runtime restriction to direct
plain Text for the first admission. Reject Text.rich and arbitrary composed child
types before publication, with a precise UnsupportedError; do not flatten them.
No string-only alternative, invisible helper Element or additional public style
record is proposed. Existing generic Button remains until separately approved
retirement/migration.

Flutter API verified: [pinned TextButton declaration](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/text_button.dart)
and the [complete existing family audit](stage_2_button_variants_appbar_dependency_review.md#3-complete-pinned-flutter-button-family-api-audit).
Flutter baseline: **3.47.2 / Dart 3.13.2**, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`. That audit remains the inventory;
its statements about Button's old non-null callback are superseded by the
[completed correction](stage_2_button_label_disabled_preimplementation.md).

| TextButton entry/property | Proposed decision |
|---|---|
| key, required nullable onPressed, required Widget child | Admit only after gates; normal identity, native enablement and mounted direct-Text content. Inherited upstream child property is Widget? even though constructor requires Widget; decide exact exposed field typing before API tests. |
| onLongPress; onHover; onFocusChange; focusNode; autofocus=false | Deferred native-button interaction/focus slice. Keep native default focus behaviour; no public FocusNode promise in this slice. |
| style / ButtonStyle; clipBehavior; statesController | Not admitted: no approved complete Flutter style/state/clipping mapping. Do not accept and ignore. |
| isSemanticButton (upstream default true) | Public override not admitted; candidate always native button semantics. False/null override semantics have no approved mapping here. |
| computed enabled | Native behaviour proposed as onPressed != null; whether to expose the inherited getter is an owner API decision. Flutter also enables for onLongPress, which this subset omits. |
| tooltip; deprecated base iconAlignment | Not admitted in this slice; they are inherited entries, not extra default-constructor parameters. |
| TextButton.icon and all other button-family constructors/methods/style factories | Deferred variants/resources where a concrete native path exists; complete Flutter ButtonStyle/state facade remains not admitted as classified in the reference audit. No new member from that inventory is silently promised. |

**Text content contract requiring approval:** support data and all current TextStyle
fields (colour, size, weight, slant, family), effective direction and semanticsLabel
only after measurement/live mapping and native state appearance are proved.
Recommend retaining current plain Text's resolved 14-point default metrics and
explicit MediaQuery scaling, rather than silently changing Text inheritance/defaults
inside a button. Native button shape, padding, minimums and feedback remain native.
Approve this deliberate typography policy; a native-preferred-font policy would
be a different Text-in-button contract and needs its own fitting identity.
Map semanticsLabel to the button's single accessibility label. TextAlign must be
mapped to public native title alignment on both hosts or rejected explicitly;
do not silently ignore it. Rich spans, icons and arbitrary widget subtrees remain
deferred. If explicit foreground colour cannot preserve agreed native state
appearance, keep that field blocked rather than claim a complete style mapping.

Intentional deviations: native UIKit/Material sizing, appearance, state feedback
and internal content geometry replace Flutter Material/Ink rendering and visual
minimum/hit-padding rules. There is no Flutter Material theme emulation,
WidgetState controller, General ButtonStyle, automatic DefaultTextStyle or full
preferred Dynamic Type promise. API spelling/nullable callbacks and actual child
Element lifecycle are the intended shared contracts. The narrow subset needs
explicit experimental support classification after conformance/native acceptance.

## 9. AppBar relationship and preserved boundaries

The [single AppBar record](stage_2_native_app_bar_api_preimplementation.md) remains
**BLOCKED**. B illustrates separating mounted declarative configuration from
native-internal geometry. It does not solve hosting retained action controls in
UIBarButtonItem/Toolbar, item attachment, inner-frame ownership or native navigation
chrome. AppBar has independently hosted controls/items; button title has no
separate Natively view. No universal owner, NativeAppBar, action record or extra
navigation system follows from this proposal.

Stage 2/Phase 15 remain incomplete. ADR-0036 stays **Proposed/BLOCKED** and is
untouched. Native animation remains ADR-0007-owned. Historical Android API 37 ANR
and sheet-dismissal overflow are outside scope. Keep accepted Scaffold slots,
body-extension arithmetic, focus/scroll limitations, root/route environment packets
and mutation ABI v5 unchanged. No Stage 3 or variant catalogue begins.

## 10. Finite future gates and implementation order

No new tests below have been run. Reuse accepted Button/Phase 15 evidence for
unchanged event/route/queue contracts; add only cases proving the new role, native
configured content and fitting.

| Gate | Exact existing evidence layer to extend | Required observable result / stopping condition |
|---|---|---|
| Public subset | [button_public_api_test.dart](../../packages/natively/test/button_public_api_test.dart), pinned Flutter oracle layer in [testing spec](../TESTING.md) | Constructor required/nullable typing, field/getter decision, explicit unsupported-child/field rejection. Flutter reference establishes actual mounting/enablement, not native pixel minima. Stop on an unclassified member. |
| Element/dependency lifecycle | [native_controls_test.dart](../../packages/natively_widgets/test/native_controls_test.dart), [directionality_test.dart](../../packages/natively_widgets/test/directionality_test.dart), [native_theme_test.dart](../../packages/natively_widgets/test/native_theme_test.dart), framework [stateful_lifecycle_test.dart](../../packages/natively_framework/test/stateful_lifecycle_test.dart) | Mount the actual Text Element; retain its key/identity and ancestor State; const child receives scale/direction; unrelated aspects untouched; key replacement/unmount removes old sink/dependencies. Preserve standalone Text. |
| Projection/diff | native_controls_test plus [diff_equivalence_test.dart](../../packages/natively_engine/test/diff_equivalence_test.dart) | One button node, no physical Text node/child frame; equivalent full/incremental output; content/colour/metrics/events update expected domains; compatible ID retained. Independent expected snapshots. |
| Synchronous fitting | [intrinsic_measurement_test.dart](../../packages/natively_layout/test/intrinsic_measurement_test.dart), [measurement_cache_test.dart](../../packages/natively_layout/test/measurement_cache_test.dart), [ffi_measurement_service_test.dart](../../packages/natively/test/ffi_measurement_service_test.dart), [measurement_wire_test.dart](../../packages/natively_ffi/test/measurement_wire_test.dart) | Independent native fitting fixtures for ordinary/larger title and finite constraints; complete cache identity, units/scaling once, no colour-only miss, no asynchronous/live measurement. Requires approved schema first. Stop on guessed native padding or unsupported constraint behaviour. |
| Ordering/failure/reload | [bootstrap_test.dart](../../packages/natively/test/bootstrap_test.dart), [engine_flush_test.dart](../../packages/natively_engine/test/engine_flush_test.dart), runtime lifecycle layer | Current resolved content before layout/materialisation; one commit; bounded/coalesced work; invalid child/fitting/batch causes no native apply/snapshot advance; repaired retry uses latest content; reload retains IDs/State and restart cleans everything. No new flush phase. |
| Native host contracts | [NativelyIosTests.swift](../../native/ios/Tests/NativelyIosTests/NativelyIosTests.swift), [NativelyAndroidHostTest.kt](../../examples/counter/android/app/src/test/kotlin/com/natively/android/NativelyAndroidHostTest.kt) | Whole-batch rejection before apply; type/resource/style/state/clear semantics; cleanup and no cross-family recycling. The non-UIKit Swift shim cannot prove UIButton.Configuration/fitting; require actual UIKit evidence below. |
| iOS genuine public flow | [RunnerTests.swift](../../examples/counter/ios/RunnerTests/RunnerTests.swift) mounted inspection plus [ControlTests.swift](../../tool/ios_navigation_control/ControlTests.swift) external genuine touch | One shared public Dart demo through real runtime on one healthy iPhone simulator: ordinary/larger text fitting, single native button accessibility, genuine enabled/disabled taps, latest callback, title/style/scale/appearance updates and retained button/parent/sibling; native focus behaviour where platform eligible; coverage/retirement/removal cleanup. Do not invoke callbacks directly. |
| Android genuine public flow | [CounterAcceptanceTest.kt](../../examples/counter/android/app/src/androidTest/kotlin/com/natively/android/CounterAcceptanceTest.kt) | Same demo on one healthy API 36 AVD, actual MaterialButton/local theme and measured native title/outer geometry; ordinary/larger text once, touch/state/accessibility/focus, retained identities, coverage and cleanup. No emulator/configuration cross-product or API 37 investigation. |
| Final gates | Architecture/hygiene/ABI/format/analysis/docs checks in [testing spec](../TESTING.md), [supported surface](../SUPPORTED_SURFACE.md), API fidelity | Affected checks pass; existing evidence remains valid; complete audit classifications repeated before experimental admission. Never count builds or native-only capability fixtures as public-runtime acceptance. |

Native flows must inspect actual class/configuration and one accessibility button
label, record native fitting versus Dart outer constraints, and use genuine input
at measured unobstructed bounds. Native title internals are observed, not assigned
frames. Native focus eligibility is platform-dependent; record what was exercised
and any limitation, without claiming FocusNode/autofocus acceptance. One flow per
platform may contain these checkpoints; no repetition of prior programmes.

Ordered work **after the necessary approvals**:

1. Resolve the direct-Text role/public subset and native typography/state policy.
   Establish the missing synchronous button request/cache/wire and host validation
   mapping; only then draft a narrow ADR for owner architectural/ABI approval.
2. Add finite independent lifecycle/projection/fitting/failure fixtures at the
   existing layers before production implementation.
3. Implement widgets-local role/publication and button outer leaf fitting through
   the existing service. Preserve standalone Text and dedicated widget composition.
4. Admit the internal configured-button type/properties, native factories/retained
   setters/cleanup and pure fitting in current hosts/transport; no new owner.
5. Verify deterministic/wire/host gates, then the one shared genuine runtime flow
   per platform. Complete API audit/support documentation only after actual passes.

## 11. Exact owner decisions and investigation verification

Approval is needed for:

1. **Projection architecture:** direct Text as a mounted configuration source with
   no distinct native Text ID/frame; Text-specific node-model/identity exception,
   Text Element/physical adapter split and its framework-upgrade restart boundary.
2. **Fitting architecture/ABI:** extending the existing synchronous intrinsic
   measurement owner/channel with a typed configured-button query and complete
   cache/schema, while preserving mutation v5 and NATE packets. This mapping must
   be established before an ADR or implementation is approved.
3. **Public experimental subset:** three constructor entries, direct plain Text
   restriction, exact child field/optional enabled getter decision, admitted Text
   styling/alignment/semantics and loud rejection of unsupported content. No
   automatic family-wide admission or generic Button retirement.
4. **Native appearance semantics:** proposed plain UIKit/Material TextButton
   configurations, local Material theme, current Text default metrics/one scale,
   retained state-aware colour/appearance and initial no-recycling policy. Any
   unproved retained style/fitting/failure path keeps admission BLOCKED.

The missing testable requirement is a real mounted direct Text updating a retained,
correctly fitted native button before the single commit, with no physical child
frame or duplicate label, on both platforms. Existing scheduler/layout/differ
owners suffice for ordering; no evidence justifies another pipeline. The two
missing widgets/measurement operations prevent READY FOR OWNER ARCHITECTURAL REVIEW.

Verification for this investigation: local documentation references/anchors,
whitespace, unchanged HEAD/index/status baseline and all 1,891 entry protected
file hashes. Only this new record is created; no production, tests, exports,
accepted evidence, ADR, dependency or ABI file is modified. Pending investigation
records and ignored navigation/signup work remain preserved. No staging/commit/push.

**Stop here. Await explicit approval before drafting an ADR or changing production.**
