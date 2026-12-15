# ADR-0072: Adaptive native LinearProgressIndicator

**Status:** Adaptive mapping approved 3 December 2026. Public admission
follows pinned and two-host verification. See the
[constructor audit](../tasks/remaining_public_apis_2026-12-02/linear-progress-decision.md).

## Native presentation

Flutter's nullable `value` remains the mode selector. Finite values are
clamped to [0,1]. Numeric progress uses a native bar on UIKit and MDC.
Unknown progress uses the medium UIKit activity indicator centered in the
offered width on iOS and native MDC indeterminate linear progress on Android.
On iOS the switch from a bar to a spinner changes the appearance and fitted
height. Surrounding siblings respond to the current fitted height.

Dart owns the width offer, mode, numeric value, text direction and
accessible label. The native controls own appearance, animation and progress
accessibility. The iOS leaf retains one outer UIKit view and presents one
active stock native indicator inside it. Reuse the existing circular
indicator's attachment and visibility rules for the unknown mode.
The pinned MDC implementation switches drawables on its retained native
indicator with `setIndeterminate`. Set determinate mode before applying the
new value so accessibility can observe the requested number in the same
commit. Verify this behavior on the actual supported dependency.

Reuse the existing intrinsic measurement context/cache and progress
projection. A separate leaf is required for the native linear geometry and
iOS mode composition. Known progress has a newly published native
percentage on every value update. Unknown progress clears the percentage,
including when the same label stays mounted. The native accessibility
tree exposes only the active presentation, and the leaf surface remains
noninteractive. Retire drawable or spinner animation when hidden or unmounted.

## Additive wire allocation

The native and Dart version registries were checked through Slider v32.
Reserve **NATM/NATR v33**, kind u16 = 9, with independent optional
`natively_<platform>_linear_progress_abi_version()` returning 1. Use the
ordinary 16-byte header and 1–4096 records. Each 32-byte little-endian
record contains u32 length 32, u16 kind 9, u16 reserved zero, u64
metric-context serial, f64 positive finite offered width, u8 mode
(0 determinate, 1 unknown), and seven reserved zero bytes. No numeric
progress value or label enters the measurement cache key. Return the
offered width and fitted height using the existing 28-byte result structure.
Reject invalid input without writing any result. The first public slice
requires a finite width and enough height to host the active indicator.

Use type `NativeLinearProgress` with optional `linearProgressValue`
(absent/null unknown, binary64 [0,1] known), `semanticsLabel`,
`textDirection` and ordinary hidden state. No event is registered.
Leave appearance overrides and custom accessibility formatting for separately
verified native mappings. The capability query lets apps using an older
binary choose an existing native progress widget.

## Verification

Verify native stock thickness and accessible role, retained live changes
known → unknown → known, immediate numeric update, passive tap behavior,
visible animation and suspension on both hosts. Verify invalid records,
missing and unknown capability, cache identity by mode, RTL and no stale
numeric value. iOS uses the stock spinner geometry and the Android
control keeps its native linear geometry in both modes.
