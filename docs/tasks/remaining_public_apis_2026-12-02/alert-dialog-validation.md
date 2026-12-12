# Native AlertDialog verification

> Historical record. See the [current dialog contract and verification](dialog-extensions-validation.md) for changes to this scope.

`showDialog<T>(builder: ...)` selects a stock alert when the builder
returns `AlertDialog<T>` directly. The plain constructor uses
`UIAlertController(.alert)` on iOS and `MaterialAlertDialogBuilder`
on Android. An ordinary builder still provides retained content.
[ADR-0077](../../adr/0077-native-retained-dialog.md) records the route
selection and native ownership. The [pinned API audit](dialog-correction-review.md)
covers Flutter 3.47.2 and Dart 3.13.2 at
`d3b14c876900e553bc736ca19295fc09e3853e8e`.

Title, message and action labels accept plain `Text`. Each stock action
dismisses and returns its declared optional value. A Cancel button can
return a value distinct from a system cancellation. Android supports one
button per positive, negative and neutral slot. UIKit allows more than
three actions and rejects a second Cancel. UIKit offers a preferred
action and destructive style. On Android the destructive action retains
its result and renders in the selected native slot. Custom content and
actions that keep the dialog open use the retained path.

`barrierDismissible` controls Back and outside touch on Android.
UIKit ignores backdrop taps for stock alerts. `useSafeArea` leaves stock
geometry to the platform. Explicit `Navigator.pop` closes either path
and retains its typed result. `AlertDialog.isSupported` checks the paired
stock alert host. The retained path keeps its independent capability.

The [public dialog guide](../../../packages/natively/doc/native_dialogs.md)
and [runnable example](../../../packages/natively/example/native_alert_dialog.dart)
cover typed results, platform roles and alerts without buttons.

## Public runtime checks

| Runtime | Observed through the public Dart entry |
| --- | --- |
| iPhone 18 Pro Max, iOS 27.0 | Two tests per appearance verified centered stock alerts, named actions, disabled state, backdrop behavior, confirm, cancel, explicit pop and repeat. Pending requests with identical route settings had independent results. The retained editor accepted text and returned it. |
| iPhone 18 Pro Max, iOS 27.0, live appearance | The open stock alert changed from light to dark, with the visible surface mean changing from 0.788 to 0.235 in normalized sRGB. Confirm remained actionable and returned exactly once. A build with the optional stock symbol omitted rejected stock presentation and opened the retained dialog. |
| Pixel 9 Pro, Android API 36 | Three tests per appearance verified the native presentation, confirm, cancel, Back, outside touch, lock, explicit pop, repeat, pending isolation, the retained editor and the Expressive resource comparison. The first builder saw the presenting geometry at 426.7 × 952 logical pixels. The retained builder then saw the measured viewport at 357.3 logical pixels wide, and the editor returned its draft. |
| Pixel 9 Pro, Android API 36, live appearance | The first test revealed a stale light Material surface. The host now refreshes installed native colors using the same theme resources as an independent Material alert. The final default sample changed from 0.923 to 0.173. An explicit app overlay round trip kept the same alert instance, updated the stock colors, kept the retained editor and returned the correct results. |

UIKit's stock native controls retain accessibility labels and disabled
state in the inspected accessibility tree. Android exposes named native
targets and disabled state. Spoken assistive technology, hardware Return
on UIKit and older devices running the new stock API remain unverified.
The older paired-host check omitted the capability symbol from a freshly
built iOS fixture. Eleven retained sheet and floating-window Robolectric
regressions passed on API 24 and 34. All 3,019 Dart package tests passed.

## Material 3 Expressive on FreshLine

MDC **1.14.0** resolved the following on both the stock alert and the
retained custom-content alert in the disposable build of FreshLine with
its authored theme.

| Resource | Resolved value |
| --- | --- |
| `materialAlertDialogTheme` | `ThemeOverlay.Material3Expressive.MaterialAlertDialog` |
| `alertDialogStyle` | `MaterialAlertDialog.Material3Expressive` |
| Layout | `m3expressive_alert_dialog` |
| Positive and negative styles | `Widget.Material3Expressive.Button.TextButton.Dialog` |
| Neutral style | `Widget.Material3Expressive.Button.TextButton.Dialog.Flush` |

