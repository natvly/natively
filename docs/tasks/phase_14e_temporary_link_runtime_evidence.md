# Phase 14E — temporary HTTPS association runtime evidence

**Date:** 2026-10-07. **Scope:** one disposable Cloudflare Quick Tunnel for
the Counter Router example. Phase 14E and Phase 14 overall remain **IN PROGRESS**.
This is targeted native-delivery evidence, not Phase 14E completion acceptance.

The project owner has approved deferring **normal physical-device iOS Universal
Link association and OS selection against a production sample application's real
domain**. The Debug/Profile Notes-to-Safari observations below remain historical
failed selection evidence, not a passing association claim. The future sample
app must prove signed identity, Associated Domains, AASA, normal physical
selection, cold/warm navigation and native interaction on its production domain.
Framework iOS callback/runtime checks remain required during Phase 14E. The
acceptance-timing amendment is accepted in
[ADR-0033](../adr/0033-deferred-physical-ios-universal-link-association.md)
by the project owner's 8 October 2026 approval.

The test origin is
`https://higher-baptist-returns-calculations.trycloudflare.com`, with application
prefix `/app`. The local association server at `127.0.0.1:8765` serves
`/.well-known/apple-app-site-association` and `/.well-known/assetlinks.json`;
`cloudflared tunnel --url http://127.0.0.1:8765 --no-autoupdate` exposes it.
`example/counter/natively_links.json` supplies the same origin and prefix to
the generated Android App Link filter, iOS associated-domain entitlement, and
Dart application mapper. The tunnel address is temporary and must be replaced
for persistent application association. The Android statement targets the
current Counter debug signing certificate, not an untested release certificate.

| Check | Observed result |
|---|---|
| Public association responses | HTTPS GET of both well-known files returned HTTP 200 and the configured app identifiers. Apple's association CDN returned HTTP 200 with `Apple-From` pointing at the AASA URL. |
| Android association | `adb shell pm get-app-links com.natively.counter` reported the tunnel domain `verified` with the same SHA-256 certificate fingerprint as `assetlinks.json`. |
| Android cold delivery | On the existing Android 16 emulator, `am force-stop`, then `am start -W -a android.intent.action.VIEW -c android.intent.category.BROWSABLE -d https://higher-baptist-returns-calculations.trycloudflare.com/app/store/42/product/100` **without an explicit package** selected `com.natively.counter/.MainActivity` and reported `LaunchState: COLD`. Product 100 opened directly, with Store 42 beneath it and no Home-first presentation. Native Back revealed Store 42, whose Push product button responded. |
| Android warm delivery | A second `am start -W` to `/app/store/99`, also without an explicit package, reported delivery to the already running top-most `com.natively.counter/.MainActivity`. The Android UI hierarchy then contained Store 99. A diagnostic `onNewIntent` log confirmed that callback on the rebuilt app; the diagnostic log was removed afterward. |
| iOS simulator cold URL dispatch | On the existing iPhone 17 Pro iOS 26.0 simulator, after terminating the Counter app, `xcrun simctl openurl` for `/app/store/42/product/100` opened Product 100 directly in the Counter app. |
| iOS simulator warm URL dispatch | `xcrun simctl openurl` for `/app/store/99` while the app was running changed the visible route to Store 99. |

These are OS URL-dispatch and association-file observations, distinct from a
Dart `goPath` test. Android selected the app for test intents without a package
override and reported the domain verified. iOS `simctl openurl` exercised the
app's cold/warm handling, and Apple's CDN fetched the AASA file. However, the
installed simulator app's code signature contained an empty entitlement payload
even though the generated Xcode project names the associated-domains entitlement.
Therefore this simulator run does **not** independently establish normal
Universal Link association on a signed physical-device build. Profile mode was
unavailable for the iOS simulator; this record makes no profile, physical-device,
Release/AOT, policy-race, focus/IME, or full permanent-gate claim. The earlier Android warm
attempt that did not visibly navigate occurred before the rebuilt run; the exact
cold-to-warm sequence passed on the rebuilt app, but the earlier result is not
retroactively relabelled as a pass.

## Signed iOS Universal Link follow-up — 7 October 2026

The original iOS simulator artifact above had an empty signed-entitlement
payload. A fresh **physical-device Debug build**, produced with
`xcodebuild -project Runner.xcodeproj -scheme Runner -configuration Debug -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath /tmp/natively-phase14e-signed-build DEVELOPMENT_TEAM=7297224799 CODE_SIGN_STYLE=Automatic build`
from `example/counter/ios`, completed with `BUILD SUCCEEDED` (one build, zero
build failures). Its exact artifact is
`/tmp/natively-phase14e-signed-build/Build/Products/Debug-iphoneos/Runner.app`.
The generated Xcode configuration selected
`lib/navigation_router_main.dart`; the built Dart kernel contains that entry
point and its Router example controls. This identifies the candidate artifact;
the installation result is recorded below.

`codesign -dv --verbose=4` reports bundle ID
`com.natively.example.counter`, Team ID `7297224799`, and Apple Development
signing. `codesign -d --entitlements :-` shows application identifier
`7297224799.com.natively.example.counter` and the actual signed entitlement
`com.apple.developer.associated-domains` containing
`applinks:higher-baptist-returns-calculations.trycloudflare.com`. Its embedded
`iOS Team Provisioning Profile: com.natively.example.counter` was created on
7 October 2026 and admits Associated Domains. This **supersedes the earlier
empty-entitlement finding for this fresh artifact only**, not for the old
installed simulator app.

The disposable HTTPS origin remained reachable and returned HTTP 200 for
`/.well-known/apple-app-site-association`. Its AASA app ID was corrected to
`7297224799.com.natively.example.counter` while retaining the configured
`/app` components. This correction changed only the disposable association
server under `/tmp`, not repository application configuration. At 19:44 UTC,
Apple's association CDN still returned HTTP 200 with the **previous** app ID
`9N3BRJ9TBD.com.natively.example.counter`, so a reachable origin alone did
not establish OS association for the newly signed Team ID.

At that check, the intended physical iPhone 14 Pro Max
(`00008120-000C4CA61168C01E`, iOS 27.0.1) was initially unavailable to
Xcode. After the owner connected and unlocked it, `xcrun devicectl device
install app --device 00008120-000C4CA61168C01E
/tmp/natively-phase14e-signed-build/Build/Products/Debug-iphoneos/Runner.app`
failed once **before installation**. iOS reported
`MismatchedApplicationIdentifierEntitlement`: the currently installed Counter
app has `9N3BRJ9TBD.com.natively.example.counter`, whereas the new build has
`7297224799.com.natively.example.counter`. The new build therefore cannot
upgrade the existing app in place. The old app was initially preserved because
removal erases its local data. The owner then explicitly approved removing
Counter from the iPhone 14 Pro Max. `xcrun devicectl device uninstall app
--device 00008120-000C4CA61168C01E com.natively.example.counter` succeeded,
followed by the same `device install app` command above. The device reported
the new installation at
`/private/var/containers/Bundle/Application/E2E7CACB-C800-4E7B-A3B3-B748FB669E05/Runner.app/`
with bundle ID `com.natively.example.counter`. The freshly signed artifact is
now installed on this iPhone. The failed in-place upgrade remains historical
evidence, not the final installation outcome.

At 19:47 UTC, a query to Apple's association CDN returned the new Team ID,
but the canonical no-query CDN response still returned the old Team ID. A
subsequent canonical check after installation still returned the old ID
(`Age: 18212` seconds). At 19:52 UTC, even a `Cache-Control: no-cache` request
to the canonical endpoint returned the old ID with `X-Cache: TCP_HIT` and
`max-age=5687`. Apple can fetch the corrected origin, but the normal
association response has not yet adopted it.

