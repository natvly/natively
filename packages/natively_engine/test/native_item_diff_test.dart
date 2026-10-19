import 'package:natively_engine/src/diff.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:test/test.dart';

void main() {
  const root = NativeNodeId(1);
  const action = NativeNodeId(2);
  const differ = NativeDiffer();

  NativeTreeSnapshot tree({String title = 'Save'}) => NativeTreeSnapshot(
    rootId: root,
    nodes: {
      root: NativeNode(
        id: root,
        viewType: const NativeViewType('AppBar'),
        children: const [action],
      ),
      action: NativeNode.nativeItem(
        id: action,
        viewType: const NativeViewType('AppBarIconButton'),
        parentId: root,
        properties: {'accessibilityLabel': NativeValue.string(title)},
        eventTypes: const {'onPressed'},
      ),
    },
  );

  test('native items have no frame and reject Dart frame assignment', () {
    final item = tree()[action]!;
    expect(item.dartFrame, isNull);
    expect(item.hasNativeOwnedGeometry, isTrue);
    expect(() => item.copyWith(frame: Rect.zero), throwsArgumentError);
    expect(item.copyWith(properties: const {}).dartFrame, isNull);
  });

  test('initial native item diff has no SET_FRAME in either path', () {
    final next = tree();
    final full = differ.diff(
      previous: const NativeTreeSnapshot.empty(),
      next: next,
    );
    final incremental = differ.diff(
      previous: const NativeTreeSnapshot.empty(),
      next: next,
      changeSet: NativeChangeSet(
        addedNodeIds: {root, action},
        structureChangedParentIds: {root},
      ),
    );
    expect(incremental, full);
    expect(full.mutations.whereType<SetFrameMutation>(), isEmpty);
    expect(full.mutations.whereType<InsertChildMutation>().length, 1);
  });

  test('retained item property change is sparse and preserves geometry', () {
    final previous = tree();
    final next = tree(title: 'Saved');
    final expected = MutationBatch(const [
      SetPropertyMutation(
        id: action,
        name: 'accessibilityLabel',
        value: NativeValue.string('Saved'),
      ),
    ]);
    expect(differ.diff(previous: previous, next: next), expected);
    expect(
      differ.diff(
        previous: previous,
        next: next,
        changeSet: NativeChangeSet(propertyChangedNodeIds: {action}),
      ),
      expected,
    );
  });

  test('native item cannot be a root or belong to an ordinary view', () {
    expect(
      () => NativeTreeSnapshot(
        rootId: action,
        nodes: {
          action: NativeNode.nativeItem(
            id: action,
            viewType: const NativeViewType('AppBarIconButton'),
          ),
        },
      ),
      throwsStateError,
    );
    final valid = tree();
    expect(
      () => valid.update(
        upsertNodes: [
          valid[root]!.copyWith(viewType: const NativeViewType('UIView')),
        ],
      ),
      throwsStateError,
    );
  });

  test(
    'item type requires native geometry and cannot contain native views',
    () {
      final valid = tree();
      expect(
        () => valid.update(
          upsertNodes: [
            NativeNode(
              id: action,
              viewType: const NativeViewType('AppBarIconButton'),
              parentId: root,
            ),
          ],
        ),
        throwsStateError,
      );
    },
  );
}
