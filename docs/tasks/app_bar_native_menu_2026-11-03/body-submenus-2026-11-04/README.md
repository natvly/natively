# Body MenuAnchor and native submenus — bounded extension assessment

2026-11-04. **E1–E4 owner approved and implemented experimentally. Acceptance is incomplete.**

See [current implementation and acceptance](implementation.md). The tables below
retain the pre-implementation assessment and independent-probe provenance; phrases
such as “current production rejects” describe that assessment snapshot, not the
current implementation. The owner approval is recorded in ADR-0047/0045.
Branch: phase/15-theme-adaptive-design. Existing native menus, AppBar fixes, Counter
Dart example, sample application, Xcode project and concurrent work are preserved.
No staging, commits, pushes, Python, new devices or cross-chat communication.

Recommendation: extend the existing association, subtree and presenter owners.
Keep official Compose Material3 **1.5.0-beta02 Expressive** for visible Android
and body triggers, and UIKit UIMenu for hierarchy. No dependency change is needed.
The new public placement/hierarchy and the body avatar measurement input require
the [exact E1–E4 amendment](proposed-amendment.md), not merely deleting validation.

## Findings and implementation inventory

| Finding / current source | Consequence and smallest proposed change |
| --- | --- |
| native_menu.dart:250–277 rejects non-AppBar buttons; :219–223 admits only flat rows; :312–334 strictly emits v2 | Extend existing scope attachment and declaration reconciliation; strict v3 recursive descriptor/capability3. Existing controller/mutation path reused. |
| text_button.dart:561 generic Button, :776 hosted content, :878–985 association/configuration | Project MenuAnchor association independently of ordinary button configuration. Admit passive composed IconButton outside AppBar under E2; do not force generic Button into configured styling. |
| text_button.dart:1749 existing standalone configured-button LayoutNode | Reuse native whole-control measurement; add preferred content extent through existing request/cache, not fake AppBar measurement. |
| native_subtree_host.dart existing _HostedContentElement/_HostedRootElement and preferred/allocation layout | Extend ADR-0045 placement with finite body constraints; reuse one mounted tree and passive-content validation. |
| intrinsic_measurement.dart:775 ConfiguredButtonMeasurementRequest lacks rectangular composed extent | E2 adds paired extent and NATM/NATR23 through existing measurement owners; no second measurement service. |
| measurement_encoder.dart:1000 configured records, :1209 content, :1391 version validation | Add bounded v23 record and response acceptance, measurement request conversion/context validation on both transports. Keep v13/14 optional typography separate. |
| Android NativelyNativeMenu.kt:25 strict flat model; :80 presenter bound to NativelyAppBar | Extend model recursively; generalize existing presenter's containing root/lifecycle boundary and native expansion content. No new presenter system. |
| Android NativelyAndroidHost.kt:3191–3220 availability/selection/open assumes NativeItem+AppBar | Accept actual registered body control identities too, retain current publication/navigation gates and one active menu. Reuse attachment/pre-draw, root reset and disposal paths. |
| Android NativelyAppBar.kt:548 existing NativelySubtreeSlot | Reuse slot/native button fitting, offer/allocation and accessibility/input owner; body outer frame stays Dart-owned. |
| UIKit NativelyIosHost.swift:5962 selection, :6742–6875 association/open/observation assumes UIBarButtonItem | Generalize existing owner identity to retained body UIButton or bar item. Reuse NativelyMenuPresentation/R1/configuration hooks/dismissal; no fabricated bar item. |
| UIKit NativelyIosHost+AppBarContent.swift:102 slot; :105 preferred setter; :209 containingBar-only offer | Add a body offer source; avoid preferred changes directly resizing a Dart-owned body frame. Reuse actual image/content allocation and current fitting correction. |
| Native host pre-effect validation, capabilities/context and platform headers/JNI | Negotiate menu3/subtree2 via current symbols; accept strict v2/v3; validate paired measurement23 and recursive rows before effects. No new C symbol/opcode. |

