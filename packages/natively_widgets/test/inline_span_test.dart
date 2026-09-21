import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/src/attributed_text.dart';
import 'package:test/test.dart';

void main() {
  group('InlineSpan and TextSpan Model Tests', () {
    test('TextSpan construction, defaults, equality, and hashCode', () {
      const span1 = TextSpan(text: 'Hello', style: TextStyle(fontSize: 16));
      const span2 = TextSpan(text: 'Hello', style: TextStyle(fontSize: 16));
      const span3 = TextSpan(text: 'World', style: TextStyle(fontSize: 16));

      expect(span1, equals(span2));
      expect(span1.hashCode, equals(span2.hashCode));
      expect(span1, isNot(equals(span3)));
      expect(span1.toString(), contains('Hello'));
    });

    test('Flattening a simple TextSpan produces one run', () {
      const span = TextSpan(
        text: 'Single Run',
        style: TextStyle(fontSize: 14, color: Color(0xFF000000)),
      );

      final flattened = FlattenedText.fromSpan(span);
      expect(flattened.plainText, 'Single Run');
      expect(flattened.runs.length, 1);
      expect(flattened.runs[0].start, 0);
      expect(flattened.runs[0].end, 10);
      expect(flattened.runs[0].style.fontSize, 14);
      expect(flattened.runs[0].style.color, const Color(0xFF000000));
    });

    test('Nested spans correctly inherit parent styles', () {
      const rootSpan = TextSpan(
        style: TextStyle(
          fontSize: 18,
          color: Color(0xFF111111),
          fontWeight: FontWeight.normal,
        ),
        children: [
          TextSpan(text: 'Inherited '),
          TextSpan(
            text: 'Bold and Red ',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Color(0xFFFF0000),
            ),
          ),
          TextSpan(
            style: TextStyle(fontStyle: FontStyle.italic),
            children: [TextSpan(text: 'Deep Italic')],
          ),
        ],
      );

      final flattened = FlattenedText.fromSpan(rootSpan);
      expect(flattened.plainText, 'Inherited Bold and Red Deep Italic');
      expect(flattened.runs.length, 3);

      // Run 0: 'Inherited '
      expect(flattened.runs[0].start, 0);
      expect(flattened.runs[0].end, 10);
      expect(flattened.runs[0].style.fontSize, 18);
      expect(flattened.runs[0].style.fontWeight, FontWeight.normal);
      expect(flattened.runs[0].style.color, const Color(0xFF111111));

      // Run 1: 'Bold and Red '
      expect(flattened.runs[1].start, 10);
      expect(flattened.runs[1].end, 23);
      expect(flattened.runs[1].style.fontSize, 18); // inherited
      expect(flattened.runs[1].style.fontWeight, FontWeight.bold); // override
      expect(
        flattened.runs[1].style.color,
        const Color(0xFFFF0000),
      ); // override

      // Run 2: 'Deep Italic'
      expect(flattened.runs[2].start, 23);
      expect(flattened.runs[2].end, 34);
      expect(flattened.runs[2].style.fontSize, 18); // inherited from root
      expect(
        flattened.runs[2].style.fontWeight,
        FontWeight.normal,
      ); // inherited from root
      expect(
        flattened.runs[2].style.fontStyle,
        FontStyle.italic,
      ); // inherited from parent
      expect(
        flattened.runs[2].style.color,
        const Color(0xFF111111),
      ); // inherited from root
    });

    test('Adjacent spans with identical effective style are coalesced', () {
      const span = TextSpan(
        style: TextStyle(fontSize: 16),
        children: [
          TextSpan(text: 'Part 1 '),
          TextSpan(text: 'Part 2'),
        ],
      );

      final flattened = FlattenedText.fromSpan(span);
      expect(flattened.plainText, 'Part 1 Part 2');
      expect(flattened.runs.length, 1);
      expect(flattened.runs[0].start, 0);
      expect(flattened.runs[0].end, 13);
    });

    test(
      'Empty spans or spans with only children do not generate spurious runs',
      () {
        const span = TextSpan(
          style: TextStyle(fontSize: 16),
          children: [
            TextSpan(text: ''),
            TextSpan(children: [TextSpan(text: 'Hello')]),
            TextSpan(text: null),
          ],
        );

        final flattened = FlattenedText.fromSpan(span);
        expect(flattened.plainText, 'Hello');
        expect(flattened.runs.length, 1);
        expect(flattened.runs[0].start, 0);
        expect(flattened.runs[0].end, 5);
      },
    );

    test(
      'Unicode and emoji range indexing uses UTF-16 code units matching Dart and native platforms',
      () {
        // 'Hello ' (6) + '🚀' (2 UTF-16 code units) + ' World' (6) = 14 UTF-16 code units
        const span = TextSpan(
          style: TextStyle(fontSize: 16),
          children: [
            TextSpan(text: 'Hello '),
            TextSpan(
              text: '🚀',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            TextSpan(text: ' World'),
          ],
        );

        final flattened = FlattenedText.fromSpan(span);
        expect(flattened.plainText, 'Hello 🚀 World');
        expect(flattened.plainText.length, 14); // UTF-16 length in Dart
        expect(flattened.runs.length, 3);

        expect(flattened.runs[0].start, 0);
        expect(flattened.runs[0].end, 6);

        expect(flattened.runs[1].start, 6);
        expect(
          flattened.runs[1].end,
          8,
        ); // '🚀' is surrogate pair (2 code units)
        expect(
          flattened.plainText.substring(
            flattened.runs[1].start,
            flattened.runs[1].end,
          ),
          '🚀',
        );

        expect(flattened.runs[2].start, 8);
        expect(flattened.runs[2].end, 14);
        expect(
          flattened.plainText.substring(
            flattened.runs[2].start,
            flattened.runs[2].end,
          ),
          ' World',
        );
      },
    );

    test(
      'toMetricRuns excludes render-only color and applies textScaleFactor',
      () {
        const span = TextSpan(
          style: TextStyle(fontSize: 14, color: Color(0xFF123456)),
          children: [
            TextSpan(text: 'Normal '),
            TextSpan(
              text: 'Big',
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
            ),
          ],
        );

        final flattened = FlattenedText.fromSpan(span);
        final metricRuns = flattened.toMetricRuns(1.5);

        expect(metricRuns.length, 2);
        expect(metricRuns[0].fontSize, 21.0); // 14 * 1.5
        expect(metricRuns[0].fontWeight, FontWeight.normal);
        expect(metricRuns[1].fontSize, 42.0); // 28 * 1.5
        expect(metricRuns[1].fontWeight, FontWeight.w800);
      },
    );

    test(
      'toMetricRuns coalesces adjacent ranges that differ only by render properties',
      () {
        const span = TextSpan(
          children: [
            TextSpan(
              text: 'Red ',
              style: TextStyle(fontSize: 16, color: Color(0xFFFF0000)),
            ),
            TextSpan(
              text: 'Blue',
              style: TextStyle(fontSize: 16, color: Color(0xFF0000FF)),
            ),
          ],
        );

        final flattened = FlattenedText.fromSpan(span);
        expect(flattened.runs.length, 2);

        final metricRuns = flattened.toMetricRuns();
        expect(metricRuns.length, 1);
        expect(metricRuns.single.start, 0);
        expect(metricRuns.single.end, 8);
        expect(metricRuns.single.fontSize, 16);
      },
    );

    test(
      'toNativeAttributedText includes color and applies textScaleFactor',
      () {
        const span = TextSpan(
          style: TextStyle(fontSize: 14, color: Color(0xFF123456)),
          children: [TextSpan(text: 'Colored')],
        );

        final flattened = FlattenedText.fromSpan(span);
        final nativeAttr = flattened.toNativeAttributedText(2.0);

        expect(nativeAttr.text, 'Colored');
        expect(nativeAttr.runs.length, 1);
        expect(nativeAttr.runs[0].fontSize, 28.0);
        expect(nativeAttr.runs[0].color, 0xFF123456);
      },
    );
  });
}
