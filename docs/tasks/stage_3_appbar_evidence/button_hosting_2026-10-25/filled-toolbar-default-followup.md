> Superseded for simple default hosting and geometry (2026-10-26): this run
> still used a configured UIButton for implicit filled prominence, unlike explicit
> prominence. Its appearance is not accepted evidence of equivalent native sizing.
> See [the hosting-consistency correction](filled-hosting-consistency.md).
> The earlier observations remain historical evidence.

# Contextual filled toolbar default — 2026-10-26

## Correction and ownership

Base HEAD: `9a41329f109d0622723847ccfb87d5d07deb4d93`, branch
`phase/15-android-page-transition`. This is a narrow follow-up within an already
modified checkout; the earlier filled-background result is **superseded, not
accepted**. The owner's example and Xcode project edits are preserved.

Default `IconButton.filled` in leading or actions now resolves through the existing
semantic bar-prominence path: plain/content-only configured UIButton inside a
prominent UIBarButtonItem. The toolbar supplies its surface instead of suppressing
that surface to retain a standalone capsule. The existing numeric iOS 26 gate
applies. Explicit IOSButtonStyle appearances and IOSBarItemStyle requests win;
clearing them restores this contextual default. Foreground and background choices
use the existing precedence, including explicit bar fill. Configured hosting is
retained rather than forcing system-icon hosting, preserving content, callbacks,
secondary interactions, identity and native menu representation.

Other defaults were reviewed: ordinary remains ordinary, tonal and outlined retain
their current configurations. They are not promoted. Standalone filled buttons
and Android Material output are unchanged. No public API or ABI change.

Existing abstractions inspected:
- `_TextButtonElement` shared hosted configuration and `_ButtonConfiguration`.
- `IconButton._requiresHostedControl` and constructor profile resolution.
- Native hosted configuration, prominent bar item, groups and menu event paths.

Reason a new abstraction is necessary: none. A private contextual style getter
feeds the existing configuration and property projection; no new native view,
background, sizing, rendering or state mechanism was added.

Ownership analysis:
- Dart owns requested composition, constraints, identity and style precedence.
- Natively owns contextual configuration translation and event/menu projection.
- UIKit owns toolbar placement, prominent surface, interaction and overflow.
- Platform requirement: a toolbar-native filled presentation, retaining explicit
  configured content and developer styling.
- Existing ownership was sufficient; the constructor default selected the wrong
  already-existing representation. No synchronization change was needed.

Flutter API verified: existing complete AppBar/button audit reused; no new public
surface. Flutter baseline: pinned 3.47.2. Intentional deviation: this contextual
iOS constructor mapping is native toolbar presentation, not Material rendering.

## Regression and validation

Dart expectations specify the transported semantics independently: default filled
sends bar prominence plus plain button appearance, while explicit plain/glass/
prominentGlass overrides do not acquire implicit bar prominence. Clearing restores
it. Tests cover both slots, colors, callback activation and retained node identity.
The earlier assertions failed before the correction (six failures).

Native expectations use the established independent plain UIButton + prominent
UIBarButtonItem reference from the toolbar-context work. The focused test exercises
both slots, requested appearance and profile transitions, retained item/control
identity, background ownership, configured colors, enabled state and menu updates.
It replaces the rejected expectation that default filled hides shared background.

| Fresh check | Actual result |
| --- | --- |
| natively_widgets | 1,001 passed |
| natively | 110 passed |
| root test/tool | 34 passed |
| Dart analysis (changed widgets package) | no issues |
| Focused native hosting regression, iOS 27.0 | 1 passed |
| Focused native hosting regression, iOS 26.4 | 1 passed |
| Real-input flow, iOS 27.0 light and dark | 1 passed per appearance |
| Real-input flow, iOS 26.4 light and dark | 1 passed per appearance |

The prior full native suites (158 tests, one existing skip, zero failures on each
runtime) are reused as historical evidence for unchanged native construction.
They were not rerun for this Dart mapping correction. No new Android native run
is claimed; Android output remains covered by the Dart projection matrix.

