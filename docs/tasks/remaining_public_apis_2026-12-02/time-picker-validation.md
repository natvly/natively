# Native showTimePicker verification

Status is experimental and exported from `package:natively/natively.dart`.
The admitted calls take `context`, `initialTime`, `useRootNavigator` and
`routeSettings`. The picker returns `TimeOfDay?`. Incompatible paired host
builds report false through `isTimePickerSupported` and reject attempted
presentation before sending navigation work. The [full audit](time-picker-decision.md#pinned-flutter-surface)
records the deferred and not-admitted Flutter parameters separately.

| Runtime | Observations |
| --- | --- |
| iPhone 17e simulator, iOS 26.4 | The public fixture opened the existing native sheet with accessible UIKit wheels and system Done/Cancel. XCTest synthesized finger input for the wheel and Done. Results included `12:34`, an edited `14:34`, midnight and `23:58`. Done, Cancel, swipe dismissal, programmatic pop and repeated presentation produced seven sequential results. |
| iPhone 17e simulator, iOS 26.4, separate pan-end check | A disposable simultaneous recognizer sent the production Done target action at the end of a real wheel swipe while the wheel selection was unsettled. The result was the previously committed `12:34`. The finger-Done test ran separately without this probe active. |
| Existing NativelyAvatarApi24 emulator, Android API 24 | Actual touch on the stock MDC OK button returned `23:58`. The public instrumentation fixture confirmed composing `07` through native accessibility activation in the same turn and returned `23:07`. Native Cancel, hardware Back after the dialog acquired window focus, and programmatic pop each returned null. Dismissing an earlier dialog again after a new one opened left the new dialog intact. A further Confirm returned midnight. |
| Generated older paired Android host from `4cfe37590a3e`, Android API 24 | Linked native library had no time picker capability symbol. The current public Dart fixture reported capability false and showed the unsupported-host result. An ordinary route opened and closed in the same app. |

The existing UIKit sheet and the stock MDC dialog are deliberate presentation
differences from the pinned Flutter Material dialog. UIKit uses its committed
selection at activation. The Android result uses the same existing Navigator
settlement as any native removal, with one typed payload correlated to the
removed presentation. The runtime evidence covers native accessible roles and
actions through XCTest and Android accessibility APIs. Spoken assistive tech
and physical devices were outside these runs. The Apple control APIs support
the declared UIKit baseline; the actual Apple runtime tested here was 26.4.

## Independent checks

- Flutter `3.47.2`, Dart `3.13.2`, framework
  `d3b14c876900e553bc736ca19295fc09e3853e8e`, fixture schema 1, 3 December
  2026. The [oracle](time_picker_oracle_test.dart.txt) passed two value and
  public result checks.
- 356 Dart tests passed across bootstrap, the public value type, native wire,
  transaction settlement and retirement. The codec tests include independent
  version 5 bytes. Transaction tests exercise stale and duplicate settlement.
- The managed [runtime entry](time_picker_runtime_probe.dart.txt) imports the
  public package only. The [UIKit driver](time_picker_ios_runtime_test.swift.txt)
  passed two tests. Its [test-only attachment](time_picker_ios_runtime_pan_probe.swift.txt)
  was used for the separate moving-wheel check. The [Android instrumentation](time_picker_android_runtime_test.kt.txt)
  passed on the paired generated app.
