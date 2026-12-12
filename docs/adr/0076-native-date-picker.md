# ADR-0076 · Native civil-date picker

Status is approved for scoped production in coordinating review on
3 December 2026. Public admission requires the pinned and native checks.
The [stock comparison](../tasks/remaining_public_apis_2026-12-02/date-picker-decision.md)
records the evidence and full Flutter parameter audit.

## Owners and existing abstractions

Reuse Navigator's typed route, UIKit sheet containment and the Android
picker overlay preparation, metrics, settlement and release from
[ADR-0075](0075-native-time-picker.md). Share the Android dialog attachment
between the two stock pickers. Each retains its own immutable descriptor
and native selection interpretation.

Dart owns normalized civil-day inputs, route metadata and a local typed
`DateTime` result. Natively associates the native content and validates
range and result ownership. UIKit and MDC own pending input, accessible
selection, date grid rendering and dismissal. The UIKit Done action reads
`UICalendarSelectionSingleDate.selectedDate`. Android captures the stock
positive selection and settles at the matching `onDismiss`.

`UICalendarView` requires iOS 16. The same app source still builds for iOS 15.
Its availability query is false there, and a direct request fails before
presentation. The inline `UIDatePicker` fallback for supplied initial dates
has no verified iOS 15 contract. Done is disabled until a day is selected
on both admitted hosts. Flutter's empty OK can close with null. Native Cancel
and programmatic dismissal retain a null result.

## Reserved wire shape

- Optional date picker capability export is `natively_<platform>_date_picker_abi_version`,
  with value 1 on admitted paired hosts and 0 when unavailable. Time picker
  compatibility stays on its existing independent capability.
- A civil day is a signed 32-bit Gregorian day offset from 1970-01-01.
  The public inputs normalize with local civil fields before encoding.
  The supported calendar starts at the Gregorian cutover, because the
  pinned MDC Gregorian calendar mixes Julian and Gregorian dates before it.
- iOS native `NativeDatePicker` consumes one immutable `datePickerDescriptor`
  JSON vector `[firstDay,lastDay,initialDayOrNull,openDay]`. The leaf fills its
  assigned sheet content. `datePickerConfirmed` carries one signed day in
  four little-endian bytes. `datePickerCancelled` is empty.
- Android configured prepare action 8 reserves exclusive option marker
  `0xc000` with iOS mask zero. The payload is signed first day, signed last
  day, signed initial day (INT32_MIN for absent) and signed opening day.
  Each is i32 little-endian. The overlay must be a single imperative push.
- Android navigation settlement event v6 preserves the v3 configured
  projection and appends presentation ID (u64 little-endian) followed by
  the selected day (i32 little-endian). The event requires the same
  committed native-removal proof as v5. The removed date descriptor must
  admit the reported day. Null dismissal keeps the existing event formats.

The base mutation and measurement versions stay unchanged. No custom grid,
selection synchronization or independent app completion path is introduced.
