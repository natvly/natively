import 'dart:convert';
import 'dart:typed_data';

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

Uint8List encodeEdit(TextEditingValue value) {
  final text = utf8.encode(value.text);
  final bytes = Uint8List(20 + text.length);
  final data = ByteData.sublistView(bytes)
    ..setUint32(0, text.length, Endian.little);
  bytes.setRange(4, 4 + text.length, text);
  for (final (index, offset) in [
    value.selection.baseOffset,
    value.selection.extentOffset,
    value.composing.start,
    value.composing.end,
  ].indexed) {
    data.setInt32(4 + text.length + index * 4, offset, Endian.little);
  }
  return bytes;
}

TextEditingValue value(
  String text, [
  int? caret,
  TextRange composing = TextRange.empty,
]) => TextEditingValue(
  text: text,
  selection: TextSelection.collapsed(offset: caret ?? text.length),
  composing: composing,
);

// Reuses the native event/snapshot harness exercised by text_field_test.dart.
(NativeControlRootElement, NativeNodeId) mountEditor(Widget field) {
  final root = NativeControlRoot(child: field).createElement()
    ..mount(null, null);
  root.layoutNode.attach(LayoutOwner());
  root.layoutNode.layout(BoxConstraints.tight(const Size(200, 100)));
  final snapshot = root.materialiseIncremental(
    const NativeTreeSnapshot.empty(),
  );
  final id = snapshot.nodes.values
      .singleWhere(
        (node) =>
            node.viewType == const NativeViewType('UITextField') ||
            node.viewType == const NativeViewType('NativelyTextView'),
      )
      .id;
  addTearDown(() {
    root.deactivate();
    root.unmount();
  });
  return (root, id);
}

void propose(
  NativeControlRootElement root,
  NativeNodeId id,
  TextEditingValue edit,
) => root.dispatchEvent(
  NativeEventDescriptor(nodeId: id, eventType: 'edit'),
  encodeEdit(edit),
);

