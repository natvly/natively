# Phase 14A iOS no-chrome interactive fallback acceptance

Status: **Phase 14A COMPLETE (2 October 2026)**. This record combines
production tests with project-owner visual acceptance on each claimed
configuration. Historical failures and inconclusive checks below remain for
traceability; they are not current blockers. Phase 14 as a whole remains open.

## Configuration and ownership

Tested on 1–2 October 2026 with Xcode's iOS 26.0 iPhone 17 Pro and Pro Max
simulators (`iPhone18,1`, `A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B`, and
`iPhone18,2`, `BE4D4887-638A-4E77-953C-390C16B6131A`) and on the owner's
iPhone 14 Pro Max (`iPhone15,3`) running iOS 26.6.1. The fallback selector is
restricted to these exact model/OS configurations. No device-wide or
iOS-26-wide capability inference is made.

Dart owns the committed stack, route identities and typed route result.
`NativelyPageNavigation` owns selective edge/content admission, native progress, the
finish/cancel decision and the private interactive animator. UIKit owns the
actual navigation-controller transition, controller lifecycle and transition
context. The existing `willShow`/`didShow` transaction path emits terminal
settlement; no Dart progress event was added.

Existing abstractions inspected:

- `NativelyPageNavigation` and its delegate/transaction state;
- native route-controller mapping, preparation, reset and terminal settlement;
- UIKit's public navigation and interactive-transition delegate APIs.

Reason a new abstraction is necessary:

- The internal `NativelyInteractivePagePopAnimator` is needed only for the
  approved no-chrome interactive fallback. UIKit does not expose its standard
  pop animator for external interactive driving. Programmatic transitions
  still return `nil` from the delegate and use UIKit's standard path.

Platform requirement being satisfied: The tested hidden-bar configuration
preserves full route geometry but does not admit UIKit's built-in swipe-back.
The isolated public `UIScreenEdgePanGestureRecognizer` also receives but does
not begin under the test touch, so the production fallback uses a regular pan
that accepts forward motion from the leading edge or eligible route content.
Touches on controls, editors, scroll views, and descendants with their own
recognizers are excluded from content admission.

## Passing evidence

- Production native navigation suite: 15 tests, zero failures after the
  rounded-corner and shadow correction (`tool/test_ios_navigation.sh`). The suite
  checks page transaction and acknowledgement invariants, programmatic
  animator selection, rollback, release and reset.
- Real XCUITest on the public navigation example: partial leading-edge swipe
  cancels to the same detail page, a mid-screen swipe is rejected, a full
  leading-edge swipe commits to home, and root rejects a further swipe.
- Real XCUITest in RTL: a right-leading-edge swipe commits to home; the
  LTR-left gesture is not hard-coded into the recognizer or animator.
- Real XCUITest on the public-API editor fixture: a focused, edited text field
  and visible keyboard survive partial-swipe cancellation. A following commit
  returns home and completes the awaiting route future once. This passed
  twice from fresh launches with button-driven route construction, including
  once after removing the animator's leading-edge shadow.
- Real XCUITest on the modal and sheet runtime fixtures: a page edge swipe
  while the overlay is visible leaves the overlay intact; its own button
  dismissal returns the route result. The first sheet XCUITest launch stayed
  at `Preparing route` and timed out. A direct app relaunch and fresh XCUITest
  both reached the route and the ownership check passed. This startup
  intermittency remains separate from the tested interaction.
- During real mid-swipe holds, the UIKit control and Natively fallback both
  expose the destination and move the outgoing page toward the trailing edge.
  A user-supplied recording of native Settings navigation showed pronounced
  rounded corners on the outgoing page without the dark leading-edge strip
  previously drawn by the fallback. The fallback now clips the outgoing page
  to a larger rounded shape and draws no edge shadow. A fresh held-swipe
  XCUITest passed after this change. Captures:
  [UIKit visible-bar reference](phase_14a_evidence/uikit-visible-bar-mid.png),
  [Natively fallback](phase_14a_evidence/natively-fallback-mid.png).

