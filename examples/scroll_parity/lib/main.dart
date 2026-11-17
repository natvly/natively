import 'package:natively/natively.dart';
import 'package:natively_widgets/natively_widgets.dart';

/// Fixed measurement screen for iOS scroll parity against UIKit: the same
/// 100,000-row Chats list as `~/Projects/scroll-bench`'s UIKit, SwiftUI,
/// Flutter, React Native and Exact apps. Change it only with the owner's
/// agreement, so every measurement compares the same rows.
final router = Router(
  defaultLocation: '/',

  routes: [
    NativeRoute(path: '/', builder: (context, state) => const ChatsPage()),
  ],
);

void main() {
  runApp(NativeApp.router(router: router));
}

// Hue steps of 1/20, saturation 0.7, brightness 0.8.
const _rowColors = [
  Color(0xFFCC3D3D),
  Color(0xFFCC683D),
  Color(0xFFCC933D),
  Color(0xFFCCBE3D),
  Color(0xFFAFCC3D),
  Color(0xFF85CC3D),
  Color(0xFF5ACC3D),
  Color(0xFF3DCC4B),
  Color(0xFF3DCC76),
  Color(0xFF3DCCA1),
  Color(0xFF3DCCCC),
  Color(0xFF3DA1CC),
  Color(0xFF3D76CC),
  Color(0xFF3D4BCC),
  Color(0xFF5A3DCC),
  Color(0xFF853DCC),
  Color(0xFFAF3DCC),
  Color(0xFFCC3DBE),
  Color(0xFFCC3D93),
  Color(0xFFCC3D68),
];


class ChatsPage extends StatelessWidget {
  const ChatsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,

      appBar: const AppBar(title: Text('Chats'), titleSize: .large),

      body: Scrollbar(
        child: ListView.builder(
          itemCount: 100000,

          itemBuilder: (context, index) => ChatRow(index: index),
        ),
      ),
    );
  }
}

class ChatRow extends StatelessWidget {
  const ChatRow({super.key, required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const .symmetric(horizontal: 20, vertical: 20),
      color: _rowColors[index % _rowColors.length],

      child: SafeArea(
        bottom: false,
        top: false,

        child: Row(
          spacing: 20,

          children: [
            Container(
              height: 120,
              width: 120,

              decoration: const BoxDecoration(
                borderRadius: .all(.circular(20)),
                image: DecorationImage(
                  image: AssetImage('assets/sitting.png'),
                  fit: .cover,
                ),
              ),
            ),

            Expanded(
              child: Column(
                crossAxisAlignment: .start,

                children: [
                  Text(
                    'Item $index',
                    style: const TextStyle(fontSize: 30, color: Colors.black),
                  ),

                  const Text(
                    'The information and actions in the app bar should be contextual and specific to a page, but can also include global product controls, such as search or notifications.',
                    style: TextStyle(color: Colors.black),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
