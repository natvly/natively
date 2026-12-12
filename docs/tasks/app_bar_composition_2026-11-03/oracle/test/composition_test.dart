import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class UnreadContent extends StatefulWidget {
  const UnreadContent({super.key, required this.count});

  final int? count;

  @override
  State<UnreadContent> createState() => UnreadContentState();
}

class UnreadContentState extends State<UnreadContent> {
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const SizedBox.square(dimension: 24),
      if (widget.count != null) ...[
        const SizedBox(width: 4),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
          child: Text('${widget.count}', style: const TextStyle(fontSize: 12)),
        ),
      ],
    ],
  );
}

class StatusContent extends StatelessWidget {
  const StatusContent({required this.status});

  final bool status;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 32,
    child: Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        const SizedBox.expand(),
        if (status)
          const PositionedDirectional(
            end: 0,
            bottom: 0,
            width: 8,
            height: 8,
            child: SizedBox(key: ValueKey('dot')),
          ),
      ],
    ),
  );
}

class UnreadFixture extends StatelessWidget {
  const UnreadFixture({required this.count, this.onPressed});

  final int? count;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      appBar: AppBar(
        actions: [
          IconButton.filled(
            tooltip: 'Open inbox${count == null ? "" : ", $count unread"}',
            onPressed: onPressed,
            icon: UnreadContent(key: const ValueKey('content'), count: count),
          ),
        ],
      ),
    ),
  );
}

void main() {
  testWidgets(
    'natural digit widths, keyed State, removal/restoration and latest callbacks',
    (tester) async {
      var calls = 0;
      Object? retained;
      final widths = <double>[];
      for (final count in <int?>[9, 10, 100, null, 9]) {
        await tester.pumpWidget(
          UnreadFixture(count: count, onPressed: () => calls += count ?? 0),
        );
        final content = find.byKey(const ValueKey('content'));
        retained ??= tester.state(content);
        expect(tester.state(content), same(retained));
        widths.add(tester.getSize(content).width);
        await tester.tap(find.byType(IconButton));
        expect(tester.takeException(), isNull);
      }
      expect(widths[0], lessThan(widths[1]));
      expect(widths[1], lessThan(widths[2]));
      expect(widths[3], lessThan(widths[0]));
      expect(widths[4], widths[0]);
      expect(calls, 128);
      await tester.pumpWidget(const UnreadFixture(count: 100));
      await tester.tap(find.byType(IconButton));
      expect(calls, 128);
      // Native toolbar placement/appearance is deliberately not inferred here.
      print('FLUTTER_COMPOSITION widths=$widths calls=$calls');
    },
  );

  testWidgets('status dot is inside avatar and mirrors end in RTL', (
    tester,
  ) async {
    for (final direction in TextDirection.values) {
      await tester.pumpWidget(
        Directionality(
          textDirection: direction,
          child: const Center(child: StatusContent(status: true)),
        ),
      );
      final outer = tester.getRect(find.byType(Stack));
      final dot = tester.getRect(find.byKey(const ValueKey('dot')));
      expect(dot.size, const Size(8, 8));
      expect(dot.bottom, outer.bottom);
      expect(dot.left - outer.left, direction == TextDirection.ltr ? 24 : 0);
      await tester.pumpWidget(
        Directionality(
          textDirection: direction,
          child: const Center(child: StatusContent(status: false)),
        ),
      );
      expect(find.byKey(const ValueKey('dot')), findsNothing);
      expect(tester.takeException(), isNull);
    }
  });
}
