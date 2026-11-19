// Rich/plain text transition mutation tests for Natively widgets.
//
// Ensures plain and attributed text share one logical native content property so
// deterministic property ordering can never clear a replacement value.

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

void main() {
  group('Rich Text Mutation Minimality', () {
    test('plain Text to Text.rich replaces one text property in place', () {
      final root = const NativeControlRoot(
        child: Text('Plain'),
      ).createElement();
      final engine = NativelyEngine(layoutOwner: LayoutOwner());
      engine.rootElement = root;
      root.mount(null, null);
      root.layoutNode.attach(engine.layoutOwner!);
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 50)));

      final before = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final textId = before.nodes.values
          .firstWhere((node) => node.viewType.value == 'NativeParagraph')
          .id;

      root.update(
        const NativeControlRoot(
          child: Text.rich(
            TextSpan(
              text: 'Rich',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ),
      );

      engine.layoutOwner!.flushLayout();
      final after = root.materialiseIncremental(before);
      final batch = engine.differ.diff(previous: before, next: after);

      final textMutations = batch.mutations
          .whereType<SetPropertyMutation>()
          .where((mutation) => mutation.name == 'text')
          .toList();
      expect(textMutations, hasLength(1));
      expect(textMutations.single.id, textId);
      expect(textMutations.single.value, isA<NativeAttributedTextValue>());
      expect(textMutations.single.value.isNull, isFalse);
      expect(batch.mutations.any((m) => m is CreateNodeMutation), isFalse);
      expect(batch.mutations.any((m) => m is DeleteNodeMutation), isFalse);
    });

    test('Text.rich to plain Text replaces one text property in place', () {
      final root = const NativeControlRoot(
        child: Text.rich(TextSpan(text: 'Rich')),
      ).createElement();
      final engine = NativelyEngine(layoutOwner: LayoutOwner());
      engine.rootElement = root;
      root.mount(null, null);
      root.layoutNode.attach(engine.layoutOwner!);
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 50)));

      final before = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final textId = before.nodes.values
          .firstWhere((node) => node.viewType.value == 'NativeParagraph')
          .id;

      root.update(const NativeControlRoot(child: Text('Plain')));

      engine.layoutOwner!.flushLayout();
      final after = root.materialiseIncremental(before);
      final batch = engine.differ.diff(previous: before, next: after);

      final textMutations = batch.mutations
          .whereType<SetPropertyMutation>()
          .where((mutation) => mutation.name == 'text')
          .toList();
      expect(textMutations, hasLength(1));
      expect(
        textMutations.single,
        SetPropertyMutation(
          id: textId,
          name: 'text',
          value: const NativeStringValue('Plain'),
        ),
      );
      expect(batch.mutations.any((m) => m is CreateNodeMutation), isFalse);
      expect(batch.mutations.any((m) => m is DeleteNodeMutation), isFalse);
    });
  });
}
