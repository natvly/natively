import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: MessageHistory()));
}

class MessageHistory extends StatefulWidget {
  const MessageHistory({super.key});

  @override
  State<MessageHistory> createState() => _MessageHistoryState();
}

class _MessageHistoryState extends State<MessageHistory> {
  final _messages = List<int>.generate(30, (index) => index + 1);
  int _nextId = 31;

  void _append() => setState(() => _messages.add(_nextId++));

  void _moveLast() {
    setState(() {
      final last = _messages.removeLast();
      _messages.insert(_messages.length - 1, last);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppBar(title: Text('Message history')),

      body: SafeArea(
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 8,

              children: [
                TextButton(onPressed: _append, child: const Text('Append')),

                TextButton(
                  onPressed: _moveLast,

                  child: const Text('Swap last two'),
                ),
              ],
            ),

            Expanded(
              child: ListView.custom(
                keepsEndVisible: true,
                padding: const EdgeInsets.all(16),
                childrenDelegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final id = _messages[index];

                    return MessageLine(key: ValueKey(id), id: id);
                  },
                  childCount: _messages.length,
                  findChildIndexCallback: (key) {
                    if (key is! ValueKey<int>) return null;
                    final index = _messages.indexOf(key.value);
                    return index < 0 ? null : index;
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MessageLine extends StatefulWidget {
  const MessageLine({super.key, required this.id});

  final int id;

  @override
  State<MessageLine> createState() => _MessageLineState();
}

class _MessageLineState extends State<MessageLine> {
  bool _flagged = false;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          TextButton(
            onPressed: () => setState(() => _flagged = !_flagged),

            child: Text('Message ${widget.id}${_flagged ? ' • Flagged' : ''}'),
          ),

          if (widget.id.isEven) const Text('This message has a second line.'),
        ],
      ),
    );
  }
}
