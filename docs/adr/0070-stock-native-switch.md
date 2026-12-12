# ADR-0070: Stock native Switch

**Status:** Scoped implementation approved on 3 December 2026. Public admission follows verification. See the [pinned API audit, oracle and device evidence](../tasks/remaining_public_apis_2026-12-02/switch-proposal.md).

## Scope and ownership

Use Class A for `Switch`. Admit `key`, required
`value`, required nullable `onChanged`, and `padding`. Add `semanticsLabel`
for the accessible name. The constructor selects stock `UISwitch` on iOS and
stock MDC `MaterialSwitch` on Android. Native fitting, gestures, animation,
role and actions follow that control. The actual OS chooses the platform
control. External padding is ordinary directional Dart layout. Flutter has a
separate `Switch.adaptive` constructor. Natively defers that entry point because
its default constructor already selects the native platform control.
`Switch.isSupported(context)` reports the negotiated host capability so an
application can choose a fallback.

The original proposal also includes `activeTrackColor`. Include it only
after verifying that explicitly setting and clearing it on the retained view
preserves native inactive and disabled tint behavior. UIKit provides
`onTintColor`. Android exposes a track tint list, but that API alone does
not show that we can substitute one state and preserve every other state
of the original selector on API 24+. Keep the field in the scoped control
theming follow-up if that mapping cannot be established. No other Flutter
parameter is promoted by this decision. The [constructor audit](../tasks/remaining_public_apis_2026-12-02/switch-proposal.md#pinned-flutter-api)
records the parameter-by-parameter disposition.

Existing abstractions inspected:

- NativeControlElement and its root own materialization, event lifetime, and
  canonical property diff publication.
- The text control uses `adoptNativeProperties` before delivering callbacks.
  Native observation snapshots are acknowledged only after successful commits.
- Circular progress uses independently negotiated, host-fitted native leaf
  measurement. It keeps intrinsic fitting apart from layout placement and
  mounted paint configuration.
- The existing measurement context, cache and padding widget already cover
  native fitting invalidation and outer space. A button, progress indicator,
  or checked menu action cannot replace the stock switch factory.

Reason a new abstraction is necessary:

- The existing properties and event callback ABI suffice for publication.
  A separately named native view and a single typed measurement request are
  needed because no existing view or measurement factory produces the stock
  UIKit and MDC switch and its native interaction geometry. Reuse the existing
  measurement service/cache and widget projection. Do not add a new event
  transport, mutation opcode, public controller, or generic toggle subsystem.

Ownership analysis:

- Dart owns the public requested value, callback, outer allocation and label.
- Natively owns native identity, validation and the observed-property diff
  baseline. On an eligible terminal event it records the reported Boolean
  through the existing root adoption path before invoking the latest callback.
- The native platform owns all touch, drag, accessibility, animation, and
  interim visual value. The existing represented-property diff means a rebuild
  of the same requested value during tracking makes no checked write.

A terminal value matching the next app configuration produces no property
write. Rejection restores the unchanged app value in the next accepted commit,
including when the application callback does not rebuild. Explicit
programmatic changes use the ordinary property batch and produce no callback.
If the app already supplied the terminal value during tracking, retain the
observation but do not report a redundant intent. UIKit can emit that value
when the finger lifts even after the requested Boolean has changed.
UIKit's programmatic value write has no target-action echo. The MDC listener
is suppressed only for the duration of an accepted programmatic checked write.
Neither platform rolls the value back inside the native user callback.

A mounted switch observes the terminal event for its own current node lifetime.
Native delivery requires the native control to be enabled. Dart independently
checks current visibility and eligibility before calling application code.
Pending observations use existing transaction retry semantics. Removing a node
removes its callback and pending observation. No new epoch or queue is needed.
The release checks include host cancellation and explicit app changes during
an actual drag because the stock tap/drag probe did not establish those cases.

## Additive wire decision

Use independent optional `natively_<platform>_switch_abi_version()` returning
1. A missing or unknown value blocks the new widget before native effects and
reports a rebuild instruction. Earlier hosts continue to handle existing
widgets. This is a host binary capability, distinct from the OS availability of
the stock controls.

Use current native mutation framing with type `NativeSwitch`. Ordinary Boolean
properties `checked` and `enabled` configure the native control. A nullable
string `semanticsLabel` names it. If tint qualifies, an optional unsigned ARGB
`switchActiveTrackColor` sets the admitted override and null clears it.
A neutral `switchChanged` event carries one owned byte, precisely 0 or 1.
Reject malformed properties and payloads. Preserve platform UI-thread and
callback buffer lifetime rules.

**NATM/NATR v31** is reserved for Switch. ListTile retains v30. Reuse the 16-byte little-endian
measurement header and ordinary result record. The fixed switch request is
16 bytes: length u32 = 16, kind u16 = 7, reserved u16 = 0, and the current
native metric-context serial u64. No strings, colors, labels or requested
Boolean enter the record. The native context lookup, resource theme and
factory must match the one used to mount. The response record is 28 bytes:
positive finite logical width and height as f64, baseline f64 = -1, status
i32 = 0. Reject bad counts, lengths, versions, nonzero reserved bits, stale
serials and insufficient output capacity using the existing errors, with no
partial result/cache update. No platform or FFI dependency enters the Dart
layout module.

Measurement creates a detached stock control and obtains its natural native
size, normalized to logical units. Dart applies valid parent constraints and
reports a finite child size. A restrictive parent that cannot host the stock
control is an explicit layout admission case: verify the actual control under
that offer and fail clearly if it cannot preserve usable control geometry.
Do not shrink by a transform. Matching wider/taller native frames, stock
control alignment, and restrictive bounds need the two-host verification
below. Compatible changes retain native identity.

## Release evidence

- Pinned Flutter and Natively tests establish rejected repeat proposals,
  accepted no-echo, programmatic updates, disabled behavior, edge-value input,
  callback replacement, identity, and observation retention after failed
  commits. Use the existing deterministic Dart test transport.
- Independent byte fixtures verify request/result validation and native event
  payloads. Run iOS and Android native integration checks for stock fitting,
  disabled properties, cancellation, detachment and suppression of programmatic
  listener echo.
- On existing approved devices, compare the production leaf with stock
  controls under matched theme/traits for tap, drag, cancellation, focus and
  accessibility action, selected value and disabled labels. Exercise a fitted,
  oversized, and restrictive parent and an unrelated rebuild during a drag.
  Verify checked/unchecked/disabled/tint clearing if the optional tint is
  admitted. Run an older available boundary runtime or record the gap.
- Complete the postimplementation API audit before adding the experimental
  entry to the support ledger. Prototype/device results do not close release
  checks on their own.

Native API references: [UISwitch](https://developer.apple.com/documentation/uikit/uiswitch)
and [MaterialSwitch](https://developer.android.com/reference/com/google/android/material/materialswitch/MaterialSwitch).
