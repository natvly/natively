import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('finite clamp, semantic overrides and keyed State', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    const key = ValueKey('progress');
    Future<void> show(
      double? value, {
      String? semanticsValue,
      String label = 'Upload',
    }) => tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: CircularProgressIndicator(
            key: key,
            value: value,
            semanticsLabel: label,
            semanticsValue: semanticsValue,
          ),
        ),
      ),
    );
    await show(.25);
    final state = tester.state(find.byKey(key));
    expect(tester.getSemantics(find.byKey(key)).getSemanticsData().value, '25');
    await show(2);
    expect(
      tester.getSemantics(find.byKey(key)).getSemanticsData().value,
      '100',
    );
    expect(identical(state, tester.state(find.byKey(key))), isTrue);
    await show(-.5);
    expect(tester.getSemantics(find.byKey(key)).getSemanticsData().value, '0');
    await show(.75, semanticsValue: '42');
    expect(tester.getSemantics(find.byKey(key)).getSemanticsData().value, '42');
    await show(.25, label: '');
    final data = tester.getSemantics(find.byKey(key)).getSemanticsData();
    expect(data.label, '');
    expect(data.value, '25');
    await show(null);
    expect(identical(state, tester.state(find.byKey(key))), isTrue);
    expect(tester.getSemantics(find.byKey(key)).getSemanticsData().value, '');
    await tester.pumpWidget(const SizedBox());
    expect(state.mounted, isFalse);
    handle.dispose();
  });
  testWidgets('padding outside constraints and parent bounds in LTR/RTL', (
    tester,
  ) async {
    for (final direction in [TextDirection.ltr, TextDirection.rtl]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: direction,
            child: Center(
              child: CircularProgressIndicator(
                value: .5,
                constraints: const BoxConstraints.tightFor(
                  width: 30,
                  height: 20,
                ),
                padding: const EdgeInsetsDirectional.only(
                  start: 7,
                  end: 3,
                  top: 2,
                  bottom: 4,
                ),
              ),
            ),
          ),
        ),
      );
      expect(
        tester.getSize(find.byType(CircularProgressIndicator)),
        const Size(40, 26),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 12,
              height: 10,
              child: CircularProgressIndicator(
                value: .5,
                constraints: const BoxConstraints.tightFor(
                  width: 30,
                  height: 20,
                ),
                padding: const EdgeInsets.all(2),
              ),
            ),
          ),
        ),
      );
      expect(
        tester.getSize(find.byType(CircularProgressIndicator)),
        const Size(12, 10),
      );
    }
  });
}
