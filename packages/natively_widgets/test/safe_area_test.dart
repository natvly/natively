// Tests for SafeArea virtual composition and insets resolution.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 compatibility baseline.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_framework/src/scheduler.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_widgets/natively_widgets.dart';

import 'package:test/test.dart';

class _MediaDataWatcher extends StatelessWidget {
  const _MediaDataWatcher({required this.onBuild});

  final void Function(MediaQueryData data) onBuild;

  @override
  Widget build(BuildContext context) {
    onBuild(MediaQuery.of(context));
    return const SizedBox(width: 50, height: 50);
  }
}

void main() {
  group('SafeArea', () {
    test('applies all edges from MediaQueryData.padding', () {
      const mediaData = MediaQueryData(
        padding: EdgeInsets.fromLTRB(10, 47, 15, 34),
      );

      final tree = MediaQuery(
        data: mediaData,
        child: const SafeArea(child: SizedBox(width: 100, height: 100)),
      );

      final element = tree.createElement();
      element.mount(null, null);

      // SafeArea builds a Padding widget
      final mediaElement = element as ComponentElement;
      final safeAreaElement = mediaElement.child! as StatelessElement;
      final paddingElement = safeAreaElement.child! as SingleChildLayoutElement;
      final layoutNode = paddingElement.layoutNode as PaddingLayoutNode;

      expect(layoutNode.padding.left, equals(10));
      expect(layoutNode.padding.top, equals(47));
      expect(layoutNode.padding.right, equals(15));
      expect(layoutNode.padding.bottom, equals(34));
    });

    test('respects disabled edges', () {
      const mediaData = MediaQueryData(
        padding: EdgeInsets.fromLTRB(10, 47, 15, 34),
      );

      final tree = MediaQuery(
        data: mediaData,
        child: const SafeArea(
          top: false,
          bottom: false,
          child: SizedBox(width: 100, height: 100),
        ),
      );

      final element = tree.createElement();
      element.mount(null, null);

      final mediaElement = element as ComponentElement;
      final safeAreaElement = mediaElement.child! as StatelessElement;
      final paddingElement = safeAreaElement.child! as SingleChildLayoutElement;
      final layoutNode = paddingElement.layoutNode as PaddingLayoutNode;

      expect(layoutNode.padding.left, equals(10));
      expect(layoutNode.padding.top, equals(0));
      expect(layoutNode.padding.right, equals(15));
      expect(layoutNode.padding.bottom, equals(0));
    });

    test('applies minimum insets when safe area insets are smaller', () {
      const mediaData = MediaQueryData(
        padding: EdgeInsets.fromLTRB(10, 20, 10, 20),
      );

      final tree = MediaQuery(
        data: mediaData,
        child: const SafeArea(
          minimum: EdgeInsets.fromLTRB(25, 10, 25, 30),
          child: SizedBox(width: 100, height: 100),
        ),
      );

      final element = tree.createElement();
      element.mount(null, null);

      final mediaElement = element as ComponentElement;
      final safeAreaElement = mediaElement.child! as StatelessElement;
      final paddingElement = safeAreaElement.child! as SingleChildLayoutElement;
      final layoutNode = paddingElement.layoutNode as PaddingLayoutNode;

      // left: max(10, 25) = 25
      // top: max(20, 10) = 20
      // right: max(10, 25) = 25
      // bottom: max(20, 30) = 30
      expect(layoutNode.padding.left, equals(25));
      expect(layoutNode.padding.top, equals(20));
      expect(layoutNode.padding.right, equals(25));
      expect(layoutNode.padding.bottom, equals(30));
    });

    test(
      'maintainBottomViewPadding uses viewPadding.bottom when larger than padding.bottom',
      () {
        const mediaData = MediaQueryData(
          padding: EdgeInsets.only(
            top: 47,
            bottom: 0,
          ), // e.g. keyboard obscured bottom padding
          viewPadding: EdgeInsets.only(top: 47, bottom: 34),
          viewInsets: EdgeInsets.only(bottom: 250), // keyboard height
        );

        final tree = MediaQuery(
          data: mediaData,
          child: const SafeArea(
            maintainBottomViewPadding: true,
            child: SizedBox(width: 100, height: 100),
          ),
        );

        final element = tree.createElement();
        element.mount(null, null);

        final mediaElement = element as ComponentElement;
        final safeAreaElement = mediaElement.child! as StatelessElement;
        final paddingElement =
            safeAreaElement.child! as SingleChildLayoutElement;
        final layoutNode = paddingElement.layoutNode as PaddingLayoutNode;

        expect(layoutNode.padding.bottom, equals(34));
      },
    );

    test('nested SafeArea does not duplicate insets', () {
      const mediaData = MediaQueryData(
        padding: EdgeInsets.fromLTRB(10, 40, 10, 30),
      );

      final tree = MediaQuery(
        data: mediaData,
        child: const SafeArea(
          child: SafeArea(child: SizedBox(width: 100, height: 100)),
        ),
      );

      final element = tree.createElement();
      element.mount(null, null);

      final mediaElement = element as ComponentElement;
      final outerSafeElement = mediaElement.child! as StatelessElement;
      final outerPaddingElement =
          outerSafeElement.child! as SingleChildLayoutElement;
      final outerLayoutNode =
          outerPaddingElement.layoutNode as PaddingLayoutNode;

      // Outer applies the 40 top, 30 bottom
      expect(outerLayoutNode.padding.top, equals(40));
      expect(outerLayoutNode.padding.bottom, equals(30));

      // Inner safe area receives MediaQuery with 0 padding for consumed edges
      final innerMediaElement = outerPaddingElement.child! as ComponentElement;
      final innerSafeElement = innerMediaElement.child! as StatelessElement;
      final innerPaddingElement =
          innerSafeElement.child! as SingleChildLayoutElement;
      final innerLayoutNode =
          innerPaddingElement.layoutNode as PaddingLayoutNode;

      // Inner has 0 on all edges because outer removed them
      expect(innerLayoutNode.padding.left, equals(0));
      expect(innerLayoutNode.padding.top, equals(0));
      expect(innerLayoutNode.padding.right, equals(0));
      expect(innerLayoutNode.padding.bottom, equals(0));
    });

    test('dynamic MediaQuery change updates SafeArea padding', () {
      final scheduler = DeterministicScheduler();

      const initialData = MediaQueryData(padding: EdgeInsets.only(top: 20));

      final tree1 = MediaQuery(
        data: initialData,
        child: const SafeArea(child: SizedBox(width: 50, height: 50)),
      );

      final element = tree1.createElement();
      element.assignScheduler(scheduler);
      element.mount(null, null);

      final mediaElement = element as ComponentElement;
      final safeAreaElement = mediaElement.child! as StatelessElement;
      final paddingElement = safeAreaElement.child! as SingleChildLayoutElement;
      final layoutNode = paddingElement.layoutNode as PaddingLayoutNode;

      expect(layoutNode.padding.top, equals(20));

      // Dynamic update (e.g. rotation or status bar height change)
      final updatedData = initialData.copyWith(
        padding: const EdgeInsets.only(top: 48),
      );

      final tree2 = MediaQuery(
        data: updatedData,
        child: const SafeArea(child: SizedBox(width: 50, height: 50)),
      );
      element.update(tree2);
      scheduler.flush();

      expect(layoutNode.padding.top, equals(48));
    });

    test(
      'SafeArea descendant MediaQuery stays current when non-padding environment fields change',
      () {
        final scheduler = DeterministicScheduler();
        final observed = <MediaQueryData>[];
        final watcher = _MediaDataWatcher(onBuild: observed.add);

        const initialData = MediaQueryData(
          size: Size(393, 852),
          devicePixelRatio: 2.0,
          textScaleFactor: 1.0,
          padding: EdgeInsets.only(top: 47),
          viewPadding: EdgeInsets.only(top: 47),
        );

        final element = MediaQuery(
          data: initialData,
          child: SafeArea(child: watcher),
        ).createElement();
        element.assignScheduler(scheduler);
        element.mount(null, null);

        expect(observed.single.size, const Size(393, 852));

        final updatedData = initialData.copyWith(
          size: const Size(852, 393),
          devicePixelRatio: 3.0,
          textScaleFactor: 1.25,
          viewInsets: const EdgeInsets.only(bottom: 300),
          // Keep SafeArea's own padding input unchanged. The child MediaQuery
          // must still receive the unrelated environment changes.
          padding: const EdgeInsets.only(top: 47),
        );

        element.update(
          MediaQuery(
            data: updatedData,
            child: SafeArea(child: watcher),
          ),
        );
        scheduler.flush();

        final latest = observed.last;
        expect(latest.size, const Size(852, 393));
        expect(latest.devicePixelRatio, 3.0);
        expect(latest.textScaleFactor, 1.25);
        expect(latest.viewInsets.bottom, 300);
        // SafeArea consumes the selected padding edge for descendants.
        expect(latest.padding.top, 0);
      },
    );

    test(
      'SafeArea granular dependency: viewPadding change rebuilds SafeArea when maintainBottomViewPadding is true',
      () {
        final scheduler = DeterministicScheduler();

        const initialData = MediaQueryData(
          padding: EdgeInsets.only(top: 47, bottom: 0),
          viewPadding: EdgeInsets.only(top: 47, bottom: 34),
        );

        final tree = MediaQuery(
          data: initialData,
          child: const SafeArea(
            maintainBottomViewPadding: true,
            child: SizedBox(width: 50, height: 50),
          ),
        );

        final element = tree.createElement();
        element.assignScheduler(scheduler);
        element.mount(null, null);

        final mediaElement = element as ComponentElement;
        final safeAreaElement = mediaElement.child! as StatelessElement;

        scheduler.flush();
        expect(safeAreaElement.dirty, isFalse);

        // Update viewPadding only
        final updatedVp = initialData.copyWith(
          viewPadding: const EdgeInsets.only(top: 47, bottom: 44),
        );
        final treeUpdated = MediaQuery(
          data: updatedVp,
          child: const SafeArea(
            maintainBottomViewPadding: true,
            child: SizedBox(width: 50, height: 50),
          ),
        );
        element.update(treeUpdated);

        expect(
          safeAreaElement.dirty,
          isTrue,
          reason:
              'viewPadding change MUST mark SafeArea dirty when maintainBottomViewPadding is true',
        );
      },
    );
  });
}