void main() {
  test('controller adoption and complete observation precede scheduling', () {
    final controller = TextEditingController();
    final (root, id) = mountEditor(
      TextField(
        controller: controller,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      ),
    );
    final before = root.materialiseIncremental(
      const NativeTreeSnapshot.empty(),
    );
    var notifications = 0;
    root.onWorkScheduled = () {
      notifications++;
      expect(
        controller.value,
        value('12', 1, const TextRange(start: 0, end: 2)),
      );
      final observed = root
          .captureNativeObservations(before)
          .snapshot[id]!
          .properties;
      expect(observed['text'], const NativeStringValue('1a2'));
      expect(observed['selectionBase'], const NativeIntValue(2));
      expect(observed['composingEnd'], const NativeIntValue(3));
    };
    propose(root, id, value('1a2', 2, const TextRange(start: 0, end: 3)));
    expect(notifications, 1);
    root.onWorkScheduled = null;
  });

  test(
    'replacement editor never inherits observations from old native lifetime',
    () {
      final controller = TextEditingController();
      final (root, oldId) = mountEditor(TextField(controller: controller));
      final before = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      propose(root, oldId, value('old proposal'));
      final oldCapture = root.captureNativeObservations(before);
      root.update(
        NativeControlRoot(
          child: TextField(controller: controller, maxLines: 5),
        ),
      );
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 100)));
      final replacement = root.materialiseIncremental(before);
      final newId = replacement.nodes.values
          .singleWhere(
            (node) => node.viewType == const NativeViewType('NativelyTextView'),
          )
          .id;
      expect(newId, isNot(oldId));
      propose(root, newId, value('new lifetime'));
      propose(root, oldId, value('stale callback'));
      oldCapture.acknowledge();
      final newCapture = root.captureNativeObservations(replacement);
      expect(
        newCapture.snapshot[newId]!.properties['text'],
        const NativeStringValue('new lifetime'),
      );
      expect(newCapture.snapshot[oldId], isNull);
      expect(controller.text, 'new lifetime');
      expect(root.hasPendingNativeChanges, isTrue);
    },
  );

  test(
    'immutable capture acknowledgment never clears a newer equal observation',
    () {
      final controller = TextEditingController();
      final (root, id) = mountEditor(TextField(controller: controller));
      var committed = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      propose(root, id, value('123'));
      final first = root.captureNativeObservations(committed);
      committed = root.materialiseIncremental(committed);
      var scheduled = 0;
      root.onWorkScheduled = () {
        scheduled++;
      };
      // Equal data is still a new generation and must survive the old callback.
      propose(root, id, value('123'));
      final second = root.captureNativeObservations(committed);
      committed = root.materialiseIncremental(committed);
      first.acknowledge();
      expect(root.hasPendingNativeChanges, isTrue);
      expect(scheduled, greaterThan(0));
      expect(
        first.snapshot[id]!.properties['text'],
        const NativeStringValue('123'),
      );
      second.acknowledge();
      expect(root.hasPendingNativeChanges, isFalse);
    },
  );

  test(
    'failed capture retains observations; retry corrects latest proposal only',
    () {
      final controller = TextEditingController();
      final (root, id) = mountEditor(
        TextField(
          controller: controller,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        ),
      );
      final before = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      propose(root, id, value('1a'));
      final failed = root.captureNativeObservations(before);
      root.materialiseIncremental(before);
      root.rollbackPendingMutations();
      expect(root.hasPendingNativeChanges, isTrue);
      propose(root, id, value('1a2b'));
      final retry = root.captureNativeObservations(before);
      final desired = root.materialiseIncremental(before);
      expect(
        failed.snapshot[id]!.properties['text'],
        const NativeStringValue('1a'),
      );
      final edits = const NativeDiffer()
          .diff(
            previous: retry.snapshot,
            next: desired,
            changeSet: root.changeSet,
          )
          .mutations
          .whereType<SetPropertyMutation>()
          .toList();
      expect(
        edits.where((m) => m.name == 'text').single.value,
        const NativeStringValue('12'),
      );
      expect(
        edits.where((m) => m.name == 'selectionBase').single.value,
        const NativeIntValue(2),
      );
      retry.acknowledge();
      expect(root.hasPendingNativeChanges, isFalse);
    },
  );

  test(
    'accepted latest proposal cancels correction and programmatic override wins',
    () {
      final controller = TextEditingController();
      final (root, id) = mountEditor(
        TextField(
          controller: controller,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        ),
      );
      var previous = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      propose(root, id, value('1a'));
      propose(root, id, value('12'));
      var capture = root.captureNativeObservations(previous);
      var desired = root.materialiseIncremental(previous);
      expect(
        const NativeDiffer()
            .diff(
              previous: capture.snapshot,
              next: desired,
              changeSet: root.changeSet,
            )
            .mutations,
        isEmpty,
      );
      capture.acknowledge();
      previous = desired;
      propose(root, id, value('123'));
      controller.value = value('application', 4);
      capture = root.captureNativeObservations(previous);
      desired = root.materialiseIncremental(previous);
      final edits = const NativeDiffer()
          .diff(
            previous: capture.snapshot,
            next: desired,
            changeSet: root.changeSet,
          )
          .mutations
          .whereType<SetPropertyMutation>();
      expect(
        edits.where((m) => m.name == 'text').single.value,
        const NativeStringValue('application'),
      );
      expect(
        edits.where((m) => m.name == 'selectionBase').single.value,
        const NativeIntValue(4),
      );
    },
  );

  test('ordered formatters share old value and implicit limit runs last', () {
    final controller = TextEditingController.fromValue(value('old'));
    final calls = <String>[];
    final (root, id) = mountEditor(
      TextField(
        controller: controller,
        maxLength: 5,
        maxLengthEnforcement: MaxLengthEnforcement.enforced,
        inputFormatters: [
          TextInputFormatter.withFunction((old, next) {
            calls.add('A:${old.text}:${next.text}');
            return value('abcdef');
          }),
          TextInputFormatter.withFunction((old, next) {
            calls.add('B:${old.text}:${next.text}');
            return value('12${next.text}');
          }),
        ],
      ),
    );
    propose(root, id, value('proposal'));
    expect(calls, ['A:old:proposal', 'B:old:abcdef']);
    expect(controller.value, value('12abc'));
  });

  test(
    'selection-only updates bypass formatters and controller writes always bypass',
    () {
      var calls = 0;
      final controller = TextEditingController.fromValue(value('123'));
      final (root, id) = mountEditor(
        TextField(
          controller: controller,
          maxLength: 3,
          inputFormatters: [
            TextInputFormatter.withFunction((old, next) {
              calls++;
              return next;
            }),
          ],
        ),
      );
      propose(root, id, value('123', 1));
      expect(calls, 0);
      controller.value = value('abcdef');
      expect(controller.text, 'abcdef');
      expect(calls, 0);
    },
  );

  test('composition commit applies limit without a text change', () {
    final controller = TextEditingController();
    final (root, id) = mountEditor(
      TextField(
        controller: controller,
        maxLength: 3,
        maxLengthEnforcement: MaxLengthEnforcement.truncateAfterCompositionEnds,
      ),
    );
    propose(root, id, value('abcde', 5, const TextRange(start: 0, end: 5)));
    expect(controller.text, 'abcde');
    expect(controller.value.composing, const TextRange(start: 0, end: 5));
    propose(root, id, value('abcde'));
    expect(controller.value, value('abc'));
  });

  for (final options in [(false, 1, null), (true, 1, null), (false, 5, 1)]) {
    test(
      'filtering native paste/middle/replacement secure=${options.$1}, lines=${options.$2}',
      () {
        final controller = TextEditingController();
        final changes = <String>[];
        final (root, id) = mountEditor(
          TextField(
            controller: controller,
            obscureText: options.$1,
            maxLines: options.$2,
            minLines: options.$3,
            autofillHints: const [AutofillHints.username],
            onChanged: changes.add,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          ),
        );
        propose(root, id, value('abc12def34'));
        expect(controller.value, value('1234'));
        propose(root, id, value('12a34', 3));
        expect(controller.value, value('1234', 2));
        propose(root, id, value('12534', 3));
        expect(controller.value, value('12534', 3));
        propose(root, id, value('1x9y4', 4));
        expect(controller.value, value('194', 2));
        expect(changes, ['1234', '12534', '194']);
      },
    );
  }

  test(
    'TextFormField forwards formatting and validator sees accepted text',
    () {
      final controller = TextEditingController();
      String? validated;
      final (root, id) = mountEditor(
        TextFormField(
          controller: controller,
          maxLength: 3,
          maxLengthEnforcement: MaxLengthEnforcement.enforced,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          validator: (text) {
            validated = text;
            return null;
          },
        ),
      );
      propose(root, id, value('a1b2c3d4'));
      expect(controller.value, value('123'));
      FormFieldState<String>? fieldState;
      void findField(Element element) {
        if (element is StatefulElement &&
            element.state is FormFieldState<String>) {
          fieldState = element.state as FormFieldState<String>;
        }
        element.visitChildren(findField);
      }

      findField(root);
      expect(fieldState!.validate(), isTrue);
      expect(validated, '123');
    },
  );

  test('noMaxLength and none allow overflow; invalid lengths fail', () {
    for (final limit in [null, TextField.noMaxLength, 3]) {
      final controller = TextEditingController();
      final (root, id) = mountEditor(
        TextField(
          controller: controller,
          maxLength: limit,
          maxLengthEnforcement: MaxLengthEnforcement.none,
        ),
      );
      propose(root, id, value('😀🇳🇬👨‍👩‍👧‍👦éabcdef'));
      expect(controller.text, '😀🇳🇬👨‍👩‍👧‍👦éabcdef');
    }
    expect(() => TextField(maxLength: 0), throwsA(isA<AssertionError>()));
    expect(() => TextFormField(maxLength: -2), throwsA(isA<AssertionError>()));
  });

  test('native proposal rejected to prior committed value is corrected', () {
    const accepted = TextEditingValue(
      text: '12',
      selection: TextSelection.collapsed(offset: 2),
    );
    final controller = TextEditingController.fromValue(accepted);
    final root = NativeControlRoot(
      child: TextField(
        controller: controller,
        onChanged: (_) => controller.value = accepted,
      ),
    ).createElement()..mount(null, null);
    root.layoutNode.attach(LayoutOwner());
    root.layoutNode.layout(BoxConstraints.tight(const Size(200, 48)));
    final before = root.materialiseIncremental(
      const NativeTreeSnapshot.empty(),
    );
    final id = before.nodes.values
        .singleWhere(
          (node) => node.viewType == const NativeViewType('UITextField'),
        )
        .id;
    root.dispatchEvent(
      NativeEventDescriptor(nodeId: id, eventType: 'edit'),
      encodeEdit(
        const TextEditingValue(
          text: '12a',
          selection: TextSelection.collapsed(offset: 3),
        ),
      ),
    );
    final after = root.materialiseIncremental(before);
    final mutations = [
      ...const NativeDiffer()
          .diff(
            previous: root.captureNativeObservations(before).snapshot,
            next: after,
            changeSet: root.changeSet,
          )
          .mutations,
      ...root.stagePendingMutations(),
    ];
    expect(controller.value, accepted);
    expect(
      mutations.whereType<SetPropertyMutation>().where((m) => m.name == 'text'),
      hasLength(1),
      reason:
          'native text is 12a even though the committed Dart snapshot is 12',
    );
  });
}
