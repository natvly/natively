# Adaptive AppBar search — proposal probes, 27 October 2026

**Current status, 28 October:** the approved Android construction-theme correction and ADR-0026 restricted nested entries/ordinary retained exits with **ABI 8 OPEN exit manifest** are implemented. Fresh full-bootstrap sequences and real async results/input checks pass on Android API 37 and iOS 26.4/27.0. See [publication correction, compatibility proof, fresh counts and remaining gaps](retained-exit-publication-followup.md). The earlier retained-exit blocker below is historical, not current. The latest [remaining-acceptance follow-up](remaining-acceptance-followup.md) adds real IME/candidate, back-cancellation, software-keyboard and iPad checks. TalkBack traversal failed; accessibility, older-runtime and complete matched-motion acceptance remain open.

**Originating-page movement:** [independent UIKit comparison](originating-page-search-geometry.md) found matching bar/inset/list-offset transitions and restoration in the inspected expanded/collapsed, leading/native-entry fixtures on both runtimes. No additional geometry correction retained. Keyboard avoidance differences and untested cases are explicit; this is not universal visual acceptance.

**Historical proposal evidence below, not production search acceptance.** The
27 October probes preceded approval and production implementation. Statements
below about Proposed status and absent production code describe that historical
checkpoint, not the current checkout. Existing subtitle/alignment implementation
and its accepted, unfixed iOS 26.4 navigation-legibility limitation remain unchanged.

## Source, environment and method

Source HEAD: `773cd7c91fa65eb6a8d41a43684c5dec1389f297`, branch `phase/15-android-page-transition`, with pre-existing ADR index/task and owner example/Xcode edits. Native UIKit Control app: simulator Debug, Xcode XCTest. Android: MDC **1.14.0**, Material3Expressive theme with explicit contained SearchView style, API **37** Pixel_9_Pro_Fold emulator, Debug. Android fixture built with pinned Flutter Zero runtime `0.1.0-c61ae743ad8c7cf5ebd3152dd62442708f9987c7-f98b486b54eb4fa6237be0c29842fd0ef5c76412`; Java 17. No timing/performance claims.

Independent UIKit search/results controllers ran in the disposable Control app. Android independent MDC search components were inserted into the **actual published Natively route viewport**, alongside its unchanged Dart root. Application results were native probe buttons, not Dart-projected results. Input tests exercise containment feasibility; they do not establish the proposed results-local environment implementation.

Logs use monotonic native clocks (UIKit CACurrentMediaTime seconds; Android elapsedRealtimeNanos). Clocks are not aligned across devices and are not used for latency claims. Object addresses in UIKit excerpts are normalized. Retained log lines describe state, geometry and native input; build chatter is excluded.

## Fresh executed checks

| Run | Result | Evidence / bounded coverage |
| --- | --- | --- |
| iPhone, iOS 26.4 | 1 test passed, 28.848 s | Results hit/callback, query editing/submission, active theme/style/clear, dismissal/reopen, retained query/controller identity, removal while open, sheet owner close. |
| iPhone, iOS 27.0 | 1 test passed, 32.002 s | Same; extra cleared-style capture and immediate opposite activation/dismissal request. |
| iPad 13-inch M5, iOS 27.0 | 1 test passed, 45.493 s | Same latest test, native integrated placement and explicit close. Results controls have a visible fixture overlap; no complete results-layout acceptance. |
| Fold, API 37, basic contained search | 1 test passed, 11.781 s | Original Dart root remained direct viewport child; publication observation unchanged through editing/back/detach. |
| Fold, API 37, native two-toolbar AppBar-with-search | 1 test passed, 6.798 s | Title/subtitle plus search Toolbar, native leading/action configuration, same root/publication assertions and contained search lifecycle. Leading/action input not independently exercised in this run. |

[Test outcomes](test-results.log). These are five disposable probe executions, not five production regression tests or a full suite. The earlier Android basic fixture is superseded by the retained two-toolbar source; the iOS 26.4 run preceded the final opposite-request step and second capture in the retained XCTest source.

