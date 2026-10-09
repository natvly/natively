# Disposable Android page back guard — 2026-09-26

**Current result: amended guard passes all six selected native tests. Full
production acceptance remains incomplete.** The initial failure below is retained
as historical evidence; the approved follow-up is recorded at the end.

The final device run executes five tests: four pass, one fails. Immediate removal
on acknowledgement lets a gesture that began while blocked pop another page if
acknowledgement arrives before that gesture ends. This rejects the tested
implementation; it does not prove every public-API arrangement impossible.

## Fixture and ownership

Owner: `tool/native_navigation_probe/android`, a disposable native fixture.
API 36 emulator `emulator-5554`, gesture navigation, Activity 1.10.1,
Fragment 1.8.9 and Transition 1.5.1. Build and installation succeeded.
The emulator hardware-keyboard IME setting was restored after testing.

FragmentManager handles the first back interaction, transition and page removal.
The observer identifies the outgoing page, observes its view destruction, and
posts one UI callback to check that the view has been released. This is a
lifecycle-triggered check, not polling. It records one settlement, marks the
acknowledgement pending and registers an enabled public OnBackPressedCallback.
The callback only counts/logs start, progress, cancellation and invocation; it
never pops, forwards progress, changes transforms or animates. FragmentManager's
callback remains registered. The later enabled guard receives additional back
attempts. Acknowledgement/failure/close disables and removes it immediately.

This fixture simulates acknowledgement; it has no Dart runtime or logical router.
The native settlement counter is not evidence of actual Dart result settlement.

## Required checks

| Check | Evidence and limit |
| --- | --- |
| 1. First predictive commit | Pass for FragmentManager progress, removal and one observed settlement; visual acceptance remains unproven. |
| 2. Second gesture pending | Pass when acknowledgement remains pending throughout; fails across acknowledgement during the held gesture. |
| 3. Repeated additional gestures | Three complete attempts consumed without stack mutation or new FragmentManager progress. |
| 4. Post-ack normal back | Pass for a fresh gesture; the held-gesture boundary fails. |
| 5. Predictive cancellation | Pass: initial cancellation preserves the identical page view and installs no guard. Cancelling a guarded attempt retains the pending guard. |
| 6. IME priority | Pass: first button back hides IME without guard consumption/page removal; next back reaches guard. Predictive IME variants remain unverified. |
| 7. Ordinary/button back | Pass using injected KEYCODE_BACK. Physical three-button navigation mode was not exercised. |
| 8. Destruction/hot restart | Activity destruction and disposable session-reset cleanup pass. Actual Flutter Zero hot restart remains unverified. |
| 9. No duplicate settlement/Dart pop | Native counter remains one for blocked attempts. Real Dart pop/result delivery is not exercised. Held-gesture release causes an unwanted second native settlement. |
| 10. FragmentManager visuals/removal | Removal and progress callbacks remain FragmentManager-owned; no guard motion code. Captured stills do not establish correct interactive page motion, so visual acceptance is unproven. |

## Failing callback order

From the final run's `native-callbacks.log` (progress rows omitted here):

```text
11:09:49.356 page-commit guard-page-2 / guard-page-1
11:09:49.694 page-view-destroyed guard-page-2
11:09:49.731 page-settled count=1
11:09:49.731 guard-register
11:09:50.258 guard-start
             guard-progress ...
11:09:50.655 guard-cancel
11:09:50.655 guard-remove ack
11:09:50.683 page-start guard-page-0 / guard-page-1
11:09:50.683 page-commit guard-page-0 / guard-page-1
11:09:50.685 page-changed count=0
11:09:51.022 page-view-destroyed guard-page-1
11:09:51.037 page-settled count=0
11:09:51.037 guard-register
```

The test holds the second gesture, acknowledges on the UI thread, then releases
the same gesture. Removal synchronously produces guard cancellation. Release
then reaches FragmentManager and removes another page. Expected back-stack count
is 1, actual 0. The boundary failure reproduced in three runs, including the
final combined run. FragmentManager notifies both involved fragments; paired
start/commit rows are not duplicate logical settlements.

