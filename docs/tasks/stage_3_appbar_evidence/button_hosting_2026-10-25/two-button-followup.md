# Two scoped toolbar-button corrections — 2026-10-25

Source: main checkout at `c437785` plus existing working changes and this scoped
follow-up. [Source hashes](two-button-source-manifest.txt) identify the exercised
implementation/fixture. Earlier shared-hosting evidence is reused; no capacity
allocator, ABI change, interaction state, inheritance refactor or scroll change.
Owner approval is recorded in ADR-0038 before the implementation.

## Changes and independent expectations

1. `IOSBarItemStyle.prominent(fill:)` on text-bearing buttons in either AppBar
   slot selects the existing configured-button `prominentGlass` factory. Explicit
   fill becomes its background; omitted fill retains UIKit's default unless an
   existing explicit background is provided. Existing explicit foreground/image
   precedence stays effective. The request isolates the custom item from shared
   backgrounds, using existing metadata. The iOS decoder now accepts that metadata
   on configured controls and removes it before ordinary button decoding. Compatible
   icon-only requests keep the system prominent item and its contrast restriction.
   Other system-only requests are not newly admitted to text buttons.
2. Android menu enabled state now uses the final validated event registrations:
   `enabled && onPressed registered`. It refreshes for callback-only batches. The
   configured control itself remains enabled for an admitted long press. IF_ROOM,
   placement, current event routing and leading/navigation are unchanged.

Dart's nine new cases failed before the change and passed afterwards. They cover
text and image/text in both slots on numeric OS 26 and 27, default/explicit fill,
foreground, plain/prominent updates, retained native identity, older OS rejection
and unchanged Android emission. Native iOS expectations use an independently
constructed `UIButton(configuration: .prominentGlass())`, not Natively fitting or
configuration helpers, and assert highlighted/released foreground, disabled state,
image placement, clearing and retained control identity. Existing shared composition
and seven-constructor tests remain in the full suites.

The Android regression failed before correction. It checks a visible long-press-only
control versus its disabled menu entry, primary registration/removal/replacement,
current callback once, disabled state and removal. It uses real mutation/event
registration order and independent callback counts.

## Executed checks

| Check | Result |
| --- | --- |
| natively_widgets | 990 passed |
| natively | 110 passed |
| natively_ffi | 110 passed |
| root test/tool (final run) | 34 passed |
| analysis of those three packages | no errors/warnings; six existing compatibility-alias deprecation infos |
| full iOS native suite, 27.0 | 158 tests, 1 skipped, 0 failures; 38.358 s |
| full iOS native suite, 26.4 | 158 tests, 1 skipped, 0 failures; 21.198 s |
| Android host unit suite | 235 tests, 0 failures/errors/skips |
| Fold real-input primary/long-press selection | 1 passed, 7.715 s |

Native suite outcomes: [27.0](two-button-native27.excerpt.log),
[26.4](two-button-native264.excerpt.log). Android input:
[excerpt](two-button-android.excerpt.log). Root tool tests ran after the retained
fixture/driver additions. This is scoped validation, not a fully green repository:
the previously reported six mutation-ABI golden mismatches and root integration
requiring a native library were not repaired or represented as passing here.

## iOS real input and visual inspection

`ControlTests.testNativelyProminentTextButtons` drives the retained
`app_bar_button_hosting_acceptance.dart` `/prominent` route on both installed
simulators. For text-only, then image/text: activate leading, hold/release the
trailing control, activate the neighboring green system item; check exact separate
counts after each control; capture native default, fill, explicit foreground,
plain and restored prominent states. Disable both configured controls, then enable
and repeat in RTL with reversed image order. No owner-example substitution or
physical-device operation is involved. Builds use the pinned Flutter Zero runtime.

- iOS 27.0 initial flow passed (83.4 s); the final strengthened per-control run
  passed in 103.787 s ([outcome excerpt](two-button-input27.excerpt.log)).
- iOS 26.4 initial execution failed: at text/foreground the end-of-phase counter was
  **3/4/3**, rather than **3/3/3** (one extra Add activation). This is retained in
  [the failed-run excerpt](two-button-input264-first-failure.excerpt.log). The
  observed Lead/Add/System frames did not overlap. There is no proven cause and
  no production event-routing compensation was added.
