# Joint AppBar audit — focused native checks, 27 October 2026

Initial audit base: `0566e9c`, branch `phase/15-android-page-transition`. The
initial sections below describe historical probes with no production changes. The two pre-existing owner changes are the counter example and Xcode
project. These probes answer whether existing native scroll-under/edge wiring
needs correction; they do **not** admit subtitle/search APIs or establish full
visual acceptance.

## Android: native lift-on-scroll comparison

MDC 1.14.0; Expressive Light/Dark NoActionBar; Robolectric API 34. One test passed
(4.686 s): medium/large × light/dark × offsets 0 → 200 → 0, twelve samples.
Natively's actual envelope/AppBar/scroll view is compared with independently
constructed CoordinatorLayout/AppBarLayout/CollapsingToolbarLayout/MaterialToolbar
and NestedScrollView. Both use their own scroll targets and public behavior
callbacks. The reference target is asserted scrollable and at the requested
position. Both AppBarLayouts inherit lift-on-scroll; lifted state is false → true
→ false, and immediate MaterialShapeDrawable fill samples match in every pair.

[Source](JointAppBarScrollUnderProbe.kt.txt) · [Results](android.excerpt.log).
Reproduce by copying the retained source into
`examples/counter/android/app/src/test/kotlin/com/natively/android/JointAppBarScrollUnderProbe.kt`, then:

```sh
JAVA_HOME=/opt/homebrew/Cellar/openjdk@17/17.0.14/libexec/openjdk.jdk/Contents/Home \
  examples/counter/android/gradlew -p examples/counter/android \
  :app:testDebugUnitTest --tests com.natively.android.JointAppBarScrollUnderProbe
```

The first fixture attempt had an unmeasured reference scroll child; it failed its
comparison. Giving the independent child a real minimum height and asserting
its scroll range corrected the fixture. This was not a Natively mismatch.
The final source is retained, not compiled into production.

**Limits:** callbacks are driven directly, not real gestures. Fill is sampled
inside native animation progression, not as a settled pixel color. No rendered
surface/animation equivalence or standard/static-bar scroll association is proved.
No redundant production setter or new scroll wiring is justified by this result.

## UIKit: native appearance and content-scroll association

Focused augmentation of
`NavigationPageTests.testRouteContentScrollAssociationSurvivesPopAcknowledgement`:
compare managed navigation-bar default appearance with a fresh plain
UINavigationController, verify nil scroll-edge overrides, then explicit title
foreground → clear without installing a custom edge appearance. The existing
test also verifies content-scroll association and automatic inset behavior through
route push/pop acknowledgment, for both tested route presentations.

| Simulator runtime | Tests | Result | Elapsed |
| --- | ---: | --- | ---: |
| iOS 27.0, iPhone 18 Pro Max | 1 | Passed, 2 observations | 1.138 s |
| iOS 26.4, iPhone 17 Pro Max | 1 | Passed, 2 observations | 1.181 s |

[Disposable patch](UIKitScrollEdgeProbe.patch) ·
[iOS 27.0 result](ios27.excerpt.log) · [iOS 26.4 result](ios264.excerpt.log).
Apply the patch to the same base test, then from `native/ios` run:

```sh
xcodebuild test -scheme NativelyIos \
  -destination 'platform=iOS Simulator,id=394B2939-328F-412D-9199-74C45E9164E6' \
  -only-testing:NativelyIosTests/NavigationPageTests/testRouteContentScrollAssociationSurvivesPopAcknowledgement \
  -parallel-testing-enabled NO
```

For 26.4 substitute `21D1D23A-4F67-45D6-8002-4522F9BC3403`.
**Limits:** these are configuration/association checks, not new scrolling video,
press input, subtitle layout, accessibility or pixel-equivalence acceptance.
No claim is made for iOS 16–25. Existing retained visuals are reused in the
[audit](../../../reports/joint_appbar_capability_audit_2026-10-27.md), with their
original limits. No broad suite or physical device was used.

## Restoration and artifacts

The Swift test was restored byte-for-byte from its pre-probe copy. The disposable
Android test was removed after retaining the source above. Production sources,
owner example and Xcode edits are preserved. Logs are compact filtered excerpts;
full local build logs under `/tmp/natively-appbar-joint-audit` are not Git artifacts.
Only named excerpts are unignored; no blanket log whitelist is used. The rendered
follow-up below adds three further named excerpts.


