# Current icon and avatar MenuAnchor examples

Owner-approved experimental D1–D4 subset; admission acceptance is incomplete.
Pinned Flutter3.47.2 / Dart3.13.2. See [complete classifications](api-compatibility-review-2026-11-04/menu-anchor-surface.md) and [actual application fixture](implementation/application/main.dart.txt).

```dart
import 'package:natively/natively.dart';

class MenuExamples extends StatefulWidget {
  const MenuExamples({super.key});

  @override
  State<MenuExamples> createState() => _MenuExamplesState();
}

class _MenuExamplesState extends State<MenuExamples> {
  bool _showCompleted = false;
  bool _enabled = true;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Tasks'),
      actions: [
        MenuAnchor(
          menuChildren: [
            CheckboxMenuButton(
              key: const ValueKey('completed'),
              value: _showCompleted,
              onChanged: (value) => setState(() => _showCompleted = value!),
              child: const Text('Show Completed'),
            ),
            const MenuItemButton(onPressed: null, child: Text('Export…')),
          ],
          builder: (context, controller, child) => IconButton(
            tooltip: 'Task Options',
            onPressed: _enabled
                ? () {
                    if (controller.isOpen) {
                      controller.close();
                    } else {
                      controller.open();
                    }
                  }
                : null,
            icon: const Icon.adaptive(
              material: Icons.more_vert,
              sfSymbol: SFSymbols.ellipsis,
            ),
          ),
        ),
        _AccountMenuAction(enabled: _enabled),
        const IconButton(
          tooltip: 'Disabled ordinary action',
          onPressed: null,
          icon: Icon.adaptive(
            material: Icons.more_vert,
            sfSymbol: SFSymbols.ellipsis,
          ),
        ),
      ],
    ),
    body: TextButton(
      onPressed: () => setState(() => _enabled = !_enabled),
      child: const Text('Enable or disable both menu triggers'),
    ),
  );
}

class _AccountMenuAction extends StatelessWidget {
  const _AccountMenuAction({required this.enabled});

  final bool enabled;

  @override
  Widget build(BuildContext context) => MenuAnchor(
    menuChildren: [
      MenuItemButton(
        onPressed: () { /* Open profile in application state/navigation. */ },
        leadingIcon: const Icon.adaptive(
          material: Icons.person,
          sfSymbol: SFSymbols.person,
          color: Color(0xff6750a4),
        ),
        child: const Text('Profile'),
      ),
      MenuItemButton(
        onPressed: () { /* Application sign-out action. */ },
        child: const Text('Sign out'),
      ),
      const MenuItemButton(onPressed: null, child: Text('Manage team…')),
    ],
    builder: (context, controller, child) => IconButton(
      tooltip: 'Account options',
      onPressed: enabled ? controller.open : null,
      icon: const _Avatar(),
    ),
  );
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
          child: Text(
            'BE',
            semanticsLabel: '',
            style: TextStyle(color: Color(0xffffffff)),
          ),
        ),
      ),
    ),
  );
}
```

The avatar uses existing supported composition. An asset avatar can use the existing BoxDecoration.image / DecorationImage / AssetImage path with an application-registered asset; this example requires no new asset or unsupported Image widget. Empty avatar semantics avoid a second accessible label inside the native button.

`_enabled=false` disables the **whole native button**, including pointer, keyboard and accessibility primary activation; attaching MenuAnchor does not enable it. `MenuItemButton.onPressed=null` or `CheckboxMenuButton.onChanged=null` disables only that row. Programmatic open also respects whole-trigger enabled state. The callback may deliberately decline opening. No nativeMenu property exists on any ordinary button.

The checked value remains application-controlled. An open native menu may retain its snapshot; callback replacement uses current intent, and removed/disabled rows cannot activate stale callbacks. Use keys for semantic membership. Clearing menuChildren prevents opening and dismisses an active menu; later content does not reopen automatically.

Native placement, focus, accessible row state, scrolling, sizing, animation and dismissal stay platform-owned. Android visible menus are official Compose Expressive; automatic overflow remains AppCompat and can differ visually. An overflow trigger first invokes its ordinary callback and, if requested, anchors the application menu to the actual Toolbar. UIKit >=17.4 visible controls use native UIButton menus. Initial MenuAnchor availability is iOS17.4+:16–17.3 reports capability0 and requires an application alternative before construction. Only the separately approved automatic More source retains an edit-menu wrapper with **one additional native activation** to reach application rows. See [the current capability example](../../NATIVE_MENUS.md). close() dismisses the entire wrapper/menu. closeChildren() intentionally does not navigate that internal wrapper.

Controller isOpen/onOpen/onClose reflect asynchronous native observations, not immediate request state. Immediate reads can lag open/close; duplicate requests are harmless and requests during dismissal/another app menu/search are not queued. Retained controllers attach once and detach without dispose(). Controller replacement and teardown retire old callbacks/presentations.

Plain Text labels and supported leading Icon resource/direction/color are admitted. Omitted/cleared color restores native defaults; clearing uses a rebuilt Icon without color. Trigger styling retains its existing contract. No menu style/size API, grouping, arbitrary row widgets, tristate, closeOnActivate=false, custom positioning or full Flutter menu rendering is admitted. Unsupported combinations fail clearly, rather than silently dropping actions. Capability2 is required; applications must choose an explicit alternative on older hosts/unadmitted runtimes. Full classification, including named deferred subsystems, is in the linked audit.
