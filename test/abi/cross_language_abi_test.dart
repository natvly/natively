import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:test/test.dart';

void main() {
  group('Cross-Language ABI Golden Vectors Test', () {
    late Map<String, dynamic> fixturesJson;

    setUpAll(() {
      final file = File('test/abi/fixtures/golden_batches.json');
      expect(
        file.existsSync(),
        isTrue,
        reason: 'Golden batches fixture file must exist',
      );
      fixturesJson =
          jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    });

    Map<String, dynamic> getFixture(String name) {
      final list = fixturesJson['fixtures'] as List<dynamic>;
      return list.cast<Map<String, dynamic>>().firstWhere(
        (f) => f['name'] == name,
      );
    }

    String toHex(Uint8List bytes) =>
        bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

    test('empty_batch matches canonical ABI byte layout', () {
      final batch = MutationBatch.empty;
      final encoded = const BinaryMutationBatchEncoder().encode(batch);
      final fixture = getFixture('empty_batch');

      expect(toHex(encoded), equals(fixture['expected_hex']));

      final decoded = const BinaryMutationBatchDecoder().decode(encoded);
      expect(decoded.mutations, isEmpty);
    });

    test('create_single_view matches canonical ABI byte layout', () {
      final batch = MutationBatch([
        const CreateNodeMutation(
          id: NativeNodeId(42),
          viewType: NativeViewType('UIView'),
        ),
      ]);
      final encoded = const BinaryMutationBatchEncoder().encode(batch);
      final fixture = getFixture('create_single_view');

      expect(toHex(encoded), equals(fixture['expected_hex']));

      final decoded = const BinaryMutationBatchDecoder().decode(encoded);
      expect(decoded.mutations.length, 1);
      final create = decoded.mutations[0] as CreateNodeMutation;
      expect(create.id, const NativeNodeId(42));
      expect(create.viewType, const NativeViewType('UIView'));
    });

    test('set_frame_basic matches canonical ABI byte layout', () {
      final batch = MutationBatch([
        const SetFrameMutation(
          id: NativeNodeId(42),
          frame: Rect.fromLTWH(10.0, 20.0, 100.0, 200.0),
        ),
      ]);
      final encoded = const BinaryMutationBatchEncoder().encode(batch);
      final fixture = getFixture('set_frame_basic');

      expect(toHex(encoded), equals(fixture['expected_hex']));

      final decoded = const BinaryMutationBatchDecoder().decode(encoded);
      expect(decoded.mutations.length, 1);
      final setFrame = decoded.mutations[0] as SetFrameMutation;
      expect(setFrame.id, const NativeNodeId(42));
      expect(setFrame.frame, const Rect.fromLTWH(10.0, 20.0, 100.0, 200.0));
    });

    test('set_property_int_color matches canonical ABI byte layout', () {
      final batch = MutationBatch([
        const SetPropertyMutation(
          id: NativeNodeId(42),
          name: 'backgroundColor',
          value: NativeValue.color(0xFF00FF00),
        ),
      ]);
      final encoded = const BinaryMutationBatchEncoder().encode(batch);
      final fixture = getFixture('set_property_int_color');

      expect(toHex(encoded), equals(fixture['expected_hex']));

      final decoded = const BinaryMutationBatchDecoder().decode(encoded);
      expect(decoded.mutations.length, 1);
      final setProp = decoded.mutations[0] as SetPropertyMutation;
      expect(setProp.id, const NativeNodeId(42));
      expect(setProp.name, 'backgroundColor');
      expect(setProp.value, const NativeValue.color(0xFF00FF00));
    });

    test('insert_child_basic matches canonical ABI byte layout', () {
      final batch = MutationBatch([
        const InsertChildMutation(
          parentId: NativeNodeId(1),
          childId: NativeNodeId(42),
          index: 0,
        ),
      ]);
      final encoded = const BinaryMutationBatchEncoder().encode(batch);
      final fixture = getFixture('insert_child_basic');

      expect(toHex(encoded), equals(fixture['expected_hex']));

      final decoded = const BinaryMutationBatchDecoder().decode(encoded);
      expect(decoded.mutations.length, 1);
      final insert = decoded.mutations[0] as InsertChildMutation;
      expect(insert.parentId, const NativeNodeId(1));
      expect(insert.childId, const NativeNodeId(42));
      expect(insert.index, 0);
    });

    test('register_event_tap matches canonical ABI byte layout', () {
      final batch = MutationBatch([
        const RegisterEventMutation(id: NativeNodeId(42), eventType: 'onTap'),
      ]);
      final encoded = const BinaryMutationBatchEncoder().encode(batch);
      final fixture = getFixture('register_event_tap');

      expect(toHex(encoded), equals(fixture['expected_hex']));

      final decoded = const BinaryMutationBatchDecoder().decode(encoded);
      expect(decoded.mutations.length, 1);
      final reg = decoded.mutations[0] as RegisterEventMutation;
      expect(reg.id, const NativeNodeId(42));
      expect(reg.eventType, 'onTap');
    });
  });
}