With Counter closed on the physical iPhone 14 Pro Max (iOS 27.0.1), the owner
tapped `https://higher-baptist-returns-calculations.trycloudflare.com/app/store/42/product/100`
from Apple Notes once. The phone switched to **Safari**, not Counter. This is
one executed normal user-initiated HTTPS selection attempt and one failure of
Universal Link app selection for the installed new-team build. Because Counter
was not selected, no physical cold ingress, Product/Store hierarchy, warm link,
or link-origin native Back/retained-page result can be claimed. The observed
association mismatch is before Natively's native callback, URI ingress,
Router, and presentation paths; the `simctl openurl` results above remain
separate callback-plumbing evidence. Recheck normal selection only after the
canonical Apple association response identifies the installed app ID.

The owner then enabled Profile signing. A fresh physical-device **Profile**
build from `example/counter/ios` used
`xcodebuild -project Runner.xcodeproj -scheme Runner -configuration Profile -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath /tmp/natively-phase14e-profile-signed-build DEVELOPMENT_TEAM=7297224799 CODE_SIGN_STYLE=Automatic build`
and completed with `BUILD SUCCEEDED` (one build, zero build failures). The
artifact is
`/tmp/natively-phase14e-profile-signed-build/Build/Products/Profile-iphoneos/Runner.app`.
The older `example/counter/build/ios/Profile-iphoneos/Runner.app` remained
signed by Team `9N3BRJ9TBD` without Associated Domains and was not used.
`codesign` identifies the fresh Profile artifact as
`7297224799.com.natively.example.counter` with the signed
`applinks:higher-baptist-returns-calculations.trycloudflare.com` entitlement;
the embedded provisioning profile admits that app ID and Associated Domains.
`xcrun devicectl device install app --device 00008120-000C4CA61168C01E
/tmp/natively-phase14e-profile-signed-build/Build/Products/Profile-iphoneos/Runner.app`
upgraded the new-team Debug installation in place, and `devicectl device
process launch` launched Counter successfully. No second uninstall was needed.

The origin still returned HTTP 200 with the new Team ID, but a canonical Apple
association-CDN request made after the Profile build returned the old
`9N3BRJ9TBD.com.natively.example.counter` app ID (`Age: 18603` seconds).
The Profile build proves physical-device signing, installation and ordinary
launch; it does not by itself establish Universal Link selection or
Release/AOT ingress performance. With Counter closed, the owner made one
normal tap of the same `/app/store/42/product/100` link in Apple Notes after
the Profile installation. The phone again opened **Safari**, not Counter
(Profile Notes selection: zero app selections in one attempt). This is a
second observed selection failure, independent of the earlier Debug attempt.
No Profile cold/warm ingress, linked route hierarchy or native Back result is
claimed. The canonical Apple association response still identifying the old
Team ID is consistent with both failures; the device's private association
cache was not directly inspected.

## Android warm-link Back and revealed-page input — 7 October 2026

The project owner subsequently recorded a different failure: a warm link to
`/app/store/42/product/100` showed Product 100, but native Back revealed a
visually intact Store 42 whose buttons did not respond. The earlier cold Back
check and warm Store 99 delivery check above did not cover this sequence. They
remain valid at their recorded scope; the owner-observed failure is retained as
historical product evidence.

The production-path investigation found that the Store 42 native button, its
event listener, node ID, and containing Fragment view survived Product Back.
FragmentManager's committed-back callback temporarily resumed the revealed
Fragment, then its final back-stack change restored that Fragment's maximum
lifecycle to `STARTED`. Natively settled against that transient state. The
revealed page therefore remained outside the existing route input-admission
state even though its view was visible. The first failed boundary was the
Fragment lifecycle, before a Store button click could reach Dart. The repair
waits for the final back-stack callback, restores the retained revealed
Fragment to `RESUMED` through FragmentManager's existing lifecycle operation,
and only then observes settlement. It does not recreate Store, rebind all
events, synthesize a click, or change Router ingress semantics.

The mounted Counter Router regression launches Home, backgrounds the same
Activity, and delivers the verified HTTPS `ACTION_VIEW`/`BROWSABLE` URL without
an explicit target package. It asserts the original Activity and Navigator are
reused, Product 100 commits, and a real Android Back reveals the identical
Store 42 native button/root. It records FragmentManager stack and Fragment
lifecycle/view state, button click-listener state, and native node IDs at Home,
Product, and revealed Store. Each touchscreen injection is counted at the
existing native `onPressed` dispatcher exactly once; the resulting visible,
idle committed hierarchy demonstrates that the event crossed the FFI/Dart
callback, Router/Navigator request, native preparation, and settlement path.
The post-Back Store Fragment is `RESUMED`, its retained controls are attached,
enabled and clickable, and no hidden Product Fragment overlays it.

Each row below ran from a fresh warm-link reproduction on the existing Android
16 / API 36 emulator using `navigation_router_main.dart`. These are separate
executions of
`MountedNavigationRuntimeTest#publicRouterRevealedStoreReceivesRealTouch` with
`-e publicRouterStoreTouch true`, `-e routerStoreScenario W`, the verified
`-e routerWarmLink` URL above, and the listed `-e routerStoreAction` value.

| Action after warm-link Product Back | Executed | Result |
|---|---:|---|
| Push product 100 | 1 | PASS: one native press, Product commits; a second system Back returns to the same retained Store and its Go home action still commits. |
| Go home | 1 | PASS: one native press, Home commits; Home's Go to store 42 button accepts a real press and commits Store. |
| Replace with store 99 | 1 | PASS: one native press, Store 99 commits; Store 42 releases, the Fragment count excludes a duplicate Store, Store 99's Go home action commits, and Home controls work. |

The same three actions each passed once from ordinary non-link
`Home → go Store 42 → push Product 100 → pop Product` reproduction (`-e
routerStoreScenario C`). All three also passed once from ordinary push ancestry
(`scenario B`: Home → push Store 42 → push Product 100 → pop Product). A
separate `scenario B` Back control passed once: system Back returned from the
revealed Store to Home, and a real Home-button press committed Store 42 again.
A separate cold unqualified HTTPS launch (`scenario K`, push action) passed
once through Back and the same retained Store action. The
Router example does not expose the outgoing Store's result Future; the mounted
replacement test proves its native release and hierarchy, while the existing
logical replacement regression separately passed and proves an outgoing logical
route's result settles `null` after replacement with a fresh lifetime. These
two forms of evidence must not be described as one end-to-end observed Store
result Future.

The first Android page-motion correction removed Natively's page
`Slide(Gravity.END)` selection and tried
`TRANSIT_FRAGMENT_MATCH_ACTIVITY_OPEN`. That selects Activity-theme resources,
but AndroidX's predictive Fragment seeking is documented for Animator and
AndroidX Transition effects, not legacy Animation resources. This intermediate
selection was superseded before final acceptance. The current later-page push
declares `TRANSIT_FRAGMENT_OPEN`; FragmentManager reverses that semantic
transaction to CLOSE on Back and selects its own versioned Fragment effects.
The first page has no forward transition. Natively supplies no page Animator,
animation resource, transform, duration, or progress calculation. This is an
in-app Fragment transition, so it is not a claim of pixel parity with Android
Settings or its Activity/system transition. The earlier Counter recording at
`/tmp/natively-phase14e-page-motion-2.mp4` belongs to the intermediate build,
not this final transition selection.