The visual checkpoint uses an XCUITest slow drag from approximately 2–6% of
screen width to 45%, held for five seconds. Screenshots were taken during the
hold. They establish direction, layering, edge treatment and absence of an
obvious jump at that checkpoint; they do not prove pixel identity or the full
velocity/early/late-progress quality range. The later user-supplied motion
recordings below supersede any inference that this static checkpoint established
acceptable transition feel.

## 2 October stabilization evidence

The accepted simulator fallback had a nonlinear `UIView.animate` curve while
`UIPercentDrivenInteractiveTransition` received linear touch progress. At a
recorded 40.8% drag across a 440-point view, the outgoing page's presentation
position was about 255 points instead of the finger's 179 points. The fallback
now uses a linear animator curve. In the repeated five-second held drag, the
page remained at about 179 points until touch release; no terminal callback or
snap-back occurred while the finger was down. The completion handler now lets
UIKit complete the transition before restoring route-owned view properties,
avoiding a possible terminal flash. These traces establish the motion mapping
and callback order on the tested simulator, not physical native feel.

The clean iOS navigation suite passed 16 tests, including initial-route
`didShow`-before-preparation ordering. The public edge cancel, commit, and
root-rejection XCUITest passed again. The focused editor
test also passed after a fresh launch: the field value and keyboard survived
cancellation, and commit returned one result. A fresh slow-drag simulator video
is retained at `/tmp/natively-phase14a-linear-gesture.mov` on the test host;
it is diagnostic evidence, not a distributed support artifact. At that point,
physical-device visual acceptance was still pending. The production selector
was subsequently widened to the separately tested iPhone 17 Pro simulator
configuration, then to the exact physical configuration recorded below.

On 2 October the iPhone 17 Pro control app admitted edge and content swipes
with visible UIKit chrome but neither with its bar hidden (four XCUITests,
zero failures). The Natively public example launched with `natively run` on
that simulator then failed the edge-pop baseline before fallback selection.
After adding this exact simulator configuration to the selector, public-example
edge pop, content-area cancel/commit, and RTL pop passed (three XCUITests,
zero failures). The acceptance fixture's editor and button competition tests
passed on the same simulator (two XCUITests, zero failures): the route, edited
text, and keyboard survived a cancelled content swipe. The current public
example was also relaunched with `natively run` on the iPhone 17 Pro Max;
edge cancel/commit and content-area cancel/commit both passed there (two
XCUITests, zero failures). The project owner independently reported that the
swipe works perfectly on the iPhone 17 Pro Max. These results do not establish
all visual and competing-gesture acceptance conditions.

A temporary physical-device trial build of the public example was installed
on the owner's wired iPhone 14 Pro Max (iOS 26.6.1) on 2 October, using the
existing fallback. The project owner manually confirmed responsive buttons,
a cancelled edge/content swipe retaining detail, a completed edge/content
swipe returning home once, and page tracking under the finger. The installed
app process remained alive, but `natively run` failed its VM-service WebSocket
attachment with `Connection reset by peer`. The physical selector was restored
to disabled in source immediately after installation. This is positive manual
trial evidence, not a claim that all physical-device acceptance conditions or
CLI connection behavior have passed. Later on 2 October, the exact iPhone 14
Pro Max/iOS 26.6.1 configuration was added to the production selector and the
public example was freshly installed through `natively run -d
00008120-000C4CA61168C01E -t lib/navigation_public_main.dart` in debug mode.
The CLI attached to the VM service and remained connected during physical
XCUITests. The real edge-swipe test passed cancellation, completion and root
rejection (1 test, 0 failures); the content-area test passed cancellation and
completion (1 test, 0 failures). Both were run against the already-running
debug app using `XCUIApplication.activate()`: using `launch()` kills the
Flutter-tool-managed process on this physical device and makes the test setup
fail before reaching gesture assertions. The owner independently checked
short cancelled and full edge/content swipes in that `natively run` build and
reported that all four work, track the finger and feel natural. These results
resolve the reported missing-swipe problem on that exact configuration; they
do not complete the broader Phase 14A acceptance matrix below.

## Earlier failures and subsequent evidence

