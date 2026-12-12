# Approved subtitle/alignment slice — 27 October 2026

Implementation source: `0566e9c` plus the uncommitted subtitle/alignment changes,
branch `phase/15-android-page-transition`. This is not whole-AppBar or Phase 15
acceptance. The [six-area matrix](../../../reports/joint_appbar_capability_audit_2026-10-27.md#single-progress-matrix--all-six-agreed-areas)
tracks subtitle, alignment, wrapping, search, scroll-under and existing actions
separately. Search remains Proposed and unimplemented. No physical device used.

## Contract and implementation

[ADR-0042](../../../adr/0042-native-appbar-large-titles.md#accepted-amendment--shared-subtitles-and-native-title-placement-2026-10-27)
records owner approval, including replacing the legacy prompt proposal with an
iOS 16–25 content-and-style no-op. No prompt, custom titleView, concatenation,
OS-only exception or extra navigation geometry is installed. Numeric OS
availability is separate from host protocol support; the existing measurement
context exposes `supportsAppBarSubtitle` for caller adaptation.

The existing plain-Text projection carries optional subtitle text, independent
optional typography/color and direction. Omitted styles stay native-owned;
clearing removes old attributes. UIKit 26+ receives both compact and expanded
attributed subtitles; each partial font derives independently from the native
appearance. Android uses Toolbar/CollapsingToolbarLayout subtitle and nullable
compact/expanded start/center alignment. Clearing restores current themed factory
defaults. Android-only alignment emits nothing on iOS. Native automatic wrapping/
truncation remains native-owned; exact line counts and forced newlines are not a
new supported API.

The independently advertised Android AppBar intrinsic capability is 3. NATM/NATR
v15 is kind 3 only, with the precisely bounded extension documented in
[FFI_ABI](../../../FFI_ABI.md). Every nested button is the complete established v14
kind-1 record, selected by outer v15, never inferred from length. Any nested button
requires independent typography 1 and icon-metrics 1; no hosted buttons requires
neither. Legacy v12/v13/v14 framing remains unchanged. Mounted content capability 1
is independent of these and of OS availability. Subtitle presence, direction,
text and optional metric fields plus both alignments enter cache identity. No
scheduler, suspension, publication gate or button capability upgrade was added.

## Fresh automated checks

| Check | Actual result |
| --- | --- |
| natively_widgets, package cwd | 1,032 passed |
| natively_ffi, package cwd | 124 passed |
| natively_layout, package cwd | 302 passed |
| natively, package cwd | 111 passed |
| Focused measurement-service checks | 6 passed: cache, sync misses, deduplication, capability independence |
| Root tool suite | 34 passed |
| Independent focused golden-wire checks | 6 passed |
| Android host, final run | 261 tests / 13 suites, zero failures/errors/skips |
| Full iOS host, iOS 27.0 | 163 tests, one skip, zero failures |
| Full iOS host, iOS 26.4 | 163 tests, one skip, zero failures |
| Scoped analyzer | No errors/warnings; six existing deprecated-alias informational findings |

[Native iOS 27 excerpt](subtitle-ios27.excerpt.log),
[iOS 26.4 excerpt](subtitle-ios264.excerpt.log),
[Android excerpt](subtitle-android.excerpt.log),
[Dart/analyzer excerpt](subtitle-dart.excerpt.log).

Checks cover malformed extension and nested bounds, exact framing, capability
absence, stale/version-invalid results, atomic failures, independent native
fitting over widths/directions/scales/mixed controls, partial styles, clearing,
retained title/subtitle wrappers, action identity and cache direction. Native
UIFont expectations come from independent UINavigationBarAppearance values;
Android expected dimensions come from independently constructed MDC components.
The forced operating-system-major 25 test verifies the no-op branch leaves title,
actions, prompt/titleView and frame untouched. It is **not** execution on iOS 25.

Initial combined Dart invocation from repository root failed relative fixture
lookups; final full runs used each package's cwd and passed. Root-wide analysis
also traversed ignored generated SDK/project trees and owner/example work and
reported 13,544 findings; it is not a clean repository-wide result. Scoped analysis
is the reported check. Intermediate iOS attempts exposed a test-edit mistake in
an existing enabled-property expected error; the unrelated expectations were
restored before the final passing suites. Do not count intermediate runs as passes.

## Rendered/input checks

Pinned Flutter Zero runtime `0.1.0-c61ae743ad8c7cf5ebd3152dd62442708f9987c7-f98b486b54eb4fa6237be0c29842fd0ef5c76412`,
Counter simulator/debug, deployment unchanged. Fixture uses native OS brightness,
large title, subtitle, leading/action counters and ordinary list rows. The owner
example was not edited. [Dart fixture](JointSubtitleAcceptance.dart.txt),
[disposable Control patch](UIKitSubtitleRenderedProbe.patch).

| Runtime | Real-input flow | Same-mounted theme flow |
| --- | --- | --- |
| iPhone 18 Pro Max, iOS 27.0 | 1 passed, 39.352 s | 1 passed, 20.703 s |
| iPhone 17 Pro Max, iOS 26.4 | 1 passed, 35.866 s | 1 passed, 18.153 s |

Real-input flow independently launches plain UIKit reference and Natively, checks
subtitle in expanded and collapsed bars, swipes up/down, taps the current action,
then updates style, removes and restores subtitle, clears styling, changes to RTL,
taps leading and changes to standard title size. Natively counters verify one
activation per tested tap. Reference tests Save hittability/activation, not an
independent cumulative counter. Theme flow keeps the app mounted and switches
simulator light → dark → light via simctl, with a file handshake to the test;
action counter reaches three and subtitle removal/restoration still works.

![iOS 27 settled comparison and retained updates](subtitle-ios27.jpg)
![iOS 26.4 settled comparison and retained updates](subtitle-ios26.jpg)

Contact sheets show Natively/reference expanded and compact states, partial styled
subtitle and cleared attributes, RTL/removal, light/dark/light and standard scrolled
bar. Inspected both label renderings and the native surfaces. Different action/body
fixtures mean these are qualitative comparisons, not pixel-equality proof or an
animation-frame equivalence claim. Fresh larger-text iOS rendered coverage and
header accessibility announcements were not established by these flows.

Android uses the existing Pixel_9_Pro_Fold AVD, API 37, MDC 1.14.0 Expressive
DayNight, debug. It was started on **emulator-5556** because 5554 was occupied by a
different AVD; all probe operations explicitly selected 5556. No device was created.
[Retained native instrumentation source](JointSubtitleRenderedProbe.kt.txt).
One test passed in 27.7 s. Standard, static medium, static large, collapsing medium
and collapsing large each have Natively and independent MDC panes, with subtitle,
centered compact title/subtitle, start expanded title and Save action. Real pointer
DOWN/MOVE/UP scroll input and actual Save taps are injected. All ten tested taps
increment distinct cumulative callback counts exactly once. Return uses native
scrollTo/setExpanded, not a return gesture.

| Mode | Settled bar different pixels: edge / scrolled / returned |
| --- | --- |
| Standard fixed | 0 / 0 / 0 |
| Medium static | 0 / 0 / 0 |
| Large static | 0 / 0 / 0 |
| Medium collapsing | 0 / 0 / 0 |
| Large collapsing | 0 / 0 / 0 |

![Android five modes with subtitle](subtitle-android.jpg)

These are bar-bounded `View.draw(Canvas)` comparisons on the same runtime, after
settlement. Static bars remain expanded and have no linked-lift promise. Collapsing
bars retain native scrolling/lift. This is native mounted rendering/input, not a
fresh end-to-end Dart Android Scaffold run. Native unit fitting covers RTL/larger
text and theme clearing; this rendered fixture does not establish a new complete
Android dark/RTL/large-text matrix or physical display/hitch measurement.

## Reproduction and retained artifacts

Copy the Dart fixture to `examples/counter/lib/joint_subtitle_acceptance.dart`,
build/install it with pinned Flutter Zero for each simulator, apply the retained
Control patch and run `ControlTests/testJointSubtitleRenderedInput` using the
Control Xcode project with explicit simulator destination and parallel testing
 disabled. The retained-theme test creates `/tmp/joint-subtitle-theme-<major>-<stage>`;
for stages light/dark/light-restored, set simctl appearance then create the same
path suffixed `.done`, without relaunching. Start with light appearance.

For Android copy the retained Kotlin source into the existing androidTest package,
build the Counter app/test APK and run the named class via `adb -s <Fold serial>
shell am instrument -w -r -e class com.natively.android.JointSubtitleRenderedProbe
com.natively.counter.test/androidx.test.runner.AndroidJUnitRunner`. Match the
DayNight theme in both panes. The fixture intentionally uses native body scrolling,
not a second implementation of Natively scroll logic.

Only contact sheets, sources/patch and named compact excerpts are retained. Full
captures/build logs and xcresults under local `/tmp/joint-subtitle-*` and Xcode
DerivedData are **local, not Git artifacts**. No raw recordings or large logs are
included. Existing earlier audit evidence is retained unchanged.

## Ownership and abstraction report

Existing abstractions inspected: AppBar title projection/element, plain-label
properties, AndroidAppBarStyle, StaticAppBarMeasurementRequest/cache/service,
measurement codec/bindings, detached native AppBar factory and managed UIKit item.
These existing owners were extended. No new service, renderer, view type, queue,
state machine, lifecycle or navigation coordinator was introduced. The alignment
enum and optional request fields express only the approved native intent.

Ownership analysis: Dart owns composition, optional explicit requests, keys,
constraints and structural placement. Natively owns projection, capability checks,
wire validation/cache identity and configuration translation. UIKit/MDC own native
intrinsic metrics, wrapping, bar placement, surfaces and interaction. The platform
requirement is matching measured and displayed optional native content without
forcing fallback geometry or moving native interaction ownership. Existing
ownership is sufficient; only approved data/capability extensions were required.

Flutter API verified: full existing AppBar baseline parameter inventory reused and
rechecked. Flutter baseline: pinned 3.47.2. Intentional deviations: subtitle,
titleSize and platform styles are Natively extensions; no Flutter subtitle or
portable line-count fidelity is claimed. Existing leadingWidth rejection remains.

## Remaining acceptance and restoration

Actual iOS 16–25 runtime execution is unavailable; no such claim. Fresh generated
project integration, comprehensive subtitle accessibility announcements, full
large-text rendered acceptance remain open. The subsequent
[Android retained-theme follow-up](subtitle-theme-followup.md) completes the focused
Dart-to-Android end-to-end flow and corrects retained subtitle theme/style updates;
its fresh results are separate from the historical counts above. Existing actions/overflow evidence is reused; this slice is not exhaustive
crowded/open-menu/search coexistence acceptance. Search architecture stays Proposed.
Both Control files are restored byte-for-byte and disposable Dart/Kotlin fixtures
removed after retaining their sources. The owner example was not edited by this task; its final hash differs from the
initially recorded hash, so byte-for-byte preservation is not claimed from that
check. It is left untouched. The Xcode project hash matches the baseline. The separately started Fold emulator is stopped, no simulator device is
created/deleted, the index stays empty and XCTestDevices clones are absent.
Phase 15 and the overall joint AppBar task remain open.

### Subsequent iOS transition limitation and owner decision

The [subtitle navigation follow-up](subtitle-navigation-followup.md) reproduces
white/invisible transition title text on iOS 26.4, including in independent UIKit.
Matched 27.0 transition frames remain readable. No production correction is
validated. This supersedes any inference of complete transition acceptance from
the settled screenshots and passing input assertions above. The reduced native
reference also reproduces without subtitles; backdrop configuration affects it.

**Owner decision, 2026-10-27:** retain native defaults and accept the exact documented
26.4 limitation for this slice; do not add a hard-edge workaround. See the
[bounded remedy investigation and decision](subtitle-navigation-remedy-followup.md)
and [combined commit review](subtitle-alignment-commit-review.md). This permits a
scoped commit review with an explicit known limitation, not a fixed-defect or
unqualified transition-acceptance claim. Broader acceptance and Phase 15 stay open.