- The driver was strengthened to assert each individual callback count before the
  next action, rather than only a phase total. Two subsequent 26.4 runs passed
  (102.657 s and 103.412 s; [confirmation excerpt](two-button-input264.excerpt.log)). This
  supports the exercised mapping but does not erase the earlier unexplained run
  or prove universal exactly-once behavior.
- One earlier 26.4 invocation produced no executed tests and was excluded from
  pass counts. The retained failed run and successful repeats are actual tests.

**Visual correction:** the owner subsequently rejected the extra outer capsule in
these pre-correction captures. Their callback/configuration observations remain
valid, but they do not establish accepted single-background presentation. See the
[outer-background correction](outer-background-correction.md) for the replacement
visual evidence.

The earlier inspected screenshots show native prominent backgrounds in both slots, preserved
neighboring green system fill, explicit foreground on both label and symbol, and
correct RTL slot/image order. Plain/restored screenshots show background clearing
and restoration. These are representative simulator visual observations; owner
visual acceptance remains open. Held input exercises native press/release; native
unit tests assert configuration during highlighting. Retained screenshots are
settled captures, not pixel-level proof of every transient pressed-state frame.

- [27.0 explicit green fill](two-button-27-explicit-fill.png)
- [26.4 independent explicit purple foreground](two-button-264-explicit-foreground.png)
- [26.4 RTL image/text](two-button-264-rtl.png)

## Android real input

`AppBarButtonHostingAcceptanceTest.overflowRequiresPrimaryButVisibleLongPressRemainsEnabled`
runs only on Pixel_9_Pro_Fold with explicit emulator selection. A real hold activates
the visible long-press-only control. After crowding, its native overflow entry is
disabled; adding primary enables it, replacement invokes the new callback once,
removal disables it while the long-press control remains enabled. Explicit disable
and removal are also checked. An initial driver attempt held during route
transition and failed; waiting for the existing navigation-idle condition before
the hold corrected that driver setup. No production timing changes were made.

## Reproduction and artifact boundaries

- Build `lib/app_bar_button_hosting_acceptance.dart` with the pinned runtime;
  install on the named simulator/emulator. The owner's `icon_button.dart` is not
  the acceptance fixture.
- iOS: select only `ControlTests/testNativelyProminentTextButtons` in the Control
  project for each runtime. Native suites use scheme `NativelyIos` in native/ios.
- Android: select the focused instrumentation method above; host units use the
  existing Gradle testDebugUnitTest task with Java 17.
- Full logs/results and all captures are **local only**, under
  `/tmp/natively-two-button-fixes-20261025/`; they are not included in Git and may
  expire. Retained files contain only named outcome excerpts and three screenshots.
- No disposable production instrumentation was needed. Regression fixtures/drivers
  are retained. No XCTestDevices clone directory remains. No Git index changes,
  staging, commits or pushes were made.
- The owner example was not edited by this task. It changed independently during
  execution relative to the initial snapshot; those current edits were preserved,
  not restored over. Unrelated existing working changes are retained.

## Ownership and remaining limits

Existing abstractions inspected: shared button configuration/content projection,
hosted bar-item projection and native fitting, configured UIButton construction,
native event registry, Toolbar IF_ROOM menu representation. No new production
abstraction is necessary; this narrow fix adds no new state.

Dart owns composition, configuration, semantic identity and callback registration.
Natively translates/validates configuration and routes current events. UIKit and
Android own placement, press behavior, hit testing and native overflow. The menu
can represent primary activation only, so it must not promise a long-press-only
activation. Existing ownership is sufficient; this corrects projection rather
than adding synchronization machinery.

Flutter API verified: existing complete button/AppBar audit reused against pinned
Flutter 3.47.2 (`d3b14c876900e553bc736ca19295fc09e3853e8e`). No Flutter surface was
added. Intentional deviations remain the explicit Natively iOS style extension
and accepted native overflow presentation (no custom background/composed visuals
or secondary interactions in menu entries).

Still open: the unexplained first 26.4 extra activation, owner visual acceptance,
older iOS runtime execution, comprehensive narrow/large-text ink and accessibility
coverage, and already documented live open-menu update limitations. No broad
hosting acceptance or Phase 15 completion is claimed.
