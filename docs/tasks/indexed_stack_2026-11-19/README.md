# IndexedStack implementation and verification

19 November 2026 · Standalone widget · Experimental

[Branch Scaffold AppBars and root Back verification](branch-appbars.md).

`package:natively/natively.dart` exports `IndexedStack`. The app supplies the
index. All children stay mounted and participate in Dart layout, including
when the index is null. Changing the index retains compatible State, native
views and native parent edges. Only the selected branch is painted and
eligible for native input, accessibility and primary-scroll selection.

[Accepted ADR-0014 amendment](../../adr/0014-stack-layout-and-parent-data.md#accepted-amendment--standalone-indexedstack-2026-11-19) ·
[Preimplementation probe and pinned API audit](../phase_15_navigation_bar_indexed_stack_preimplementation.md)

## Contract and ownership

| Owner | Responsibility |
| --- | --- |
| App Dart code | Chooses the index and owns the child widgets and their application state. |
| `natively_widgets` and `natively_layout` | Reconcile the actual children by their ordinary keys and slots. Use the existing `StackLayoutNode` for all measurements and positions. Project each inactive branch onto the first native views in that branch. Filter late user actions and focus requests against current branch activity. Invalidate the existing route-local primary scroll selection on a switch. |
| UIKit and Android | Render and hit-test existing views, expose the active subtree to accessibility, and own the editor session. On hide, UIKit ends editing within the affected subtree. Android clears the focused descendant editor through its existing focus/IME path before setting `INVISIBLE`. Outside editors keep their own focus and keyboard. |

Existing abstractions inspected include Stack and its `Positioned` parent data,
the multi-child reconciler, canonical native property mutations, native clip
configuration, the application focus slot, and the route-local primary-scroll
selector. One retained passive native container gives the stack a clip boundary and
passes through hits on its own blank surface. Per-branch visibility uses the existing boolean `hidden`
property at the first views, which can be separate siblings under a virtual
Dart child. No layout adapter interrupts `Positioned`. A visibility mutation
does not reconfigure typed native controls. No new wire opcode, event,
capability version or route session is involved.

## Public API audit

Flutter baseline **3.47.2 / Dart 3.13.2**, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`, engine
`1cf1c4773fb941c4c74a7f8bb144a8837596c0f4`.

| Constructor and properties | Verified contract |
| --- | --- |
| `key`, `children = const <Widget>[]` | Const constructor and ordinary Natively child reconciliation. Compatible keyed children retain State on selection changes and keyed moves. |
| `index = 0` (`int?`) | Null shows no child. Empty children accept 0 or null. A non-null index otherwise must be in range. Natively validates at mount/update, with a `RangeError` in every build mode. |
| `alignment = AlignmentDirectional.topStart`, nullable `textDirection` | Resolves against ambient direction unless overridden. Unspecified positioned axes use the resolved alignment. |
| `sizing = StackFit.loose` | Loose, expand and passthrough reuse Stack. All non-positioned children contribute to the constrained size. Positioned children obey Stack parent data, including when hidden. |
| `clipBehavior = Clip.hardEdge` | Direct positioned geometry overflow triggers the rectangular clip, including overflow from an inactive child. `Clip.none` omits clipping. `Clip.antiAlias` uses existing native rectangular clipping. Save-layer clipping is outside the native clip-quality contract. |

The pinned Flutter oracle recovered the same keyed child State while
switching at a fixed slot, including null. Its wrapper recreates a local-keyed
child on the tested reordering. Natively intentionally preserves keyed moves
through its existing reconciler. Flutter's debug-only invalid-index assertion
and Natively's runtime range validation differ in failure reporting. Sources
include [Flutter's IndexedStack widget](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/widgets/indexed_stack.dart)
and [RenderIndexedStack](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/rendering/stack.dart).

## Retained evidence

The native runs built the actual Natively Counter host with the public
[`lib/indexed_stack_acceptance.dart`](../../../examples/counter/lib/indexed_stack_acceptance.dart)
entrypoint and the installed Flutter Zero generation whose framework revision
was `c61ae743ad8`. The same Dart fixture ran through FFI on both devices.

| Check | Result |
| --- | --- |
| Pinned Flutter widget oracle | Three checks passed for all fits, null/empty and invalid index, RTL alignment, positioned overflow and clip activation, and compatible keyed State. The earlier probe covered the keyboard client, input isolation and scroll retention in Flutter. |
| Natively Dart | 2,102 tests passed across widgets, layout, public bootstrap and FFI. IndexedStack coverage includes native snapshot identity and visibility, action rejection, direction, sizing, overflow, focus and retained branch composition. The managed iOS AppBar test verified that the primary scroll flag transfers between retained scroll IDs and clears at null. |
| iPhone Air, iOS 26.4 `23E244`, Xcode 27.1 `27A9275` | The hosted test sampled a 345 pt software keyboard inset before switching A → B. After dismissal, the hidden editor rejected an explicit focus request and only B accepted the overlapping hit. On return, the same `UITextField`, scroll view and A counter remained. Text was `retained draft`, selection 2–7, and scroll offset 95 pt. Keyboard inset stayed zero. At null, a button behind the stack received the hit and an outside editor remained first responder with a 345 pt keyboard inset. |
| iOS accessibility tree and touch | A separate XCUITest drove the same app. Initially only A's button and editor were present. A physical tap switched to B, where only B was present and its button activated. At null neither branch was exposed. The outside editor stayed in the tree throughout. |
| Pixel 10 Pro, Android 17 API 37 `CP41.260831.007/16416850`, density 3× | The instrumentation test injected native taps and input. A → B dismissed the real software IME, excluded A from the accessibility tree and blocked its focus request. Only B accepted its overlapping tap. The same Natively editor and scroll objects returned with `retained draft`, selection 2–7, and offset 285 px (95 dp). The IME stayed closed on return. At null, the overlapping button behind the stack received the tap and an outside editor remained focused with the IME visible. |
| Host and architecture regressions | 77 Swift host stub tests, 321 Android host unit tests and eight existing Stack mutation/integration tests passed. Scoped Dart analysis and module boundary validation passed. |

The first UIKit run exposed a real host validation gap. Its configured button
validator rejected `hidden`, even though the generic view property existed.
Both hosts now handle it as ordinary view visibility before typed
configuration. The final device runs exercised configured buttons as the
first native views and verified their visibility, identities and callbacks.

The shippable native tests are
[`IndexedStackHostTests.testRetainedViewsAndKeyboard`](../../../examples/counter/ios/RunnerTests/RunnerTests.swift)
and
[`IndexedStackHostTest.retainedViewsAndKeyboard`](../../../examples/counter/android/app/src/androidTest/kotlin/com/natively/android/IndexedStackHostTest.kt).
Build Counter with the fixture entrypoint before selecting those tests on an
existing device. The iOS test checks UIKit hit testing before activating its
actual controls. Android uses touch events at native view bounds and inspects
`AccessibilityNodeInfo`. The separate iOS accessibility driver was disposable.
The tree checks establish exposure and interaction, with spoken VoiceOver
and TalkBack, older physical/runtimes, and a device-level combined
collapsing-AppBar sequence still outside this evidence.

Deferred work includes separately owned native Navigator containment and
saved-layer clipping. Controller-managed AppBars and native presentation
roots are not admitted as children of this stack. NavigationBar, native tabs
and the Android collapsing AppBar bottom-slot gate remain separate design
decisions. Disposable native builds, tool-managed test apps and raw results
were removed after retaining these measurements.
