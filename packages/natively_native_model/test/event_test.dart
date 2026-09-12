import 'package:natively_native_model/natively_native_model.dart';
import 'package:test/test.dart';

void main() {
  group('NativeEventDescriptor', () {
    test('equality and hashing based on nodeId and eventType', () {
      const e1 = NativeEventDescriptor(
        nodeId: NativeNodeId(1),
        eventType: 'tap',
      );
      const e2 = NativeEventDescriptor(
        nodeId: NativeNodeId(1),
        eventType: 'tap',
      );
      const e3 = NativeEventDescriptor(
        nodeId: NativeNodeId(1),
        eventType: 'longPress',
      );
      const e4 = NativeEventDescriptor(
        nodeId: NativeNodeId(2),
        eventType: 'tap',
      );

      expect(e1, equals(e2));
      expect(e1.hashCode, equals(e2.hashCode));
      expect(e1, isNot(equals(e3)));
      expect(e1, isNot(equals(e4)));

      final set = {e1};
      expect(set.contains(e2), isTrue);
      expect(set.contains(e3), isFalse);
    });

    test('deterministic sorting by nodeId then eventType', () {
      const e1a = NativeEventDescriptor(
        nodeId: NativeNodeId(1),
        eventType: 'click',
      );
      const e1b = NativeEventDescriptor(
        nodeId: NativeNodeId(1),
        eventType: 'tap',
      );
      const e2a = NativeEventDescriptor(
        nodeId: NativeNodeId(2),
        eventType: 'hover',
      );

      final list = [e2a, e1b, e1a]..sort();
      expect(list, equals([e1a, e1b, e2a]));
    });

    test('asserts non-empty eventType', () {
      expect(
        () =>
            NativeEventDescriptor(nodeId: const NativeNodeId(1), eventType: ''),
        throwsA(isA<AssertionError>()),
      );
    });
  });
}
