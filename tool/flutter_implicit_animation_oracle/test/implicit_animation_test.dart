import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _moving = ValueKey('moving');
const _sibling = ValueKey('sibling');
const _box = ValueKey('box');
const _oneSecond = Duration(seconds: 1);
const _quarter = Duration(milliseconds: 250);

void main() {
  testWidgets('width and color change with row geometry and retarget', (
    tester,
  ) async {
    final target = ValueNotifier((width: 80.0, color: const Color(0xff224466)));
    addTearDown(target.dispose);
    var ends = 0;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,

        child: Center(
          child: ValueListenableBuilder(
            valueListenable: target,
            builder: (context, value, child) {
              return SizedBox(
                width: 360,

                child: Row(
                  children: [
                    AnimatedContainer(
                      key: _box,
                      width: value.width,
                      color: value.color,
                      duration: _oneSecond,
                      onEnd: () => ends++,

                      child: const SizedBox(height: 40, key: _moving),
                    ),

                    const SizedBox(width: 20, height: 40, key: _sibling),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );

    final start = tester.getTopLeft(find.byKey(_moving)).dx;
    double width() => tester.getSize(find.byKey(_moving)).width;
    double siblingX() => tester.getTopLeft(find.byKey(_sibling)).dx - start;
    Color? paintedColor() =>
        (tester
                    .widget<Container>(
                      find.descendant(
                        of: find.byKey(_box),
                        matching: find.byType(Container),
                      ),
                    )
                    .decoration
                as BoxDecoration?)
            ?.color;

    expect(
      (width(), siblingX(), paintedColor()?.toARGB32(), ends),
      (80, 80, 0xff224466, 0),
    );
    target.value = (width: 240, color: const Color(0xff6688aa));
    await tester.pump();
    await tester.pump(_quarter);
    expect(
      (width(), siblingX(), paintedColor()?.toARGB32(), ends),
      (120, 120, 0xff335577, 0),
    );

    target.value = (width: 160, color: const Color(0xff446688));
    await tester.pump();
    expect((width(), siblingX()), (120, 120));
    await tester.pump(_quarter);
    expect((width(), siblingX(), ends), (130, 130, 0));
    await tester.pump(const Duration(milliseconds: 751));
    expect((width(), siblingX(), ends), (160, 160, 1));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('null additions snap and the latest callback owns the end', (
    tester,
  ) async {
    var firstEnds = 0;
    var latestEnds = 0;
    var lastEnds = 0;
    Future<void> setBox(double? width, Duration duration, VoidCallback onEnd) {
      return tester.pumpWidget(
        Center(
          child: AnimatedContainer(
            width: width,
            duration: duration,
            onEnd: onEnd,

            child: const SizedBox(width: 30, height: 20, key: _moving),
          ),
        ),
      );
    }

    double width() => tester.getSize(find.byKey(_moving)).width;
    await setBox(null, _oneSecond, () => firstEnds++);
    await setBox(70, _oneSecond, () => firstEnds++);
    expect((width(), firstEnds), (70, 0));
    await setBox(170, _oneSecond, () => firstEnds++);
    await tester.pump(_quarter);
    expect(width(), 95);
    await setBox(170, Duration.zero, () => latestEnds++);
    expect((width(), latestEnds), (95, 0));
    await tester.pump(const Duration(milliseconds: 751));
    expect((width(), firstEnds, latestEnds), (170, 0, 1));
    await setBox(null, _oneSecond, () => lastEnds++);
    expect((width(), lastEnds), (30, 0));
    await setBox(70, _oneSecond, () => lastEnds++);
    await setBox(170, Duration.zero, () => lastEnds++);
    expect((width(), lastEnds), (170, 1));
    await setBox(70, _oneSecond, () => lastEnds++);
    await tester.pump(_quarter);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(_oneSecond);
    expect(lastEnds, 1);
  });

  testWidgets('curve replacement re-evaluates the current raw progress', (
    tester,
  ) async {
    Future<void> setBox(double width, Curve curve) {
      return tester.pumpWidget(
        Center(
          child: AnimatedContainer(
            width: width,
            duration: _oneSecond,
            curve: curve,

            child: const SizedBox(height: 20, key: _moving),
          ),
        ),
      );
    }

    double width() => tester.getSize(find.byKey(_moving)).width;
    await setBox(40, Curves.linear);
    await setBox(240, Curves.linear);
    await tester.pump(const Duration(milliseconds: 500));
    expect(width(), 140);
    await setBox(340, const _SquareCurve());
    expect(width(), 90);
    await tester.pump(const Duration(milliseconds: 500));
    expect(width(), 152.5);
  });

  testWidgets('platform reduced motion runs at five percent', (tester) async {
    tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(
      tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
    );
    var ends = 0;
    Future<void> setBox(double width) {
      return tester.pumpWidget(
        Center(
          child: AnimatedContainer(
            width: width,
            duration: _oneSecond,
            onEnd: () => ends++,

            child: const SizedBox(height: 20, key: _moving),
          ),
        ),
      );
    }

    double width() => tester.getSize(find.byKey(_moving)).width;
    await setBox(80);
    await setBox(160);
    await tester.pump(const Duration(milliseconds: 25));
    expect((width(), ends), (120, 0));
    await tester.pump(const Duration(milliseconds: 26));
    expect((width(), ends), (160, 1));
  });

  testWidgets('directional padding, alignment and stack offsets interpolate', (
    tester,
  ) async {
    const paddingChild = ValueKey('padding');
    const alignChild = ValueKey('align');
    const stackChild = ValueKey('stack');
    Future<void> setLayout(bool end) {
      return tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.rtl,

          child: Center(
            child: SizedBox(
              width: 300,
              height: 150,

              child: Stack(
                children: [
                  AnimatedPositionedDirectional(
                    start: end ? 30 : 10,
                    top: end ? 30 : 10,
                    duration: _oneSecond,

                    child: const SizedBox(
                      width: 40,
                      height: 20,
                      key: stackChild,
                    ),
                  ),

                  SizedBox(
                    width: 100,
                    height: 100,

                    child: AnimatedAlign(
                      alignment: end
                          ? AlignmentDirectional.bottomEnd
                          : AlignmentDirectional.topStart,
                      duration: _oneSecond,

                      child: const SizedBox(
                        width: 20,
                        height: 20,
                        key: alignChild,
                      ),
                    ),
                  ),

                  Positioned(
                    left: 0,
                    top: 100,

                    child: AnimatedPadding(
                      padding: EdgeInsetsDirectional.only(
                        start: end ? 30 : 10,
                        end: end ? 10 : 0,
                      ),
                      duration: _oneSecond,

                      child: const SizedBox(
                        width: 20,
                        height: 20,
                        key: paddingChild,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    await setLayout(false);
    final p0 = tester.getTopLeft(find.byKey(paddingChild));
    final a0 = tester.getTopLeft(find.byKey(alignChild));
    final s0 = tester.getTopLeft(find.byKey(stackChild));
    await setLayout(true);
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      tester.getTopLeft(find.byKey(paddingChild)) - p0,
      const Offset(5, 0),
    );
    expect(
      tester.getTopLeft(find.byKey(alignChild)) - a0,
      const Offset(-40, 40),
    );
    expect(
      tester.getTopLeft(find.byKey(stackChild)) - s0,
      const Offset(-10, 10),
    );
  });
}

class _SquareCurve extends Curve {
  const _SquareCurve();

  @override
  double transformInternal(double t) => t * t;
}
