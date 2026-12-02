# Native control mapping preflight

These are choices to verify before any public admission. A native API
listed as a candidate does not make the Natively widget available.

| Requested API | Existing ownership and native evidence | Unresolved acceptance decision |
| --- | --- | --- |
| Checkbox | Android MDC MaterialCheckBox exposes unchecked, checked and indeterminate states. UIKit explicitly limits UISwitch's checkbox style to Mac Catalyst. The app-facing menu checked state is not a standalone control. | Evaluate a real UIButton configured with state-specific system symbols and accessible toggle traits. Verify three-state behavior and spoken accessibility, including the iOS 16 path before the toggle trait. Choose explicitly whether this composition counts as the shared control. |
| Radio | Android MDC radio buttons can present rows in a radio group. UIKit's native segmented control selects a single segment and is one control, with a different layout and accessibility relationship. | Evaluate a single-selection component using real UIKit buttons with native focus and accessibility. Decide how the pinned RadioGroup and standalone Radio preserve selection and keyboard traversal. |
| Slider | UISlider and MDC Slider each provide one native thumb. The local iOS 27.1 SwiftUI public interface also exposes a single binding with an optional step. | Decide between UIKit continuous mode and an independent native discrete mapping. Verify user and programmatic event timing, cancellation, bounds, labels, and each host's accessible increments before admitting any shared parameter. |
| RangeSlider | MDC RangeSlider supplies native continuous and discrete two-thumb ranges. UIKit UISlider and the SwiftUI Slider declarations inspected each bind one current value. | A shared release still needs an iOS two-thumb mapping with noncrossing ranges, independent accessibility and native ownership. Two independent UISliders do not establish that behavior. |
| SegmentedButton | UIKit UISegmentedControl exposes one selected index. MDC MaterialButtonToggleGroup supports single and multiple selection. | A bounded single-selection slice needs verified native labels/icons, empty/required selection behavior, disabled individual segments and distinct appearance policy. Pinned multi-selection, vertical layout, arbitrary Widget labels and selected icon behavior still require separate mapping decisions. |
| LinearProgressIndicator | UIKit UIProgressView exposes native determinate progress. Apple documents an activity indicator for unknown progress. MDC LinearProgressIndicator supports determinate and indeterminate modes. | The null value needs an Apple-native fallback decision. The stock SwiftUI linear style did not establish an indeterminate signal in the iOS 26.4 probe below. |

Pinned Flutter declarations for all six are in the corresponding Material
files at revision `d3b14c876900e553bc736ca19295fc09e3853e8e`.
Full parameter classification belongs with the implementation proposal for
each feature. The Switch proposal and its independent behavioral oracle
are separate from these early comparisons.

The iOS 26.4 stock SwiftUI probe hosted two instances in the
same scene using `ProgressView().progressViewStyle(.linear)` and the same
style with an explicit value of 0.4. Both exposed 280 × 4 pt bars. The
explicit instance reported 40% and the indeterminate initializer reported
0%. Four screen samples at roughly 280 ms intervals found no contrasting
animated indicator on the pending bar. The unknown-duration signal
needed for a null value remains unverified on iOS.

[UIKit UISwitch](https://developer.apple.com/documentation/uikit/uiswitch),
[UISlider](https://developer.apple.com/documentation/uikit/uislider),
[SwiftUI Slider](https://developer.apple.com/documentation/swiftui/slider),
[UISegmentedControl](https://developer.apple.com/documentation/uikit/uisegmentedcontrol),
[UIProgressView](https://developer.apple.com/documentation/uikit/uiprogressview),
[SwiftUI linear style](https://developer.apple.com/documentation/swiftui/linearprogressviewstyle),
[MDC MaterialCheckBox](https://developer.android.com/reference/com/google/android/material/checkbox/MaterialCheckBox),
[MDC slider package](https://developer.android.com/reference/com/google/android/material/slider/package-summary),
and [MDC MaterialButtonToggleGroup](https://developer.android.com/reference/com/google/android/material/button/MaterialButtonToggleGroup).