Additional affected files after approval: existing framework menu tests;
configured-button measurement model/key/service and FFI request/encoder/decoder
tests; both native validation/measurement hosts and tests; exports for SubmenuButton;
SUPPORTED_SURFACE, public API comments/examples, ADR0047/0045 and roadmap. Generated
host source/dependency registration should need no new dependency/source unit;
verify normal generated builds nonetheless. Do not edit Counter Dart or Xcode.

Existing abstractions inspected:
- MenuAnchor State/scope, MenuController, _MenuRowElement, Element.updateChildren.
- _ConfiguredButtonElement/LayoutNode, existing native factories/style resolvers.
- _HostedContentElement/_HostedRootElement, NativelySubtreeSlot and Android slot.
- NativeMeasurementService/context/cache, configured request and NATM/NATR codecs.
- NativelyAppBarMenu, UIKit NativelyMenuPresentation, existing descriptor validation.
- Native registry/publication/action dispatch, NavigationActivity, host reset.

Reason a new abstraction is necessary:
- **Only SubmenuButton is a new public declaration.** Existing scope/row ownership
  grows recursive children; it gains no layout node or native row View.
- A paired composed-content measurement input is absent from ordinary button
  fitting. Rectangular live content cannot be encoded as an empty square icon or
  measured by pretending it occupies an AppBar. Extend the existing request.
- No new renderer, navigation coordinator, event bus, replay queue or scheduler.

Ownership analysis:
- Dart owns: current intent/callbacks/check values, declaration keys/membership,
  live passive composition, body outer constraints and internal subtree layout.
- Natively owns: one anchor association, native registry/current authority checks,
  recursive descriptors, existing request/event transport and bounds translation.
- Native platform owns: real control input and feedback, popup hierarchy/surfaces,
  sizing/position/edge avoidance, focus/keyboard/AX, Back, dismissal and motion.

Platform requirement being satisfied: a body anchor has an actual mounted control
but no containing toolbar; native hierarchical menus need branch data and native
child popup composition. Live content needs a preferred extent in native fitting.
Why existing ownership is insufficient: current assumptions are explicitly flat
and AppBar-only; reusing those assumptions with a fake bar would transfer body
layout or native presentation to the wrong owner. E1–E4 bound the extension.

## Concrete native evidence

| Concern | Official contract / actual independent evidence | Limit |
| --- | --- | --- |
| Android nested Expressive implementation | Pinned DropdownMenuPopup API links official MenuWithCascadingMenusSample; separate native child popup with End provider. Independent API36 probe compiled/ran exact beta02. | No built-in Flutter SubmenuButton equivalent or promise of full Flutter navigation. |
| Official sample child focus | focusable=false; root D-pad Down twice/Enter opens child, tested navigation did not select child; Right alone did not open. | Native sample is visual precedent, insufficient keyboard acceptance. |
| Public focusable alternative | Same components, PopupProperties(focusable=true): pointer child entry; D-pad Down/Enter selected Notifications once; keyboard root entry; Back closes child leaving parent; Enter re-enters and leaf selects. | One submenu level, API36, dark, LTR. No TalkBack/deep/RTL/narrow acceptance claim. |
| Native dismissal/motion | Recorded and inspected opening, child exit/re-entry, leaf dismissal and outside child dismissal; next outside dismisses root. Windows confirm focusable native child, not inferred focus. | Native stack behavior is retained; no forced single-tap complete-stack dismissal. |
| UIKit hierarchy | Public UIMenu children, UIAction checked/disabled; existing independent nested-wrapper reference and current host already create nested menus. | Fresh body/hierarchy production input pending; child-only programmatic dismissal/observation unestablished. |
| Flutter intended semantics | Fresh pinned headless oracle, 2 PASS. Native semantics classified independently. | Not a Natively body/submenu conformance pass. |

