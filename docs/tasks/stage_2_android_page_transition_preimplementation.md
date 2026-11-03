> Repository tooling update (2026-11-03): executable replacements are in `tool/evidence/`. See [tooling instructions](../../tool/evidence/README.md) and the complete old-to-new command inventory. Historical measurements remain unchanged. Capture recipes require explicit targets and fresh output paths.

# Android page transition with predictive back — pre-implementation record

## Status (keep current; history below)

- **Phase:** 1 complete as far as available devices allow. **Stopped for owner
  approval** of the proposed ADR-0023 amendment below. No production code changed.
- **Branch:** `phase/15-android-page-transition`, cut from local
  `phase/15-theme-adaptive-design` at `ddc8766` (that branch has no remote).
- **Recommendation:** Option A — FragmentManager-seeked **Animators** that
  describe the AOSP activity open/close transition for the running API level,
  with `hide()`/`show()` so the revealed page participates.
- **Evidence obtained:** API 37 emulator (Pixel 9 Pro Fold AVD, gesture
  navigation), all five probe variants, recordings and per-frame samples in
  [`stage_2_android_page_transition_evidence/fold-api37/`](stage_2_android_page_transition_evidence/fold-api37/).
- **Evidence still required (step 4 not fully met):**
  - SM-F946N (API 36): **cannot be met.** The owner does not own the device and
    will not have it again (2026-10-20). Its replacement in step 4 and the
    Phase 2 acceptance recordings needs an owner decision;
  - an API 34 or 35 target: no system image installed; download awaits owner
    approval;
  - an API 36 emulator on an owner-approved AVD (the only installed API 36 AVD
    is one the owner asked not to be used).
- **Owner visual acceptance:** not requested yet (Phase 2 gate).
- **Phase 2 prerequisites (owner addendum, 2026-10-20): NOT MET.** Phase 2 must
  not start until both hold:
  - Phase 15 AppBar acceptance is not complete on both platforms. The AppBar
    record's header still reads BLOCKED; its Android public acceptance is
    recorded as incomplete; the 2026-10-20 iOS entry removes the edge-swipe
    blocker but leaves owner visual acceptance open.
  - `phase/15-theme-adaptive-design` has no remote branch. Its commits reach
    GitHub only as ancestors of this task branch.
- **Readiness constraint (addendum item 3):** `hide()`/`show()` needs no edit to
  preparation, readiness, content-ready, DRAWABLE or settlement ordering code.
  It does change two conditions those mechanisms rely on for a covered page
  (staged-publication drawability and route metrics while `GONE`; see §3).
  Per the addendum these are reported as input to the navigation readiness
  architecture review before Phase 16 and are not fixed in this task.
- **Production code changed:** none.

## Task

Owner request of 2026-10-20 in the project thread *Android predictive back
transition*. Pushing a page today uses `FragmentTransaction.TRANSIT_FRAGMENT_OPEN`
in `NativelyPageNavigation.prepare`. During predictive back the top page fades
in place and the revealed page does not move. Owner decisions already made:

- Android in-app page transitions are framework-chosen; only Activity-to-Activity
  transitions belong to the platform.
- Natively follows Google's current AOSP default page transition per running
  Android version, not any OEM's.
- Activity-per-page is out of scope (separate future probe).

Non-goals: Activity-per-page; custom or Dart-driven animation; OEM imitation;
iOS; public Dart API change. API fidelity: not applicable (no Flutter-like public
API is added or changed; `PageRoute` gains no transition parameter).

## 1. Google's AOSP default page transition, API 33-37

Primary source: `frameworks/base/core/res/res/anim/activity_{open,close}_{enter,exit}.xml`
on `android.googlesource.com`, branches `android13-release` through
`android17-release` and `main`, fetched 2026-10-20. Files are byte-identical
within each group below.

| Resource | API 33-34 (`android13/14-release`) | API 35-37 (`android15/16/16-qpr2/17-release`, `main`) |
| --- | --- | --- |
| `activity_open_enter` (incoming, push) | translateX +10% → 0, 450 ms, `fast_out_extra_slow_in`; alpha 0 → 1 linear, start 50 ms, 83 ms; `extend` left 10% | same, distance **96dp** |
| `activity_open_exit` (outgoing, push) | translateX 0 → −10%, 450 ms, `fast_out_extra_slow_in`; alpha held at 1 for 450 ms; `extend` right 10% | same, **−96dp** |
| `activity_close_enter` (revealed, pop) | translateX −10% → 0, 450 ms, `fast_out_extra_slow_in`; alpha held at 1 | same, **−96dp** |
| `activity_close_exit` (outgoing, pop) | translateX 0 → +10%, 450 ms, `fast_out_extra_slow_in`; alpha 1 → 0 linear, start 35 ms, 83 ms; `extend` left 10% | same, **+96dp** |

