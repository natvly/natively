# Prominent bar-item fill gate — 23 October 2026

Independent UIKit app, iPhone 18 Pro Max simulator
394B2939-328F-412D-9199-74C45E9164E6, **iOS 27.0 only**.
No Natively code is linked into this probe.

[Probe.swift](Probe.swift) is the complete app source. A disposable copy of
`tool/ios_navigation_control/Control.xcodeproj` compiled it with deployment target
26 and bundle ID `com.natively.prominentprobe`. The original control app was
untouched. Screens are actual `simctl io ... screenshot` captures after launch,
not layer-rendered or package-test-host snapshots.

- [Red tint](uikit-red.png): prominent plus has a red fill and white glyph.
- [Blue tint](uikit-blue.png): relaunch with `-blue`, changing only the prominent
  item's tint. Its fill becomes blue and the glyph stays white.
- The plain neighbor keeps its green glyph. No fixed-space separator exists;
  the prominent item has its own visible background despite sharesBackground=true.

This closes the required pre-implementation tint-to-fill capture gate. It does
not establish pixel colors across appearances, disabled states or older OSes:
UIKit owns those choices. Native regression tests compare the existing Natively
hosted-item geometry with independently configured UIKit items in LTR and RTL,
including explicit groups, prominence apply/clear and retained item identity.

## Implementation and ownership

Existing abstractions inspected: IOSBarItemStyle, AppBar's keyed partition
validation, hosted _TextButtonElement property projection, native bar-item
configuration/atomic validation, and retained UIBarButtonItem application.
No new abstraction is necessary. Dart owns configuration and validation;
Natively transports properties and retains identity; UIKit owns rendering,
group isolation, contrast and interaction. Existing ownership is sufficient.

Flutter API verified: existing full AppBar and IconButton inventories in
API_FIDELITY, pinned Flutter 3.47.2. Their classifications are unchanged.
Intentional deviation: `IOSBarItemStyle.prominent` is a Natively iOS extension;
Android ignores rendering settings but still validates explicit group intent.
No standalone background styling is admitted into hosted bar items.

## Verification

[Native test excerpt](native-tests.excerpt.txt): full NativelyIos suite on the
requested simulator, 141 tests, one skipped, zero failures. The extended
reference test covers prominent/plain apply and clearing, LTR/RTL geometry,
identity retention and atomic rejection of conflicting groups and invalid types.
Android host unit tests: 204 tests, zero failures/errors/skips.
Dart suites: natively_widgets 908 passing; natively 107 passing.
Dart analysis of natively_widgets and natively is clean.

The disposable probe app was uninstalled, its temporary project/build directory
removed, and no XCTestDevices clones remained. No original control-app file
was edited. No commit or Phase 15 completion was made.

Open limits: runtime evidence is iOS 27.0 only; older OS availability is covered
by numeric-context Dart tests, not an older-runtime capture. Android prominent
rendering remains intentionally not admitted. Broader Phase 15 gates remain open.
