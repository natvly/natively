import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: _GroupedList()));
}

class _GroupedList extends StatefulWidget {
  const _GroupedList();

  @override
  State<_GroupedList> createState() => _GroupedListState();
}

class _GroupedListState extends State<_GroupedList> {
  String _preferencesNote = 'Changes sync across your devices.';
  String _supportNote = 'Find answers and app information.';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListView(
        children: [
          Section(
            header: const Text('Preferences'),
            footer: Text(_preferencesNote),

            children: [
              ListTile(
                onTap: () {
                  setState(() => _preferencesNote = 'Notifications opened.');
                },

                title: const Text('Notifications'),
                subtitle: const Text('Manage alerts'),
                leading: const Icon.adaptive(
                  material: Icons.notifications_outlined,
                  sfSymbol: SFSymbols.bell,
                ),
                trailing: IconButton(
                  onPressed: () {
                    setState(
                      () => _preferencesNote = 'Notification details opened.',
                    );
                  },

                  icon: const Icon.adaptive(
                    material: Icons.info_outline,
                    sfSymbol: SFSymbols.infoCircle,
                    semanticLabel: 'Notification details',
                  ),
                ),
              ),

              ListTile(
                onTap: () {
                  setState(() => _preferencesNote = 'Appearance opened.');
                },

                title: const Text('Appearance'),
                subtitle: const Text('System theme'),
                leading: const Icon.adaptive(
                  material: Icons.light_mode_outlined,
                  sfSymbol: SFSymbols.sunMax,
                ),
              ),

              const ListTile(
                enabled: false,

                title: Text('Privacy'),
                subtitle: Text('Device permissions'),
                leading: Icon.adaptive(
                  material: Icons.lock_outline,
                  sfSymbol: SFSymbols.lock,
                ),
              ),
            ],
          ),

          Section(
            header: const Text('Support'),
            footer: Text(_supportNote),

            children: [
              ListTile(
                onTap: () {
                  setState(() => _supportNote = 'Help Center opened.');
                },

                title: const Text('Help Center'),
                subtitle: const Text('Browse help topics'),
                leading: const Icon.adaptive(
                  material: Icons.help_outline,
                  sfSymbol: SFSymbols.questionmarkCircle,
                ),
              ),

              const ListTile(
                title: Text('About'),
                subtitle: Text('Version and licenses'),
                leading: Icon.adaptive(
                  material: Icons.info_outline,
                  sfSymbol: SFSymbols.infoCircle,
                ),
              ),
            ],
          ),

          const Section(
            header: Text('Empty group'),
            footer: Text('No rows yet.'),

            children: [],
          ),
        ],
      ),
    );
  }
}
