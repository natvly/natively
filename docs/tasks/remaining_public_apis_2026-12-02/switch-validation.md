# Switch implementation and verification

The implementation is staged under [ADR-0070](../../adr/0070-stock-native-switch.md).
Public barrel exports and admission remain pending. The
[inventory](README.md) tracks the current verified count.

The `natively_widgets` module owns the controlled Boolean, callback and
directional padding. The existing native-control projection and property
observation path retain native identity and correct a rejected value through
the next commit. UIKit `UISwitch` and MDC `MaterialSwitch` own gestures,
animation, accessibility and native fitting. The Android listener is muted
only during a programmatic checked write. Dart records the native terminal
value before considering the callback. When an explicit app write has already
supplied that value during the gesture, the terminal event produces no
redundant callback. Layout fails when the available bounds cannot contain
the stock control.

The existing intrinsic measurement service and cache carry the one new
typed stock fitting request. Capability 1 and NATM/NATR v31 are additive.
Earlier host binaries continue serving the existing API. The candidate's
`isSupported(context)` reports exact host capability independently of
the device OS. The native factories use APIs available at iOS 16 and with
the bundled MDC library at Android API 24. The tested production runtimes
were iOS 26.4 and Android 7.0/API 24.

## Results

| Check | Evidence |
| --- | --- |
| Flutter oracle | 4 passes at Flutter 3.47.2, Dart 3.13.2, framework `d3b14c876900e553bc736ca19295fc09e3853e8e`. Material and adaptive Cupertino preserve caller ownership, allow two rejected proposals and use the latest requested value on drag release. |
| Dart and ABI | 283 focused and regression tests passed. Covered no-rebuild rejection, accepting without echo, latest callback, disabled and inactive delivery, explicit bounds and retained identity, failed commit retry, capability validation and the independently assembled v31 bytes. |
| iOS host | Two native XCTest cases passed on iOS 26.4. Production fitting matches stock, including invalid record handling without partial output. The same view persists through checked, enabled and label changes. Programmatic values produce no native event. |
| iOS app | Production app XCUITest passed on the existing iPhone 17e simulator. The accessibility tree exposes a labeled native switch, enabled state and checked value. Both layouts retain a usable control. Real tap and drag, double rejection with no application rebuild, disabling, an explicit update during drag and an unrelated rebuild while the drag is held passed. Wide and restrictive layout policies were separately checked in Dart. |
| Android host | Two Kotlin host tests passed, including native fitting, strict wire validation, callback muting and identity. |
| Android app | Production API 24 instrumentation passed against stock MDC geometry, with direct accessibility `ACTION_CLICK`, disabled action rejection, two rejected proposals without a rebuild, a mid-drag explicit write, canceled and completed drags, resize and retained identity. |

## Open release checks

- iOS VoiceOver was temporarily enabled on the iPhone 17e only. The
  visible focus stayed on the heading during the tested navigation and
  touch-exploration inputs. Device Hub still allowed an ordinary click on the
  switch to change the value. Neither that click nor XCTest `tap()` establishes
  VoiceOver activation. Accessibility Inspector did not resolve an active
  switch action in this session. VoiceOver and keyboard capture both returned
  to their original off state. Spoken feedback also remains unverified.
- Direct end-to-end UIKit cancellation remains open. The attempted vertical
  scroll steal left the scroll position unchanged and the switch committed its
  change, so that input did not provide a cancellation event. The explicit
  requested-value update during a live drag passed independently on both
  hosts. iOS runtime execution at the iOS 16 boundary remains unverified.

## Flutter API audit and differences

The [full constructor and public-property audit](switch-proposal.md#pinned-flutter-api)
was checked again against the pinned `material/switch.dart`. The candidate
exposes a single native-by-default constructor with `key`, `value`,
`onChanged` and `padding`. `semanticsLabel` and `isSupported(context)`
are Natively extensions. The separate `Switch.adaptive` constructor and
Flutter's Material painting and gesture customization are outside this
slice. Thumb imagery, outline and overlay controls have no admitted native
mapping. Control tint is deferred, including `activeTrackColor`, pending
matched set, clear, inactive and disabled evidence. Non-editor focus control
is deferred to its shared subsystem.

## Reproduction

Use the pinned Flutter SDK in a disposable Flutter project to run
[`switch_oracle_test.dart.txt`](switch_oracle_test.dart.txt) as a test.
Run `switch_public_test.dart` and `switch_measurement_wire_test.dart`
with the pinned Dart SDK. The iOS host tests are in
`native/ios/Tests/NativelyIosTests/SwitchTests.swift`. The Android host
tests are in `SwitchHostTest.kt` in the counter app's test source set.

Use [the disposable Dart app](switch_runtime_probe.dart.txt) in a copy of
the normal managed-runtime counter scaffold. The iOS
[reference app](switch_ios_reference.swift.txt),
[XcodeGen project](switch_ios_driver_project.yml.txt) and
[XCUITest](switch_ios_ui_test.swift.txt) contain the paired stock and
production checks. The Android
[instrumentation fixture](switch_android_runtime_test.kt.txt) uses the
native view, real touch input and accessibility action on API 24. Use an
existing approved device and disable Xcode test parallelization.
