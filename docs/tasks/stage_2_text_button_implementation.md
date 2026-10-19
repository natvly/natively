# Stage 2 — First TextButton implementation

## Lazy-entry amendment implemented and H4 accepted — 2026-10-19

**H4 public-runtime acceptance passes on Android API 37, Android API 36 and iOS 27.**
This supersedes the BLOCKED status below. The removal blocker was resolved by the
owner-approved [ADR-0026 lazy-viewport entry amendment](../adr/0026-coherent-native-replacement-publication.md#proposed-amendment-lazy-viewport-entries-in-coupled-removal-2026-10-18)
(accepted 2026-10-18, ABI v5 kept). The demo, test assertions and guard
semantics are unchanged. Gate-by-gate evidence is in the ADR. The earlier Android
blockers (rejected input, input-dispatch ANR) did not recur on the freshly booted
emulators.

| Flow | Device | Result |
| --- | --- | --- |
| `nativeTitleIconPublicDemo`, target `lib/text_button_demo.dart` | Pixel_10_Pro, API 37 | 1 test / 0 failures, 20.8 s, `PUBLIC_COMPLETE checkpoints=11` |
| same | Pixel_9_Pro, API 36 | 1 test / 0 failures, 21.4 s, `PUBLIC_COMPLETE checkpoints=11` |
| `ControlTests.testNativelyNativeTitleIconPublicFlow` + `RunnerTests.testNativeTitleIconPublicInspection` | iPhone 18 Pro Max, iOS 27.0 | driver 57.1 s, observer 69.3 s, both pass; 3,412 frames, 6 phases, final 5/2 |

Environment notes, so they are not mistaken for product results. The first API 37
attempt could not start instrumentation ("UiAutomationService already registered",
cleared by `adb reboot`). A second attempt used the wrong entrypoint
(`text_button_acceptance.dart`); the H4 flow requires `text_button_demo.dart`.

The same pass fixed the cause of an iOS test-host crash in
`testPublicationStageKeepsRealCandidateUnpublishedThroughContentReady`
(`drawableEvents[0]` on an empty array). Several RunnerTests Dart-side handlers
treated the provisional pre-push generation-1 metrics as authoritative. That
predates the [pre-push chrome correction](stage_2_native_app_bar_api_preimplementation.md#pre-push-chrome-handoff-correction--2026-10-13)
and conflicts with `acceptsReady` (authoritative geometry, generation > 1).
Those handlers now arm readiness only from authoritative metrics, and the
DRAWABLE read uses `XCTUnwrap`. A real host defect also surfaced: `viewIsAppearing`
force-published a new generation on every re-appearance, so re-attaching a staged
route invalidated its readiness. Only the first authoritative appearance is now
forced. Two fixture requirements are documented in place of
being treated as failures: `testMountedPublicationRecoversOneWithheldPublishedEvent`
needs `lib/navigation_retirement_main.dart` with
`--dart-define=NATIVELY_GATE_E_RECOVERY=true`, and
`testMountedRetirementRecreatesAWhileOldOwnerIsHeld` passes alone but shares
disposal counters with that test when run in the same app process.

Existing abstractions inspected: `NativeControlRootElement` publication admission
and scoped projection; bootstrap's pending-PUBLISHED proof; both hosts' PUBLISH
validators and `applyDecodedMutations`; `NativelyScrollView.insertContentChild`;
`NativelyRouteViewController` metrics publication. Reason a new abstraction is
necessary: none.

Ownership analysis: Dart owns lazy entry selection and layout; Natively owns
admitting entries into the scoped publication; UIKit/Android own view
attachment, scroll offset and drawing. For the metrics fix: UIKit owns appearance
callbacks; Natively must not mint a new generation from a callback that carries no
environment change.

**Previously failing native suites, resolved 2026-10-19.** Each failure was
confirmed to have an identical baseline without this session's host edits. All
13 were then resolved: 12 were stale tests, and one exposed a host defect.

| Suite / test | Cause | Resolution |
| --- | --- | --- |
| Android `testEndToEndEnvironmentLifecycleAcceptance`, `testAndroidSampleEnvironmentAndDeduplication`, `testAndroidBridgeGetEnvironment`; iOS `testSampleEnvironmentAndDeduplication`, `testEndToEndEnvironmentLifecycleAcceptance` | Expected the legacy 176-byte root payload | Updated to the accepted [ADR-0016 Phase 15A](../adr/0016-environment-viewport-insets-and-directionality.md#phase-15a-amendment--accepted-2026-10-09) root NATE v3 (192 bytes, version 3, reserved zero; a 176-byte root query buffer is rejected) |
| Android `retainedPagePresentsNativeSheetAndRestoresPresenterInput` (and the sibling `exercisePageGo` handler) | Sent `ready` for metrics published after BEGIN | Same rule as the already-updated sibling test: post-BEGIN viewport metrics do not restart readiness |
| iOS `testConfiguredButtonAdmissionPreparationAndRetainedUpdates` | Asserted `UIButton.Configuration` and a `.touchUpInside` action; TextButton deliberately uses the traditional system button with `.primaryActionTriggered` | Asserts the traditional API. Contact-time style updates keep the highlight and identity; disabling is a separate update whose press state UIKit owns |
| iOS `testNativeAutofillHintsLifecycleAndEditEventPath`, `testNativeTextInputClassesTraitsAndBinaryEvents`, recycling `testCanonicalRangeReplacementReusesAndScrubsCompatibleViews` (event) | `UIControl.sendActions` needs a running `UIApplication`, which the package runner lacks | Tests invoke the control's registered actions directly; hosted RunnerTests still use `sendActions` end to end |
| iOS recycling (background) | Asserted `nil`; iOS 27's fresh `UILabel` default is `.clear` | Asserts recycled equals a fresh label |
| iOS `testNativeTextFieldStylingPreservesEditorIdentityAndEditingState` | Requested focus for a field never attached to a window | Field is attached under a mounted root in a key window; focus and editing state arrive in one batch |
| iOS `testClipboardCAbiFunctions` | UIKit denies system-pasteboard reads to the non-application package runner (`PBErrorDomain 13`) | Skips only when a UIPasteboard round-trip itself fails; hosted `testSelectableTextAndClipboardUseRealUIKit` covers the C ABI and passes |
| iOS `testScrollingReverseAndRtlMapping` | **Host defect.** The batch for scroll-mapping properties opened only after the first such property was applied, and UIKit callbacks from intermediate geometry overwrote Dart's logical offset (an axis change reset 300 to 0) | The host now opens the batch before the first mapping change. `NativelyScrollView.applyHostMapping` marks mapping-driven scroll callbacks as non-user, and `endHostBatchUpdate` reapplies the logical offset once |

Ownership for the scroll fix: Dart owns the logical offset; Natively owns the
axis/direction/extent mapping and reapplies the offset at batch end; UIKit owns
genuine user scrolling, which is unaffected.

Results after the fixes (iPhone 18 Pro Max / iOS 27.0, Robolectric): `NativelyIos`
package 120 passed, 1 skipped (clipboard, as above), 0 failed. Android unit 203/0.
Hosted RunnerTests for scrolling, clipboard, text input, publication and
prepublication: 9 passed, 1 opt-in skip (`testPublicationOpenPreservesAcceptedNativeScrollInScene`
requires an external scroll driver, unchanged since HEAD). The iOS H4 paired flow
passes again after the scroll fix: driver 56.8 s, observer 68.7 s.

## Independent Pixel 10 H4 continuation — 2026-10-13

**Android H4 public acceptance remains BLOCKED; production readiness is not
claimed.** This continuation supersedes the earlier conditional Stage 3 ordering:
H4 was exercised independently on the owner's existing Pixel_10_Pro, Android 17
/ API **37**, without changing emulator configuration or rerunning iOS/native
unit acceptance. The actual public demo's initial frame was visually inspected.

Two complete-method attempts reached real quick taps and a hold, then failed
RTL (**23.705** and **23.185 seconds**, each one test / one failure). The
failure frame reported Dart `rtl`, while all native controls remained LTR.
Counter's template manifest omitted `android:supportsRtl="true"`;
[Android requires this capability for RTL APIs](https://developer.android.com/guide/topics/manifest/application-element#supportsRtl).
Enabling it and verifying the existing
CLI project-generation path resolves that configuration failure without native
host or button changes.

The corrected complete-method run (**38.269 seconds**, one test / one failure)
passed rich title/icon metrics, quick taps, hold callbacks, RTL, foreground
updates/clearing, disabled/re-enabled state, icon clearing/restoration, plain/rich
title transitions, outline setting/clearing, native focus, retained contact-time
style updates and genuine scroll cancellation. It then failed the unchanged
**Removed native resources** assertion. The failure frame still displays
`Remove content action`, and logcat independently records:

`Bad state: Coupled removal changed retained native structure.`

The first matching exception is at 08:09:49.929 device time in
`NativeControlRootElement._captureCoupledRemovalGeometry.visit`
(`native_control.dart:1087`), before native publication. This establishes a
Natively publication failure, not a failed RTL tap or missing initial frame.
The exact retained structure discrepancy has not been isolated. ADR-0026's
accepted no-slot clarification explicitly does not admit changed retained
structure; its guard and removal assertion remain intact. No production
publication change, demo workaround or assertion weakening is made here.
Removal, restoration and the final callback remain unverified in this H4 flow.
Resolving the discrepancy must preserve that accepted boundary; any widening
requires an owner-approved architectural amendment.

The independent Stage 3 Android flow subsequently passed on the same API 37
device: one test / zero failures / 37.174 seconds, including RTL and rendered
feedback for all four IconButton profiles. That does not substitute for H4
removal acceptance or the previously specified API 36 evidence. The three
existing fake-measurement-adapter analysis errors remain separate and their
source files unchanged.

Diagnostics are outside the repository at
`/tmp/natively-icon-feedback-timing-20261013/`: `h4-rtl-corrected-public.txt`,
`h4-corrected-logcat.txt`, `h4-removal-failure.png` and earlier RTL captures.
Focused template test/analysis, formatting and whitespace checks pass.
ADR-0036 stays Proposed/BLOCKED. No staging, commits or pushes.

### Removal discrepancy isolated — 2026-10-18

**Root cause established in Dart; the fix needs an owner-approved ADR-0026
amendment.** The demo's content action is a direct child of a `Column` item in
a lazy `ListView`, so the physical publication boundary is the scroll host.
Removing it shrinks that item. When the shrink lets a later lazy row enter
the viewport in the same frame, that row is materialised as a new child of the
retained boundary. `_captureCoupledRemovalGeometry` then sees boundary children
`[…, removed, …]` → `[…, entered]` and throws
`Coupled removal changed retained native structure.`, as ADR-0026's coupled-removal
clarification requires ("does not admit changed retained structure").

A disposable Dart reproduction (session-bound `NativeControlRoot`, 200-unit
viewport, `cacheExtent: 0`, 50-unit rows; removing the third row's first child
brings a new bottom row into view) throws the identical error from
`resolvePublicationBoundaries` without any native host. Retained IDs, frames and
the removed ID behave exactly as in the existing accepted removal case; only the
entering lazy sibling differs. This explains the platform split. Whether a row
enters depends on viewport height and scroll offset (the Android flow scrolls
before removal), not on Android-specific Natively behaviour.

No production publication change, guard weakening or demo workaround was made.
Options requiring an owner decision: (a) admit lazy-viewport entries into the
same coupled PUBLISH as retained reflow, analogous to ADR-0026's insertion
"publish the insertion and any coupled reflow together"; or (b) decline
publication admission when retained structure changes, so the frame follows the
ordinary canonical commit path. Both widen the 2026-10-12 clarification.
Option (a) is drafted as a
[Proposed ADR-0026 amendment](../adr/0026-coherent-native-replacement-publication.md#proposed-amendment-lazy-viewport-entries-in-coupled-removal-2026-10-18)
awaiting owner review; nothing is implemented. Until
one is approved, any session-bound removal in a lazy list that reveals a new row
fails explicitly. Android H4 acceptance stays BLOCKED.

The same pass corrected two stale cases in
`packages/natively/test/text_button_public_api_test.dart`, which predated the
admitted surface. `clipBehavior` (H1–H3 inventory) and both a non-null `icon` and an
omitted `icon` (H4; Flutter 3.47 declares `Widget? icon`) now compile and construct.
Ineligible icon content still fails when native content is resolved, which the
existing projection tests cover.

## Native-first H4 completion — 2026-10-12

**Owner-approved native-first scope implemented; iOS public runtime PASS;
Android public-runtime acceptance BLOCKED. Full production readiness is not claimed.**

Pixel 10 continuation (2026-10-13): the owner's existing `Pixel_10_Pro` runs
Android 17 / API 37, not API 36. The requested ordering required the complete
Stage 3 public flow to pass before running H4. Stage 3 reached genuine action
reordering and standard IconButton rendered feedback, then failed the filled
profile's rendered-feedback assertion (one test / one failure / 59.568 seconds).
A diagnostic retry could not complete Activity launch within 45 seconds (one
test / one failure / 47.563 seconds). Independent System UI/launcher multi-second
frames and an already-running Clock launch taking 10.875 seconds established
degraded system responsiveness. The filled-feedback cause remains unresolved;
no production correction is inferred from it. **No new H4 public run was made.**
Prior H4 iOS/native-unit evidence and Android attempts remain unchanged; neither
Stage 3 nor H4 is eligible for final completion review. See the
[Pixel 10 continuation](stage_2_native_app_bar_api_preimplementation.md#existing-pixel-10-android-continuation--2026-10-13).
Logs/captures are outside the repository at
`/tmp/natively-pixel10-acceptance-20261013/`; no emulator configuration changes,
staging, commits or pushes were performed.

Android recovery continuation: the existing API 36 control AVD was not running.
It was launched once with its existing configuration and `-no-snapshot-save`,
without wiping data or changing graphics settings. Before launching Counter,
the unrelated Clock application displayed a visually inspected **System UI isn't
responding** dialog. Current logcat independently records System UI PID 937
failing to complete startup at 23:51:30 on 2026-10-12 (error ID
88399027-8f29-42cf-9180-f99392a89e03). Window/input diagnostics identify the
System UI ANR dialog as the focused input window; Counter has no running process.
The health gate therefore fails and no new application acceptance attempt is run.
`dumpsys activity lastanr` reports no ANR since boot, despite this directly captured
logcat/window/rendered evidence; that command alone is not the health verdict.

The device is Natively_Phase15E_Pixel9Pro_API36_Control_20261011, API 36 Google
Play 16 KiB arm64 image revision 7, emulator 37.2.12.0. Existing graphics selected
gfxstream/ANGLE Vulkan SwiftShader. Host checks report 52 GiB free disk and 52%
system-wide memory free. Graphics/compositor CPU load is recorded, but its causal
role in the startup failure is unproven; no graphics workaround is applied.
The installed APK SHA-256 matches the local build exactly:
`0ae835d308f240588de870c424c8edb52683dbcd72391d90117a54dc7aabcc5f`.
Its kernel includes text_button_demo.dart and the native-content demo labels.
No production code or test harness is changed by this continuation. Attempt 10's
configuration-wait issue remains distinct from the independently established
environmental failure; attempts 11–12 are not assigned an exclusive cause.
The three root-analysis errors at benchmark/flex_benchmark.dart:30,
benchmark/text_measurement_benchmark.dart:32 and
test/layout/text_measurement_regression_test.dart:17 reproduce unchanged; those
files match HEAD. Diagnostics and the inspected Clock frame are outside the repo
at /tmp/natively-h4-android-recovery-20261012. H4 remains blocked on the complete
Android public flow and final analysis gate; no readiness status is promoted.

The latest owner direction supersedes the stopped passive-content and custom-feedback
proposals preserved below. [ADR-0037 H4](../adr/0037-button-content-projection-and-native-fitting.md#h4-native-first-title-image-and-styling-completion--accepted-scope)
now admits plain/native-representable single-line rich Text and real TextButton.icon,
including retained non-layout component/inherited wrappers. Row/Column/Padding/Stack
and arbitrary layout content fail explicitly before publication. No passive-content
host, custom opacity/ripple, replacement control or new interaction owner is implemented.

Existing abstractions inspected: _TextButtonElement/projected adapter; scoped child
completion; NativeControlElement/root/property diff; intrinsic service/context/cache;
FlattenedText/native attributed builders; CLI asset sync/font resolvers; optional
FFI bindings/codecs; both measurement/configuration hosts, Phase A and retirement.
Reason new values are necessary: IconData/resource metadata, admitted native style
values and typed v5 title/image metrics were absent. They extend existing owners.
The small shipped Icons catalogue contains save/check/arrow_back with actual licensed
MaterialIcons bytes; it does not claim the complete Flutter catalogue.

Ownership analysis: Dart owns immutable configuration, retained component lifecycle
and final structural geometry; Natively owns validated projection/resource identity,
metric caching and canonical publication; UIKit/Android own native title/image
arrangement, input, focus, accessibility and feedback. Platform requirement being
satisfied: only native-managed content receives authentic system fade/ripple.
Existing ownership is sufficient with the additional native content descriptors.
No second renderer, scheduler, layout, environment, navigation or resource channel.

Implementation: configuration-nil system UIButton uses setTitle/setAttributedTitle/
setImage and public content/title/image insets, with sparse retained setters.
MaterialButton uses Spannable title, icon/tint/size/gap/gravity and its managed
background/ripple. Measurement and live configuration share those descriptors.
Zero-size glyphs validate the registered face/scalar and return an empty native
image without raster allocation; missing/ambiguous resources fail before live change.
CLI font packaging validates hashes/paths/static faces; existing native resolvers
retain glyph images in bounded 16 MiB caches tied to host generation. Optional
measurement v5/mapping 3 carries native title/icon metrics, not composed chrome;
v1–v4, mutation ABI v5 and both NATE formats remain unchanged.

The complete current [API inventory](../API_FIDELITY.md#approved-expansion-verification-boundary)
classifies both constructors, all 25 ButtonStyle fields, all 29 styleFrom arguments
and transitive Icon/IconData/IconTheme/border/density contracts. Seventeen style
fields/twenty styleFrom inputs are implemented. Pointer cursors, native elevation,
IconTheme/variable-font/fallback and value-animation helpers remain named deferrals;
Flutter ink/layer/shadow/feedback timing and arbitrary child layout are not admitted.
Explicit padded targets occupy the native control rectangle; default metrics,
truncation, linear scale and appearance remain native deviations. No ignored argument.

| Gate / focused evidence | Result |
|---|---|
| Independent UIKit reference | PASS: 1 test, 0 failures, 14.736 s; configuration nil, plain/attributed title and native image. Genuine held/released frames visually inspected. Probe image is not bundled-glyph proof. |
| Independent Android Material reference | PASS: 1 test, 0 failures, 7.65 s; plain/bold attributed title and native Drawable, genuine held/released frames inspected. |
| Resources/service/projection/wire | PASS: 13 asset-sync cases, 86 service/bootstrap cases, 54 projection cases; optional-binding/legacy-wire checks and 5 independent v5 golden/error cases including zero size. Counts are per suite, not an aggregate of overlapping runs. |
| Pinned Flutter conformance | PASS: 10 H4 cases on Flutter 3.47.2 / Dart 3.13.2 revision d3b14c876900e553bc736ca19295fc09e3853e8e. Precedence, gap/order (including 18-point 48/7 gap), density, target, side/shape/clip/role; unchanged 23 H1–H3 cases reused. |
| Native fitting/configuration | PASS: 15 UIKit methods, 0 failures, 4.074 s; 20 Android methods, 0 failures, 4.265 s. Rich/glyph fit, malformed wire/resource, retained sparse updates, shape/clip/AX and clearing. |
| Public iOS | PASS: hosted RunnerTests.testNativeTitleIconPublicInspection, 1 test/0 failures/75.424 s, paired genuine-input ControlTests.testNativelyNativeTitleIconPublicFlow, 1 test/0 failures/56.025 s. iPhone 17 Pro / iOS 26.0 (A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B). Actual real bundled glyph + rich title, quick taps/holds, RTL, foreground, disable/clear, outline/focus, contact update, scroll cancellation, remove/restore and current callbacks (final saves 5/long 2). 4,133 observed frames, six phases, zero identity failures; current passed frame set 1–22 visually inspected. |
| Public Android | BLOCKED: nativeTitleIconPublicDemo on Pixel 9 Pro / API 36 Google Play arm64 rev 7. Final attempt 12: 1 test / 1 failure / 54.416 s; Android rejected the first quick-touch DOWN (UiAutomation.injectInputEvent returned false), before the callback/remaining flow. Its initial rendered screenshot is blank despite populated native registry assertions, so visible presentation is also unproven in that attempt. Attempt 10 reached actual quick/hold content then failed an immediate RTL assertion (configuration completion wait added); attempt 11 exceeded quick-input timing and ended with a 6,038 ms input-dispatch ANR. System UI/system-server multi-second stalls are independently recorded, but the ANR's Natively versus environment cause is not established. No full Android runtime pass claimed. |
| Affected final gates | PASS: affected package/demo analysis, 369-file formatting, 12-package architecture (zero violations), six hygiene suites. Root analysis separately FAILS on three pre-existing unrelated fake IntrinsicMeasurementService adapters; not changed by H4. 136 local documentation links and whitespace pass; five unrelated file hashes and the empty index match the initial snapshot. |

The public iOS contact frames show both real icon and attributed title fading and
restoring under UIKit. Observed held alpha approximately 0.2 is evidence, not a
constant or timing contract implemented by Natively. No custom fade is introduced.
Historical iOS attempts with four input failures and a disabled AX mismatch remain
separate from the corrected passing pair. Android's initial direct-unit sparse-write
failure was corrected by defaulting content/icon/shape change flags to the existing
resourceChanged flag; normal host calls already pass exact diffs. The final 20-method
result above passes. The quick-input helper no longer captures a blocking screenshot
between DOWN and UP; held captures only occur for deliberate long holds. It sends
quick events through the normal asynchronous Android input path, checks their
bounded elapsed time and sends UP in finally. Sample checks await the committed
Dart-driven native configuration before asserting all existing identities/values.
These input/wait corrections do not bypass callbacks or weaken native assertions.

Android attempts 7/8 installed the default text-selection entry point after a
unit-only build replaced the APK; they are setup failures, not TextButton evidence.
Subsequent builds explicitly select lib/text_button_demo.dart. Attempt 10's genuine
rich-icon held/released images were visually inspected: actual bundled glyph and
bold title, native pressed Material feedback and restoration. They prove that
partial interaction, not the remaining RTL/style/focus/scroll/removal acceptance.
No full Android conclusion can be drawn from those frames. Attempt 12's 23.504 s
launch and independent System UI dispatch stalls (up to 3.651 s in the captured
window) establish concurrent instability, not exclusive emulator fault. The final attempt's blank initial frame is a separate observed presentation failure,
not successful rendering inferred from registry state. The
input-dispatch ANR is retained as unresolved; no native/runtime architecture was
changed to compensate. Bounded retries end here; the remaining requirement is a
complete genuine-input public flow on a responsive API 36 environment.

Diagnostics/source copies/xcresults/screenshots/recordings remain outside the repo:
/tmp/natively-h4-native-title-20261012 and the independent Android reference at
/tmp/natively-h4-native-title-android-20261012. These are temporary diagnostic
artifacts, not a durable evidence-directory claim. Earlier failed/obsolete frames
and launches do not count as passing acceptance. Production readiness requires the
remaining public Android flow and a green final project gate or an owner-approved
baseline exclusion. H1–H3 evidence is reused; no AppBar, ADR-0036 or other variant
started. No staging, commit or push.

## Current continuation: coordinated production-ready TextButton

Historical H1–H3 continuation; superseded only by the native-first H4 status above.

**Status: approved H1–H3 implemented; shared removal/publication correction
VERIFIED and both complete expanded native flows PASS (2026-10-12).**
The 2026-10-11 owner instruction accepts the exact styled-text v4 schema,
non-layout component wrappers and ordinary styling/interactions in
[ADR-0037 H](../adr/0037-button-content-projection-and-native-fitting.md#h-expanded-button-contract--partially-accepted).
H4 contains the coordinated resource/v5, stable-control composed-content and
public-semantic proposal, conditionally approved on 2026-10-12 with G-H4.0 first.
That native gate FAILED; dependent H4 implementation is stopped. No dependent
API is admitted by the conditional approval; this does not stop
independent H1–H3 implementation. Full TextButton production readiness is not
claimed. The completed first-slice record below is historical and preserved.

The current developer example is
[text_button_demo.dart](../../examples/counter/lib/text_button_demo.dart).
Historical test orchestration described below now lives in
[text_button_acceptance.dart](../../examples/counter/lib/text_button_acceptance.dart);
the example/fixture separation and quick-tap correction are recorded next.

| Coordinated implementation checklist | Current outcome |
|---|---|
| Styled fitting and shared configuration | Implemented separate optional v4 capability, mappingVersion 2, exact 36-byte padding extension and typed metric key. Legacy text v1/v2 and button v3 dispatch/capability retained. Detached/live/Phase A use the same descriptor; explicit Android content padding replaces managed insets once. |
| Component wrappers | Implemented scoped Element child inflation and normal ComponentElement lifecycle, validating the current plain Text terminal before physical registration. No layout terminal is dropped. Added lazy-mount initial completion through the existing adapter; no engine/queue change. |
| Styling/theme/state/focus | ButtonStyle, TextButtonTheme/Data, ThemeData aspect, WidgetStateProperty/controller, styleFrom, property resolution, Dart size constraints/alignment and native event/focus mappings implemented. Caller-owned inputs detach without disposal. Complete iOS and Android expanded flows now pass, including removal and final continuing input. UIKit pointer/hardware-key coverage is not established. |
| Deterministic/reference checks | 23 expanded Flutter cases PASS (reused). 18 public/wire cases, 24 projection cases including five unsized layouts and lazy removal, 245 shared regressions, 19 Android measurement tests, 10 distinct UIKit fitting cases and 12-package architecture checks PASS. Native mounted acceptance is recorded separately below. |
| H4 gated content/public choices | H4 conditionally approves exact glyph/rich/chrome v5, stable-control composition and shape/hit/role limitations, subject to G-H4.0. The proposed passive composition FAILED UIKit rendered-feedback verification. No icon fields encoded into accepted v4; no H4 composed host or extra public parameter implemented. |
| Final completion | Bounded shared publication repair and full native runtime acceptance pass. H4 implementation is stopped at failed G-H4.0, AppBar BLOCKED and ADR-0036 Proposed/BLOCKED; whole TextButton production readiness is not claimed. Independent release and hygiene checks are recorded separately. No staging/commit/push. Routine logs are outside the repository; historical evidence is unchanged. |

Existing abstractions inspected: Element/ComponentElement scoped child inflation;
NativeControlElement/root event/focus/materialisation ownership; Theme/MediaQuery/
TextStyle and ChangeNotifier; intrinsic service/context/cache; FFI codec/transport/
bindings; both native descriptors, Phase A validators, registration/cleanup and
resource owners; original Control probes. New abstractions are limited to missing
shared style/state values, typed padding descriptor and private projected adapter.
No second scheduler, layout, environment, navigation, cache or native owner.

Ownership: Dart owns configuration, inherited lifecycle and final structural
frames; Natively owns projection, cache/transport and one canonical transaction;
UIKit/Android own native views, internal content, input, focus eligibility and
feedback. Styled detached fitting must describe the displayed control. Existing
ownership is sufficient; approved H1/H2 extend its inputs/terminal selection.

### H4 native feasibility gate — 2026-10-12

**G-H4.0 FAILED; H4 implementation stopped under the owner's mandatory gate.**
The coordinated proposal was conditionally approved, not accepted as empirical
proof. A disposable copy of the existing UIKit Control project/test infrastructure
ran on iPhone 17 Pro, iOS 26.0, simulator
`A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B`, built with the installed Xcode/iOS 27 SDK.
The fixture used three traditional `UIButton(type: .system)` controls with
configuration nil: a native title/image reference, a proposed passive compartment
with two ordinary UILabels, and a compartment with an UIImageView plus two
UILabels. Each proposed-wrapper candidate contained the real UIButton and its
noninteractive content compartment as siblings, exactly the proposed native
hosting boundary. All were in one UIScrollView with immediate touch delivery.
The SF Symbol was only a native probe image, not an H4 glyph-resource admission.

XCUITest delivered a 1.5-second hold/release and a quick tap to each control.
`testGatherNativeContentFeedback` completed one collection test, zero failures,
14.158 seconds; that result means **capture succeeded, not G-H4.0 passed**.
Intermediate frames were captured after 0.350–0.366 seconds of continuous native
contact. The visible screen recording was inspected independently of the
window captures. Configuration stayed nil, center hit tests reached the actual
UIButton, rest/held object identities matched, and each control delivered two
touchUpInside events. These facts did not make the passive content fade.

| Independently compared measured control rectangle | Observed rendered result |
|---|---|
| Native title/image reference | Visibly faded; 9,050 changed pixels. Held text/icon contrast against white was approximately 20% of its resting value. This is observed evidence, not a feedback constant to implement. |
| Two passive UILabel children | No visible fade; zero changed pixels in its own rest/held rectangle, contrast unchanged. |
| Passive image plus two UILabel children | No visible fade on either image or text; zero changed pixels in its own rest/held rectangle, contrast unchanged. |

The retained system control owns contact and fades its native-managed content;
the sibling compartment's pixels do not participate. The proposed passive hosting
boundary therefore fails the required authentic composed-content feedback even
with correct hit testing and highlighted state. No custom alpha, animation,
touch forwarding, replacement control or renderer was added. This rejects this
candidate; it is not a claim that every possible native mapping was investigated.

| H4 gate | Current result |
|---|---|
| G-H4.0 | FAILED on UIKit composed-content rendered feedback. Cancellation, scroll initiation, long-press semantics, disabled/focus/accessibility checks and Android feasibility remain BLOCKED/not executed after the first failure. Quick tap and hold/release input were collected; complete interaction acceptance is not claimed. |
| Resources/wire | BLOCKED; no H4 bundled glyphs or optional measurement v5 implemented. |
| Composition/layout | BLOCKED; no production composed-content host implemented. |
| Public API conformance | BLOCKED; existing pinned audit retained, no H4 public extension implemented. |
| Native configuration/fitting | BLOCKED for H4; unaffected H1–H3 evidence retained. |
| Real public runtime, both platforms | BLOCKED for H4; independent native feasibility is not public-runtime acceptance. |
| Shared family contract | BLOCKED for H4 additions; existing retained-update checks/evidence unchanged. |
| Final affected gates | BLOCKED for H4 completion; documentation whitespace, links and preservation checked only. |

Existing abstractions inspected: UIKit Control/XCUITest harness;
NativelyMeasurementHost default-system configuration and retained setters;
existing scroll touch delivery; MaterialButton profile and existing registry/
NativelyViewGroup composition proposal. Reason a new production abstraction is
necessary: none established; the disposable probe is evidence only. Dart owns
declared configuration and structural layout; Natively owns projection, native
registration and publication; UIKit/Android own interaction and feedback. The
candidate cannot extend UIKit's content feedback to the passive compartment
through the tested ownership mapping. Existing H1–H3 ownership remains intact.

Diagnostics, probe source, xcresult, PNGs, observations, screen recording and
pixel comparison are outside the repository at
`/tmp/natively-h4-feasibility-20261012/` (temporary, not durable repository
evidence). The settled capture/result set is authoritative; an earlier build
failed on a renamed SDK rectangle-string API and initial diagnostic snapshots
were taken before the reference fade settled. Neither attempt was a native-gate
verdict. No existing acceptance programme was rerun.

Flutter API verified: reuse the complete H4 inventory in ADR-0037 against Flutter
3.47.2 / Dart 3.13.2; no public API changed. Intentional deviations remain
proposals and are not newly admitted. Owner decision: reconsider the failed
composed-feedback architecture/requirement before resuming H4. Do not silently
narrow ordinary Widget composition or implement synthetic feedback. No H4
production/API/ABI/resource changes, staging, commits or push.

### H4 inside-control feedback alternatives — 2026-10-12

**Investigation complete; automatic descendant feedback FAILED. H4 remains
BLOCKED. The fallback below is a proposal, not an implementation or approval.**
The earlier sibling-hosting failure is preserved and was not repeated as a new
experiment. Two new disposable UIKit Control copies tested passive descendants
inside a retained `UIButton(type: .system)`, configuration nil: first inside a
nested UIView compartment, then as direct UILabel/UIImageView subviews. Each
copy used the same independent traditional title/image reference, ordinary text
and mixed image/text candidates, on the same iPhone 17 Pro/iOS 26.0 simulator
identified above. No highlight colour/image, opacity, tint dimming or custom
feedback was assigned. The template image inherited the actual button's tint.

XCUITest supplied genuine 1.5-second holds/releases and quick taps. The nested
collection completed one test, zero failures, **17.118 seconds**; the verified
direct-child collection completed one test, zero failures, **14.224 seconds**.
These counts prove collection, not feedback acceptance. Held captures followed
0.350–0.366 seconds of continuous contact. The recorded intermediate frames and
released XCUITest screenshots were inspected, independently of highlight flags.

| Candidate, tested nested and direct | Rest → held → released observation |
|---|---|
| Independent native title/image reference | Visible native fade: 9,050 changed pixels in its measured button rectangle; held/rest ink contrast approximately 0.20. Released rectangle matched its rest pixels exactly. The ratio is a measurement, not an implementation constant. |
| Two ordinary UILabel descendants | Zero changed rest/held pixels; contrast ratio 1.0; released rectangle matched rest. |
| UIImageView and two UILabel descendants | Zero changed rest/held pixels; contrast ratio 1.0; released rectangle matched rest. |

All actual UIButton identities remained stable, configuration remained nil,
center hit tests reached the control and each delivered two touchUpInside events.
The button's alpha remained 1 and effective tintAdjustmentMode remained normal.
Its passive labels/images remained unhighlighted, alpha 1 and normal tint mode
during contact. This proves no automatic feedback for these tested descendants;
it does not establish impossibility for every supported UIKit strategy. Complete
cancellation, scrolling, disabled, focus and accessibility acceptance was not
run after this feedback failure. No Android runtime pass is claimed here.

The settled nested source/captures/result/recording are at
`/tmp/natively-h4-inside-20261012/`; the verified direct-child equivalents are at
`/tmp/natively-h4-direct-20261012/`, including
`verified-direct-feedback.xcresult`, `verified-native-contact.mov`, rendered
comparisons and released attachments. An initial copied direct test accidentally
launched the nested app identifier; its result is excluded. The corrected test
launches `com.natively.h4direct`. These diagnostics are temporary, outside the
repository; existing durable evidence is unchanged.

**Public UIKit contracts, automatic versus coordinated:**

| Public mechanism | Established contract and boundary |
|---|---|
| [UIControl.isHighlighted](https://developer.apple.com/documentation/uikit/uicontrol/ishighlighted) | Native control touch handling changes its own state. The inside probes do not show propagation to arbitrary descendant appearance. |
| [UILabel.isHighlighted](https://developer.apple.com/documentation/uikit/uilabel/ishighlighted) and [highlightedTextColor](https://developer.apple.com/documentation/uikit/uilabel/highlightedtextcolor) | Explicit label state and a non-nil highlighted colour provide label-specific rendering. Neither input was automatically supplied by UIButton. Coordinating them would be Natively work, not inherited system fade. |
| [UIImageView.isHighlighted](https://developer.apple.com/documentation/uikit/uiimageview/ishighlighted) | Selects normal/highlighted image content. Apple's [image discussion](https://developer.apple.com/documentation/uikit/uiimageview/image) additionally describes default image highlighting when highlightedImage is nil; neither description establishes automatic parent-state propagation or general child fade. Here the image state stayed false. Explicitly setting it is a separate, untested coordination strategy. |
| [tintAdjustmentMode](https://developer.apple.com/documentation/uikit/uiview/tintadjustmentmode-swift.property) | Effective mode inherits through ancestors; dimmed changes effective tint and notifies tint-aware views. UIButton did not switch it during these presses. Explicit dimming is not the system press transition and does not supply feedback for every explicitly coloured label or arbitrary decoration. |

**One recommended candidate: retained control with native-local content
presentation.** Keep the passive compartment inside UIButton on iOS and within
the existing proposed stable native host beside MaterialButton on Android.
Keep control-managed title/image projection wherever representable; ordinary
multi-view children retain Dart layout and native child objects. Containment in
UIKit's managed titleLabel/imageView was not adopted: their public content APIs
do not establish a general-purpose composition container/fitting contract.
Manipulating their UIKit-owned geometry to borrow internal feedback would need
a separately justified ownership mapping, not a screenshot workaround.

On iOS, the smallest supported animation route is the existing
`NativelyConfiguredButton.isHighlighted` observer plus the passive compartment's
alpha. Native highlight entry supplies the pressed appearance immediately;
native highlight exit requests restoration through public
[UIView.animate](https://developer.apple.com/documentation/uikit/uiview/animate(withduration:delay:options:animations:completion:)),
with zero delay and interaction/current-animation options. UIKit executes the
interpolation, using [documented animation options](https://developer.apple.com/documentation/uikit/uiview/animationoptions);
Natively must choose an explicitly approved endpoint, duration and curve.
There is no verified public system-button fade recipe to reuse. No Apple's
private constants are inferred from the measured reference. This would be
**UIKit-executed custom content feedback**, not automatic UIButton feedback.
No fallback code, animation or manually coordinated child highlight was added.

Only actual native state transitions would request presentation changes, not
Dart events, parent rebuilds or configuration reapplication. A newly attached
compartment must reflect current native state once; compatible updates must not
restart feedback. UIKit keeps contact, cancellation, scrolling and focus;
existing native disable/removal paths terminate interaction. The compartment
is passive, with one control activation/accessibility node, and no independent
callbacks, native IDs, scheduler, timer or recogniser. Quick-tap visibility and
interruption/restoration are requirements for a new gate, not proven by this
proposal. Existing H1–H3 automatic title/image fade remains unchanged.

**Framework precedent and Android boundary:** Apple's
[SwiftUI ButtonStyleConfiguration](https://developer.apple.com/documentation/swiftui/buttonstyleconfiguration)
exposes label/pressed state while ButtonStyle retains standard interaction;
that supports separating appearance from interaction, not a claim about
UIButton descendant fade. React Native's
[TouchableOpacity](https://reactnative.dev/docs/touchableopacity) explicitly wraps
children in an Animated.View. Its [Pressable](https://reactnative.dev/docs/pressable)
uses Pressability and offers foreground native ripple above opaque children.
Those are framework feedback/interaction choices, not evidence of automatic
UIButton/MaterialButton child feedback; do not import their recognisers or
animation architecture into Natively.

The installed MaterialButton 1.13.0 extends AppCompatButton, not ViewGroup.
Its [managed-background contract](https://developer.android.com/reference/com/google/android/material/button/MaterialButton)
and [versioned helper source](https://github.com/material-components/material-components-android/blob/1.13.0/lib/java/com/google/android/material/button/MaterialButtonHelper.java)
put its ripple in the background. Passive sibling content can obscure that
ripple, especially with opaque images/backgrounds; a text-only screenshot would
not prove arbitrary composition. Do not replace the managed background or share
one Drawable instance between separate view owners.

The corresponding candidate is a platform
[RippleDrawable](https://developer.android.com/reference/android/graphics/drawable/RippleDrawable)
in the stable host's [native foreground](https://developer.android.com/reference/android/view/View#setForeground(android.graphics.drawable.Drawable)),
above passive content. The retained `NativelyConfiguredButton.drawableStateChanged`
and public `drawableHotspotChanged` extension points would supply actual native
state/hotspot in the host's coordinates. Preserve Material's managed shape,
background and interaction; suppress its background ripple through its public
rippleColor input only in composed mode so there is one visible effect. The
foreground needs the correct native colour/state list, mask, bounds and lifecycle.
Android supplies ripple rendering/animation; Natively supplies native-local
state/draw order. This is an unverified proposed extension, not proof of unchanged
MaterialButton feedback or permission to implement a custom ripple renderer.
Foreground API 23 and RippleDrawable API 21 fit the accepted minimum API 24;
no SDK/dependency change is proposed. No Android probe was run in this review.

Existing abstractions inspected: UIKit Control/XCUITest; existing
NativelyConfiguredButton highlight/drawable-state observers; native descriptor
setters, stable-host/compartment proposal, registry and Dart layout adapter.
Reason a new abstraction is necessary: no new production abstraction is approved;
the candidate extends those native owners only. Dart owns configuration and
structural frames; Natively owns retained composition, native-local appearance
mapping and canonical publication; UIKit/Android own contact, focus, cancellation
and animation execution. Automatic native content feedback is insufficient for
the tested arbitrary descendants. An explicitly mapped appearance policy, not
a second interaction owner, is the proposed change.

**Exact owner decision:** amend ADR-0037 H4 to permit native-local composed-content
presentation, acknowledging UIKit-executed, Natively-defined fading and the
Android foreground-ripple mapping. Specify/approve the iOS visual policy rather
than claiming exact automatic system fade. Existing projected content continues
using unmodified native feedback. This amendment is not accepted by this record.
If exact automatic system fade for arbitrary composition remains mandatory,
keep H4 composition deferred; no passing mapping has been established.

After that approval only, prove the candidate in disposable native infrastructure
before production: (1) text, mixed and opaque passive content with real quick tap,
hold/release, drag/cancel and scroll; inspect intermediate/released frames beside
independent references; (2) disabled/re-enabled, focus/AX/hit testing with one
activation owner; (3) retained label/style/content changes during contact and
unchanged/sibling/callback-only updates without feedback restarts. One iOS runtime
and one responsive API 36 environment suffice. Failure stops H4 again. Only a
genuine amended G-H4.0 pass permits the already defined later gates, including
public-runtime observations; existing unaffected evidence is reused.

Flutter API verified: unchanged complete ADR-0037 H4 inventory, pinned Flutter
3.47.2 / Dart 3.13.2. Intentional deviation proposed here is composed-content
native-local feedback, not a new public API. No production, public API, resource,
measurement v5 or ABI change; no staging, commits or push.

### H4 architectural finalisation — 2026-10-12

Documentation-only source/platform review amended
[ADR-0037 H4](../adr/0037-button-content-projection-and-native-fitting.md#h4-native-first-title-image-and-styling-completion--accepted-scope)
into one coordinated owner-review package: immutable bundled glyph identity,
optional content-button v5 (rich metrics and native chrome included), normal
Widget child composition, complete pinned style inventories and stable actual
native controls across content-strategy changes. The earlier view-replacement
and generic UIControl/clickable-container feedback assumptions are superseded.
UIKit remains the traditional system UIButton with configuration nil; Android
remains the installed MaterialButton profile. The approved v1–v4, mutation ABI,
environment and canonical publication contracts are unchanged.

**H4 stays Proposed; complete implementation readiness is BLOCKED.** Public
UIKit APIs do not establish traditional native fade for arbitrary passive child
views; MaterialButton is not a ViewGroup. G-H4.0 must independently prove the
proposed composed-content mapping and then observe it in the public runtime.
No custom fade/ripple, replacement control or silent content restriction is
approved as a fallback. The ADR requests one owner approval of the exact package
and gate-first sequence; a failed gate stops implementation. No H4 tests were
run or production APIs/hosts/ABI implemented during this review. All prior
verified fixes and acceptance evidence remain intact; no staging/commit/push.

### Retained callback and style updates — 2026-10-12

The owner's original developer-demo reproduction was checked with genuine Save
taps on both platforms. Counter-only callbacks already generated **zero native
button writes**, with stable Element/native identity. UIKit's visible fade matched
an independently configured traditional `UIButton(type: .system)` in the same
native scroll viewport. Normal Widget rebuilds and this fade are not remounts.

The related defect was local to **both TextButton native configuration adapters**:
a legitimate property change reapplied unchanged title, font, insets and other
configuration. The initial iOS public observer failed with nine title assignments
for four actual label changes. That failure is retained separately from the
corrected pass. Existing Dart reconciliation/property diffing needed no change.
The retained UIKit and Android application functions now assign only changed
live values; existing canonical property maps distinguish changed foreground,
background, overlay and Android resource inputs. Absent UIKit foreground still
uses native tint, and no highlighted state, managed ripple background or animator
is reset. Detached fitting and live controls keep the same resulting descriptor.

Existing abstractions inspected: NativeControlElement, keyed reconciliation,
projected Text lifecycle, intrinsic cache, canonical native property maps,
Phase A configuration templates and retained UIKit/MaterialButton setters.
Reason a new production abstraction is necessary: none. Dart owns declared
configuration and structural frames; Natively owns property diffing, fitting and
canonical publication; UIKit/Android own contact, feedback, cancellation and
focus. Existing ownership is sufficient. No new renderer, scheduler, state
machine, diff engine, ABI or public API was introduced.

| Focused evidence | Result |
|---|---|
| Dart projection and family updates | 33 cases pass, including four parameterized TextButton/generic Button × platform cases: unchanged/sibling updates, label, current callback, applicable style, enabled transitions and removal. An accidental test-edit predicate failure was corrected to the original assertion before this passing run. |
| Real iOS developer demo | iPhone 17 Pro / iOS 26.0: input driver 56.477 s and mounted observer 64.649 s, one test each, zero failures. Eight Save callbacks; four label changes/four title assignments; zero counter-only writes. 3,309 frame observations retain the same UIButton/parent with no invalid frames. Native scrolling cancels contact without activation. |
| UIKit contact appearance | Actual public-demo intermediate captures and frame traces inspected: native fade, release and held style update remain visible. Held foreground-update intervals stay at title strength 0.2 for both the Natively button and independent system reference; this is observed evidence, not an implementation opacity constant. |
| Focused UIKit regression | Three existing fitting/contact/background methods pass, zero failures, 2.700 s; fitting, held style parity and explicit background replacement/clearing remain valid. |
| Focused Android regression | `testRetainedButtonOnlyAssignsChangedInputsDuringContact` passes. Final public-runtime flow: one test, zero failures, 18.010 s on Pixel 9 Pro / API 36, arm64 16 KiB Google Play image, responsive `Natively_Phase15E_Pixel9Pro_API36_Control_20261011` AVD. Eight Save callbacks; four label changes/four title writes; zero counter-only writes. All 655 frame observations retain the same View/parent, with zero invalid frames and 175 pressed frames. Rendered labels, managed background/animator, enabled transitions and genuine cancellation are checked. |
| Android contact appearance | Public-demo contact captures were visually inspected against an independent MaterialButton in the same native viewport. The short hold shows native ripple. At the matched two-second hold the reference ripple has also finished before its foreground update; Natively and the reference both remain pressed and display the new red foreground without restarting feedback. An initial shorter reference hold was not equivalent and was replaced by this matched-duration comparison. |

The original public demo remains readable, with private widget classes for its
update controls. The reusable [button-family testing contract](../TESTING.md#button-family-retained-updates)
requires future variants to extend the same checks for their admitted inputs.
Generic Button's earlier identity/current-callback evidence is reused; no future
variant was created. Unaffected appearance, overlay, fitting, scrolling,
publication and scaling evidence is preserved. Routine diagnostics remain
outside the repository under `/tmp/natively-textbutton-updates-20261012/`.
Flutter API verified: the existing complete audit, **Flutter 3.47.2 / Dart 3.13.2**;
public semantics and intentional deviations are unchanged. H4 remains unapproved;
no staging, commit, push or other phase work.

### Readable examples and immediate native press feedback — 2026-10-12

The developer demo now has four private widget sections for ordinary/disabled,
styled, tap/long-press and naturally sized TextButtons. Constructor usage stays
visible; it contains no acceptance controllers, artificial size wrappers or
callback phases. The separate acceptance fixture preserves its original labels,
keys, counters, contact updates, focus, coverage, removal and completion checks.
Named callback modes replace numeric modes. Its styled flow is the default;
`NATIVELY_STYLED_BUTTON_DEMO=false` selects the earlier projection flow. See the
[Counter instructions](../../examples/counter/README.md#textbutton-examples).
All extracted subtrees use dedicated widget classes, with meaningful declaration
groups and one blank line between sibling widgets in multiline lists.

The owner separately authorised moving the entire `example/` directory to
`examples/`, including navigation unchanged, and replacing exactly two ignore
paths. The move check recorded 2,767 unchanged navigation entries with identical
inode, size, modification time and symlink targets. Subsequent concurrent
navigation edits are preserved. Active template/tool/documentation paths follow
the rename; historical evidence bytes and recorded commands are retained.

Held-press fading did not prove quick-tap feedback. UIKit's default
`UIScrollView.delaysContentTouches` delayed touch-down until short taps had ended.
The owner approved a narrow native scroll-delivery correction. The existing
`NativelyScrollView` now delivers touch-down immediately and permits UIKit's
`touchesShouldCancel(in:)` hook to cancel UIButton tracking when scrolling begins.
Both ordinary UIButton and `NativelyConfiguredButton` must yield: limiting the
hook to TextButton blocked genuine drags beginning on the fixture's ordinary
buttons after text scaling. Text fields and sliders keep the superclass policy.
Neither button configuration, highlighting nor fade timing is emulated.

Existing abstractions inspected: the public demo/fixture components, retained
`NativelyConfiguredButton`, `NativelyScrollView` and its UIKit delegate hooks,
independent Control references and existing mounted/input acceptance pairs.
Reason a new abstraction is necessary: none. Dart owns declared composition and
frames; Natively owns the existing adapter/transport; UIKit owns contact,
highlighting, cancellation and scrolling. The native scroll owner's existing
hooks are sufficient, with no additional scheduler, state machine or view.

The running introductory Natively app was recorded under genuine short taps.
Intermediate frames visibly show **OK**, **Save document** and **Save** fading
and restoring; the save counter advances once per tap. This is actual public
runtime evidence, not just a highlighted flag or an independent native fixture.
The diagnostic's unrelated final offset assertion failed because the short page
fits its viewport and elastically returns; it is not counted as a passing test.
Real scrolling and cancellation are verified by the complete styled fixture.

| Affected verification | Result |
|---|---|
| Introductory public demo | iOS genuine-input smoke: one test, zero failures, 16.408 s. Android isolated native-input smoke passes counters, disabled/re-enabled, style, tap/hold and natural sizes. Both debug builds pass. |
| Styled acceptance fixture | iPhone 17 Pro / iOS 26.0: driver 107.659 s and mounted observer 135.710 s, one test each, zero failures, all 17 checkpoints. Android API 36: one test, zero failures, 22.475 s. |
| Earlier projection fixture | Same iOS runtime: driver 52.742 s and mounted observer 93.505 s, one test each, zero failures. Android API 36: one test, zero failures, 12.358 s. |
| Scroll delivery regression | One real-UIKit native method, zero failures, 0.095 s: immediate delivery, both button types yield, text-field/slider superclass policies retained. |
| Final source/project checks | Four targeted Dart files format without changes; example/fixture analysis has no issues; six CLI template cases, 12-package architecture and all six hygiene suites pass. |

Android uses the responsive API 36 control AVD
`Natively_Phase15E_Pixel9Pro_API36_Control_20261011`; iOS uses simulator
`A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B`. Earlier contaminated/failed attempts
remain separate from these passes. Routine logs, recordings and captures stay
outside the repository under `/tmp/natively-text-button-readability-20261012/`.
Unchanged fitting, API, conformance and other-phase evidence is reused.
Updated relative documentation targets resolve. The pre-existing Phase 4 report
link in `native/ios/README.md` remains unresolved and is outside this correction.
Flutter API verified: the existing complete TextButton/styleFrom audit, baseline
**Flutter 3.47.2 / Dart 3.13.2**; no public member or new intentional deviation.
H4 remains unapproved, AppBar BLOCKED and ADR-0036 Proposed/BLOCKED. No staging,
commit, push or further phase work is authorised.

### Historical native plain appearance correction — 2026-10-12

This corrected the resting fill under the previous `.plain()` profile. Its
passing comparisons did not prove the traditional default system-button fade
requested by the owner. The correction below supersedes that iOS appearance
mapping; the earlier results remain evidence for their recorded profile only.

The solid-blue resting fill was caused by assigning an absent resolved colour
to `UIBackgroundConfiguration.backgroundColor`: UIKit interprets `nil` as tint,
rather than preserving the fresh `UIButton.Configuration.plain()` background.
[Apple's background contract](https://developer.apple.com/documentation/uikit/uibackgroundconfiguration-swift.struct/backgroundcolor)
establishes that distinction. The shared
[configuration builder](../../native/ios/Sources/NativelyIos/NativelyMeasurementHost.swift)
now assigns the background only when `buttonBackground` resolves an explicit
background or overlay. Retained updates still use a freshly prepared template,
so removing a fill restores the native plain baseline on the same button.
Explicit transparent colour remains a present override. Nearby foreground
fallbacks intentionally retain UIKit's disabled-colour resolution.

The existing fitting harness reproduced the defect before the correction:
two new methods failed with 24 assertions, including rendered differences.
After correction, **13 distinct UIKit methods pass** (12 in 1.809 s and one in
1.769 s), including all ten existing affected fitting/style cases. **48 rendered
comparisons** match an independently configured UIKit plain reference exactly
on white and nonwhite surfaces. They cover default/foreground/font-padding,
fill replacement/clearing/transparency/overlay removal, light/dark and native
normal/pressed/held-update/cancelled/disabled/re-enabled states. State observations
and nonblank rendered pixels are both checked; genuine input is verified below.

The rebuilt public Dart demo passed one cooperating iOS flow on iPhone 17 Pro,
iOS 26.0: the input driver passed in **82.829 s**, and the mounted observer passed
in **103.917 s**, each with zero failures. Android API 36 on
`Natively_Phase15E_Pixel9Pro_API36_Control_20261011` passed **one public-runtime
instrumentation test, zero failures, 22.006 s**, plus two existing focused native
unit cases. Real input covers tap/hold/release/cancellation, style while held,
child-colour clearing, disable/re-enable and focus; Android also proves native
hover and hardware-key activation. Identity and intrinsic fitting remain stable.
I inspected actual public-runtime screenshots: iOS labels are readable without
blue fill; Android and the lower generic controls retain their native appearance.
The public Dart fixture and Android production mapping were not changed.

The focused variants stop before removal and preserve every original full-flow
assertion. At that checkpoint the publication blocker below was unresolved;
the subsequent approved repair is recorded separately. H4 remains unapproved.
This is an appearance pass, not full TextButton production readiness. Existing
23-case Flutter 3.47.2 / Dart 3.13.2 reference evidence is reused because shared
style resolution and null/clear semantics are unchanged. Native plain appearance
was the intentional UIKit mapping at that checkpoint; the traditional system
mapping below supersedes it. Routine logs
and captures are local under `/tmp/natively-text-button-appearance-*` and
`/tmp/natively-text-button-*-public-*.png`; no new repository evidence collection
was created. Architecture (12 packages), hygiene (six suites), documentation
links and whitespace pass. No staging, commits, ABI or ownership changes.

### Traditional system-button press fade correction — 2026-10-12

The Control reference uses `UIButton(type: .system)` with no configuration.
Natively assigned `.plain()`, selecting a different UIKit feedback profile.
The earlier 48 rendered comparisons used another `.plain()` button, so they
could not establish the requested traditional fade. The owner's recording
shows that distinction during contact, rather than merely at rest.

Existing abstractions inspected: `NativelyMeasurementHost.configureButton`,
`makeConfiguredButton`, `applyConfiguredButton`, `NativelyConfiguredButton`,
the shared native preferred-fit query and metric context, Control's native
reference and the public mounted observer/input driver. Reason a new abstraction
is necessary: none. The existing subclass and its native state-event handling
are retained without changes.

The shared native builder now leaves configuration unset. It applies the title,
resolved font, normal/declared disabled foreground, physical content insets and
optional composed background/overlay through UIKit value setters. Absent normal
foreground stays unset, so clearing an explicit colour restores inherited tint.
No highlighted colour, opacity or animation is assigned. Absent fill clears the
background. Prepared measurement and live updates use the same native profile;
compatible updates preserve the control and its active highlighting. Actual
disable still cancels contact through the existing subclass. The native resource
identity is `TextButton/system-default/map2`, preventing reuse of the old profile's
metric cache entry without changing an ABI or wire shape.

Ownership analysis: Dart owns declared styling and structural constraints;
Natively owns shared preparation and value transport; UIKit owns internal title
layout, touch/highlight state and the visible fade. The platform requirement is
traditional system-button feedback under genuine touch. Existing ownership is
sufficient; removing the conflicting configuration restores that native mapping.
No generic Button, Android, navigation or publication implementation changed.

The focused fitting harness uses independently configured default system buttons,
including foreground clearing and inherited tint, explicit padding/fill, disabled
state, light/dark appearance, retained held updates and restrictive allocations.
**13 distinct native methods pass**: 12 in the first focused selection, followed
by the corrected required-self-constraint diagnostic alone. **48 rendered
comparisons** have zero channel difference. One initial diagnostic expectation
encoded the old plain profile's self-constraint behaviour; the default system
reference honours those constraints without allocating a frame. Production
compressed preferred fitting installs no self constraints and remains unchanged.

The mounted public test adds one independent default system reference solely
inside the test window. Genuine Android input and previously completed expanded
publication/removal evidence are reused; neither programme is rerun. The iOS
driver retains every existing appearance-flow callback/style assertion and then
presses the independent reference and the ordinary Dart-created Natural Row
TextButton. Comparing Natural Row before the callback checks initially offset
their shared demo tap counter; moving that comparison afterwards preserves all
original assertions and verifies its one real activation. Disabled foreground
and pressed-overlay expectations now use the existing resolved style inputs.
The reference also follows actual enabled transitions when a previously seen
phase recurs after disable-during-contact; otherwise it remains disabled and
cannot supply genuine held reference evidence. That failed observer attempt is
preserved separately from the corrected comparison.
These are test-fixture corrections, not new native event or layout mechanisms.

The final paired public-runtime comparison passes on **iPhone 17 Pro / iOS 26.0**
(simulator `A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B`): the genuine-input Control driver
executes **one test, zero failures, 92.032 seconds**; the mounted Natively observer
executes **one test, zero failures, 139.247 seconds**. The existing 15 appearance
checkpoints retain their fitting, callback, style, enabled-state and native-identity
assertions. Genuine holds, release, drag-out cancellation, long press, disable and
re-enable, explicit foreground/clearing and style change during contact are exercised.
The ordinary public Natural Row TextButton and styled public action both visibly
fade in the running app, alongside the independently configured system button.
Intermediate full-window captures were inspected, including contact and release.
All three controls have a measured held title-presentation strength of approximately
0.20 against resting 1.0; release captures show intermediate restoration. These are
observations of UIKit, not production opacity/timing constants. Ordinary buttons
remain unfilled. The original report incorrectly described the styled action's
faint held background as an explicit demo overlay: current source confirms that
`styleFrom` derived it from foreground colour without an explicit overlay request.
The focused correction below removes that implicit iOS fill. This earlier pair
established fade, not absence of an unwanted styled background. It is recorded in `public-driver-reference.log`,
`public-observer-reference.log` and `public-press-reference.mov`.

Routine build/test logs, genuine-input recording and intermediate window captures
are outside the repository under `/tmp/natively-system-fade-20261012/`. Historical
failed attempts remain there and are not counted as passes. The current mapping
is the owner-approved amendment in
[ADR-0037 E](../adr/0037-button-content-projection-and-native-fitting.md#e-configured-native-admission-appearance-and-preparation--accepted).
Existing Flutter 3.47.2 / Dart 3.13.2 public/style-resolution evidence remains
valid; this correction changes the intentional UIKit appearance mapping only.
Final architecture (12 packages), hygiene (six suites), relative documentation
links and whitespace checks pass. The public Dart demo and excluded `.gitignore`
remain byte-identical to the start of this correction; no navigation files changed.
H4 remains unapproved, AppBar BLOCKED and ADR-0036 Proposed/BLOCKED. There is no
new public API, production-ready claim, staging, commit or push.

### Implicit foreground overlay correction — verified 2026-10-12

The readable public `text_button_demo.dart` supplies foreground, typography and
padding for **Save changes**, with no background or overlay. `styleFrom` derived
a Material overlay from that foreground; the existing resolver transported it
as `buttonOverlay`, and the unchanged UIKit setter composited it into the native
background during contact. The fault was in native style resolution, not the
example or UIKit's default fade.

Existing abstractions inspected: `TextButton.styleFrom`, `ButtonStyle.copyWith`
and `merge`, `WidgetStateProperty`, `TextButtonTheme`, `_ButtonConfiguration`,
the shared detached/live UIKit configuration and the existing frame observer and
genuine-input driver. The owning module is `natively_widgets`. One private
`WidgetStateProperty` subtype retains overlay provenance because resolved colour
alone cannot distinguish an implicit foreground overlay from an explicit one.
It preserves the same public pressed/focused/hover/resting values through
copy/merge and theme reuse. The existing resolver filters only implicit overlays
on iOS, **before** widget-to-theme fallback; explicit component overlays therefore
remain eligible even under locally supplied foreground styling. No new renderer,
view, scheduler, state machine or public API is introduced.

Explicit backgrounds and overlays retain their accepted native mapping, including
replacement, transparent values and clearing. An explicit iOS overlay is a
state-resolved native background fill, not Material ink; it is not silently lost.
Android continues receiving the derived Material overlay. UIKit owns highlighting,
fade and scroll cancellation; Dart owns immutable style inputs; Natively resolves
and transports admitted properties. Detached/live configuration, fitting and
quick-touch delivery remain unchanged. H4 is not started.

Focused deterministic verification passes **31 projection/state cases**, including
three new iOS implicit/explicit/theme and Android regressions, plus **nine public
style/API cases**. The implicit-overlay case failed against the original mapping
before the correction. A broader unchanged public API compile-fixture test still
fails because `named-icon` expects omitted `icon` to be rejected, although the
existing `TextButton.icon` factory admits its default null icon. This pre-existing
test inconsistency is preserved separately; the broader file is **not** reported
green. Affected analysis reports no issues.

The actual readable public demo passes its paired genuine-input comparison on
**iPhone 17 Pro / iOS 26.0**, simulator
`A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B`: **one driver test, zero failures,
36.603 seconds**, and **one mounted observer test, zero failures, 64.635 seconds**.
The independent reference is a traditional `UIButton(type: .system)` with equivalent
explicit foreground, font and content insets. The running Dart-created default
and purple/red styled buttons visibly fade during quick taps and holds with a
clear background. Held and intermediate release captures were inspected; styled
and reference held title strength is approximately 0.20 against resting 1.0.
These are UIKit observations, not hard-coded production opacity or timing.
Every observed frame asserts nil configuration and background for the actual
default/styled buttons. Fitting matches the independent reference, native IDs
**9** and **14** retain their objects, disable/re-enable succeeds, and a genuine
drag beginning on the styled button scrolls without activation or stuck highlight.
Long press also runs through genuine input. An initial observer failure used
Flutter Material red in the independent fixture; correcting it to Natively's
actual pure `Colors.red` preserves the failed evidence and the original assertions.

Android's focused existing Material native test
`styledV4PaddingReplacesManagedInsetsAndRetainsFeedback` passes **one test, zero
failures, 4.132 seconds**. It checks independent native fitting, padding, retained
feedback/background identity and disabled cleanup. Unchanged explicit UIKit
background/overlay replacement and clearing evidence, held style-update behaviour
and prior quick-tap/scroll acceptance are reused; completed platform programmes
are not repeated.

Flutter API verified: the existing complete TextButton/default-icon/29-argument
`styleFrom` inventory and eleven-input style oracle remain unchanged. The
foreground/overlay derivation was rechecked in pinned Flutter **3.47.2 / Dart
3.13.2**, revision `d3b14c876900e553bc736ca19295fc09e3853e8e`. Intentional deviation:
implicit Material overlays do not request an iOS fill; explicit overlays retain
the admitted native composition. Diagnostics, video and contact captures remain
outside the repository under `/tmp/natively-text-button-overlay-20261012/`, with
corrected captures in `public-corrected/` and paired results in
`public-driver-corrected.log` / `public-observer-corrected.log`.

### Ordinary Text scale correction — verified 2026-10-12

The demo does not constrain its heading/status rows to fixed heights. The defect
was in the existing widgets adapter: Text display read the nearest MediaQuery,
while its intrinsic node retained the application-root scale. A local 1.0 → 1.5
change displayed font 21 inside the previous 17-point allocation. An additional
compatible-update defect recomputed both old/new properties after the inherited
media changed, losing the native font update for fresh Text widgets with unchanged
content; the first corrected native flow exposed this on the input-status row.

[Text](../../packages/natively_widgets/lib/src/text.dart) now resolves local scale
and rich metric runs before layout.
[NativeControlElement](../../packages/natively_widgets/lib/src/native_control.dart)
applies that existing-owner context hook during both inherited rebuild and
compatible update, compares properties against the last resolved configuration,
and uses existing geometry/property invalidation. The root-scale walk respects
Text's local override. Existing abstractions inspected: MediaQuery/InheritedModel,
NativeControlElement/RootElement, IntrinsicLeafLayoutNode, MeasurementRequest/cache,
LayoutOwner, dirty queue and native UILabel/TextView mappings. No new abstraction
or transaction phase is needed. Dart owns configuration and structural layout;
Natively connects inherited metric inputs to the existing measurement/layout and
mutation owners; UIKit/Android retain intrinsic measurement and presentation.

Four focused regressions (plain/rich × Column/ListView) fail before the correction
and pass after it. They cover short/wrapping text, const retained and freshly
configured siblings, effective width/scale/runs, parent and sibling geometry,
Element/native IDs, property invalidation, explicit local scale over root changes,
and cache reuse: two initial native measurements, two at 1.5, none on return to
1.0. The five affected widget-test files pass **64 distinct cases**, including
these four and existing theme/media/projection checks. Final widgets analysis,
formatting, architecture (12 packages), hygiene (six suites), links and whitespace
checks pass.

Genuine public-demo iOS input passes **one driver test (12.861 s)** and **one
mounted inspection (27.785 s)** on iPhone 17 Pro/iOS 26. At width 362 points,
scale-1.5 labels independently fit in **25.33 points** and receive **26 points**,
with sibling origins **0, 26, 52**; baseline/return allocations are **17 points**
at origins **0, 17, 34**. Native labels retain IDs 5/6/7. The actual scale-1.5
window capture was visually inspected: all three rows are readable without
unintended overlap. Android API 36 public-runtime input passes **one test,
zero failures (3.685 s)**: font 14 → 21 → 14, allocation 17 → 25 → 17 logical
units, independent native fit 16.33 → 24.33 → 16.33, consecutive sibling frames
and retained row/action identities. This Android flow uses the existing
NativelyScrollView's measured visible viewport and normal native touch input.

Routine logs/captures remain outside the repository in
`/tmp/natively-text-scale-20261012/`; earlier diagnostic/test-coordination failures
are retained there and excluded from pass counts. The public Dart demo, iOS
TextButton configuration/fade code, prior evidence, `.gitignore`, ADR-0037, API
classifications and ABI remain unchanged. Flutter API verified: existing Text,
Text.rich and TextStyle inventory; baseline **Flutter 3.47.2 / Dart 3.13.2**.
No public member or intentional compatibility deviation is added. Existing Text
limitations and H4/AppBar/ADR-0036 stop conditions remain unchanged. No staging,
commit or push.

### Expanded verification log (current continuation)

Routine outputs: `/tmp/natively-text-button-production-20261011/`.
`dart-api-wire.log` (18), `projection-expanded.log` (23) plus
`lazy-removal.log` (one additional distinct case), `shared-regressions.log` (245),
`android-measurement-final.log` (19), `ios-padding.log` plus the initial focused
fitting selection (10 distinct methods), `architecture.log` (12 packages).
Successful simulator-debug and Android-debug builds are build evidence only.
At this historical checkpoint neither expanded public flow was a complete pass;
the attempts and first established failure are recorded below. The approved
repair and subsequent complete passes follow them.

The shared public entry point is
[lib/text_button_demo.dart](../../examples/counter/lib/text_button_demo.dart).
Its ordinary styled TextButton has no forced size wrapper. Five additional real
native controls exercise Row, Column, Center, finite constraints and valid scroll
content; a separate sized control protects incoming parent constraints. Native
observers independently construct configured reference controls. Input uses real
measured native viewports and actual platform touch, not direct callbacks.

The earlier failed Android flow reached styling, input, held-style/disable,
native focus and page restoration, then failed retained-control removal. A
bounded cleanup wait and deterministic lazy-removal check investigate that
failure without removing its assertions. A subsequent startup attempt crashed
before test-entry evidence; it is not a button acceptance pass/failure. iOS input
reached held updates; its first driver failed reading an offscreen AX status
label. The corrected driver reveals that measured label before AX querying and
checks the whole target against the current scroll viewport. Initial button AX
is checked by the actual XCUI snapshot; later phases inspect the retained native
role. These historical attempts remain separate from final acceptance.

The subsequent iOS identity failure occurred when the lazy ListView legitimately
recycled the offscreen action row. The comparison fixture now retains its controls
in one Column scroll item, preserving genuine native scrolling and every identity
assertion while isolating compatible updates from lazy lifetime. The deterministic
lazy-removal case still protects actual unmount cleanup. This is a public Dart
fixture correction, not a production lifecycle workaround. Android's next flow
also uses actual mouse hover and keyboard activation through platform input;
controller writes are not substituted for those events.

### Shared publication blocker established by the expanded flow

The final iOS attempt at that checkpoint uses the retained one-item Column
fixture and verifies the measured UIKit control rectangle, viewport containment
and native hit-test target
before tapping each control. It reaches all preceding styling, input, real held
update, disable-during-contact and actual cover/return assertions. After the
genuine **Remove styled** tap, materialisation throws:

`Bad state: Publication boundary geometry or properties changed before OPEN.`

The first exception is at 2026-10-11 23:28:20 +0100 in
`ios-styled-host-7.log`. The driver reports **one test, five failures, 160.958 s**;
the mounted observer reports **one test, one failure, 210.035 s**, having seen
15 of 17 required phase names. The missing removal/completion checks remain
requirements, not omitted assertions. This is a framework transaction failure,
not an offscreen-input error or an accepted native visual deviation.

The existing owner is
[NativeControlRootElement](../../packages/natively_widgets/lib/src/native_control.dart):
`prepareIncompatibleChildReplacement` admits ordinary removals when a runtime
navigation session is present; `_resolvePublicationBoundary` requires unchanged
boundary geometry/properties before OPEN. Removing the action shrinks its
retained Column parent and moves retained siblings. A disposable deterministic
check in `coupled-removal-reproduction.log` reproduces this with ordinary UIView
leaves: parent height 100 → 50, retained sibling id unchanged. Without the
session, the canonical ordinary diff succeeds; with session 33, the same
publication guard rejects it. The earlier lazy-removal test did not exercise this
runtime publication path and is not evidence that this native removal passes.

[ADR-0026](../adr/0026-coherent-native-replacement-publication.md) and
[ADR-0027](../adr/0027-native-staging-and-publication-abi.md) require coupled
geometry to join the coherent handoff. Existing no-slot publication tests cover
unchanged boundary/sibling geometry and deliberately reject an external sibling
move. Skipping this guard, freezing the demo's height, or silently narrowing all
ordinary-removal admission would bypass the accepted contract. No such change
was made at that checkpoint. The affected integration stopped for a bounded
owner decision about repairing the existing publication owner's coupled-removal
scope; no second
scheduler, native tree, layout path or ABI is proposed.

Android's earlier API 36 attempt reports **one test, one failure, 44.322 s** at
retained-control removal after successful preceding native styling/input checks.
It did not record the matching Dart exception, so an identical native cause is
not claimed. Its later attempt crashed before test entry under recorded system
startup pressure. At that checkpoint, pointer/key checks were unverified and no
further Android flow was run. The focused appearance continuation above now
proves the pre-removal pointer/key checks; complete Android removal/publication
acceptance remained open until the approved repair below.

The matching independent UIKit `.plain()` reference checks foreground, native
highlight feedback, disabled styling, metrics and style changes while held
before the removal failure. This is explicitly a reconstructed configuration,
not identification of the source/binary in the owner's original recording.
UIKit touch evidence does not establish hardware-key or pointer support.

**Historical stopping condition:** keep expanded native completion open until the coupled
removal commits coherently, cleanup/remaining phases pass, and the complete
current Android flow passes. Owner approval is needed to take on that bounded
shared publication correction; H1–H3 approvals are not being requested again.
H4's separate resource/v5, composed-host and public-semantic proposal also remains
unapproved. The accepted first-slice and prior Phase 15 evidence are preserved.

### Shared removal/publication correction verified — 2026-10-12

The owner's **Repair Coupled-Removal Publication and Finish Native Acceptance**
instruction authorises this bounded correction. Narrow clarifications in
[ADR-0026](../adr/0026-coherent-native-replacement-publication.md#owner-approved-coupled-removal-clarification-2026-10-12)
and [ADR-0027](../adr/0027-native-staging-and-publication-abi.md) were recorded
before the corresponding production changes. The ordinary-view reproduction is
now a maintained regression, not solely a disposable diagnostic.

Existing abstractions inspected: `NativeControlRootElement` admission, physical
materialisation and scoped projection; bootstrap's pending PUBLISHED proof;
the canonical differ and both hosts' Phase A validation, publication holds,
scroll child-owner mapping and cleanup. Reason a new abstraction is necessary:
none. The engine, dirty queue, layout owner, navigation owner, mutation ABI v5
and publication phases are unchanged.

The root now captures the committed retained frames and the boundary's four
layout-derived scroll fields (`contentWidth`, `contentHeight`,
`preparedScrollMin`, `preparedScrollMax`) separately from completed desired
layout. It freezes that geometry in ordinary published projection until the
existing PUBLISH handoff. Only current registered/materialised geometry within
the direct physical parent is admitted; changed retained structure, boundary
non-layout properties/events, geometry above the boundary, fabricated frames,
leased nodes and another presentation owner still fail. Virtual Column ancestry
uses the actual existing native parent; no wrapper is added.

The canonical PUBLISH diff includes removal and those retained fields. Bootstrap
stores its frozen proof only after successful submission; exact matching
PUBLISHED advances the scoped baseline. Failed submission and stale/duplicate
acknowledgements cannot advance it. The native validators retain candidate-only
STAGE and validate the final retained records before synchronous cutover.
Scroll publication now checks both the retained logical scroll host and its
existing physical `contentContainer`, as canonical insertion/removal already do.
Nonzero-candidate scroll staging/replacement is not newly admitted.

Android then exposed a distinct `PUBLICATION_PLATFORM_UNAVAILABLE` (-28) after
real hardware-key activation left the otherwise idle removed button focused.
The 43.677 s failed attempt is preserved separately from emulator startup
instability. The existing local OPEN input barrier now permits only a direct
no-slot ordinary Button with no active press to lose focus through Android's
public focusability/`clearFocus` operations. Focused editors, focused subtrees,
pressed focused buttons and replacement admission keep their rejection rules.
ADR-0027 records this narrow mapping before implementation; no focus state
machine, forced active cancellation or new terminal protocol is introduced.

Ownership analysis: Dart owns reconciliation, retained State/keys and measured
structural geometry. Natively owns the existing publication lease, projection,
validation and exact acknowledgement. UIKit/Android own view objects, physical
child attachment, input/focus and native terminal cleanup. The requirement is a
coherent native removal with its completed Dart layout. Existing owners were
sufficient; their scope/proof omitted retained geometry and the actual scroll
child owner, while Android's focus guard rejected a safe idle-button transition.

| Required proof | Final result |
|---|---|
| Ordinary-view and actual runtime publication | **208 distinct affected Dart cases PASS**: publication/open/sequence/retirement 29, bootstrap 82, materialisation/container 6, native model/diff/events 37, reconciliation/keyed/State 29 and layout/property/scroll 25. The ordinary parent independently shrinks 100 → 50 and sibling y=50 → 0 in sessionless and session-33 cases. Actual bootstrap/engine/queue integration verifies no early frame escape, failed-submit retry, exact/stale/duplicate proof, retained Element/State, removed callback rejection and continuing sibling input. |
| Android native publication | **10 affected host methods PASS**, 4.702 s, including retained parent/sibling frames, rejection of outside node 999, existing terminal/retirement cases, real scroll content owner, idle focused removal and rejection without altering a pressed button or focused editor. |
| UIKit native publication | **Four distinct affected host methods PASS**, including ordinary coupled frames, outside-scope rejection, existing terminal behaviour and scene-attached scroll content-owner removal. A local test-dispatcher retirement correction avoids releasing another test's shared dispatcher; it changes no production terminal lifecycle. |
| Complete Android public runtime | **One test, zero failures, 26.685 s**: `styledTextButtonPublicDemo` on API 36, `Natively_Phase15E_Pixel9Pro_API36_Control_20261011`, Google arm64 ps16k image revision 7, automatic ANGLE/Vulkan SwiftShader renderer. Test-entry is recorded. All styling/input/hover/hardware-key/cover-return/removal/finish assertions pass. |
| Complete iOS public runtime | **One paired flow, zero failures** on iPhone 17 Pro / iOS 26.0: mounted inspector `testStyledTextButtonPublicMountedInspection` **130.899 s**; genuine-input driver `testNativelyStyledTextButtonPublicFlow` **103.638 s**. All 17 required phases include actual Remove and Finish input. |

Both full flows independently check parent/content shrinkage and the remaining
Finish button's shift by the removed measured height, preserve compatible scroll,
parent, sibling and control objects/IDs, reject removed event/listener/controller
activation, and accept final continuing input. The automatically sized controls,
demo selectors/keys and navigation session remain unchanged.

Three iOS observer corrections distinguish observation failures from production:
freeze the old geometry only while the actual old object remains attached;
serialise driver-observation coordinates to millionth-point precision while raw
UIKit geometry/hit-test assertions remain intact; and keep the inspector's app
alive for the existing 10-second harness grace after complete so the driver can
reveal/read the final AX label. Failed observation/teardown attempts remain
failures; no assertion, readiness barrier or acceptance deadline was weakened.

Android's earlier unhealthy system-app/ADB control was restored with one normal
reboot, without wiping data or changing its image/renderer. Before Counter ran,
boot completion and Settings/ADB responsiveness were confirmed; host resources
were 67 GiB free disk and 48% free memory. The later -28 defect occurred after
genuine test entry on that responsive control. Historical API 37 ANR is separate.

Final relevant release builds pass: Android APK **21.7 MB**, Gradle **16.9 s**;
iOS unsigned device Runner.app **8.4 MB**, Xcode **36.5 s**. Builds do not substitute
for the native runtime passes. Affected Dart analysis, formatting, architecture,
hygiene, local documentation links/anchors, whitespace and preservation checks
pass. Unchanged pinned **Flutter 3.47.2 / Dart 3.13.2** oracle results are reused;
Flutter does not specify this private publication protocol. Native plain
appearance and natural metrics remain intentional platform mappings.

Final logs are `/tmp/natively-coupled-removal-verified-{android-flow,ios-inspector,ios-driver,android-release,ios-release}.log`;
affected suite/native/check outputs use the same `/tmp/natively-coupled-removal-`
prefix. No new repository evidence directory, checksum ledger or source snapshot
collection was created. Historical accepted evidence remains intact; HEAD,
index and the `.gitignore` hash are unchanged, and `example/navigation/` is not
traversed or changed. No staging, commit or push.

The final preservation check identified a concurrent public-demo edit at
10:22:10 +0100: removal of the trailing `SizedBox(height: 300)` after Finish styled
and cleanup of one whitespace-only line. Reconstructing the earlier source read
reproduces the recorded pre-edit hash and proves those are the only differences.
This repair did not edit or restore the demo. Its current source was used by both
final native flows and release builds; selectors, keys, automatically sized
controls and every acceptance assertion remain intact. The concurrent change is
preserved and reported separately from this repair.

**Stopping boundary:** shared removal/publication correction verified. Whole
TextButton production readiness is not claimed: H4 resource/v5/composed content
and hit/role/render choices remain unapproved; UIKit pointer/hardware-key coverage
remains unverified; AppBar remains BLOCKED; ADR-0036 remains Proposed/BLOCKED.
No further implementation or example refactor is begun.

### Historical independent release and final checks

The managed-runtime public entry point builds successfully for **iOS device
release without signing** (`ios-release.log`, Runner.app 8.4 MB) and **Android
release** (`android-release.log`, APK 21.6 MB). These are build outcomes, not
native acceptance or a claim of deployable signed iOS distribution. The iOS
application contains no RunnerTests/Control test bundle; the Android release
contains no acceptance-test classes. The revised Android input-test source
compiles successfully in 4 s without rerunning its blocked flow. The two affected
Dart counterpart test files analyse without issues and format with zero changes.
Final documentation verification checks nine authored documents and 178 local
links/anchors with zero failures; whitespace checks pass. HEAD is unchanged, the
index is empty and the excluded `.gitignore` hash is preserved. These results
are recorded alongside the routine logs.

### Corresponding Natively checks for the 23-case Flutter reference

The reference's 23 passes are not 23 Natively passes. The following grouping
accounts for every reference case, including the four enabled combinations and
five layout cases. Independent native fitting supplies natural metrics; Flutter
supplies the shared resolution/constraint expectations.

| Flutter reference cases | Corresponding Natively outcome / boundary |
|---|---|
| 1: constructors, icon-null and defaults | Public API tests pass for the admitted constructor and null-icon text branch. Clip/role options and non-null icons remain H4 proposals. |
| 2–5: four enabled combinations | Public OR-semantics and event-dispatch tests pass. Real native callback/hold combinations pass in both complete expanded runtime flows. |
| 6: cancellation, callback replacement and disable during contact | Deterministic dispatch/current-callback checks and actual platform cancellation/contact checks pass in both complete expanded runtime flows. |
| 7: state style values, merge/copy and clearing | Public state-resolution checks pass. Three additional counterpart cases pass in `oracle-counterparts-final.log`, including independently specified values for all eleven admitted styleFrom inputs. |
| 8: complete 29-input styleFrom mapping | Eleven inputs are implemented/tested. The other eighteen are classified in API fidelity as pending H4 approval or not admitted; this complete-surface reference case is not a Natively conformance pass. |
| 9: widget/component/default and resolved-null fallback | Projection/theme resolution passes, including a new const application-theme update/clearing counterpart. Native defaults intentionally retain platform typography/colour rather than Flutter Material defaults. |
| 10: resolved typography, foreground and explicit child precedence | Projection/style precedence and clearing cases pass. Native colour/metric checks remain separately required. |
| 11: explicit disabled foreground | Independent UIKit fitting/configuration, Android measurement and both expanded mounted disabled checks pass. |
| 12–16: five unsized layouts | Row, Column, Center, finite-parent and valid unbounded-scroll structural cases pass with injected independent measurements. Both complete public flows verify all five through actual native fitting. |
| 17: label, font and scale metrics | Projection/cache invalidation and independent native fitting pass. Unchanged first-slice evidence is retained; both expanded flows verify styled live font/scale metrics. |
| 18: fixed/min/max sizes followed by parent bounds | New exact counterpart passes: 120×44 fixed/min, 110×40 max yields 110×40, then a 70×20 parent yields 70×20, preserving native id. Expected sizes come from the pinned oracle fixture. |
| 19: once-only directional padding and alignment | Projection/typed-request tests and independent UIKit/Android padding fitting pass. Final frame allocation and nine content alignments retain the accepted Dart/native ownership split. |
| 20: visual versus padded interaction bounds | New hit-routing ownership is unapproved H4 work; no equivalent Natively pass is claimed. |
| 21: hover/focus and caller-owned controller replacement | Deterministic event/controller ownership checks pass. Android's expanded flow uses actual mouse/key input; UIKit touch evidence does not establish pointer or hardware-key coverage. Native focus eligibility remains authoritative. |
| 22: keyed wrapper State and const inherited consumers | Scoped projection/reconciliation tests pass, including const theme/media consumers and unrelated dependency isolation. |
| 23: non-null icon and clip/semantic flags | Dependent H4 contracts remain unapproved. The tested null-icon branch does not admit non-null icon resources, clipping or semantic-role suppression. |

The additional three counterparts are distinct from the earlier 18 public/wire
and 24 projection cases. Their affected analysis reports no issues and formatting
reports no changes. No completed platform programme was rerun for these additions.

### Executed expanded Flutter reference

Flutter API verified: rechecked default and icon constructors, ButtonStyleButton's
state/constraint/style resolution and TextButton.styleFrom against the earlier
complete inventory. The expanded
[fixture template](../../tool/flutter_button_oracle/text_button_complete_test.dart.template)
executes all four press/long-press combinations, exclusivity/cancellation/current
callback/disable cleanup; all **29 styleFrom inputs** mapped to all **25 ButtonStyle
fields**; widget/component/default and resolved-null fallback; foreground versus
style/child typography; clearing/merge; unsized Row/Column/Center/finite/unbounded
scroll; label/font/scale updates; style-versus-parent sizing, once-only RTL padding
and visual-versus-hit bounds; genuine Flutter mouse/focus/controller lifecycle;
keyed wrapper State/const inherited consumers; icon mounting and clip/semantic flags.
This is representative executed behaviour, not a claim that all rendering branches
or a Natively implementation have passed.

Flutter baseline: **3.47.2 / Dart 3.13.2**, executable
`/tmp/natively-phase15-flutter-oracle/bin/flutter`, revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`. The existing disposable project is
`/tmp/natively-text-button-public-oracle`; copy the new template into its `test/`
directory. Final command from that project:

```sh
/tmp/natively-phase15-flutter-oracle/bin/flutter test --reporter expanded test/text_button_complete_test.dart
```

Actual result: **23 distinct cases, zero failures**. No old minimal-oracle or
native acceptance programme was rerun. Fixture corrections were made against the
pin: `.icon` has no isSemanticButton argument; foreground-only styleFrom resolves
disabled colour to null; derived overlay alpha uses 8-bit rounding; theme clearing
must be observed after its transition settles. These were reference-fixture errors,
not Natively failures or modified expectations to match Natively. Routine version/
execution logs stay outside the repository at
`/tmp/natively-text-button-production-20261011/`.

Final fixture analysis reports **no issues**; formatting reports no changes. A
protected-listener query was exposed through the test controller subclass and
the affected hover/focus/controller case passed again (not a 24th distinct case).
Whitespace and all **109 local documentation links/anchors** across the five
authored files pass. The index remains empty and the protected `.gitignore` hash
matches the starting state. No platform programme was rerun for these checks.

Intentional deviations: the previously accepted native appearance/natural metrics
remain for the working subset. Any **new** style/hit-region/content deviation in H
is proposed only; missing ordinary interaction is not relabelled a visual deviation.

The located Control sources (`tool/ios_navigation_control/AppDelegate.swift` and
the existing local single-AppBar probe) use legacy `UIButton(type: .system)` with
setTitle, without UIButton.Configuration or a configurationUpdateHandler. Natively
uses `.plain()` configuration and a font-only title transformer. This proves the
located configurations differ; it does **not** identify which source/binary appears
in `Screen Recording 2026-10-11 at 20.46.47.mov`, or prove the reported discrepancy
fixed. The expanded iOS observer now constructs a matching independent `.plain()`
reference and checks intermediate foreground/highlight, disabled and held-update
behaviour. Those assertions precede the recorded removal failure; they do not
turn the incomplete whole flow into a pass or identify the original binary.

The earlier reference-only continuation changed only the template and records.
The separately approved H1–H3 continuation above changes production/test/demo/native
code and styled measurement v4; it leaves the historical first-slice evidence intact. Original evidence/accepted checksum artifacts are untouched; their
authored-source hashes describe the historical first-slice snapshot, not these
later documentation additions. ADR-0036 and AppBar remain separately blocked.

## Completed first-slice evidence (preserved)

**Status: COMPLETE for the owner-approved experimental direct-plain-Text slice.**
[ADR-0037](../adr/0037-button-content-projection-and-native-fitting.md) decisions
A–F were explicitly accepted on 2026-10-11, with separate implementation approval.
The same day's continuation authorised the narrow UIKit preferred-fit/outer-frame
amendment and foreground correction. G1–G7 now pass; approval and evidence are
recorded separately in the [ledger](stage_2_text_button_evidence/checks/test-and-gate-ledger.json).
This completes neither the button family nor AppBar, Stage 2 or Phase 15.

## Baseline and preservation

Branch `phase/15-theme-adaptive-design`; unchanged HEAD
`f4b632bbb8a37bf8331cd4c0690ff579116c078f`; index remains empty. The pre-existing
`.gitignore` change is untouched. Nothing under `example/navigation/`, including
ignored files, was modified, staged, restored or deleted. No Git checkpoint,
dependency upgrade or SDK-floor change occurred. ADR-0036 remains Proposed/BLOCKED;
AppBar remains separately BLOCKED.

The older `phase_15e_evidence/android/completion-attempt/emulator-clean-auto.log`
gained 13 shutdown/warning lines concurrently. Its original accepted bytes remain
an exact prefix; the append is preserved, excluded from this task's authored
manifest and reported in [preservation](stage_2_text_button_evidence/checks/preservation.json).
The emulator was unavailable at the post-acceptance metadata capture; that later
state is separated from the responsive control and completed passing API 36 flow.
No completed Phase 15A–15E acceptance programme was rerun.

## Existing owners and implemented mapping

Existing abstractions inspected:

| Existing owner | Bounded change |
|---|---|
| `IntrinsicMeasurementService`, `MeasurementCache`, intrinsic layout adapter | Typed configured-button request/context/result; text and button keys share the existing bounded LRU. Bounds and native resource identity participate; state/brightness/foreground do not affect this profile's verified metric key. Failed batches insert none of their misses; hits perform no fitting or context query. Dart constrains validated native information in both axes. |
| `FfiMeasurementService`, codec, transport/bindings, native measurement hosts | Approved NATM/NATR v3 context/fit operations and optional capability 3; strict framing, capacity, enum, bounds, UTF-8, context and result checks. Legacy text v1/v2 remains separately dispatched. Missing/wrong capability leaves ordinary Text/generic Button usable and explicitly rejects TextButton. |
| `Element`, `NativeControlElement`, `Text`, `NativeControlRootElement` | Immediate parent selects a private projected role holding the actual Text Widget. Normal keyed lifecycle/dependencies persist; no label ID, LayoutNode or frame is created. Opt-in child-first/completion/readiness hooks preserve default control ordering. Full and incremental materialisation reject unresolved configuration; validated comparison state survives failure and existing retry commits once. |
| `bootstrap` / `NativelySession`, existing native environment callbacks | Negotiate/seed context before first mount. Refresh before media equality; equal NATE with new context reaches active configured controls, equal media/context coalesces. Errors report through the existing zone and block stale publication until normal recovery. Retiring leases remain frozen. Reload refreshes with retained identity; restart resets/reseeds. No per-layout polling or second environment channel. |
| Existing iOS/Android Phase A validation, factories, property updates and cleanup | Validate the final merged sets/clears and prepare detached resource configuration before live application. Adopt prepared controls or update retained objects; exclude configured buttons from generic pooling. Native internal title/input/appearance remains authoritative. Cleanup clears handlers/events/references. Predictable Phase A failure leaves live state unchanged; arbitrary Phase B rollback is not promised. |
| Existing engine / dirty queue / model / differ | Reused unchanged. Rebuild → Layout → Materialise → Commit remains one canonical transaction; no additional scheduler, commit or layout owner. |

Reason a new abstraction is necessary: the private projected Text role represents
logical lifecycle without a physical label; the private intrinsic button node and
typed request represent whole-control fitting, which text shaping cannot provide.
Local native descriptors carry complete profile configuration for detached fitting
and Phase A preparation. All extend existing owners rather than adding services,
registries or queues. The sole new public widget is the explicitly approved TextButton.

Ownership analysis:

- Dart owns immutable configuration, Element/State/keys, inherited dependencies,
  structural constraints and the final outer rectangle.
- Natively owns validated projection, the shared cache/wire, context ingress and
  the existing transaction/materialisation boundaries.
- Native platform owns internal title arrangement, resources, view objects,
  gestures, native feedback, focus eligibility and accessibility.
- Platform requirement being satisfied: one real native button owns its title and
  interaction; detached fitting describes that same configuration.
- Why existing ownership was insufficient: generic Button has no intrinsic fit;
  ordinary Text creates a separate label; media equality previously omitted native
  measurement-resource changes. No ownership transfer is needed.

## UIKit G4 and G5 resolution

The original restrictive-query failures remain failed in the
[historical evidence](stage_2_text_button_evidence/README.md#historical-failures).
Active required self constraints proved the fixture, not UIButton's query semantics.
The bounded comparison also passed the actual requested target with required
priorities: configured UIButton still returned its natural preferred size.

At 14 points the independent `Continue` control returns
82.33333333333333 × 31; at 28 points, 134 × 47.666666666666664.
The approved amendment obtains synchronous detached native preferred information
without self constraints, validates it, and uses Dart's existing
`BoxConstraints.constrain` before the ordinary frame mutation. All four request
bounds remain in the unchanged v3 schema/key. Independent controls verify actual
natural, 180 × 60, 20 × 12 and 24 × 16 allocated bounds, title viewport/truncation,
accessibility label and hit bounds. Restrictive allocations can have zero-width
title viewports; they promise neither readability nor an adequate touch target.
There is no native clamp, guessed padding, title-frame assignment, wrapper,
transform, second pass or post-commit repair.

The foreground failure had two concrete causes: initial configuration did not
contain the enabled base override, and the fixture observed it before UIKit's
scheduled state update. Complete synchronous initial input now includes enabled
foreground. Retained changes use `setNeedsUpdateConfiguration` and UIKit's actual
`configurationUpdateHandler`; a font-only transformer preserves native attributes.
Independent controls distinguish configured base input from resolved title colour:
highlighted red keeps native alpha, disabled appearance drops the override, and
clearing restores native tint. No direct `updateConfiguration`/manual handler call,
polling, hard-coded disabled colour or replacement press feedback is used.

UIKit uses plain configured UIButton; Android uses the installed locally themed
`Theme.Material3.DayNight.NoActionBar` / borderless Material TextButton profile,
without retheming the Activity. Android detached MeasureSpec fitting and retained
public setters match independent controls, including native minima/insets, actual
density conversion, once-only scale, resource/state appearance and background
identity. API 24–27 keeps the accepted normal/bold numeric-weight fallback;
API 28+ supports numeric weights. Native contrast is retained; synthetic contrast
alone does not manufacture a palette. UIKit's plain controls in this fixture are
not focus-eligible; Android's attached Activity proves genuine focus. Neither is
an admitted public FocusNode API.

## Gate results and distinct counts

| Gate | Result | Exact proof layer |
|---|---|---|
| G1 projected lifecycle | PASS | 12 widget adapter cases include actual Text identity/key replacement, State, const dependencies, teardown, unsupported mount/update and corrected retry; unchanged standalone Text/generic controls are covered by nine affected regressions. |
| G2 ordering/failure/one commit | PASS | Same adapter cases run the actual engine/dirty queue with independently recorded service values and physical snapshots: one button/no label; metric versus property work; no failed fit/publication commit; corrected retry exactly once. Engine/queue production code is unchanged. |
| G3 wire/capability/cache | PASS | Six new golden/validation cases, five shared-cache cases, one new FFI mapping case; six legacy wire, three legacy service and 22 legacy cache/intrinsic cases. Independent bytes and failed-batch atomicity are preserved. Both native hosts/builds exercise v3 while retaining text dispatch. |
| G4 native fit/preparation | PASS | Eight new UIKit fitting/wire/appearance methods plus iOS host admission; six new Android measurement methods plus Android host admission. Independent control configurations, restrictive actual allocation, point/pixel scaling, validation/purity, final set/clear preparation and no-live-change failures; public flows independently compare actual outer geometry. |
| G5 retained appearance/invariance | PASS | Same focused native selections plus shared runtime flows: enabled/disabled/highlighted/native focus eligibility, local light/dark/native contrast, explicit foreground/clear, native resources/insets/minima, accessibility and retained identity. Synthetic contrast fallback and UIKit focus eligibility remain explicit. |
| G6 context/recovery/lifecycle | PASS | Four focused bootstrap cases and one host context-ingress method per platform exercise actual native delivery, same-packet changes/coalescing, failure/report/no stale commit, equal-media recovery, retiring roots, reload and restart; legacy capability control retained. |
| G7 public/native admission | PASS | Two public Dart cases (11 compile fixtures), one pinned Flutter oracle, one shared public flow per platform. iOS pairs one hosted observer with one XCUI driver; Android is one instrumentation method, not a native-only substitute. |

Distinct passing totals: **70 Dart cases** (30 new + 40 affected legacy),
**18 iOS native unit methods** (10 new + eight legacy), **20 Android native unit
methods** (eight new + 12 legacy), **one Flutter oracle**, and **one public flow
per platform**. The iOS public flow has two cooperating test methods; Android
passes one test, zero failures, **12.694 seconds** on API 36. Repeated corrections
and the three shared service regressions are counted once, not added together.
These are affected selections, not a whole-repository or all-version test claim.

The public demo is [text_button_demo.dart](../../examples/counter/lib/text_button_demo.dart),
launched as the actual runtime entry point with current `natively run --target` /
accepted build tooling. Both flows use measured uncovered native touch input.
They cover all 16 shared phases, old callback once/current callback twice,
disable/re-enable, title/font/red/clear, local scale 1.5 and Theme brightness,
native page coverage/return/removal and cleanup. Native button ID 7 and compatible
parent/sibling objects remain stable. iOS retains 16 native observations and 15
input screenshots; Android retains 12 native observations with all phase/input
assertions. Local scale is genuine public MediaQuery configuration, not a claim
that device accessibility settings were changed. Larger-system scale mapping is
reused from accepted Phase 15A; no OS setting changed for this task.

## Public API closure and limitations

Flutter API verified: complete pinned TextButton default/icon constructors,
inherited public properties/helpers and all 29 `styleFrom` arguments, with the
prior complete family/Text inventories retained. See the
[completion audit](../API_FIDELITY.md#experimental-textbutton-completion--2026-10-11).
Flutter baseline: Flutter **3.47.2 / Dart 3.13.2**, revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`.

```dart
const TextButton({Key? key, required VoidCallback? onPressed, required Widget child});
// Inherited Widget? child is preserved.
// bool get enabled => onPressed != null;
```

Only direct concrete single-line plain Text is admitted, with existing size,
weight/style/family, explicit enabled foreground, direction/alignment and semantics.
CR/LF/other line separators, Text.rich/subclasses, wrappers, icons and arbitrary
subtrees fail before publication. The projected Text has Element/key/dependency
identity but no separate physical label identity. Native style/minima/truncation,
14-point/system defaults and enabled-only foreground are intentional deviations
from Flutter Material. No `enabled` parameter, style facade, external state
controller, long-press/hover/focus API or icon constructor is admitted.

Rich text, native icon/label, stateful terminal projection and arbitrary content
remain separate later admission boundaries. No competing native-specific button
family, CupertinoButton, generic Button retirement, AppBar or animation path was
introduced. Mutation v5, root NATE v3/192 bytes and route v2/176 bytes remain;
measurement NATM/NATR v3 is the explicit approved ABI extension.

## Final checks and stopping boundary

[Evidence index](stage_2_text_button_evidence/README.md), exact
[manifest](stage_2_text_button_evidence/changed_files.json) and
[checksums](stage_2_text_button_evidence/SHA256SUMS) retain passing and failing runs.
Pinned formatting checks 28 changed Dart files (zero changes); affected analysis
reports no issues; architecture checks all 12 packages and hygiene all six suites
with zero violations. Documentation paths/anchors, authored whitespace, Git
whitespace and preserved baseline hashes are checked separately.

No further architectural/public decision is required for this verified subset.
Any new content strategy, profile, focus/interaction API, ABI change or owner
requires its own approval and finite evidence. Stop after this experimental first
TextButton slice; no staging, commit, push or next variant is authorised.