Android's [FragmentTransaction reference](https://developer.android.com/reference/androidx/fragment/app/FragmentTransaction)
defines `setTransition` as selecting a standard transaction animation. Its
[Fragment predictive-Back guidance](https://developer.android.com/guide/fragments/animate#predictive-back-compatibility)
admits Animator and AndroidX Transition effects, but not legacy Animation or
framework Transition effects. The
[system Back guidance](https://developer.android.com/guide/navigation/custom-back/predictive-back-gesture)
places FragmentManager's back-stack callback ahead of system back-to-home
handling while that stack is nonempty. Natively supplies only the semantic
OPEN transaction; AndroidX chooses and runs its default visual. The existing
temporary post-terminal Back guard does not own accepted gesture progress.

This Android repair does not establish signed physical-device Universal Link
selection on iOS, lower-API Android appearance, or Phase 14E completion. Phase
14E and Phase 14 overall remain **IN PROGRESS**.

## Android emulator restart and Fragment 1.9.1 overlap — 8 October 2026

The same `Pixel_9_Pro` Android 16/API 36 emulator was restarted after a prior
1.9.1 test attempt lost the device. No AVD wipe was performed. Both the
`navigation_router_main.dart` Debug APK and its Android test APK were
reinstalled and the instrumentation target was present before execution.
The explicit warm `ACTION_VIEW` predictive-Back cancellation test passed
**1/1** with Fragment 1.9.1, where the same test had failed on 1.8.9. A
separate `onNewIntent` callback delivered while the gesture continued to a
commit passed **1/1**. Ordinary page and Material sheet predictive
cancellation/commit tests also passed **1/1** each in their matching Debug
fixtures. The affected Android JVM suites passed **45/45** presenter and
**29/29** decoder tests. These runs had zero skipped tests.

A fresh `navigation_router_main.dart` Release/AOT APK built with Fragment
1.9.1, installed on that API 36 emulator, and processed an explicit cold
`ACTION_VIEW` to `/app/store/42?tag=one`. `am start -W` reported a cold
Activity launch in 1035 ms; the subsequent UI hierarchy showed `Store 42`,
`Tag: one`, and enabled controls. An explicit warm `ACTION_VIEW` to the same
Activity with `tag=two` reported reuse of the top-most instance; the next UI
hierarchy showed `Tag: two` and the Store controls. Activity wait time is not
content-ready latency, and this check did not count bridge commands or
independently prove retained Fragment identity in Release.

The diagnostic that continued a forward synthetic touch release after an
external Activity launch caused a cancellation failed **4/4** on 1.9.1: a
second native Back start/commit was observed, followed by a prepared queued
reconciliation that did not settle. Two of those failures ran with a temporary
presenter experiment; that experiment was removed. This is tracked as an
unresolved W04/R06 interaction, not a passing OS commit observation. The
test's committed-gesture case therefore uses direct native callback delivery,
while its cancellation case uses a real explicit `ACTION_VIEW` Activity
launch. Neither establishes physical iOS Universal Link selection.

## Focused ingress-store and scene execution — 7 October 2026

These checks were executed after searching for prior run logs and finding no
recorded results for the existing test sources. They add native-store/scene
evidence; they do not prove Dart bridge idempotence or normal physical-device
iOS Universal Link selection.

| Check | Exact invocation and environment | Executed / passed / failed / skipped |
|---|---|---|
| iOS ingress store | `swift test --package-path native/ios --filter IngressStoreTests` on the macOS Swift package test host | 5 / 5 / 0 / 0 |
| Android ingress store | `clang++ -std=c++17 -O0 -g -I native/android/include native/android/tests/ingress_store_test.cpp -o /tmp/natively-ingress-store-test && /tmp/natively-ingress-store-test` on the macOS C++ test host | 4 asserted scenarios / 4 / 0 / 0 |
| iOS scene ownership | From `example/counter/ios`: `xcodebuild test -workspace Runner.xcworkspace -scheme Runner -configuration Debug -destination 'platform=iOS Simulator,id=A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B'` with `-only-testing:RunnerTests/RunnerTests/testSceneHasOneVisibleNativelyRootAndOneRuntimeOwner`, `-only-testing:RunnerTests/RunnerTests/testSceneColdActivitySelectsOnlyOneBrowsingDelivery`, and `-only-testing:RunnerTests/RunnerTests/testSceneRejectsUnorderedMultipleColdBrowsingActivities` | 3 / 3 / 0 / 0 on iPhone 17 Pro, iOS 26.0 simulator |

The native-store tests cover cold/warm sequence allocation, identical URI
identity, acknowledgement, unconsumed rebinding and malformed-initial rejection.
The scene tests cover one root/runtime owner, selecting one cold browsing
activity and rejecting an unordered ambiguous set. The exact remaining Dart
handoff and URI-origin interaction conditions are tracked by ID in the
[Phase 14E reconciliation](phase_14e_evidence_reconciliation.md).

The deterministic mounted bootstrap follow-up on 7 October ran
`dart test packages/natively/test/bootstrap_test.dart --name 'cold ingress rejects an imperative-only root before preparation'`
with 1/1 passed, 0 failed and 0 skipped. The full bootstrap file then passed
50/50, 0 failed and 0 skipped. An ingress URI presented to an imperative-only
`NativeApp` produced the explicit RouterDriver-required error before any native
prepare. This is an injected-scope contract check, not OS URI delivery; P05/R18
remain partially verified in the reconciliation.

### Final Android page-transition and lifecycle checks

The existing Android 16 / API 36 emulator ran the affected mounted tests with
their matching Counter application fixtures:

| Fixture | Test | Executed / failed | Observation |
|---|---|---:|---|
| `navigation_router_main.dart` | `publicRouterRevealedStoreReceivesRealTouch` | The independent W, C and B push/go/replace runs above; B Back 1 / 0; K push 1 / 0 | Warm, ordinary and cold revealed-page input; Back from Store and usable Home. |
| `navigation_runtime_main.dart` | `pageForwardKeepsPresenterDrawable` | 1 / 0 | Retained presenter drew before the pushed page; a middle-content drag did not navigate; IME consumed the first Back and the second Back restored the same usable Home. |
| `navigation_runtime_main.dart` | `firstRoutePushPop` | 1 / 0 | Initial page and ordinary page push/pop committed. The Activity monitor now allows 30 seconds for the measured 24.5-second cold `am start -W` launch; no navigation wait was lengthened. |
| `navigation_runtime_main.dart` | `pagePredictiveCancellationAndCommitThroughRuntime` | 1 / 0 | FragmentManager received start/progress/cancel, retained the same native detail after cancellation, then committed a subsequent Back and released once. |
| `navigation_nested_retirement_main.dart` | `nestedParentRetirementReleasesChildBeforeParentThroughRuntime` | 1 / 0 | Nested Navigator retirement and recreation worked with the matching fixture. |
| `navigation_sheet_main.dart` | `sheetPresenterRemainsAttachedBehindDialog`; `overlayRoutePushPop` with `sheet=true,nativeDrag=true`; `sheetPredictiveCancellationAndCommitThroughRuntime` | 1 / 0 each | Retained page presenter, Material drag dismissal, and Material-owned predictive cancellation/commit remained functional. |
| `navigation_modal_main.dart` | `overlayRoutePushPop` with `sheet=false` | 1 / 0 | Full-screen Fragment modal presented and dismissed over its page presenter. |
| `navigation_modal_retirement_main.dart` | `scopedRetirementDuringFullScreenModalPush`; `scopedRetirementDuringFullScreenModalPop` | 1 / 0 each | Scoped retirement waited for each full-screen modal transition's terminal outcome. |

The page-transition unit suite, `NativelyPageNavigationTest`, passed 44/44
after the production transition change. A first `firstRoutePushPop` invocation
against the public-navigation fixture and a nested-retirement invocation
against the wrong fixture failed at missing expected controls. Those invalid
fixture invocations remain failed historical runs; the matching fixture runs
above are the supported evidence. This record makes no lower-API or
device-wide visual-parity claim.

These mounted checks used the managed Counter Debug APK built separately for
each named `lib/<fixture>.dart` entry point, installed with `adb install -r`,
then invoked with `adb shell am instrument -w -e class
com.natively.android.MountedNavigationRuntimeTest#<test>` and the test's
documented opt-in arguments. They ran on the existing Android 16 / API 36
emulator with the pinned AndroidX Fragment 1.8.9 dependency. The full
repository verifier, `dart run tool/verify.dart`, passed all its steps on
7 October 2026; it does not substitute for these mounted Android results.
Both staged and unstaged `git diff --check` passed. The affected Android
portion of the permanent Phase 14 navigation smoke gate is **PASS** at the
recorded API 36 configuration; the previously accepted iOS gate evidence was
not rerun for this Android-only source change.

## Android saved-intent recreation — 7 October 2026

The mounted `recreatedRouterActivityDoesNotReplaySavedLink` test uses the
production `MainActivity` and the `navigation_router_main.dart` Debug fixture
on the existing Android 16 / API 36 emulator. It launches an unqualified
HTTPS `ACTION_VIEW` for `/app/store/42/product/100`, waits for Product 100 and
two committed pages, then calls `Activity.recreate()`. Android preserves the
original `ACTION_VIEW` as the replacement Activity's saved `intent`; the new
Natively host and root start at Home with one committed page instead of
replaying Product. A second unqualified `ACTION_VIEW` for the identical URL
then commits Product 100 with two pages. The Activity is `singleTop`, so this
last step exercises new warm delivery to the replacement Activity. This
proves the saved-intent versus new-delivery distinction for Activity
recreation. It does not cover Dart hot restart, late callbacks from an old
session, repeated delivery identity through Dart, or physical iOS association.

The exact fixture build and execution were:

```sh
cd example/counter
natively build apk --debug -t lib/navigation_router_main.dart
cd android
./gradlew :app:assembleDebugAndroidTest --quiet
cd ..
adb install -r build/app/outputs/flutter-apk/app-debug.apk
adb install -r build/app/outputs/apk/androidTest/debug/app-debug-androidTest.apk
adb shell am instrument -w \
  -e class com.natively.android.MountedNavigationRuntimeTest#recreatedRouterActivityDoesNotReplaySavedLink \
  -e routerRecreationIngress true \
  -e routerWarmLink 'https://higher-baptist-returns-calculations.trycloudflare.com/app/store/42/product/100' \
  com.natively.counter.test/androidx.test.runner.AndroidJUnitRunner
```

The final instrumentation result was **1 executed / 1 passed / 0 failed / 0
skipped** (`OK (1 test)`, 2.635 seconds). An earlier invocation failed 1/1
after 30 seconds because an `Instrumentation` launch monitor does not report
`Activity.recreate()`; Android logs showed the Activity did recreate. The
test-only correction observes the replacement `RESUMED` Activity through
AndroidX's lifecycle monitor. That failed harness run remains historical and
is not counted as passing production evidence. No production source or
navigation ABI changed for this check.

## Mounted location reconciliation — 7 October 2026

Two focused `router_refresh_test.dart` checks exercised the Router/Navigator
portion reached by native warm ingress:

```sh
dart test packages/natively_widgets/test/router_refresh_test.dart \
  --name 'routed location|query-only routed'
```

The run executed **2 tests / 2 passed / 0 failed / 0 skipped**. The
exact-location `go` retained the mounted page State and native presentation
and emitted no new native navigation command. A query-only `go` issued one
ordinary transaction, then committed the changed location while retaining
the same State and native presentation. The latter is the accepted ADR-0030
contract: query changes update immutable route configuration through
settlement without replacing compatible route identity.

The complete file was then run with
`dart test packages/natively_widgets/test/router_refresh_test.dart` and
passed **74 executed / 74 passed / 0 failed / 0 skipped**. Its count includes
the two focused checks above and must not be added to their count.

After those tests were added, `dart run tool/verify.dart` passed all dependency,
formatting, analysis, architecture, hygiene, root, conformance and package
steps in 48.01 seconds on this worktree. That aggregate pass does not replace
the native ingress and OS-delivery checks identified below.

An initial draft of the query-only assertion timed out 1/1 because it awaited
the operation without settling the required transaction. The corrected
fixture supplies that settlement; its first corrected run then failed 1/1
because the draft expected zero commands. That expectation contradicted
ADR-0030. These are historical test-design failures, not a production defect
or passing evidence. The final run above passed. Neither test injects a
native URI envelope, observes its acknowledgement, or measures Release/AOT
traffic, so W05 and W06 remain partially verified.

## Unmatched cold ingress — 7 October 2026

The mounted application-root regression injected `/missing` into
`NativeApp.router` while the Router's default location was `/`:

```sh
dart test packages/natively/test/bootstrap_test.dart \
  --name 'unmatched cold ingress does not prepare default Home'
dart test packages/natively/test/bootstrap_test.dart
```

The focused run passed **1 executed / 1 passed / 0 failed / 0 skipped**.
The complete file passed **51 executed / 51 passed / 0 failed / 0 skipped**;
these counts overlap. The cold startup operation errored with `ArgumentError`,
the committed location remained unset, and the native mutation stream contained
zero page preparations. The root-ready callback ran once. This establishes
that an unmatched mounted cold URI does not silently present the default Home.
It does not exercise a native malformed envelope, application-Zone error
reporting, or a warm URI against an already committed stack; C05 and R11 remain
partially verified.

After the unmatched-cold test was added, `dart run tool/verify.dart` passed all
dependency, formatting, static-analysis, module-boundary, hygiene, root,
conformance and package-test steps in **46.05 seconds**. This fresh verifier
includes the 51-test bootstrap file. It is repository verification, not a
native callback, OS association or Release/AOT measurement.

## Android Profile ingress sample — 7 October 2026

The existing Android 16 / API 36 emulator ran the Counter Router fixture from
`lib/navigation_router_main.dart` in Profile mode. The command
`natively run -t lib/navigation_router_main.dart --profile -d emulator-5554` built
`build/app/outputs/flutter-apk/app-profile.apk` (19.9 MB). Its first install
stalled while the emulator package manager stopped answering. That invocation
was interrupted; it is not a successful runtime run. After restarting the
**same** emulator without wiping data, the direct install returned `Success`:

```sh
adb -s emulator-5554 install -t -r build/app/outputs/flutter-apk/app-profile.apk
```

With that Profile APK installed, the bounded cold run used:

```sh
adb -s emulator-5554 shell am force-stop com.natively.counter
adb -s emulator-5554 shell am start -W -a android.intent.action.VIEW -c android.intent.category.BROWSABLE -d 'https://higher-baptist-returns-calculations.trycloudflare.com/app/store/42/product/100'
```

Android reported `LaunchState: COLD`, `MainActivity`, `TotalTime: 1032` ms and
`WaitTime: 1046` ms. The subsequent native UI tree contained `Product 100`
and the `Store 42` presenter beneath it, with Product controls present. A
package-free warm dispatch used:

```sh
adb -s emulator-5554 shell am start -W -a android.intent.action.VIEW -c android.intent.category.BROWSABLE -d 'https://higher-baptist-returns-calculations.trycloudflare.com/app/store/99'
```

It reported delivery to the already running top Activity, `TotalTime: 0` ms
and `WaitTime: 14` ms; the
native UI tree then contained `Store 99` and its controls. These are **one
cold and one warm Profile ingress execution**, both reaching the intended
hierarchy. `am start -W` measures Activity launch/dispatch, not Natively's
content-ready latency or frame time. The UI-tree observations establish the
committed destinations but do not measure per-frame bridge traffic or prove
absence of full-tree replay. V01 therefore remains **PARTIALLY VERIFIED**.

## Android Release native cold-error observation — 8 October 2026

On the restarted Android 16/API 36 emulator, the current Release Router APK
received two separate explicit cold `ACTION_VIEW` launches after `am force-stop`.
The first launch omitted URI data. `MainActivity` rejected it through the
native ingress store; the Dart runtime logged one `FormatException: Invalid
native ingress envelope` from `FfiIngressBridge.readInitial`, with no Home
presentation. The second launch carried the configured origin and `/app/missing`.
The native store admitted it, the Router reported one `Unmatched route` error,
and the UI tree contained no Home route. Both launches reached the app without
an Android process crash. These are real native-store/FFI cold handoffs and
default application-Zone error logs. They do not separately prove an explicit
application `runZonedGuarded` handler, asynchronous policy failure from a native
delivery, or duplicate forwarding. C05 therefore remains partial.

## Configuration-only navigation and accepted overlap repair — 8 October 2026

This record supersedes the earlier W06 blocker and W04/R05 failing-overlap
notes in the [reconciliation](phase_14e_evidence_reconciliation.md). The
project owner accepted ADR-0034 and its ABI amendment, and accepted ADR-0033
with only future production-domain physical iOS association/normal OS selection
deferred. No Phase 14E completion approval was given.

The original mounted W06 case failed before native preparation because the Dart
wire encoder rejected edit count zero. The original W04/R05 case failed after
an accepted page transition because its queued warm `go` retained the earlier
revision, top lifetime and desired stack. The repairs use the existing
transaction identity and queue: `prepare(editCount=0)` is capability-gated,
native hosts validate an unchanged nonempty projection and settle/release it
without a visual operation, while queued `go` resolves against the stack after
the preceding outcome. The changed configuration publishes only after native
settlement; native revision advances once and the presentation owner is retained.

| Verification | Executed / passed / failed / skipped | Boundary |
|---|---:|---|
| Mounted bootstrap `packages/natively/test/bootstrap_test.dart` | 68 / 68 / 0 / 0 | Includes original W04/R05 accepted overlap, cancel/rollback, W06 query-only through encoder, no-op and capability rejection. |
| `packages/natively_ffi/test/navigation_wire_test.dart` | 8 / 8 / 0 / 0 | Literal zero-edit wire round-trip, truncation and existing invalid-input rejection. |
| iOS `NavigationPageTests` in the `NativelyIos` package, iPhone 17 Pro iOS 26 simulator | 14 / 14 / 0 / 0 | UIKit host presenter; focused zero-edit test checks began/settled/release, revision, identity, stale/empty rejection and status replay. |
| Android `NativelyPageNavigationTest`, API 36 Robolectric | 45 / 45 / 0 / 0 | Android host presenter; focused zero-edit counterpart and ordinary presenter regressions. |
| Full `dart run tool/verify.dart` after the repair | all repository steps passed in 57.53 seconds | Dependency, format, analysis, module, hygiene, root, conformance and all package suites on that repair revision. |

The iOS and Android literal decoder cases also passed 1/1 each in their
respective focused simulator/Robolectric runs; these overlap the native suite
counts where applicable and are not additive.
The earlier macOS `swift test` invocation built UIKit sources but ran
zero UIKit tests, so it is not counted above. iOS counts come from the Xcode
simulator result bundle; Android counts come from the test XML. The 7 October
Android Profile cold/warm app executions above predate the W06 native change and
do not establish current OS-delivered query-only behavior or Release/AOT frame
traffic. The permanent mounted navigation smoke paths are tracked separately
and are not replaced by the host unit tests.

## Affected production runtime and AOT follow-up — 8 October 2026

The permanent Android smoke gate ran on the existing Android 16 / API 36
emulator with freshly rebuilt instrumentation and matching Debug app fixtures.
An initial run used an instrumentation APK last built on 7 October and failed
before the expected first page; it is not counted as a current regression.
After rebuilding the test APK and installing each matching app fixture, the
following ten tests passed separately, **10 executed / 10 passed / 0 failed /
0 skipped**:

| Fixture | Mounted test and observation |
|---|---|
| `navigation_runtime_main.dart` | `firstRoutePushPop`, `pageForwardKeepsPresenterDrawable`, `pagePredictiveCancellationAndCommitThroughRuntime`: first page, retained drawable presenter, ordinary/IME-priority Back and FragmentManager predictive cancel/commit. |
| `navigation_sheet_main.dart` | `sheetPresenterRemainsAttachedBehindDialog`, `overlayRoutePushPop` with `sheet=true,nativeDrag=true`, `sheetPredictiveCancellationAndCommitThroughRuntime`: retained presenter, native Material drag and predictive terminals. |
| `navigation_modal_main.dart` | `overlayRoutePushPop` with `sheet=false`: full-screen Fragment presentation and dismissal. |
| `navigation_modal_retirement_main.dart` | `scopedRetirementDuringFullScreenModalPush` and `scopedRetirementDuringFullScreenModalPop`: terminal transition ordering during scoped retirement. |
| `navigation_nested_retirement_main.dart` | `nestedParentRetirementReleasesChildBeforeParentThroughRuntime`: child native owner released before parent. |

On the iPhone 17 Pro / iOS 26 simulator, `RunnerTests` passed **5 executed /
5 passed / 0 failed / 0 skipped** across the public page fixture
(`testPublicNavigationApplicationRuntime`), modal and sheet fixtures
(`testNativeOverlayApplicationRuntime`, one execution each), and the nested
fixture (`testNestedNavigatorUsesItsRouteAsUIKitContainmentParent` and
`testMountedNestedParentRetiresChildNativeOwnerFirst`). These exercise the
ordinary UIKit presenter paths affected by the current native change. The
previous accepted physical interactive-Back evidence remains retained; no new
external swipe was performed in this follow-up.

The new `warmQueryOnlyLinkRetainsNativeStorePresenter` instrumentation test
passed **1/1** in Debug on API 36. The Router fixture now displays the `tag`
query value. A cold `ACTION_VIEW` delivered `tag=one`; a warm `ACTION_VIEW`
delivered `tag=two` to the same `MainActivity`. The test observed `Tag: two` and
the same Navigator, route Fragment, Fragment view and `Go home` Button with
one committed route. Both intents explicitly target the app so this test
proves the real Activity/native bridge path without depending on the temporary
domain resolver. A first package-free attempt did not select the Activity on
this emulator and timed out at the Activity monitor; it is not counted as a
passing selection check. The 7 October package-free Android link-selection
evidence is historical and does not prove current temporary-domain selection.

The same Router fixture built as Profile AOT (`app-profile.apk`, 38.9 MB) and
Release AOT (`app-release.apk`, 20.1 MB after repair). On API 36, explicit cold
`ACTION_VIEW` launch and warm delivery to the running Activity showed `Store
42`, then `Tag: one` and `Tag: two` in native UI trees for each build. The warm
command reported delivery to the existing top Activity. The first Release
build started but crashed because R8 removed the static
`NativelyAndroidBridge` methods resolved by the C ABI shim. The sample app now
includes a narrow Release `proguard-rules.pro` keep rule; the rebuilt Release
app passed both cold and warm checks. These Profile/Release observations prove
the visible AOT ingress/configuration path, not native presenter identity,
per-frame bridge traffic, content-ready latency or every race in the Phase 14E
matrix. The Debug mounted test supplies the identity assertion.

After the Router fixture and Release rule changes, the complete repository
`dart run tool/verify.dart` passed again in **56.24 seconds**. Hygiene passed
all six suites with zero violations. Seven edited Markdown documents had zero
missing relative link targets. Unstaged `git diff --check` passed; staged
`git diff --cached --check` still reports only the pre-existing trailing space
in `example/counter/lib/navigation_policy_main.dart:165`, which was left
untouched.

The iPhone 17 Pro / iOS 26 simulator additionally passed focused
`RunnerTests.testWarmBrowsingActivityRetainsPresenterThroughQueryAndNativeBack`
**1/1** with `navigation_router_main.dart`. Three
`NSUserActivityTypeBrowsingWeb` deliveries entered the running sample through
`SceneDelegate.scene(_:continue:)`. The native UI changed from `Tag: one` to
`Tag: two` while retaining the same UIKit navigation controller, Store
controller and `Go home` button. The third delivery presented a linked Product;
programmatic UIKit `popViewController` returned to the same Store, and
`sendActions` on its retained `Go home` button committed Home. This is app-level
callback, Router, bridge and presenter evidence. It does not prove a real edge
gesture or retained text input after Back. The temporary-domain
`simctl openurl` attempt timed out on the Home Screen and supplied no selection
proof; accepted ADR-0033 still requires normal physical iOS Universal Link
selection with the future production sample-app domain.

The guarded nested page plus terminal sheet gap also received focused mounted
checks. On iPhone 17 Pro / iOS 26 simulator,
`RunnerTests.testBrowsingActivityGuardedNestedSheetUsesNativePresenter`
passed **1/1** with `navigation_policy_main.dart`: a warm browsing activity for
`/app/premium/buy` waited at the existing async guard; approving it committed
Premium and a UIKit page sheet. Dismissal retained the Premium controller and
its control. On Android 16 / API 36,
`MountedNavigationRuntimeTest.guardedLinkCommitsNativePremiumPageAndSheet`
passed **1/1** with the matching Debug policy fixture: an explicit warm
`ACTION_VIEW` reached the same guard, committed the native Premium route and
`NativelySheetFragment`, and sheet dismissal retained the route Fragment. The
initial iOS test expected two page controllers for a `go`, and the initial
Android test expected provisional Home on a cold guarded link; both test
expectations were corrected to the accepted Router and cold-ingress contracts.
Neither failed attempt is counted as a production navigation defect. These
runs cover P02 and R16 at the mounted callback/presenter boundary without
claiming temporary-domain iOS OS selection.

## Final-integration focused checks — 8 October 2026

The new mounted bootstrap case `native malformed cold read reports once without
Home` passed **1/1**. It injects the error at the existing ingress bridge seam,
observes one application-Zone report and zero native preparations. It is a
focused Dart boundary test, not a native OS malformed-link execution.

`dart test packages/natively_cli/test/create_test.dart -r compact` passed
**6/6**. The scaffold test confirms a generated application ID is reflected
in the copied `MainActivity` JNI symbols and that its Android Release build
references and receives the narrow bridge keep rule. No generated APK was run
in this check.

After narrowing the Counter keep rule to the JNI-resolved bridge methods,
`natively build apk --release -t lib/navigation_router_main.dart` rebuilt a
20.1 MB Release APK. Installing it on the API 36 emulator and sending a cold
explicit `ACTION_VIEW` for `/app/store/42?tag=one` showed `Store 42` and
`Tag: one` in the native UI tree. A warm explicit `ACTION_VIEW` to the running
Activity for the same path with `tag=two` showed `Tag: two` and `Go home`.
These observations verify Release ingress still works with the narrower R8
rule. They are UI observations, not content-ready timing or command-count
measurements. The exact-location no-op, duplicate-forwarding and hot-restart
acceptance boundaries remain separately tracked.

## Android mounted repeat-delivery and predictive Back follow-up — 8 October 2026

On the Android 16 / API 36 emulator, the Debug Router fixture's
`warmQueryOnlyLinkRetainsNativeStorePresenter` passed **1/1** with two separate
identical warm `ACTION_VIEW` deliveries before a changed-query delivery. The
final query was visible on the same native Fragment, Fragment view and retained
button. The two identical openings added no completed native navigation
transaction; the changed query added one configuration-only transaction.
Together with the ingress store's ordered read/ack behavior, the later query
proves both earlier pending deliveries were acknowledged. This test did not
record the delivery identity fields on the Dart side.

The focused `warmIngressDuringPredictivePageBackCommit` test passed **1/1**
when a real explicit warm `ACTION_VIEW` arrived during a held AndroidX page
Back gesture; terminal native commit preceded the Store 99 result. The
matching cancellation test with genuine `ACTION_VIEW` **failed 1/1**: the
Android OS reported a cancelled Back gesture, but AndroidX FragmentManager
delivered no terminal listener callback. Its transaction remained active and
the warm link could not settle. Calling the real `onNewIntent` callback
directly during the gesture passed the cancellation variant **1/1**; this
isolates callback/Router behavior from the Activity relaunch lifecycle. A
normally pushed Product cancellation with no URI passed **1/1** as a control.
A cold two-page hierarchy cancelled without URI also failed to deliver a
terminal, exposing a separate native projection prerequisite. These failed
checks are current acceptance failures, not passing evidence for R06.

The external-package RouterDriver fixture built as a Debug APK and passed
`MountedNavigationRuntimeTest.externalPackageDriverReceivesColdAndWarmIngress`
**1/1** on Android API 36. The cold explicit `ACTION_VIEW` showed `External
driver Store 42`; the warm explicit `ACTION_VIEW` delivered to the running
Activity showed `External driver Store 99` with one committed native route and
the same Navigator. The separate package and app entrypoint analyzed without
issues. The driver's `resolve` rejects any intent kind except `go` and maps
the canonical `/external/:id` URI path to its own `/store/:id` route. This is
native callback and external public-API proof, not OS domain resolver selection.

The imperative-only Debug fixture passed
`MountedNavigationRuntimeTest.imperativeRootReportsWarmIngressOnceAndRemainsUsable`
**1/1** on Android API 36. A warm explicit `ACTION_VIEW` to the running
`NativeApp(home: …)` changed its application-Zone error counter from zero to
one. The root Fragment and Navigator stayed committed, and both the retained
Home button and a subsequent imperative push worked. The separate mounted
bootstrap test verifies acknowledgement once and zero additional native
prepare commands for this unsupported URI. This is actual native callback
evidence, not domain resolver selection.

A focused Android launch-path discriminator reran the predictive Back
cancellation overlap with `activity.startActivity` and
`FLAG_ACTIVITY_SINGLE_TOP` instead of `NEW_TASK`. It **failed 1/1** after
29.85 seconds in the same terminal wait. ActivityTaskManager reported
`LAUNCH_SINGLE_TOP` and reuse of the current Activity (`result code=3`), so a
new Activity instance or `NEW_TASK` flag is not required to reproduce the
missing FragmentManager cancellation callback. The direct `onNewIntent`
control remains passing. The owner remains the native Back lifecycle; no
synthetic settlement was added.

## Android predictive Back discriminator and native C05 continuation — 8 October 2026

All executions in this section used Android 16/API 36, Fragment 1.9.1, the
fresh matching Debug Counter Router fixture and rebuilt Android instrumentation
APK. The previous strict diagnostic's four failures remain historical. A fifth
mode-C reproduction after the production repair also **failed 1/1**: following
Activity-launch cancellation, its injected `ACTION_UP` reused the first
gesture's down time, generated a second FragmentManager start/commit and
collided with the accepted warm Store 99 transaction while it was in native
phase 0. The fixture had sent input after the system had terminated that
gesture. The mode-C branch has been removed from the opt-in runnable test;
its failed output and classification remain in the reconciliation record.

The replacement valid scenarios ended the interrupted pointer stream and,
where applicable, started a new independent edge gesture:

| Scenario | Actual result | Observed boundary |
|---|---:|---|
| A: Activity `ACTION_VIEW` cancels held Back; no synthetic release | 1/1 pass | Native cancellation/release, then warm Store 99 commits and remains interactive. |
| B: Activity cancels Back; separate second Back commits while warm URI arrives | 1/1 pass | Second native commit/release, then queued Store 99 revalidates against the committed revision. |
| D: same independent second Back, no URI | 1/1 pass | Native pop releases to retained Store 42. |
| Existing held Back plus warm URI, cancel and commit variants | 2/2 pass | Both terminal outcomes settle through the existing native transaction. |
| Ordinary accepted Product push followed by warm Store 99 URI | 1/1 pass | Queued warm `go` uses the post-push committed stack. |

Before repair, B and D each failed 1/1 with native stack count zero and
retained root `RESUMED`, but native Back phase 1 remained active after
`onBackStackChangeCommitted` because FragmentManager emitted no final
`onBackStackChanged`. The production repair in the existing Android presenter
observes the native projection after commit and requires the expected route
descriptors, page stack count and resumed presenter before settlement. It
does not synthesize an outcome. A transient experiment to guard every Dart
preparation did not fix C and was removed.

After that repair the permanent matching-fixture page tests
`firstRoutePushPop`, `pageForwardKeepsPresenterDrawable` and
`pagePredictiveCancellationAndCommitThroughRuntime` passed **3/3**. The sheet
tests `sheetPresenterRemainsAttachedBehindDialog`, `overlayRoutePushPop` and
`sheetPredictiveCancellationAndCommitThroughRuntime` passed **3/3** after the
page stack-count check was restricted to page Back. One earlier sheet
predictive execution failed during that intermediate implementation and is
not presented as passing. Focused JVM `NativelyPageNavigationTest` and
`NativelyWireDecoderTest` passed **45/45** and **29/29** respectively, zero
failures/skips. `dart run tool/verify.dart` passed all steps in **63.06 s**.

For C05, the native cold `/app/protected` `ACTION_VIEW` into the focused
asynchronous-guard fixture passed **1/1**. Its Zone recorded exactly one
`Bad state: C05 asynchronous policy failure`; native route preparation count
remained zero and no Home fallback appeared. Re-reading the initial native
slot yielded `null`, proving acknowledgement of the admitted envelope. The
separate invalid warm `/app/%ZZ` `ACTION_VIEW` passed **1/1**, retaining the
same committed Store 42 Navigator and Fragment. The focused mounted bootstrap
checks passed **7/7**, including admitted-envelope acknowledgement. A native
read rejected before an envelope identity exists is reported through the Zone
without inventing an acknowledgement identity. The two earlier Release
native cold-error launches remain separately passed evidence. None of these
measure Release content-ready latency or bridge traffic.

## Android Material sheet Back plus warm ingress — 8 October 2026

With the headless Android 16/API 36 emulator booted and the matching Debug
Router fixture installed, two opt-in mounted tests injected a real edge
gesture into a Material sheet and delivered a Store 99 URI through
`MainActivity.onNewIntent` while that gesture was held. The cancellation and
commit variants both passed **1/1** after the Android presenter repair. Each
finished with one committed Store 99 route, no old sheet, the same Navigator
and an idle native transaction slot. An initial cancellation run had failed
at native admission (`-20`); an intermediate repair run had failed at sheet
child-Fragment removal (`-22`). These remain diagnostic failures, not passing
results. The permanent sheet predictive and native-drag tests then passed
**1/1 each**. Focused presenter/decoder JVM suites passed **45/45** and
**29/29**, and the full repository verifier passed in **62.86 s**. The iOS
overlay-to-page path has not yet received corresponding native overlap proof.

The focused mounted ingress test for a redirected typed caller passed **1/1**.
It delivered a warm `/app/other` envelope while the original typed Account
push was redirected to Login. The caller remained pending through URI
acknowledgement and completed with null only after the linked Other
transaction settled and released. This is Dart ingress/Navigator/native-event
evidence; the existing Phase 14D controls retain failed/cancelled competitor
proof.

## iOS committed-sheet replacement — 8 October 2026

The booted iPhone 17 Pro/iOS 26 simulator ran the Counter
`navigation_policy_main.dart` fixture through
`RunnerTests.testBrowsingActivityReplacesCommittedSheetWithPage`. An
`NSUserActivityTypeBrowsingWeb` callback for `/app/premium/buy` passed its
asynchronous guard and committed a UIKit page sheet. A second callback for
`/app/` initially failed the focused test **1/1**, leaving that sheet visible
until the 30-second assertion timed out. The native iOS presenter rejected the
legal overlay-to-page replacement at preparation admission.

After the existing native presenter was repaired, the same focused test
passed **1/1** in 3.18 seconds: the old sheet detached and one Home page
remained. The affected
`testBrowsingActivityGuardedNestedSheetUsesNativePresenter` regression
also passed **1/1** after the change. A combined run revealed that the
replacement test had assumed Home remained visible after the guarded test;
its setup now sends Home through the warm callback first. Both tests then
passed **2/2** together after the page-settlement guard was tightened to
exclude UIKit-owned sheet dismissal transactions. These runs used
`xcodebuild test` with the Runner Debug scheme, the explicit simulator
destination and parallel testing disabled. The second test attempted for a
warm URI during active dismissal did not produce valid overlap evidence:
the first run timed out before delivery while waiting for a transition
coordinator, and the retry hung during Xcode cleanup without a usable result.
That test was removed. This section supports iOS replacement admission and
normal settlement, while W04/R07 still require iOS sheet-interaction overlap.

## Repeated identical Android URI deliveries — 8 October 2026

The Debug `navigation_router_main.dart` fixture was rebuilt and installed on
the booted Android 16/API 36 emulator. Home was visible before two separate
explicit `ACTION_VIEW` launches of the identical
`/app/store/42?tag=repeat` URL into the running `MainActivity`. The first
delivery showed Store 42 and `Tag: repeat`; the second left that destination
visible. Temporary instrumentation at the existing Dart FFI ingress bridge
recorded a common nonzero host incarnation and epoch 3, with read and ack of
sequence 1 followed by read and ack of sequence 2, each exactly once. The
temporary trace was removed from source after capture. This is actual Android
Activity callback through Dart bridge evidence. The explicit component does
not establish domain selection, and this run did not measure frame traffic.

## Android Profile/AOT ingress mutation traffic — 8 October 2026

The same API 36 emulator ran a newly built Profile/AOT Router fixture with
temporary counters inside the existing FFI mutation consumer and ingress
bridge. A cold explicit `/app/store/42?tag=one` launch displayed Store 42,
`Tag: one` and usable controls. Cold bootstrap emitted four nonempty native
batches, then became idle. A warm identical-location delivery (sequence 2)
was read and acknowledged but emitted **zero nonempty batches** over a 2.5
second observation. A warm query-only `tag=two` delivery (sequence 3) updated
the visible tag using **three batches, five mutations total, zero node
creates, zero node deletes**. No later batch appeared in the following 2.5
seconds. Temporary counters were removed; the clean Profile APK was rebuilt
and reinstalled. The `am start -W` cold wait was 880 ms, but it measured
Activity launch and is not a content-ready latency result.

## Android URI-origin editor and IME — 8 October 2026

The existing Router example gained a focused `/editor` route with a native
`TextField` and a query label. A Debug APK and Android instrumentation APK
were built and installed on the booted Android 16/API 36 emulator. The
`warmQueryLinkRetainsFocusedEditorAndImeBackPriority` mounted test passed
**1/1** in 4.585 seconds. A cold explicit `/app/editor?tag=one` URI mounted
the editor. After native focus and visible IME, the test set native selection
to offset 6 and a composing span to 0–4, then delivered a warm explicit
`/app/editor?tag=two` URI to the same Activity. The tag changed while the
same native editor and page presenter remained mounted; text, focus,
selection and composing span were retained. The first Android Back dismissed
the IME and left the one committed route and editor intact.

The focused test then delivered `/app/store/42`, observed the old editor
released and unfocused, and delivered `/app/editor?tag=three`. A fresh native
editor mounted with default text, no focus and no composing span. The
extended test also passed **1/1** in 4.069 seconds. Explicit-component
delivery does not establish Android domain selection; that has separate
evidence.

## iOS URI-origin editor lifecycle — 8 October 2026

The booted iPhone 17 Pro/iOS 26 simulator ran the focused Router fixture
`testWarmBrowsingActivityRetainsNativeEditorComposition` through scene
`NSUserActivityTypeBrowsingWeb` callbacks. Cold `/app/editor?tag=one` mounted
a genuine `NativelyTextField`; UIKit became first responder and established
a marked-text range and selection. Warm `/app/editor?tag=two` changed the
query label while the same editor and page controller retained focus, text,
the marked-text range and selection. `/app/store/42` detached the old editor
and cleared first responder; `/app/editor?tag=three` mounted a fresh,
unfocused editor without marked text. The extended test passed **1/1** with
zero failures or skips in the XCTest result summary. It was rerun with an
explicit selection assertion and passed **1/1** again. This is simulator
callback and native UIKit behavior; physical domain association remains
deferred under ADR-0033.

Together with the Android IME-first Back assertion and retained Phase 13
editing ownership evidence, these focused checks close **L01** at its
stated framework/platform boundary. The current requirement matrix is
**29 VERIFIED — CURRENT EVIDENCE, 3 VERIFIED — RETAINED EVIDENCE,
6 PARTIALLY VERIFIED, 0 NOT VERIFIED, 0 BLOCKED, 1 DEFERRED — OWNER
APPROVED** out of 39. Remaining partial IDs are **W04, I02–I03, L02,
V01 and G03**. Phase 14E and Phase 14 remain **IN PROGRESS**.

## Android Profile/AOT content-ready frame bound — 8 October 2026

The booted Android 16/API 36 emulator ran the focused
`profileIngressContentReadyFrameBounds` instrumentation test against the
Profile/AOT Router APK. It passed **1/1** after a test-only assertion that
referenced a Debug-only Kotlin member was removed. That first test-process
failure did not crash the emulator or establish an app failure.

From explicit cold `ACTION_VIEW` dispatch to a Choreographer frame after
Store 42 and `Tag: one` mounted, the observed upper bound was **1,015 ms**.
From explicit warm `ACTION_VIEW` dispatch to a frame after `Tag: two`
mounted, it was **359 ms**. Both include instrumentation launch, polling and
an extra frame, so they are bounded sample observations rather than exact
first-pixel latencies or a general startup-speed claim. The previously
recorded Profile traffic bound covers warm no-op and query-only mutation
minimality. Together these close **V01 as VERIFIED — CURRENT EVIDENCE** at
its stated representative Android Profile/AOT boundary.

The current 39-row matrix is **30 VERIFIED — CURRENT EVIDENCE, 3 VERIFIED —
RETAINED EVIDENCE, 5 PARTIALLY VERIFIED, 0 NOT VERIFIED, 0 BLOCKED,
1 DEFERRED — OWNER APPROVED**. Remaining mandatory partial IDs are
**W04, I02–I03, L02 and G03**. Races remain **12 current, 6 partial**
out of 18: **R07, R10, R12–R15**. N02 alone remains deferred under
ADR-0033. Phase 14E and Phase 14 remain **IN PROGRESS**.

## Duplicate native-envelope ID at the mounted bridge — 8 October 2026

A focused mounted Dart test injected the same `(host-incarnation, sequence)`
envelope a second time after it had already been acknowledged and its Store
route settled. Before repair, `RouterDriver.resolve` ran twice for that ID.
The existing ingress handler now acknowledges the replay without mapping or
resolving it. The repaired replay test passed **1/1**. A separate two-opening
control with the same URL and distinct sequences passed **1/1**, preserving
both legitimate requests. A cold-ID replay after compatible reassembly was
also suppressed while the next distinct warm ID navigated normally (**1/1**).
These tests inject at the bridge binding; the native-store ack/rebind tests
and separate Activity callback run supply their own boundaries.

This closes **I02/R10** at the specified native-store plus Dart-bridge seam.
The current matrix is **31 current, 3 retained, 4 partial, 0 unverified,
0 blocked, 1 owner-approved deferred** of 39. Remaining partial IDs are
**W04, I03, L02, G03**; races are **13 current, 5 partial** of 18 with
**R07, R12–R15** partial. N02 alone remains deferred. Phase 14E and Phase 14
remain **IN PROGRESS**.

## Live reload/restart on Android; iOS OS-selection limit — 8 October 2026

With the Android 16/API 36 emulator online, the Debug Router sample ran under
the attached Flutter runtime. An explicit warm `/app/store/42?tag=reload`
`ACTION_VIEW` displayed Store 42. Hot reload reported reassembly and a new
`tag=after-reload` delivery updated the displayed query. This reload compiled
zero changed libraries; the mounted reassembly test supplies the exact
identity assertions. Hot restart returned the sample to Home without an old
link replay, and a fresh `/app/store/99?tag=after-restart` `ACTION_VIEW`
displayed Store 99. The injected old/new-envelope restart test supplies the
stale-callback assertion at the Dart bridge.

The booted iPhone 17 Pro/iOS 26 simulator launched the same Router sample,
but `simctl openurl` for the temporary tunnel URL opened Safari, which
reported that the server could not be found. This was no app scene callback
and no iOS reload/restart ingress observation. Earlier scene-delegate XCTest
delivery remains valid at its framework boundary. **I03/L02 and R12–R14 stay
partial**, pending the iOS live lifecycle seam; the requirement matrix stays
**31 current, 3 retained, 4 partial, 1 deferred** and the race matrix stays
**13 current, 5 partial**. Phase 14E remains **IN PROGRESS**.

## URI policy result after root retirement — 8 October 2026

A new mounted ingress test delivered and acknowledged `/app/slow` while its
asynchronous guard was pending. The current root was retired by the restart
hook and a fresh Home root mounted on the next host epoch. Completing the old
guard produced no additional old-epoch navigation preparation and no route in
the new root; the focused test passed **1/1**. The earlier failed attempt was
a test assertion that accidentally counted the fresh root's preparation in
the shared host mock, not a product failure. No production repair was needed.
Together with retained disposed-scope policy result/error controls, this
closes **R15**. Race counts are **14 current, 4 partial** out of 18, with
**R07, R12–R14** partial. Requirement counts remain **31 current, 3 retained,
4 partial, 1 deferred**. Phase 14E remains **IN PROGRESS**.

## Final focused iOS sheet and runtime lifecycle evidence — 8 October 2026

On the booted iPhone 17 Pro/iOS 26 simulator, the policy sample's scene callback
delivered a warm Home URI on the next main turn after the native Premium sheet
dismissal emitted `began`. At delivery, UIKit's transition coordinator was
present, the Premium controller and sheet were still attached, and no native
terminal event had occurred. The callback used `SceneDelegate.scene(_:continue:)`.
The existing transaction owner waited for dismissal settlement and release,
then committed Home once. The observed native event order was
`began, settled, released, began, settled, released`; no fault event occurred.
The old sheet detached and the retained Home button was visible and usable.
This is an observed programmatic UIKit dismissal commit; the chosen button
interaction has no distinct cancellation outcome. Earlier native interactive
cancellation tests remain separate evidence. The focused affected iOS suite
passed **4/4**, including guarded sheet ingress, committed-sheet replacement,
this active-dismissal overlap, and the one-normal-application-window check.
That window check excludes UIKit's visible `UITextEffectsWindow`, which can
remain after sheet/input tests and is not a second Natively root.

The iOS Router sample also ran in the real simulator process under
`natively run`. A debugger-invoked browsing activity entered the actual
`SceneDelegate` callback and displayed Store 42 with `tag=before-reload`.
The attached runtime reported hot reload and reassembly (zero changed
libraries); a new callback displayed `tag=after-reload` on Store 42. The
runtime then reported hot restart, displayed Home without replaying the
consumed link, and accepted one fresh callback for Store 99 with
`tag=after-restart`. Simulator screenshots captured each visible state.
This proves a real runtime reload/restart plus callback delivery in the
same running iOS application. Exact retained Element/native presentation
identity and stale old-envelope rejection are asserted by the separate
mounted reassembly/restart tests; an obsolete Dart callback pointer was not
invoked in the live process because it belongs to the retired isolate.
Native host-incarnation and sequence acknowledgement tests establish the
store side of that boundary. The scene callback test does not establish
physical Universal Link selection, deferred solely as N02 by ADR-0033.
