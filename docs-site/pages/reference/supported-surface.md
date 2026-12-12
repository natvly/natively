## Check feature status

The application API in this checkout is experimental. Treat a documented example as a starting point for testing on the devices you support. Features can have different options or defaults on iOS and Android.

## Text and images

Use `TextField` for editing and `SelectableText` for read-only selection. Standalone forms, autofill groups and formatter types are unavailable from the main application import. See [Text input](/contracts/text-input/) for controllers and focus.

Use `Image` for static bundled assets and HTTP or HTTPS sources. File and memory providers are available to the separate `DecorationImage` API and are outside the standalone `Image` contract. Set an outer size to keep the layout steady while loading. See [Load text and images](/text-and-images/).

## Scrolling and keyboard

On supported iOS routes, an eligible vertical scroll view can participate in native navigation-bar behavior. A vertical view without an explicit controller can take that role by default. Use `primary: false` to opt out. An explicit controller cannot be combined with `primary: true`.

On scroll views that expose interactive keyboard dismissal, iOS lets users reverse the dismissal while dragging. Android dismisses the keyboard when the drag starts.

## Navigation and sheets

Use [navigation bars](/contracts/navigation-bar/) for tabs and [modal sheets](/contracts/native-sheets/) for a temporary choice or form. Check the available sheet sizes on your minimum OS. Physical-device iOS Universal Links with a production domain remain unverified.

Android can collapse a large `AppBar` over a supported scrolling tab. A tab that adds a layout wrapper around its page can use a static bar instead. Try the composition on the version of the SDK shipped with your app.

## Appearance

Test app colors, text sizes, and control styles on both platforms. Native controls may keep their default appearance for settings they do not expose. A numeric [circular progress value](/contracts/circular-progress/) displays determinate progress on Android. The iOS control continues to spin.

## Choose controls by task

| Task | Start with | Examples and limits |
| --- | --- | --- |
| Adapt a screen | `Scaffold`, `SafeArea`, `MediaQuery` | [Adaptive screens](/adaptive-layout/) |
| Browse a collection | `ListView`, `GridView`, `ScrollController` | [Lists and scrolling](/scrolling/) |
| Show or select text | `Text`, `SelectableText` | [Text and images](/text-and-images/#choose-display-text-or-selectable-text) |
| Edit text | `TextField`, `TextEditingController`, `FocusNode` | [Build a profile form](/forms/) |
| Display images | `Image`, `AssetImage`, `NetworkImage` | [Load a bundled image](/text-and-images/#load-a-bundled-image) |
| Add an action or menu | `TextButton`, `IconButton`, `MenuAnchor` | [Buttons, menus and progress](/actions/) |
| Show in-progress work | `CircularProgressIndicator` | [Show loading and commands](/actions/#show-progress-and-group-related-commands) |
| Filter results in an app bar | `AppBarSearch`, `AppBarSearchController` | [In-app search](/search/) |
| Switch app sections | `NavigationBar`, `IndexedStack`, `NavigationShell` | [Navigation tabs](/tabs/) |
