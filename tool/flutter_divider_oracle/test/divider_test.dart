import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

const _paint = ValueKey('paint');
const _line = ValueKey('line');

void main() {
  testWidgets('Material 3 defaults and orientation geometry', (tester) async {
    await tester.pumpWidget(const _Surface(child: Divider(key: _line)));
    expect(tester.getSize(find.byKey(_line)), const Size(100, 16));
    expect(_paintSize(tester), const Size(100, 1));
    expect(_side(tester).color.toARGB32(), 0xffcac4d0);

    const horizontal = Divider(
      key: _line,
      height: 18,
      thickness: 4,
      indent: 12,
      endIndent: 28,
    );
    await tester.pumpWidget(const _Surface(child: horizontal));
    expect(_paintRect(tester), const Rect.fromLTWH(12, 7, 60, 4));
    await tester.pumpWidget(
      const _Surface(direction: TextDirection.rtl, child: horizontal),
    );
    expect(_paintRect(tester), const Rect.fromLTWH(28, 7, 60, 4));

    await tester.pumpWidget(
      const _Surface(
        direction: TextDirection.rtl,

        child: SizedBox(
          height: 100,

          child: Align(
            alignment: Alignment.topLeft,

            child: VerticalDivider(
              key: _line,
              width: 18,
              thickness: 4,
              indent: 12,
              endIndent: 28,
            ),
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byKey(_line)), const Size(18, 100));
    expect(_paintRect(tester), const Rect.fromLTWH(7, 12, 4, 60));
  });

  testWidgets(
    'nearest theme replaces global fields, explicit values override it',
    (tester) async {
      const global = DividerThemeData(
        color: Color(0xff315ddb),
        space: 19,
        thickness: 5,
      );
      const local = DividerThemeData(
        color: Color(0xff225544),
        thickness: 3,
        radius: BorderRadius.all(Radius.circular(1)),
      );
      const panel = Column(
        mainAxisSize: MainAxisSize.min,

        children: [
          Divider(key: ValueKey('global')),

          DividerTheme(
            data: DividerThemeData(color: Color(0xff00ff00)),

            child: DividerTheme(
              data: local,
              child: Divider(key: ValueKey('local')),
            ),
          ),

          Divider(
            key: ValueKey('explicit'),
            height: 9,
            thickness: 1,
            color: Color(0xff242424),
          ),
        ],
      );
      final initial = ThemeData(dividerTheme: global);
      await tester.pumpWidget(_Surface(theme: initial, child: panel));

      Finder paintFor(String key) => find.descendant(
        of: find.byKey(ValueKey(key)),
        matching: find.byType(DecoratedBox),
      );
      expect(tester.getSize(find.byKey(const ValueKey('global'))).height, 19);
      expect(tester.getSize(find.byKey(const ValueKey('local'))).height, 16);
      expect(tester.getSize(paintFor('global')).height, 5);

      final updated = initial.copyWith(
        dividerTheme: global.copyWith(
          color: const Color(0xffe05526),
          space: 26,
          thickness: 6,
        ),
      );
      await tester.pumpWidget(_Surface(theme: updated, child: panel));
      expect(tester.getSize(find.byKey(const ValueKey('global'))).height, 26);
      expect(tester.getSize(paintFor('global')).height, 6);
      expect(_side(tester, paintFor('global')).color.toARGB32(), 0xffe05526);
      expect(_side(tester, paintFor('local')).color.toARGB32(), 0xff225544);
      expect(_side(tester, paintFor('explicit')).color.toARGB32(), 0xff242424);
      expect(tester.getSize(paintFor('explicit')).height, 1);
      expect(
        (tester.widget<DecoratedBox>(paintFor('local')).decoration
                as BoxDecoration)
            .borderRadius,
        local.radius,
      );
    },
  );

  testWidgets('a zero-thickness Flutter border covers one device pixel', (
    tester,
  ) async {
    await tester.pumpWidget(
      const _Surface(
        child: Divider(height: 16, thickness: 0, color: Colors.black),
      ),
    );

    final rows = await tester.runAsync(() async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(_paint),
      );
      final picture = await boundary.toImage(pixelRatio: 3);
      try {
        final pixels = (await picture.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        return [
          for (var y = 0; y < picture.height; y++)
            if (pixels.getUint8((y * picture.width + 40) * 4) < 255)
              255 - pixels.getUint8((y * picture.width + 40) * 4),
        ];
      } finally {
        picture.dispose();
      }
    });
    // The centered stroke sits on a pixel boundary in this fixture. Skia
    // splits its coverage across adjacent rows.
    expect(rows, [127, 128]);
  });

  test('nullable component values and createBorderSide absent context', () {
    const a = DividerThemeData(indent: 4, thickness: 2);
    const b = DividerThemeData(
      color: Color(0xff204060),
      space: 12,
      thickness: 6,
      endIndent: 8,
      radius: BorderRadius.all(Radius.circular(4)),
    );
    final result = DividerThemeData.lerp(a, b, 0.5);
    expect(result.color!.toARGB32(), 0x80204060);
    expect(
      (result.space, result.thickness, result.indent, result.endIndent),
      (6, 4, 2, 4),
    );
    expect(result.radius, const BorderRadius.all(Radius.circular(2)));
    expect(Divider.createBorderSide(null), const BorderSide(width: 0));
  });
}

Finder get _decoration => find.byType(DecoratedBox);

Rect _paintRect(WidgetTester tester) => tester.getRect(_decoration);
Size _paintSize(WidgetTester tester) => tester.getSize(_decoration);

BorderSide _side(WidgetTester tester, [Finder? finder]) {
  final box =
      tester.widget<DecoratedBox>(finder ?? _decoration).decoration
          as BoxDecoration;
  return (box.border! as Border).bottom;
}

class _Surface extends StatelessWidget {
  const _Surface({
    required this.child,
    this.direction = TextDirection.ltr,
    this.theme,
  });

  final Widget child;
  final TextDirection direction;
  final ThemeData? theme;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: theme ?? ThemeData(),

      child: Directionality(
        textDirection: direction,

        child: Align(
          alignment: Alignment.topLeft,

          child: RepaintBoundary(
            key: _paint,

            child: SizedBox(
              width: 100,

              child: ColoredBox(color: Colors.white, child: child),
            ),
          ),
        ),
      ),
    );
  }
}
