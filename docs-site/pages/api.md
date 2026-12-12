## Application library

Import `package:natively/natively.dart` in your app. Open the generated reference for signatures and API documentation, or search this site for a name such as `NativeApp`, `RouterDriver` or `ListView.builder`.

{{api}}

## Find a starting point

Open [Find usage by API name](/contracts/api-usage/) for examples and platform behavior. Search for an exact API name and choose its **Usage** result.

| Task | API |
| --- | --- |
| Start the app | {{symbol:runApp}}, {{symbol:NativeApp}} |
| Compose a screen | {{symbol:Scaffold}}, {{symbol:AppBar}}, {{symbol:SafeArea}} |
| Manage state | {{symbol:StatefulWidget}}, {{symbol:State}}, {{symbol:ValueKey}} |
| Lay out scrolling content | {{symbol:ListView}}, {{symbol:GridView}}, {{symbol:ScrollController}} |
| Edit text | {{symbol:TextField}}, {{symbol:TextEditingController}}, {{symbol:FocusNode}} |
| Add an action | {{symbol:TextButton}}, {{symbol:IconButton}} |
| Navigate and present | {{symbol:Navigator}}, {{symbol:NativePageRoute}}, {{symbol:Router}}, {{symbol:NavigationPresentation}} |
| Theme the app | {{symbol:ThemeData}}, {{symbol:Theme}}, {{symbol:ColorScheme}} |

## Check feature availability

The generic {{symbol:Button}} is still exported and is planned for removal. Use `TextButton` for text actions and `IconButton` for icon-only actions in new code.

See [Feature availability](/contracts/supported-surface/) for platform limits and [CLI commands](/contracts/cli/) for creating, running, and building apps.
