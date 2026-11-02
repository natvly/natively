# Originating AppBar and ListView movement during search — 28 October 2026

**In the inspected fixture, the top AppBar and list movements match independent UIKit, with restoration after dismissal. No additional Natively geometry correction was established or retained.** This is a bounded comparison, not acceptance of every movement in the owner's recording or of complete search.

Owner input: `/Users/binemmanuel/Downloads/ScreenRecording_10-28-2026 11-12-14_1.MP4` (owner file preserved). The two reported concerns are originating AppBar motion and originating list motion; keyboard activation and the white results surface are not substituted as the issue.

## Comparison and method

Independent `UINavigationController` + `UISearchController` + ordinary UITableView and a separate Dart application fixture using Natively's actual AppBar/search/ListView. Both have Documents title, subtitle, leading activation and a trailing item. Programmatic opening through leading and tapping the native search entry were exercised, initially expanded and then from a scrolled/collapsed page; native Cancel/Close dismissal and repeated reopening followed. Geometry classification uses the measured bar height, not merely the driver's `collapsed` loop label. If the native entry is not hittable, the driver swipes down to expose it; recorded collapsed cases still settled at 54 pt before activation.

Existing iPhone simulators only: 26.4 dark and 27.0 light, Debug, pinned Flutter Zero. UIKit reference built independently in the disposable Control app. No physical device, performance or finger-latency claim. [UIKit app with telemetry](SearchGeometryUIKit.swift.txt), [UIKit XCTest](SearchGeometryUIKitTests.swift.txt), [Dart fixture](SearchGeometryAcceptance.dart.txt), [Natively XCTest methods](AsyncSearchControlTests.swift.txt). The reference app already includes telemetry; [separate telemetry source](SearchGeometryTelemetry.swift.txt) is for inspection, not a second copy to append.

Temporary public-API CADisplayLink sampling every third tick records `CACurrentMediaTime`, actual search activity, owner/nav/list window rectangles and presentation-layer rectangles, content offset, content/adjusted insets, safe area and keyboard end-frame notifications. CSV exports retain model geometry; raw JSON also retains presentation-layer values. Every ten samples are persisted, so up to nine terminal samples can be missing. Sampling is not every display frame; native timestamps are not synchronized to the video clock. Video strips have relative crop timestamps only. Use ordered phases and visual inspection, not calculated frame/finger latency.

| Runtime | Reference | Natively | Recorded samples |
| --- | --- | --- | --- |
| iOS 26.4 | 1 test passed, 46.596 s | 1 geometry test passed, 32.414 s | 710 / 550 |
| iOS 27.0 | 1 test passed, 47.487 s | 1 geometry test passed, 30.799 s | 660 / 460 |

[Fresh outcomes](origin-geometry-tests.log), [phase summary](geometry-summary.json), CSV [reference 26.4](geometry-reference26.csv), [Natively 26.4](geometry-natively26-clean.csv), [reference 27.0](geometry-reference27-clean.csv), [Natively 27.0](geometry-natively27-clean.csv). Four open/close cycles per clean run. Actual run duration differs because native reference/Natively input acquisition differs; no speed comparison follows.

## AppBar finding

For **both runtimes and implementations**, expanded resting bar height is **125.333 pt**. Search hides it to **0**, then dismissal restores **125.333**. Collapsed resting height **54 pt** similarly becomes 0 and restores 54. The owner root remains `(0,0,440,956)` through these measured cycles. Inspected transition frames show UIKit's native changing bar/underlying-content relationship, not a Natively-only second bar jump. The title's return is assessed through transition playback, not just a settled screenshot.

[26.4 native dismissal strip](geometry-reference26-dismissal.jpg) / [26.4 Natively](geometry-natively26-clean-dismissal.jpg); [27.0 native](geometry-reference27-clean-dismissal.jpg) / [27.0 Natively](geometry-natively27-clean-dismissal.jpg). Each strip is a 1.5 s top-region crop sampled at 10 fps; it shows the bar and upper rows, not the entire scroll viewport. Full local recordings are identified in [the manifest](exit-and-geometry-local-artifacts.json).

