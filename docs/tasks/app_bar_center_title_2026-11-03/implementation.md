# AppBar.centerTitle — implementation and bounded acceptance

3 November 2026. Owner approval covers the four decisions and the corresponding
accepted ADR-0042 amendment. This is the compact alignment slice, separate from
broader AppBar, menus and Phase 15 completion. No work was introduced in this
implementation solely in response to cross-chat messages, and no cross-chat
messages or coordination were sent.

Local commit preparation on 4 November is recorded separately in
[staged-snapshot validation](commit-validation.md). The native results below
remain the reviewed 3 November snapshot; later checks do not extend their scope.

## Public contract

```dart
AppBar(
  title: const Text('Messages'),
  subtitle: const Text('Work account'),
  titleSize: AppBarTitleSize.large,
  centerTitle: true,
  android: const AndroidAppBarStyle(
    expandedTitleAlignment: AndroidAppBarTitleAlignment.start,
  ),
)
```

This requests native centered **compact** Android labels and independent native
start-aligned expanded labels. On iOS it preserves UIKit placement. The property
and its limitations are documented beside `AppBar.centerTitle` in production
source and in `docs/SUPPORTED_SURFACE.md`; this report is not their only location.

| Input/update | Android compact title and native subtitle | Android expanded | iOS |
| --- | --- | --- | --- |
| null, Android compact override absent | Preserve selected native default | Independent native default or expanded override | Preserve UIKit placement |
| true, override absent | Request native center | Unchanged | Explicit documented no-op |
| false, override absent | Request native logical start, mirrored in RTL | Unchanged | Explicit documented no-op; cannot force compact leading placement |
| Any shared value + Android compact override | Android override wins | Independent | Both alignment inputs have no effect |
| Remove Android override | Shared value becomes effective, or native default for null | Unchanged | Unchanged |
| Clear shared value, override retained | Keep override | Unchanged | Unchanged |
| Clear both compact inputs | Existing removal mutation restores native default | Unchanged | No alignment mutation |
| Clear expanded override | Compact unchanged | Existing native expanded default restored | Unchanged |

Plain compact subtitles follow the compact request. Composed standard titles use
existing Toolbar custom-child root gravity; descendants keep their Natively
layout and text alignment. Existing restrictions on composed expanded titles,
external subtitles with composed titles and explicit expanded intent remain.
Compatible updates retain State, native bars, hosted roots and controls. A changed
explicit AppBar key deliberately replaces semantic/native identity.

Android centers within the **retained Toolbar**, excluding a configured leading
sibling. MaterialToolbar narrows plain centered labels around its midpoint;
Toolbar can shift a centered composed root to fit asymmetric native controls.
These are distinct native algorithms. Integrated search can leave zero visible
heading width. There are no compensating offsets, visibility guarantees or
whole-AppBar midpoint promises. Expanded resting alignment is independent;
collapse motion may reflect the new compact destination.

UIKit owns title and titleView placement, large titles, navigation and search.
Both boolean values intentionally leave that representation alone, including on
later runtimes until a different mapping is verified and admitted. True does not
center a large title; false does not force a compact title to leading. Text
alignment **inside** a title view is not placement **of** that title view in the
bar. No custom renderer, navigation-style change, forced offset or newer UIKit
alignment API was introduced. Existing iOS 16–25 subtitle absence is unchanged.

## Implementation and boundary

Owner: `natively_widgets`, existing `_AppBarElement.completeChildConfiguration`.
It resolves Android override → shared boolean → omitted native default before
existing capability validation and property projection. That same resolved
configuration reaches mounted publication and intrinsic measurement. iOS emits
no shared alignment property. This slice requires no native production code
changes.

Existing abstractions inspected:
- AppBar mounted content resolution, validation and immutable configuration.
- Existing NativeControl property differ/removal and compatible Element identity.
- AppBar measurement request fields, configured measurement service/cache and wire
  encoder/version selection.
- MaterialToolbar/CollapsingToolbarLayout configuration and composed title slot.
- UIKit navigation item, subtitle/titleView and native search ownership.

Reason a new abstraction is necessary:
- None. Existing channels already carry compact alignment and clearing. No new
  class, native view, allocator, bridge, scheduler or synchronization mechanism is
  needed in production.

Ownership analysis:
- Dart owns immutable intent, compatible State, current callbacks and composed
  descendant layout.
- Natively owns effective-value resolution, existing validation, projection and
  ordinary invalidation.
- Native platform owns title fitting/placement, collapse motion, navigation and
  active search interaction.

Platform requirement being satisfied: request native compact placement on Android
while preserving UIKit ownership and declared compatibility no-ops.

Why existing ownership is insufficient: it is sufficient; this slice adds only a
shared input to the existing mapping and does not replay native interaction state.

Capability/measurement/protocol changes: **none**. Android explicit resolved
alignment uses existing AppBar content projection capability 1. Null alone adds
no requirement. On iOS centerTitle alone does not require that capability; subtitle
and composed-content requirements remain their own contracts. Measurement keeps
its existing compact/expanded fields, content-only capability 3/NATM-NATR v15
extension, cache key and synchronous query. Existing higher-version selection
and v15/v18/v19/v21 goldens remain unchanged. Clearing uses the existing null
property removal. No wire version was reserved.

These are changes attributable to this slice. Concurrent menu work has its own
capability/protocol edits and was not overwritten or accepted by this task.
Application/native evidence uses the recorded isolated SDK snapshot; affected
Dart tests were also rerun after the concurrent edits appeared. See the evidence
index for that distinction.

## Regressions and independent evidence

Regressions were added before the production property; the initial compile
failure demonstrated the absent API. Additional clearing/equivalence and fitting
assertions were added as the focused slice was exercised. Expected native fitting
comes from an independent public Material reference, not Natively measurement.

