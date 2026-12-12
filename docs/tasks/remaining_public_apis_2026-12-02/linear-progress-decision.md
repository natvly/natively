# LinearProgressIndicator native mode decision

The reviewed implementation scope and wire allocation are in
[ADR-0072](../../adr/0072-adaptive-linear-progress.md).

UIKit supplies `UIProgressView` for numeric progress and
`UIActivityIndicatorView` for unknown progress. Apple's platform guidance
lists the indeterminate bar for macOS. The existing iOS 26.4 SwiftUI
probe exposed a static 0% bar for the indeterminate initializer in the
linear style. Android MDC supports both native linear modes. These
available factories leave a shared public contract decision for a null
value. A static zero bar communicates measured zero progress.

## Approved native mode mapping

Known progress uses the native bar on each platform. Unknown progress
uses the native UIKit activity indicator centered in the available width
on iOS and an indeterminate MDC linear bar on Android. The owner approved
the resulting iOS shape and natural-height change when `value` becomes
null. Keep the outer leaf identity. Native fitting determines the active
indicator's height. The Swift and Kotlin accessibility trees expose only
the active indicator, with its label and mode-appropriate value.

Verify live changes in both directions, including transition to unknown
from a published percentage. Compare stock fitting, geometry under
parent constraints, the accessible label, and the actual numeric
description in each mode. Check that hidden, detached and retired
indicators stop spending native animation work.

Reuse the intrinsic fitting, native leaf and accessibility patterns from
[ADR-0046](../../adr/0046-native-circular-progress-and-passive-appbar-actions.md).
The existing iOS circular adapter owns its spinner lifecycle. The pinned
MDC `setIndeterminate` changes the active drawable on the same view.
Verify visible mode changes on the shipped dependency.

Probe stock determinate bars for intrinsic thickness, direction, constrained
and changing size, exact range endpoints, native accessible values and
noninteractive behavior. Compare defaults and cleared colors before
admitting any roles. MDC's `setProgressCompat` can finish an indeterminate
cycle before switching modes. Verify the retained control's timing and
exposed numeric state under rapid value and mode changes.

## Pinned API dispositions

Flutter 3.47.2, Dart 3.13.2 at
`d3b14c876900e553bc736ca19295fc09e3853e8e`, Material
`progress_indicator.dart`. This class has a single const constructor.

| Parameter or inherited property | Candidate disposition |
| --- | --- |
| `key` | Normal retained identity. |
| `value` | Approved native numeric and unknown modes, pending acceptance. |
| `color`, `backgroundColor` | Deferred to control theming until native fill, track, disabled and clearing behavior are compared. |
| `minHeight` | Deferred to layout and stock thickness verification across retained native controls. |
| `semanticsLabel`, `semanticsValue` | Candidate accessible label and value, pending a two-host check of native progress role, numeric semantics and override clearing. |
| `valueColor`, `controller` | Deferred to native appearance or animation ownership. Flutter consumes an external animation and permits a controller only for indeterminate mode. |
| `borderRadius`, `stopIndicatorColor`, `stopIndicatorRadius`, `trackGap` | Outside the shared stock linear mapping. MDC features need a corresponding verified UIKit mapping for shared admission. |
| `year2023` | Deprecated Material version selector. Outside native admission. |

[UIKit UIProgressView](https://developer.apple.com/documentation/uikit/uiprogressview/),
[Apple progress indicator guidance](https://developer.apple.com/design/human-interface-guidelines/progress-indicators)
and [MDC LinearProgressIndicator](https://developer.android.com/reference/com/google/android/material/progressindicator/LinearProgressIndicator).