## Findings that determine the proposal

| Question | Observation | Consequence |
| --- | --- | --- |
| Where can results be reached? | Native result buttons inside UISearchController results VC and SearchView content container were visible and actually tapped; callback count became 1. Android IME did not cover the tested button. | Required application results subtree must project into that container, not remain in covered page content. New non-route local environment needs approval. |
| Android route invariants | Every recorded transition retained `rootParent=true`, `observed=true`; open-overlay detach retained root identity/publication. | Use a viewport sibling overlay; no reparenting the Dart root or second route coordinator. |
| Android component selection | AppBar-with-search overlay plus explicitly contained Expressive SearchView worked. Two native Toolbars were measured at actual width; observed assembly height 312 px, not a production constant. | Extend existing native intrinsic factory for search row. Overlay alone must not be assumed to select contained SearchView style. Static/collapsing production integration remains unimplemented. |
| Native query synchronization | SearchView.show copied SearchBar text. Programmatic replacement survived reopen when both native representations received application intent. | One Dart editing value; update closed entry and editor through existing intent path. No continuous replay. |
| Android back | Actual first Back hid IME and left SHOWN; next Back hid search. | Do not equate keyboard visibility with activity or impose UIKit's sequence. |
| Android predictive cancellation | Public BackEventCompat start/update/cancel retained SHOWN and query. | Suitable native lifecycle signal; **not actual system predictive-back gesture coverage**. |
| Android modal accessibility | Existing route root importance changed 0 → 4 while shown, then returned 0 on hide/detach. No focus return was observed (`focus=false`). | Native isolation works in this fixture; TalkBack traversal/focus restoration still required. Do not claim flags prove accessibility acceptance. |
| UIKit activity | didPresent normally had active=true while firstResponder=false. On immediate opposite request, didPresent could report active=false, followed by didDismiss. | Publish deduplicated completed activity using callback plus actual native state, never callback name or keyboard alone. Last case observed on 27.0 only. |
| UIKit adaptive placement | Current iPhones put native search at bottom; iPad27 integrated it at top with retained title/subtitle/actions. iPad did not expose the iPhone Cancel target; explicit close remained usable. | Automatic native placement; public close independent of a particular visible cancel button. No forced common geometry. |
| UIKit removal and sheet close | Search association removed while active; owning sheet closed while active. Late/duplicate dismissal callbacks appeared on 26.4. | Teardown retires node/listeners and ignores later events. No new acknowledgement/queue. Android actual page/sheet teardown not executed. |
| UIKit styling/theme | Same editor retained identity through native light/dark, public purple text override and clearing to nil/dynamic label color. Actual typed query and results input worked. | Supports a bounded editor-only styling proposal, not arbitrary search-surface styling. Full partial-font/state matrix remains implementation acceptance. |

[Android observations](android-observations.log) · [iOS 26.4](ios26-observations.log) · [iOS 27.0](ios27-observations.log) · [iPad 27.0](ipad27-observations.log).

### Inspected settled captures

- [iOS 26.4 active, dark](ios26-active.png): readable native query and result controls; does not disprove the separately accepted navigation-transition defect.
- [iOS 27.0 active](ios27-active.png) and [style cleared/reopened](ios27-cleared.png): query, results and controls remain visible. Logs supply same-identity/theme ordering.
- [iPad 27.0 active](ipad27-active.png): integrated placement; **Result 1 and Remove active labels overlap in the manually framed probe**. This is a fixture layout defect, not evidence that Natively's unimplemented results layout is correct.
- [Android active](android-active.png): native contained search, query, result button and IME. No native-motion fidelity claim from this settled image.

## Reproduction sources and commands

Retained sources are disposable reference fixtures, **not production architecture**:

- [UIKit app](UIKitSearchProbe.swift.txt), [XCTest](UIKitSearchProbeTests.swift.txt).
- [Android probe](SearchContainmentProbeTest.kt.txt), [Expressive styles](search_probe.xml.txt).