## Visual and real-input evidence

The disposable fixture displays identical filled controls in both slots, alongside
an ordinary system Add item, with a large title and a short scrolling body.
The driver visits default, explicit plain, cleared default, semantic green and
cleared bar requests in expanded and collapsed states. Each activation is a real
1.2-second press; counts advance exactly once per slot. Disabled/re-enabled state,
updated callback generation and RTL are also checked; final counts are 12/12/0.

![iOS 27.0: both slots, light/dark, rest and held](filled-toolbar-default-ios27.jpg)

![iOS 26.4: both slots, light/dark, rest and held](filled-toolbar-default-ios264.jpg)

Each default expanded/collapsed row shows rest, leading held, action held. Other
rows show explicit plain, clearing, semantic green, clearing bar style, disabled
and RTL. Rest images are XCTest screenshots. Held samples are selected from
simctl video using logged press-start wall timestamps plus 1.15 seconds, inspected
against the gesture sequence. Recording starts before launch; those times are
only image-selection aids, not latency or frame-pacing measurements.

Agent visual inspection compares these captures with the retained independent
native bar-prominence reference in [toolbar-context-followup.md](toolbar-context-followup.md).
The filled controls now share the reference's toolbar surface/presentation in both
slots; the default no longer displays a standalone glass capsule. Expanded and
collapsed, light/dark, and held states were inspected. Explicit plain removes
prominence; clearing restores it; green semantic fill remains effective. The
neighboring system action remains separate and uninvoked. These are focused agent
checks, **not owner visual acceptance** or a claim of pixel equality across OSes.

The existing native regression retains menu representations and current events.
No fresh crowded overflow-menu interaction, physical-device measurement, quick-tap
motion analysis or exhaustive style/content matrix is claimed. Secondary-event
routing is unchanged; this focused input flow exercises primary activation only.
Phase 15 and broader owner visual acceptance remain open.

## Reproduction, files and restoration

- [Disposable fixture patch](filled-toolbar-default-fixture.patch): apply to a copy
  of `examples/counter/lib/app_bar_button_hosting_acceptance.dart`, named
  `filled_toolbar_default_probe.dart`; do not modify the owner's example.
- [Disposable driver](filled-toolbar-default-driver.swift.txt): temporarily insert
  its method into ControlTests, build the fixture with the pinned Flutter Zero
  runtime, and select only `testNativelyFilledToolbarDefault`.
- [Compact validation excerpt](filled-toolbar-default-validation.excerpt.log).

Use `xcodebuild test -scheme NativelyIos` in `native/ios`, selecting
`NativelyIosTests/NavigationPageTests/testHostedButtonsUseSharedConfigurationRetainControlsAndRefreshMenus`.
For input use Control's scheme and only the driver method, with explicit simulator
destination and parallel testing disabled. Always verify that the selected test
actually executed. Initial iOS 26.4 invocations reported success but selected zero
tests; they are excluded. Fresh Control DerivedData restored discovery; all listed
input results executed one test each.

Raw logs, result bundles and videos are local `/tmp/natively-filled-toolbar-*`
artifacts, **not included in Git**. Only compact excerpts, source/patch and contact
sheets are retained here.

Task-owned production hunk: `text_button.dart` contextual hosted-style resolution,
its use in configuration/projection, and the existing expanded-style capability
gate. Task-owned tests: filled mapping/override assertions in
`icon_button_app_bar_test.dart` and revised focused sequences in
`NavigationPageTests.swift`. Documentation changes describe that mapping and mark
the prior result superseded. Earlier native effective-appearance/background code
and owner/unrelated edits remain separate working changes.

Disposable driver and fixture were restored/removed after validation; the Control
test file and owner Xcode project match their initial byte snapshots. The owner
example remains untouched by this correction. At final inspection it contained a
new `leading: IconButton.filled` edit relative to the initial snapshot; that edit
was preserved rather than overwritten with the snapshot. No staging, commit,
push, physical-device operation, scrolling change or inheritance refactor.
