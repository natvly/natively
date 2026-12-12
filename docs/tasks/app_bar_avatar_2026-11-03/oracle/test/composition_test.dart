import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class RetainedAvatar extends StatefulWidget {
  const RetainedAvatar({super.key, required this.initials});

  final String initials;

  @override
  State<RetainedAvatar> createState() => RetainedAvatarState();
}

class RetainedAvatarState extends State<RetainedAvatar> {
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 32,
    height: 32,
    child: ClipOval(child: Center(child: Text(widget.initials))),
  );
}

class Heading extends StatelessWidget {
  const Heading();

  @override
  Widget build(BuildContext context) => const Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      RetainedAvatar(initials: 'AB'),
      SizedBox(width: 8),
      Flexible(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [Text('Alex Bell'), Text('Available')],
        ),
      ),
    ],
  );
}

class Fixture extends StatelessWidget {
  const Fixture({super.key, required this.initials, this.onPressed});

  final String initials;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      appBar: AppBar(
        leading: RetainedAvatar(
          key: const ValueKey('leading'),
          initials: initials,
        ),
        title: const Heading(),
        actions: [
          IconButton(
            tooltip: 'Profile',
            onPressed: onPressed,
            icon: RetainedAvatar(
              key: const ValueKey('action'),
              initials: initials,
            ),
          ),
        ],
      ),
    ),
  );
}

void main() {
  testWidgets(
    'empty Text semantics replaces visible initials with an empty label',
    (tester) async {
      final semantics = tester.ensureSemantics();
      const key = ValueKey('decorative-initials');
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Text('AB', key: key, semanticsLabel: ''),
        ),
      );
      expect(tester.getSemantics(find.byKey(key)).label, isEmpty);
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Text('AB', key: key),
        ),
      );
      expect(tester.getSemantics(find.byKey(key)).label, 'AB');
      semantics.dispose();
    },
  );

  testWidgets(
    'composition retains keyed State and current native-style callback semantics',
    (tester) async {
      var old = 0, current = 0;
      await tester.pumpWidget(Fixture(initials: 'AB', onPressed: () => old++));
      final leading = find.byKey(const ValueKey('leading'));
      final action = find.byKey(const ValueKey('action'));
      final leadingState = tester.state(leading);
      final actionState = tester.state(action);
      await tester.tap(find.byType(IconButton));
      expect(old, 1);
      await tester.pumpWidget(
        Fixture(initials: 'CD', onPressed: () => current++),
      );
      expect(tester.state(leading), same(leadingState));
      expect(tester.state(action), same(actionState));
      expect((tester.state<RetainedAvatarState>(action)).widget.initials, 'CD');
      await tester.tap(find.byType(IconButton));
      expect(old, 1);
      expect(current, 1);
      await tester.pumpWidget(const Fixture(initials: 'EF'));
      await tester.tap(find.byType(IconButton));
      expect(current, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('loose preferred size and tight allocation use the same State', (
    tester,
  ) async {
    const avatar = RetainedAvatar(key: ValueKey('sizing'), initials: 'AB');
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints.loose(const Size(200, 48)),
            child: avatar,
          ),
        ),
      ),
    );
    final finder = find.byKey(const ValueKey('sizing'));
    final state = tester.state(finder);
    expect(tester.getSize(finder), const Size(32, 32));
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints.tightFor(width: 20, height: 24),
            child: avatar,
          ),
        ),
      ),
    );
    expect(tester.state(finder), same(state));
    expect(tester.getSize(finder), const Size(20, 24));
    expect(tester.takeException(), isNull);
  });
}
