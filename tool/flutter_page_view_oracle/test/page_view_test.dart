import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _viewport = ValueKey('page-viewport');

void main() {
  testWidgets('fractional drag reports each center crossing before release', (
    tester,
  ) async {
    final controller = PageController();
    final changed = <int>[];
    await tester.pumpWidget(
      _PageFixture(controller: controller, onPageChanged: changed.add),
    );

    expect(controller.page, 0);
    expect(changed, isEmpty);
    expect(
      tester.getSize(find.byKey(const ValueKey('page-0'))),
      const Size(400, 300),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(_viewport)),
    );
    await gesture.moveBy(const Offset(-24, 0));
    await tester.pump(const Duration(milliseconds: 120));
    await gesture.moveBy(const Offset(-120, 0));
    await tester.pump(const Duration(milliseconds: 120));
    expect(controller.page, closeTo(0.36, 0.01));
    expect(changed, isEmpty);

    await gesture.moveBy(const Offset(-120, 0));
    await tester.pump(const Duration(milliseconds: 120));
    expect(controller.page, closeTo(0.66, 0.01));
    expect(changed, [1]);

    await gesture.moveBy(const Offset(140, 0));
    await tester.pump(const Duration(milliseconds: 250));
    expect(controller.page, closeTo(0.31, 0.01));
    expect(changed, [1, 0]);

    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(controller.page, 0);
    expect(changed, [1, 0]);
  });

  testWidgets('initial page, Continue and viewport resize share page units', (
    tester,
  ) async {
    final controller = PageController(initialPage: 1);
    final changed = <int>[];
    final width = ValueNotifier<double>(400);
    await tester.pumpWidget(
      ValueListenableBuilder<double>(
        valueListenable: width,

        builder: (context, value, _) {
          return _PageFixture(
            controller: controller,
            onPageChanged: changed.add,
            width: value,
          );
        },
      ),
    );

    expect(controller.page, 1);
    expect(controller.offset, 400);
    expect(changed, isEmpty);

    await tester.tap(find.text('Continue'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 125));
    expect(controller.page, closeTo(1.3125, 0.01));
    expect(changed, isEmpty);

    await tester.pumpAndSettle();
    expect(controller.page, 2);
    expect(changed, [2]);

    width.value = 600;
    await tester.pumpAndSettle();
    expect(controller.offset, 1200);
    expect(controller.page, 2);
    expect(changed, [2]);

    final backwards = controller.previousPage(
      duration: const Duration(milliseconds: 200),
      curve: Curves.linear,
    );
    await tester.pumpAndSettle();
    await backwards;
    expect(controller.page, 1);
    expect(changed, [2, 1]);

    controller.jumpToPage(0);
    await tester.pumpAndSettle();
    expect(controller.page, 0);
    expect(changed, [2, 1, 0]);
  });

  testWidgets('builder only mounts nearby pages and reconciles moved keys', (
    tester,
  ) async {
    final controller = PageController(initialPage: 10);
    final built = <int>{};
    final created = <int, int>{};
    final entries = ValueNotifier<List<int>>(List.generate(200, (i) => i));

    await tester.pumpWidget(
      _Harness(
        child: ValueListenableBuilder<List<int>>(
          valueListenable: entries,

          builder: (context, values, _) {
            return PageView.builder(
              controller: controller,
              itemCount: values.length,
              allowImplicitScrolling: true,
              findChildIndexCallback: (key) {
                final index = values.indexOf((key as ValueKey<int>).value);
                return index < 0 ? null : index;
              },

              itemBuilder: (context, index) {
                final value = values[index];
                built.add(value);

                return _TrackedPage(
                  key: ValueKey(value),
                  value: value,
                  created: created,
                );
              },
            );
          },
        ),
      ),
    );

    expect(built, contains(10));
    expect(built.length, lessThan(10));
    expect(built, isNot(contains(190)));
    expect(created[10], 1);

    entries.value = [...entries.value]
      ..[10] = 11
      ..[11] = 10;
    await tester.pumpAndSettle();
    controller.jumpToPage(11);
    await tester.pumpAndSettle();
    expect(created[10], 1);
    expect(find.text('Track 10'), findsOneWidget);

    controller.jumpToPage(150);
    await tester.pumpAndSettle();
    expect(built, contains(150));
    expect(built.length, lessThan(20));
    expect(built, isNot(contains(190)));
  });

  testWidgets(
    'a nested vertical drag neither changes page nor fires its callback',
    (tester) async {
      final controller = PageController();
      final nested = ScrollController();
      final changed = <int>[];
      await tester.pumpWidget(
        _Harness(
          child: PageView(
            controller: controller,
            onPageChanged: changed.add,

            children: [
              ListView(
                controller: nested,

                children: const [
                  SizedBox(height: 800, child: Text('Vertical content')),
                ],
              ),

              const Center(child: Text('Other page')),
            ],
          ),
        ),
      );

      await tester.dragFrom(
        tester.getCenter(find.byKey(_viewport)),
        const Offset(-20, -180),
      );
      await tester.pumpAndSettle();
      expect(nested.offset, greaterThan(100));
      expect(controller.page, 0);
      expect(changed, isEmpty);
    },
  );
}

class _Harness extends StatelessWidget {
  const _Harness({required this.child, this.width = 400});

  final Widget child;
  final double width;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Align(
        alignment: Alignment.topLeft,

        child: SizedBox(
          key: _viewport,
          width: width,
          height: 300,

          child: child,
        ),
      ),
    );
  }
}

class _PageFixture extends StatelessWidget {
  const _PageFixture({
    required this.controller,
    required this.onPageChanged,
    this.width = 400,
  });

  final PageController controller;
  final ValueChanged<int> onPageChanged;
  final double width;

  @override
  Widget build(BuildContext context) {
    return _Harness(
      width: width,

      child: PageView(
        controller: controller,
        onPageChanged: onPageChanged,

        children: [
          const SizedBox(key: ValueKey('page-0')),

          Material(
            child: Align(
              alignment: Alignment.bottomCenter,

              child: TextButton(
                onPressed: () {
                  controller.nextPage(
                    duration: const Duration(milliseconds: 400),
                    curve: Curves.linear,
                  );
                },

                child: const Text('Continue'),
              ),
            ),
          ),

          const SizedBox(key: ValueKey('page-2')),
        ],
      ),
    );
  }
}

class _TrackedPage extends StatefulWidget {
  const _TrackedPage({
    required super.key,
    required this.value,
    required this.created,
  });

  final int value;
  final Map<int, int> created;

  @override
  State<_TrackedPage> createState() => _TrackedPageState();
}

class _TrackedPageState extends State<_TrackedPage> {
  @override
  void initState() {
    super.initState();
    widget.created.update(
      widget.value,
      (count) => count + 1,
      ifAbsent: () => 1,
    );
  }

  @override
  Widget build(BuildContext context) =>
      Center(child: Text('Track ${widget.value}'));
}
