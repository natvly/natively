# General runtime performance — Chat on Android

Date: 3 December 2026. The Android run reproduced and fixed a framework crash on
page entry. The complete performance matrix remains open.

[Compact Android measurements](android-evidence.json) and
[crash and test excerpts](android-validation.txt). The
[Android follow-up](android-followup.txt) contains startup samples,
mouse-thumb observations and frame classifications. The
[Android stock mouse comparison](android-mouse-scrollbar-proposal.md) documents
the tested candidate and proposed scope. Its
[compact observations](android-native-mouse-and-frame-owners.txt) also contain
the native frame attribution and paired touchscreen checks.
The [Android fling measurements](android-fling-evidence.csv) cover movement
through rest and include presentation timing for complete FrameTimeline windows.
The [Android startup measurements](android-startup-visual.csv) distinguish
visible content, a retained task returning to the foreground, and Activity
recreation in a live process.
The [matched warm-recreation measurements](android-warm-owner-visual.csv)
compare the original launcher behavior with teardown scoped to the outgoing
Activity. The [lifecycle and interaction evidence](android-warm-owner-lifecycle.txt)
includes both Android teardown orders and the row activation results.
The [page and tab switching measurements](android-switching-frames.csv) pair
Android input and selection events with captured app frames.
The [Android Back ownership observations](android-switching-back-owner.txt)
record the native stack, primary Fragment and active app around each key event.
The [stock AndroidX comparison](android-back-stock-comparison.csv) adds
matched lifecycle states and Android System UI gesture evidence.

## Scope

Exercise the Chat example through public entry points: ordinary and fast
scrolling, flings through deceleration, native scrollbar dragging in both
directions, rapid page/tab switching, cold launch to first usable content,
and warm launch. Reproduce bottlenecks, attribute them to their owners,
then compare framework fixes under matched conditions.

## Environment and blockers

- Branch: `phase/15-theme-adaptive-design`; HEAD at preflight:
  `006b0eb094311985a4c5aa4fdc9d1b8aef1575d8`.
- Extensive pre-existing tracked and untracked changes include framework,
  native hosts, and authored Chat code. HEAD alone does not identify the
  current application or framework build. Existing changes were preserved.
- Initial free space was **3.7 GiB**. Android measurements resumed after
  cleanup restored **42 GiB**.
- Existing booted simulators: iPhone 18 Pro Max / iOS 27.0
  (`394B2939-328F-412D-9199-74C45E9164E6`) and iPhone Duo / iOS 27.1
  (`F7B67BFE-32ED-4015-ABBD-50C954A8C70F`). Existing Android target:
  `emulator-5554`, `sdk_gphone16k_arm64`. No devices created.
- The Pro Max has an active editor debug adapter and Natively/Flutter Zero
  Chat run session. That session was not interrupted or driven. Chat's
  README identifies the Pro Max and emulator-5554 as approved targets;
  availability alone does not establish authorization for another target.
- Available shell Dart is **3.13.5**, rather than canonical **3.13.2**.
  Results below are local diagnostic checks, not the canonical CI gate.
- Android ran on the Pixel 10 Pro AVD, API 37 (Android 17), ARM64, at 1280 × 2856 and nominal
  60 Hz. Both APKs used Chat's public `lib/main.dart` and the managed Flutter
  Zero profile build. Baseline SHA-1 `100590c9786e299b2e1d780e70d5ba4800eda515`.
  Fixed APK SHA-1 `080f08bb90120eb41b71c4751b65e189139083eb`. Authored Dart
  files matched their pre-fix hashes. APK entry CRCs matched except for the
  dex entry containing the Android host. The first profile build refreshed
  the generated Chat dependency lockfile. The fixed build used `--no-pub`.

## Checks completed

17 tests passed:

```sh
dart test packages/natively_engine/test/performance_invariants_test.dart test/unit/chat_message_rows_test.dart --reporter expanded
```

16 tests passed:

```sh
dart test packages/natively_widgets/test/variable_extent_scroll_stability_test.dart packages/natively_widgets/test/lazy_back_scroll_overlap_test.dart packages/natively_widgets/test/scrollbar_test.dart packages/natively_layout/test/scroll_layout_test.dart --reporter expanded
```

