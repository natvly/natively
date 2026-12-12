# Slider native ownership decision for review

The implementation scope and wire reservation are in
[ADR-0071](../../adr/0071-continuous-native-slider.md).
The approved Switch terminal event can correct a rejected
value on the next commit because native tracking has ended. A continuous
Slider sample can arrive while the platform is still moving the thumb.
Immediately applying the same correction to each sample can move the
thumb back under a user's finger.

## Smallest useful native scope

Dart owns the requested value, range, enabled state, callbacks and outer
allocation. Native UIKit `UISlider` and MDC `Slider` are candidates for
continuous input. On Android the native callback reports whether a change
comes from the user. UIKit delivers `valueChanged` during tracking with
`isContinuous` enabled. Switching UIKit to release-only delivery would
change pinned Flutter's continuous `onChanged` behavior.

Keep native tracking and adjustable accessibility behavior with the
platform. Reuse the existing event and native-control projection. Compare
the represented property, current native sample and current requested value
before any write. A committed echo of an observed user sample must leave
the active thumb alone. Establish with a probe whether an explicit different
app value during tracking can be applied without disrupting the native
gesture and what the next native sample reports. A terminal observation
should restore a rejected requested value through the ordinary commit,
including when the application does not rebuild.

Both candidate controls store their values as Float. Probe normalized
0–1 platform bounds and preserve endpoints in Dart. Normalization permits
a wider range of finite public Double endpoints, but it does not make a
native thumb sample as precise as the Dart value. When `min == max`,
Flutter disables interaction. Project a disabled native control with a
valid native range while leaving the public value fixed. Test stretched,
closed and restrictive parent offers and both layout directions against
native thumb and accessible geometry.

Run stock touch and accessible adjustment cases first. Record event order,
initial and terminal values, a track tap versus thumb drag, disabled
activation, held gestures, cancellation, and one programmatic write while
tracking. Flutter's pinned material recognizer closes active interaction
on cancel. Consider `onChangeStart` and `onChangeEnd` together only when
each host provides real matching boundaries. SwiftUI's public step
initializer is a separate discrete candidate. Review its retained hosting,
appearance and native accessibility before admitting `divisions`.

## Recorded interaction differences

- UIKit on iOS 26.4 delivered 62 live changes during a real thumb drag,
  followed by a final event outside tracking. A write to 55% during the held
  gesture produced no event. The thumb ended at 85%. Direct invocation of
  UIKit's public accessibility increment changed 85% to 95% and delivered
  an event outside tracking. VoiceOver activation remains a separate check.
- MDC on Android API 24 delivered `start`, live changes with `fromUser=true`,
  a programmatic change with `fromUser=false`, subsequent user input, and
  `stop`. Its virtual SeekBar thumb handled a direct accessibility scroll
  action and delivered a user value without a touch start/stop pair.
- Android cancellation during tracking delivered a native rollback callback
  marked `fromUser=true` before `stop`. In the pinned Material Flutter
  oracle, cancellation after three proposals ended at the last accepted
  value and delivered no rollback proposal.

The approved boundary treats MDC's identifiable rollback as a native
observation, and reconciles the current app value after tracking. The
iOS stock trace showed a series of native samples over approximately
410 ms after `touchesEnded`, with `isTracking` still true. UIKit called
`endTracking`, dispatched the native touch-up action, then delivered
its final `valueChanged` in the same main-thread turn. The host uses
`endTracking`/ `cancelTracking` and observes the endpoint on the next
main turn, after UIKit's final synchronous actions. A UIKit change
after a native cancellation remains an observation until new native
touch input, key input, or a native accessibility action.
The first slice uses internal tracking boundaries. Public start/end
callbacks remain deferred.

Reproduce with the [Flutter cancel oracle](slider_oracle_test.dart.txt),
the [iOS native app](slider_ios_reference.swift.txt) and
[XCUITest](slider_ios_ui_test.swift.txt), or the
[Android native probe](slider_android_probe.kt.txt) in the disposable
AnimatedSize verification scaffold.

## Pinned public API

Audited `packages/flutter/lib/src/material/slider.dart`
at Flutter 3.47.2, Dart 3.13.2, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`. The unnamed constructor
adds `padding` compared with `.adaptive`. Flutter's adaptive constructor
selects a Cupertino slider in the Cupertino branch and ignores some
Material styling and indicator arguments there. Both constructors assert
ordered endpoints, an in-range value and positive non-null divisions.

| Flutter surface | Candidate disposition |
| --- | --- |
| `key`, `value`, `onChanged`, `min`, `max`, `padding` | Candidate for continuous native scope after interval, layout and ownership verification. A null callback or equal endpoints is disabled. |
| `onChangeStart`, `onChangeEnd` | Deferred to the native interaction boundary check above. |
| `divisions` | Deferred to a discrete native slider with matching ticks, numeric input and accessible increments. |
| `label`, `showValueIndicator` | Deferred to native value-indicator presentation. Flutter's label is a displayed value indicator, separate from accessible naming. |
| `activeColor`, `inactiveColor`, `thumbColor` | Deferred to matched control theming, including native disabled appearance and clearing. |
| `secondaryTrackValue`, `secondaryActiveColor` | Outside the two-track-fraction stock mapping. A distinct verified secondary native track is needed before review. |
| `overlayColor`, `mouseCursor`, `allowedInteraction` | Outside the initial native press, pointer and gesture mapping. |
| `semanticFormatterCallback` | Deferred to native accessible value formatting. A live native accessibility query cannot depend on crossing into arbitrary Dart. |
| `focusNode`, `autofocus` | Deferred to the shared non-editor focus contract. |
| `year2023` | Deprecated Material-only appearance selector. Outside native admission. |

[UIKit UISlider](https://developer.apple.com/documentation/uikit/uislider),
[MDC Slider](https://developer.android.com/reference/com/google/android/material/slider/Slider),
and [SwiftUI's native step initializer](https://developer.apple.com/documentation/swiftui/slider/init%28value%3Ain%3Astep%3Aoneditingchanged%3A%29).
