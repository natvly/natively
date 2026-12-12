import 'package:natively/natively.dart';

final _router = Router(
  defaultLocation: '/',
  routes: [
    NativeRoute(path: '/', builder: (_, _) => const _Home()),
    NativeRoute(path: '/buttons', builder: (_, _) => const _Buttons()),
    NativeRoute(path: '/mixed', builder: (_, _) => const _MixedButtons()),
    NativeRoute(
      path: '/prominent',
      builder: (_, _) => const _ProminentButtons(),
    ),
    NativeRoute(path: '/primary', builder: (_, _) => const _PrimaryButtons()),
  ],
);

void main() => runApp(NativeApp.router(router: _router));

class _Home extends StatelessWidget {
  const _Home();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const AppBar(title: Text('Hosting home')),
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextButton(
            onPressed: () => Navigator.pushPath(context, '/buttons'),
            child: const Text('Open hosted buttons'),
          ),
          TextButton(
            onPressed: () => Navigator.pushPath(context, '/mixed'),
            child: const Text('Open mixed buttons'),
          ),
          TextButton(
            onPressed: () => Navigator.pushPath(context, '/prominent'),
            child: const Text('Open prominent buttons'),
          ),
          TextButton(
            onPressed: () => Navigator.pushPath(context, '/primary'),
            child: const Text('Open primary buttons'),
          ),
        ],
      ),
    ),
  );
}

class _Buttons extends StatefulWidget {
  const _Buttons();

  @override
  State<_Buttons> createState() => _ButtonsState();
}

class _ButtonsState extends State<_Buttons> {
  int variant = 0;
  int generation = 0;
  int leading = 0;
  int action = 0;
  int system = 0;
  final extras = List<int>.filled(4, 0);
  bool enabled = true;
  bool rtl = false;
  bool explicit = true;
  bool imply = true;
  bool overflow = false;
  bool styled = false;
  int barAppearance = 0;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Buttons'),
        automaticallyImplyLeading: imply,
        leading: explicit
            ? _HostedButton(
                key: const ValueKey('lead'),
                variant: variant,
                label: 'Lead $generation',
                styled: styled,
                barAppearance: barAppearance,
                onPressed: enabled
                    ? () => setState(() => leading += generation + 1)
                    : null,
              )
            : null,
        actions: [
          _HostedButton(
            key: const ValueKey('action'),
            variant: variant,
            label: 'Action $generation',
            styled: styled,
            barAppearance: barAppearance,
            onPressed: enabled
                ? () => setState(() => action += generation + 1)
                : null,
          ),
          if (overflow)
            for (var i = 0; i < 4; i++)
              TextButton(
                key: ValueKey('extra$i'),
                onPressed: enabled
                    ? () => setState(() => extras[i] += generation + 1)
                    : null,
                child: Text('Extra $i'),
              ),
          IconButton(
            tooltip: 'System Add',
            onPressed: () => setState(() => system++),
            icon: const Icon.adaptive(
              material: Icons.add,
              sfSymbol: SFSymbols.plus,
            ),
          ),
        ],
      ),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Counts $leading/$action/$system'),
            Text('Extras ${extras.join("/")}'),
            Text('Variant $variant generation $generation'),
            TextButton(
              onPressed: () => setState(() {
                variant = (variant + 1) % 7;
                generation = 0;
                leading = action = system = 0;
              }),
              child: const Text('Next variant'),
            ),
            TextButton(
              onPressed: () => setState(() => generation++),
              child: const Text('Update callback'),
            ),
            TextButton(
              onPressed: () => setState(() => enabled = !enabled),
              child: const Text('Toggle enabled'),
            ),
            TextButton(
              onPressed: () => setState(() => rtl = !rtl),
              child: const Text('Toggle RTL'),
            ),
            TextButton(
              onPressed: () => setState(() => explicit = !explicit),
              child: const Text('Toggle explicit'),
            ),
            TextButton(
              onPressed: () => setState(() => imply = !imply),
              child: const Text('Toggle implied'),
            ),
            TextButton(
              onPressed: () => setState(() => overflow = !overflow),
              child: const Text('Toggle overflow'),
            ),
            TextButton(
              onPressed: () => setState(() => styled = !styled),
              child: const Text('Toggle style'),
            ),
            TextButton(
              onPressed: () =>
                  setState(() => barAppearance = (barAppearance + 1) % 4),
              child: const Text('Next bar appearance'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Explicit pop'),
            ),
          ],
        ),
      ),
    ),
  );
}

