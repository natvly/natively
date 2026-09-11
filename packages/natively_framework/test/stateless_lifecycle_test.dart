// Tests for StatelessWidget lifecycle semantics in Natively.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 baseline.

import 'package:natively_framework/natively_framework.dart';
import 'package:test/test.dart';

import 'test_fixtures.dart';

class SimpleStatelessWidget extends StatelessWidget {
  const SimpleStatelessWidget({super.key, required this.value, this.onBuild});

  final int value;
  final void Function(int value)? onBuild;

  @override
  Widget build(BuildContext context) {
    onBuild?.call(value);
    return TestLeafWidget(value: value);
  }
}

class IncompatibleStatelessWidget extends StatelessWidget {
  const IncompatibleStatelessWidget({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => const TestLeafWidget(value: 999);
}

void main() {
  group('StatelessWidget lifecycle', () {
    test('initial mount runs build and creates child element', () {
      var buildCount = 0;
      final widget = SimpleStatelessWidget(
        value: 10,
        onBuild: (value) {
          buildCount++;
        },
      );

      final element = widget.createElement();
      element.mount(null, null);

      expect(element.mounted, isTrue);
      expect(buildCount, equals(1));
      expect(element.child, isNotNull);
      expect((element.child as TestLeafElement).value, equals(10));
    });

    test(
      'compatible update reuses Element and rebuilds with new configuration',
      () {
        final builtValues = <int>[];

        final widget1 = SimpleStatelessWidget(
          value: 1,
          onBuild: builtValues.add,
        );
        final element = widget1.createElement();
        element.mount(null, null);

        expect(builtValues, equals([1]));
        final initialChildElement = element.child;

        final widget2 = SimpleStatelessWidget(
          value: 2,
          onBuild: builtValues.add,
        );
        expect(Widget.canUpdate(widget1, widget2), isTrue);

        element.update(widget2);

        expect(element.widget, equals(widget2));
        expect(builtValues, equals([1, 2]));
        expect(identical(element.child, initialChildElement), isTrue);
        expect((element.child as TestLeafElement).value, equals(2));
      },
    );

    test(
      'incompatible child replacement replaces child Element and unmounts old',
      () {
        final host = TestSingleChildWidget(
          child: const SimpleStatelessWidget(value: 1),
        );
        final hostElement = host.createElement();
        hostElement.mount(null, null);

        final oldChildElement = hostElement.child!;
        expect(oldChildElement, isA<StatelessElement>());
        expect(oldChildElement.mounted, isTrue);

        const updatedHost = TestSingleChildWidget(
          child: IncompatibleStatelessWidget(label: 'different'),
        );
        hostElement.update(updatedHost);

        expect(oldChildElement.mounted, isFalse);

        final newChildElement = hostElement.child!;
        expect(identical(newChildElement, oldChildElement), isFalse);
        expect(newChildElement, isA<StatelessElement>());
        expect(newChildElement.widget, isA<IncompatibleStatelessWidget>());
        expect(newChildElement.mounted, isTrue);
      },
    );

    test('StatelessElement has no associated State instance', () {
      const widget = SimpleStatelessWidget(value: 1);
      final element = widget.createElement();
      element.mount(null, null);

      expect(element, isNot(isA<StatefulElement>()));
    });
  });
}
