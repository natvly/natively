import 'dart:io';

import 'package:natively/natively.dart';

void main() => runApp(const NativeApp(home: _Contacts()));

class _Contacts extends StatefulWidget {
  const _Contacts();

  @override
  State<_Contacts> createState() => _ContactsState();
}

class _ContactsState extends State<_Contacts> {
  var _styled = true;
  var _subtitleSpacing = 0.0;
  var _separators = true;
  var _calls = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Contacts'),

        actions: [
          IconButton(
            tooltip: 'Toggle row style',
            onPressed: () => setState(() => _styled = !_styled),

            icon: const Icon.adaptive(
              material: Icons.text_fields,
              sfSymbol: SFSymbols.textformat,
            ),
          ),

          if (Platform.isIOS)
            IconButton(
              tooltip: 'Toggle separators',
              onPressed: () => setState(() => _separators = !_separators),

              icon: const Icon.adaptive(
                material: Icons.list,
                sfSymbol: SFSymbols.listBullet,
              ),
            ),

          if (Platform.isIOS)
            IconButton(
              tooltip: 'Change subtitle spacing',
              onPressed: () => setState(
                () => _subtitleSpacing = _subtitleSpacing == 0 ? 12 : 0,
              ),

              icon: const Icon.adaptive(
                material: Icons.format_line_spacing,
                sfSymbol: SFSymbols.arrowUpAndDownTextHorizontal,
              ),
            ),
        ],
      ),

      body: ListView(
        ios: IOSListViewStyle(showsSeparators: _separators),

        children: [
          ListTile(
            key: const ValueKey('amina'),
            minVerticalPadding: _styled ? 7 : null,
            minTileHeight: _styled ? 70 : null,
            ios: _styled
                ? IOSListTileStyle(
                    titleTextRole: IOSTextStyle.headline,
                    subtitleSpacing: _subtitleSpacing,
                  )
                : null,
            onTap: () => setState(() => _calls++),

            title: const Text('Amina Hassan'),

            subtitle: Text(_calls == 0 ? '080 3000 0001' : 'Calls $_calls'),

            leading: const _Avatar(),
          ),

          ListTile(
            key: const ValueKey('jordan'),
            minVerticalPadding: _styled ? 7 : null,
            minTileHeight: _styled ? 70 : null,

            title: Text(
              'Jordan Hale',
              style: _styled
                  ? const TextStyle(fontWeight: FontWeight.w600)
                  : null,
            ),

            subtitle: const Text('080 3000 0002'),

            leading: const _Avatar(),
          ),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 56,
      height: 56,

      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          image: DecorationImage(
            image: AssetImage('assets/composition_logo.png'),
            fit: BoxFit.cover,
          ),
        ),
      ),
    );
  }
}
