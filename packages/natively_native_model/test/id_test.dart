import 'package:natively_native_model/natively_native_model.dart';
import 'package:test/test.dart';

void main() {
  group('NativeNodeId', () {
    test('equality and hashing are based on value', () {
      const id1 = NativeNodeId(42, debugLabel: 'first');
      const id2 = NativeNodeId(42, debugLabel: 'second');
      const id3 = NativeNodeId(43, debugLabel: 'first');

      expect(id1, equals(id2));
      expect(id1.hashCode, equals(id2.hashCode));
      expect(id1, isNot(equals(id3)));

      final set = {id1};
      expect(set.contains(id2), isTrue);
      expect(set.contains(id3), isFalse);

      final map = {id1: 'value'};
      expect(map[id2], equals('value'));
      expect(map[id3], isNull);
    });

    test('implements Comparable based on numeric value', () {
      const id1 = NativeNodeId(1);
      const id2 = NativeNodeId(5);
      const id3 = NativeNodeId(10);

      final list = [id3, id1, id2]..sort();
      expect(list, equals([id1, id2, id3]));
    });

    test('asserts non-negative values', () {
      expect(() => NativeNodeId(-1), throwsA(isA<AssertionError>()));
    });

    test('toString includes debug label when provided', () {
      const withLabel = NativeNodeId(1, debugLabel: 'test');
      const withoutLabel = NativeNodeId(2);

      expect(withLabel.toString(), contains('test'));
      expect(withoutLabel.toString(), equals('NativeNodeId(2)'));
    });
  });

  group('NativeNodeIdAllocator', () {
    test('allocates monotonically increasing IDs', () {
      final allocator = NativeNodeIdAllocator();
      final id0 = allocator.allocate(debugLabel: 'a');
      final id1 = allocator.allocate(debugLabel: 'b');
      final id2 = allocator.allocate();

      expect(id0.value, equals(0));
      expect(id0.debugLabel, equals('a'));
      expect(id1.value, equals(1));
      expect(id1.debugLabel, equals('b'));
      expect(id2.value, equals(2));
      expect(id2.debugLabel, isNull);
      expect(allocator.nextIdValue, equals(3));
    });

    test('independent allocator instances do not share state', () {
      final allocatorA = NativeNodeIdAllocator();
      final allocatorB = NativeNodeIdAllocator();

      final a0 = allocatorA.allocate();
      final a1 = allocatorA.allocate();
      final b0 = allocatorB.allocate();

      expect(a0.value, equals(0));
      expect(a1.value, equals(1));
      expect(b0.value, equals(0));
    });

    test('reset reinitializes counter', () {
      final allocator = NativeNodeIdAllocator();
      allocator.allocate();
      allocator.allocate();
      expect(allocator.nextIdValue, equals(2));

      allocator.reset(id: 10);
      expect(allocator.nextIdValue, equals(10));
      final next = allocator.allocate();
      expect(next.value, equals(10));
    });
  });
}
