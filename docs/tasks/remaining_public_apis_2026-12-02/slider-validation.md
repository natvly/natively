# Continuous Slider verification

[ADR-0071](../../adr/0071-continuous-native-slider.md) defines the optional
native capability 1 and the width-dependent NATM/NATR v32 record.
Dart owns the requested value, normalized range, bounds, padding and
callbacks. The host reuses the existing property observation path.
The platform owns gestures, temporary thumb position, focus and feedback.
The terminal observation only applies the latest requested value after
native tracking and its terminal callbacks have finished.

The [pinned constructor audit](slider-decision.md#pinned-public-api) covers
Flutter 3.47.2 and Dart 3.13.2 at
`d3b14c876900e553bc736ca19295fc09e3853e8e`. The continuous candidate
provides `key`, `value`, `onChanged`, `min`, `max` and `padding`.
Natively adds `semanticsLabel` and `isSupported(context)`. The default
constructor uses the native slider on each platform. Give it a bounded
width and enough height for the actual native control. The pinned Material
Slider has a separate preferred-width fallback on an unbounded axis.
Equal endpoints and a null callback disable activation. UIKit and MDC
use their stock normalized Float resolution and accessible adjustment
increments. The Dart endpoints remain exact. Public track and thumb
styling, discrete steps, focus ownership and start/end callbacks remain
outside the initial scope as recorded in the audit.

## Native evidence

- iOS 26.4 used the existing iPhone 17e simulator. The production app
  matched the stock UIKit fitted height, carried its label and native
  slider role, and passed continuous accepted and repeated rejected drags,
  explicit value changes while tracking, retained resize, RTL and disabling.
  One final ordinary drag emitted 56 proposals before the remaining cases.
  The matched off-thumb tap left both stock and Natively controls at 25%
  and emitted zero application proposals. Android's stock track tap does
  propose a new value.
- The separate UIKit cancellation probe used a test-only native long press
  to interrupt actual slider tracking. UIKit delivered two position
  observations and the independent native accessibility increment delivered
  one direct proposal (phase sequence 1, 1, 2). The production adapter
  processes a touch-associated cancellation observation without calling
  application `onChanged`.
- Android 7.0/API 24 used the existing emulator. The production runtime
  matched stock sizing and passed accepted and rejected native accessibility
  adjustment, tracked input, canceled drag, rejected track tap, explicit
  app value reconciliation, retained width and RTL update, and disabled
  action rejection. MDC's virtual thumb publishes scroll actions only while
  enabled. Its raw virtual-node enabled flag can stay true when the
  disabled native view rejects those actions.
- The UIKit stock trace separated touch-up from the end of native tracking.
  UIKit continued to emit live samples for roughly 410 ms and delivered
  its terminal value action after `endTracking`. The host now observes
  that action boundary, without replaying the app value during native
  tracking. An earlier test's app accepted genuine later drag proposals,
  so the explicit value wasn't its latest request. The final probe
  rejects later samples after the explicit write and verifies reconciliation.

Accessibility observations include platform metadata and direct adjustment
actions. Spoken VoiceOver and TalkBack feedback and other iOS runtimes
remain unverified.

## Reproduction

Run [the Flutter oracle](slider_oracle_test.dart.txt) with the pinned SDK.
The Dart tests are `slider_public_test.dart` and
`slider_measurement_wire_test.dart`. Native fixtures are
`SliderTests.swift` and `SliderHostTest.kt`.

Use [the managed-runtime app](slider_runtime_probe.dart.txt) in the
disposable counter scaffold. The [UIKit driver](slider_ios_ui_test.swift.txt)
uses [the native reference](slider_ios_reference.swift.txt). Set the reference
slider's frame height to its `intrinsicContentSize.height` for the
paired sizing check. The [UIKit cancellation fixture](slider_ios_cancellation_probe.swift.txt)
is appended to the disposable Runner's SceneDelegate. In its
`willConnectTo`, select `SliderCancellationProbeController` as the window's
root for `--natively-slider-cancel-probe` and return before starting
the Dart engine. The [Android driver](slider_android_runtime_test.kt.txt)
observes the admitted event phases and forwards them through the unmodified
production event path. Use existing devices and keep Xcode parallel testing off.
