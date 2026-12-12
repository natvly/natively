# Default filled-button background completion — 2026-10-26

**Superseded by owner correction:** the owner rejected the standalone capsule
retained by this mapping. The results below document that earlier implementation;
they are not accepted default toolbar appearance. See the
[contextual filled toolbar correction](filled-toolbar-default-followup.md).

## Scope and cause

Base: `9a41329f109d0622723847ccfb87d5d07deb4d93`, branch
`phase/15-android-page-transition`. The owner's existing example edit is excluded.

The existing configured-button background suppression recognized explicit
appearance 10/12 only. `IconButton.filled` sends profile 2 without an explicit
appearance; its native constructor nevertheless selects prominentGlass. The
button and toolbar could therefore both supply backgrounds.

`ButtonConfiguration.effectiveIOSAppearance` now resolves the existing constructor
defaults and explicit overrides once. Both native button construction and the
existing shared leading/actions projection consume that result. Configured
prominent-glass controls suppress the shared background and remain in singleton
groups. No additional leading path, state, public API, ABI or Android change.

Semantic `IOSBarItemStyle.prominent(fill:)` first resolves to content-only button
configuration, so its bar-owned background is retained. Plain/glass overrides
restore ordinary shared-background hosting; clearing restores the constructor
default. Item/control identity, events and menu projection use the existing paths.

## Independent regression and validation

The extended native hosting test expects background ownership from the requested
semantics, not the production resolver. It exercises filled defaults and explicit
plain/glass/prominentGlass/clearGlass/prominentClearGlass overrides, clearing,
return to an ordinary profile, semantic bar prominence, and clearing that request,
in both slots. It asserts item/control identity, enabled state, singleton groups
where appropriate and retained menu representations. Existing assertions in the
same test cover menu state/current events, disabled state and removal.

Before the production correction, the extended test failed 10 assertions. After:

| Check | Result |
| --- | --- |
| Full native iOS 27.0, iPhone 18 Pro Max | 158 tests, 1 existing pasteboard skip, 0 failures |
| Full native iOS 26.4, iPhone 17 Pro Max | 158 tests, same skip, 0 failures |
| Focused real-input iOS 27.0 | 1 test passed, 63.635 s |
| Focused real-input iOS 26.4 | 1 test passed, 64.439 s |
| Root tool tests | 34 passed |

Commands: `xcodebuild test -scheme NativelyIos` from `native/ios`, and
`xcodebuild test -project tool/ios_navigation_control/Control.xcodeproj -scheme
Control -only-testing:ControlTests/ControlTests/testNativelyFilledBackgroundCompletion`,
each with explicit simulator destination and `-parallel-testing-enabled NO`.

The disposable input fixture starts with filled leading/action buttons plus an
ordinary system Add action. Seven phases cover default filled, explicit plain,
cleared override, explicit shared, standalone, semantic prominent (green), and
cleared bar style. Each phase holds each configured control for 1.5 s and checks
one callback per activation. Disabled/re-enabled, updated callbacks and RTL also
pass. Final counts are 9/9/0; the neighboring Add action remains uninvoked.

## Visual verification

![iOS 27.0 resting and held states](filled-background-ios27.jpg)

![iOS 26.4 resting and held states](filled-background-ios264.jpg)

Rows follow the seven phases above; columns show rest, leading held and action
held. Rest comes from XCTest screenshots. Held samples come from `simctl
recordVideo` at approximately 1.5 s and 4.1 s after the corresponding screenshot
timestamp, checked against the driver's press sequence. Images are toolbar crops
resized uniformly for comparison; they are representative captures, not a
display-latency or frame-pacing measurement.

Observed on both runtimes: default filled has a single button-owned prominent
surface without an enclosing toolbar capsule; explicit plain restores shared
toolbar glass; clearing restores filled ownership. Semantic prominence retains
its green bar-owned fill. Leading/action hold samples show native feedback
without adding another enclosing surface. These observations do not constitute
owner visual acceptance or exhaustive animation-frame coverage.

## Reproduction and retained artifacts

- [Fixture patch](filled-background-fixture.patch): apply to a disposable copy of
  the existing `app_bar_button_hosting_acceptance.dart`, build that copy using the
  pinned Flutter Zero runtime, and install the resulting Runner on each simulator.
- [Disposable driver method](filled-background-driver.swift.txt): insert into
  `ControlTests`, run the focused selection, then restore the original file.
- [Compact validation excerpt](filled-background-validation.excerpt.log).

Local raw artifacts (not included in Git): `/tmp/natively-filled27.mov`,
`/tmp/natively-filled264.mov`, `/tmp/natively-filled-input27.xcresult`,
`/tmp/natively-filled-input264.xcresult`, and `/tmp/natively-filled-*.log`.
These temporary paths may expire. Full native result bundles are under Xcode's
local DerivedData; the compact excerpt retains their test summaries.

The fixture and driver were disposable. Driver restored byte for byte, created
fixture removed, owner example unchanged; no XCTestDevices clones remain. No
physical-device operations, staging, commits or pushes.

## Ownership, reuse and limits

Existing abstractions inspected: ButtonConfiguration/native configuration factory,
hosted bar-item projection, singleton/shared groups, menu representations and
event routing. No new abstraction is necessary: one computed configuration value
removes duplicated factory selection and supplies the existing suppression check.

Ownership: Dart owns configuration and semantic identity; Natively translates the
resolved native configuration and projects background ownership; UIKit owns native
surfaces, placement, interaction and overflow. Existing ownership is sufficient;
this fixes an omitted constructor default, not an ownership exception.

Flutter API verified: no public surface change; the existing ADR-0038 audit against
pinned Flutter 3.47.2 is reused. Intentional deviations remain unchanged.

Limitations: simulator debug builds only; no new physical-device, older-iOS,
dark-mode or crowded-overflow input measurement. Native menu regression coverage
was rerun, but no fresh overflow interaction is claimed. Android is untouched and
was not rerun. Phase 15 and owner visual acceptance stay open.