Surface color, corner radius and window animation matched an independently
constructed `MaterialAlertDialogBuilder` in both appearances. Stock
`MaterialButton` styles matched their enabled, disabled, pressed and
focused text colors. The native title allowed four lines. The retained
path used the same Expressive layout and mounted the draft in the native
custom-content panel.

The test-only app overlay replaced the dialog and positive-button style
while keeping the Expressive layout. During light → dark → light,
both dialogs followed the overlay fill `#FFE4F1 → #213D30 → #FFE4F1`.
The actual positive action used
`#6D234A → #B9F6D0 → #6D234A` and retained the same native dialog.
The retained editor returned the original draft. FreshLine's authored
theme was used unchanged for the default comparison. The overlay only
existed in the disposable fixture.

## Dart color scheme

The preceding native theme comparisons established Material resource and
overlay behavior. The public Dart tests below establish the separate stock
alert theme bridge. Stock capability 3 uses the existing `nativeTheme`
property on the already mounted detached presentation root. Capability 2
still uses the XML or UIKit defaults.

- Pixel 10 Pro, API 37, passed three public tests each in light and dark.
  The Dart scheme's initial pink and mounted dark-green surfaces matched
  independently themed Material 1.14.0 alerts. The checks include exact
  title, message and action colors, disabled text, focused/pressed/hover
  ripple values, Expressive layout, nearest local palette, and a clear
  back to the current default. An explicit Android fill and positive-action
  color survived the same Dart update. The Material dialog and its buttons
  retained identity and the selected action returned its typed result.
- iPhone 18 Pro Max, iOS 27, passed three tests. Opening with a nearer local
  scheme and changing the inherited scheme on a mounted alert both applied
  UIKit's public light/dark override. The mounted alert's normalized mean
  changed from 0.822 to 0.229 while its actions and result remained intact.
  The independent reference's root-view tint test found no accent-colored
  standard action pixels. UIKit still owns stock color, including the
  destructive action's system red.
- The pinned Dart package run passed 3,024 tests. The dedicated cases cover
  paint before PREPARE, same-root update and clear, local capture, and
  capability-2 omission. Six Robolectric checks passed on API 24 and 34.
  Older iOS runtimes and spoken assistive technology were not exercised.

## Optional actions

Omit `actions` or give an empty list on a rebuilt host with stock dialog
capability 2. It encodes zero native buttons through the same descriptor.
No implicit close control is synthesized. A paired capability 1 host still
accepts declared actions and rejects the empty list before preparation.

- iPhone 18 Pro Max, iOS 27, passed three tests each in light and dark.
  The independent UIKit reference and the public entry exposed no buttons.
  UIKit ignored a reference backdrop tap, explicit pop returned the
  public typed result, and the previously configured confirm action
  remained available.
- Visible Pixel 10 Pro, API 37, passed two tests each in light and dark.
  The independent Material reference and the public entry had no visible
  buttons. Back and outside touch returned null once per presentation.
  Explicit pop and a configured confirm action still returned the
  expected values. An actual capability 1 host passed a separate test
  for the pre-presentation diagnostic and existing configured action.
- Dart passed 3,021 package tests on 3.13.2. Four Android host test
  cases passed across API 24 and 34. Four isolated Swift decoder tests
  passed. The full SwiftPM host target failed to compile at the existing
  ambiguous `CAShapeLayer` reference in `NativelyIosTests.swift`.

## FreshLine SDK

The standalone app received the verified SDK sources and provenance.
Its Android APK and iOS simulator app built from isolated copies with the
identical SDK source manifest and the existing `com.example.freshline`
identifiers. SDK manifest SHA-256
`b0c8db5b306a01cf7becac2d444387999e6d018d4d36b5af64910e5f1ed6eca2`.
The snapshot includes the stock capability 3 theme overlay, earlier actionless
support, API documentation and example. The ordinary iPhone retained-content presentation remains
[under correction](retained-ios-dialog-review.md).