`fast_out_extra_slow_in` = `M 0,0 C 0.05,0 0.133333,0.06 0.166666,0.4 C 0.208333,0.82 0.25,1 1,1`
(`core/res/res/interpolator/fast_out_extra_slow_in.xml`). Material 3's
`m3_sys_motion_easing_emphasized` uses the same path.

The owner's reference point is verified and dated: react-native-screens
`android/src/main/res/v33/anim-v33/rns_default_enter_in.xml` and
`rns_default_exit_out.xml` copy the **API 33-34** files (10%, 450 ms, 50/83 ms
fade). They do not carry the API 35 change to 96dp, and they are view
`Animation`s, which FragmentManager cannot seek.

### Google's predictive back for activities is a different animation

Since Android 15, opted-in apps get the system cross-activity predictive back
animation by default (developer.android.com, *Add support for the predictive
back gesture*). It is not the close animation scrubbed by the finger. It lives
in WindowManager Shell `DefaultCrossActivityBackAnimation.kt` /
`CrossActivityBackAnimation.kt` (`android15/16/17-release`): during the gesture
the closing window scales to 0.9 (`MAX_SCALE`) with window-corner rounding and a
scrim (`MAX_SCRIM_ALPHA_LIGHT` 0.2, dark 0.8), the entering window starts 96dp
left (`cross_activity_back_entering_start_offset`) at the same scale; after
commit, a 450 ms `EMPHASIZED` animation finishes it with the closing window
fading out. Button back uses `activity_close_*`.

No AndroidX or Material public API runs that animation for Fragments. Imitating
it with Natively-authored animators would be Natively-owned imitation of a
system animation, which ADR-0023 forbids. It is recorded here as a known
difference, not a target.

### Fragment default today

`TRANSIT_FRAGMENT_OPEN` maps to AndroidX `R.animator.fragment_open_*` /
`fragment_close_*` (`FragmentAnim.java`, androidx-main; resources verified in the
resolved `fragment-1.8.9.aar`): scale 0.85/1.15/1.1/0.9 ↔ 1.0 over 300 ms plus a
50 ms fade. That is the Android 10 activity zoom. Because the previous page is
not part of the transaction, only the top page animates. This matches the owner's
recording and the probe's `legacy` variant.

## 2. Seekable public transitions evaluated

AndroidX documentation (*Animate between fragments*, *Add support for predictive
back animations in Views*): predictive fragment animations require Fragment
1.7+ and Transition 1.5+, and run only on Android 14+. `Animator` and AndroidX
`Transition` are supported; view `Animation` and framework transitions are not.
`DefaultSpecialEffectsController.AnimatorEffect` seeks an `AnimatorSet` with
`setCurrentPlayTime(progress × totalDuration)` on API 34+, reverses it on
cancel and `start()`s it from the current time on commit. `TransitionEffect`
seeks only when every transition reports `isSeekingSupported`.

Natively's resolved versions (ADR-0023 matrix): Activity 1.10.1, Fragment 1.8.9,
Transition 1.5.1, Material 1.13.0. All support this.

| Candidate | Match to AOSP | Probe result (Fold, API 37) |
| --- | --- | --- |
| **A. AOSP spec as Animators** (`setCustomAnimations` slots + `Fragment.onCreateAnimator`) | Exact translation distances, durations, easing and fade windows per API level. Missing only `extend` (edge fill). | Push, predictive cancel, predictive commit, button back and back during an in-flight push all settle correctly. Both pages move during the swipe. |
| B. `MaterialSharedAxis(X)` stock | Different: 30dp slide, fade-through (both pages fade), duration/easing from theme (M3: 450 ms emphasized; non-M3 themes fall back). | First swipe scrubs. **After a cancelled swipe the hidden page is left `VISIBLE`** while `isHidden()` is true, and **the next swipe does not scrub at all**; the pop only animates after release. During the fade-through scrub both pages are near-transparent around 30% progress and the container shows through. |
| B′. `MaterialSharedAxis(X)` tuned (96dp, 450 ms, `fast_out_extra_slow_in`) | Closer distance/timing, still fade-through. | Same defect as B. |
| C. `Slide` + `Fade` (androidx.transition) | Full-width slide, not AOSP. | Same defect as B. |
| D. Fragment default (`TRANSIT_FRAGMENT_OPEN`, today) | Android 10 zoom, not AOSP. | Top page fades in place; revealed page never moves. |

