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
    final style = styled
        ? ButtonStyle(
            foregroundColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.disabled)
                  ? const Color(0xff888888)
                  : const Color(0xff8a1748),
            ),
            backgroundColor: const WidgetStatePropertyAll(Color(0xffffe0ee)),
            iconColor: const WidgetStatePropertyAll(Color(0xff2457a6)),
            iconSize: const WidgetStatePropertyAll(28),
            textStyle: const WidgetStatePropertyAll(
              TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            padding: const WidgetStatePropertyAll(
              EdgeInsetsDirectional.fromSTEB(24, 10, 12, 10),
            ),
          )
        : null;
    final rows = <Widget>[
      MenuItemButton(
        onPressed: () => setState(() => selections++),
        style: style,
        leadingIcon: const Icon.adaptive(
          material: Icons.person,
          sfSymbol: SFSymbols.person,
        ),
        child: const Text('Profile'),
      ),
      MenuItemButton(style: style, child: const Text('Disabled export')),
      CheckboxMenuButton(
        value: checked,
        onChanged: (value) => setState(() => checked = value!),
        child: const Text('Show completed'),
      ),
      SubmenuButton(
        menuChildren: [
          MenuItemButton(
            onPressed: () => setState(() => selections++),
            style: style,
            child: const Text('Nested profile'),
          ),
        ],
        child: const Text('More'),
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
            if (overflow)
              for (var index = 0; index < 7; index++)
                _MenuTrigger(label: 'Extra menu $index', rows: rows),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Text('Selections $selections; styled $styled'),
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
                child: const Text('Toggle overflow'),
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