These establish scoped deterministic behavior, not actual input delivery,
presented frames, hitches, deceleration, native indicator engagement, or
startup latency. The earlier button lookup benchmark does not cover these
runtime scenarios either.

## Existing fixtures and owners inspected

Existing abstractions inspected:
- `benchmark/README.md` and `benchmark/lazy_scrolling_benchmark.dart`:
  synthetic framework work and operation counts; no compositor/input evidence.
- Engine performance invariants: incremental materialization/diff and clean
  invalidation behavior.
- Existing variable-extent, reverse-scroll, scrollbar and layout tests.
- Chat's external 1,000-message fixture and row-preparation test.
- Chat's public main/router, Chats tab and remote user repository.

Reason a new abstraction is necessary:
- None. The fix uses the existing Android AppBar host, retained slot and
  AppCompat action-menu presenter.

Current Chat differs from its README's local-only description: the Chats tab
requests 200 users from `randomuser.me` and loads remote avatars. The request
has a 20-second timeout and no fixed result seed. First usable list content
therefore includes external data latency. Preserve authored code; measure
first usable shell and first usable populated content separately, recording
network/cache state. Do not attribute the entire interval to framework startup.

## Android page opening

The older installed debug build showed a blank screen due to an unsupported
Android button shape in the Profile tab. A fresh profile build reached the
populated list from current application source. In that baseline, tapping a
visible chat row crashed twice, once after rapid tab switching and once from a
fresh launch. `ActionMenuView.onMeasure` received a `Toolbar.LayoutParams` for
one of its children. The Android native host had installed those params again
while applying an unrelated commit to an already-attached slot.

- Dart owns the preferred extent and descendant frames. `NativelyAndroidHost`
  owns the registration and association of the retained slot. AppCompat owns
  action-menu placement and its child's layout parameters.
- The detached slot gets the initial wrap-content parameters. An attached slot
  keeps its current parent's parameters. This preserves native placement and
  removes an unconditional layout-parameter write without changing the public
  API, ABI, native identity or navigation ownership.
- The native regression is red on the baseline and green with the fix. It
  exercises a passive action, a subsequent commit and a second native layout.
  Across the broader 151-test run, 150 passed and the large-title application
  menu test failed at the assertion that its visible trigger opens a menu.
  Its baseline status was not established in this run.
- On the rebuilt app the same public row tap opened the conversation and the
  back key returned to the list in three verified cycles. No first-open speedup
  can be calculated because the baseline did not reach conversation content.

## Android startup and switching

Cold runs verified process absence before launch and a new PID afterward. The
three Android Activity launch times were **830, 917, 851 ms** on baseline and
**938, 949, 920 ms** after the fix. The first successful accessibility checks
that showed both the shell and populated rows were **4.56–4.66 s** and
**4.64–5.00 s** respectively. These are upper bounds from an idle-waiting UI
snapshot. The snapshot does not resolve the first usable shell and first
populated content as different timestamps. Network results and timing varied.

Warm foregrounding moved the running task from Home to the front with the same
PID and retained populated content. Activity Manager wait times were **49, 35,
30 ms** and **43, 21, 29 ms**. The first accessibility verification was about
**2.1 s** in all six trials, including the UI snapshot wait. No first usable
frame or startup speedup is inferred from those values.

Ten rapid tab selections were recorded by native accessibility in the requested
order, ending on Chats on both builds. The burst samples reported 3/83 and 7/86
Android janky frames. A separate pair with SurfaceFlinger presentation logging
is in the compact evidence. The fixed build also accepted three conversation
row clicks about 1.4 s apart in a tight open/back sequence, survived, and returned
to Chats. Separate paced checks verified each opened and closed screen.

## Android scrolling

Three trials per direction and speed on each APK used the same screen region
and ADB touchscreen input. The ordinary swipe lasted 800 ms, the fast swipe
250 ms, and the fling input 100 ms. Every trial changed the visible row set.
Frame counters continued advancing after input release. The captures include
3.5 seconds after release and the final counts were already stable at that
point. The fling samples had presentations about 2.5 seconds after release.
The accessibility observer also emitted a scroll event shortly after release
in each direction on both builds. It reported one sample per gesture, which
cannot reconstruct the native velocity or pinpoint when deceleration stopped.