class _HostedButton extends StatelessWidget {
  const _HostedButton({
    super.key,
    required this.variant,
    required this.label,
    required this.onPressed,
    required this.styled,
    this.barAppearance = 0,
  });

  final int variant;
  final String label;
  final void Function()? onPressed;
  final bool styled;
  final int barAppearance;

  @override
  Widget build(BuildContext context) {
    const image = Icon.adaptive(
      material: Icons.save,
      sfSymbol: SFSymbols.squareAndArrowDown,
    );
    final style = styled
        ? TextButton.styleFrom(foregroundColor: const Color(0xff993399))
        : null;
    final barStyle = switch (barAppearance) {
      1 => const IOSBarItemStyle.shared(),
      2 => const IOSBarItemStyle.standalone(),
      3 => const IOSBarItemStyle.prominent(fill: Color(0xff00af5a)),
      _ => null,
    };
    return switch (variant) {
      0 => Button(label: label, onPressed: onPressed),
      1 => TextButton(
        onPressed: onPressed,
        style: style,
        ios: styled
            ? const IOSButtonStyle(
                appearance: IOSButtonAppearance.prominentGlass,
                foregroundColor: Color(0xffffffff),
                backgroundColor: Color(0xff00af5a),
              )
            : null,
        child: Text(label),
      ),
      2 => TextButton.icon(
        onPressed: onPressed,
        style: style,
        ios: styled
            ? const IOSButtonStyle(foregroundColor: Color(0xff993399))
            : null,
        icon: image,
        label: Text(label),
      ),
      3 => IconButton(
        ios: barStyle,
        onPressed: onPressed,
        style: style,
        tooltip: label,
        icon: image,
      ),
      4 => IconButton.filled(
        ios: barStyle,
        onPressed: onPressed,
        tooltip: label,
        icon: image,
      ),
      5 => IconButton.filledTonal(
        ios: barStyle,
        onPressed: onPressed,
        tooltip: label,
        icon: image,
      ),
      _ => IconButton.outlined(
        ios: barStyle,
        onPressed: onPressed,
        tooltip: label,
        icon: image,
      ),
    };
  }
}

class _MixedButtons extends StatefulWidget {
  const _MixedButtons();

  @override
  State<_MixedButtons> createState() => _MixedButtonsState();
}

class _MixedButtonsState extends State<_MixedButtons> {
  bool styled = false;
  bool custom = true;
  bool rtl = false;
  int camera = 0;
  int add = 0;
  int prominent = 0;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Mixed'),
        actions: [
          IconButton(
            key: const ValueKey('camera'),
            tooltip: 'Camera',
            onPressed: () => setState(() => camera++),
            icon: const Icon.adaptive(
              material: Icons.camera,
              sfSymbol: SFSymbols.camera,
            ),
          ),
          if (custom)
            TextButton.icon(
              key: const ValueKey('add'),
              onPressed: () => setState(() => add++),
              ios: styled
                  ? const IOSButtonStyle(foregroundColor: Color(0xff993399))
                  : null,
              icon: const Icon.adaptive(
                material: Icons.add,
                sfSymbol: SFSymbols.plus,
              ),
              label: const Text('Add'),
            ),
          IconButton(
            key: const ValueKey('prominent'),
            tooltip: 'Prominent',
            ios: const IOSBarItemStyle.prominent(fill: Color(0xff00af5a)),
            onPressed: () => setState(() => prominent++),
            icon: const Icon.adaptive(
              material: Icons.add,
              sfSymbol: SFSymbols.plus,
            ),
          ),
        ],
      ),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Mixed counts $camera/$add/$prominent'),
            TextButton(
              onPressed: () => setState(() => styled = !styled),
              child: const Text('Toggle foreground'),
            ),
            TextButton(
              onPressed: () => setState(() => custom = !custom),
              child: const Text('Toggle custom'),
            ),
            TextButton(
              onPressed: () => setState(() => rtl = !rtl),
              child: const Text('Toggle mixed RTL'),
            ),
          ],
        ),
      ),
    ),
  );
}

class _ProminentButtons extends StatefulWidget {
  const _ProminentButtons();

  @override
  State<_ProminentButtons> createState() => _ProminentButtonsState();
}

