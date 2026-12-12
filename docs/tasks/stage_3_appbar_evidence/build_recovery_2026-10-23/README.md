# Input-driven build recovery — 2026-10-23

## Contract and result

ADR-0035's owner-approved amendment withholds **all new native commits for the
engine** while a build failure remains unresolved. Healthy Dart State may advance;
its native projection waits until recovery. Existing native interactions are not
disabled. This intentionally differs from Flutter's ErrorWidget replacement.

On iPhone 18 Pro Max simulator `394B2939-328F-412D-9199-74C45E9164E6`, iOS 27.0,
a disposable entry point in the counter app installed a valid AppBar, then:

1. At 5 seconds, changed its action to unsupported `ios: IOSIconButtonStyle()`.
2. At 10 seconds, changed independent counter State from 0 to 1.
3. At 15 seconds, corrected the action configuration.

Each run reported exactly one UnsupportedError. No error repeated at the counter
input or correction. The second run's [withheld capture](withheld.png), taken
between counter input and correction, still shows Count 0. After correction the
[counter capture](recovered.png) shows Count 1. A subsequent source hot reload
changed its label while retaining State: [reloaded capture](reloaded.png).
See the [runtime excerpt](counter.excerpt.log) and [disposable fixture](fixture.dart.txt).
The recovered capture is from the first successful run; withheld/reloaded are
from the second run. The timers belong only to the probe, not production recovery.
Unit tests separately establish retained native IDs, no commit/no successful
frame acknowledgement while failed, queued-callback suppression, and recovery
via widget updates, State, measurement context, removal and reassembly.

## Validation

See [validation results](validation.txt). Native runtime evidence is iOS 27.0
only. No release executable or physical-device run was performed. The
input-driven policy is outside assertions and applies in debug and release.
No new interaction-specific scrolling/editing/navigation probe was run; existing
native interaction ownership is unchanged, and operations needing new Dart
publication remain withheld by the documented contract.

## Current-host regression discovered — subsequently fixed

The first fixture used a TextButton counter. It failed before the injected build
error with `NativelyHostException(-12)`. Captured properties showed
`buttonMappingVersion: 8`; `NativelyMeasurementHost.buttonConfiguration` accepts
only `[1, 2, 3, 4, 5, 6, 7]`. Replacing that probe-only TextButton with Text isolated
the requested recovery behavior. This was a regression in the current host, not an unrelated application issue.
The host advertised mapping 8 but rejected it in its property validator. The
[ABI regression fix and live rendering evidence](../button_mapping_v10_2026-10-23/README.md)
now cover the configured TextButton, IconButton and hosted AppBar action paths.
The original recovery probe alone did not establish that live button path.

## Restoration

The disposable example entry point was removed. The user's icon_button.dart,
Runner project, Generated.xcconfig and flutter_export_environment.sh match their
pre-probe SHA-256 backups byte for byte. A temporary FFI logging edit was restored
byte for byte. The probe's runtime session was stopped; an existing unrelated
user runtime session was untouched. XCTestDevices contains no cloned devices.
No staging, commit, push or phase completion.
