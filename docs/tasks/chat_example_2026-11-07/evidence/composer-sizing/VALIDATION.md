# Composer validation while the sizing contract is under review

These checks exercise the current application, before compact native paint is
implemented. They do not establish acceptance of the proposed sizing mapping.
The contract proposal is in
[native control sizing](../../../native_control_sizing_2026-11-07/README.md).

## Fresh checks on 7 November 2026

- Dart: 26 tests passed across `chat_example_test.dart`,
  `chat_example_identity_test.dart`, `chat_example_boundaries_test.dart` and
  `chat_message_rows_test.dart`. This includes draft/send transitions, retained
  native identities, theme retention and revision-based row preparation.
  Command: `dart test test/unit/chat_example_test.dart test/unit/chat_example_identity_test.dart test/unit/chat_example_boundaries_test.dart test/unit/chat_message_rows_test.dart --reporter expanded`.
- iOS: three selected application tests passed, zero failures, 82.943 seconds:
  draft transitions, multiline publication and theme switching. The test result
  was `/tmp/chat-sizing-ios-composer-current.xcresult`; exported captures and
  per-test/device provenance are retained in [ios/provenance.json](ios/provenance.json).
  Existing approved simulator: `394B2939-328F-412D-9199-74C45E9164E6`.
  Its appearance was restored to light and the existing Counter app returned to
  the foreground afterward. Counter installation/data were preserved.
- Android: existing approved `emulator-5554` application checks covered empty,
  first character, deletion, three rapid sends, immediate further typing,
  multiline, selection replacement and light/dark layouts. Edge taps at 10% of
  each control's width exercised the current 48-unit native touch frames.
  Assertions and actual native bounds are retained in
  [android/android-checks.json](android/android-checks.json), with adjacent
  screenshots and native UI XML. Camera removal reclaimed 48 logical units.
- Packaging: all 12 non-dot source assets matched the Android APK and iOS app
  byte-for-byte by SHA-256, including both unchanged wallpapers, avatar, icon
  images and licensing/provenance files. See
  [asset-packaging.json](asset-packaging.json). These were existing fresh-built
  task artifacts; this hash check did not rebuild them.
- Proposal Dart blocks were extracted to scratch files, mechanically formatted
  and visually reviewed. The two complete widget examples parsed and required
  no formatter changes. This is syntax/readability checking, not analysis or
  execution of the unapproved API.

## Inspected application evidence

The reference crop [target.png](target.png) and supplied implementation crop
[supplied-before.png](supplied-before.png) share a scale of one raster pixel per
logical point. Current full application captures retain their original pixels;
compare them using their recorded logical viewport and device scale.

- [iOS light, empty](ios/ios-theme-light-empty.png): plus/camera are plain;
  licensed sticker and compact double-tick glyphs are present. Input and filled
  microphone still paint at about 48 units, exceeding the reference's approximate
  27-unit input and 32-unit microphone. Green also remains more saturated.
- [iOS dark, focused](ios/ios-theme-dark-focused.png) and
  [multiline](ios/ios-final-dark-multiline.png): native editing and multiline state
  are exercised; these are not compact-paint acceptance captures.
- [iOS narrow/larger text](ios/ios-final-light-narrow-large.png): draft text
  visibly clips above the pill and the header exceeds available fitting. Passing
  state assertions do not make these visual results correct.
- [Android dark, empty](android/android-dark-empty-hidden.png): plain controls and
  the restored native double ticks are present; filled-control proportions are
  still wrong and the wallpaper is denser than on iOS. The owning boundaries are
  recorded in [FRAMEWORK_GAPS.md](../../FRAMEWORK_GAPS.md).

## Evidence limits

There is no after-compact capture because compact native geometry has not been
implemented. No native background-inset fitting probe has run for this proposal.
The pinned Flutter check is exact source/API evidence, not a behavior oracle.

Earlier application recordings, builds, analysis, large-history lazy-construction
checks and native keyboard probes are reused task evidence, not rerun or
re-recorded for this proposal revision. The selected iOS tests are not the full
application suite. An earlier reader-anchor integration test failed by 58 points;
that failure remains open. Continuous interactive keyboard dismissal/cancellation,
marked CJK composition, VoiceOver/TalkBack and complete large-text/narrow visual
acceptance are not established by this run.

No devices were created or cloned, no physical device was operated, and no
production sizing API, AppBar, native hosting or global default was changed for
this proposal revision.
