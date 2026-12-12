## Start with Dart code

Reuse Dart code and packages that do not depend on Flutter. Import widget APIs from `package:natively/natively.dart` in the new app. Check familiar type and parameter names in the [application API reference](/api/).

## Check UI dependencies

Move one screen at a time. For a screen that uses `Column`, `Text`, and `TextButton`, start by checking the [layout examples](/contracts/layout/) and the available button settings. Recheck appearance and interaction on both operating systems because the app uses their controls.

A Flutter widget, plugin, or custom renderer needs separate support to run here. Check [feature availability](/contracts/supported-surface/) before relying on a Flutter-specific feature or package.
