import 'package:natively/natively.dart';

void main() => runApp(const NativeApp(home: ButtonStylingPage()));

class ButtonStylingPage extends StatefulWidget {
  const ButtonStylingPage({super.key});

  @override
  State<ButtonStylingPage> createState() => _ButtonStylingPageState();
}

class _ButtonStylingPageState extends State<ButtonStylingPage> {
  int mode = 0;
  int calls = 0;
  bool rtl = false;

  @override
  Widget build(BuildContext context) {
    final callback = mode == 3 ? null : () => setState(() => calls++);
    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Content styling'),
          leading: _StyledButton(label: 'L', mode: mode, onPressed: callback),
          actions: [_StyledButton(label: 'A', mode: mode, onPressed: callback)],
        ),
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Calls $calls; mode $mode'),
              _StyledButton(
                label: 'Font20',
                mode: mode,
                withIcon: false,
                onPressed: callback,
              ),
              _StyledButton(label: 'Plus20', mode: mode, onPressed: callback),
              _StyledButton(
                label: 'Red plus',
                mode: mode,
                nativeAppearance: false,
                onPressed: callback,
              ),
              _StyledButton(
                label: 'Override',
                mode: mode,
                independentIcon: true,
                onPressed: callback,
              ),
              _StyledButton(
                label: 'Children',
                mode: mode,
                childOverride: true,
                onPressed: callback,
              ),
              TextButton(
                onPressed: () => setState(() => mode = (mode + 1) % 4),
                child: const Text('Next style'),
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
}

class _StyledButton extends StatelessWidget {
  const _StyledButton({
    required this.label,
    required this.mode,
    this.withIcon = true,
    this.nativeAppearance = true,
    this.independentIcon = false,
    this.childOverride = false,
    this.onPressed,
  });

  final String label;
  final int mode;
  final bool withIcon;
  final bool nativeAppearance;
  final bool independentIcon;
  final bool childOverride;
  final void Function()? onPressed;

  @override
  Widget build(BuildContext context) {
    final style = mode == 2
        ? null
        : TextButton.styleFrom(
            textStyle: const TextStyle(fontSize: 20),
            foregroundColor: mode == 1 ? Colors.green : Colors.red,
            disabledForegroundColor: const Color(0xff888888),
            iconColor: independentIcon ? Colors.green : null,
            disabledIconColor: independentIcon ? Colors.green : null,
          );
    final ios = nativeAppearance
        ? const IOSButtonStyle(
            controlSize: IOSControlSize.large,
            appearance: IOSButtonAppearance.glass,
          )
        : null;
    final text = Text(
      label,
      style: childOverride && mode != 2
          ? const TextStyle(fontSize: 26, color: Color(0xff9c27b0))
          : null,
    );
    if (!withIcon) {
      return TextButton(
        onPressed: onPressed,
        ios: ios,
        style: style,
        child: text,
      );
    }
    return TextButton.icon(
      onPressed: onPressed,
      ios: ios,
      style: style,
      label: text,
      icon: Icon.adaptive(
        material: Icons.add,
        sfSymbol: SFSymbols.plus,
        color: childOverride && mode != 2 ? const Color(0xffff9800) : null,
      ),
    );
  }
}
