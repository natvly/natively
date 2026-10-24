# Icon catalogue acceptance — 2026-10-21

## Scope and result

Generated 8,825 pinned Flutter Material identities and 6,171 public SF Symbols.
The native sweep resolves 6,173 names including arrow.left/right, which are
internal resources of the curated arrowBackward pair. It completed in 2.491 s
on iPhone 18 Pro Max, iOS 27.0. Eight AdaptiveIconTests pass with zero failures.
The 30 adaptive widget cases and four catalogue checks pass (34 total).
Architecture and hygiene checks pass; scoped analysis is clean.

The owner selected exposure of newer symbols with explicit availability errors.
Version-boundary tests check the error text for a known iOS-17 symbol against
16.9, and acceptance at 17.0 and 18.0. These are policy tests, not an old-iOS
runtime claim. The resolver also requires UIKit lookup to succeed; it never
substitutes a glyph or another symbol. Detailed failures go to the native app
log, while the existing wire rejection code is preserved.

## Reproduction

```sh
dart test test/tool/sf_symbols_availability_test.dart packages/natively_widgets/test/adaptive_icon_test.dart
dart run tool/verify_architecture.dart
dart run tool/verify_hygiene.dart
cd native/ios
xcodebuild test -scheme NativelyIos \
  -destination 'platform=iOS Simulator,id=394B2939-328F-412D-9199-74C45E9164E6' \
  -only-testing:NativelyIosTests/AdaptiveIconTests
```

Retained summaries: `native-results.log`, `dart-results.log`.
Raw local bundle: `/tmp/natively-symbol-catalogue.xcresult`; full build/test log:
`/tmp/natively-symbol-catalogue.log`.

No app entry point was launched for this catalogue-only round: native package
tests and Dart widget/tool tests were used. The earlier hosted
`icon_leaf_acceptance.dart` and `icon_button_app_bar_demo.dart` results remain
applicable to unchanged transport/rendering. Android host and font bytes are
unchanged; all expanded Material code points are independently checked against
the font cmap. No new hosted CI or physical-device result is claimed.

## Remaining limits

3,353 Apple names remain excluded with recorded reasons; they are not promised
supported surface. Icons.adaptive and PlatformAdaptiveIcons stay deferred.
Older-iOS directional acceptance, owner visual acceptance and the project's
public-release licensing choice remain open. Phase 15 is not complete.
