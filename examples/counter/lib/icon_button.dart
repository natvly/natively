import 'dart:io' show Platform;
import 'dart:math';

import 'package:natively/natively.dart';

final router = Router(
  defaultLocation: '/',

  routes: [
    NativeRoute(path: '/', builder: (context, state) => const HomePage()),

    NativeRoute(
      path: '/sheet',
      presentation: .sheet,
      builder: (context, state) => const SheetPage(),
    ),
  ],
);

void main() {
  runApp(NativeApp.router(router: router));
}

// final controller = ScrollController();

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chats'),
        titleSize: .large,

        leading: IconButton(
          onPressed: () {
            // controller.jumpTo(196);
          },
          icon: Icon.adaptive(
            fontWeight: Platform.isIOS ? .w600 : null,
            sfSymbol: SFSymbols.ellipsis,
            material: Icons.filter,
          ),
        ),

        actions: [
          IconButton(
            onPressed: () {},
            icon: Icon.adaptive(
              fontWeight: Platform.isIOS ? .w600 : null,
              sfSymbol: SFSymbols.cameraFill,
              material: Icons.camera,
            ),
          ),

          IconButton(
            onPressed: () => Navigator.pushPath(context, '/sheet'),
            ios: const IOSBarItemStyle.prominent(fill: Color(0xFF00AF5A)),

            icon: Icon.adaptive(
              fontWeight: Platform.isIOS ? .w600 : null,
              sfSymbol: SFSymbols.plus,
              material: Icons.add,
            ),
          ),
        ],
      ),

      body: Scrollbar(
        child: SafeArea(
          bottom: false,
          top: false,

          child: ListView.builder(
            // controller: controller,
            itemCount: 100000,

            itemBuilder: (context, index) {
              final color = Color(
                0xFF000000 | Random(index).nextInt(0x01000000),
              );
              return Container(
                key: ValueKey('Item $index'),
                padding: const .symmetric(horizontal: 20, vertical: 40),
                child: Text(
                  'Item $index',
                  style: const TextStyle(fontSize: 30),
                ),
                color: color,
              );
            },

            // separatorBuilder: (context, index) => const SizedBox(height: 10),
          ),
        ),
      ),
    );
  }
}

class SheetPage extends StatelessWidget {
  const SheetPage({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sheet'),

        actions: [
          IconButton(
            onPressed: () => Navigator.pop(context),

            icon: Icon.adaptive(
              fontWeight: Platform.isIOS ? FontWeight.w600 : null,
              sfSymbol: SFSymbols.xmark,
              material: Icons.close,
            ),
          ),
        ],
      ),

      body: ListView(
        padding: const .all(20),
        children: [
          const Text('''
Fixed all three findings.
Changed

- Grouping, sharing and explicit glass appearances now reject iOS below 26 in Dart, naming the setting, requirement and device version.
- Partition and singleton rules validate on both platforms. Valid configuration leaves Android’s native output unchanged.
- Added value equality and hashing to all three types.
- Updated ADR-0038, SUPPORTED_SURFACE and API_FIDELITY.
Verification
- Widgets: 889 passed.
- Natively: 107 passed.
- iOS: 141 tests, one skipped, zero failures.
- Android: 204 passed, including 90 host tests, using Java 17.
- Analysis and diff checks clean; no XCTest clones remain.
Still open

Older-iOS behavior was tested through simulated host contexts, not older simulator runtimes.
Existing abstractions inspected: AppBar configuration, button configuration and measurement context. These were extended without new public abstractions or ABI changes. The existing Flutter 3.47.2 API audit remains unchanged; these are intentional Natively extensions.
Unrelated changes preserved. Nothing staged, committed or pushed; Phase 15 remains incomplete.

'''),
        ],
      ),
    );
  }
}
