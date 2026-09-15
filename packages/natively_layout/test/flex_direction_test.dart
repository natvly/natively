import 'package:natively_layout/natively_layout.dart';
import 'package:test/test.dart';

void main() {
  for (final axis in Axis.values) {
    for (final count in [0, 1, 2]) {
      for (final main in MainAxisAlignment.values) {
        for (final cross in CrossAxisAlignment.values.where(
          (value) => value != CrossAxisAlignment.baseline,
        )) {
          test('missing direction: $axis $count $main $cross', () {
            final node = FlexLayoutNode(
              direction: axis,
              mainAxisAlignment: main,
              crossAxisAlignment: cross,
            );
            for (var i = 0; i < count; i++) {
              node.addChild(SizedBoxLayoutNode(width: 10, height: 10));
            }
            // Required by the pinned RenderFlex direction preconditions.
            final required = axis == Axis.horizontal
                ? count > 1 ||
                      main == MainAxisAlignment.start ||
                      main == MainAxisAlignment.end
                : cross == CrossAxisAlignment.start ||
                      cross == CrossAxisAlignment.end;
            void layout() =>
                node.layout(BoxConstraints.tight(const Size(100, 80)));
            if (required) {
              expect(
                layout,
                throwsA(
                  isA<StateError>().having(
                    (e) => e.message,
                    'message',
                    contains('explicit textDirection'),
                  ),
                ),
              );
            } else {
              layout();
              expect(node.size, const Size(100, 80));
            }
          });
        }
      }
    }
  }

  for (final rtl in [false, true]) {
    for (final end in [false, true]) {
      test('horizontal rtl=$rtl end=$end with spacing', () {
        final node = FlexLayoutNode(
          textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
          mainAxisAlignment: end
              ? MainAxisAlignment.end
              : MainAxisAlignment.start,
          spacing: 10,
        );
        final first = SizedBoxLayoutNode(width: 20, height: 10);
        final second = SizedBoxLayoutNode(width: 30, height: 20);
        node.setChildren([first, second]);
        node.layout(BoxConstraints.tight(const Size(100, 80)));
        expect(
          (first.parentData! as BoxParentData).offset,
          Offset(rtl ? (end ? 40 : 80) : (end ? 40 : 0), 35),
        );
        expect(
          (second.parentData! as BoxParentData).offset,
          Offset(rtl ? (end ? 0 : 40) : (end ? 70 : 30), 30),
        );
      });
      for (final up in [false, true]) {
        test(
          'vertical rtl=$rtl crossEnd=$end up=$up spacing and end alignment',
          () {
            final node = FlexLayoutNode(
              direction: Axis.vertical,
              textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
              verticalDirection: up
                  ? VerticalDirection.up
                  : VerticalDirection.down,
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: end
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              spacing: 10,
            );
            final first = SizedBoxLayoutNode(width: 20, height: 10);
            final second = SizedBoxLayoutNode(width: 30, height: 20);
            node.setChildren([first, second]);
            node.layout(BoxConstraints.tight(const Size(100, 80)));
            expect(
              (first.parentData! as BoxParentData).offset,
              Offset(rtl != end ? 80 : 0, up ? 30 : 40),
            );
            expect(
              (second.parentData! as BoxParentData).offset,
              Offset(rtl != end ? 70 : 0, up ? 0 : 60),
            );
          },
        );
      }
    }
  }
}
