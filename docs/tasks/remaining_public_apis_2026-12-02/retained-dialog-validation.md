# Retained native dialog trial

The trial exercised a local `showDialog<String>(context:, builder:)` entry
in disposable managed apps. It pushed an existing typed `NativePageRoute`
and used the existing native sheet route category for attachment and
settlement. The tested wrapper variants were UIKit form sheet and an Android
floating Dialog. Public `showDialog` remains pending review.

## Native behavior

| Verified runtime | Retained content | Dismissal and geometry |
| --- | --- | --- |
| iPhone 17e simulator, iOS 26.4 | XCTest physically typed `retained draft`, activated Preview, and observed preview count 1 and the same native text-field identity and value. The result stayed pending. Finish returned `1 retained draft` once. | The test tap near the top was inside the resulting near-full form. It retained the sheet. A downward dismissal gesture produced null once. The locked form kept its dialog after both gestures and accepted explicit Finish. Requested preferred size 360 × 310 points yielded a 390 × 797 route on a 390 × 844 app viewport. |
| iPhone 17e simulator, iOS 26.4, separate stock sizing check | Native form sheet reused the same attached route and accepted explicit Finish. | Turning off page sizing, supplying preferred size to both controllers and adding a 310-point stock detent yielded a 390 × 344 bottom-attached route. Its header began near y525. |
| Android API 24, existing emulator | Focused the native EditText with a physical tap and injected keyboard text. Preview updated the visible count, preserved the same EditText object and text, and left the result pending. Finish returned `1 retained draft` once. | The stock centered floating window was 656 × 620 px in a 1080 × 1920 app window. Insets produced a 296 × 278 logical route viewport. Enabled outside tap and Back each produced null after separate presentations. Both were blocked in the locked dialog, which still accepted explicit Finish. |

[UIKit form sheet](https://developer.apple.com/documentation/uikit/uimodalpresentationstyle/formsheet),
[Android Dialog](https://developer.android.com/reference/android/app/Dialog).

## Minimum mapping for review

- Existing Navigator scope, `RouteSettings`, one typed result, route lifetime,
  content-ready metrics, native presentation settlement and release continue
  to own the dialog. The app's builder produces an ordinary retained route
  viewport. Native text input and ordinary stateful rebuild retain ownership.
- A scoped configuration would select the stock UIKit form-sheet wrapper
  or the stock Android floating window. UIKit uses its existing dismissal
  delegate, since this wraps an ordinary UIViewController. Android attaches
  `NativelyRouteFragment` inside the existing `DialogFragment` flow and uses
  native `onDismiss` with its existing matching transaction. The app's
  explicit pop continues to carry the supplied typed value.
- Review accepts or rejects the bottom-attached iPhone presentation and
  its swipe policy separately from the centered Android floating window.
  Flutter's ordinary `showDialog` has a dismissible barrier by default.
  The trial set bounded sizes to answer retention and settlement. The
  [production checks](show-dialog-validation.md) exercise dynamic content fitting,
  the keyboard and a sufficiently exposed UIKit backdrop to test outside-tap
  dismissal independently.

The [fixture](retained_dialog_runtime_probe.dart.txt),
[scratch host patch](retained_dialog_host_trial.patch.txt),
[UIKit tests](retained_dialog_ios_test.swift.txt) and
[Android test](retained_dialog_android_test.kt.txt) reproduce the checks.
Apply the patch to disposable SDK copies. UIKit uses the test-only launch
arguments. Android uses the test-only Activity extra. The production host
and wire contracts remain governed by the earlier ADRs.