- A user-supplied Natively iPhone 17 Pro Max Simulator recording and a separate
  iPhone 17 Pro Simulator recording of native Settings navigation were compared
  on 1 October 2026. In the Natively recording, the outgoing surface appears
  flatter, its visible edge and motion do not consistently match the held drag,
  and the end of the interaction looks discontinuous. In Settings, the outgoing
  page has a pronounced rounded surface and its motion and return/completion
  look continuous through the drag. The different simulator models and content
  prevent a pixel-level comparison, and the recordings alone do not establish
  the exact gesture/animator callback cause. They established a **failed
  visual-fidelity comparison** for the 1 October build. The 2 October linear
  progress trace, held-swipe check, and positive owner trial address the
  observed lag/snap symptoms. The final full-range simulator comparison is
  recorded as PASS in the closure matrix below, superseding this historical
  open item.
- Physical-device check on 1 October 2026: the project owner ran the profile
  acceptance example on an iPhone 14 Pro Max with iOS 26.6.1. The normal
  hidden-bar path did not admit a left-edge back swipe. A temporary build that
  enabled the existing custom edge fallback on that phone admitted a pop, but
  the owner found that the page did not track the held finger naturally, could
  snap back before release, and the outgoing screen appeared to fade late in
  the swipe. The owner judged the overall interaction far from native. This is
  a **failed visual/interaction acceptance** for that build, not support
  evidence for that device. The later 2 October trial after the motion fix was
  positive, as recorded above. Both trials were temporary; the later production
  selector change and fresh `natively run` result are recorded above. The
  profile run stayed connected; the owner confirmed that earlier `Lost
  connection to device` output followed their manual app termination rather
  than a verified crash. A visible `Pop detail` button now allows the fixture
  to return home without depending on swipe-back.
- A rerun on 1 October 2026 against the installed public example on the
  iOS 26.0 iPhone 17 Pro Max Simulator failed the full edge-flow XCUITest:
  after the commit swipe, `Push details` was found but `Pop details` still
  existed in the accessibility tree (`ControlTests.swift:24`). The test had
  reached the detail route and performed the edge swipe, so this was a
  transition/disposal or test-observation failure, not proof that gesture
  admission never occurred. The recorded command was
  `xcodebuild test -project tool/ios_navigation_control/Control.xcodeproj
  -scheme Control -destination 'platform=iOS Simulator,id=BE4D4887-638A-4E77-953C-390C16B6131A'
  -only-testing:ControlTests/ControlTests/testNativelyNoChromeInteractiveFallback
  -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=NO`; output is in
  `/tmp/natively-user-gesture-repro.log`. This particular edge-flow failure
  did not recur in the 2 October fresh tests after lifecycle and animator
  corrections.

## 2 October remaining-gate verification

The following checks used the production `NativelyPageNavigation` adapter through
the public `Navigator` in `navigation_gesture_priority_main.dart`, on the iOS
26.0 iPhone 17 Pro Max simulator (`BE4D4887-638A-4E77-953C-390C16B6131A`).
The fixture adds non-navigation buttons, a real editable field, native
selectable text, and a horizontal list nested in a vertically scrolling list.
It does not introduce a second gesture or settlement implementation.