Each cell is the median of three trials. The presentation columns summarize
the available SurfaceFlinger layer records. The layer history retained about
64 samples and could truncate these runs. A presentation gap means consecutive
records are more than 1.5 refresh intervals apart. Some gaps can be app idle
time. Android's `gfxinfo` jank count uses a separate classification.

| Swipe | Rendered / janky, baseline → fixed | App frame p95 ms, baseline → fixed | Available presents, baseline → fixed | Available presentation gaps, baseline → fixed |
|---|---:|---:|---:|---:|
| Ordinary up | 71 / 19 → 73 / 15 | 29 → 26 | 63 → 63 | 18 → 14 |
| Ordinary down | 66 / 22 → 71 / 17 | 28 → 26 | 63 → 62 | 20 → 26 |
| Fast up | 86 / 7 → 87 / 6 | 32 → 32 | 63 → 63 | 4 → 11 |
| Fast down | 87 / 6 → 85 / 8 | 31 → 34 | 63 → 63 | 4 → 13 |
| Fling up | 131 / 10 → 132 / 9 | 32 → 31 | 63 → 64 | 18 → 2 |
| Fling down | 132 / 7 → 132 / 6 | 31 → 28 | 63 → 63 | 19 → 1 |

The directions and metrics disagree about the size and direction of the
changes. The app fetched different live users and avatars across processes.
The AppBar repair has a repeatable correctness result, and these timings do
not establish a scrolling speedup or regression.

The baseline sampled 477 CPU stacks from Android while repeating list swipes.
Inclusive samples included 9.85% in `applyCommittedCommands`, 3.14% in
`applyProperty`, and 2.52% in `makeConfiguredButton`. The last two can overlap
with callers. The Android RenderThread appeared in 30.82% of all sampled
stacks. First-party Dart AOT symbols were unavailable in Simpleperf, and the
managed profile VM explicitly reported that its CPU profiler was disabled.
These measurements identify owners for further attribution. They do not isolate
the specific work causing scrolling hitches.

## Android follow-up on the fixed APK

An external UiAutomation driver polled the public accessibility tree from an
independent process. It timed launch request to a visible, clickable Search
chats field and separately to a visible, clickable populated row. The cold
process was absent at start. Warm launches retained the PID. Across five cold
runs, the median last-missing to first-observed interval was **2.12–2.31 s**
for the shell and **2.19–2.70 s** for populated content. Across five warm
runs it was **60–177 ms** for retained populated content. These accessible
readiness brackets include the polling cost and live network data on cold
starts. They do not time the exact display presentation or provide a baseline
comparison under this new method.

The primary-button mouse driver found the real scrollbar thumb from screen
pixels before each of four rapid alternating drags. During the held gesture,
the thumb consistently moved 5–6 pixels **opposite** the requested 180-pixel
stroke. The inputs were accepted, but behaved as content swipes. Stock AOSP
`ViewGroup.onInterceptTouchEvent` lets the platform take a mouse-down on a
thumb, while `NativelyScrollView` overrides that method and doesn't call its
superclass. This points to a possible native dispatch repair. Supporting the
mouse interaction and its lazy-range behavior is scope pending with the
coordinator. No implementation claiming thumb engagement was timed.

A two-direction ordinary scroll Perfetto capture recorded **147 frame timeline
entries**. There were 4 app deadline misses, 13 display HAL late presentations,
105 on-time presentations classified as buffer stuffing, 20 early prediction
errors, 4 unspecified non-animating presents, and 1 unclassified ordinary
on-time present. The two longest app misses spent **24.19 ms** and **20.55 ms**
in the main thread's animation phase, with about 3.1 ms each in traversal.
The trace shows where to look next, but combines several callbacks within that
phase and does not assign the main-thread cost to one framework function.
The raw trace and captures were deleted and the external driver uninstalled.

## Android stock mouse comparison and frame attribution

