# Bounded Android responsiveness / sheet continuation — 2026-10-09

**BLOCKED for the Scaffold first slice.** This continuation adds actual API 36
observations; earlier passing evidence and failed API 37 attempts remain intact.
No production code, exports, dependencies, SDK requirements, ABI or supported
surface changed. Only the existing Android acceptance harness was corrected.

## Target and ordinary application evidence

The initial API 37 boot check reported boot complete, but repeated UWB HAL aborts
continued without Counter running and system load remained high. See
[preserved health excerpts](pixel10-health-excerpts.txt). It was not treated as a
stable acceptance target. A later device inventory contained only API 36; this
continuation did not terminate API 37 or change its configuration.

Existing `Pixel_9_Pro`, verified `emulator-5556`, API 36, 1280×2856, density 480
(DPR 3: 3 physical pixels per logical pixel), boot complete. Actual fingerprint and
unchanged `show_ime_with_hard_keyboard=0`: [target read-back](target-health.txt).
Launched `example/counter/lib/scaffold_demo.dart` with existing
`../../bin/natively run -d emulator-5556 -t lib/scaffold_demo.dart`, from Counter;
[CLI log](cli-launch.log) reports build success and a ready Dart VM.
After instrumentation, the same CLI restored the public demo and detached while
leaving it running: [restored CLI log](restored-cli.log),
[public UI read-back](restored-public-ui.xml). Pixel 9 remains available.

Before instrumentation, ADB genuine input exercised increment, optional Scaffold,
top/bottom slots, visible-field focus and typing `normal`, final-field focus and
typing `final`, scroll away and return, and actual Gboard show/hide.
[Initial UI](normal-01.xml), [keyboard state](normal-05.xml),
[final field](normal-06.xml), [away](normal-07.xml), [return](normal-08.xml),
[hidden](normal-09.xml), [keyboard screenshot](normal-keyboard.png).
Returned final editor remains focused at y=1562..1704 above keyboard top 1848;
after hide bottom slot restores to y=2640..2784. Load settled to 0.72/2.15/1.24
at 23:27:48. [Complete captured normal logs](normal-complete-log.txt.gz) contain
no `ANR in`, `am_anr` or `FATAL EXCEPTION` record.

**ANR did not reproduce on this target.** This is an observed responsive flow,
not a diagnosed or permanent fix for the historical API 37 FocusEvent ANR.
No new performance trace was warranted because no freeze occurred. Historical
stack, pressure and incomplete trace attribution remain in
[the ANR record](../android_anr.md); no emulator-only or framework-only cause is claimed.

## Native sheet geometry: independent observations

The actual Dart-mounted sheet uses the existing native Material behavior.
All rectangles below are physical screen pixels from native views/window;
`getGlobalVisibleRect` independently measures ancestor clipping. No translated
Material transform is inferred to drive production layout.

| Observation | Raw route / measured result |
|---|---|
| Window and dialog root | [0,0]..[1280,2856] |
| Settled raw sheet route, hidden or shown IME | [0,720]..[1280,3576], height 2856 |
| Native visible route | [0,720]..[1280,2856], height 2136 |
| Material public state | 4 (`STATE_COLLAPSED`) |
| Genuine IME | bottom height 1008; screen top 1848 |
| Independent local intersection | min(3576,2856) − max(720,1848) = 1008; sampler 336 logical |
| appBar | y=720..888; 56 logical pixels, no top safe overlap |
| Keyboard-shown body | y=888..2424 |
| Keyboard-shown bottomNavigationBar | y=2424..2568 |
| Focused editor / native visible editor | identical y=1620..1764, fully above keyboard |

The raw arithmetic is consistent with Section 5: with no residual bottom safe
padding while IME is present, `3576 − 1008 = 2568`. This **does not satisfy** the
visible placement requirement: bottom slot is 720 pixels below keyboard top
1848. Without IME, only 72 physical bottom safe pixels intersect the route;
raw bottom slot ends at `3576 − 72 = 3504`, beyond visible safe bottom 2784.
An off-window raw container alone is not a defect. The concrete failed contract
is locating the admitted bottom slot inside the visible, unobscured presentation.

