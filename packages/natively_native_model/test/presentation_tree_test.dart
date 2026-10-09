import 'package:natively_native_model/natively_native_model.dart';
import 'package:test/test.dart';

const app = NativeNodeId(1);
const route = NativeNodeId(2);
const child = NativeNodeId(3);
NativeNode node(
  NativeNodeId id, {
  NativeNodeId? parent,
  List<NativeNodeId> children = const [],
}) => NativeNode(
  id: id,
  viewType: const NativeViewType('view'),
  parentId: parent,
  children: children,
);

void main() {
  NativeTreeSnapshot snapshot() => NativeTreeSnapshot(
    rootId: app,
    presentationRootIds: {route},
    nodes: {
      app: node(app),
      route: node(route, children: [child]),
      child: node(child, parent: route),
    },
  );

  test(
    'presentation subtree shares registry without an ordinary parent edge',
    () {
      final tree = snapshot();
      expect(tree.nodeCount, 3);
      expect(tree.rootId, app);
      expect(tree[route]!.parentId, isNull);
      expect(tree[app]!.children, isEmpty);
      expect(() => tree.presentationRootIds.clear(), throwsUnsupportedError);
      final changed = tree.update(
        upsertNodes: [
          tree[child]!.copyWith(frame: const Rect.fromLTWH(0, 0, 50, 60)),
        ],
      );
      changed.validateInvariants();
      expect(changed.presentationRootIds, {route});
      expect(identical(changed[app], tree[app]), isTrue);
    },
  );

  test('undeclared detached roots remain invalid', () {
    expect(
      () => NativeTreeSnapshot(
        rootId: app,
        nodes: {app: node(app), route: node(route)},
      ),
      throwsStateError,
    );
    expect(() => snapshot().update(presentationRootIds: {}), throwsStateError);
  });

  test('presentation roots must exist and differ from application root', () {
    expect(
      () => NativeTreeSnapshot(
        rootId: app,
        presentationRootIds: {route},
        nodes: {app: node(app)},
      ),
      throwsStateError,
    );
    expect(
      () => NativeTreeSnapshot(
        rootId: app,
        presentationRootIds: {app},
        nodes: {app: node(app)},
      ),
      throwsStateError,
    );
    expect(
      () => NativeTreeSnapshot(presentationRootIds: {route}),
      throwsStateError,
    );
  });

  test('ordinary parent cannot acquire a presentation root', () {
    final tree = snapshot();
    expect(
      () => tree.update(
        upsertNodes: [
          node(app, children: [route]),
          node(route, parent: app, children: [child]),
        ],
      ),
      throwsStateError,
    );
  });

  test('release metadata and subtree removal are atomic', () {
    final tree = snapshot();
    expect(() => tree.update(removeNodeIds: [route, child]), throwsStateError);
    final released = tree.update(
      removeNodeIds: [route, child],
      presentationRootIds: {},
    );
    expect(released.nodes.keys, [app]);
    expect(released, NativeTreeSnapshot(rootId: app, nodes: {app: tree[app]!}));
  });

  test('adding presentation metadata permits only its reachable subtree', () {
    final tree = NativeTreeSnapshot(rootId: app, nodes: {app: node(app)});
    final added = tree.update(
      presentationRootIds: {route},
      upsertNodes: [
        node(route, children: [child]),
        node(child, parent: route),
      ],
    );
    expect(added, snapshot());
    expect(added.hashCode, snapshot().hashCode);
    expect(
      () => added.update(upsertNodes: [node(const NativeNodeId(4))]),
      throwsStateError,
    );
  });
}
