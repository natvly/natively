# Complete relevant API recheck — 6 November 2026

Flutter API verified: TextButton/TextButton.icon, all four IconButton constructors,
ButtonStyle and component themes, MenuItemButton, CheckboxMenuButton and
SubmenuButton declarations and relevant methods. Flutter baseline: **3.47.2 / Dart
3.13.2**, framework `d3b14c876900e553bc736ca19295fc09e3853e8e`, installed at
`/Users/binemmanuel/Projects/flutter-3.47.2-oracle`. No API admission is added by
these styling corrections. Destructive intent is a separate unapproved proposal.

The complete inventories below are reused with their current classifications;
this bounded recheck does not replace them with a requested-parameters-only audit.

| Surface | Complete baseline inventory and current status |
| --- | --- |
| TextButton / .icon | [Previous complete recheck](../api-audit.md): 12 / 13 constructor entries, inherited properties/methods and all 29 styleFrom arguments. Tooltip subsystem remains deferred; deprecated base iconAlignment is not admitted, while .icon iconAlignment is admitted. Flutter rendering facade is not admitted. |
| ButtonStyle | Same linked inventory: 25 fields; 17 admitted, mouseCursor/elevation deferred, six Flutter paint/animation/builder fields not admitted. All copyWith/merge/equality inputs follow admitted fields; interpolation and Flutter diagnostics remain deferred. |
| IconButton, .filled, .filledTonal, .outlined | [Current complete 26-entry inventory for each constructor](../../../API_FIDELITY.md#iconbutton--all-four-constructors-identical-26-entry-inventory). 23 admitted experimentally; splashRadius, splashColor and mouseCursor not admitted. No constructor field added/removed here. |
| IconButton.styleFrom | Same normative inventory: 26 entries, 19 admitted; shadowColor, surfaceTintColor, elevation, enabledMouseCursor, disabledMouseCursor, animationDuration, splashFactory not admitted. |
| IconButtonThemeData / IconButtonTheme | All public fields, construction, equality, hash, of, wrap and updateShouldNotify classified in the same normative section. lerp/diagnostics deferred. InheritedTheme capture remains deferred. **Existing unresolved compatibility gap:** ThemeData has no iconButtonTheme; nearest explicit IconButtonTheme works, but Flutter's ThemeData fallback is not implemented. This review does not approve that historical deviation or claim full theme compatibility. |
| MenuItemButton | [Full S1 audit](../../app_bar_native_menu_2026-11-03/menu-item-styling-2026-11-05/api-audit.md): all 17 baseline constructor entries/properties, public members, all 26 styleFrom inputs, ButtonStyle and all eight WidgetState values. Natively admits bounded native-row content and six Android projections; UIKit image tint only. MenuItemButton.styleFrom is not exposed. This correction adds no role/style property. |
| CheckboxMenuButton | [Complete 15-entry baseline audit](../../app_bar_native_menu_2026-11-03/api-compatibility-review-2026-11-04/baseline-audit.md): callback/value/native checked declaration admitted; **no style API currently exposed**. Missing style is not a dropped admitted override. No new style extension proposed here. |
| SubmenuButton | [Full 21-entry constructor and 26-entry styleFrom audit](../../app_bar_native_menu_2026-11-03/body-submenus-2026-11-04/api-audit.md): bounded recursive native branches; no style/styleFrom admission. Native branch appearance remains platform-owned; no silent extension. |
| Natively Button | Natively-specific key/label/onPressed/ios control, not Flutter's ButtonStyleButton. No invented ButtonStyle property. Shared native-host smoke/disabled/clearing coverage is appropriate; retained native tint clearing has a dedicated existing regression. |
| IOSButtonStyle / IOSBarItemStyle | Existing Natively extensions, full inventory and runtime mapping in ADR-0038. Accepted C1 content precedence applies. Native appearance/geometry isolation and explicit native state colors remain; no typography/destructive property invented. |

## Concrete new fidelity evidence

Pinned Flutter IconButton.build (`icon_button.dart` lines720–750) promotes the
local foregroundColor into local iconColor **before** merging component theme
style. Natively previously left local iconColor null, allowing the inherited icon
color to win. The existing `_localStyle` owner now performs that same promotion.
Four fresh rendered Flutter oracle tests exercise every constructor through local
foreground, local icon override, selected/disabled state, callback replacement,
clearing, theme fallback and retained Icon Element. The three previous TextButton
oracle cases still pass: seven total. Native controls retain native visuals.

Intentional deviations: UIKit and MDC own size/shape/feedback/native typography;
Natively does not reproduce Flutter Material painting. Composed avatars accept
explicit descendant decoration/Text styling, not projected whole-subtree button
foreground/textStyle. UIKit menu titles retain native colors; admitted image tint
uses public UIImage APIs. Native open menus may retain snapshots while current
callback/membership authority remains in Dart. Android automatic overflow remains
AppCompat and can differ from visible-button Expressive menus. Destructive intent
is a Natively extension, separately approved and implemented under DSTR1–DSTR3; see the adjacent destructive-action report.