class _ProminentButtonsState extends State<_ProminentButtons> {
  bool image = false;
  bool prominent = true;
  bool fill = false;
  bool foreground = false;
  bool enabled = true;
  bool rtl = false;
  int leading = 0;
  int action = 0;
  int system = 0;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Prominent text'),
        leading: _ProminentButton(
          key: const ValueKey('lead'),
          label: 'Lead',
          image: image,
          prominent: prominent,
          fill: fill,
          foreground: foreground,
          onPressed: enabled ? () => setState(() => leading++) : null,
        ),
        actions: [
          _ProminentButton(
            key: const ValueKey('action'),
            label: 'Add',
            image: image,
            prominent: prominent,
            fill: fill,
            foreground: foreground,
            onPressed: enabled ? () => setState(() => action++) : null,
          ),
          IconButton(
            tooltip: 'System',
            ios: const IOSBarItemStyle.prominent(fill: Color(0xff00af5a)),
            onPressed: () => setState(() => system++),
            icon: const Icon.adaptive(
              material: Icons.add,
              sfSymbol: SFSymbols.plus,
            ),
          ),
        ],
      ),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Prominent counts $leading/$action/$system'),
            Text(
              'Image $image prominent $prominent fill $fill foreground $foreground',
            ),
            TextButton(
              onPressed: () => setState(() => image = !image),
              child: const Text('Toggle image'),
            ),
            TextButton(
              onPressed: () => setState(() => prominent = !prominent),
              child: const Text('Toggle prominence'),
            ),
            TextButton(
              onPressed: () => setState(() => fill = !fill),
              child: const Text('Toggle fill'),
            ),
            TextButton(
              onPressed: () => setState(() => foreground = !foreground),
              child: const Text('Toggle text color'),
            ),
            TextButton(
              onPressed: () => setState(() => enabled = !enabled),
              child: const Text('Toggle enabled'),
            ),
            TextButton(
              onPressed: () => setState(() => rtl = !rtl),
              child: const Text('Toggle direction'),
            ),
          ],
        ),
      ),
    ),
  );
}

class _ProminentButton extends StatelessWidget {
  const _ProminentButton({
    super.key,
    required this.label,
    required this.image,
    required this.prominent,
    required this.fill,
    required this.foreground,
    required this.onPressed,
  });

  final String label;
  final bool image;
  final bool prominent;
  final bool fill;
  final bool foreground;
  final void Function()? onPressed;

  @override
  Widget build(BuildContext context) {
    final ios = prominent
        ? IOSBarItemStyle.prominent(fill: fill ? const Color(0xff00af5a) : null)
        : null;
    final text = Text(
      label,
      style: foreground ? const TextStyle(color: Color(0xff993399)) : null,
    );
    if (!image) return TextButton(onPressed: onPressed, ios: ios, child: text);
    return TextButton.icon(
      onPressed: onPressed,
      ios: ios,
      iconAlignment: IconAlignment.end,
      icon: Icon.adaptive(
        material: Icons.add,
        sfSymbol: SFSymbols.plus,
        color: foreground ? const Color(0xff993399) : null,
      ),
      label: text,
    );
  }
}

class _PrimaryButtons extends StatefulWidget {
  const _PrimaryButtons();

  @override
  State<_PrimaryButtons> createState() => _PrimaryButtonsState();
}

class _PrimaryButtonsState extends State<_PrimaryButtons> {
  bool primary = false;
  bool crowd = false;
  bool enabled = true;
  bool present = true;
  int generation = 0;
  int taps = 0;
  int longs = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Primary callbacks'),
      actions: [
        if (crowd)
          for (var i = 0; i < 5; i++)
            TextButton(
              key: ValueKey('filler$i'),
              onPressed: () {},
              child: Text('Filler $i'),
            ),
        if (present)
          TextButton(
            key: const ValueKey('primary-action'),
            onPressed: primary && enabled
                ? () => setState(() => taps += generation + 1)
                : null,
            onLongPress: enabled ? () => setState(() => longs++) : null,
            child: const Text('Press action'),
          ),
      ],
    ),
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Primary counts $taps/$longs generation $generation'),
          TextButton(
            onPressed: () => setState(() => primary = !primary),
            child: const Text('Toggle primary'),
          ),
          TextButton(
            onPressed: () => setState(() => generation++),
            child: const Text('Replace primary'),
          ),
          TextButton(
            onPressed: () => setState(() => crowd = !crowd),
            child: const Text('Toggle crowd'),
          ),
          TextButton(
            onPressed: () => setState(() => enabled = !enabled),
            child: const Text('Toggle enabled'),
          ),
          TextButton(
            onPressed: () => setState(() => present = !present),
            child: const Text('Toggle presence'),
          ),
        ],
      ),
    ),
  );
}
