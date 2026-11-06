import 'package:natively/natively.dart';

void main() => runApp(const NativeApp(home: _DeletePage()));

class _DeletePage extends StatefulWidget {
  const _DeletePage();

  @override
  State<_DeletePage> createState() => _DeletePageState();
}

class _DeletePageState extends State<_DeletePage> {
  int mode = 0;
  int calls = 0;
  int tick = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Destructive actions'),
      leading: _DeleteTrigger(
        name: 'Leading menu',
        mode: mode,
        onSelect: () => setState(() => calls++),
      ),
      actions: [
        _DeleteTrigger(
          name: 'Action avatar',
          avatar: true,
          tick: tick,
          mode: mode,
          onSelect: () => setState(() => calls++),
        ),
      ],
    ),
    body: SafeArea(
      child: Column(
        children: [
          Text('Selections $calls; mode $mode; tick $tick'),
          _DeleteTrigger(
            name: 'Body menu',
            mode: mode,
            onSelect: () => setState(() => calls++),
          ),
          SizedBox(
            width: 64,
            height: 64,
            child: _DeleteTrigger(
              name: 'Body avatar',
              avatar: true,
              tick: tick,
              mode: mode,
              onSelect: () => setState(() => calls++),
            ),
          ),
          TextButton(
            onPressed: () => setState(() => mode = (mode + 1) % 4),
            child: const Text('Next mode'),
          ),
          TextButton(
            onPressed: () => setState(() => tick++),
            child: const Text('Update avatar'),
          ),
          const Text(
            'Modes: 0 ordinary; 1 destructive; 2 explicit colors; 3 cleared',
          ),
        ],
      ),
    ),
  );
}

class _DeleteTrigger extends StatelessWidget {
  const _DeleteTrigger({
    required this.name,
    required this.mode,
    required this.onSelect,
    this.avatar = false,
    this.tick = 0,
  });

  final String name;
  final int mode;
  final void Function() onSelect;
  final bool avatar;
  final int tick;

  @override
  Widget build(BuildContext context) => MenuAnchor(
    menuChildren: [
      MenuItemButton(
        destructive: mode == 1 || mode == 2,
        onPressed: onSelect,
        leadingIcon: const Icon.adaptive(
          material: Icons.delete,
          sfSymbol: SFSymbols.trash,
        ),
        child: const Text('Delete'),
      ),
      MenuItemButton(
        destructive: mode == 1 || mode == 2,
        leadingIcon: const Icon.adaptive(
          material: Icons.delete,
          sfSymbol: SFSymbols.trash,
        ),
        child: const Text('Disabled delete'),
      ),
      MenuItemButton(
        destructive: mode == 1 || mode == 2,
        style: mode == 2
            ? ButtonStyle(
                foregroundColor: WidgetStateProperty.fromMap({
                  WidgetState.disabled: const Color(0xffef9a9a),
                  WidgetState.any: Colors.red,
                }),
                iconColor: WidgetStateProperty.fromMap({
                  WidgetState.disabled: const Color(0xff81c784),
                  WidgetState.any: const Color(0xff2457a6),
                }),
              )
            : null,
        onPressed: onSelect,
        leadingIcon: const Icon.adaptive(
          material: Icons.delete,
          sfSymbol: SFSymbols.trash,
        ),
        child: const Text('Styled delete'),
      ),
      MenuItemButton(
        destructive: mode == 1 || mode == 2,
        style: mode == 2
            ? ButtonStyle(
                foregroundColor: WidgetStateProperty.fromMap({
                  WidgetState.disabled: const Color(0xffef9a9a),
                  WidgetState.any: Colors.red,
                }),
                iconColor: WidgetStateProperty.fromMap({
                  WidgetState.disabled: const Color(0xff81c784),
                  WidgetState.any: const Color(0xff2457a6),
                }),
              )
            : null,
        leadingIcon: const Icon.adaptive(
          material: Icons.delete,
          sfSymbol: SFSymbols.trash,
        ),
        child: const Text('Disabled styled'),
      ),
      MenuItemButton(
        destructive: mode == 1 || mode == 2,
        onPressed: onSelect,
        style: mode == 2
            ? const ButtonStyle(
                foregroundColor: WidgetStatePropertyAll(Colors.red),
                iconColor: WidgetStatePropertyAll(Colors.green),
              )
            : null,
        leadingIcon: Icon.adaptive(
          material: Icons.delete,
          sfSymbol: SFSymbols.trash,
          color: mode == 2 ? const Color(0xff9c27b0) : null,
        ),
        child: const Text('Explicit icon'),
      ),
      SubmenuButton(
        menuChildren: [
          MenuItemButton(
            destructive: mode == 1 || mode == 2,
            onPressed: onSelect,
            leadingIcon: const Icon.adaptive(
              material: Icons.delete,
              sfSymbol: SFSymbols.trash,
            ),
            child: const Text('Nested delete'),
          ),
        ],
        child: const Text('More'),
      ),
    ],
    builder: (context, controller, child) => IconButton(
      tooltip: name,
      onPressed: controller.open,
      icon: avatar
          ? ClipOval(
              child: Container(
                width: 32,
                height: 32,
                color: const Color(0xff2457a6),
                child: Center(
                  child: Text(
                    '$tick',
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ),
            )
          : const Icon.adaptive(
              material: Icons.more_vert,
              sfSymbol: SFSymbols.ellipsis,
            ),
    ),
  );
}