Stock Android and the disposable Chat candidate both moved the thumb with a
primary-button mouse drag. The candidate deferred to `ViewGroup`'s native
interception and made no other source change. It reached both actual native
endpoints, left its offset stable when cancelled, and accepted the next grab.
The fixed profile baseline moved the thumb in the opposite direction. Chat
continued to expose rows at the held destination in the sampled long jumps. The
candidate's touchscreen checks also moved the list on every ordinary swipe,
fast swipe and fling. Performance parity for the touchscreen flings remains
unverified. The single paired comparison had materially different durations.

Additional Perfetto slices in a separate diagnostic build connect the longest
ordinary scroll hitch to the production mutation owner. Of the **31.23 ms**
main-thread frame, **26.25 ms** was in frame dispatch, **21.75 ms** in the
native commit, and **11.70 ms** in its command application. The next-longest
app miss spent **15.95 ms** of **25.83 ms** in the native commit. Five traced
commits spent **31.47 ms** in command application and **19.23 ms** in detached
control preparation combined across the capture. These slices identify the
contributing work. They are inclusive and must not be added to their callers.

In a separate opcode trace, one missed frame spent **10.64 ms** creating 15
nodes and **2.75 ms** applying properties. A further trace split creation by
type. Five `NativeListTile` creations took **15.37 ms** combined, versus
**0.63 ms** for the other 20 node creations. The current Android row factory
inflates a Material row and its trailing action even for Chat rows with no
trailing button. This identifies the row constructor as the next candidate for
a controlled ablation. It does not establish how much the trailing button,
the separately constructed default card, or other row setup contributes.

In the disposable mouse candidate's trace, the two long, engaged scrubs had
**8/10** and **6/10** app deadline misses in their tagged input windows. The
driver used synchronous event injection, and those windows lasted **1.34 s**
and **0.73 s**. This demonstrates remaining load on cold-range scrubs and is
not a human-gesture latency measurement or a comparison to the baseline's
content swipes.

## Android ListTile construction

The [controlled ListTile comparison](android-listtile-evidence.txt) tested each
cost separately before editing the Android host. Sixty constructor samples per
arm used one emulator process. Eighteen runtime trials rotated the arm order
within one unchanged Chat process and used the same list, preconditioning and
confirmed starting rows at offset zero. Each arm had three ordinary and three
fast touchscreen scrolls. Final offsets varied with the input timing.

| Host construction | Constructor median / p95 | Ordinary construction per created row | Fast construction per created row | App deadline misses, ordinary / fast |
|---|---:|---:|---:|---:|
| Baseline | 2.59 / 3.68 ms | 2.86 ms | 2.51 ms | 13 / 15 |
| Accessory inflated on demand | 1.95 / 2.66 ms | 1.83 ms | 2.01 ms | 12 / 18 |
| Default card color read from style | 2.27 / 4.12 ms | 2.39 ms | 2.07 ms | 4 / 12 |

Construction per row divides the summed trace time by the count of native row
factory invocations. The two isolated changes reduced row construction in
both scrolling speeds. Individual frame outcomes varied. The traces do not
establish that either isolated change improves every scroll scenario.

The host now mounts the existing styled Material accessory on the first
descriptor that needs it. Subsequent change, hiding, and reactivation retain
that control and use the latest appearance and callback. Ordinary row color
uses the existing native state-list attribute, with construction of the stock
default card as a fallback if the themed attribute cannot be resolved. Grouped
rows still use the segmented selector. Both changes apply to the same native
factory used by fitting and mounting. They preserve public APIs, native interaction
ownership, the canonical row graph and wire records.

The targeted Android suite passed **18 tests** across API 27 and API 34.
The new late-accessory regression failed on baseline and passed after the fix.
The suite also verifies independent row and accessory activation, grouped card
appearance, accessibility label ownership, and retained style and slot changes.
All three ListTile measurement-wire regressions passed as well.

In a separate same-process comparison of the combined change, ordinary
construction fell from **3.17 to 1.45 ms per row** and fast construction from
**2.45 to 1.80 ms per row**. App deadline misses fell from **23 to 20** in
ordinary scrolls and **20 to 15** in fast scrolls. The six trials per arm used
the same confirmed starting rows and offset.

The production-equivalent pair removed the diagnostic switches and constructor
trace annotations. Both APKs have identical Dart AOT content. A resource-table
and native host change is expected from introducing the deferred native layout.
Each APK used six scrolls and rechecked its initial visible rows and offset
within its own process. Live list data varied between installs.