| Fresh check | Result and scope |
| --- | --- |
| Affected widget suites | 225 passed, including seven new regression tests |
| Static AppBar layout/cache | 7 passed |
| Affected measurement/subtree/passive wire | 15 passed; protocol goldens unchanged |
| Android host measurement/subtree/search + new composed regression | 36 passed; composed regression checks 144 retained states |
| Independent Android public Material reference | 2 passed: 192 fitting cases plus medium/large × LTR/RTL gravity/default restoration |
| Pinned Flutter oracle repeated | 2 passed: 54 resolution cases and 12 hand-reasoned placement cases |
| iOS subtitle/subtree/search native tests | 26 passed on existing iOS 27.0 simulator |
| Focused Dart analysis and application fixture analysis | No issues |
| iOS real application input + native observation | Both passed on existing iOS 26.4 simulator |

The seven widget tests cover all 27 shared/compact/expanded combinations, explicit
false versus null, missing content capability, override removal, exact clearing
mutation, mutation-free equivalent resolutions, compatible State/root/control
identity, latest callbacks and explicit key replacement. The retained screen
matrix spans 144 combinations of platform, standard/medium/large, LTR/RTL,
260/840 width, native navigation/rich sibling leading, asymmetric actions and
absent/automatic/integrated search. Cache regression observes distinct 0/2/1
requests and reuse of equivalent values. No layout or identity algorithm changed.

The Android production regression compares composed root edges/width/height and
retained attachment with an independent public Toolbar at 260/360/840 widths,
LTR/RTL, absent/native-navigation/sibling leading and asymmetric actions. It
asserts the null→center→start→clear geometry, including clearing, rather than
merely recording coordinates. Independent reference tests additionally assert
hand-reasoned native composed bounds and native plain midpoint constraints,
including search crowding. The production test is retained under this task and
was run in the disposable generated application's test target, avoiding edits to
Counter's test target. See [reproduction](application/README.md).

## Application input and visual scope

See [compact evidence and logs](evidence/implementation/README.md). Captures are
native application screenshots, not Flutter appearance comparisons. Native
observers read frames/identities; they do not set alignment, scroll offsets or
search dismissal. Interactions use real buttons, keyboard input, swipes and
native close/back controls.

Fresh Android plain title/subtitle null→true→false→null checks restore original
edges and native identity. Composed cycles assert unchanged descendant sizes and
relative placement, translated root placement, and exact clearing; RTL with rich
sibling leading is included. Current action and leading callbacks produce calls
15 after the retained changes. A real swipe collapses the bar; an action changes
compact alignment while retaining the collapsing bar and collapsed offset, with
unchanged expanded gravity. A subsequent downward swipe is a **partial return**,
not evidence of forcing a fully expanded resting position.

Fresh iOS input covers plain and composed cycles, rich leading/RTL, callbacks,
real expanded/collapsed swipes, alignment update while collapsed, active search
query retention and native close. Observation asserts one native bar/navigation
item/search controller, retained composed titleView and unchanged settled label
geometry for shared values within each native representation. Transient search
frames are observed for ownership, not compared as static heading geometry.
Clearing is explicitly asserted mutation-free in Dart and visible in screenshots;
the native observer deduplicates repeated null records.

Fresh Android automatic and integrated search input both pass retained
null→true→false→null updates with the same native editor and unchanged query.
Native Back closes automatic search; the query is intentionally retained and
subsequent integrated-search input appends to it. Integrated idle screenshots
show native crowding, rather than compensating title offsets. The original
emulator disconnected during an earlier attempt; the owner approved using the
running emulator, and the full search check passed on existing Pixel_10_Pro API37.

Reused valid evidence remains separate: the October 27 subtitle/alignment native
comparison, iOS 26.4/27.0 title/subtitle/RTL and navigation transition evidence;
November 2 leading/remaining-Toolbar and collapse/search evidence; November 3
composition allocation evidence; accepted ADR-0044 integrated-search fitting.
Their links and exact scope are retained in the original assessment evidence
index. These were not rerun as menu acceptance or reported as new execution.

## API-fidelity audit and limits

Flutter API verified: all 34 pinned AppBar constructor entries, corresponding
properties, inherited/type/size members relevant to compatibility, center
resolution and NavigationToolbar placement. See the [complete repeated audit](api-audit.md).

Flutter baseline: Flutter 3.47.2 / Dart 3.13.2, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`, engine
`a804b261645ef8c13eb3d5c44a5c2fb0340c5539`.

Intentional deviations: null preserves native defaults rather than Flutter theme
and platform/action-count resolution; Android uses native fitting, a retained
Toolbar region and distinct composed root placement; subtitles are a Natively
extension; expanded alignment stays independent; iOS explicit values are no-ops.
Signature compatibility is not a claim of matching platform presentation.

The complete audit classifies centerTitle as experimental and leaves every other
parameter's admitted/deferred/not-admitted status unchanged. No newer UIKit API,
composed expanded title, leadingWidth, custom renderer or shared expanded policy
is admitted here. Older iOS actual runtime execution, comprehensive accessibility,
all appearance configurations and broad navigation/motion acceptance are not
newly established. Known existing iOS 26.4 colored-backdrop transition legibility
limits remain documented in the supported surface and reused evidence.

## Acceptance and preservation

Verdict: **the approved compact centerTitle slice passes bounded experimental
acceptance**. Fresh native application checks and independent references establish
the declared mapping, including UIKit no-ops, without broad appearance parity.
The [evidence index](evidence/implementation/README.md) records individual results
and the preservation check. This work does not complete broader AppBar, ongoing menu acceptance or
Phase 15. The four scoped decisions and ADR amendment were already approved; no
additional architectural decision or wire reservation is requested.
