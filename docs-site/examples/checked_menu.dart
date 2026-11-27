import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: CheckedMenuPage()));
}

class CheckedMenuPage extends StatefulWidget {
  const CheckedMenuPage({super.key});

  @override
  State<CheckedMenuPage> createState() => _CheckedMenuPageState();
}

class _CheckedMenuPageState extends State<CheckedMenuPage> {
  static const _useRichMenu = bool.fromEnvironment('RICH_MENUS');

  bool _pinned = false;
  String _order = 'Newest';

  void _togglePin() => setState(() => _pinned = !_pinned);

  void _reverseOrder() =>
      setState(() => _order = _order == 'Newest' ? 'Oldest' : 'Newest');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Library options'),

        actions: [
          if (_useRichMenu && MenuAnchor.isSupported(context))
            MenuAnchor(
              menuChildren: [
                CheckboxMenuButton(
                  value: _pinned,
                  onChanged: (value) =>
                      setState(() => _pinned = value ?? false),

                  child: const Text('Pin library'),
                ),

                SubmenuButton(
                  menuChildren: [
                    MenuItemButton(
                      onPressed: _reverseOrder,

                      child: const Text('Reverse order'),
                    ),
                  ],

                  child: const Text('Sort'),
                ),
              ],
              builder: (context, controller, child) {
                return TextButton(
                  onPressed: controller.open,
                  child: const Text('Options'),
                );
              },
            ),
        ],
      ),

      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 10,

          children: [
            Text(_pinned ? 'Pinned' : 'Not pinned'),

            Text('Sort: $_order'),

            TextButton(onPressed: _togglePin, child: const Text('Toggle pin')),

            TextButton(
              onPressed: _reverseOrder,
              child: const Text('Reverse order'),
            ),
          ],
        ),
      ),
    );
  }
}
