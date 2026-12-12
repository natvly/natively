import 'package:natively/natively.dart';

class MainShell extends StatelessWidget {
  const MainShell(this.shell, {super.key});

  final NavigationShell shell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: shell,

      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: shell.goBranch,

        destinations: const [
          NavigationDestination(
            icon: Icon.adaptive(
              material: Icons.chat_bubble,
              sfSymbol: SFSymbols.circleDashed,
            ),
            label: 'Chats',
          ),

          NavigationDestination(
            icon: Icon.adaptive(
              sfSymbol: SFSymbols.phone,
              material: Icons.phone,
            ),
            label: 'Calls',
          ),

          NavigationDestination(
            icon: Icon.adaptive(
              sfSymbol: SFSymbols.person3,
              material: Icons.person_3,
            ),
            label: 'Communities',
          ),

          NavigationDestination(
            icon: Icon.adaptive(
              material: Icons.chat_bubble,
              sfSymbol: SFSymbols.bubbleLeftAndBubbleRight,
            ),
            label: 'Chats',
          ),

          NavigationDestination(
            icon: Icon.adaptive(
              material: Icons.person,
              sfSymbol: SFSymbols.personCropCircleFill,
            ),
            label: 'You',
          ),
        ],
      ),
    );
  }
}
