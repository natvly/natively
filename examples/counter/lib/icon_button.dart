import 'dart:io' show Platform, stdout;

import 'package:counter/form_page.dart';
import 'package:natively/natively.dart';
import 'package:natively_widgets/natively_widgets.dart';

final router = Router(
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
      presentation: .sheet(),
      builder: (context, state) => const SheetPage(),
    ),
  ],
);

void main() {
  runApp(NativeApp.router(router: router));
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

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,

      appBar: AppBar(
        title: const Text('Chats'),
        subtitle: const Text('3 unread chats'),
        centerTitle: false,
        titleSize: .large,

        /* actions: [
          IconButton(
            ios: const IOSBarItemStyle.prominent(),
            icon: const Icon.adaptive(
              material: Icons.arrow_upward,
              sfSymbol: SFSymbols.arrowUp,
            ),
            onPressed: () {},
          ),
        ], */

        /*  search: AppBarSearch(
          resultsBuilder: (context, query) => SearchResults(query),
          placement: Platform.isAndroid ? .appBar : .automatic,
          hintText: 'Search for anything',
          controller: searchController,
          retainResultsOnClose: true,
        ), */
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
                stdout.writeln(controller.isOpen ? 'Menu Open' : 'Menu Close');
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
            ios: const IOSBarItemStyle.prominent(fill: const Color(0xFF00AF5A)),

            icon: const Icon.adaptive(
              sfSymbol: SFSymbols.plus,
              material: Icons.add,
            ),
          ),
        ],
      ),

      body: Scrollbar(
        child: ListView.builder(
          itemCount: 100000,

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
                              fontSize: 30,
                              color: Colors.black,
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
    );
  }
}

class SheetPage extends StatelessWidget {
  const SheetPage({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.brightnessOf(context) == .dark;

    return Scaffold(
      backgroundColor: isDark ? Colors.black : Colors.white,

      appBar: AppBar(
        title: const Text('Sheet'),
        titleSize: .large,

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
    50,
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

    return Scaffold(
      resizeToAvoidBottomInset: false,

      body: Scrollbar(
        child: ListView.builder(
          // Doesn't work for placement .appBar, entry = .adaptive
          // padding: .only(bottom: viewInsets.bottom),
          padding: .only(
            bottom: viewInsets.bottom + padding.bottom,

            // Doesn't work for placement .appBar, entry = .adaptive
            top: padding.top,
          ),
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
