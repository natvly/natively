## Show a native menu

Give a `MenuAnchor` a visible trigger and a list of `MenuItemButton` actions. Use a `MenuController` to open the menu from the trigger. Make an action unavailable by giving it a null callback. For example, an **Archive** action can remain visible but disabled until a document is selected.

## Open a menu from the toolbar

Use `MenuAnchor.toolbar` in `AppBar.leading` or `AppBar.actions`. Provide `builder: (context, onPressed) => ...` and the menu rows. Return a button such as `IconButton.filledTonal` or `TextButton`. Pass `onPressed` directly to that button. The callback is null when `enabled` is false.

This Natively extension opens on tap and invokes the selected row's callback. On iOS with a compatible host, UIKit opens the actual toolbar item's menu. Android opens its native menu from the associated toolbar action. Use the ordinary `MenuAnchor` with a supported trigger for programmatic open and close or native lifecycle callbacks.

To migrate an earlier icon-only declaration, move `icon`, `tooltip`, `style`, and `ios` to an `IconButton` returned by `builder`. Keep `enabled` and `menuChildren` on `MenuAnchor.toolbar`.

On iOS, return an `IconButton` or a plain title-only `TextButton`. An iOS title trigger needs a current native host for a direct system menu. On Android, the builder also accepts the supported label variants, including `FilledButton.tonal` and buttons that display both a label and an icon.

## Choose a fallback

Call `MenuAnchor.isSupported(context)` when a menu is optional. If it returns false, offer the same actions on the screen or in a separate page.

On compatible iOS 16–17.3 apps, an action sheet can display flat, unstyled text actions. Use simple actions if you need that fallback. Icons, checkboxes, submenus, and row styling require a menu presentation that supports them. iOS and Android choose their own placement and drawing, so expect differences in alignment and appearance.

## Add checked actions and submenus

Use `CheckboxMenuButton` for a checked command. Supply a non-null `value` and persist the new value in app state in `onChanged`. Reopening shows the new check. Use `SubmenuButton.menuChildren` for nested commands. A submenu with no children is disabled. Menu rows take plain `Text` labels and admitted optional `Icon` resources. Activating a command dismisses the native menu.

The sample exposes the same commands in the page on every host. To show its rich AppBar menu on an admitted host, run with `natively run -d DEVICE_ID --dart-define=RICH_MENUS=true`. Default runs use ordinary page actions. `MenuAnchor.isSupported` checks flat menu support, so the flag opts in to testing features that need richer host support. Use a matching iOS 17.4+ or Android menu host and keep the simple path available for older iOS action sheets.

{{example:checked_menu.dart}}