| Scroll | Presented frames, baseline → final | App deadline misses / frame entries, baseline → final |
|---|---:|---:|
| Ordinary | 245 → 249 | 21 / 249 → 13 / 254 |
| Fast | 225 → 239 | 35 / 229 → 19 / 244 |

No trace in this pair recorded a dropped frame. These emulator measurements
support faster native row construction and fewer app deadline misses in the
sampled flows. Hardware effects and full-frame smoothness remain unverified.
The final APK also completed three verified conversation open/back cycles and
all ten rapid tab selections. The optimized Android profile build remains
installed, and the temporary driver, copied build products and raw traces
were removed.

## Android fling deceleration

The optimized Android Chat profile handled three flings in each direction.
The temporary driver put the list at the same 20,000 px offset before each
trial and injected a 1,330 px touchscreen stroke through Android's input
dispatcher. The six input sequences took 102–103 ms from press to release.
A native scroll observer recorded each offset change against the same boot
clock as FrameTimeline. The driver and observer required no Chat source edits.

All six flings moved monotonically in the intended direction after release.
Distance fell across each of the three successive 250 ms windows starting
50 ms after release. After that 50 ms mark, the list traveled a further
6,374–12,314 px. The last offset change was 1.56–2.06 seconds after release,
followed by at least 1.55 seconds with no observed offset change.

Five traces span release through 50 ms after the last offset change. They
contain 495 presented frames, 51 classified as late, four app deadline
misses and no dropped frames. Across those five windows, 36 gaps between
consecutive presentations reached 25 ms, with a maximum of 51.4 ms. The
ring buffer lost the start of the first window, so that trial contributes
only motion evidence. The older local APK's Dart AOT differed from the
optimized build, so this run used the optimized build alone. It verifies
deceleration on the emulator and leaves the paired performance comparison
open. The driver APK and raw trace were removed after export.

## Android page and tab bursts

The optimized Chat APK, SHA-1 `d21de77e30a515d780220a5ea19cc5bbeef03a05`,
ran these flows on the API 37 emulator. All three captures used the same
process and live list. Input went through Android's touchscreen and Back
entry points. Accessibility supplied card clicks and tab selections. Screen
recording and OCR confirmed the destination heading or Chats search field in
the last available sample before the following input. The selection and the
visible pane matched in all ten rapid tab requests, including both visits to
Calls, where the screen heading is `Call Tab`, and the You tab, where it is
`Account`.

| Burst | Gesture and screen result | Presented app frames | App deadline misses | Dropped | Within-action presentation gaps of at least 25 ms |
|---|---|---:|---:|---:|---:|
| Tabs, requests 170–196 ms apart | 10/10 verified in order | 129 | 8 | 9 | 7 |
| Pages, Back 689–701 ms after each open request | 5/5 opened and 5/5 returned to Chats | 244 | 43 | 26 | 39 |
| Pages, first Back 392 ms after the open request | 1 card click verified, then Android Home | 32 | 8 | 4 | 7 |

The page-control open windows contained Android main-thread `doFrame` slices
of 92–138 ms at their longest, compared with at most 25 ms in the tab burst.
The page-control maximum gap between presentations was 64.1 ms. The tab
maximum was 35.7 ms. SurfaceFlinger supplies the frame counts while the
display recorder supplies screen verification. These measurements include
emulator and recording overhead. Frame gaps within an input window can include
intentional idle time. The traces identify slow page-opening frames at the
main-thread boundary. They do not attribute those slices to individual Dart
or native work.

The fast page attempt is a correctness result. The first row click registered,
and the last capture before Back still showed Chats. The same process remained
alive after Android Home appeared. Further inputs in that burst went to the
launcher and contribute no verified Chat page actions. Both completed page
controls and the fast tab sequence finished on the Chats list. This is
optimized-build evidence, with no matched speedup inferred from the one capture
per flow.

### Back during page opening

