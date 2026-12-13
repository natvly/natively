import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_framework/src/scheduler.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/src/navigation/activity.dart';
import 'package:natively_widgets/src/navigation/presentation_root.dart';
import 'package:test/test.dart';

import 'support/fixed_action_leaf.dart';

class _Content extends StatelessWidget {
  const _Content(this.observe);
  final void Function(BuildContext) observe;
  @override
  Widget build(BuildContext context) {
    observe(context);
    return FixedActionLeaf(label: 'Ready', onPressed: () {});
  }
}

void main() {
  test('centered dialog fits both axes inside its independent offer', () {
    final root = NativeControlRoot(
      child: DetachedPresentationChildren(
        children: [
          NavigationPresentationRoot(
            key: const ValueKey('dialog'),
            environment: const MediaQueryData(size: Size(100, 80)),
            textDirection: TextDirection.ltr,
            layoutOffer: (width: 300, height: 700),
            looseDialogWidth: true,

            content: const SizedBox(width: 173, height: 125),
          ),
        ],
      ),
    ).createElement();
    root.mount(null, null);
    final owner = LayoutOwner();
    root.layoutNode.attach(owner);
    root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
    final snapshot = root.materialise(root);
    final id = snapshot.presentationRootIds.single;
    expect(snapshot[id]!.frame, const Rect.fromLTWH(0, 0, 173, 125));
    root.deactivate();
    root.unmount();
  });
  test(
    'a custom body fills the available width even with a small intrinsic size',
    () {
      final root = NativeControlRoot(
        child: DetachedPresentationChildren(
          children: [
            NavigationPresentationRoot(
              key: const ValueKey('body'),
              environment: const MediaQueryData(size: Size(100, 80)),
              textDirection: TextDirection.ltr,
              layoutOffer: (width: 300, height: 700),
              looseDialogWidth: true,

              content: const AlertDialog<void>.custom(
                content: SizedBox(width: 5, height: 48),
              ),
            ),
          ],
        ),
      ).createElement();
      root.mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
      final snapshot = root.materialise(root);
      final id = snapshot.presentationRootIds.single;
      expect(snapshot[id]!.frame, const Rect.fromLTWH(0, 0, 300, 88));
      root.deactivate();
      root.unmount();
    },
  );

  test('sheet root inherits Scaffold color and clears on replacement', () {
    NativeControlRoot screen(Color? color, {bool scaffold = true}) {
      return NativeControlRoot(
        child: NavigationPresentationRoot(
          key: const ValueKey('sheet'),
          environment: const MediaQueryData(size: Size(300, 400)),
          textDirection: TextDirection.ltr,

          content: NavigationActivity(
            active: true,
            isSheet: true,

            child: scaffold
                ? Scaffold(backgroundColor: color, body: const SizedBox())
                : const SizedBox(),
          ),
        ),
      );
    }

    final scheduler = DeterministicScheduler();
    final root = screen(Colors.white).createElement()
      ..assignScheduler(scheduler)
      ..mount(null, null);
    final owner = LayoutOwner();
    root.layoutNode.attach(owner);
    root.layoutNode.layout(BoxConstraints.tight(const Size(300, 400)));
    var snapshot = root.materialise(root);
    final id = snapshot.presentationRootIds.single;
    expect(
      snapshot[id]!.properties['backgroundColor'],
      const NativeColorValue(0xffffffff),
    );
    for (final color in [Colors.black, Colors.white]) {
      root.update(screen(color));
      scheduler.flush();
      owner.flushLayout();
      snapshot = root.materialiseIncremental(snapshot);
      expect(snapshot.presentationRootIds.single, id);
      expect(
        snapshot[id]!.properties['backgroundColor'],
        NativeColorValue(color.value),
      );
    }
    root.update(screen(null, scaffold: false));
    scheduler.flush();
    owner.flushLayout();
    snapshot = root.materialiseIncremental(snapshot);
    expect(snapshot[id]!.properties['backgroundColor'], isNull);
    root.deactivate();
    root.unmount();
  });

  test(
    'sheet surface follows a cached subtree removal and ignores nested Scaffold',
    () {
      final visible = ValueNotifier(true);
      final scheduler = DeterministicScheduler();
      final root =
          NativeControlRoot(
              child: NavigationPresentationRoot(
                key: const ValueKey('sheet'),
                environment: const MediaQueryData(size: Size(300, 400)),
                textDirection: TextDirection.ltr,

                content: NavigationActivity(
                  active: true,
                  isSheet: true,

                  child: ValueListenableBuilder<bool>(
                    valueListenable: visible,
                    builder: (context, shown, child) {
                      return shown
                          ? const Scaffold(
                              backgroundColor: Color(0x80ff0000),

                              body: Scaffold(
                                backgroundColor: Colors.black,
                                body: SizedBox(),
                              ),
                            )
                          : const SizedBox();
                    },
                  ),
                ),
              ),
            ).createElement()
            ..assignScheduler(scheduler)
            ..mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(BoxConstraints.tight(const Size(300, 400)));
      var snapshot = root.materialise(root);
      final id = snapshot.presentationRootIds.single;
      expect(
        snapshot[id]!.properties['backgroundColor'],
        const NativeColorValue(0x80ff0000),
      );
      expect(
        snapshot.nodes.values.where(
          (node) =>
              node.id != id &&
              node.properties['backgroundColor'] ==
                  const NativeColorValue(0x80ff0000),
        ),
        isEmpty,
      );
      expect(
        snapshot.nodes.values.any(
          (node) =>
              node.properties['backgroundColor'] ==
              const NativeColorValue(0xff000000),
        ),
        isTrue,
      );

      visible.value = false;
      scheduler.flush();
      owner.flushLayout();
      snapshot = root.materialiseIncremental(snapshot);
      expect(snapshot[id]!.properties['backgroundColor'], isNull);
      visible.value = true;
      scheduler.flush();
      owner.flushLayout();
      snapshot = root.materialiseIncremental(snapshot);
      expect(
        snapshot[id]!.properties['backgroundColor'],
        const NativeColorValue(0x80ff0000),
      );
      root.deactivate();
      root.unmount();
      visible.dispose();
    },
  );

  test('Android sheet retains the Scaffold paint read by Material', () {
    final scheduler = DeterministicScheduler();
    final root =
        NativeControlRoot(
            child: NavigationPresentationRoot(
              key: const ValueKey('sheet'),
              environment: const MediaQueryData(size: Size(300, 400)),
              textDirection: TextDirection.ltr,

              content: const NavigationActivity(
                active: true,
                isSheet: true,

                child: Scaffold(
                  backgroundColor: Color(0xff186e74),
                  body: SizedBox(),
                ),
              ),
            ),
          ).createElement()
          ..assignScheduler(scheduler)
          ..updateMeasurementContext(
            const ConfiguredButtonMeasurementContext(
              platform: 2,
              mappingVersion: 3,
              osMajorVersion: 36,
              osMinorVersion: 0,
              osPatchVersion: 0,
              metricContextSerial: 1,
              density: 1,
              locale: 'en',
              resourceIdentity: 'Material sheet',
            ),
          )
          ..mount(null, null);
    final owner = LayoutOwner();
    root.layoutNode.attach(owner);
    root.layoutNode.layout(BoxConstraints.tight(const Size(300, 400)));
    final snapshot = root.materialise(root);
    final presentation = snapshot[snapshot.presentationRootIds.single]!;
    final scaffold = snapshot[presentation.children.single]!;
    expect(presentation.properties['backgroundColor'], isNull);
    expect(
      scaffold.properties['backgroundColor'],
      const NativeColorValue(0xff186e74),
    );
    expect(scaffold.frame, const Rect.fromLTWH(0, 0, 300, 400));
    root.deactivate();
    root.unmount();
  });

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
        FixedActionLeaf(label: 'Result', onPressed: () {}),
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
