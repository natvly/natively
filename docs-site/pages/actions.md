Use a native button for an action people can take, a native menu for related commands, and a progress indicator with a status label for work in flight.

## Choose a labeled or icon action

Use `TextButton` when the label carries the meaning. Use `IconButton` with a tooltip for an icon-only action. `Icon.adaptive` lets you choose a Material icon and an SF Symbol for the same intent. Check that the symbol is available on your oldest iOS target. Set `onPressed` to null when the command is unavailable.

## Choose a native button variant

Use `FilledButton` for a primary action or `FilledButton.tonal` for a softer filled action. Use `OutlinedButton` for a bordered action and `ElevatedButton` for a raised action where the native platform distinguishes them. The icon forms are `FilledButton.icon`, `FilledButton.tonalIcon`, `OutlinedButton.icon`, and `ElevatedButton.icon`. Use a single-line `Text` label and `Icon.adaptive` for an icon on both platforms. Leave `icon` unset to show just the label.

Run the sample and tap **Save draft**. The state label updates and Save disables. The other actions remain available. Try Android and iOS in both appearances to see their native variants.

{{example:label_button_variants.dart}}

Android uses Material Expressive styles and their native elevation, shape and feedback. On iOS, `FilledButton` uses UIKit’s `.filled()` configuration, `FilledButton.tonal` uses `.tinted()`, and `OutlinedButton` and `ElevatedButton` both use `.bordered()`. Their icon constructors use the same defaults. UIKit controls the default stroke, shadow, and press feedback. Use `IOSButtonStyle` to select a different appearance, including glass on supported iOS versions. `ButtonStyle` supports the ordinary native button fields, including colors and padding. Rebuild the native app when adopting these widgets with an older host. Use these variants in ordinary widget layout and refer to the existing AppBar action guide for toolbar buttons. [Component themes](/theming/#apply-a-widgetstateproperty-to-a-button)

## Show progress and group related commands

The note screen disables **Save note** during a one-second operation and displays a status label beside a `CircularProgressIndicator`. After an `await`, it checks `mounted` before calling `setState`. The archive command lives in a `MenuAnchor` attached to the AppBar action. When the host cannot present the menu, the same command appears as a text button.

Replace `lib/main.dart` with the sample. Tap **Save note**, wait for the confirmation, then open **Note actions** and choose **Archive**. The sample demonstrates feedback and does not write a file.

{{example:note_actions.dart}}

## Check native menu and progress behavior

`MenuAnchor.isSupported(context)` checks availability of a flat text-action menu on the current host. A compatible iOS 16–17.3 host can use an action sheet for these commands. Checked actions, icons, submenus and styling require the richer menu path. Keep menu labels and enabled state in Dart. Native opening and closing can finish asynchronously. See [Native menus](/contracts/native-menus/) for capability details.

Use an indeterminate indicator when the duration is unknown. For known progress, include the fraction as text when its exact value matters. The iOS activity indicator uses an indeterminate appearance even when you supply a value. See [Circular progress](/contracts/circular-progress/) for supported options.

Next, [add a native search entry](/search/) or [style the same controls across screens](/theming/#style-a-component).

## Configure button size and appearance

Use `TextButton.icon` when a label still needs an icon. `IconAlignment` chooses leading or trailing placement relative to reading direction. Use `IconButton` when there is no visible text label and supply a tooltip. Make the button fit its available width. On Android, `ButtonStyle` and, where admitted, `MaterialTapTargetSize` and `VisualDensity` control Material fitting and touch target behavior. An `OutlinedBorder` such as `RoundedRectangleBorder` or `StadiumBorder` represents the supported native shape; check what the consuming control accepts.

Use `IOSButtonConfiguration` through the button's `ios` argument. `IOSButtonStyle` describes a native configuration with `IOSControlSize`, `IOSButtonAppearance`, optional `IOSButtonCornerStyle`, and `IOSButtonStateColors` for state-specific colors. UIKit resolves disabled, highlighted, selected and focused colors. A color override changes paint, while activation and selection still come from the owning control. Use fixed or dynamic corners when passing an explicit radius. The glass appearances use UIKit glass on iOS 26+. Earlier iOS maps standard and clear glass to plain, and prominent styles to filled. Android uses its Material appearance.

```dart
TextButton(
  onPressed: save,
  ios: const IOSButtonStyle(
    controlSize: IOSControlSize.medium,
    appearance: IOSButtonAppearance.filled,
  ),

  child: const Text('Save'),
)
```

Use `IOSBarItemStyle` only in the appropriate AppBar slot. Its shared, standalone, and prominent roles ask UIKit for toolbar placement and grouping behavior. General button styles and toolbar roles have different fitting and combinations. The `IOSIconButtonStyle`, `IOSIconButtonAppearance` and `IOSIconButtonConfiguration` exports are deprecated aliases. Use the corresponding `IOSButton` names. For reusable shared states, see [component themes](/theming/#apply-a-widgetstateproperty-to-a-button).

## Group toolbar actions and style standalone buttons

Run the track screen on a matching iOS 26+ host or current Android host. Use **Next track** and **Previous track** to move through the numbers. The first track disables Previous. Tap either Save action and check that both become disabled. On iOS, the two direction actions share a group and Save is prominent. Android uses its regular toolbar actions.

Give every trailing action a unique key. `IOSAppBarStyle.actionGroups` must cover all the actions in their displayed order with nonempty `IOSBarActionGroup`s. Keep a prominent or standalone `IOSBarItemStyle` in a group by itself. Omit explicit groups for an iOS target below 26. An ungrouped standalone toolbar item uses ordinary hosting on earlier iOS. A prominent system item can use its fill as glyph tint on older iOS.

The body button sets `TextButton.styleFrom` and an explicit `IOSButtonStyle` together. The iOS configuration chooses UIKit appearance and resolves its foreground and background. Android uses the local `ButtonStyle`. Use `ButtonStyle.minimumSize` and `tapTargetSize` when you also need different fitting or target sizes. Verify native press, focus and disabled appearance on each platform.

{{example:native_action_styles.dart}}

## Pair platform icons and provide a fallback

Use `Icon.adaptive` with an `Icons` name for Android and an `SFSymbols` name for iOS. The track sample uses the older `SFSymbols.bookmark`, paired with the Material `Icons.bookmark_add` action. Use that pair as a fallback choice if your intended symbol is newer than your minimum iOS. Check `SFSymbol.introducedIn` and choose an older constant in Dart before building the icon. An unavailable symbol is rejected by the native host. If you support multiple configurations, give the same command a text label or tooltip in each. The current app import has no symbol fallback parameter and cannot display Android font icons on iOS.
