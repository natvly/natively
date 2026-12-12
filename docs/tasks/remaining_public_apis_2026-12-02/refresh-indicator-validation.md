# RefreshIndicator implementation and verification

`RefreshIndicator` and its optional `RefreshController` are experimental
under [ADR-0074](../../adr/0074-native-scroll-refresh.md). The supported
placement is one direct forward vertical ordinary `ListView` or
`SingleChildScrollView`. An existing native button or menu can call
`RefreshController.refresh()` to begin the operation accessibly. The
controller does not insert an action into the interface.

## Existing abstractions and ownership

- The existing `NativeControl` and proxy layout forward the scroll's full
  geometry. An attached refresh viewport provides the one native AndroidX
  target and the matching UIKit attachment lifetime. Compatible updates keep
  the scroll's widgets, layout and native identity.
- The existing native property observation mechanism supplies the baseline
  for a native activation. A fast callback that settles before Dart's next
  build still sends the native end. No per-frame scroll data is needed.
- The `MenuController` and scroll controller lifecycles inform the optional
  single attached controller. The refresh Future begins once, clears the
  native indicator when it settles, and completes the programmatic caller
  with the original error and stack on failure. A previous scroll's Future
  cannot change the replacement's presentation.

Dart owns application work and receives the result through its Future.
Natively owns the target association and the observable active property.
UIKit and AndroidX own the physical drag, threshold, native indicator and
dismiss animation. No refresh boundary changes the existing Android nested
scroll owner for a collapsing AppBar or Material sheet.

## Runtime and distribution evidence

| Check | Verified result |
| --- | --- |
| iOS 26.4, existing iPhone 17e simulator | Managed app XCTest passed a short pull, a successful long native pull, coalesced button activation, callback failure, disposal during an active operation and replacement with a lazy list. A second app test canceled the armed UIKit pan through its public recognizer and observed no refresh callback. One native XCTest verified retention of the exact stock refresh object and detachment. UIKit blocked programmatic control activation in the headless fixture, so activation evidence comes from the mounted app. |
| Android API 24, generated debug | Genuine touch cancellation emitted zero callbacks. A pull from below the starting edge emitted zero callbacks. A released armed pull and a short-content pull each emitted one. Direct `AccessibilityNodeInfo.ACTION_CLICK` on the native button shared the active Future. The run verified native scroll identity, errors, duplicate starts, removal and lazy replacement. |
| Android API 24, generated release | R8 renamed `NativelyRefreshViewport`. The installed release reported capability 1 and a button start/completion produced one refresh. |
| Generated source upgrade | A project generated from `4cfe37590a3e` built and reported capability 0 before the upgrade. It reported 1 and scrolled normally after merging a matching new SDK snapshot and the dependency script reference. The application ID and the authored Dart file's SHA-256 stayed the same. The staging generation must use the original app ID because generated JNI names encode that ID. |
| Pinned Flutter and Dart | Three oracle cases passed for threshold, in-flight behavior, `show` and armed cancellation. Four framework tests passed for controlled presentation, quick completion, original error, replacement and retirement. The generator regression verifies the vendored dependency script and its relocated import. |

Both native hosts report support only when the paired binary exposes
capability 1. The UIKit API predates the iOS 16 floor. Runtime evidence here
is iOS 26.4 and Android 7.0/API 24. The iOS app verification used XCTest's
native accessibility tree and touch input. Spoken VoiceOver or TalkBack
feedback remains unverified.

## Flutter audit and deliberate differences

The [complete constructor and property audit](refresh-indicator-decision.md#pinned-flutter-audit)
was checked against Flutter 3.47.2 / Dart 3.13.2,
`d3b14c876900e553bc736ca19295fc09e3853e8e`. Natively keeps `key`, `child` and
`onRefresh`. `controller` and `isSupported` are Natively extensions. The
native indicator uses platform appearance and remains attached to its own
scroll. The tested UIKit and Android direct paths leave an armed cancellation
without a refresh, while pinned Flutter Material invokes the callback.

Collapsing AppBars and Material sheets need separate nested gesture evidence.
Reversed scrolls, arbitrary scroll-notification filters, Flutter's
spinner-free drag stages and a detached bottom presentation lack a mapped
stock contract in this slice. Native appearance controls and semantic
overrides await independent validation.

## Reproduction

Use the [pinned Flutter oracle](refresh_oracle_test.dart.txt) and
`packages/natively/test/refresh_indicator_test.dart`. Build the
[runtime fixture](refresh_runtime_probe.dart.txt) inside a disposable
managed project. The Android
[runtime instrumentation](refresh_android_runtime_test.kt.txt) uses the native
view and accessibility activation. The iOS
[XCTest driver](refresh_ios_ui_test.swift.txt) and
[test-only cancellation hook](refresh_ios_cancellation_probe.swift.txt)
use the existing [XcodeGen project](switch_ios_driver_project.yml.txt) on an
already approved simulator with test parallelization disabled.