Keeping a callback beyond acknowledgement or changing gesture ownership was not
implemented. A passing decision requires resolving this boundary and completing
the unverified checks above. Existing production fault-containment tests and
Material sheet capability evidence remain separate and unchanged.

## Reproduction and artifacts

Build with `example/counter/android/gradlew -p tool/native_navigation_probe/android
assembleDebug assembleDebugAndroidTest`, install both generated APKs, then run
the five explicitly selected `PageGuardTest` methods with AndroidJUnitRunner:
`predictiveCommitRepeatAckAndCancel`, `ordinaryBackAndCleanup`,
`imePriorityWhileGuarded`, `sessionResetAndDestruction`, and
`acknowledgementDuringConsumedGesture`. Select methods rather than the whole
class because the fixture inherits historical modal test helpers/tests.

- [Final instrumentation result](instrumentation.txt)
- [Final run native callbacks](native-callbacks.log)
- Probe implementation: `tool/native_navigation_probe/android/src/main/java/com/natively/probe/PageGuardProbe.java`
- Test: `tool/native_navigation_probe/android/src/androidTest/java/com/natively/probe/PageGuardTest.java`

Existing abstractions inspected:
- ProbeActivity and its existing Fragment modal fixture.
- ModalCapabilityTest physical input, frame-wait and screenshot helpers.
- NativelyPageNavigation observer and NativelyNavigationTransaction.
- Public AndroidX OnBackPressedDispatcher/OnBackPressedCallback.

Reason a new abstraction is necessary:
- A disposable fixture isolates guard counters, acknowledgement and teardown
  from production and the existing Material controls; no production abstraction
  or public Flutter-like API is introduced.

## Approved interaction-lifetime amendment and rerun

The owner subsequently approved retaining the enabled guard through the terminal
callback of an interaction whose start it accepted, even if Dart acknowledgement
arrives meanwhile. ADR-0023 now records that narrow page-only exception. Production
adapter code has not been changed by this follow-up.

The disposable fixture tracks whether it accepted a guarded start. Acknowledgement
clears its pending flag, but retains the enabled callback while that interaction
is active. Cancellation/invocation clears the interaction flag and removes the
guard if acknowledgement has arrived. Without acknowledgement the guard remains
available. It still never pops, animates, forwards progress or changes route state.
Removal clears the fixture reference before calling AndroidX because removal can
synchronously invoke cancellation; this prevents reentrant duplicate cleanup.

The six explicitly selected device tests pass on the same API 36 gesture emulator
(53.601 seconds). Both acknowledgement-during-held-gesture variants now assert:
guard retained at acknowledgement, exactly one removal at cancellation/invocation,
unchanged stack and settlement count, and a subsequent fresh gesture handled by
FragmentManager normally. The prior four regression tests also pass.

Observed commit-boundary order:

```text
11:22:30.269 guard-retain ack-active
11:22:30.281 guard-consume
11:22:30.282 guard-remove ack-terminal
11:22:31.093 page-start guard-page-0 / guard-page-1 (fresh gesture)
```

The cancellation variant records retain → progress → cancel → removal, without
an intervening FragmentManager pop. See [rerun results](retained-instrumentation.txt)
and [complete rerun callbacks](retained-native-callbacks.log). Add
`acknowledgementDuringCancelledGesture` to the five-method reproduction selection.
Build and `git diff --check` pass; the temporary keyboard setting was restored.

Deferred: actual Dart acknowledgement/result delivery, real hot restart,
predictive IME variants, physical three-button mode, and visual acceptance remain
as qualified in the matrix. Not admitted by this amendment: guarding accepted
transitions in progress or cancelled-transition acknowledgement windows. The
existing production cancellation-overlap negative control is therefore still
unresolved; these six passing tests do not clear the entire production gate.
