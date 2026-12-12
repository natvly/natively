# Android tab Back during route preparation

**19 November 2026 · Preimplementation probe · Natively `9760e5d6`**

Back authority must remain with the last eligible presenter until the
covering route has reached the actual release boundary. Android currently
also has a preparation-failure recovery gap. Those are two distinct
issues. [Proposed shell ADR and API](phase_15_navigation_shell_proposed_adr.md).

## Setup

Used the coordinator-assigned existing **Pixel 10 Pro** (`emulator-5580`),
Android 17/API 37, build `CP41.260831.007/16416850`, with Flutter Zero
generation `c61ae743ad8`, AndroidX Fragment 1.9.1 and MDC 1.14.0. The
coordinator started this emulator before handing it over. The probe
did not use the Fold or any iOS simulator.

The scratch Counter fixture used a real MDC tab bar with two keyed,
retained branches. Both branches and the outer navigator went through
normal Dart `Navigator`, `NativePageRoute`, FFI and the actual Phase 14
AndroidX Fragment managers. The fixture applied the previous probe's
settled active-branch filter. For the healthy waiting case, a scratch
pre-draw hook withheld the real layout proof for 3.5 seconds without
synthesising readiness. The failure case used an actual loose
`Button` layout in the incoming app page. Its real Dart layout error
was logged for outer navigator 1, transaction 3, presentation 2.
The unsafe comparison deliberately made the outer owner primary in
phase 0. The driver injected Android System Back on display 0. It
did not manually dispatch Back or call Dart pop.

The read-only observations included real primary Fragment, the child
FragmentManager back-stack count and callback eligibility, activity
dispatcher eligibility, transaction phase and fault, material checked
item and bar reference, Dart result markers, branch State serials and
native detail button references.

## Observed

Depths are outer / Chats / Settings. Chats was hidden at depth 2 with
its conversation counter set to 1.

| Case | Observed result |
| --- | --- |
| Healthy outer push waiting, Settings detail | Outer had a native entry but was still phase 0 at committed depth 1. Settings was primary with the enabled callback. Back went to Settings' actual FragmentManager and settled only Settings, giving `1/2/1`. The healthy outer push subsequently reached `2/2/1`. The next Back popped only outer, restoring the same bar and Settings selection. Chats returned with its original native conversation button and counter. |
| Healthy waiting, Settings root | No primary Fragment and no enabled callback. Back fell through to the platform. The last probe sample had `1/2/1`, with no route result and hidden Chats unchanged. |
| Healthy waiting, unsafe early outer promotion | Native Back arrived at outer during phase 0. It consumed the native entry and the host faulted the outer navigator. Both branches retained depth 2. The Dart operation reported an error in the healthy layout fixture. |
| Real outer preparation failure, Settings detail | Back still reached Settings' actual FragmentManager. The Settings native entry was removed and native committed depth reached 1. Its Dart result and native release remained pending during the observation. Outer stayed in phase 0 with one prepared native entry, with no failure result or observed rollback. Chats stayed at depth 2. |
| Real failure, Settings root | With no eligible callback, Back left the probe foreground. The last app sample retained hidden Chats at depth 2 without settlement. |
| Real failure, unsafe outer promotion | Back reached phase 0 on outer, removed its native entry and faulted the outer navigator. The branches remained at depth 2. No successful rollback or Dart failure result was observed. |

The healthy waiting probe shows that a real AndroidX entry alone cannot
confer authority. Before release, the last eligible presenter remains
the Back owner, which can be the selected branch or the platform
fallback. The [prior probe](phase_15_android_branch_tab_back_probe.md)
identified the later valid handoff immediately before release of
postponed entry. A cover's rejection also cannot be implemented by
giving an unready Fragment the next System Back.

## Disposable recovery comparison

A second probe delivered an explicit test-only failure signal after the
driver verified the real Dart layout error. The Android adapter removed
only the failed outer FragmentManager entry, verified the previous
projection and entry count, waited for the original presenter to be
resumed and attached, unblocked its input, then emitted the existing
`rolledBack` terminal event. That removal was failure recovery. Every
subsequent user Back used the real AndroidX path.

Native restoration on its own was insufficient. Dart received and
adopted the terminal event with `_contentFailed == false`. The old
projection was visible, but the outer transaction remained in settled
phase 2 awaiting release. The failed layout still blocked the ordinary
flush that could have acknowledged the rollback. Source inspection
located the cause in
[`NavigationMountedHost._recordContentFailure`](../../packages/natively_widgets/lib/src/navigation/mounted_host.dart),
which records destination failures only for platform 1 (iOS). The
existing command-only acknowledgement ahead of failed layout is
conditional on the failed-destination marker.

In scratch, allowing the matching Android failure through that Dart
bookkeeping made the already-existing rolled-back acknowledgement and
release complete. Both recovery orders passed:

| Order | Verified result |
| --- | --- |
| Restore first, then OS Back | The failed outer push threw once. The same Settings detail button and counter 1, Settings owner, selected item and Material bar were restored. System Back then popped only Settings and settled it once. |
| OS Back during failure, then restore | AndroidX first removed the Settings detail entry. Its Dart result was still pending. Outer recovery then completed, the failed outer push threw once, and the existing Settings result settled exactly once. |

Both orders left hidden Chats at depth 2 and returned the same
conversation button with counter 1. In both, a fresh healthy outer
push and OS Back worked afterward. Final Dart counts were one outer
failure, one later outer success, one Settings result, and zero Chats
results. No native Back dispatcher or user-pop substitute was added.

The gap for implementation is delivering a correlated Android
preparation-failure request from Dart before the failed layout barrier.
The signal in this probe came from a scratch file, so automatic failure
detection and ingress, duplicates, stale generations, and failed
restoration still require formal admission and tests. Reuse the
existing failed-destination marker, `rolledBack`, command-only ack and
release. Verify the exact prior projection before claiming rollback.
Limit initial recovery to one prepared outer page over a prior page.
Multi-page reconciliation, sheets, failed first branch publication and
older Android runtimes are outside this evidence.

The fixture, build and raw logs were removed. The assigned emulator was
left running. No production code or accepted ADR changed.
