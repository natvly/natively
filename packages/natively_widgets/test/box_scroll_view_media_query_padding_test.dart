import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

class _RemoveTopMediaPadding extends StatelessWidget {
  const _RemoveTopMediaPadding({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MediaQuery.removePadding(
      context: context,
      removeTop: true,
      child: child,
    );
  }
}

void main() {
  group('BoxScrollView automatic MediaQuery padding', () {
    test(
      'vertical ListView consumes top/bottom and leaves cross-axis padding',
      () {
        final controller = ScrollController();
        EdgeInsets? childPadding;

        final root = NativeControlRoot(
          child: MediaQuery(
            data: const MediaQueryData(
              padding: EdgeInsets.fromLTRB(11, 30, 13, 20),
            ),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: ListView.builder(
                controller: controller,
                cacheExtent: 0,
                itemExtent: 50,
                itemCount: 10,
                itemBuilder: (context, index) {
                  childPadding ??= MediaQuery.paddingOf(context);
                  return const SizedBox(height: 50);
                },
              ),
            ),
          ),
        ).createElement();

        root.mount(null, null);
        root.layoutNode.layout(BoxConstraints.tight(const Size(300, 400)));

        // 10 * 50 + 30 top + 20 bottom - 400 viewport.
        expect(controller.position.maxScrollExtent, 150);
        expect(childPadding, const EdgeInsets.fromLTRB(11, 0, 13, 0));
      },
    );

    test('explicit ListView padding replaces automatic MediaQuery padding', () {
      final controller = ScrollController();
      EdgeInsets? childPadding;

      final root = NativeControlRoot(
        child: MediaQuery(
          data: const MediaQueryData(
            padding: EdgeInsets.fromLTRB(11, 30, 13, 20),
          ),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: ListView.builder(
              controller: controller,
              padding: const EdgeInsets.symmetric(vertical: 8),
              cacheExtent: 0,
              itemExtent: 50,
              itemCount: 10,
              itemBuilder: (context, index) {
                childPadding ??= MediaQuery.paddingOf(context);
                return const SizedBox(height: 50);
              },
            ),
          ),
        ),
      ).createElement();

      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(300, 400)));

      // Explicit padding wins: 10 * 50 + 8 + 8 - 400 viewport.
      expect(controller.position.maxScrollExtent, 116);
      expect(childPadding, const EdgeInsets.fromLTRB(11, 30, 13, 20));
    });

    test('EdgeInsets.zero disables automatic ListView safe-area padding', () {
      final controller = ScrollController();

      final root = NativeControlRoot(
        child: MediaQuery(
          data: const MediaQueryData(
            padding: EdgeInsets.fromLTRB(11, 30, 13, 20),
          ),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: ListView.builder(
              controller: controller,
              padding: EdgeInsets.zero,
              cacheExtent: 0,
              itemExtent: 50,
              itemCount: 10,
              itemBuilder: (_, index) => const SizedBox(height: 50),
            ),
          ),
        ),
      ).createElement();

      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(300, 400)));

      expect(controller.position.maxScrollExtent, 100);
    });

    test('already-consumed top padding is not re-added by ListView', () {
      final controller = ScrollController();

      final root = NativeControlRoot(
        child: MediaQuery(
          data: const MediaQueryData(
            padding: EdgeInsets.fromLTRB(11, 30, 13, 20),
            viewPadding: EdgeInsets.fromLTRB(11, 30, 13, 20),
          ),
          child: _RemoveTopMediaPadding(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: ListView.builder(
                controller: controller,
                cacheExtent: 0,
                itemExtent: 50,
                itemCount: 10,
                itemBuilder: (_, index) => const SizedBox(height: 50),
              ),
            ),
          ),
        ),
      ).createElement();

      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(300, 400)));

      // The top inset was consumed by the ancestor (the same contract Scaffold
      // uses for its body when an AppBar occupies the top). Only bottom remains.
      expect(controller.position.maxScrollExtent, 120);
    });

    test(
      'horizontal ListView consumes left/right and leaves vertical padding',
      () {
        final controller = ScrollController();
        EdgeInsets? childPadding;

        final root = NativeControlRoot(
          child: MediaQuery(
            data: const MediaQueryData(
              padding: EdgeInsets.fromLTRB(15, 7, 25, 9),
            ),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                controller: controller,
                cacheExtent: 0,
                itemExtent: 50,
                itemCount: 10,
                itemBuilder: (context, index) {
                  childPadding ??= MediaQuery.paddingOf(context);
                  return const SizedBox(width: 50);
                },
              ),
            ),
          ),
        ).createElement();

        root.mount(null, null);
        root.layoutNode.layout(BoxConstraints.tight(const Size(300, 200)));

        expect(controller.position.maxScrollExtent, 240);
        expect(childPadding, const EdgeInsets.fromLTRB(0, 7, 0, 9));
      },
    );

    test(
      'ListView physical geometry leaves bottom MediaQuery padding after last child',
      () {
        final strategy = ListViewportStrategy(itemExtent: 50);
        final constraints = BoxConstraints.tight(const Size(300, 400));
        const padding = EdgeInsets.fromLTRB(0, 30, 0, 20);

        final contentSize = strategy.computeContentSize(
          constraints: constraints,
          itemCount: 10,
          padding: padding,
          scrollDirection: Axis.vertical,
        );

        final lastChildFrame = strategy.computeChildFrame(
          index: 9,
          constraints: constraints,
          padding: padding,
          scrollDirection: Axis.vertical,
          contentSize: contentSize,
          mainAxisReversed: false,
          crossAxisReversed: false,
        );

        expect(contentSize.height, 550);
        expect(lastChildFrame.bottom, 530);
        expect(contentSize.height - lastChildFrame.bottom, 20);
      },
    );

    test(
      'GridView physical geometry leaves bottom MediaQuery padding after final row',
      () {
        final strategy = GridViewportStrategy(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisExtent: 50,
          ),
        );
        final constraints = BoxConstraints.tight(const Size(300, 400));
        const padding = EdgeInsets.fromLTRB(0, 30, 0, 20);

        final contentSize = strategy.computeContentSize(
          constraints: constraints,
          itemCount: 20,
          padding: padding,
          scrollDirection: Axis.vertical,
        );

        final lastChildFrame = strategy.computeChildFrame(
          index: 19,
          constraints: constraints,
          padding: padding,
          scrollDirection: Axis.vertical,
          contentSize: contentSize,
          mainAxisReversed: false,
          crossAxisReversed: false,
        );

        expect(contentSize.height, 550);
        expect(lastChildFrame.bottom, 530);
        expect(contentSize.height - lastChildFrame.bottom, 20);
      },
    );

    test(
      'ListView physical geometry leaves bottom MediaQuery padding after last child',
      () {
        final strategy = ListViewportStrategy(itemExtent: 50);
        final constraints = BoxConstraints.tight(const Size(300, 400));
        const padding = EdgeInsets.fromLTRB(0, 30, 0, 20);

        final contentSize = strategy.computeContentSize(
          constraints: constraints,
          itemCount: 10,
          padding: padding,
          scrollDirection: Axis.vertical,
        );

        final lastChildFrame = strategy.computeChildFrame(
          index: 9,
          constraints: constraints,
          padding: padding,
          scrollDirection: Axis.vertical,
          contentSize: contentSize,
          mainAxisReversed: false,
          crossAxisReversed: false,
        );

        expect(contentSize.height, 550);
        expect(lastChildFrame.bottom, 530);
        expect(contentSize.height - lastChildFrame.bottom, 20);
      },
    );

    test(
      'GridView physical geometry leaves bottom MediaQuery padding after final row',
      () {
        final strategy = GridViewportStrategy(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisExtent: 50,
          ),
        );
        final constraints = BoxConstraints.tight(const Size(300, 400));
        const padding = EdgeInsets.fromLTRB(0, 30, 0, 20);

        final contentSize = strategy.computeContentSize(
          constraints: constraints,
          itemCount: 20,
          padding: padding,
          scrollDirection: Axis.vertical,
        );

        final lastChildFrame = strategy.computeChildFrame(
          index: 19,
          constraints: constraints,
          padding: padding,
          scrollDirection: Axis.vertical,
          contentSize: contentSize,
          mainAxisReversed: false,
          crossAxisReversed: false,
        );

        expect(contentSize.height, 550);
        expect(lastChildFrame.bottom, 530);
        expect(contentSize.height - lastChildFrame.bottom, 20);
      },
    );

    test('GridView uses the same automatic main-axis MediaQuery padding', () {
      final controller = ScrollController();
      EdgeInsets? childPadding;

      final root = NativeControlRoot(
        child: MediaQuery(
          data: const MediaQueryData(
            padding: EdgeInsets.fromLTRB(11, 30, 13, 20),
          ),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: GridView.builder(
              controller: controller,
              cacheExtent: 0,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisExtent: 50,
              ),
              itemCount: 20,
              itemBuilder: (context, index) {
                childPadding ??= MediaQuery.paddingOf(context);
                return const SizedBox(height: 50);
              },
            ),
          ),
        ),
      ).createElement();

      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(300, 400)));

      // 10 rows * 50 + 30 top + 20 bottom - 400 viewport.
      expect(controller.position.maxScrollExtent, 150);
      expect(childPadding, const EdgeInsets.fromLTRB(11, 0, 13, 0));
    });
  });
}