A is the only candidate that matches the AOSP specification and survives
cancel-then-commit. B, B′ and C are rejected on evidence, not taste.

### Differences of option A from AOSP that remain

1. **No `extend`.** `ExtendAnimation` fills the uncovered strip with edge
   pixels; Animators cannot. Once the outgoing page has faded, the revealed page
   (still up to 96dp left of its resting position) exposes a strip of whatever
   is behind it at the right edge. In the probe it is the black container
   ([`aosp-commit-step8.png`](stage_2_android_page_transition_evidence/fold-api37/aosp-commit-step8.png)).
   In Natively it would be the Navigator owner container. Phase 2 should give that
   container the theme `android:colorBackground` (the route viewport already uses
   it). Pixel-identical edge extension is not promised.
2. **Front-loaded scrub.** The AOSP curve is designed for 450 ms playback. Scrubbed
   linearly by gesture progress, the outgoing page is fully transparent and ~84%
   translated at progress ≈ 0.30; the rest of the swipe mostly finishes the
   revealed page's last ~15dp. Commit and cancel then settle smoothly from where
   the finger left them.
3. **Gesture phase is not the system's cross-activity animation** (§1). OEM
   transitions such as One UI's are not promised.
4. **Back during an in-flight push** ends the push animator and reverses from its
   end state: one frame jumps to the settled push before the pop animates
   (`inflight#4` in [`sampled-motion.txt`](stage_2_android_page_transition_evidence/fold-api37/sampled-motion.txt)).
   This is FragmentManager behaviour; Natively must not paper over it.

## 3. Letting the revealed page participate: minimum change

Today a push is `setMaxLifecycle(previous, STARTED)` + `setCoveredByPresentation(true)`
+ `add(incoming)`. The previous page has no operation in the transaction, so
FragmentManager gives it no animator and its pop gives it none either.

**Minimum change:** for a page push (`kind 0` over `kind 0`), add `hide(previous)`
to the same transaction. Popping that back-stack record then performs
`show(previous)` with the `popEnter` slot. Nothing else is required to make
both pages move. Modal (`kind 1`) and sheet (`kind 2`) pushes keep `add`
without `hide`, because the presenter must stay drawn beneath a modal and sheet.

Effects, from code reading plus the probe:

| Concern | Effect of `hide(previous)` | New mechanism? |
| --- | --- | --- |
| Preparation / postponed entry | The push is already postponed by the incoming `NativelyRouteFragment` (`postponeEnterTransition`). A postponed transaction holds **all** its operations, so `hide` waits with it; the previous page stays visible until `startPostponedEnterTransition`. | No |
| Rollback of failed preparation | Option C (2026-10-13 amendment) requires the previous page restored and the restoration observed. I did not trace Android's restoration path in Phase 1. If it reverses the push record, the reverse of `hide` is `show`, so the previous page comes back through the pop Animators. If preparation never released its postponed entry, the hide never reached the screen. Phase 2 needs a test that the restored page ends `VISIBLE`, untranslated, opaque and observed. | No (to verify) |
| Content readiness and DRAWABLE proof | `isStagedDrawable` concerns the incoming route, which is unaffected. A staged publication **inside a covered page** would now be `GONE`; its candidate stays layout-requested and the host's existing candidate pre-draw observer keeps reporting not drawable until the page is shown. Publication then completes on reveal. No new observer. Needs a Phase 2 test. | No |
| Route metrics while covered | A `GONE` page is not measured or laid out. After rotation/resize while covered, its first revealed frame may draw stale geometry before the pre-draw metrics publish relayouts it. Today a covered page stays `VISIBLE` and relayouts underneath. **This is the one material risk.** Phase 2 must test rotate-while-covered then predictive back; if a stale frame is visible, stop and report. | No (if it fails: stop) |
| `postponeEnterTransition` on the revealed page | Not used for pops; unchanged. | No |
| Settlement observation | `observedPresentation` needs only an attached view, which a hidden Fragment keeps. `top.isResumed` and back-stack counts are unchanged. The existing `exiting?.isHidden` branch in `onBackStackChanged` belongs to staged reconciliation records and does not fire for ordinary push records (exiting page is removed, not hidden). | No |
| Temporary back guard | Unchanged. It is installed only after FragmentManager's terminal outcome. | No |
| Sheets and modals | Unchanged (no `hide`). A page under a modal/sheet is never hidden. | No |
| Multi-page reconciliation (`applyReconciliation`) | Already uses `hide`/`show`. Its records `show(incoming)` without hiding the predecessor, so their pops would still not move the revealed page. Phase 2 should use the same animator slots and `hide(predecessor)` there for consistency. | No |
| Nested Navigators (`NativelyNavigatorOwnerFragment`) | Owners are added to the Activity's FragmentManager inside the parent page's view. Hiding a parent page hides its nested owner's views with it; nested pops are only primary when the parent page is committed top. Needs the requested nested-pop test. | No |
| State restoration | FragmentManager saves `mHidden`. Restored route Fragments are inert placeholders removed by session teardown; hidden state adds nothing. | No |
| Back during in-flight push | Existing code faults the transaction if a FragmentManager pop starts while a Natively push is not in phase 1 (`onBackStackChangeStarted`). That predates this change; the longer 450 ms window makes it easier to hit. Phase 2's required test will show whether it is a defect. | Not decided here |

