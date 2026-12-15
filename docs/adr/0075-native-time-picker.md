# ADR-0075 · Native time picker

Status is approved for the scoped implementation in coordinating review on
3 December 2026. Public admission requires the independent checks below.

The [native comparison](../tasks/remaining_public_apis_2026-12-02/time-picker-decision.md)
establishes the control and dismissal behavior. This decision extends the
overlay path of [ADR-0023](0023-native-navigation-and-routing.md) and preserves
the existing UIKit sheet containment of
[ADR-0040](0040-sheet-navigation-containment-and-recovery.md).

## Ownership and existing abstractions inspected

- `Navigator`, `NativePageRoute`, `NavigationTransactions`, and the existing
  presentation identity, revision, acknowledgement and result ownership.
- `NativelyPageNavigation` and the native sheet adapters. Android's ordinary
  sheet binds a `NativelyRouteFragment` inside a `BottomSheetDialog`. Stock
  `MaterialTimePicker` supplies its own `DialogFragment` and content.
- The native leaf and event path. UIKit's existing sheet can host a single
  native leaf with the platform time control and native confirmation action.

Dart owns the initial time, Navigator scope, route settings and typed result.
Natively owns the association of a native presentation with that route and
the existing validation and release of its transaction. UIKit and MDC own
interim selection, controls, native dismissal and their own content fitting.
An iOS leaf fills its Dart-assigned sheet content slot and fits its stock
subviews locally. No intrinsic size is requested from Dart.

UIKit reads `UIDatePicker.date` when the native Done action activates. A wheel
still moving may return the previously committed selection. The selection is
delivered through the mounted leaf and `Navigator.pop<TimeOfDay>`. The sheet
retains its existing interactive swipe dismissal and returns null when
dismissed without a selection. The picker uses a neutral Gregorian date and
zone for wall-clock values and the user's native display locale.

Android's adapter stages one stock `MaterialTimePicker` in its own native
window and publishes its observed bounds through the existing preparation
handshake. The matching `begin` exposes the dialog. The empty Dart route root
remains a logical owner of the stock presentation. The positive listener
captures its current hour and minute. The matching `onDismiss` is the only
terminal observation. Negative and system cancellation have no result.
Programmatic pop settles its existing transaction. The adapter releases its
listeners with that presentation. A separate dialog queue or completion
channel is unnecessary.

## Reserved wire surface

- Independent optional `natively_<platform>_time_picker_abi_version` value 1.
  An absent capability makes the availability query false. An attempted
  presentation reports an unsupported host before emitting navigation work.
- iOS native `timePicker` leaf with immutable `timePickerInitialMinutes` and
  `timePickerConfirmed`/`timePickerCancelled` events. Confirmation carries a
  little-endian unsigned minute of day in two bytes. Cancellation is empty.
- Android configured-prepare action 8 preserves its envelope. The Android
  option mask reserves bit 15 for the picker as an exclusive option with two
  unsigned bytes, hour followed by minute. Its logical route kind is sheet.
- Navigation settled event version 5 preserves version 3's configured
  projection and appends presentation ID (u64 little-endian), hour (u8) and
  minute (u8). The payload is valid only for a committed native transaction
  removing the matching top time-picker occurrence. Ordinary null dismissal
  uses the existing settlement format. No base mutation or measurement
  version changes.

## Verification required for admission

Run the pinned Flutter value and public-entry conformance checks and verify
stock native Confirm after a settled or pending edit, cancel, programmatic
pop, repeated presentation, stale and duplicate dismissal, and old-host
negotiation independently. UIKit evidence includes an actual finger tap and
the deliberately test-only pan-end action. Keep native labels and hour-cycle
differences explicit in the public audit.