| ADR-0024 completion area | Current result | Evidence and limit |
| --- | --- | --- |
| Begin/progress/cancel and begin/progress/finish, route/result settlement, identity and revision | PASS | Existing native navigation and real public-example edge/content tests above cover native and Dart terminal ownership. The current fixture additionally cancels and commits both gesture origins. No Dart progress path was introduced. |
| Root, modal/sheet precedence and programmatic controls | PASS for previously tested cases | Existing root-rejection, overlay-priority, button-dismissal, programmatic page/modal/sheet and Android evidence above remains valid; no production source changed during this pass. |
| Actual nested scroll and non-navigation control priority | PASS for available controls | `testNativelyGesturePriorityWithRealNestedScrolling` measured positive horizontal and vertical scroll offsets, retained the route after pans starting on leading/content buttons, confirmed the button still responds, then canceled and committed edge back over vertical content. One test, zero failures (`/tmp/natively-phase14a-priority4.xcresult`). Natively has no admitted public Slider; horizontal list and native text selection exercise horizontal competing input without claiming Slider conformance. |
| Editing and selection | PASS for ADR-0024's Phase 14A requirement | `testNativelyPriorityPageEditorSelectionAndContentBack` edited the real TextField, verified its text and route after editor and selectable-text gestures and a canceled content swipe, then committed once. One test, zero failures (`/tmp/natively-phase14a-editor.xcresult`). The earlier focused-editor test independently verified the visible keyboard on cancellation and one route result on commit. Exact native selected-range preservation was not asserted; ADR-0024 requires selection-interaction priority and preservation of editing state on cancellation, not that exact-range assertion. VoiceOver focus is covered by the later physical check below. |
| Rotation/resizing and active-interaction reset | PASS | `testNativelyRotationDuringActiveInteractiveBack` rotated during a held drag, retained the route on cancellation, and completed the next gesture; `testNativelyHotRestartDuringActiveInteractiveBack` sent CLI `R` during a held drag, observed a clean root and a fresh push/native pop. Each executed one test with zero failures (`/tmp/natively-phase14a-rotation3.xcresult`, `/tmp/natively-phase14a-restart3.xcresult`). The first rotation attempt crashed **ControlTests-Runner**, not the app, because the test changed `XCUIDevice.orientation` on a global queue. The test now uses the main queue. An initial corrected run reported zero executed tests and was discarded before the passing rerun. |
| Reduce Motion | PASS | With the simulator's Reduce Motion setting enabled, `testNativelyReducedMotionInteractiveBack` asserted the setting, canceled edge back and completed content back: one test, zero failures (`/tmp/natively-phase14a-reduced1.xcresult`). The setting was restored to off after that test. On 2 October the project owner also accepted the final simulator transition under Reduce Motion: continuous tracking, no snap, jump or flash, and clean cancel and commit. The automated route test alone was not counted as visual evidence. |
| Accessibility focus and full-range motion | PASS for physical checks described below | The iPhone 14 Pro Max/iOS 26.6.1 profile build passed the owner's content-area reverse-past-origin check, including continuous return. VoiceOver's two-finger Escape initially hid the keyboard but did not navigate. A native route-controller Escape handler now requests a standard UIKit pop through the existing terminal path; the native integration test failed before the fix and the 17-test suite passed afterward. On the rebuilt physical public example, the owner reported that the first Escape returned Home, focus remained usable, and `Push details` worked again. The owner also accepted the final reverse-edge shadow and motion on the physical device. |
| Visual comparison on each claimed configuration | PASS | Through the production/public `natively run -t lib/navigation_public_main.dart` path, the project owner accepted the final animator on both iPhone 17 Pro and iPhone 17 Pro Max/iOS 26.0 simulators on 2 October: continuous finger tracking and held position; smooth progress, reverse past origin, cancellation and completion; no unexpected fade, snap or dark void; native-close corner, normal left-edge shadow and reverse right-edge shadow. The owner had separately accepted the final reverse-edge treatment on physical iPhone 14 Pro Max/iOS 26.6.1. The iPhone 17 Pro Form cancel/commit regression passed after the final change. Three five-second XCUITest holds passed route-retention but showed no held page displacement; they are not counted as visual passes and the temporary hold test was removed. |

### ADR-0024 gate reconciliation

| Validation requirement | Classification | Basis |
| --- | --- | --- |
| Edge/content begin, progress, cancel and finish; committed Dart state and results | PASS | Real public-example gestures, native terminal settlement, route/result checks above. |
| Identity/revision checks, no Dart progress authority or duplicate feedback | PASS | Existing native and public navigation regressions above; no Dart progress path was introduced. |
| Root, overlays, programmatic controls and Android controls | PASS | Previously tested cases retained; the final interactive-only visual change did not modify their owners. |
| Real scrolling, controls, editor and selection priority | PASS | Measured nested horizontal/vertical offsets, usable controls, retained editor value and native selection-interaction priority above. |
| Older FormScreen scroll-displacement uncertainty | SUPERSEDED | The later nested-scroll fixture measured positive offsets on both axes. The FormScreen-only inconclusive run remains documented below. |
| Exact native selected range after canceled back | NOT REQUIRED FOR 14A | ADR-0024 asks for selection priority and editing-state survival, not an exact-range assertion. Retain as possible later lifecycle hardening. |
| RTL, rotation/resizing, active reset, accessibility and route-local geometry | PASS | Native/public tests and physical VoiceOver acceptance above. |
| Reduce Motion route behavior | PASS | The setting was asserted; cancel and commit kept route semantics correct. |
| Final Reduce Motion visual continuity | PASS | Project-owner simulator visual acceptance on 2 October: tracking remains continuous, with no snap, jump or flash and clean cancel and commit. The automated route test independently passed; it was not used as a visual proxy. |
| Final visual fidelity on each claimed iOS 26.0 simulator | PASS | Project-owner held-swipe acceptance on both iPhone 17 Pro and iPhone 17 Pro Max after the final animator change, covering progress, reverse past origin, both edge shadows, corner, cancellation and completion. The physical iPhone 14 Pro Max/iOS 26.6.1 final reverse-edge check also passed earlier. |

