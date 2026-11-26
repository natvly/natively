import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/src/navigation/presentation_root.dart';
import 'package:test/test.dart';

class _Content extends StatelessWidget {
  const _Content(this.observe);
  final void Function(BuildContext) observe;
  @override
  Widget build(BuildContext context) {
    observe(context);
    return Button(label: 'Ready', onPressed: () {});
  }
}

void main() {
  test(
    'sheet offer permits shrink and growth independently of visible viewport',
    () {
      final root = const NativeControlRoot(
        child: _SheetLayoutFixture(200),
      ).createElement();
      root.mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
      var snapshot = root.materialise(root);
      final id = snapshot.presentationRootIds.single;
      expect(snapshot[id]!.frame.height, 200);

      for (final height in [500.0, 100.0, 900.0]) {
        root.update(NativeControlRoot(child: _SheetLayoutFixture(height)));
        owner.flushLayout();
        snapshot = root.materialiseIncremental(snapshot);
        expect(snapshot.presentationRootIds.single, id);
        expect(snapshot[id]!.frame.height, height > 700 ? 700 : height);
        expect(snapshot[id]!.frame.width, 300);
      }
      root.update(
        const NativeControlRoot(child: _SheetLayoutFixture(double.infinity)),
      );
      owner.flushLayout();
      snapshot = root.materialiseIncremental(snapshot);
      expect(snapshot[id]!.frame.height, 700);
      root.deactivate();
      root.unmount();
    },
  );

  test(
    'empty reservation becomes measured content without replacing its root',
    () {
      MediaQueryData? observed;
      TextDirection? direction;
      NativeControlRoot configuration(MediaQueryData? environment) =>
          NativeControlRoot(
            child: Stack(
              alignment: Alignment.topLeft,
              children: [
                NavigationPresentationRoot(
                  key: const ValueKey('route'),
                  environment: environment,
                  textDirection: TextDirection.rtl,
                  content: environment == null
                      ? null
                      : _Content((context) {
                          observed = MediaQuery.of(context);
                          direction = Directionality.of(context);
                        }),
                ),
              ],
            ),
          );
      final root = configuration(null).createElement();
      root.mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
      final reserved = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final id = reserved.presentationRootIds.single;
      expect(reserved.nodeCount, 2);
      expect(reserved[id]!.children, isEmpty);
      expect(reserved[id]!.frame, Rect.zero);
      expect(observed, isNull);

      const metrics = MediaQueryData(
        size: Size(280, 320),
        viewInsets: EdgeInsets.only(bottom: 90),
      );
      root.update(configuration(metrics));
      owner.flushLayout();
      final measured = root.materialiseIncremental(reserved);
      expect(measured.presentationRootIds, {id});
      expect(measured[id]!.frame, const Rect.fromLTWH(0, 0, 280, 320));
      expect(measured[id]!.children.length, 1);
      expect(
        measured[measured[id]!.children.single]!.frame,
        const Rect.fromLTWH(0, 0, 280, 320),
      );
      expect(observed, metrics);
      expect(direction, TextDirection.rtl);
      expect(measured.rootNode!.children, isEmpty);
      const resized = MediaQueryData(
        size: Size(300, 400),
        viewInsets: EdgeInsets.only(bottom: 120),
      );
      root.update(configuration(resized));
      owner.flushLayout();
      final after = root.materialiseIncremental(measured);
      expect(after.nodes.keys, measured.nodes.keys);
      expect(after[id]!.children, measured[id]!.children);
      expect(after[id]!.frame, const Rect.fromLTWH(0, 0, 300, 400));
      expect(observed, resized);
      expect(after, root.materialise(root));
    },
  );

  test('content cannot be constructed without measured bounds', () {
    expect(
      () => NavigationPresentationRoot(
        key: const ValueKey('route'),
        environment: null,
        textDirection: TextDirection.ltr,
        content: const SizedBox(),
      ),
      throwsArgumentError,
    );
    expect(
      () => NavigationPresentationRoot(
        key: const ValueKey('route'),
        environment: const MediaQueryData(),
        textDirection: TextDirection.ltr,
        content: const SizedBox(),
      ),
      throwsArgumentError,
    );
  });

  test('parent constraints cannot replace authoritative route bounds', () {
    final root = NativeControlRoot(
      child: NavigationPresentationRoot(
        key: const ValueKey('route'),
        environment: const MediaQueryData(size: Size(280, 320)),
        textDirection: TextDirection.ltr,
        content: const SizedBox(),
      ),
    ).createElement();
    root.mount(null, null);
    expect(
      () => root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800))),
      throwsStateError,
    );
    expect(() => root.materialise(root), throwsStateError);
  });

  test(
    'measured empty root retains its bounds and identity without descendants',
    () {
      NativeControlRoot configuration(Widget? content) => NativeControlRoot(
        child: NavigationPresentationRoot(
          key: const ValueKey('retained'),
          environment: const MediaQueryData(size: Size(280, 320)),
          textDirection: TextDirection.ltr,
          content: content,
        ),
      );
      final root = configuration(
        Button(label: 'Result', onPressed: () {}),
      ).createElement();
      root.mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(BoxConstraints.tight(const Size(280, 320)));
      final populated = root.materialise(root);
      final id = populated.presentationRootIds.single;
      expect(populated[id]!.children, isNotEmpty);

      root.update(configuration(null));
      owner.flushLayout();
      final empty = root.materialiseIncremental(populated);
      expect(empty.presentationRootIds, {id});
      expect(empty[id]!.frame, const Rect.fromLTWH(0, 0, 280, 320));
      expect(empty[id]!.children, isEmpty);
      expect(empty.nodeCount, 2);
      expect(empty.rootNode!.children, isEmpty);
      expect(empty, root.materialise(root));
      root.deactivate();
      root.unmount();
    },
  );
}

class _SheetLayoutFixture extends StatelessWidget {
  const _SheetLayoutFixture(this.height);

  final double height;

  @override
  Widget build(BuildContext context) {
    return DetachedPresentationChildren(
      children: [
        NavigationPresentationRoot(
          key: const ValueKey('sheet'),
          environment: const MediaQueryData(size: Size(300, 100)),
          textDirection: TextDirection.ltr,
          layoutOffer: (width: 300, height: 700),

          content: height.isInfinite
              ? const Column(children: [Expanded(child: SizedBox())])
              : SizedBox(height: height),
        ),
      ],
    );
  }
}