The existing harness incorrectly compared raw route height with parent height.
That was corrected to compare the independently visible keyboard region, while
retaining raw frame/overlap assertions and adding a strict above-keyboard slot
check. That check is deferred to the final assertion solely to collect hide and
return evidence; it cannot yield a passing verdict when geometry fails.
Exact sheet editor, final editor, scroll, top and bottom objects are asserted
across show/hide. Editing uses genuine input, with `sheet`, selection 5/5 and focus.

Authoritative [Material BottomSheetBehavior API](https://developer.android.com/reference/com/google/android/material/bottomsheet/BottomSheetBehavior)
distinguishes collapsed peek height from measured child height; `skipCollapsed`
affects hiding after expansion and does not guarantee an initially expanded
sheet. The observed collapsed state is consistent with the existing
`PEEK_HEIGHT_AUTO` setup. Material owns positioning under
[accepted ADR-0023](../../../../adr/0023-native-navigation-and-routing.md#material-modal-composition-production-integration-approved-2026-09-26).
No private Material API, forced expansion, sheet motion or native layout change
was introduced.

## Existing owners and precise authorization boundary

Existing abstractions inspected:
- `NativelySheetFragment`: dialog/CoordinatorLayout and public Material behavior;
  match-parent sheet child, native `SOFT_INPUT_ADJUST_RESIZE` policy.
- `NativelyRouteFragment`: actual container bounds, existing pre-draw metric
  publication and route preparation; no new transaction or lifecycle owner.
- `NativelyAndroidHost.sampleEnvironment(view)`: raw view size plus intersected
  window edge regions; cached root insets and existing root environment callback.
- `NativelyViewGroup.onApplyWindowInsets`: application-root callback only.
- Existing Dart Scaffold composition, measured presentation media and acceptance harness.

Reason a new abstraction is necessary: **none established**.

Ownership analysis:
- Dart owns application configuration, body/slot structural layout and focus requests.
- Natively owns measured presentation environment, local obstruction mapping,
  ordinary invalidation and control identity.
- Android owns IME/editing and native visibility/clipping; Material owns collapsed
  positioning, sheet dragging, state transitions and dismissal.
- Platform requirement: use a genuinely visible presentation region to locate
  content promised above an actual keyboard, while preserving native sheet ownership.
- Existing insufficiency: raw route size and an intersected IME height do not
  represent the off-window tail. Subtracting that height from the raw bottom
  cannot place the bottom slot at the keyboard boundary.

**Owner decision required:** authorize a narrow effective presentation viewport
contract for clipped Android sheet content, including its coordinate origin and
residual inset mapping, through the existing route/environment owners. Current
ADR-0023 specifies actual container bounds; Section 12 explicitly stops before
changing native sheet viewport allocation. Silently substituting visible height
would change that approved mapping. For illustration only, clipping this specific
route to the visible window would supply height 2136, top 720 and overlap 1008;
then body y=888..1704 and bottom slot y=1704..1848. This is **not an implemented
or automatically approved policy**. Do not add the off-window tail to the reported
IME height, use application-root dimensions as a fallback, force expansion, or
put a sheet workaround into Scaffold. No ABI amendment has been demonstrated:
existing route dimensions/insets can express a decided viewport policy.

## Verdicts and stopping criteria

Results below are per invocation, not aggregate coverage. Passing assertions
inside a failed test are retained as narrow observations, never full acceptance.

| Exact executed check | Outcome |
|---|---|
| `assembleDebugAndroidTest -Ptarget=lib/scaffold_demo.dart` | Three builds succeeded, 3 seconds each; compilation evidence only. |
| `CounterAcceptanceTest#scaffoldPublicDemoMountedInspection`, initial unchanged harness | **1 executed, 1 failure**, 31.233 seconds: incorrect raw sheet height comparison. [Verdict](sheet-initial-test.log), [native samples](sheet-initial-native.log). |
| Same selected test after visible-region/identity checks | **1 executed, 1 failure**, 32.877 seconds: hidden geometry expected bottom 3504, actual 2568. Keyboard bottom-placement failure also observed before this assertion. [Verdict](sheet-visible-test.log), [native samples](sheet-visible-native.log). |
| Same selected test after semantic hide-completion observation and deferred geometry verdict | **1 executed, 1 failure**, 47.521 seconds. [Verdict](sheet-hide-test.log), [native samples](sheet-hide-native.log), [complete captured logs](sheet-final-complete-log.txt.gz). |
| Whitespace / current changes | `git diff --check` passed; [current-task hash manifest](changed_files.json) separately identifies preserved inherited work. |

The final run proves these narrow assertions within a **failed test**:
- Genuine sheet keyboard and route-local overlap; appBar and raw body/slot frames.
- Focused sheet editor fully visible, exact native editor/scroll/bar objects
  retained; text `sheet`, selection 5/5, focus retained while typing.
- Keyboard hidden and extra range zero; exact objects/text/selection retained.
  This resized sheet did not generate an extra range, so it does not independently
  prove removal of a nonzero sheet range. Accepted root manual-range evidence
  proves the unchanged range owner removes an extension.
- Native sheet dismissal returned to exact parent editor/scroll/visible-editor
  objects, count 1/dark and `manual`/`retained` text with visible selection 8/8.
  Parent remained interactive: increment changed count to 2/dark.

**Confirmed unresolved native integration failures:**
1. Keyboard-shown bottom slot is obscured: actual bottom 2568, keyboard top 1848.
2. Keyboard-hidden local sampler/actual IME report zero, but body bottom remains
   2424 and bottom slot ends at 2568 after the existing 15-second completion
   deadline. Raw hidden composition requires body bottom 3360 / slot end 3504.
   This is not explained by the earlier fixed 300ms test delay. Classification:
   stale post-hide presentation environment/layout propagation, with the exact
   missing dispatch/commit still unisolated. Do not claim a confirmed callback
   cause or patch navigation/preparation speculatively.

No new ANR or fatal exception appeared in the captured API 36 logs across these
flows. Historical API 37 cause remains unresolved. The initial shell invocation
of instrumentation was rejected by zsh globbing before dispatch; it executed
zero tests and is not included in the three actual verdicts.

**Finite stop:** no more repeated runs or production patches in this continuation.
Keep first-slice status BLOCKED and surface unpromoted. After the owner decides
and authorizes the narrow visible viewport mapping, investigate/correct the
post-hide delivery in the existing owner, then rerun this same finite sheet
sequence and only regressions affected by those actual corrections. Require
visible bottom placement, completed hide layout, identity/editing/range checks
and interactive parent return in one overall passing test; preserve completed
Dart/iOS/manual evidence. Do not start remaining Stage 2 or Stage 3.

Flutter API verified: existing complete Scaffold inventory in task Section 3;
no constructor/member changes or new compatibility promise in this continuation.
Flutter baseline: 3.47.2 / Dart 3.13.2. Intentional deviations: generic appBar and
bottomNavigationBar, approved safe-edge/keyboard placement and existing native
Theme/ThemeData token semantics remain unchanged.

## Current-task change boundary

The [hash manifest](changed_files.json) compares against the snapshot taken at
the start of this bounded follow-up, not Git HEAD: the checkout already contained
substantial approved work. Authored changes are the existing Android acceptance
test, the task record, continuation index, ANR follow-up and this evidence directory.
The CLI/build also refreshed six ignored generated files: three Android `.cxx`
configuration fingerprints and three iOS Flutter generated environment/config
files. These are recorded separately; no framework/native-host source was edited.
They were preserved rather than reset. Earlier slice/continuation manifests and
all earlier evidence are unchanged. No staging, commit or push occurred.