An external instrumentation APK read the real AndroidX back stack, primary
navigation Fragment and Back-dispatcher state, then sent the system Back key.
In three ownership trials, Back was sent 449–476 ms after the tap. Each had one
native back-stack entry, no primary navigation Fragment, and no enabled
application Back callback just before input. Android moved to Home and the
native entry remained. All six paired controls sent Back after 1,001–1,059 ms.
Each had a primary Navigator Fragment and an enabled callback. Each popped
the native entry and returned to Chats. An exploratory run around 700 ms had
mixed ownership and outcomes. The route's readiness varies, so these samples
do not establish a fixed delay. The keyboard Back results do not establish
predictive gesture behavior.

AndroidX enables delegation to a child back stack based on its primary
navigation Fragment. Natively's `refreshPrimaryNavigationOwner` derives the
ordinary candidate from committed route ownership. Android can already hold
a prepared entry while Natively still has only the initial committed route.
In that interval the host delegates to no child and Android owns the fallback
to Home. This agrees with the observed native state. The existing
post-settlement Back guard has a separate lifetime and cannot account for
the missing primary owner. [AndroidX FragmentManager source](https://android.googlesource.com/platform/frameworks/support/+/refs/heads/androidx-main/fragment/fragment/src/main/java/androidx/fragment/app/FragmentManager.java)
and [Natively's committed ownership contract](../../adr/0025-scoped-navigator-retirement.md).

Android owns callback dispatch, its fallback, and any accepted native page
interaction. Dart owns logical route admission and settlement. The Android
host chooses the FragmentManager delegate from that authority. A policy to
delegate Back earlier would have to specify what happens to the in-flight
push and demonstrate native key and predictive Back handling without a
competing callback. Earlier delegation is outside the current committed
ownership rule, so it remains an architecture decision. The instrumentation
APK and raw recordings were removed. No navigation code was changed.

### Stock AndroidX comparison

The disposable stock app used AndroidX Fragment 1.9.1 and Activity 1.10.1,
a parent Fragment selected as the Activity's primary navigation Fragment,
and a child FragmentManager using `TRANSIT_FRAGMENT_OPEN`. Chat used the
installed optimized profile APK. The same instrumentation driver sent real
keyboard Back events and touchscreen edge input on the same Android 17
emulator with gesture navigation enabled. A listener observed the two apps'
back-stack events without registering a competing Back callback. The driver
selected cases by observed stack and lifecycle state. The two apps have
different startup and rendering workloads, so elapsed time is descriptive.

The main matrix covered 18 cases, one per app, stage and input. For all
twelve gestures, System UI recorded the gesture target and whether it
committed. App-owned gestures additionally recorded FragmentManager progress
and commit or cancellation. In calibration, Android committed the gestures
that reversed direction and then released. The evidence records those as
completions. Verified cancellation used a native motion cancel event after
predictive progress in a Fragment-owned case.
[AndroidX back-stack callback contract](https://developer.android.com/reference/androidx/fragment/app/FragmentManager.OnBackStackChangedListener.html).

| Observed stage at input | Stock AndroidX | Chat |
|---|---|---|
| Root, empty back stack, callback disabled | Key and completed gesture went Home. Cancellation kept the root. | Same outcomes. |
| Entry present, incoming Fragment visible and awaiting resume | Scope was primary and Back was enabled. Key and completed gesture popped to the root. Predictive cancellation restored the conversation. | No primary Fragment or enabled app callback. Key and completed gesture went Home and left the child entry. System UI cancelled the Home gesture in the cancellation case and the forward push settled. |
| Conversation resumed, callback enabled | Key and completed gesture popped to the root. Predictive cancellation kept the conversation. | Same outcomes. |

The stock scope remained primary at the root, where the empty child stack
left Back to Android. It became eligible during the forward transition
through the existing FragmentManager callback. In an additional queued-key
check, the stock entry already existed at the pre-input snapshot. Chat still
reported zero entries in that snapshot, then installed the entry while Back
was being delivered. The two queued observations were at different stages.

The smallest policy to review is delegating the already-admitted ordinary
Navigator at the existing released-entrance boundary, using its own
FragmentManager. The active forward transaction would need a terminal outcome
if native Back reverses it. Cancelled predictive Back must allow the same
forward transaction to continue through native settlement. Existing staged,
sheet, sibling-Navigator and post-settlement guard rules still apply. The
probe does not establish that a prepared but unreleased page can accept Back.
The amendment would need to define Back before `BEGIN` separately because
the current implementation faults if a native pop starts in that phase.
Production navigation code and authored Chat source were preserved.

## Android startup through visible and usable content

Five launches per state ran on the same API 37 emulator and optimized Chat
profile, APK SHA-1 `d21de77e30a515d780220a5ea19cc5bbeef03a05`. A launch marker
immediately preceded the Android launcher intent. The display recording's
embedded clock placed every recorded image on the same timebase as the system
trace. The decoded frame timestamps agreed with the embedded timestamps within
0.11 ms across the five runs. The visual endpoint was the first capture showing
both the search label and a populated first row at their normal positions,
confirmed by OCR. The video comes from a mirrored display and can omit frames.
In retained-task launches the preceding frame sometimes already had readable
text during the transition. The timing is for the specified visual endpoint.
[Android screen recording timestamp format](https://android.googlesource.com/platform/frameworks/av/+/refs/heads/main/cmds/screenrecord/screenrecord.cpp).

| Launch state | Android launch time | Search at normal position | First populated row at normal position |
|---|---:|---:|---:|
| Cold, new process | 901–1,109 ms | 2,284–2,767 ms | 2,532–2,908 ms, median 2,767 ms |
| Hot, existing Activity resumed | Current task foregrounded | 348–394 ms | 348–394 ms, median 352 ms |
| Warm, Activity recreated in existing process | 86–121 ms | No usable screen in five attempts | No usable screen in five attempts |

The first cold capture with a row followed a preceding capture without that
row by 116–416 ms. A separate cold launch accepted a real first-row tap
issued 3.00 seconds after the launch marker and opened the chat with call and
message controls. The precise earliest time that touch would have succeeded
was outside that interaction check. FrameTimeline recorded 55 presented
application-layer frames and 24 app deadline misses across the five cold
windows. Those windows include idle time while loading and have no continuous
animation cadence. The app uses a live remote feed, so the populated-row
interval includes application data loading. An Android activity-thread package
loading slice accounted for 429–499 ms inside the initial-display interval.
The trace does not attribute the remaining interval to a single owner.

### Warm recreation failure and pending ownership decision

`FLAG_ACTIVITY_NEW_TASK | FLAG_ACTIVITY_CLEAR_TASK` recreated `MainActivity`
under the same PID in each run. AndroidX Macrobenchmark uses clear-task launches
for cold and warm measurement. Returning via the existing launcher task
served as the retained-Activity control.
[Android startup modes](https://developer.android.com/topic/performance/performance-measurement-examples)
and [AndroidX launch setup](https://android.googlesource.com/platform/frameworks/support/+/HEAD/benchmark/benchmark-macro/src/main/java/androidx/benchmark/macro/Macrobenchmark.kt).

The warm trace shows the successor Activity create and resume before the
predecessor destroyed. Android reported a leaked predecessor environment
receiver and the recreated trees failed ListTile measurement with NATM v30
status `-15` in all five runs. One separate post-launch UI dump confirmed the
blank Activity was still the foreground window. A subsequent process-cold
launch recovered and accepted the row tap described above.

The existing owners inspected were `MainActivity.navigationHost`,
`NativelyAndroidBridge.shutdown`, `NativelyAndroidHost.reset`, the JNI event
dispatcher and ingress store, and the Flutter engine cache. The matched probe
confirmed the cross-Activity teardown path. The old Activity calls
`shutdown()` with the default host argument after the new Activity assigns
the shared host. That call resolves the successor, clears the process-wide
event dispatcher, resets the successor host, and clears its root. Host reset
also invalidates the shared measurement context. In the three matched
baseline traces, the exact NATM `-15` rejection was a measurement-context
serial mismatch. Dart offered serial 2, Android expected 3, and the successor
still had a null host root. The predecessor receiver leaked after the bridge
unregistered the successor receiver instead.

### Matched teardown probe

Both arms ran from one disposable Android profile APK, SHA-1
`f2c4fc671297e241424784070645b2bf9abcac66`. The compiled Dart app, device,
launch intents and measurement tools were identical between arms.
Chat's remote feed supplied different rows across processes. The candidate
released the retiring Activity's own ingress, host, receiver and engine
before the incoming Activity assigned the shared host or started Dart. The
late `onDestroy` then had no runtime to close. The trace shows the outgoing
receiver unregistering before successor registration and engine caching.
A previously registered old-host event was rejected after each handoff.

| Normal-position first populated row | Baseline | Scoped teardown |
|---|---:|---:|
| Cold, three launches per arm | 2.64–2.76 s | 2.73–2.92 s |
| Retained Activity, three returns per arm | 333–371 ms | 345–353 ms |
| Warm `CLEAR_TASK`, three launches per arm | 0/3 reached the list | 3/3 reached the list in 1.03–1.13 s |

The three candidate warm captures recorded 98 application-layer presentations
through the first row and ten app deadline misses. They span multiple loading
states and do not define a continuous animation cadence. The matched probe
establishes recovery and supplies a warm-launch timing range. The cold and
retained samples serve as controls.

In separate functional checks, both arms let a cold launch and an existing
Activity resume open a chat row and return to the list. Two consecutive
same-process clear-task recreations and a rapid relaunch after ordinary
`Activity.finish()` stayed blank on the baseline. The candidate opened a
row and returned to the list on all three. The baseline finish trace showed
the same cross-Activity shutdown and serial mismatch as clear-task recreation.

The narrower candidate, SHA-1 `b379adffdb10b3b560192ebe562248530b3cbee5`,
retired the predecessor only when Android reported it as finishing, or when
the new launch explicitly cleared the same task. Android reported the
clear-task predecessor as `isFinishing=false` while its task ID matched the
successor. The rapid ordinary finish reported `isFinishing=true` before the
old `onDestroy`. A separate ordinary finish waited for `onDestroy` before
relaunch. The same-PID launch opened a row and returned to the list in all
three cases. This establishes distinct positive signals for the two
overlapping orders tested. [Android's clear-task contract](https://developer.android.com/reference/android/content/Intent#FLAG_ACTIVITY_CLEAR_TASK).

Dart owns the isolate's runtime session and measurement requests. Android owns
Activity ordering. The Android integration owns each Activity's host, engine,
and registrations and must release those resources without retiring a
successor. The probe reuses existing components, so it requires no new
framework abstraction or wire format. The existing runtime shutdown rules
already call for closing ingress and tearing down the session's owned native
resources. The platform trace establishes that `onDestroy` alone arrives too
late to use as the sole transfer boundary on Android.

The proposed Android lifecycle amendment is to admit one launcher session
per process. When Android has made the predecessor terminal, either by
finishing it or by explicitly clearing its task, revoke its ingress and close
its owned host and engine before the successor binds process-wide resources.
The predecessor's later `onDestroy` can still complete the Android lifecycle.
A second Activity without terminal evidence retains the existing session's
authority and requires an explicit admission decision before it can bind.
That case was outside the tested handoffs and is the pending contract
decision. The production integration belongs in the canonical Android runner
distributed by `natively create`. Existing installed copies would need a
runner update. The probe left the checked-in Chat runner and production
lifecycle code intact. The original optimized APK was restored and its
installed SHA-1 verified. Probe APKs, copied build trees, raw recordings and
traces were removed.

## Remaining runtime evidence

Open evidence and decision boundaries:

1. The established iOS target is occupied by the active editor debugger.
   iOS and physical-device measurements are pending available authorized hardware.
2. Android rapid touch strokes along the scrollbar edge failed to grab a native
   thumb. One direction produced no visible motion, and the other moved rows
   like a content gesture. Android's `View` scrollbar drag path checks for a
   primary-button mouse event in the [platform source](https://android.googlesource.com/platform/frameworks/base/+/refs/heads/main/core/java/android/view/View.java).
   This agrees with the earlier Android touch probe
   in the October indicator-scrub evidence. An Android touch fast-scroller would
   change the admitted scrolling interaction and is outside this patch.
3. CPU profiling suggested costs in native command application and control
   fitting. A separate demonstrable cause and matched timing evidence are still
   required before changing either mechanism.

The fixed profile build is installed on the Android emulator. The disposable
baseline APK copy and raw Simpleperf recording were removed. No iOS recorder,
app relaunch or UI driver was used on the occupied simulator. No physical-device
or general runtime speedup is claimed.
