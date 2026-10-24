# ADR-0041 hidesBackButton swipe probe — 2026-10-23

Disposable independent UIKit Control app, fresh launch/push for each case.
Real XCUITest edge (x=.01) and content (x=.35) drags to x=.95 at y=.55.
Only hidesBackButton differs from the baseline. No gesture overrides.

| Runtime | Baseline edge | Baseline content | Hidden back edge | Hidden back content |
| --- | --- | --- | --- | --- |
| [iOS 27.0](ios27.log), 394B2939-328F-412D-9199-74C45E9164E6 | Pop | Pop | Remains detail | Remains detail |
| [iOS 26.4](ios26.log), 21D1D23A-4F67-45D6-8002-4522F9BC3403 | Pop | Pop | Remains detail | Remains detail |

Each four-case test passed. Results support retaining UIKit behavior without
compensation; they do not establish earlier-OS behavior.
AppDelegate.swift and ControlTests.swift restored byte for byte (SHA-1 respectively
820ff63bbcaba14b93e6687b9f389ce25264a94d and
1ebff3646567bae415694e2f5f6b4a01a7045b5d).
Full disposable result bundles remain outside the repository at /tmp/adr41-probe.

## Approved implementation validation

| Target | Result | Evidence |
| --- | --- | --- |
| iOS 27.0, original target above | Full native: 142 tests, 1 pre-existing skip, 0 failures; real Natively XCUITest passed | [excerpt](implementation-ios27.excerpt.log) |
| iOS 26.4, original target above | Full native: 142 tests, 1 pre-existing skip, 0 failures; real Natively XCUITest passed | [excerpt](implementation-ios26.excerpt.log) |
| Pixel_9_Pro_Fold, emulator-5554 | 1 instrumentation flow passed in 4.707 s | [flow](android-flow.log) |
| Android host | 205 unit tests, 0 failures/errors | [summary](validation.excerpt.log) |
| Dart | widgets 921; natively 109; engine 95; framework 55; tool 33; all pass | [summary](validation.excerpt.log) |
| Final scope assertions | mounted router 2; nearest/root lookup 1; pass | [summary](validation.excerpt.log) |
| Analyzer | No issues | [summary](validation.excerpt.log) |

The permanent fixture is `examples/counter/lib/app_bar_leading_acceptance.dart`.
Each iOS real-touch case starts fresh: system back swipes pop; custom leading
prevents edge/content pop; tapping it increments the counter; removing it restores
swipe-back. Native tests check retained left/trailing identities and atomic invalid
leading rejection.

The Fold flow verifies implied up returns home, a custom leading callback does
not pop, one trailing action remains, system back works, and an actual edge-back
gesture returns home. The existing external UiAutomator connection was left alone.
Run with `-e externalBackGesture true`: after logcat tag NativelyLeading reports
`READY predictive-leading y=1200`, the harness used
`adb -s emulator-5554 shell input swipe 1 1200 700 1200 350`.
Ordinary runs use UiAutomation injection when that connection is available.
No production gesture compensation was introduced.

Earlier attempts exposed test orchestration limits: app-targeted pointer injection
did not reach the system edge gesture; input before navigation settlement was
correctly rejected; one unpinned rebuild loaded the wrong entry point. The passing
run pins the target and waits on the existing native idle signal. These failed
attempts are not counted as passing evidence.

Dart scope tests cover root/pushed pages, modal/sheet non-implication, nearest nested
scope, two up events producing one pop, and stale events after retirement. Native
Android unit tests cover RTL placement, accessible names, disabled input, removal,
and retained trailing items. No earlier-iOS runtime claim is made.

The prerequisite disposable probes were restored before implementation. The new
ControlTests flow is intentional permanent regression coverage. Generated iOS
launch target was restored to `lib/icon_button.dart`; XCTestDevices is empty.
No simulator targets were deleted. Phase 15 remains in progress; nothing committed.
