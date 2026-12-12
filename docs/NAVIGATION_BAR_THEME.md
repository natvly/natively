# Navigation bar theme

Set `ThemeData.navigationBarTheme` once for the standalone and paired
navigation bars in an app. `NavigationBarBadgeAppearance` applies the same
badge colors to Material and to supported UIKit tab bar items. UIKit's
existing surface and separator options are available through
`IOSNavigationBarThemeData`.

```dart
import 'package:natively/natively.dart';

void main() {
  runApp(
    const NativeApp(
      theme: ThemeData(
        brightness: Brightness.light,
        navigationBarTheme: NavigationBarThemeData(
          badgeAppearance: NavigationBarBadgeAppearance(
            backgroundColor: Color(0xff075e52),
            foregroundColor: Color(0xffffffff),
          ),
          ios: IOSNavigationBarThemeData(
            standardAppearance: IOSNavigationBarAppearance(
              backgroundColor: Color(0xfffafaf9),
              separatorColor: Color(0xffdadad8),
            ),
            scrollEdgeAppearance: IOSNavigationBarAppearance(
              separatorColor: Color(0xffdadad8),
            ),
          ),
        ),
      ),

      home: MailTabs(),
    ),
  );
}

class MailTabs extends StatefulWidget {
  const MailTabs({super.key});

  @override
  State<MailTabs> createState() => _MailTabsState();
}

class _MailTabsState extends State<MailTabs> {
  int selected = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: selected,

        children: const [
          Center(child: Text('Inbox')),

          Center(child: Text('Saved mail')),
        ],
      ),

      bottomNavigationBar: NavigationBar(
        selectedIndex: selected,
        onDestinationSelected: (index) => setState(() => selected = index),

        destinations: const [
          NavigationDestination(
            label: 'Inbox',
            badge: '8',
            icon: Icon.adaptive(
              material: Icons.inbox,
              sfSymbol: SFSymbols.tray,
            ),
          ),

          NavigationDestination(
            label: 'Saved',
            badge: '',
            icon: Icon.adaptive(
              material: Icons.bookmark,
              sfSymbol: SFSymbols.bookmark,
            ),
          ),
        ],
      ),
    );
  }
}
```

The nearest `NavigationBarTheme` replaces the application component theme
as a complete value. An empty scope uses component defaults. Removing the
scope restores application lookup.

On iOS, each non-null `IOSNavigationBarOptions.badgeAppearance`,
`standardAppearance`, or `scrollEdgeAppearance` replaces the corresponding
theme value as a whole. A partial value uses the platform default for its
omitted channel. An explicitly empty value requests defaults for that
appearance. `IOSNavigationBarBadgeAppearance` remains an alias for
`NavigationBarBadgeAppearance`.

On Android, each omitted badge channel uses the existing semantic palette
role (`error` for the background, `onError` for text) or the native Material
default. Explicit badge colors leave those palette roles unchanged. An
empty badge string is a dot and uses only the background color.

Hosts with the UIKit badge capability paint supported `UITabBarItem`
strips. On iPhone with iOS 27 or later, this includes the ordinary
automatic standalone strip with a native bottom accessory or scroll
minimization when UIKit presents the matching pane items. Search,
the sidebar and paired modern tabs retain system badge colors.
Standard surface and separator paint apply
on a supported visible bottom bar on iOS 18. Scroll-edge paint applies
in the supported paired composition. Android badge paint requires
navigation options capability 6. Older hosts retain their existing
appearance. Selection, minimization, Search, and sidebar behavior remain
per-bar options.

Construct a new theme with a field omitted to clear it. `copyWith`
retains the current value for a null argument.
[Theme decision](adr/0060-navigation-bar-application-theme.md).


### Selected iOS destination

Set `IOSNavigationBarThemeData.selectedItemColor` to tint the selected native
tab icon and label independently of the application accent. Use different
values in the light and dark themes. Omitting the override restores the
bar’s inherited tint. Template icons follow the tint. Original-color artwork
retains its own colors.
