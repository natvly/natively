# Radio native control and group review

Status is native evidence and a pending ownership decision. There is no
public implementation or wire allocation.

## Native evidence

The [MDC instrumentation probe](radio_android_stock_probe.kt.txt) passed on
Android API 24. `MaterialRadioButton` exposed the native `RadioButton`
accessibility class, checkable and checked state, and accepted native
accessibility activation. Stock `RadioGroup` made two direct children
mutually exclusive. A second click on the selected radio was delivered as a
click and retained selection without another group change. A radio under an
ordinary nested view could check independently while the direct radio stayed
checked. The disabled radio rejected activation. These checks exercise the
platform accessibility API. Spoken feedback was outside the run.
[MaterialRadioButton](https://developer.android.com/reference/com/google/android/material/radiobutton/MaterialRadioButton),
[Android RadioGroup](https://developer.android.com/reference/android/widget/RadioGroup).

SwiftUI's `RadioGroupPickerStyle` is marked unavailable for iOS in the
installed SDK interface. UIKit's native segmented control is already admitted
as `SegmentedButton` with its own geometry, presentation and semantics.
Native single-selection menus also have a different presentation and action
surface. The earlier UIButton and symbol test established a button role for
the checkbox candidate. Reusing a different symbol would provide no new
evidence of a native radio role or ownership. [RadioGroupPickerStyle](https://developer.apple.com/documentation/swiftui/radiogrouppickerstyle),
[UIKit single-selection menus](https://developer.apple.com/documentation/uikit/uimenu/options-swift.struct/singleselection),
[UIKit accessibility traits](https://developer.apple.com/documentation/uikit/uiaccessibilitytraits).

## Pinned Flutter API

Flutter 3.47.2 / Dart 3.13.2 at
`d3b14c876900e553bc736ca19295fc09e3853e8e`. `Radio` and `Radio.adaptive`
share the constructor fields below. Adaptive additionally exposes
`useCupertinoCheckmarkStyle` and selects a Flutter-painted `CupertinoRadio`
on iOS.

| Fields | Ownership question |
| --- | --- |
| `key`, `value`, `groupValue`, `onChanged`, `groupRegistry`, `enabled`, `toggleable` | The group provides controlled selection, callback routing and a policy for reselection. The Flutter group works through arbitrary descendant paths. Android's stock group only owned its tested direct children and did not clear selection on reselect. |
| `focusNode`, `autofocus` | Flutter's `RadioGroup` manages Tab placement, wrapping arrow navigation and Space activation. A shared native grouping and focus contract is needed. |
| `activeColor`, `fillColor`, `backgroundColor`, `side`, `innerRadius` | Stock tint or outline possibilities need separate measurements and a common control representation. |
| `mouseCursor`, `focusColor`, `hoverColor`, `overlayColor`, `splashRadius`, `materialTapTargetSize`, `visualDensity`, `useCupertinoCheckmarkStyle` | Flutter-specific paint, interaction and sizing fields. Require separate review where public native behavior exists. |

Keep `Radio` unexported until review identifies an iOS native representation
and a group contract. A bounded Android-native direct-child group is possible.
It would need an explicit compatibility decision about Flutter's descendant
grouping, keyboard navigation and controlled `toggleable` behavior.
