import 'package:natively_native_model/natively_native_model.dart';
import 'package:test/test.dart';

void main() {
  group('NativeMutation categories', () {
    test('CreateNodeMutation equality', () {
      const m1 = CreateNodeMutation(
        id: NativeNodeId(1),
        viewType: NativeViewType('view'),
      );
      const m2 = CreateNodeMutation(
        id: NativeNodeId(1),
        viewType: NativeViewType('view'),
      );
      const m3 = CreateNodeMutation(
        id: NativeNodeId(2),
        viewType: NativeViewType('view'),
      );

      expect(m1, equals(m2));
      expect(m1.hashCode, equals(m2.hashCode));
      expect(m1, isNot(equals(m3)));
    });

    test('DeleteNodeMutation equality', () {
      const m1 = DeleteNodeMutation(id: NativeNodeId(1));
      const m2 = DeleteNodeMutation(id: NativeNodeId(1));
      const m3 = DeleteNodeMutation(id: NativeNodeId(2));

      expect(m1, equals(m2));
      expect(m1.hashCode, equals(m2.hashCode));
      expect(m1, isNot(equals(m3)));
    });

    test('InsertChildMutation equality', () {
      const m1 = InsertChildMutation(
        parentId: NativeNodeId(1),
        childId: NativeNodeId(2),
        index: 0,
      );
      const m2 = InsertChildMutation(
        parentId: NativeNodeId(1),
        childId: NativeNodeId(2),
        index: 0,
      );
      const m3 = InsertChildMutation(
        parentId: NativeNodeId(1),
        childId: NativeNodeId(2),
        index: 1,
      );

      expect(m1, equals(m2));
      expect(m1, isNot(equals(m3)));
    });

    test('MoveChildMutation equality', () {
      const m1 = MoveChildMutation(
        parentId: NativeNodeId(1),
        childId: NativeNodeId(2),
        newIndex: 3,
      );
      const m2 = MoveChildMutation(
        parentId: NativeNodeId(1),
        childId: NativeNodeId(2),
        newIndex: 3,
      );
      const m3 = MoveChildMutation(
        parentId: NativeNodeId(1),
        childId: NativeNodeId(2),
        newIndex: 4,
      );

      expect(m1, equals(m2));
      expect(m1, isNot(equals(m3)));
    });

    test('RemoveChildMutation equality', () {
      const m1 = RemoveChildMutation(
        parentId: NativeNodeId(1),
        childId: NativeNodeId(2),
      );
      const m2 = RemoveChildMutation(
        parentId: NativeNodeId(1),
        childId: NativeNodeId(2),
      );
      const m3 = RemoveChildMutation(
        parentId: NativeNodeId(1),
        childId: NativeNodeId(3),
      );

      expect(m1, equals(m2));
      expect(m1, isNot(equals(m3)));
    });

    test('SetFrameMutation equality', () {
      const m1 = SetFrameMutation(
        id: NativeNodeId(1),
        frame: Rect.fromLTWH(0, 0, 10, 20),
      );
      const m2 = SetFrameMutation(
        id: NativeNodeId(1),
        frame: Rect.fromLTWH(0, 0, 10, 20),
      );
      const m3 = SetFrameMutation(
        id: NativeNodeId(1),
        frame: Rect.fromLTWH(0, 0, 10, 30),
      );

      expect(m1, equals(m2));
      expect(m1, isNot(equals(m3)));
    });

    test('SetPropertyMutation equality', () {
      const m1 = SetPropertyMutation(
        id: NativeNodeId(1),
        name: 'title',
        value: NativeValue.string('abc'),
      );
      const m2 = SetPropertyMutation(
        id: NativeNodeId(1),
        name: 'title',
        value: NativeValue.string('abc'),
      );
      const m3 = SetPropertyMutation(
        id: NativeNodeId(1),
        name: 'title',
        value: NativeValue.string('xyz'),
      );

      expect(m1, equals(m2));
      expect(m1, isNot(equals(m3)));
    });

    test('Register and Unregister event mutation equality', () {
      const reg1 = RegisterEventMutation(id: NativeNodeId(1), eventType: 'tap');
      const reg2 = RegisterEventMutation(id: NativeNodeId(1), eventType: 'tap');
      const unreg = UnregisterEventMutation(
        id: NativeNodeId(1),
        eventType: 'tap',
      );

      expect(reg1, equals(reg2));
      expect(reg1, isNot(equals(unreg)));
    });
  });

  group('MutationBatch', () {
    test('empty batch', () {
      const batch = MutationBatch.empty;
      expect(batch.isEmpty, isTrue);
      expect(batch.isNotEmpty, isFalse);
      expect(batch.length, equals(0));
      expect(batch.mutations, isEmpty);
    });

    test('equality and ordering', () {
      const m1 = CreateNodeMutation(
        id: NativeNodeId(1),
        viewType: NativeViewType('view'),
      );
      const m2 = SetFrameMutation(
        id: NativeNodeId(1),
        frame: Rect.fromLTWH(0, 0, 50, 50),
      );

      final batchA = MutationBatch([m1, m2]);
      final batchB = MutationBatch([m1, m2]);
      final batchC = MutationBatch([m2, m1]);

      expect(batchA, equals(batchB));
      expect(batchA.hashCode, equals(batchB.hashCode));
      expect(batchA, isNot(equals(batchC)));
      expect(batchA.length, equals(2));
      expect(batchA[0], equals(m1));
      expect(batchA[1], equals(m2));
    });

    test('defensively copies source list and exposes an unmodifiable view', () {
      const m1 = DeleteNodeMutation(id: NativeNodeId(1));
      const m2 = DeleteNodeMutation(id: NativeNodeId(2));
      final source = <NativeMutation>[m1];
      final batch = MutationBatch(source);

      source.add(m2);

      expect(batch.mutations, equals([m1]));
      expect(batch.length, equals(1));
      expect(
        () => (batch.mutations as dynamic).add(m2),
        throwsA(isA<UnsupportedError>()),
      );
    });
  });
}
