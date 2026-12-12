# showDatePicker native ownership review

The stock evidence informed [ADR-0076](../../adr/0076-native-date-picker.md).
The approved public contract and full verification are recorded separately.
[Managed runtime checks](date-picker-validation.md).

## Native comparison

- UIKit 26.4 `UICalendarView` with `UICalendarSelectionSingleDate` allowed
  an empty selection, an explicitly visible February 2024, a real finger
  selection of leap day, a March 1 initial selection and cancellation.
  The stock grid was presented in a UIKit sheet. `UIDatePicker` `.date`
  with `.inline` could confirm the preselected February 29, and it always
  owns a selected date. The controls use a Gregorian calendar and neutral
  UTC representation with native display locale. [UICalendarView](https://developer.apple.com/documentation/uikit/uicalendarview),
  [UICalendarSelectionSingleDate](https://developer.apple.com/documentation/uikit/uicalendarselectionsingledate),
  [UIDatePicker](https://developer.apple.com/documentation/uikit/uidepicker).
- MDC 1.14 `MaterialDatePicker` ran on the generated Android API 24 host
  with its stock default theme. With no initial selection, OK was disabled.
  A physical leap-day tap and native accessible Confirm produced the UTC
  selection. `setStart`/`setEnd` constrained the browsable months. The stock
  forward and backward validators combined with `CompositeDateValidator`
  enabled February 28 and March 1 and disabled February 27 and March 2.
  Process-local Los Angeles and Kiritimati time zones produced identical
  Feb 29 and Mar 1 UTC values. Positive and negative callbacks each preceded
  one native dismissal. [MaterialDatePicker.Builder](https://developer.android.com/reference/com/google/android/material/datepicker/MaterialDatePicker.Builder),
  [CalendarConstraints.Builder](https://developer.android.com/reference/com/google/android/material/datepicker/CalendarConstraints.Builder).
- The pinned Flutter 3.47.2/Dart 3.13.2 oracle, framework
  `d3b14c876900e553bc736ca19295fc09e3853e8e`, confirmed two independent facts.
  Calendar-only inputs ignore the time fields including `firstDate ==
  lastDate` after normalization. UTC input uses its own calendar components,
  and Confirm returns the chosen local `DateTime`. With no initial date,
  Flutter opens the current month without selecting a day. Flutter's OK
  is enabled and resolves to null in that state.

Sources for reproduction are the [UIKit setup](date_picker_ios_stock_probe.swift.txt),
[UIKit driver](date_picker_ios_stock_test.swift.txt), [MDC driver](date_picker_android_stock_probe.kt.txt)
and [Flutter oracle](date_picker_oracle_test.dart.txt). Fixture schema 1,
3 December 2026. The Android probe restores its original process time zone.

## Scope reviewed before implementation

Use `UICalendarView` in the existing UIKit sheet and `MaterialDatePicker`
as a stock dialog. Dart specifies first, last and optional initial civil
days. UIKit and MDC own pending selection, input, date validity and native
presentation. Natively associates Confirm with the route's typed result.
On Android, the matching stock dismissal settles the existing overlay.
Reuse the time picker's Android staging and settlement owner if a second
stock dialog warrants extracting its shared lifecycle. Keep calendar
configuration and date payload scoped to this picker. No IDs reserved.

The review resolved two compatibility decisions. First, native Done stays disabled
until the user has selected a day. Flutter allows OK to close with null.
Cancel still returns null. Second, `UICalendarView` requires iOS 16, but
the generated Runner can target iOS 15. The older inline `UIDatePicker`
would preserve a supplied date while losing the verified unselected
state. An iOS 15 runtime was unavailable for testing. The owner approved the
guarded iOS 16+ path and further assessment of the inline fallback for a
supplied date. A host capability query distinguishes an unavailable paired
host from ordinary cancellation.

Represent days through their normalized Gregorian components and return a
local `DateTime`. Avoid converting a supplied instant into a different
time zone to resolve its day. Verify a one-day range in both integrations
and calendar conversion limits before admitting production inputs.

## Pinned Flutter parameters

| Surface | Candidate status |
| --- | --- |
| `context`, `initialDate`, `firstDate`, `lastDate`, `useRootNavigator`, `routeSettings` | Admitted with inclusive normalized Gregorian civil days. The calendar can start unselected. |
| `currentDate`, `locale`, `textDirection` | Deferred to app-scoped calendar highlighting and localization with native evidence on both platforms. |
| `helpText`, `cancelText`, `confirmText` | Deferred until shared label expectations and native defaults are verified. |
| `selectableDayPredicate` | Deferred to a reviewed native validation representation. A contiguous inclusive range has a stock mapping. Arbitrary predicates still need a native day policy. |
| `calendarDelegate`, `initialDatePickerMode` | Custom delegate and forced month/year mode are outside the stock Gregorian date contract. |
| `initialEntryMode`, `onDatePickerModeChange`, `errorFormatText`, `errorInvalidText`, `fieldHintText`, `fieldLabelText`, `keyboardType`, `switchToInputEntryModeIcon`, `switchToCalendarEntryModeIcon` | Outside the shared stock contract. MDC may expose its stock keyboard mode. UIKit's calendar view has no matching input form. |
| `barrierDismissible`, `barrierColor`, `barrierLabel`, `builder`, `anchorPoint` | Outside the stock native presentation contract. |
| `isDatePickerSupported` | Natively extension. A missing capability prevents native presentation. |
