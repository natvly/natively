# Native showDatePicker verification

Status is experimental in `package:natively/natively.dart`. The admitted
parameters are `context`, `initialDate`, `firstDate`, `lastDate`,
`useRootNavigator` and `routeSettings`. `isDatePickerSupported` is a Natively
capability query. Date inputs contribute their calendar fields. The bounds
are inclusive, including when first and last resolve to the same day. The
scope begins at the Gregorian cutover on 15 October 1582. Confirm returns a
local `DateTime`. Cancel, native dismissal and programmatic pop return null.

An absent initial date leaves the calendar unselected. Native Done becomes
enabled after a day is selected. Flutter 3.47.2 can close an unselected
picker through OK and return null. Native Cancel preserves the null result.
The stock calendar owns its labels and mode. See the [full Flutter audit](date-picker-decision.md#pinned-flutter-parameters)
and [approved contract](../../adr/0076-native-date-picker.md).

| Verification | Result |
| --- | --- |
| iPhone 17e simulator, iOS 26.4 | The managed public-entry app used a UIKit sheet. XCTest observed disabled Done without a selection, tapped leap day, confirmed a one-day UTC-input range as local Feb 29, confirmed a pre-epoch day, cancelled and programmatically popped the date route, then returned `12:34` from the time picker. |
| Android API 24, NativelyAvatarApi24 | The generated public-entry app used stock MDC. Native touch selected leap day and native accessibility action issued Confirm. The one-day range disabled the preceding day. Negative day serialization returned local 1969-12-31. Cancel, hardware Back and programmatic pop each returned null. Dismissing a previous dialog again left the current dialog intact. The reused time picker then returned `12:34`. |
| Android preparation | MDC's first pre-draw can schedule another native layout. The shared dialog binding publishes its measured viewport once the actual layout is ready. The managed runtime tests passed after this change, including the time-picker path through the same owner. |
| Older Android host | The generated `4cfe37590a3e` native snapshot had no date-picker capability symbol. The current Dart fixture reported false and an attempted call rejected before presentation. |
| iOS 15 build and fallback | The managed Runner retained deployment target 15.0 and compiled. `UICalendarView` is guarded and the capability is 0 before iOS 16. A stock inline `UIDatePicker` with a supplied initial date confirmed the selected day on iOS 26.4. The same setup typechecked against the iOS 15 simulator target. No iOS 15 runtime was available to verify an inline fallback, so it is outside the public contract. [UIKit inline date picker](https://developer.apple.com/documentation/uikit/uidatepickerstyle/inline). |

The actual Apple runtime exercised here was iOS 26.4. The SDK availability
guard starts at iOS 16. XCTest and Android accessibility APIs established
control visibility and activation. Spoken assistive tech and physical
devices were outside these checks.

## Reproduction

- [Public-entry fixture](date_picker_runtime_probe.dart.txt),
  [UIKit test](date_picker_ios_runtime_test.swift.txt) and
  [Android test](date_picker_android_runtime_test.kt.txt) passed on the
  existing managed devices.
- [Pinned Flutter oracle](date_picker_oracle_test.dart.txt), two passing
  tests. Flutter 3.47.2, Dart 3.13.2, framework
  `d3b14c876900e553bc736ca19295fc09e3853e8e`, fixture schema 1,
  3 December 2026. Ran with Los Angeles as the process time zone.
- 359 Dart tests passed across bootstrap, navigation wire, settlement,
  retirement and the time value type. Independent v6 bytes exercise a
  signed pre-epoch date, configured projection and invalid range rejection.
