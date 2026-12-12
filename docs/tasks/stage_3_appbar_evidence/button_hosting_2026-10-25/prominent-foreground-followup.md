> Repository tooling update (2026-11-03): executable replacements are in `tool/evidence/`. See [tooling instructions](../../../../tool/evidence/README.md) and the complete old-to-new command inventory. Historical measurements remain unchanged. Capture recipes require explicit targets and fresh output paths.

# Prominent image-and-text foreground — 2026-10-26

## Confirmed cause and correction

Starting HEAD: `9a41329f109d0622723847ccfb87d5d07deb4d93`, branch
`phase/15-android-page-transition`, with existing uncommitted toolbar, evidence,
example and Xcode-project changes. This follow-up changes only the prominent
configured-content foreground resolution and its regression coverage.

`hostedButtonConfiguration` already resolved an unstyled prominent title to white.
Its image color remained nil. The existing template image therefore inherited
the navigation bar's adaptive tint independently of the title: black in light
appearance, white in dark. The rendered-image regression failed before correction.
This is separate image/title resolution, not a missing appearance notification.

For text-bearing prominent configured content only, a missing image color now
resolves to white through the existing `iconColor` path. The existing image factory
applies that color; no new rendering or state path is introduced. Explicit image
colors remain untouched. A title-only color stays title-only, shared foreground
continues to reach both fields through existing Dart projection, and clearing an
override restores the default contrast policy. Native disabled/pressed treatment
and explicit state colors use their existing handlers.

The correction implements the already accepted prominent contrast policy in
ADR-0038. It does not change the system-item selector, the reviewed implicit versus
explicit filled mapping, sizing, identity, standalone defaults, Android, ABI,
scrolling, or ownership. No public API was added.

## Regression and fresh validation

The existing mounted native hosting test was extended, rather than adding a
test selection or a second fixture mechanism. Its independent expected colors
are literal requested colors or the accepted white contrast, not values returned
by the resolver under test. It renders the real image view's ink, checks active
title colors and retained control identity, and exercises both slots, light →
dark → light, rest/held/disabled/re-enabled states, independent colors, shared
foreground, title-only color, clearing, and explicit disabled state colors.
Disabled title transformation remains UIKit-owned rather than asserting white
against UIKit's native disabled palette. Existing plain adaptive press checks run
again after clearing prominence.

| Fresh check | Result |
| --- | --- |
| Full native iOS suite, 26.4 | 158 tests, 1 skipped, 0 failures |
| Full native iOS suite, 27.0 | 158 tests, 1 skipped, 0 failures |
| Final focused mounted regression, 26.4 | 1 passed |
| Final focused mounted regression, 27.0 | 1 passed |
| Dart AppBar/button regression file | 143 passed |
| Root test/tool | 34 passed |
| dart analyze packages/natively_widgets | No issues |
| Real-input live-transition flow, 26.4 | 1 passed |
| Real-input live-transition flow, 27.0 | 1 passed |

The final focused runs include an additional explicit disabled-state image-color
assertion added after the full suites. The full suites were not repeated for that
assertion-only change. [Retained summaries and observations](prominent-foreground-validation.excerpt.log).

## Live transitions and visual evidence

The separate [Dart fixture](prominent-foreground-fixture.patch) mounts green
prominent Lead and Add controls, a neighboring system prominent plus, and a plain
image-and-text Edit action. The [XCUITest driver](prominent-foreground-driver.swift.txt)
launches once and keeps that route mounted through four phases: default colors,
independent orange symbol/cyan text, shared purple, and cleared overrides.
Each phase changes light → dark → light, checks the Dart appearance update,
holds/releases both prominent controls, taps Edit, disables/re-enables the two
controls, and checks their current callbacks. A callback replacement halfway
through produces counts 18/18/12, with exactly one current activation per gesture.
Every phase includes theme changes after earlier presses.

Generate the capture configuration with `dart run tool/evidence/recipes.dart foreground PARAMETERS.json CAPTURE.json`, then run `dart run tool/evidence/capture.dart CAPTURE.json`. The orchestrator changes simulator
appearance from driver markers and captures while actual 1.5-second presses are
in progress. Its screenshot delay is evidence tooling, not production timing.
Build the fixture with the pinned Flutter Zero runtime, install it on the chosen
simulator, temporarily insert the driver in ControlTests, then run the retained
orchestrator with explicit simulator/project/test/output JSON parameters. The driver uses
the existing acceptance bundle identifier. Tests use iOS 27.0 iPhone 18 Pro Max
and iOS 26.4 iPhone 17 Pro Max simulators; no physical device was used.

