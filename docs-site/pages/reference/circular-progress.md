## Show that work is running

Use `const CircularProgressIndicator()` when you cannot estimate how much time remains. Remove it when the operation completes. Give the user useful context such as **Uploading photo** beside the indicator.

## Show a known amount

For determinate progress, pass a fraction from 0 to 1 when supported by your target. Check the [feature availability](/contracts/supported-surface/#appearance) before depending on a particular appearance. The iOS activity indicator uses the indeterminate presentation even if you supply a progress value. Include text such as **50% uploaded** when the exact amount matters on both platforms.

Run this example on Android and iOS. Both show **4 of 10 files uploaded**. Android can draw a wavy determinate ring. iOS shows its large activity indicator. `semanticsLabel` and `semanticsValue` describe the operation independently of the native drawing.

{{example:upload_progress.dart}}

Use `color` on both platforms. `backgroundColor`, `strokeWidth` and `trackGap` style the Android track and do not affect UIKit. `AndroidCircularProgressVariant.flat` and `.wavy` select native Android track profiles. `IOSActivityIndicatorStyle.medium` and `.large` select UIKit fitting. Explicit `androidVariant` or `iosStyle` needs the host's second circular-progress capability. Keep constraints large enough for native fitting.