Sources and runnable isolated projects are under native-probe/ and oracle/.
Read [evidence ledger](evidence/README.md) before using captures. These are
**independent probes, not implemented Natively support**. Android emulator-5554
was used under existing permission; its unrelated UiAutomation session and all
settings remained untouched. Own application restored to foreground after input.
No iOS device input/installation was needed to resolve the architecture question.

![Independent native Expressive child, dark LTR](evidence/expressive-child.png)

![Native parent retained after one Back](evidence/expressive-back-parent.png)

[Inspected native opening/submenu/dismissal recording](evidence/expressive-transitions.mp4).
The recording includes a partially faded parent/child at native exit; do not use
an exit frame as evidence that settled geometry or content was removed incorrectly.

## Compatibility / fallback decisions

The [complete audit delta](api-audit.md) lists all 21 SubmenuButton parameters and
26 styleFrom parameters plus relevant properties. Empty children disable a
submenu; no enabled/onPressed property is invented. Existing leaf APIs unchanged.
Hierarchical closeChildren and child controllers/observers are explicitly not
admitted; root close remains native complete dismissal. Platform snapshots stay
native, with current ancestor/leaf validation preventing stale selections.

Keep accepted AppCompat automatic overflow and UIKit callback-controlled overflow;
only application hierarchy content is extended. Preserve R1, contextual toolbar
fitting, live-avatar allocation, glass background ownership/singleton grouping,
contrast and RTL corrections. Body default controls retain standalone defaults.

Installed runtimes checked: iOS26.4,27.0,27.1; **none16–17.3**. Exact missing
prerequisite is an existing owner-authorized 16–17.3 target, or separate approval
to install a runtime/create a device. No target was created. The authorized XS18
is not evidence of that floor. Preserve the documented wrapper fallback and its
unresolved direct-opening conflict; no new activation, no essential-action no-op,
no floor increase and no cross-floor admission claim. See ADR0047 current status.

## Acceptance matrix / bounded implementation order

| Gate | Current evidence | Required after E1–E4 approval |
| --- | --- | --- |
| Null callback and callback decline | Reused flat menu tests/input; oracle ordinary null callback | Body icon/text/avatar pointer, key, AX; disabled appearance/focus; programmatic open refused disabled. |
| Direct body opening / movement | Independent native actual View anchor; production rejects body today | Dart→production transport on both: constrained/scrolling/partially clipped, real anchor placement and no AppBar. |
| Nested enabled/disabled/check | API audit, pinned oracle and independent Android child selection | Empty/all-disabled branches; deep leaves; UIKit nested reference; native AX branch/checked/disabled announcement. |
| Current action authority | Reused flat membership/callback tests | Replace/remove/empty ancestor and leaf while snapshot open; old action refused; new callback once on retained token. |
| Identity and live avatar | Reused AppBar fitting/background evidence | Body loose finite constraints, rectangular avatar/badge/text update, native identity/State, image clearing; association add/remove does not change idle painted geometry. |
| Controller / root lifecycle / R1 | Reused R1 before-failing/after-passing tests | Body replacement/removal, interruption/navigation/reset, fresh reopen while closing, stale completion, programmatic close; root callbacks once. |
| Keyboard / Back / outside | Fresh Android native focused-child probe | Actual Natively body/nested input both platforms; focus return; no custom arrow handlers; explicitly reject closeChildren on hierarchy. |
| Native appearance/motion | Fresh independent dark Android probe; reused AppBar UIKit references | Matched UIKit/Android production vs reference, light/dark, RTL, larger text, narrow widths; inspect idle/open/child/exit and bounds/paint. |
| Accessibility | Reused partial flat AX evidence only | TalkBack traversal/activation/announcements/focus restoration and UIKit AX; existing authorized environments only. No inference from keyboard. |
| AppBar / overflow / search coexistence | Reused flat tests and actual acceptance below | Focused AppBar/simple/configured/avatar/overflow, search hold and route teardown; preserved group/background policy. |
| API / measurement / transport | Fresh pinned oracle 2 PASS; production unchanged | Recursive reconciliation/token tests; constraints and no oscillation; v23 strict malformed/serial/result/cache tests; v2/v3 cross-codec/host integration. |
| Reload/restart / generated builds | Reused Android flat reload/restart; iOS gap | Both platforms: compatible State/native identity on reload, owner/presenter disposal on restart; generated build and source registration. |
| iOS16–17.3 | No installed target; admission unresolved | Actual authorized target + accepted direct-opening resolution; not replaceable with compile/newer-runtime evidence. |