## Documentation follow-up checks

Root `dart test test/tool`: 34 passed on 2026-10-27. `git diff --check` passed.
The updated Public API policy was reconciled into the normative compatibility and
capability documents and the AppBar proposals; no new runtime fallback, no-op or
exception was implemented. Linked local evidence targets resolve. The Swift test
matches its saved pre-probe bytes and the disposable Android test is absent.
Owner example/Xcode hashes still match the initial audit baseline; the index is
empty. No `~/Library/Developer/XCTestDevices` directory remains. Native results
above are reused from this audit, not rerun for the documentation-only follow-up.

## Rendered and real-input follow-up — same-day full-scope continuation

This closes the state-only evidence gap for the scenarios below, not all AppBar
acceptance. Existing production implementations were used unchanged. Owner example
was not the fixture. No subtitle/search implementation or new capability was used.

### iOS 26.4 and 27.0

Built the existing `lib/app_bar_title_acceptance.dart` Counter fixture using the
pinned Flutter Zero runtime, simulator/debug. Build passed (61.3 s); the build log
is local `/tmp/natively-appbar-joint-audit/counter-build.log`, not included in Git.
Installed on the two already available simulators. The disposable Control test
also mounts an independently constructed UIKit large-title navigation bar. Each
app receives actual swipe-up input, Save input while collapsed, then two downward
swipes. It records edge/scrolled/returned screenshots and asserts collapse and
return to the expanded height. The Counter callback text must become `0 / 1`.
The reference asserts Save hittability and taps it; it does not independently
assert a reference callback count.

| Runtime | Executed tests | Result | Observations |
| --- | ---: | --- | --- |
| iOS 27.0 | 1 | Pass, 31.589 s | Counter and reference: 106-pt expanded bar, compact after swipe, expanded after return; Save hit works. |
| iOS 26.4 | 1 | Pass, 26.905 s | Same assertions pass on this runtime. |

[Reproducible disposable patch](UIKitRenderedScrollUnderProbe.patch) ·
[27.0 excerpt](rendered-ios27.excerpt.log) · [26.4 excerpt](rendered-ios264.excerpt.log).
Apply the patch to `tool/ios_navigation_control` at this source state; build/install
that Counter fixture and run:

```sh
xcodebuild test -project tool/ios_navigation_control/Control.xcodeproj \
  -scheme Control \
  -destination 'platform=iOS Simulator,id=394B2939-328F-412D-9199-74C45E9164E6' \
  -only-testing:ControlTests/ControlTests/testJointScrollUnderRenderedInput \
  -parallel-testing-enabled NO
```

For 26.4 use `21D1D23A-4F67-45D6-8002-4522F9BC3403`. Captures are cropped and
assembled into compact contact sheets: Natively top row, independent UIKit bottom
row; edge, scrolled, returned left to right.

![iOS 27 settled edge/scroll/return](ios27-scroll-under.png)
![iOS 26.4 settled edge/scroll/return](ios26-scroll-under.png)

Inspected: native large/compact title and scroll-edge treatment are visible,
including content behind native bar/status surfaces, and return restores the large
title. These are dark-mode qualitative comparisons; body content, leading/actions
and title alignment differ between fixtures, so no pixel-equality claim. No new
light/theme-transition, standard iOS scrolling bar, animation-frame, accessibility
or legacy-runtime claim. No proof of coexistence with yet-unimplemented subtitles
or search. No redundant production edge-appearance setter is justified.

### Android — distinguish fixed bars from collapsing bars

API 37 Pixel_9_Pro_Fold (`emulator-5554`), MDC 1.14.0 Expressive DayNight dark,
debug. One instrumentation test passed in 28.818 s. NativelyAppBar is compared with
independently constructed MaterialToolbar/CollapsingToolbarLayout/AppBarLayout
using equivalent themes and public styles. Both receive native NestedScrollView
bodies. This is native mounted input/rendering, not a fresh Dart Scaffold/envelope
integration run; the earlier state probe above separately uses the actual envelope.

| Mode | Edge / scrolled / returned bar pixel differences | Native lift state | Input |
| --- | --- | --- | --- |
| Standard fixed | 0 / 0 / 0 | No AppBarLayout association | Both Save taps pass |
| Medium static | 0 / 0 / 0 | No AppBarLayout association | Both Save taps pass |
| Large static | 0 / 0 / 0 | No AppBarLayout association | Both Save taps pass |
| Medium collapsing | 0 / 0 / 0 | false / true / false, both controls | Both Save taps pass |
| Large collapsing | 0 / 0 / 0 | false / true / false, both controls | Both Save taps pass |

