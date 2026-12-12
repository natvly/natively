# showTimePicker presentation and result decision

The owner approved a native comparison with `UIDatePicker` inside the
existing UIKit sheet and `MaterialTimePicker` as a stock Android dialog.
Production mapping was subsequently approved in [ADR-0075](../../adr/0075-native-time-picker.md). The existing route owns one typed
result, presentation settlement and native dismissal. The UIKit sheet differs
in appearance from Flutter's centered Material dialog.

## Native control and result ownership

- UIKit can embed a `UIDatePicker` in `.time` mode with stock wheels and
  native adjustable components. Represent the selected hour and minute with
  a fixed Gregorian calendar and neutral time zone inside the host. The
  user's display locale stays native. Using a neutral date and zone avoids
  silently skipping a requested wall-clock time on a DST transition day.
  Verify midnight, noon, late minutes, locale and settings before admission.
  [UIDatePicker](https://developer.apple.com/documentation/uikit/uidepicker).
- MDC `MaterialTimePicker` supplies its own `DialogFragment`, clock and
  text modes, and native hour/minute getters. The generated app's default
  host theme failed to inflate a stock picker button on Android API 24.
  Setting the explicit stock `Theme_Material3_DayNight_Dialog` through the
  picker builder passed in the same managed Activity. No change to the app's
  theme or Activity was needed.
  [MDC MaterialTimePicker](https://developer.android.com/reference/com/google/android/material/timepicker/MaterialTimePicker).
- The existing native sheet and `Navigator` own confirm, cancellation and
  callback settlement. The picker owns interim selection and native input.
  Natively needs to deliver the latest host hour and minute at Confirm. First
  verify ordering of native value-change delivery during actual wheel, dial,
  keyboard and accessibility adjustment. If a native edit can still be pending
  at Confirm, use a native confirmation action that reads the actual control
  value instead of relying on a stale Dart mirror. No live wheel replay.

## Android observation

The [API 24 instrumentation probe](time_picker_android_stock_probe.kt.txt)
fed `07` to the stock native minute input with `InputConnection.setComposingText`
and invoked the stock positive accessibility action in the same main-thread
turn. The native minute was already `7` while the composing text was `07`.
Confirm delivered `23:07`. Native signals arrived in this order.

| Action | Signals |
| --- | --- |
| Confirm | Positive selection, dismiss |
| Negative button | Negative, dismiss |
| System Back | Cancel, dismiss |
| Programmatic dismiss | Dismiss |

`NativelyPageNavigation` already owns overlay interaction, settlement and
release. Its current sheet adapter is specifically `NativelySheetFragment`.
MDC's picker is a separate stock dialog and can report two callbacks for one
user dismissal. A candidate integration can reuse the existing navigation
transaction and accept `onDismiss` as the sole terminal signal, with a typed
hour/minute recorded from the positive action for that presentation only.
App cancellation and Back leave the result null. Review actual host lifecycle
and disposal before wiring it into the production owner.

## UIKit observation

The iOS 26.4 [Dart sheet fixture](time_picker_ios_sheet_probe.dart.txt) and
[Swift attachment](time_picker_ios_sheet_probe.swift.txt) mounted a stock
`UIDatePicker` in the existing Natively native sheet. The
[XCTest driver](time_picker_ios_sheet_ui_test.swift.txt) exercised two
otherwise equivalent physical wheel edits. A test-only simultaneous pan
observer invoked the actual native Confirm button at the end of the first
wheel drag, while the wheel's selection was still pending. The second drag
settled before Confirm. The probe read the UIKit picker value and its last
native value-change observation at the same Confirm action. The FFI read
exists only in this disposable probe.

| UIKit Confirm point | Native getter | Last native event | Dart typed result |
| --- | --- | --- | --- |
| Initial value | 12:34 | 12:34 | 12:34 |
| Same turn as wheel pan ended | 12:34 | 12:34 | 12:34 |
| Wheel edit settled | 14:34 | 14:34 | 14:34 |

The user-visible wheel changed after the equivalent settled edit. Reading
`UIDatePicker.date` immediately did not expose the in-flight destination.
A direct native read at Confirm therefore gives the current committed UIKit
value. Waiting for the wheel's eventual value would need a separate,
publicly supported completion signal. The existing sheet delivered exactly
one Dart result for each Confirm, application Cancel and UIKit swipe
dismissal, including repeated presentation after settlement.

## Pinned Flutter surface

Flutter 3.47.2 / Dart 3.13.2 at
`d3b14c876900e553bc736ca19295fc09e3853e8e`, `material/time_picker.dart` and
`material/time.dart`.

| Pinned surface | Assessment |
| --- | --- |
| `context`, `initialTime`, `useRootNavigator`, `routeSettings` | Admitted. Existing Navigator selection and route metadata, with a typed `TimeOfDay?` result. |
| `cancelText`, `confirmText`, `helpText` | Deferred to picker strings and localization. UIKit uses its system Done/Cancel and MDC supplies its stock title and labels. |
| `barrierDismissible`, `barrierColor`, `barrierLabel` | Not admitted. UIKit and MDC supply their own presentation, native dismiss controls and barrier behavior. |
| `builder`, `anchorPoint`, `orientation` | Not admitted. Arbitrary picker children, Flutter display-feature anchoring and forced layout need separate ownership. |
| `initialEntryMode`, `onEntryModeChanged`, `errorInvalidText`, `hourLabelText`, `minuteLabelText`, `switchToInputEntryModeIcon`, `switchToTimerEntryModeIcon`, `emptyInitialInput` | Not admitted. UIKit wheels and the stock MDC dial and keyboard do not share Flutter's mode and styling contract. |
| `TimeOfDay.hour`, `minute`, constructor, `fromDateTime`, `now`, `replacing`, `hoursPerDay`, `hoursPerPeriod`, `minutesPerHour`, `period`, `hourOfPeriod`, `periodOffset`, `DayPeriod`, comparisons, equality, hash, `toString` | Admitted Dart value behavior. Out-of-range values are rejected at the picker entry before native work. |
| `TimeOfDay.format` | Deferred to a shared locale and hour-cycle contract for Dart text formatting. |
| `RestorableTimeOfDay` | Deferred to state restoration. |
| Public `TimePickerDialog` | Not admitted. The existing platform presentation owns this API's dialog. |
| `isTimePickerSupported` | Natively extension for hosts with and without the independent picker capability. |

## Proposal sent for review

Review a Confirm contract that returns the current committed native value
at activation. On UIKit the existing sheet keeps its native dismissal and
`Navigator.pop` continues to carry the typed result. Supply one private
native picker leaf and an explicit Confirm association so the current time
can be read at the native action. The leaf's fitting and result require a
scoped capability. Preserve the native wheel lifecycle without adding a
timer or guessing the wheel's final destination.

On Android extend the existing page-navigation overlay descriptor with one
immutable MDC picker configuration. Use the existing transaction, lifetime,
settlement and release machinery through a private stock dialog binding.
Capture hour/minute only on the positive listener and deliver the terminal
result once when the matching dialog dismisses. A programmatic route pop
already in flight uses that transaction. Stock negative and cancel listeners
have no independent completion authority. An additive typed result payload
must be scoped to the matching presentation and native settlement. This is
the necessary wire change for the stock Android dialog. The accepted wire
allocations and implementation boundary are recorded in ADR-0075.