After the owner's Reduce Motion check, the iPhone 17 Pro simulator still had
`com.apple.Accessibility ReduceMotionEnabled = 1`. It was restored to `0`;
both claimed iOS 26.0 simulators then read `0`. This setting cleanup did not
change production code or the accepted visual result.

For each simulator test above, the command shape was
`xcodebuild test -project tool/ios_navigation_control/Control.xcodeproj
-scheme Control -destination 'platform=iOS Simulator,id=BE4D4887-638A-4E77-953C-390C16B6131A'
-only-testing:ControlTests/ControlTests/<test name>
-parallel-testing-enabled NO CODE_SIGNING_ALLOWED=NO -resultBundlePath <path>`.
The physical profile example was built and attached with
`natively run -d 00008120-000C4CA61168C01E -t
lib/navigation_public_main.dart --profile`; installation waited while the
device was locked, then attached successfully once it was unlocked. The
owner verified that the `Push details` route opens `FormScreen`, that a
content-area back swipe can reverse past its starting position while held,
and that the page follows and returns cleanly. The owner also reported that
ordinary swipes work on this build. With VoiceOver enabled, the controls
remained usable, but a one-finger back swipe did not operate the page gesture.
That is consistent with VoiceOver reserving one-finger horizontal swipes for
focus movement. The owner then tried a two-finger Z-shaped Escape: the initial
profile build dismissed the keyboard but did not return Home. The route
controller now handles Escape by asking its existing navigation controller for
a standard non-interactive pop; no gesture-progress or logical-stack path was
added. A direct native regression test failed before the change, and all 17
native navigation tests passed after it. On the rebuilt physical public
example, the owner reported that the first scrub returned Home and that
VoiceOver focus and `Push details` remained usable there. The owner described
the physical reverse-swipe shadow's right edge as too light while the left edge
looked acceptable. Merely centering the shadow did not correct this. The
existing interactive animator now increases the right-edge shadow only while
reverse overswipe exposes that edge; ordinary pop retains the accepted softer
shadow. The iOS native navigation suite passed 17 tests with zero failures
after this change (`/tmp/natively-phase14a-reverse-shadow.log`). The final
profile build was launched through `natively run -d
00008120-000C4CA61168C01E -t lib/navigation_public_main.dart --profile`,
and the owner reported that the right edge now looks close and motion works.
This accepts the physical reverse-edge behavior on that exact device/OS.

## Historical investigation and superseded concerns

