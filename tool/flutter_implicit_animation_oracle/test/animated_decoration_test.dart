import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('rounded indicator shares width and color timing on retarget', (
    tester,
  ) async {
    Future<void> show(bool selected) {
      return tester.pumpWidget(
        Center(
          child: AnimatedContainer(
            width: selected ? 24 : 8,
            height: 8,
            duration: const Duration(milliseconds: 500),

            decoration: BoxDecoration(
              color: selected
                  ? const Color(0xff6080a0)
                  : const Color(0xff204060),
              borderRadius: const BorderRadius.all(Radius.circular(4)),
            ),
          ),
        ),
      );
    }

    Size size() => tester.getSize(find.byType(Container));
    BoxDecoration box() =>
        tester.widget<Container>(find.byType(Container)).decoration!
            as BoxDecoration;

    await show(false);
    expect(size(), const Size(8, 8));
    expect(box().color!.toARGB32(), 0xff204060);
    await show(true);
    await tester.pump(const Duration(milliseconds: 250));
    expect(size(), const Size(16, 8));
    expect(box().color!.toARGB32(), 0xff406080);
    expect(box().borderRadius, const BorderRadius.all(Radius.circular(4)));

    await show(false);
    expect(size(), const Size(16, 8));
    await tester.pump(const Duration(milliseconds: 125));
    expect(size(), const Size(14, 8));
    expect(box().color!.toARGB32(), 0xff385878);
    expect(box().borderRadius, const BorderRadius.all(Radius.circular(4)));
  });

  test('the pinned BoxDecoration samples its paint fields', () {
    const a = BoxDecoration(
      color: Color(0xff204060),
      borderRadius: BorderRadius.all(Radius.circular(4)),
      border: Border.fromBorderSide(
        BorderSide(width: 2, color: Color(0xff204060)),
      ),
      boxShadow: [
        BoxShadow(
          color: Color(0x40204060),
          offset: Offset(2, 4),
          blurRadius: 2,
        ),
      ],
      gradient: LinearGradient(colors: [Color(0xff204060), Color(0xff6080a0)]),
    );
    const b = BoxDecoration(
      borderRadius: BorderRadius.all(Radius.circular(8)),
      border: Border.fromBorderSide(
        BorderSide(width: 6, color: Color(0xff6080a0)),
      ),
      boxShadow: [
        BoxShadow(
          color: Color(0x806080a0),
          offset: Offset(6, 8),
          blurRadius: 6,
          spreadRadius: 2,
        ),
      ],
      gradient: LinearGradient(
        colors: [Color(0xff6080a0), Color(0xff80a0c0), Color(0xffa0c0e0)],
        stops: [0, 0.25, 1],
        begin: Alignment.topLeft,
      ),
    );
    final middle = BoxDecoration.lerp(a, b, 0.5)!;
    final border = middle.border! as Border;
    final shadow = middle.boxShadow!.single;
    final gradient = middle.gradient! as LinearGradient;
    expect(middle.color!.toARGB32(), 0x80204060);
    expect(middle.borderRadius, const BorderRadius.all(Radius.circular(6)));
    expect(border.top.width, 4);
    expect(border.top.color.toARGB32(), 0xff406080);
    expect(shadow.color.toARGB32(), 0x60406080);
    expect(shadow.offset, const Offset(4, 6));
    expect(shadow.blurRadius, 4);
    expect(shadow.spreadRadius, 1);
    expect(gradient.begin, const Alignment(-1, -0.5));
    expect(gradient.stops, [0, 0.25, 1]);
    expect(gradient.colors.map((color) => color.toARGB32()), [
      0xff406080,
      0xff587898,
      0xff80a0c0,
    ]);
  });
}