Order: approved contract/capability checks and failing-before tests; recursive
declarations/strict model/current authority; body association; E2 native fitting
and subtree; focused native/transport tests; separate generated application fixture
and independent references; documented acceptance. Do not hide failed evidence or
run unrelated suites to inflate counts. No Natively fixture using nonexistent
SubmenuButton is represented as currently runnable. The proposed fixture source
is clearly labelled under examples/; independent native and Flutter fixtures are
runnable now using their reproduction instructions.

Reused evidence/provenance:
- [Rapid reopen acceptance](../implementation/rapid-reopen-2026-11-04/README.md):
  R1 failing-before/passing-after; actual modern simulators/XS18; Android input;
  partial AX/reload limits. APK delta770,420 bytes is previous integration evidence,
  not a measurement of this extension. The831,146-byte result remains probe-only.
- [Content-only fitting](../implementation/content-only-fitting-2026-11-04/README.md):
  matched native/AppBar avatar32pt, actual input, corrected image allocation and
  retained controls; light/dark/RTL. Not body hosting evidence.
- [Background correction](../implementation/ios-background-2026-11-04/README.md):
  glass factories/background ownership/singleton groups and inspected application.
- [Existing approved audit](../api-compatibility-review-2026-11-04/menu-anchor-surface.md),
  [Compose dependency assessment](../../app_bar_native_menu_compose_assessment_2026-11-03/README.md).

## Official references / availability versus guidance

- [Pinned official cascading sample](https://android.googlesource.com/platform/frameworks/support/+/e4d933c98df7baa7ea2b83eea6e086915961e0ff/compose/material3/material3/samples/src/main/java/androidx/compose/material3/samples/MenuSamples.kt)
  MenuWithCascadingMenusSample:294–386; compare public child focusability, not a
  generic Expressive theme illustration. Source jar beta02 SHA256:
  124c8c15190772daf273007dbf54524ef4f66e0a4afa9f3c6a25190ca13d0387.
- [Official PopupProperties](https://developer.android.com/reference/kotlin/androidx/compose/ui/window/PopupProperties):
  focusable popup enables keyboard/IME/Back reception; actual behavior probed above.
- [UIKit UIMenu](https://developer.apple.com/documentation/uikit/uimenu),
  [UIContextMenuInteraction.dismissMenu](https://developer.apple.com/documentation/uikit/uicontextmenuinteraction/dismissmenu()),
  [UIButton.performPrimaryAction](https://developer.apple.com/documentation/uikit/uicontrol/performprimaryaction()).
  SDK27.1 public headers inspected; no private API, child-focus inference or replay.
- [Apple menu HIG](https://developer.apple.com/design/human-interface-guidelines/menus)
  and [Material menus overview](https://m3.material.io/components/menus/overview)
  remain design guidance; neither establishes child controller availability or
  identical platform surfaces. Preserve native affordances and essential actions.

Historical assessment verdict: **proposal ready for E1–E4 review**. E1–E4 were subsequently approved; current implementation is **not acceptance/commit-ready**. Phase15 stays open. Actual body/hierarchy
Natively execution, broader native/AX checks and older-runtime admission remain
explicit gaps. Only task-owned assessment artifacts were added in this extension.
