# Picker and dialog ownership preflight

The pinned signatures live in Flutter 3.47.2
`material/date_picker.dart`, `material/time_picker.dart` and
`material/dialog.dart` at `d3b14c876900e553bc736ca19295fc09e3853e8e`.
The cases below still need individual parameter audits before admission.

## Date and time pickers

A picker needs one owner for its native presentation, pending choice,
cancel and result. Reuse the existing typed route and modal lifecycle
where it covers native selection and dismissal. A separate unrelated
pending-result queue would duplicate route lifecycle. The concrete Apple
and Android candidates remain `UIDatePicker`, `UICalendarView`,
`MaterialDatePicker` and `MaterialTimePicker`.

- For dates, test a Gregorian day rather than comparing raw midnight
  instants. Flutter normalizes dates before checking its first/last bounds.
  A native display and the returned date should agree across timezone
  changes, exact first/last days, leap days and cancellation.
- A contiguous min/max range can use native date constraints. Flutter's
  arbitrary `selectableDayPredicate` has a different ownership boundary.
  Inspect native per-day disablement and determine how to supply the input
  without calling arbitrary Dart code from a live native picker callback.
- `DatePickerEntryMode` and `TimePickerEntryMode` require real changes in
  entry UI. Separate a documented native mode difference from a mode
  a caller can actually select. Calendar delegates, application widgets
  in the picker builder, and custom mode-switch icons need separate
  decisions.
- For time, verify returning hour/minute independently of the backing
  date and whether the native inputs expose both 12-hour and 24-hour
  formats for the same locale. Probe accessibility, exact cancel versus
  confirm resolution, and a picker queued after a native route ends.

## AlertDialog and showDialog

The pinned `showDialog<T>` is an arbitrary-widget modal route with a
typed result. A stock `UIAlertController` can render a bounded alert
with title, message and native actions. Its ordinary public API does
not establish hosting an arbitrary Natively subtree. A native alert
factory for bounded content could serve a scoped `AlertDialog` proposal.
It would not by itself implement the public builder contract of
`showDialog<T>`.

Evaluate an existing native presentation route for arbitrary content.
The relevant proof includes content measurement, keyboard, focus and
accessibility, dimming, pointer interaction outside the presentation,
root versus nested navigator, and typed results. A dialog described as
centered and dismissible should retain those semantics on compact and
regular devices. Keep the current page, sheet and native search owners
within their verified contracts.