The following records the sequence of earlier failures and inconclusive checks.
The current verification matrix above takes precedence; these are not additional
Phase 14A blockers.
- Compare a single held gesture that first moves toward pop, reverses to its
  starting position, then continues past that position. A 2 October UIKit
  control recording showed its detail page moving beyond the origin and exposing
  an empty black strip on the trailing side. The owner rejected that visual:
  no page exists in the reverse direction. A subsequent zero-clamp build
  removed the black strip but snapped the page back while the finger was held;
  the owner's 03:09 recording rejected that regression. The current build
  restores resisted reverse movement and extends the outgoing route's native
  background behind the exposed trailing edge. A separate native shadow layer
  keeps the outgoing page's clipped rounded corners visible during the valid
  pop motion. This combination has a passing targeted native navigation suite
  and rebuilt public FormScreen UI test. The owner manually checked the held
  reversal on the rebuilt iPhone 17 Pro simulator app on 2 October 2026 and
  reported that it follows smoothly without snapping or exposing a black strip.
  A subsequent same-day comparison with a native Settings recording showed the
  reverse travel was too short. The resisted range was increased in the existing
  animator; the owner then manually confirmed the rebuilt public example's
  held reverse stretch feels comparable and still returns cleanly. The targeted
  native navigation suite passed after this range change.
  The owner then compared held-swipe screenshots from native
  Settings on iPhone 17 Pro Max and Natively on iPhone 17 Pro and found the
  page corner and shadow still differed. The existing interactive-only animator
  now uses a 66-point continuous Core Animation corner and a softer shadow;
  programmatic transitions remain UIKit-owned. The targeted iOS navigation
  suite passed. After rebuilding the public example with `natively run` on the
  same iPhone 17 Pro Max simulator model as the Settings reference, the owner
  manually reported that both the corner and shadow now look close. This is
  acceptance for that tested configuration, not pixel identity with UIKit's
  private transition or evidence for other iOS versions.
  A later side-by-side held-swipe comparison found the edge shadow too dark.
  The interactive-only animator's shadow opacity was reduced from 0.28 to
  0.04 without changing its corner geometry or gesture mapping. The public
  example was rebuilt with `natively run` on iPhone 17 Pro Max, and the owner
  reported that the shadow now looks close to Settings on that simulator. A
  later physical comparison exposed the reverse edge as too light. The final
  animator increases shadow only during reverse overswipe, and the owner
  accepted that result on iPhone 14 Pro Max/iOS 26.6.1. The final shadow has
  was subsequently accepted by the project owner on both claimed iOS 26.0
  simulators, as recorded in the closure matrix above.
- The public FormScreen is a vertical `ListView`. The previous gesture gate
  rejected every touch inside a scroll view. The fallback now permits a
  horizontal back pan to compete with vertical scrolling, while preserving
  content-area priority for horizontal scroll views. In the real
  `natively run -t lib/navigation_public_main.dart` app on the iPhone 17 Pro
  iOS 26.0 simulator, `testNativelyPublicFormVerticalDragAndInteractiveBack`
  checks that vertical drag does not pop, a cancelled edge swipe retains the
  form, and a committed edge swipe returns home. The rebuilt-app run passed
  (one test, zero failures; `/tmp/natively-form-overswipe-backing.xcresult`). A
  stronger scroll-displacement assertion was inconclusive because this form
  fits the simulator viewport in that run. This limitation is **superseded**
  by `testNativelyGesturePriorityWithRealNestedScrolling`, which measured
  positive vertical and horizontal offsets while retaining the route,
  keeping controls usable, and then canceling and committing edge back. A hot
  reload while FormScreen was already visible changed its background color
  without restart.
- Three attempts to add a five-second XCUITest hold on iPhone 17 Pro passed
  route-retention assertions while recordings showed no held page movement.
  That temporary test was removed and is **not** counted as a visual pass.
  The existing Form cancel/commit XCUITest still passed after the final shadow
  change (`/tmp/phase14a-pro-form-regression.xcresult`).
- The physical reverse-edge shadow initially looked too light, and VoiceOver
  Escape initially hid the keyboard without returning Home. Both are
  **superseded** by the final production build and the owner's physical
  acceptance recorded above.
- Exact native selected-range preservation after a canceled back gesture was
  not asserted. ADR-0024 requires native selection-interaction priority and
  editing-state survival on cancellation, both covered above; an exact-range
  assertion is **not required for Phase 14A**. It remains a possible later
  lifecycle hardening check. No public Slider is admitted; the measured nested
  horizontal scroll is the comparable horizontal control.

## Remaining Phase 14A acceptance work

None. The final normal-motion and Reduce Motion visual checks were accepted by
the project owner on 2 October 2026. The Phase 14A roadmap exit condition and
ADR-0024 validation-before-completion requirements are accounted for by the
matrix above and the retained platform evidence. No production source or tests
changed in this closure pass, so previously passing regressions were not rerun.

Exact selected-range preservation after interactive cancellation remains a
possible later lifecycle check, not an ADR-0024 Phase 14A requirement. Natively
does not admit a public Slider; actual horizontal scrolling and native selection
supplied comparable competing-interaction evidence. The fallback support claim
remains restricted to the exact tested model/OS configurations above. Neither
Phase 14B nor the overall Phase 14 milestone is claimed complete here.
