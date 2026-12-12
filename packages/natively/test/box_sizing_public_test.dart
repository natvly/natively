import 'package:natively/natively.dart';
import 'package:natively_engine/natively_engine.dart'
    show NativeDiffer, ProductionDirtyQueue;
import 'package:natively_layout/natively_layout.dart' show LayoutOwner;
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart' show NativeControlRoot;
import 'package:test/test.dart';

void main() {
  test('public box widgets move the same native child on reconfiguration', () {
    final root = const NativeControlRoot(
      child: _SizingComposition(textDirection: TextDirection.ltr, ratio: 2),
    ).createElement();
    final builds = ProductionDirtyQueue();
    root.assignScheduler(builds);
    root.mount(null, null);
    addTearDown(() {
      root.deactivate();
      root.unmount();
    });
    final owner = LayoutOwner();
    const bounds = BoxConstraints.tightFor(width: 200, height: 150);
    owner.rootNode = root.layoutNode;
    owner.stageRootConstraints(bounds);
    owner.flushLayout();

    NativeNode paintedChild() {
      final tree = root.materialise(root);
      expect(tree.nodeCount, 2);
      return tree.nodes.values.singleWhere(
        (node) =>
            node.properties['backgroundColor'] ==
            const NativeColorValue(0xff136f46),
      );
    }

    final before = paintedChild();
    expect(before.frame, const Rect.fromLTWH(0, 50, 300, 50));

    root.update(
      const NativeControlRoot(
        child: _SizingComposition(textDirection: TextDirection.rtl, ratio: 4),
      ),
    );
    builds.flush();
    owner.flushLayout();
    final after = paintedChild();
    expect(after.id, before.id);
    expect(after.parentId, before.parentId);
    expect(after.frame, const Rect.fromLTWH(-100, 25, 300, 25));
  });

  test(
    'Wrap changes only the needed clip on an unchanged mounted boundary',
    () {
      NativeControlRoot configuration(double height) =>
          NativeControlRoot(child: _WrapComposition(height: height));

      final root = configuration(20).createElement()..mount(null, null);
      addTearDown(() {
        root.deactivate();
        root.unmount();
      });
      final owner = LayoutOwner()..rootNode = root.layoutNode;
      owner.stageRootConstraints(
        const BoxConstraints.tightFor(width: 100, height: 80),
      );
      owner.flushLayout();

      var committed = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      root.acknowledgePendingMutations(snapshot: committed);
      final clipId = committed.rootNode!.children.single;
      final boundary = committed[clipId]!;
      final children = boundary.children;
      expect(children, hasLength(2));
      expect(boundary.properties['clipBehavior'], const NativeValue.int(0));

      for (final (height, value) in [(70.0, 1), (20.0, 0)]) {
        root.update(configuration(height));
        owner.flushLayout();
        final next = root.materialiseIncremental(committed);
        expect(next[clipId]!.frame, boundary.frame);
        expect(next[clipId]!.children, children);
        expect(
          next[clipId]!.properties['clipBehavior'],
          NativeValue.int(value),
        );
        final mutations = const NativeDiffer().diff(
          previous: committed,
          next: next,
        );
        expect(mutations.mutations.whereType<SetPropertyMutation>(), [
          SetPropertyMutation(
            id: clipId,
            name: 'clipBehavior',
            value: NativeValue.int(value),
          ),
        ]);
        expect(mutations.mutations.whereType<CreateNodeMutation>(), isEmpty);
        expect(mutations.mutations.whereType<DeleteNodeMutation>(), isEmpty);
        root.acknowledgePendingMutations(snapshot: next);
        committed = next;
      }
    },
  );

  test('Wrap defaults to a virtual node and rejects isolated clip layers', () {
    final root = const NativeControlRoot(
      child: _WrapComposition(height: 70, clipBehavior: Clip.none),
    ).createElement()..mount(null, null);
    addTearDown(() {
      root.deactivate();
      root.unmount();
    });
    final owner = LayoutOwner()..rootNode = root.layoutNode;
    owner.stageRootConstraints(
      const BoxConstraints.tightFor(width: 100, height: 80),
    );
    owner.flushLayout();
    expect(root.materialise(root).rootNode!.children, hasLength(2));
    expect(
      () => const Wrap(
        clipBehavior: Clip.antiAliasWithSaveLayer,
      ).createElement().mount(null, null),
      throwsUnsupportedError,
    );
  });
}

class _SizingComposition extends StatelessWidget {
  const _SizingComposition({required this.textDirection, required this.ratio});

  final TextDirection textDirection;
  final double ratio;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: textDirection,

      child: Align(
        alignment: Alignment.topLeft,

        child: AspectRatio(
          aspectRatio: ratio,

          child: const FractionallySizedBox(
            widthFactor: 1.5,
            heightFactor: 0.5,
            alignment: AlignmentDirectional.bottomStart,

            child: DecoratedBox(
              key: ValueKey('painted-content'),
              decoration: BoxDecoration(color: Color(0xff136f46)),
            ),
          ),
        ),
      ),
    );
  }
}

class _WrapComposition extends StatelessWidget {
  const _WrapComposition({
    required this.height,
    this.clipBehavior = Clip.hardEdge,
  });

  final double height;
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      textDirection: TextDirection.ltr,
      clipBehavior: clipBehavior,

      children: [
        const SizedBox(
          width: 60,
          height: 30,

          child: DecoratedBox(
            decoration: BoxDecoration(color: Color(0xff0000ff)),
          ),
        ),

        SizedBox(
          width: 60,
          height: height,

          child: const DecoratedBox(
            decoration: BoxDecoration(color: Color(0xffff0000)),
          ),
        ),
      ],
    );
  }
}