For a reproduction, first preserve current files/hashes. Temporarily copy the UIKit sources to `tool/ios_navigation_control/AppDelegate.swift` and `ControlTests.swift`, then run:

```sh
xcodebuild test -project tool/ios_navigation_control/Control.xcodeproj \
  -scheme Control -destination 'platform=iOS Simulator,id=<existing-simulator-id>' \
  -parallel-testing-enabled NO -only-testing:ControlTests/ControlTests/testSearchContainment
```

Use an existing iPhone 26.4, iPhone 27.0 or iPad 27.0 simulator. To reproduce precisely the recorded 26.4 revision, omit the final Interrupt tap/assertion and second screenshot attachment. No runtime download is required by this record.

For Android, temporarily install the retained source at `examples/counter/android/app/src/androidTest/kotlin/com/natively/android/SearchContainmentProbeTest.kt` and styles at `app/src/main/res/values/search_probe.xml`. Build the existing routed fixture (not the owner's example):

```sh
<the-pinned-flutter-zero>/bin/flutter build apk --debug -t lib/app_bar_leading_acceptance.dart
cd android
JAVA_HOME=<jdk-17> ./gradlew app:assembleDebugAndroidTest
adb -s emulator-5554 install -r ../build/app/outputs/flutter-apk/app-debug.apk
adb -s emulator-5554 install -r ../build/app/outputs/apk/androidTest/debug/app-debug-androidTest.apk
adb -s emulator-5554 shell am instrument -w \
  -e class com.natively.android.SearchContainmentProbeTest \
  com.natively.counter.test/androidx.test.runner.AndroidJUnitRunner
```

Resolve current APK output locations from the build if tooling changes. Source uses package-internal route observations for invariant assertions, public MDC APIs for search behavior. Remove only disposable files and restore backed-up Control files byte-for-byte afterward. Do not modify the owner's example or project. Raw build logs/xcresults remain local under `/tmp/natively-search-proposal/`; they are **not included in Git** and are not durable evidence links.

## Limits and remaining acceptance

No production AppBar.search, codecs, Dart results projection or new local environment exists yet. No actual older supported runtime, screen-reader traversal/focus restoration, Android page/sheet teardown, real predictive-back gesture, complete UIKit interactive-pop cancellation, RTL/large-text search matrix, Android same-mounted style/theme matrix, or full static/collapsing search assembly is verified. These are named implementation gates, not supported-feature claims. Probe focus observations do not establish accessibility focus restoration. A public cancellation method call does not establish system gesture integration.

The relevant implementation questions are answered sufficiently to request approval: results containment is feasible without changing route publication; native lifecycle signals exist; platform differences need not be emulated. Results-local structural environment, public intent and precise search capability/wire remain Proposed. No broader survey is necessary before that decision.

## Restoration and ownership

[Restoration hashes](restoration.json) match the original Control files and protected example/project. Live disposable Android source/styles were removed after retaining the text sources. No simulator was created; no XCTestDevices clone directory remained. No physical device, staging, commit or push.

Existing abstractions inspected: NativeControlElement presentation-root handling, existing scoped environment/LayoutOwner, native TextField editing/events, AppBar factory and intrinsic cache/transport, route viewport/publication checks. Reason an extension is necessary: a modal results container needs a real local geometry/environment; ordinary page-body projection cannot provide visible modal results. No new renderer or navigation coordinator.

Ownership analysis: Dart owns results composition, constraints and application intent; Natively owns association, projection, current event delivery and teardown; UIKit/MDC own editor, modal presentation, adaptive placement, focus/IME and native motion. Platform requirement: results must be inside native modal content and isolated accessibly. Existing ownership is insufficient only for the proposed non-route results-local environment, which requires explicit approval. Pinned Flutter AppBar audit is reused; proposed search is a Natively extension, not SearchAnchor compatibility. Phase 15 stays open.
