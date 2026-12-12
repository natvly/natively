import 'dart:io' show Platform, stdout;

import 'package:counter/form_page.dart';
import 'package:natively/natively.dart';
import 'package:natively_widgets/natively_widgets.dart';

ThemeData appTheme(Brightness brightness) {
  final dark = brightness == .dark;
  final accentColor = const Color(0xFF00AF5A);

  return ThemeData(
    brightness: brightness,

    backgroundColor: dark ? Colors.black : Colors.white,

    colorScheme: ColorScheme.fromSeed(
      brightness: brightness,
      seedColor: accentColor,

      primary: dark ? Colors.white : Colors.black,
      onPrimary: dark ? Colors.black : Colors.white,
    ) /* accentColor: accentColor */,
  );
}

final router = Router(
  debugLogDiagnostics: true,
  defaultLocation: '/',

  routes: [
    NativeRoute(path: '/', builder: (context, state) => const HomePage()),

    NativeRoute(path: '/new', builder: (context, state) => const FormPage()),

    NativeRoute(
      path: '/buttons',
      builder: (context, state) => const ButtonsPage(),
    ),

    NativeRoute(
      path: '/sheet',
      presentation: .sheet(
        android: AndroidSheetOptions(
          initialState: .expanded,
          fitToContents: false,
          expandedOffset: 1,
          draggableOnNestedScroll: true,
        ),
      ),
      builder: (context, state) => const SheetPage(),
    ),
  ],
);

void main() {
  runApp(
    NativeApp.router(
      darkTheme: appTheme(.dark),
      theme: appTheme(.light),

      router: router,
    ),
  );
}

