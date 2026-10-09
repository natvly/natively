import 'package:natively_engine/src/diff.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:test/test.dart';

void main() {
  const app = NativeNodeId(1);
  const route = NativeNodeId(2);
  const child = NativeNodeId(3);
  const differ = NativeDiffer();
  final base = NativeTreeSnapshot(
    rootId: app,
    nodes: {app: NativeNode(id: app, viewType: const NativeViewType('view'))},
  );
  final staged = base.update(
    presentationRootIds: {route},
    upsertNodes: [
      NativeNode(
        id: route,
        viewType: const NativeViewType('view'),
        children: [child],
      ),
      NativeNode(
        id: child,
        viewType: const NativeViewType('view'),
        parentId: route,
      ),
    ],
  );

  for (final incremental in [false, true]) {
    test(
      'presentation creation uses ordinary diff without application attachment ($incremental)',
      () {
        final batch = differ.diff(
          previous: base,
          next: staged,
          changeSet: incremental
              ? NativeChangeSet(addedNodeIds: {route, child})
              : null,
        );
        expect(
          batch.mutations.whereType<CreateNodeMutation>().map((m) => m.id),
          [route, child],
        );
        final attachments = batch.mutations
            .whereType<InsertChildMutation>()
            .toList();
        expect(attachments.length, 1);
        expect(attachments.single.parentId, route);
        expect(attachments.single.childId, child);
        expect(batch.mutations.whereType<DeleteNodeMutation>(), isEmpty);
      },
    );

    test(
      'released presentation deletes descendants before root ($incremental)',
      () {
        final batch = differ.diff(
          previous: staged,
          next: base,
          changeSet: incremental
              ? NativeChangeSet(removedNodeIds: {route, child})
              : null,
        );
        expect(
          batch.mutations.whereType<DeleteNodeMutation>().map((m) => m.id),
          [child, route],
        );
        final detachments = batch.mutations
            .whereType<RemoveChildMutation>()
            .toList();
        expect(detachments.length, 1);
        expect(detachments.single.parentId, route);
        expect(detachments.single.childId, child);
        expect(batch.mutations.whereType<CreateNodeMutation>(), isEmpty);
      },
    );
  }
}