Agent-inspected close-ups:

- [iOS 27.0](prominent-foreground-ios27.jpg)
- [iOS 26.4](prominent-foreground-ios264.jpg)

Rows 1–4 show each color phase in light/dark/light order. Rows 5–6 show held
states and disabled controls. In default and cleared phases, the symbol and label
are white in both appearances, matching the neighboring system prominent icon.
The plain Edit action changes black/white together. Native glass press deformation
and feedback remain visible, including interaction with neighboring items.
There is no blue default accent on either prominent content element.

Explicit colors remain distinct and stable across transitions. The composed
screenshots are **not** proof of exact flat RGB equality between image and text:
the explicit titles appear darker than their symbols, especially in light mode.
The mounted native test verifies the requested active title color and rendered
image color independently. This task does not alter the existing title treatment or promise pixel-identical
image/text painting; the cause of that composited shade difference was not
independently isolated in this scoped correction.
Disabled native text also differs from the active white symbol. Owner visual
acceptance remains separate from these observations and assertions.

Actual accessibility item frames remained stable through all phases:

| Runtime | Leading | Add action | Native icon reference |
| --- | --- | --- | --- |
| 27.0 | 91.67 × 34.67 pt | 85 × 34.67 pt | 36 × 36 pt |
| 26.4 | 89 × 34.67 pt | 83 × 34.67 pt | 36 × 36 pt |

Both controls were hittable and their frames did not overlap. These item frames
are not a measurement of the full painted glass or every point of the hit region.
The first disposable 27.0 attempt put body test controls under the bar and failed
before color transitions. The fixture body was inset, then both complete flows
passed. That fixture failure is not counted as product acceptance.

## Scope, restoration and limitations

Production delta from the starting checkout: one nil-image-color default in
`NativelyMeasurementHost.hostedButtonConfiguration`, with its explanatory comment.
Native test delta: rendered-ink checks inside the existing shared-hosting test.
Documentation clarifies existing behavior and links this evidence.

Disposable ControlTests changes were restored byte-for-byte; the separate Dart
fixture was removed after retaining its patch. The owner example was not edited
by this task; a concurrent change from text-only TextButton to TextButton.icon
was preserved. The Xcode project matches its starting
bytes. Raw screenshots, full logs, build products and test
bundles remain local under `/tmp/natively-prominent-foreground/`; they are not
included in Git. No recordings or prior evidence were removed. No XCTestDevices
clones remain. No staging, commit or push occurred.

This is simulator debug visual/input evidence, not device performance evidence.
No fresh crowded-overflow, RTL or Android acceptance is claimed: their behavior
and paths were unchanged. No fully green repository or Phase 15 completion is
claimed. Owner visual acceptance remains open.

Existing abstractions inspected:
- Dart shared hosted projection and foreground precedence.
- Native hostedButtonConfiguration, iconConfiguration and state-color handler.
- Retained UIBarButtonItem/custom UIButton projection and event routing.
- Existing mounted hosting test, independent UIKit reference and Control driver.

Reason a new abstraction is necessary:
- None; the missing default belongs to the existing native configuration resolver.

Ownership analysis:
- Dart owns composition, explicit colors, configuration and semantic identity.
- Natively owns translating the accepted default and preserving explicit requests.
- UIKit owns toolbar placement, live appearance, native press/disabled treatment
  and overflow presentation.

Platform requirement being satisfied: template images can inherit tint separately
from configured titles; both unstyled content elements must use the accepted
prominent-surface contrast policy.

Why existing ownership is insufficient: ownership is sufficient; the existing
resolver applied the default to only one of its two content-color fields.

Flutter API verified: existing complete TextButton/IconButton/AppBar audit reused;
no public signature changed. Flutter baseline: pinned 3.47.2. Intentional deviations:
the already documented native iOS toolbar and IOSBarItemStyle behavior; no new
compatibility claim.


Presentation follow-up — 2026-10-26: sheet dimming exposed a separate
base-title-versus-resolved-image inconsistency. See the
[presentation correction and independent native comparisons](presentation-dimming-followup.md).
The earlier theme-switch results remain valid; they did not establish identical
presentation dimming or composited RGB parity.
