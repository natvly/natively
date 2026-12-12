# RangeSlider native mapping boundary

Android MDC exposes multiple thumbs within one Slider, with native
separation, focus and accessible adjustment. The UIKit and SwiftUI
public interfaces examined in the installed iOS 27.1 SDK select one
value per control. The documented SwiftUI `in` parameter declares the
bounds for that single value. A candidate iOS mapping needs two thumbs
on one track with shared noncrossing constraints and independent adjustable
accessibility.

Two independent sliders can select two numbers but leave the relative
gesture behavior, overlap, shared range visuals and accessibility
coordination to Natively. A cross-platform RangeSlider therefore needs
a proven iOS-native control or an explicit decision to change the native
interaction ownership boundary. An Android-only API would require a
separate availability and API review. No native wire allocation is
needed before that decision.

The pinned Flutter 3.47.2 constructor takes `key`, required `values` and
`onChanged`, `onChangeStart`, `onChangeEnd`, `min`, `max`, `divisions`,
`labels`, `activeColor`, `inactiveColor`, `overlayColor`, `mouseCursor`,
`semanticFormatterCallback`, `padding` and deprecated `year2023`. The
atomic start/end values, native interaction boundaries and dual adjustable
role must be settled first. Visual customization, discrete ticks, label
presentation and arbitrary formatting are later gates.

[Apple UIKit controls catalogue](https://developer.apple.com/documentation/uikit/uikit-catalog-creating-and-customizing-views-and-controls),
[SwiftUI Slider](https://developer.apple.com/documentation/SwiftUI/Slider)
and [MDC RangeSlider](https://developer.android.com/reference/com/google/android/material/slider/RangeSlider).
