# iOS content-only Scaffold sheet

`NavigationPresentation.sheet(ios: IOSSheetOptions(detents: const [.content]))`
now lets the outer Scaffold fit its AppBar and a short body. An expanding
body still fills the available height. With a managed UIKit AppBar and
`extendBodyBehindAppBar: false`, the fitted static body starts below UIKit's
observed top safe inset. Explicit underlap and UIKit's automatic primary
scroll keep their existing ownership. See [ADR-0023](../adr/0023-native-navigation-and-routing.md#content-only-ios-scaffold--approved-in-coordinating-review).

## Cause and ownership

The native iOS detent already measured the committed root under a finite
loose-height offer. Only Android enabled the Scaffold's fitted slots, so the
iOS Scaffold tightened its height to the full offer. Enabling the slots alone
gave UIKit 154 points for a 120-point body and the bottom safe area. The native
toolbar crossed the first body label and intercepted the Grow tap.

`natively_widgets` reuses `NavigationActivity.fitsScaffoldContent` and the
existing managed AppBar measured-slot refinement. The mounted navigation
host enables fitting only when the active iOS host advertises version 2
or later and the sole detent is content. Dart lays out the body and consumes the
reserved top region through the existing media transform. UIKit supplies the
insets and owns the detent, scroll adjustment and dismissal. The existing
option encoding and frame publication carry this behavior.

## Native verification

On the existing iPhone 17e simulator with iOS 26.4 (23E244), XCTest drove
the fixture and the current Chat app through their public controls.

| Case | Result |
| --- | --- |
| Short Scaffold before | 797 pt, matching the default sheet |
| Short Scaffold after | 224 pt, comprising 70 pt native top, 120 pt body and 34 pt bottom |
| Grow and shrink | 224 → 344 → 224 pt. UIKit's grabber moved from y628.4 to y513.3 and returned. |
| Expanding, content/large and default sheets | 797 pt each |
| Ordinary page | 844 pt, matching the device viewport |
| Fitted sheet with a primary ListView | Viewport started at y47. The AppBar ended and first row began at y117. A real swipe exposed row 13 and Close returned. |
| Current Chat New Chat | The heading began at y587.3, where the AppBar ended. The gate-only build's bar reached y654.4. Both sign-in controls kept the same hittable bounds. Close returned to Chats. |

Eight UIKit sheet-option tests passed. The fallback test resolved the sole
content request to native large on the newer simulator by exercising the
iOS 15 mapping directly. Actual iOS 15 execution remains open, as does
native coverage for other iOS runtimes and devices.

On the combined source, all 1,530 widget, 333 layout, and 58 native-model
Dart tests passed. Scoped Dart analysis reported no issues.

Run the public fixture from an approved existing simulator and select both
`PlatformSheetStopsTests/testContentOnlyScaffoldFitsAndResizes` and
`PlatformSheetStopsTests/testContentOnlyScaffoldKeepsItsUIKitPrimaryScroll`
in `tool/ios_navigation_control` with simulator cloning disabled. The
fixture entry point is `examples/counter/lib/ios_content_scaffold_main.dart`.

The pinned Flutter 3.47.2 / Dart 3.13.2 API inventory at framework revision
`d3b14c876900e553bc736ca19295fc09e3853e8e` remains applicable to Scaffold.
This is a Natively-specific UIKit detent behavior. The task adds no
Flutter-like constructor parameter or member.