Fifteen settled `View.draw(Canvas)` pairs match exactly in the bar bounds.
Swipe input uses real pointer DOWN/MOVE/UP sequences; after scroll settles, actual
Save taps increment the expected cumulative count exactly once each (ten total).
Return uses `scrollTo(0, 0)` and native `setExpanded`, **not** a real return gesture.
Fixed bars retain their fixed native surface: do not describe that as linked lift
or collapse. Collapsing bars visibly show compact/lifted native treatment. The
screenshots below show both stacked reference panes, edge top row and scrolled
bottom row; columns are standard, static medium, static large, collapsing medium,
collapsing large. No frame-by-frame animation or physical display claim.

![Android five native modes, edge and scrolled](android-scroll-under.png)

[Retained source](JointScrollUnderRenderedProbe.kt.txt) ·
[Final-run excerpt](rendered-android.excerpt.log).
Copy source to the matching `examples/counter/android/app/src/androidTest/kotlin/`
package, build/install the app and test APKs, then:

```sh
adb -s emulator-5554 shell am instrument -w -r \
  -e class com.natively.android.JointScrollUnderRenderedProbe \
  com.natively.counter.test/androidx.test.runner.AndroidJUnitRunner
```

Earlier disposable attempts exposed fixture errors: a Light-only reference theme
against DayNight, then an assertion before pointer input finished delivery. Both
were corrected in the retained source; neither established a production mismatch.
The final run is PID 24686 in the excerpt. No full build logs/videos are included.

### Restoration and limits of this follow-up

Both Control Swift files were restored byte-for-byte; the disposable instrumented
Android source was removed after retaining the exact source. Production sources
and the owner example/Xcode changes remain unchanged. Six specific excerpt names
are unignored, without `!*.log`. Full screenshots/build logs remain local under
`/tmp/natively-appbar-joint-audit`, not committed artifacts. The new PNG contact
sheets, sources and excerpts above are retained evidence.

See the [single six-area progress matrix](../../../reports/joint_appbar_capability_audit_2026-10-27.md#single-progress-matrix--all-six-agreed-areas)
for current support, approved subtitle/alignment/v15 implementation, bounded
wrapping scope and the separate Proposed search decision. Earlier proposal status
in this report is historical and superseded by the approved follow-up below.
Existing rendered behavior passing does not complete that work or Phase 15.

Final follow-up checks: root `dart test test/tool` was rerun after these proposal
and evidence updates: **34 passed**. Diff whitespace checks passed. Saved-copy
comparisons confirm both Control Swift files and NavigationPageTests are restored
byte-for-byte; both disposable Android probe sources are absent. Owner example
and Xcode hashes match the audit baseline. The index remains empty and there are
no XCTestDevices clones. No production sources were changed by this follow-up.

## Approved subtitle/alignment implementation follow-up

The subsequently approved first slice is now implemented. See
[contract, fresh validation and limits](subtitle-alignment.md); the earlier
no-production-change statements describe their dated historical probes, not this
implementation. Search remains Proposed and Phase 15 remains open.

## Android retained subtitle theme correction

[Root causes, focused native and complete Dart/v15 application acceptance,
before/after captures and restoration](subtitle-theme-followup.md). Two native
regressions fail before their corrections; final 13 focused native tests and two
application input tests pass. Broader acceptance remains open.

## iOS subtitle navigation transition follow-up

[Independent UIKit comparison, transition frames, retained updates and limits](subtitle-navigation-followup.md).
The reported disappearance is reproduced on iOS 26.4 in both the full-example Dart
fixture and a direct UIKit reference. iOS 27.0 stays readable in matched inspected
frames. No production correction is validated or retained. Settled input tests
passing does not establish transition legibility. **Owner decision, 2026-10-27:**
keep native defaults and accept the exact documented 26.4 limitation; do not add a
hard-edge workaround. The [reduced remedy report](subtitle-navigation-remedy-followup.md)
retains the independent no-subtitle reproduction, backdrop dependence and readable
27.0 comparison. This is an unfixed native limitation, not a Natively correction.
See the [combined implementation/commit review](subtitle-alignment-commit-review.md)
for scoped readiness, packaging and remaining acceptance gaps. No commit has been made.
