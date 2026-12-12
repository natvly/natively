import 'package:natively/natively.dart';

class NewChatSheet extends StatelessWidget {
  const NewChatSheet({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('New chat'),

        actions: [
          IconButton(
            onPressed: Navigator.of(context).pop,

            icon: const Icon.adaptive(
              sfSymbol: SFSymbols.xmark,
              material: Icons.close,
              fontWeight: .w400,
              size: 22,
            ),
          ),
        ],
      ),

      body: const Center(child: Text('New chat content goes here')),
    );
  }
}
