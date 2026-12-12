# Interactive keyboard geometry — original scoped proposal

Historical proposal extracted without changing its contract wording. Its pending
approval language is superseded by [the recorded approval](../app_bar_supplementary_content_2026-11-07/APPROVALS.md).
The complete pre-relocation documents remain in the shared history archive.

## K — actual intermediate keyboard geometry through the existing environment path

Expected: composer and viewport follow actual native interactive keyboard movement,
including reversal/cancellation, while native gestures/editing remain authoritative.
Current iOS will-change publishes a positive target endpoint; zero waits for did-hide.
Android uses onApplyWindowInsets without an admitted continuous-motion mapping.
ADR-0036 is proposed/blocked and its idle synchronous handoff cannot handle a
keyboard dismissal nested inside a native commit.

Proposed smallest ownership correction: admit **observed intermediate occlusion**
in the existing environment/insets path. UIKit's UIKeyboardLayoutGuide and Android
WindowInsetsAnimation.Callback.onProgress supply actual local geometry. Existing
runtime scheduling stages the latest actual environment and performs normal Dart
layout and canonical commits after native callbacks/active commits return. Do not
recursively flush an active commit. No new public Scaffold parameter, layout owner,
transport shape or second keyboard animator is proposed. Existing MediaQuery.viewInsets
continues to describe local occlusion; resizeToAvoidBottomInset keeps its contract.

On iOS, observe actual guide geometry during native layout callbacks; the reused
probe already records all 75 distinct guide positions in layout callbacks, so a
new display-frame observer is unnecessary and excluded. Request the existing runtime
frame service after publishing an observed environment change; do not interpolate
notification targets or use a guessed keyboard height/duration. On Android API30+ use onProgress
actual insets through the same environment owner; on earlier Android retain and
explicitly test the established endpoint fallback. The supported iOS deployment
starts at 17.4, after the guide's iOS 15 introduction; no pre-guide fallback is
newly claimed.
Exact availability/capability and observer disposal belong in the ADR amendment.

Owners: existing NativelyIosHost environment observers, NativelyAndroidHost /
NativelyViewGroup insets adaptation, bootstrap.updateEnvironment and existing runtime
frame scheduler. Dart retains structural constraints/frames; native platform retains
keyboard/focus/selection/scroll physics. No Auto Layout constraints on Dart structural
nodes, inputAccessoryView reparenting, gesture replay, offset replay, new queue/epoch
or synchronous commit reentrancy. This replaces ADR-0036's endpoint-only candidate,
not its guard with a more permissive guard.

Reused independent evidence: the UIKit guide probe records 75 distinct positions
in 1,000 samples with one retained editor, while ordinary model keyboard notifications
supply endpoints. It proves geometry availability, not Natively latency/acceptance.
The first approved bounded implementation must establish that normal existing
frame scheduling consumes intermediate geometry without the growing blank strip,
including nested hide/cancel, and without a second correction/animation path. If that
fails, stop and present the exact scheduler boundary; this proposal does not authorize
another synchronization mechanism. Amend ADR-0016/0036 and the native presentation
contract after owner approval, with integrated motion remaining an acceptance gate.

Minimal reproduction: type a multiline draft, slowly drag the native list downward,
reverse before release, then complete dismissal/reopen; record keyboard/composer edges
and viewport at multiple intermediate frames, both at end and in older history.
Acceptance is continuous measured motion plus preserved selection/draft/native ID,
not endpoint images. Android's native dismissal behavior is assessed independently;
it must not be forced to mimic an unsupported iOS gesture.