// Original scroll probe: hue steps of 1/20, saturation 0.7, brightness 0.8.
const _rowColors = [
  Color(0xFFCC3D3D),
  Color(0xFFCC683D),
  Color(0xFFCC933D),
  Color(0xFFCCBE3D),
  Color(0xFFAFCC3D),
  Color(0xFF85CC3D),
  Color(0xFF5ACC3D),
  Color(0xFF3DCC4B),
  Color(0xFF3DCC76),
  Color(0xFF3DCCA1),
  Color(0xFF3DCCCC),
  Color(0xFF3DA1CC),
  Color(0xFF3D76CC),
  Color(0xFF3D4BCC),
  Color(0xFF5A3DCC),
  Color(0xFF853DCC),
  Color(0xFFAF3DCC),
  Color(0xFFCC3DBE),
  Color(0xFFCC3D93),
  Color(0xFFCC3D68),
];

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  _HomePageState createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final searchController = AppBarSearchController();
  int tabIndex = 3;

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: tabIndex,
        children: [
          const Center(child: const Text('Updates Tab')),
          const Center(child: const Text('Profile Tab')),
          const Center(child: const Text('Settings Tab')),

          Scaffold(
            appBar: AppBar(
              title: const Text('Chats'),
              subtitle: const Text('3 unread chats'),
              centerTitle: false,
              titleSize: Platform.isIOS ? .large : .standard,

              leading: MenuAnchor(
                menuChildren: [
                  MenuItemButton(
                    onPressed: () => stdout.writeln('Select chats pressed'),
                    child: const Text('Select chats'),
                    leadingIcon: const Icon.adaptive(
                      sfSymbol: SFSymbols.checkmarkCircle,
                      material: Icons.check_circle_outline,
                    ),
                  ),

                  MenuItemButton(
                    onPressed: () => stdout.writeln('Read all pressed'),
                    child: const Text('Read all'),
                    leadingIcon: const Icon.adaptive(
                      sfSymbol: SFSymbols.checkmarkBubble,
                      material: Icons.message_outlined,
                    ),
                  ),
                ],

                builder: (context, controller, child) {
                  return IconButton.filledTonal(
                    onPressed: () {
                      controller.open();
                      stdout.writeln(
                        controller.isOpen ? 'Menu Open' : 'Menu Close',
                      );
                    },
                    tooltip: 'Task options',

                    icon: const Icon.adaptive(
                      sfSymbol: SFSymbols.ellipsis,
                      material: Icons.more_horiz,
                    ),
                  );
                },
              ),

              actions: [
                IconButton.filledTonal(
                  onPressed: () => Navigator.pushPath(context, '/buttons'),
                  ios: const IOSBarItemStyle.standalone(),

                  icon: const Icon.adaptive(
                    sfSymbol: SFSymbols.cameraFill,
                    material: Icons.camera,
                  ),
                ),

                IconButton.filledTonal(
                  onPressed: () => Navigator.pushPath(context, '/sheet'),
                  ios: const IOSBarItemStyle.prominent(
                    fill: const Color(0xFF00AF5A),
                  ),

                  icon: const Icon.adaptive(
                    sfSymbol: SFSymbols.plus,
                    material: Icons.add,
                  ),
                ),
              ],
            ),

            body: Scrollbar(
              child: ListView.builder(
                itemCount: 1000,
                // padding: const .only(bottom: 20),

                itemBuilder: (context, index) {
                  final color = _rowColors[index % _rowColors.length];

                  return Container(
                    padding: const .symmetric(horizontal: 20, vertical: 20),
                    color: color,

                    child: SafeArea(
                      bottom: false,
                      top: false,

                      child: Row(
                        spacing: 20,
                        children: [
                          Container(
                            height: 120,
                            width: 120,

                            decoration: const BoxDecoration(
                              borderRadius: .all(.circular(20)),
                              image: const DecorationImage(
                                image: const AssetImage('assets/sitting 1.png'),
                                fit: .cover,
                              ),
                            ),
                          ),

                          Expanded(
                            child: Column(
                              crossAxisAlignment: .start,
                              children: [
                                Text(
                                  'Item $index',
                                  style: const TextStyle(
                                    color: Colors.black,
                                    fontSize: 30,
                                  ),
                                ),

                                const Text(
                                  'The information and actions in the app bar should be contextual and specific to a page, but can also include global product controls, such as search or notifications.',
                                  style: TextStyle(color: Colors.black),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),

          const Center(child: const Text('Search Tab')),
        ],
      ),

      bottomNavigationBar: NavigationBar(
        onDestinationSelected: (value) => setState(() => tabIndex = value),
        labelBehavior: .alwaysShow,
        selectedIndex: tabIndex,

        destinations: [
          const NavigationDestination(
            icon: Icon.adaptive(
              material: Icons.chat_bubble_outline,
              sfSymbol: SFSymbols.circleDashed,
            ),
            selectedIcon: Icon.adaptive(
              sfSymbol: SFSymbols.circleDashedInsetFill,
              material: Icons.chat_bubble,
            ),
            label: 'Updates',
            badge: '2',
          ),

          const NavigationDestination(
            icon: Icon.adaptive(
              material: Icons.phone_outlined,
              sfSymbol: SFSymbols.phone,
            ),
            selectedIcon: Icon.adaptive(
              sfSymbol: SFSymbols.phoneFill,
              material: Icons.phone,
            ),
            label: 'Calls',
          ),

          const NavigationDestination(
            icon: Icon.adaptive(
              material: Icons.person_3_outlined,
              sfSymbol: SFSymbols.person3,
            ),
            selectedIcon: Icon.adaptive(
              sfSymbol: SFSymbols.person3Fill,
              material: Icons.person_3,
            ),
            label: 'Communities',
          ),

          const NavigationDestination(
            icon: Icon.adaptive(
              sfSymbol: SFSymbols.bubbleLeftAndBubbleRight,
              material: Icons.chat_bubble_outline,
            ),
            selectedIcon: Icon.adaptive(
              sfSymbol: SFSymbols.bubbleLeftAndBubbleRightFill,
              material: Icons.chat_bubble,
            ),
            label: 'Chats',
          ),

          /*  NavigationDestination(
            icon: Icon.adaptive(
              sfSymbol: SFSymbols.magnifyingglass,
              material: Icons.search_outlined,
            ),
            selectedIcon: Icon.adaptive(
              sfSymbol: SFSymbols.magnifyingglassCircleFill,
              material: Icons.search,
            ),
            label: 'Search',
          ),
 */
          NavigationDestination.search(
            /*  icon: const Icon.adaptive(
              sfSymbol: SFSymbols.personCropCircle,
              material: Icons.person_outline,
            ),
            selectedIcon: const Icon.adaptive(
              sfSymbol: SFSymbols.personCropCircleFill,
              material: Icons.person,
            ), */
            icon: const Icon.adaptive(
              sfSymbol: SFSymbols.magnifyingglass,
              material: Icons.search_outlined,
            ),
            selectedIcon: const Icon.adaptive(
              sfSymbol: SFSymbols.magnifyingglassCircleFill,
              material: Icons.search,
            ),
            label: 'Search',
            search: AppBarSearch(
              controller: searchController,
              hintText: 'Search chats',
              resultsBuilder: (context, query) => SearchResults(query),
            ),
          ),
        ],
      ),
    );
  }
}

class SheetPage extends StatelessWidget {
  const SheetPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sheet'),
        titleSize: Platform.isIOS ? .large : .standard,

        leading: IconButton(
          onPressed: () => Navigator.pop(context),

          icon: Icon.adaptive(
            fontWeight: Platform.isIOS ? FontWeight.w600 : null,
            sfSymbol: SFSymbols.xmark,
            material: Icons.close,
          ),
        ),
      ),

      body: Scrollbar(
        child: ListView.separated(
          padding: const .all(20),
          itemCount: 20000,

          itemBuilder: (context, index) {
            return SafeArea(
              bottom: false,
              top: false,

              child: Row(
                spacing: 20,
                children: [
                  Container(
                    height: 120,
                    width: 120,

                    decoration: const BoxDecoration(
                      borderRadius: .all(.circular(20)),
                      image: const DecorationImage(
                        image: const AssetImage('assets/sitting 1.png'),
                        fit: .cover,
                      ),
                    ),
                  ),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: .start,
                      children: [
                        Text(
                          'Item $index',
                          style: const TextStyle(fontSize: 30),
                        ),
                        const Text(
                          'The information and actions in the app bar should be contextual and specific to a page, but can also include global product controls, such as search or notifications.',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },

          separatorBuilder: (context, index) => const SizedBox(height: 20),
        ),
      ),
    );
  }
}

class NewPage extends StatelessWidget {
  const NewPage({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        actions: [
          TextButton.icon(
            onPressed: () {},
            // ios: const IOSBarItemStyle.prominent(fill: Colors.red),
            label: const Text(
              'Add',
              style: TextStyle(fontSize: 18, fontWeight: .bold),
            ),
            icon: Icon.adaptive(
              fontWeight: Platform.isIOS ? .w600 : null,
              sfSymbol: SFSymbols.plus,
              material: Icons.add,
            ),
          ),
        ],
      ),

      body: Form(
        child: ListView(
          padding: const .all(20),
          children: [
            TextFormField(decoration: const InputDecoration(hintText: 'Email')),
          ],
        ),
      ),
    );
  }
}

class ButtonsPage extends StatelessWidget {
  const ButtonsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Buttons',

          style: Platform.isAndroid
              ? const TextStyle(fontWeight: .bold, fontSize: 20)
              : null,
        ),
        subtitle: const Text('Subtitle'),
        titleSize: .large,

        actions: [
          MenuAnchor(
            builder: (context, controller, child) => IconButton(
              onPressed: controller.open,
              icon: const _Avatar(),
              tooltip: 'Account',
            ),

            menuChildren: [
              MenuItemButton(
                onPressed: () {},

                leadingIcon: const Icon.adaptive(
                  sfSymbol: SFSymbols.person,
                  material: Icons.person,
                ),

                child: const Text('Profile Info'),
              ),

              MenuItemButton(
                onPressed: () {},

                leadingIcon: const Icon.adaptive(
                  sfSymbol: SFSymbols.gearshape,
                  material: Icons.settings,
                ),

                child: const Text('Settings'),
              ),

              MenuItemButton(
                onPressed: () {},
                destructive: true,
                leadingIcon: const Icon.adaptive(
                  material: Icons.delete,
                  sfSymbol: SFSymbols.trash,
                ),

                child: const Text('Delete'),
              ),
            ],
          ),
        ],
      ),

      body: SingleChildScrollView(
        padding: const .all(20),

        child: Column(
          crossAxisAlignment: .start,
          spacing: 20,

          children: [
            const Text(
              'Text Buttons',
              style: const TextStyle(fontSize: 20, fontWeight: .w600),
            ),
            Row(
              spacing: Platform.isIOS ? 20 : 10,
              mainAxisAlignment: .center,

              children: [
                TextButton(
                  onPressed: () {},

                  ios: const IOSButtonStyle(
                    controlSize: .large,
                    appearance: .glass,
                  ),

                  child: const Text('Text Button'),
                ),

                TextButton.icon(
                  onPressed: () {},

                  ios: const IOSButtonStyle(
                    controlSize: .large,
                    appearance: .glass,
                  ),

                  label: const Text('Text Button with Icon'),

                  icon: const Icon.adaptive(
                    sfSymbol: SFSymbols.plus,
                    material: Icons.add,
                  ),
                ),
              ],
            ),

            const Text(
              'Icon Buttons',
              style: const TextStyle(fontSize: 20, fontWeight: .w600),
            ),

            Row(
              spacing: Platform.isIOS ? 20 : 10,
              mainAxisAlignment: .center,

              children: [
                IconButton.filled(
                  onPressed: () {},
                  tooltip: 'Filled Button',

                  ios: const IOSButtonStyle(controlSize: .large),

                  icon: const Icon.adaptive(
                    sfSymbol: SFSymbols.line3Horizontal,
                    material: Icons.menu,
                  ),
                ),

                IconButton(
                  onPressed: () {},
                  tooltip: 'Normal Button',

                  ios: const IOSButtonStyle(controlSize: .large),

                  icon: const Icon.adaptive(
                    sfSymbol: SFSymbols.line3Horizontal,
                    material: Icons.menu,
                  ),
                ),

                IconButton.filledTonal(
                  onPressed: () {},
                  tooltip: 'Filled Tonal Button',

                  ios: const IOSButtonStyle(
                    cornerStyle: .capsule,
                    controlSize: .large,
                    appearance: .tinted,
                  ),

                  icon: const Icon.adaptive(
                    sfSymbol: SFSymbols.line3Horizontal,
                    material: Icons.menu,
                  ),
                ),

                IconButton.outlined(
                  onPressed: () {},
                  tooltip: 'Outlined Button',

                  ios: const IOSButtonStyle(
                    appearance: .bordered,
                    cornerStyle: .capsule,
                    controlSize: .large,
                  ),

                  icon: const Icon.adaptive(
                    sfSymbol: SFSymbols.line3Horizontal,
                    material: Icons.menu,
                  ),
                ),

                IconButton(
                  onPressed: () {},
                  tooltip: 'Plain Button',

                  ios: const IOSButtonStyle(
                    cornerStyle: .capsule,
                    controlSize: .large,
                    appearance: .plain,
                  ),

                  icon: const Icon.adaptive(
                    sfSymbol: SFSymbols.line3Horizontal,
                    material: Icons.menu,
                  ),
                ),
              ],
            ),

            const Text(
              'Menus',
              style: const TextStyle(fontSize: 20, fontWeight: .w600),
            ),

            Row(
              spacing: Platform.isIOS ? 20 : 10,
              mainAxisAlignment: .center,

              children: [
                MenuAnchor(
                  menuChildren: [
                    MenuItemButton(
                      onPressed: () {},
                      child: const Text('Select chats'),
                      leadingIcon: const Icon.adaptive(
                        sfSymbol: SFSymbols.checkmarkCircle,
                        material: Icons.check_circle_outline,
                      ),
                    ),

                    MenuItemButton(
                      onPressed: () {},
                      child: const Text('Read all'),
                      leadingIcon: const Icon.adaptive(
                        sfSymbol: SFSymbols.checkmarkBubble,
                        material: Icons.message_outlined,
                      ),
                    ),
                  ],
                  builder: (context, controller, child) {
                    return IconButton(
                      tooltip: 'Menu',
                      onPressed: () {
                        controller.open();
                        stdout.writeln(
                          !controller.isOpen
                              ? 'Menu Open'
                              : 'Menu Close ${controller.isOpen}',
                        );
                      },

                      ios: const IOSButtonStyle(controlSize: .large),

                      icon: const Icon.adaptive(
                        material: Icons.more_horiz,
                        sfSymbol: SFSymbols.ellipsis,
                      ),
                    );
                  },
                ),

                MenuAnchor(
                  menuChildren: [
                    MenuItemButton(
                      onPressed: () {},
                      child: const Text('Select chats'),
                      leadingIcon: const Icon.adaptive(
                        sfSymbol: SFSymbols.checkmarkCircle,
                        material: Icons.check_circle_outline,
                      ),
                    ),

                    MenuItemButton(
                      onPressed: () {},
                      child: const Text('Read all'),
                      leadingIcon: const Icon.adaptive(
                        sfSymbol: SFSymbols.checkmarkBubble,
                        material: Icons.message_outlined,
                      ),
                    ),

                    SubmenuButton(
                      menuChildren: [
                        MenuItemButton(
                          onPressed: () {},
                          child: const Text('Select chats'),
                          leadingIcon: const Icon.adaptive(
                            sfSymbol: SFSymbols.checkmarkCircle,
                            material: Icons.check_circle_outline,
                          ),
                        ),

                        MenuItemButton(
                          onPressed: () {},
                          child: const Text('Read all'),
                          leadingIcon: const Icon.adaptive(
                            sfSymbol: SFSymbols.checkmarkBubble,
                            material: Icons.message_outlined,
                          ),
                        ),
                      ],

                      leadingIcon: const Icon.adaptive(
                        material: Icons.more_horiz,
                        sfSymbol: SFSymbols.ellipsis,
                      ),

                      child: const Text('Submenu'),
                    ),
                  ],
                  builder: (context, controller, child) {
                    return TextButton(
                      onPressed: () => controller.open(),
                      ios: const IOSButtonStyle(
                        controlSize: .large,
                        appearance: .glass,
                      ),
                      child: const Text('Menu'),
                    );
                  },
                ),
              ],
            ),

            const Text(
              'Checkbox',
              style: const TextStyle(fontSize: 20, fontWeight: .w600),
            ),

            Row(
              spacing: Platform.isIOS ? 20 : 10,
              mainAxisAlignment: .center,

              children: [],
            ),

            Container(
              decoration: const BoxDecoration(
                image: DecorationImage(
                  image: AssetImage('assets/sitting 1.png'),
                  fit: .cover,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SearchResults extends StatefulWidget {
  const SearchResults(this.query, {super.key});

  final String query;

  @override
  State<SearchResults> createState() => _SearchResultsState();
}

class _SearchResultsState extends State<SearchResults> {
  final _lists = List.generate(
    100000,
    (index) => (
      color: _rowColors[index % _rowColors.length],
      assetImage: 'assets/sitting 1.png',
      title: 'Item $index',
    ),
  );
  late List<({Color color, String assetImage, String title})> filteredList;

  @override
  void initState() {
    super.initState();

    filteredList = _lists;
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final padding = MediaQuery.paddingOf(context);

    final query = widget.query.toLowerCase();

    filteredList = _lists
        .where((e) => e.title.toLowerCase().contains(query))
        .toList();

    if (filteredList.isEmpty) {
      return Scaffold(
        resizeToAvoidBottomInset: false,

        body: Center(
          child: Column(
            mainAxisSize: .min,
            children: [
              Text(
                'Nothing found for $query',
                style: const TextStyle(fontSize: 20),
              ),

              const Text('You can try something else you know'),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      resizeToAvoidBottomInset: false,

      body: Scrollbar(
        child: ListView.builder(
          // Doesn't work for placement .appBar, entry = .adaptive
          // padding: .only(bottom: viewInsets.bottom),
          /* padding: .only(
            // bottom: viewInsets.bottom + padding.bottom,

            // Doesn't work for placement .appBar, entry = .adaptive
            top: padding.top,
          ), */
          keyboardDismissBehavior: .onDrag,
          itemCount: filteredList.length,

          itemBuilder: (context, index) {
            final item = filteredList[index];

            return Container(
              padding: const .symmetric(horizontal: 20, vertical: 20),
              color: _rowColors[index % _rowColors.length],

              child: Row(
                spacing: 20,
                children: [
                  Container(
                    height: 120,
                    width: 120,

                    decoration: BoxDecoration(
                      borderRadius: const .all(.circular(20)),
                      image: DecorationImage(
                        image: AssetImage(item.assetImage),
                        fit: .cover,
                      ),
                    ),
                  ),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: .start,
                      children: [
                        Text(
                          item.title,
                          style: const TextStyle(
                            color: Colors.black,
                            fontSize: 30,
                          ),
                        ),
                        const Text(
                          'The information and actions in the app bar should be contextual and specific to a page, but can also include global product controls, such as search or notifications.',
                          style: const TextStyle(color: Colors.black),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar();

  @override
  Widget build(BuildContext context) => const SizedBox.square(
    dimension: 32,
    child: ClipOval(
      child: DecoratedBox(
        decoration: BoxDecoration(color: Color(0xff6750a4)),
        child: Center(
          child: Text('BE', style: TextStyle(color: Color(0xffffffff))),
        ),
      ),
    ),
  );
}

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key});

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisSize: .min,
      spacing: 10,

      children: [
        SizedBox(
          width: 40,
          height: 40,
          child: ClipOval(
            child: DecoratedBox(
              decoration: BoxDecoration(
                image: DecorationImage(
                  image: AssetImage('assets/smile-gb3f5a94c1_1280.jpg'),
                  fit: .cover,
                ),
              ),
            ),
          ),
        ),

        Column(
          crossAxisAlignment: .start,
          mainAxisAlignment: .center,
          children: [
            Text('Jenny', style: TextStyle(fontSize: 20)),
            Text('jenny@mail.com'),
          ],
        ),
      ],
    );
  }
}
