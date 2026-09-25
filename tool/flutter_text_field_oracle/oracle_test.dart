import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('record TextField geometry', (tester) async {
    final results = <String, Object?>{};

    Future<void> record(
      String name,
      Widget field, {
      bool focus = false,
      Map<String, Finder> additionalRects = const <String, Finder>{},
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(useMaterial3: true),
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(width: 300, child: field),
            ),
          ),
        ),
      );
      await tester.pump();
      if (focus) {
        await tester.tap(find.byType(TextField));
        await tester.pump();
      }

      final fieldRect = tester.getRect(find.byType(TextField));
      final editableFinder = find.byType(EditableText);
      final editableRect = tester.getRect(editableFinder);
      final editable = tester.allRenderObjects
          .whereType<RenderEditable>()
          .single;
      final caret = editable.getLocalRectForCaret(
        TextPosition(offset: editable.selection!.extentOffset),
      );
      final result = <String, Object?>{
        'field': _rect(fieldRect),
        'editable': _rect(editableRect),
        'caret': _rect(caret),
        'horizontal_scroll_extent': editable.maxScrollExtent,
      };
      for (final entry in additionalRects.entries) {
        result[entry.key] = _rect(tester.getRect(entry.value));
      }
      results[name] = result;
    }

    await record(
      'default_single_line',
      const TextField(decoration: InputDecoration(hintText: 'First Field')),
    );
    await record(
      'padding_10_font_20_hint',
      const TextField(
        style: TextStyle(fontSize: 20),
        decoration: InputDecoration(
          hintText: 'First Field',
          contentPadding: EdgeInsets.all(10),
        ),
      ),
    );
    await record(
      'collapsed_single_line',
      const TextField(
        decoration: InputDecoration.collapsed(hintText: 'Collapsed'),
      ),
    );
    await record(
      'is_collapsed_with_explicit_padding',
      const TextField(
        decoration: InputDecoration(
          hintText: 'Collapsed padded',
          isCollapsed: true,
          contentPadding: EdgeInsets.fromLTRB(3, 5, 7, 9),
        ),
      ),
    );
    await record(
      'outline_default_padding',
      const TextField(
        decoration: InputDecoration(
          hintText: 'Outlined',
          border: OutlineInputBorder(),
        ),
      ),
    );
    await record(
      'outline_horizontal_only_padding',
      const TextField(
        decoration: InputDecoration(
          hintText: 'Outlined',
          contentPadding: EdgeInsets.symmetric(horizontal: 10),
          border: OutlineInputBorder(),
        ),
      ),
    );
    await record(
      'asymmetric_directional_large_hint',
      const DirectionalTextField(),
    );
    await record(
      'all_widget_slots_ltr',
      const TextField(
        decoration: InputDecoration(
          prefixIcon: SizedBox(
            key: ValueKey<String>('prefixIcon'),
            width: 24,
            height: 24,
          ),
          prefix: SizedBox(
            key: ValueKey<String>('prefix'),
            width: 20,
            height: 18,
          ),
          suffix: SizedBox(
            key: ValueKey<String>('suffix'),
            width: 22,
            height: 18,
          ),
          suffixIcon: SizedBox(
            key: ValueKey<String>('suffixIcon'),
            width: 24,
            height: 24,
          ),
        ),
      ),
      additionalRects: <String, Finder>{
        'prefixIcon': find.byKey(const ValueKey<String>('prefixIcon')),
        'prefix': find.byKey(const ValueKey<String>('prefix')),
        'suffix': find.byKey(const ValueKey<String>('suffix')),
        'suffixIcon': find.byKey(const ValueKey<String>('suffixIcon')),
      },
    );
    await record(
      'all_widget_slots_rtl',
      const Directionality(
        textDirection: TextDirection.rtl,
        child: TextField(
          decoration: InputDecoration(
            prefixIcon: SizedBox(
              key: ValueKey<String>('prefixIconRtl'),
              width: 24,
              height: 24,
            ),
            prefix: SizedBox(
              key: ValueKey<String>('prefixRtl'),
              width: 20,
              height: 18,
            ),
            suffix: SizedBox(
              key: ValueKey<String>('suffixRtl'),
              width: 22,
              height: 18,
            ),
            suffixIcon: SizedBox(
              key: ValueKey<String>('suffixIconRtl'),
              width: 24,
              height: 24,
            ),
          ),
        ),
      ),
      additionalRects: <String, Finder>{
        'prefixIcon': find.byKey(const ValueKey<String>('prefixIconRtl')),
        'prefix': find.byKey(const ValueKey<String>('prefixRtl')),
        'suffix': find.byKey(const ValueKey<String>('suffixRtl')),
        'suffixIcon': find.byKey(const ValueKey<String>('suffixIconRtl')),
      },
    );

    final longController = TextEditingController(
      text:
          'A long single-line value that is much wider than its viewport. '
          'It must scroll horizontally without changing height.',
    );
    longController.selection = TextSelection.collapsed(
      offset: longController.text.length,
    );
    await record(
      'long_single_line_focused',
      TextField(
        controller: longController,
        style: const TextStyle(fontSize: 20),
        decoration: const InputDecoration(contentPadding: EdgeInsets.all(10)),
      ),
      focus: true,
    );
    longController.dispose();

    final multilineController = TextEditingController(
      text: 'First line\nSecond line\nThird line',
    );
    await record(
      'multiline_three_lines',
      TextField(
        controller: multilineController,
        maxLines: null,
        style: const TextStyle(fontSize: 20),
        decoration: const InputDecoration(contentPadding: EdgeInsets.all(10)),
      ),
    );
    multilineController.dispose();

    await record(
      'fixed_three_lines_empty',
      const TextField(
        maxLines: 3,
        style: TextStyle(fontSize: 20),
        decoration: InputDecoration(contentPadding: EdgeInsets.all(10)),
      ),
    );

    final fixedOneLineController = TextEditingController(text: 'First line');
    await record(
      'fixed_three_lines_one_line_content',
      TextField(
        controller: fixedOneLineController,
        maxLines: 3,
        style: const TextStyle(fontSize: 20),
        decoration: const InputDecoration(contentPadding: EdgeInsets.all(10)),
      ),
    );
    fixedOneLineController.dispose();

    final fixedFiveLinesController = TextEditingController(
      text: 'First line\nSecond line\nThird line\nFourth line\nFifth line',
    );
    fixedFiveLinesController.selection = TextSelection.collapsed(
      offset: fixedFiveLinesController.text.length,
    );
    await record(
      'fixed_three_lines_five_line_content',
      TextField(
        controller: fixedFiveLinesController,
        maxLines: 3,
        style: const TextStyle(fontSize: 20),
        decoration: const InputDecoration(contentPadding: EdgeInsets.all(10)),
      ),
      focus: true,
    );
    fixedFiveLinesController.dispose();

    for (final minimum in [1, 3, 5]) {
      for (final count in [1, 2, 3, 4, 5, 7]) {
        final controller = TextEditingController(
          text: List.filled(count, 'line').join('\n'),
        );
        await record(
          'min_${minimum}_max_5_content_$count',
          TextField(
            controller: controller,
            minLines: minimum,
            maxLines: 5,
            style: const TextStyle(fontSize: 20),
            decoration: null,
          ),
        );
        controller.dispose();
      }
    }
    // Isolate decoration spacing from the reserved multiline viewport.
    for (final minimum in <int?>[null, 1, 2]) {
      for (final count in [1, 5, 7]) {
        for (final padding in <String, EdgeInsets?>{
          'default': null,
          'zero': EdgeInsets.zero,
          '12': const EdgeInsets.all(12),
        }.entries) {
          final controller = TextEditingController(
            text: List.filled(count, 'line').join('\n'),
          );
          await record(
            'outline_min_${minimum}_max_5_content_${count}_padding_${padding.key}',
            TextField(
              controller: controller,
              minLines: minimum,
              maxLines: 5,
              decoration: InputDecoration(
                border: const OutlineInputBorder(),
                contentPadding: padding.value,
              ),
            ),
          );
          controller.dispose();
        }
      }
    }
    for (final maximum in [1, 5]) {
      await record(
        'outline_hint_max_$maximum',
        TextField(
          key: ValueKey('outline_hint_max_$maximum'),
          maxLines: maximum,
          decoration: const InputDecoration(
            hintText: 'Transition hint',
            filled: true,
            border: OutlineInputBorder(),
          ),
        ),
        additionalRects: {'hint': find.text('Transition hint')},
      );
    }
    final unboundedController = TextEditingController(
      text: List.filled(7, 'line').join('\n'),
    );
    await record(
      'min_1_max_null_content_7',
      TextField(
        controller: unboundedController,
        minLines: 1,
        maxLines: null,
        style: const TextStyle(fontSize: 20),
        decoration: null,
      ),
    );
    unboundedController.dispose();

    // ignore: avoid_print
    print(
      'NATIVELY_TEXT_FIELD_ORACLE=${jsonEncode(<String, Object?>{
        'category': 'text_field_geometry',
        'constraints': <String, Object?>{'width': 300.0},
        'cases': results,
      })}',
    );
  });
}

Map<String, double> _rect(Rect rect) => <String, double>{
  'left': rect.left,
  'top': rect.top,
  'width': rect.width,
  'height': rect.height,
};

final class DirectionalTextField extends StatelessWidget {
  const DirectionalTextField({super.key});

  @override
  Widget build(BuildContext context) => const Directionality(
    textDirection: TextDirection.rtl,
    child: TextField(
      style: TextStyle(fontSize: 30),
      decoration: InputDecoration(
        hintText: 'Large hint',
        hintStyle: TextStyle(fontSize: 36),
        contentPadding: EdgeInsetsDirectional.fromSTEB(3, 7, 11, 9),
      ),
    ),
  );
}
