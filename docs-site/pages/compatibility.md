## Read the status labels

| Status | Meaning |
| --- | --- |
| **Supported** | The feature is available within its documented limits. |
| **Experimental** | You can use the feature within its documented limits. Its behavior or API can change. |
| **Unsupported** | The behavior is intentionally unavailable. |
| **Planned** | The project has specified the capability and implementation is pending. |

Check the [supported surface](/contracts/supported-surface/) to see which features are available and what limits apply. Use the [API reference](/api/) to look up signatures from `package:natively/natively.dart`.

## Match the SDK and hosts

This site describes the application package at version `{{application-version}}` in the current source checkout. Each generated app carries its own SDK copy. If an existing app behaves differently from these guides, check the SDK version and the CLI's `natively version` output. Update the app's Dart and native platform code together. See [SDK and tools](/contracts/toolchain/).

## Check OS-specific behavior

The generated native projects target iOS 15 and Android API 24 as their minimum OS versions. Feature availability and verification vary within that range.

| Feature | iOS | Android |
| --- | --- | --- |
| [Modal sheets](/contracts/native-sheets/) | System detents on iOS 15. Custom detents require iOS 16. On iOS 15, custom stops fall back to one native large stop. | Uses Material bottom-sheet states and options, including collapsed, expanded and half-expanded. |
| [Navigation bars](/contracts/navigation-bar/) | iOS 26 and later can overlay an eligible scroll body with the floating standalone bar. Earlier iOS uses a measured footer below the body. Paired UIKit features have their own version limits. | Uses Material BottomNavigationView. Selection highlight follows the committed Dart index. |
| [Scroll and keyboard](/contracts/supported-surface/#scrolling-and-keyboard) | On supported scroll views, dragging the keyboard down is reversible. | On supported scroll views, the interactive setting dismisses the keyboard when dragging begins. |
| [Menu styling](/contracts/native-menus/) | UIKit keeps native appearance except for the documented projections. | Material menu properties follow the documented subset. |

See [Move from Flutter](/contracts/compatibility/) before reusing widgets or packages. Test the resulting screens on the devices you support.