Conclusion: option A needs **no new owner, scheduler, retry loop, ABI change or
mutation opcode**, and no edit to preparation, readiness, content-ready, DRAWABLE
or settlement ordering. FragmentManager remains the sole owner of playback,
seeking, cancel and commit. The stale-geometry-on-reveal risk is the stop
condition for Phase 2.

### Input to the navigation readiness architecture review (before Phase 16)

Under the owner's 2026-10-20 addendum, these are reported, not fixed here:

1. **Covered pages stop being drawn.** Today a covered page stays `VISIBLE`
   beneath the top page, so its route metrics, relayout and any staged
   publication inside it keep running as if on screen. With `hide()` the page
   is `GONE`: Android skips its measure/layout, the existing candidate pre-draw
   observer reports a staged publication inside it as not drawable until it is
   shown, and its metrics refresh only once it is shown again. The ordering code
   is unchanged, but the review should decide whether "covered" is a readiness
   state the protocol models explicitly or one it relies on the page staying
   drawn to avoid.
2. **Reveal can race relayout.** A page revealed by a pop after a geometry change
   while covered gets fresh metrics in its first pre-draw, and the released-route
   listener does not veto that frame. Whether a stale frame is visible is
   unmeasured. If Phase 2 shows one, the fix belongs to the review, not to a new
   guard in this task.
3. **Back during an in-flight push** faults the transaction in
   `onBackStackChangeStarted` when the Natively push is not in phase 1. That
   predates this task and is independent of the transition choice.

## 4. Disposable probe

Code (disposable, outside production):

- `tool/native_navigation_probe/android/src/main/java/com/natively/probe/PageTransitionProbeActivity.java`
- `tool/native_navigation_probe/android/src/androidTest/java/com/natively/probe/PageTransitionTest.java`
- `tool/native_navigation_probe/android/src/main/res/animator/probe_*.xml` (slot markers)
- `tool/native_navigation_probe/run_page_transition_probe.sh SERIAL OUT [variants]`
  records the screen and pulls logs/screenshots;
  `dart run tool/native_navigation_probe/summarize_page_transition_probe.dart LOG_DIR` prints the sampled-motion tables.

Each variant pushes page 1 over page 0, then injects real touchscreen edge swipes
(12 steps to 54% width) through UiAutomation: a cancelled swipe, a committed
swipe, a button back, and a button back four frames into a push. Both pages'
`translationX`, `alpha`, visibility and `isHidden()` are sampled every step and
every frame of each settle.

Results, API 37, Pixel 9 Pro Fold AVD (1080×2424, gesture navigation):

| Variant | Instrumented result | Notes |
| --- | --- | --- |
| legacy | PASS | Reproduces the owner's report: top alpha 1 → 0 by progress ≈ 0.4, translation 0; revealed page static. |
| **aosp** | **PASS** | progress 0.11: top +11.6dp α0.82, revealed −84.4dp. 0.30: top +80.8dp α0, revealed −15.2dp. Commit settles to 0 in ~12 frames; cancel reverses and re-hides the page (`GONE`). |
| sharedAxis | FAIL | Hidden page `VISIBLE` after cancel; commit swipe not scrubbed. |
| sharedAxisTuned | FAIL | Same. |
| slideFade | FAIL | Same. |

