# Native button hosting probes — 2026-10-25

## Decision and source

[ADR-0038 approved amendment](../../../adr/0038-adaptive-native-icons.md#approved-amendment--native-buttons-in-appbarleading-and-actions-2026-10-25)
authorizes two-mode hosting in leading and actions, subject to native fitting
and placement verification. These are disposable native facility probes, not
implemented Natively hosting or admission evidence. No production code changed.
The seven constructors are today's coverage set, not a capability whitelist.

Source: branch `phase/15-android-page-transition`, HEAD `c437785`. The working
ADR/index/task record contained the proposal and approval. The owner's
`examples/counter/lib/icon_button.dart` edit was preserved (SHA-1
`a345ac4e9e3f3dc548f158f2535f1a761f33de00`). No physical device was used.

## Method

Each runtime exercised seven construction cases: generic Button, TextButton,
TextButton.icon, IconButton standard, filled, filledTonal and outlined. Each
case puts an Edit control in leading and a Share control in actions alongside
an independent system Add item. Widths are 260 and 440 pt on iOS, 260 and 400 dp
on Android; both directions and text scales 1 and 2. There are 56 configurations,
112 controls per runtime. The scale changes the control's font and image
configuration, not the device's global accessibility settings.

On iOS a real UIWindow contains a UINavigationController and UIViewController.
The generic control is public UIButton.system; other controls use the existing
NativelyMeasurementHost.makeConfiguredButton, including iconTag 3 for image plus
title. Public SF Symbols supply images. Whole-button sizeThatFits is capped to
80 pt, with a 44 pt minimum width and 44 pt height. A same-sized wrapper is the
UIBarButtonItem.customView. The wrapper hides the shared background; UIKit owns
bar placement. After layout and a 0.1 s run-loop opportunity, assertions check
window attachment, positive width, height, intersection with the bar, an
accessibility target and label, three window hit tests (top/centre/bottom), and
non-overlapping leading/trailing controls. This is hit testing, not synthesized
real-touch or VoiceOver acceptance. The 80 pt cap is a probe parameter, **not an
approved production fitting rule** or proof that all label ink fits.

Android uses MainActivity's window, an AppCompat Toolbar under the existing
Material 3 DayNight theme, 16 dp content insets and a 56 dp bar. The generic
control is android.widget.Button; others use the existing configured-button
factory. The image is a public Android share drawable, not the bundled Material
font. MeasureSpec AT_MOST 80 dp and EXACTLY 48 dp height supply finite fitting;
explicit nonzero LayoutParams carry the result. Leading is a START custom
Toolbar child; trailing is a SHOW_AS_ACTION_ALWAYS MenuItem.actionView beside a
system Add. Assertions check full global visibility, minimum height,
non-overlap, clickability and accessibility labels. Three local DOWN/UP pairs
are accepted by each control; direct performClick produces exactly one immediate
callback. This does not establish whole-toolbar real-touch dispatch or disabled
interaction suppression; the disabled check covers the flag only.

## Results

| Runtime / target | Configurations | Allocation and hit result | XCTest / instrumentation |
|---|---:|---|---|
| iOS 27.0, iPhone 18 Pro Max simulator | 56 | 112/112 controls pass | 1 test, 0 failures, 8.593 s |
| iOS 26.4, iPhone 17 Pro Max simulator | 56 | 108/112 controls pass; 4 trailing controls detached | 1 test, 16 assertion failures, 7.710 s |
| Android Pixel_9_Pro_Fold, emulator-5554 | 56 | 112/112 controls pass the Android checks above | 1 test, 0 failures, 2.353 s |

The four failing iOS 26.4 cells are **TextButton.icon, width 260, both directions,
both scales, actions slot**. Their allocated frame is 80×44 but window is nil
and all three hit tests miss. Leading remains attached. Every 440 pt cell
passes. An allocated CGRect is therefore insufficient evidence of usability.

[Full per-control matrix](matrix.tsv), [iOS 26.4 excerpt](ios264.excerpt.log),
[iOS 27.0 excerpt](ios27.excerpt.log), [Android excerpt](android.excerpt.log).
The matrix's PASS means only the allocation/hit assertions described above.
Android's `3 local` hits must not be equated to iOS window hit testing.

### iOS 26.4 capacity controls

| Independent change | Observed result |
|---|---|
| Plain public UIKit text/image UIButton; no Natively constructor; empty page title; width 260/440, scale 2, both directions | Narrow trailing controls still detached; 1 test, 8 assertions fail, 0.746 s |
| Same public controls, sharesBackground false plus zero fixed-space separation | Same narrow failure; 1 test, 8 assertions fail, 0.771 s |
| Natively configured text/image controls, empty page title; width 260, scale 2, both directions | Same failure; 1 test, 8 assertions fail, 1.058 s |
| Flexible wrapper: intrinsic 80×44; required 44≤width≤80, height 44; child leading/trailing pinned, low horizontal compression resistance; both widths/scales/directions | Same four narrow trailing failures; 1 test, 16 assertions fail, 1.332 s |

In the last control, observed public systemLayoutSizeFitting calls used targets
(0,0) and (10000,10000), both fitting priorities 50, returning 80×44. No observed
call provided the remaining action-lane width. This rules out merely assuming
that this wrapper obtains a usable aggregate toolbar budget. It does not prove
that no other public UIKit fitting solution exists.

[Capacity-control excerpt](ios264-capacity.excerpt.log).

## Consequence and limits

Explicit finite fitting avoids the earlier Android zero-width outcome in this
matrix. It does not establish a general production rule for every style or
label. The iOS 26.4 failure also occurs without Natively construction and with
no title, so a Dart type-check expansion or a title-only adjustment is not a
solution. Group separation alone did not restore the missing control.

The approved model leaves aggregate available-lane capacity to native placement.
These probes have not established a public native mechanism that both supplies
that capacity and guarantees all fitted mixed controls remain usable. Stop at
the ADR's explicit probe gate. A proposed additional aggregate allocation / early
admission responsibility needs owner review and focused verification; do not
silently add an action layout engine, shrink fonts, clip labels, drop actions or
invent overflow. No unsupported platform-wide impossibility is claimed.

Not verified: complete supported style/content combinations, rich labels and
component wrappers, ink containment, real touch through both toolbars, VoiceOver/
TalkBack, navigation-leading transitions, state/focus lifetime, keyed retention,
disabled gestures, large-title/sheet integration, runtime capability negotiation,
or standalone regressions. No production native/Dart suites are claimed passed
for an implementation that does not exist. Supported-surface admission and
Phase 15 completion remain unchanged.

## Reproduction and artifacts

Disposable iOS test: HostedButtonProbeTests.testMixedSlots, selected with
`xcodebuild test -scheme NativelyIos -destination 'platform=iOS Simulator,id=<target>'
-only-testing:NativelyIosTests/HostedButtonProbeTests/testMixedSlots` in
`native/ios`. Both installed runtimes were used; no downloads.
Android: assembleDebug and assembleDebugAndroidTest with Java 17, install both
APKs using `adb -s emulator-5554`, then instrument the explicit class
`com.natively.android.HostedButtonProbeTest` in
`com.natively.counter.test/androidx.test.runner.AndroidJUnitRunner`.

Raw build logs and probe-source backups are local-only under
`/tmp/natively-button-hosting-20261025/`; they are not included in Git and may
expire. Retained excerpts omit build noise and object addresses. The Android
matrix uses only final successful PID 5115, avoiding earlier fixture attempts.
Earlier exploratory runs with incorrect image/gap configuration are excluded.
Disposable source files are removed after collection; production sources and
the owner example remain intact. Exact log names, not all logs, are allowed by
this folder's .gitignore. Final restoration and tool-check results:

- Both disposable test sources removed; no production source edits remain.
- Owner example SHA-1 unchanged from the probe baseline above.
- `examples/counter/android/.kotlin` removed; no XCTestDevices clones remain.
- `dart test test/tool`: **34 passed** after removal of the disposable tests.
- `git diff --check`: clean. Index remains empty.
- Final working changes: this evidence folder, ADR-0038, its index and the task
  record, plus the pre-existing owner example edit. No simulator was created.
  The two test simulators remain available; the unrelated booted iOS 27.1
  simulator was untouched.

## Focused fitting follow-up

See [focused results, reproduction source and real-input evidence](fitting-followup.md).
This supersedes the earlier vague aggregate-allocation suggestion with a concrete
**Proposed strict native-capacity admission policy**, not an approved allocator.
The 26.4 blocker remains reproducible; implementation stays paused. Wider real
input passes on both runtimes, and the unsuccessful narrow input attempt is
retained. Earlier probe limitations above describe that earlier run, not the
new real-touch checks.


## Focused overflow integration (latest)

[Result, concise traces and reproducible patch](overflow-integration.md): explicit
native group menu representation passes label, enabled-state and current-callback
checks on iOS 26.4 and 27.0. This supersedes the strict capacity-admission
recommendation above. Native overflow is the intended direction; full button
hosting remains unimplemented/unadmitted. No capacity machinery was added.

## Approved hosting implementation (current checkpoint)

[Implementation, validation and limits](implementation.md) supersedes the earlier
unimplemented/paused status above. All seven existing constructors are exercised
in both slots on iOS 26.4, iOS 27.0 and the Fold. Explicit UIKit group menu
representations keep current semantic metadata and callbacks; the native menu
does not preserve a custom control's visual layout or secondary interactions.
No aggregate capacity policy was implemented. Phase 15 remains open.

## Reopened mixed-button acceptance

[Focused correction, independent references and remaining gaps](reacceptance.md)
supersedes visual-acceptance implications of the preceding checkpoint. The mixed
prominent-item grouping regression is corrected on both iOS runtimes. The default
text/image presentation, shared iOS styling proposal and crowded Android overlap
remain open; passing primary callbacks do not close those appearance/hit-region
findings. ADR-0038 contains the public API proposal awaiting owner review.

## Subsequent approved correction

The [shared-style, press-state and crowded Android follow-up](shared-styling-followup.md)
records the owner approvals, implemented corrections, fresh tests and remaining
limits. Earlier failures/proposals above remain historical evidence.

## Prominent text controls and primary-only Android overflow

[Two scoped corrections, fresh validation and limitations](two-button-followup.md)
records the approved text/image prominent mapping in both slots and Android's
callback-aware overflow enabled state. The earlier unexplained iOS 26.4 input
failure remains recorded alongside passing repeats; owner visual acceptance and
Phase 15 remain open.

## Prominent configured-control outer background correction

[Cause, correction, captures and fresh results](outer-background-correction.md)
records the removed second capsule. Navigation-host tests pass on both runtimes;
the new iOS 26.4 full input attempt remains failed in its re-enable/RTL section.
Broader visual/input acceptance remains open.

## Native toolbar context correction

[Representation, press evidence and fresh results](toolbar-context-followup.md)
records the semantic prominent-item correction on iOS 26.4 and 27.0. Explicit
configured appearances remain effective; owner visual acceptance stays open.

## Status-bar return follow-up — 2026-10-26

[Layout-boundary cause, correction and bounded simulator acceptance](status-return-layout-boundary.md)
records the separate lazy-viewport invalidation fix, permanent regressions and
restoration inventory. It does not change the hosting decisions above or claim
release-performance/Phase 15 completion.

## Final packaging review — 2026-10-26

[Scope, isolated-tree validation and remaining limits](final-review-and-validation.md)
records the fresh Dart, native and boundary checks for the proposed hosting
commit. The separate scroll layout fix is already pushed; the owner example
remains excluded. Earlier checkpoints above retain their historical context.
