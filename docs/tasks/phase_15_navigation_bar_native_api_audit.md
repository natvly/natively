# NavigationBar native API audit

The pinned Flutter inventory covers Flutter 3.47.2 and Dart 3.13.2 at
`d3b14c876900e553bc736ca19295fc09e3853e8e`. The native comparison uses
Material Components for Android 1.14.0 and the public UIKit declarations.
Current host source provides the implementation status.
[Flutter constructor and destinations](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/navigation_bar.dart)
· [Flutter themes](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/navigation_bar_theme.dart)

| Capability | Current implementation or decision |
| --- | --- |
| Material layout, indicator/ripple motion and platform focus | `BottomNavigationView` in both modes. Expressive resources select horizontal or stacked navigation by the native presentation. MDC owns indicator motion, focus ring, label placement and fitting. |
| Material labels, icon assets, elevation and palette | Both modes accept label modes, tooltip behavior, selection and ordinary adaptive glyphs, background and indicator tint, and native elevation. Standalone also supplies preferred height and keyboard padding. Explicit error roles tint native badges and can be cleared. |
| Material indicator shape, ripple, icon metrics and state tint | Capability 2 adds the bounded scoped declarations in ADR-0059. The native shape covers fill-only rounded rectangles and stadiums. One size applies across selected and ordinary icon assets. Selection, disabled and ordinary item tints resolve independently of ripple paint. |
| Material active and inactive label typography | Capability 2 maps named Material LabelSmall, LabelMedium and LabelLarge resources in both stacked and horizontal positions. Pinned MDC accepts resource IDs for both positions. Arbitrary runtime Dart font factors need another native mechanism. |
| Android shadow and elevation overlay | API 28+ outline shadow colors have a direct native setter. Shadow visibility still depends on native elevation and host clipping. MDC builds its surface overlay from the themed drawable. Flutter's explicit tint plus elevation formula is a separate paint contract. |
| Material indicator dimensions, item padding and label line limit | Capability 3 maps five logical lengths for the icon-top indicator and item padding, plus a maximum label line count, to existing MDC setters in both modes. API 24 and 37 measured live updates and clearing. Wide icon-start items keep their separate expanded indicator. The stock API 24 ellipsis behavior is documented. |
| Material icon gravity and remaining spacing | MDC exposes native icon gravity, font scaling, expanded indicator and label spacing setters. Expressive uses the pinned resources. Wider layout policies and their special widths have a separate admission boundary. |
| Arbitrary Material item background and native outline | MDC accepts a drawable or drawable resource for item background. Replacing it can alter the ripple fallback and focus ring. A bounded native use case needs independent investigation before admitting this as appearance. |
| UIKit tab behavior | Standalone and paired controllers have adaptive mode, iOS 26 scroll minimization and detached Search. iOS 27 prominence, modern bottom accessory and its verified legacy counterpart, paired persistent Search, and the bounded grouped paired projection have the existing capability boundaries. |
| UIKit visibility and ordering customization | Capability 14 adds stable, app-authored persistence IDs, native placement, hide permissions, default hiding, and optional paired group reordering. Both public bar modes passed hide, reset, programmatic selection and relaunch on regular iPadOS 27. The unauthored default still uses session identities. |
| UIKit iPad sidebar customization details | Capability 16 admits native pinned and sidebar-only placement in both modes and section visibility on an existing paired group. Real window resizing showed ordinary reachability and state retention in the compact strip. Native Edit/Done, relaunch, Reset and Back preserved authored routes. Subtitle, section/header presentation, actions, menus and drop handling have separate interaction contracts and are outside this slice. |
| UIKit route visibility and compact filtering | Controller visibility and `compactTabIdentifiers` are public. A route-scoped declaration needs presentation and viewport ownership checks through root and local Back. The grouped mapping already publishes its existing ordinary compact fallback. |
| UIKit appearance | App accent and unselected palette roles project scoped tint. System label fitting, prominence and sidebar appearance remain native. Legacy strip background, separator, title/icon states and badges have public appearance setters. Live fitting and clearance evidence is needed before admission. |
| UIKit badge tint | `NavigationBar.ios.badgeAppearance` explicitly styles the presented `UITabBarItem`. Public fixtures verified independent colors and clearing for the standalone strip on iOS 26.4 and 27 and the ordinary paired strip on iOS 26.4. The iOS 27 paired fixture and the modern standalone projection kept native paint. Search and the sidebar keep native paint. App error roles do not color UIKit badges. Earlier runtime rendering and spoken badge accessibility are open. |
| Flutter interaction and arbitrary widget differences | Flutter's transition duration, arbitrary icon widgets, arbitrary per-state icon metrics, indicator path painting, and label padding are separate from the available native controller APIs. |

[Current public reference](../NAVIGATION_BAR.md)
· [Appearance and customization proposal](../adr/0059-native-navigation-bar-appearance-and-customization.md)
· [Pinned MDC NavigationBarView](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/navigation/NavigationBarView.java)
· [Material navigation bar](https://m3.material.io/components/navigation-bar/overview)
· [Apple iPad customization](https://developer.apple.com/documentation/uikit/elevating-your-ipad-app-with-a-tab-bar-and-sidebar)
· [UIKit tab bar appearance](https://developer.apple.com/documentation/uikit/uitabbarappearance)