Full logs, screenshots at steps 4/8/12 and screen recordings per variant are in
[`fold-api37/`](stage_2_android_page_transition_evidence/fold-api37/). Earlier
runs on two other AVDs are not kept as evidence because the owner asked that
those AVDs not be used; their numbers matched these.

Not yet run: API 34/35 and API 36 emulators. The SM-F946N run is not possible (owner no longer has the device). On API 33 and below
FragmentManager does not seek; ordinary back and push still run the same
Animators by time, and the predictive gesture is not offered for fragments.

## Proposed ADR-0023 amendment (awaiting owner approval)

> ### Android page transition — proposed 2026-10-20
>
> Android in-app page transitions are framework-chosen; the Android platform
> owns only Activity-to-Activity transitions. Natively follows Google's AOSP
> default activity open/close transition for the running Android version
> (`activity_{open,close}_{enter,exit}`: API 33-34 translate 10% of the
> container width, API 35+ 96dp; 450 ms `fast_out_extra_slow_in`; the AOSP fade
> windows). OEM transitions and the system cross-activity predictive back
> animation are not promised. Activity-per-page remains deferred.
>
> The transition is expressed as `Animator`s supplied through the public
> `FragmentTransaction.setCustomAnimations` slots and `Fragment.onCreateAnimator`.
> FragmentManager owns playback, predictive seeking on API 34+, cancellation and
> commit. Natively never drives, forwards or infers gesture progress. View
> `Animation`s and framework transitions are not used because they cannot be seeked.
>
> A page push over a page adds `hide(previous)` to the same back-stack record so
> the revealed page participates on pop. Modal and sheet presentation, the
> preparation handshake, postponed entry, settlement, acknowledgement and the
> temporary back guard are unchanged. A covered page is `GONE` rather than
> drawn beneath; its first revealed frame must not use stale route geometry.
>
> The main activity of the application template and example apps declares
> `android:enableOnBackInvokedCallback="true"` so Android 13-15 deliver
> predictive back.

## Phase 2 plan (only after approval)

1. `NativelyRouteFragment.onCreateAnimator`: build the four AOSP Animators for
   the four slot markers (distance from the Navigator container width on API
   33-34, 96dp on 35+). The 96dp variants could be plain `animator-v35` XML; the
   10% variant needs container width, so code is used for both to keep one path.
2. `NativelyPageNavigation.prepare` (page push) and `applyReconciliation`
   (page records): `setCustomAnimations(...)` + `hide(previous)`; remove
   `TRANSIT_FRAGMENT_OPEN`. Modal `Slide(BOTTOM)` and sheets unchanged.
3. Navigator owner container background = theme `colorBackground`.
4. `android:enableOnBackInvokedCallback="true"` on the template's and examples'
   main activities.
5. Tests: predictive cancel/commit, back during in-flight push, failed-preparation
   rollback, nested Navigator pop, publication inside a covered page,
   rotate-while-covered then reveal. Existing Dart, Android unit and native
   navigation suites.
6. Recordings on the owner-chosen replacement for the SM-F946N and API 34/35 into this evidence directory; record the
   decision in ADR-0023; owner visual acceptance.

## Report

```text
Existing abstractions inspected:
- NativelyPageNavigation (push/pop/reconciliation, back observer, guard)
- NativelyRouteFragment (postponed entry, metrics, readiness, drawability)
- NativelyNavigatorOwnerFragment, NativelyAndroidHost publication drawability
  and primary-navigation selection
- AndroidX FragmentManager special effects (Animator/Transition seeking)
- tool/native_navigation_probe (PageGuardProbe already uses hide())
Reason a new abstraction is necessary:
- None. Animators are handed to FragmentManager through existing public slots.

Ownership analysis:
- Dart owns: logical stack, transactions, acknowledgement. Unchanged.
- Natively owns: choosing the transition description and hide/show in the
  record it already builds.
- Native platform owns: playback, seeking, cancel/commit, visibility, gesture.
Platform requirement being satisfied: FragmentManager seeks only Animators and
AndroidX Transitions, and animates only Fragments that have an operation in the
popped record.
Why existing ownership is insufficient: the revealed page has no operation in
the record, and TRANSIT_FRAGMENT_OPEN is AndroidX's Android 10 zoom.

Flutter API verified: not applicable (no public API change).
Architecture change: ADR-0023 amendment above (native interaction/visual
ownership clarification); no ABI, dependency or threading change.
```
