import 'package:natively/natively.dart';

void main() => runApp(const NativeApp(home: MenuStylingPage()));

/// Runnable with updated Dart and native hosts (menu capability 4).
class MenuStylingPage extends StatefulWidget {
  const MenuStylingPage({super.key});

  @override
  State<MenuStylingPage> createState() => _MenuStylingPageState();
}

class _MenuStylingPageState extends State<MenuStylingPage> {
  bool styled = true;
  bool rtl = false;
  bool overflow = false;
  bool checked = false;
  int selections = 0;

  @override
  Widget build(BuildContext context) {
    final foreground = WidgetStateProperty<Color?>.fromMap({
      WidgetState.disabled: const Color(0xffef9a9a),
      WidgetState.any: Colors.red,
    });
    final iconColors = WidgetStateProperty<Color?>.fromMap({
      WidgetState.disabled: const Color(0xff81c784),
      WidgetState.any: const Color(0xff2457a6),
    });
    final rows = <Widget>[
      for (final index in [0, 1, 2, 3, 4])
        MenuItemButton(
          onPressed: index.isEven || overflow
              ? () => setState(() => selections++)
              : null,
          style: styled
              ? ButtonStyle(
                  foregroundColor: foreground,
                  iconColor: index >= 2 ? iconColors : null,
                )
              : null,
          leadingIcon: Icon.adaptive(
            material: Icons.person,
            sfSymbol: SFSymbols.person,
            color: styled && index == 4 ? const Color(0xff9c27b0) : null,
          ),
          child: Text(
            [
              'Red command',
              'Disabled red',
              'Blue override',
              'Disabled green',
              'Purple explicit',
            ][index],
          ),
        ),
    ];
    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Menu styling'),
          leading: _MenuTrigger(label: 'Leading menu', rows: rows),
          actions: [
            _MenuTrigger(label: 'Action avatar', rows: rows, avatar: true),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Text('Selections $selections; styled $styled; enabled $overflow'),
              _MenuTrigger(label: 'Body menu', rows: rows, bounded: true),
              _MenuTrigger(
                label: 'Body avatar',
                rows: rows,
                avatar: true,
                bounded: true,
              ),
              TextButton(
                onPressed: () => setState(() => styled = !styled),
                child: const Text('Toggle styling'),
              ),
              TextButton(
                onPressed: () => setState(() => rtl = !rtl),
                child: const Text('Toggle direction'),
              ),
              TextButton(
                onPressed: () => setState(() => overflow = !overflow),
                child: const Text('Toggle enabled'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuTrigger extends StatelessWidget {
  const _MenuTrigger({
    required this.label,
    required this.rows,
    this.avatar = false,
    this.bounded = false,
  });

  final String label;
  final List<Widget> rows;
  final bool avatar;
  final bool bounded;

  @override
  Widget build(BuildContext context) {
    final anchor = MenuAnchor(
      menuChildren: rows,
      builder: (context, controller, child) => IconButton(
        tooltip: label,
        onPressed: controller.open,
        icon: avatar
            ? const _LiveAvatar()
            : const Icon.adaptive(
                material: Icons.more_vert,
                sfSymbol: SFSymbols.ellipsis,
              ),
      ),
    );
    return bounded
        ? ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 56, maxHeight: 56),
            child: anchor,
          )
        : anchor;
  }
}

class _LiveAvatar extends StatefulWidget {
  const _LiveAvatar();

  @override
  State<_LiveAvatar> createState() => _LiveAvatarState();
}

class _LiveAvatarState extends State<_LiveAvatar> {
  @override
  Widget build(BuildContext context) => const ClipOval(
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: Color(0xff2457a6),
        shape: BoxShape.circle,
      ),
      child: SizedBox(
        width: 32,
        height: 32,
        child: Center(
          child: Text(
            'A',
            style: TextStyle(color: Color(0xffffffff), fontSize: 16),
          ),
        ),
      ),
    ),
  );
}
