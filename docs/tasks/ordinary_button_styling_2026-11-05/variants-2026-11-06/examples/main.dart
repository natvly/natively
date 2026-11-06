import 'package:natively/natively.dart';

void main() => runApp(const NativeApp(home: _VariantPage()));

class _VariantPage extends StatefulWidget {
  const _VariantPage();

  @override
  State<_VariantPage> createState() => _VariantPageState();
}

class _VariantPageState extends State<_VariantPage> {
  int profile = 1;
  int mode = 0;
  int calls = 0;
  int tick = 0;
  bool rtl = false;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
    child: Scaffold(
      appBar: AppBar(
        title: Text('Variant $profile'),
        leading: _Subject(
          profile: profile,
          mode: mode,
          name: 'Leading menu',
          menu: true,
          onSelect: () => setState(() => calls++),
        ),
        actions: [
          _Subject(
            profile: profile,
            mode: mode,
            name: 'Action ordinary',
            onSelect: () => setState(() => calls++),
          ),
          _Subject(
            profile: profile,
            mode: mode,
            name: 'Action menu',
            menu: true,
            onSelect: () => setState(() => calls++),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Calls $calls; profile $profile; mode $mode; tick $tick'),
            Row(
              children: [
                _Subject(
                  profile: profile,
                  mode: mode,
                  name: 'Body ordinary',
                  onSelect: () => setState(() => calls++),
                ),
                _Subject(
                  profile: profile,
                  mode: mode,
                  name: 'Body menu',
                  menu: true,
                  onSelect: () => setState(() => calls++),
                ),
              ],
            ),
            Row(
              children: [
                _Subject(
                  profile: profile,
                  mode: mode,
                  name: 'Avatar ordinary',
                  avatar: true,
                  tick: tick,
                  onSelect: () => setState(() => calls++),
                ),
                _Subject(
                  profile: profile,
                  mode: mode,
                  name: 'Avatar menu',
                  avatar: true,
                  menu: true,
                  tick: tick,
                  onSelect: () => setState(() => calls++),
                ),
              ],
            ),
            TextButton(
              onPressed: () => setState(() => profile = profile % 4 + 1),
              child: const Text('Next variant'),
            ),
            TextButton(
              onPressed: () => setState(() => mode = (mode + 1) % 6),
              child: const Text('Next style'),
            ),
            TextButton(
              onPressed: () => setState(() => rtl = !rtl),
              child: const Text('Toggle direction'),
            ),
            TextButton(
              onPressed: () => setState(() => tick++),
              child: const Text('Update avatar'),
            ),
            SizedBox(
              width: 140,
              height: 44,
              child: Button(
                label: 'Natively Button',
                onPressed: mode == 4 ? null : () => setState(() => calls++),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Subject extends StatelessWidget {
  const _Subject({
    required this.profile,
    required this.mode,
    required this.name,
    required this.onSelect,
    this.menu = false,
    this.avatar = false,
    this.tick = 0,
  });

  final int profile;
  final int mode;
  final String name;
  final void Function() onSelect;
  final bool menu;
  final bool avatar;
  final int tick;

  @override
  Widget build(BuildContext context) {
    final local = avatar || mode == 0 || mode == 1 || mode == 5
        ? null
        : ButtonStyle(
            foregroundColor: WidgetStateProperty.fromMap({
              WidgetState.disabled: const Color(0xffef9a9a),
              WidgetState.any: Colors.red,
            }),
            iconColor: mode == 3
                ? const WidgetStatePropertyAll(Colors.blue)
                : null,
            iconSize: mode == 3 ? const WidgetStatePropertyAll(30) : null,
            padding: mode == 3
                ? const WidgetStatePropertyAll(EdgeInsets.all(10))
                : null,
            side: mode == 3
                ? const WidgetStatePropertyAll(
                    BorderSide(color: Colors.green, width: 2),
                  )
                : null,
          );
    return IconButtonTheme(
      data: IconButtonThemeData(
        style: !avatar && (mode == 1 || mode == 2)
            ? const ButtonStyle(iconColor: WidgetStatePropertyAll(Colors.green))
            : null,
      ),
      child: menu
          ? MenuAnchor(
              menuChildren: [
                MenuItemButton(
                  onPressed: onSelect,
                  child: Text('$name select'),
                ),
                const MenuItemButton(
                  onPressed: null,
                  child: Text('Disabled export'),
                ),
              ],
              builder: (context, controller, child) => _ProfileButton(
                profile: profile,
                name: name,
                mode: mode,
                avatar: avatar,
                tick: tick,
                style: local,
                onPressed: mode == 4 ? null : controller.open,
              ),
            )
          : _ProfileButton(
              profile: profile,
              name: name,
              mode: mode,
              avatar: avatar,
              tick: tick,
              style: local,
              onPressed: mode == 4 ? null : onSelect,
            ),
    );
  }
}

class _ProfileButton extends StatelessWidget {
  const _ProfileButton({
    required this.profile,
    required this.name,
    required this.mode,
    required this.avatar,
    required this.tick,
    required this.style,
    required this.onPressed,
  });

  final int profile;
  final String name;
  final int mode;
  final bool avatar;
  final int tick;
  final ButtonStyle? style;
  final void Function()? onPressed;

  @override
  Widget build(BuildContext context) {
    final icon = avatar
        ? _Avatar(tick: tick)
        : const Icon.adaptive(material: Icons.add, sfSymbol: SFSymbols.plus);
    final button = switch (profile) {
      1 => IconButton(
        tooltip: name,
        onPressed: onPressed,
        icon: icon,
        style: style,
      ),
      2 => IconButton.filled(
        tooltip: name,
        onPressed: onPressed,
        icon: icon,
        style: style,
      ),
      3 => IconButton.filledTonal(
        tooltip: name,
        onPressed: onPressed,
        icon: icon,
        style: style,
      ),
      _ => IconButton.outlined(
        tooltip: name,
        onPressed: onPressed,
        icon: icon,
        style: style,
      ),
    };
    return avatar ? SizedBox(width: 64, height: 64, child: button) : button;
  }
}

class _Avatar extends StatefulWidget {
  const _Avatar({required this.tick});

  final int tick;

  @override
  State<_Avatar> createState() => _AvatarState();
}

class _AvatarState extends State<_Avatar> {
  int updates = 0;

  @override
  void didUpdateWidget(covariant _Avatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.tick != oldWidget.tick) updates++;
  }

  @override
  Widget build(BuildContext context) => ClipOval(
    child: Container(
      width: 32,
      height: 32,
      color: Colors.blue,
      child: Center(
        child: Text(
          '$updates',
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
    ),
  );
}