Source trace: existing search association attaches when page identity changes; programmatic activation sets native `isActive`. Content-scroll association is identity-based. No new navigation-time title replay, inset override or bar-frame compensation was added. This evidence does not call every possible navigation/search transition correct; the accepted, unfixed iOS 26.4 backdrop/title-legibility limitation remains separate and unchanged.

## ListView finding

Both implementations change adjusted top inset **187.333 → 62 → 187.333 pt** in the expanded cycle. Their resting offset follows **−187.333 → −62 → −187.333**, a **125.333 pt** delta matching the disappearing native bar. On the scrolled/collapsed page, adjusted top is **116 → 62 → 116** and the list offset changes **+54 pt**, then returns:

| Run | Before → active → dismissed offset Y (pt) |
| --- | --- |
| UIKit 26.4 / UIKit 27.0 / Natively 26.4 | 477.667 → 531.667 → 477.667 |
| Natively 27.0 | 490.333 → 544.333 → 490.333 |

Different starting scroll distances make the absolute 27.0 offset unsuitable for cross-app equality; the independently observed **54 pt delta and restoration** are the comparison. No accumulated resting-offset drift was observed across the measured cycles. The visible originating rows move with the same native inset/bar transition; this is not evidence to freeze them or add a compensating offset.

Keyboard is a distinct structural difference. In the **26.4 native-entry** run, Natively's scroll viewport changes **956 → 611 → 956 pt** while the root stays 956, reflecting existing Scaffold `resizeToAvoidBottomInset`. The reference UITableView viewport stays 956 and its adjusted bottom inset changes **86 → 415 → 86**. Natively's adjusted bottom is **86 → 70 → 86**, with safe bottom 415 and keyboard end frame y=611/h=345. These are different existing keyboard avoidance models, not the common top-bar displacement. No double top-inset accounting or persistent offset shift was established. On the clean 27.0 runs no actual on-screen software keyboard was captured, so this does **not** verify 27.0 software-keyboard geometry.

Existing `applyCurrentLogicalOffset` active-interaction/status-return adoption and prepared-window protections remain. The probe did not log every offset write or Dart layout invocation; it therefore cannot prove zero framework writes throughout every presentation sample. Matched measured movement, source trace and transition inspection establish the narrower outcome above. No scrolling or search geometry production change was retained for this investigation.

## Restoration and limits

Temporary telemetry removed; native host and Control test file matched their pre-probe byte snapshots. Independent reference sources restored. Disposable Dart and native drivers removed from application paths after retaining the sources above. [Restoration record](exit-geometry-restoration.json) records protected hashes and external Xcode change separately; existing owner edits were not overwritten. Raw videos/logs remain local, not in Git.

Not verified here: interactive/cancelled search-presentation gestures beyond native Cancel/Close, all theme/backdrop combinations, real 27.0 software keyboard, arbitrary list geometry/very deep offsets, iPad, physical device and display-hitch measurements. The owner recording is not asserted pixel-identical to this fixture. Complete Android matched native-motion, accessibility and actual IME/back acceptance remain open in [the publication/search follow-up](retained-exit-publication-followup.md).

Existing abstractions inspected: `NativelyAppBarSearch.attach/setActive`, managed content-scroll association, `NativelyScrollView` offset adoption, Scaffold existing inset allocation and presentation-local environment.
Reason a new abstraction is necessary: **none**.
Ownership analysis: Dart owns application content and structural constraints; Natively translates layout/environment and retained association; UIKit owns search/navigation animation and native scroll adjustment. Platform requirement: native presentation must remain authoritative while active. Existing ownership was sufficient for the measured top transition; a guard, frozen frame or offset replay would fight the matching native behavior.

Flutter API verified: prior pinned **3.47.2** AppBar/Scaffold audit reused; this probe adds no public API. Intentional deviation: native search is a Natively extension, not Flutter SearchAnchor animation/geometry.
