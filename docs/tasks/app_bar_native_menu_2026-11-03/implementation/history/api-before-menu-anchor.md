# Historical superseded record

Not the current API. Ordinary-button nativeMenu was rejected and removed. See current ADR-0047 and MenuAnchor examples.

# Icon and avatar native menu examples

Implemented experimental API under owner-approved ADR-0047. Both trigger forms
are exercised in the [actual application fixture](../application/main.dart.txt).
Complete pinned-baseline parameter classifications remain in [the API audit](../../api-audit.md).

```dart
import 'package:natively/natively.dart';
import 'package:natively_widgets/natively_widgets.dart';

class NativeMenuExamples extends StatefulWidget {
  const NativeMenuExamples({super.key});

  @override
  State<NativeMenuExamples> createState() => _NativeMenuExamplesState();
}

class _NativeMenuExamplesState extends State<NativeMenuExamples> {
  bool _showCompleted = false;
  bool _available = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Native Menus'),
        actions: [
          _IconMenuAction(
            showCompleted: _showCompleted,
            onToggleCompleted: () {
              setState(() => _showCompleted = !_showCompleted);
            },
          ),
          _AvatarMenuAction(
            available: _available,
            onSetAvailable: () => setState(() => _available = true),
            onSetBusy: () => setState(() => _available = false),
          ),
        ],
      ),
      body: Center(
        child: Text(
          'Completed: $_showCompleted; '
          'status: ${_available ? 'Available' : 'Busy'}',
        ),
      ),
    );
  }
}

class _IconMenuAction extends StatelessWidget {
  const _IconMenuAction({
    required this.showCompleted,
    required this.onToggleCompleted,
  });

  final bool showCompleted;
  final VoidCallback onToggleCompleted;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Task Options',
      onPressed: null,
      nativeMenu: NativeMenu(
        items: [
          NativeMenuItem(
            id: 'show-completed',
            label: 'Show Completed',
            checked: showCompleted,
            onSelected: onToggleCompleted,
          ),
          const NativeMenuItem(id: 'export', label: 'Export…', enabled: false),
        ],
      ),
      icon: const Icon.adaptive(
        material: Icons.more_vert,
        sfSymbol: SFSymbols.ellipsis,
      ),
    );
  }
}

class _AvatarMenuAction extends StatelessWidget {
  const _AvatarMenuAction({
    required this.available,
    required this.onSetAvailable,
    required this.onSetBusy,
  });

  final bool available;
  final VoidCallback onSetAvailable;
  final VoidCallback onSetBusy;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Account Status',
      onPressed: null,
      nativeMenu: NativeMenu(
        items: [
          NativeMenuItem(
            id: 'available',
            label: 'Available',
            checked: available,
            materialIcon: Icons.person,
            sfSymbol: SFSymbols.person,
            onSelected: onSetAvailable,
          ),
          NativeMenuItem(
            id: 'busy',
            label: 'Busy',
            checked: !available,
            materialIcon: Icons.account_circle,
            sfSymbol: SFSymbols.personCropCircle,
            onSelected: onSetBusy,
          ),
          const NativeMenuItem(
            id: 'manage-team',
            label: 'Manage Team…',
            materialIcon: Icons.settings,
            sfSymbol: SFSymbols.gearshape,
            enabled: false,
          ),
        ],
      ),
      icon: const _InitialsAvatar(),
    );
  }
}

class _InitialsAvatar extends StatelessWidget {
  const _InitialsAvatar();

  @override
  Widget build(BuildContext context) {
    return const SizedBox.square(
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
}
```
