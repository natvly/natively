import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object> encode(TextEditingValue value) => {
  'text': value.text,
  'base': value.selection.baseOffset,
  'extent': value.selection.extentOffset,
  'upstream': value.selection.affinity == TextAffinity.upstream,
  'directional': value.selection.isDirectional,
  'start': value.composing.start,
  'end': value.composing.end,
};

void main() {
  test('records pinned formatter behavior from public APIs', () {
    final cases = <Map<String, Object?>>[];
    void record(
      Map<String, Object?> configuration,
      TextInputFormatter formatter,
      TextEditingValue oldValue,
      TextEditingValue newValue,
    ) {
      cases.add({
        ...configuration,
        'old': encode(oldValue),
        'new': encode(newValue),
        'result': encode(formatter.formatEditUpdate(oldValue, newValue)),
      });
    }

    for (final text in [
      'abc12def34',
      '12abc34',
      '😀🇳🇬👨‍👩‍👧‍👦e\u0301éx',
      '123456',
      '1a2b3',
      '',
      'ab\ncd',
      'aaaa',
    ]) {
      final selections = [
        const TextSelection.collapsed(offset: -1),
        TextSelection.collapsed(offset: 0),
        TextSelection.collapsed(offset: text.length),
        TextSelection(
          baseOffset: text.length,
          extentOffset: text.length ~/ 2,
          affinity: TextAffinity.upstream,
          isDirectional: true,
        ),
      ];
      for (final selection in selections) {
        for (final composing in [
          TextRange.empty,
          TextRange(start: 0, end: text.length),
          TextRange.collapsed(text.length ~/ 2),
        ]) {
          final next = TextEditingValue(
            text: text,
            selection: selection,
            composing: composing,
          );
          for (final limit in [0, 5, text.length + 1]) {
            cases.add({
              'kind': 'truncate',
              'limit': limit,
              'new': encode(next),
              'result': encode(
                LengthLimitingTextInputFormatter.truncate(next, limit),
              ),
            });
          }
          for (final pattern in ['[0-9]', '[a-z]+', 'a', '', '\n']) {
            for (final allow in [true, false]) {
              for (final replacement in ['', '*', 'XYZ']) {
                record(
                  {
                    'kind': 'filter',
                    'pattern': pattern,
                    'allow': allow,
                    'replacement': replacement,
                  },
                  FilteringTextInputFormatter(
                    RegExp(pattern),
                    allow: allow,
                    replacementString: replacement,
                  ),
                  TextEditingValue.empty,
                  next,
                );
              }
            }
          }
          for (final mode in MaxLengthEnforcement.values) {
            for (final old in [
              TextEditingValue.empty,
              const TextEditingValue(
                text: '12345',
                selection: TextSelection.collapsed(offset: 2),
              ),
              const TextEditingValue(
                text: '12345',
                selection: TextSelection(baseOffset: 1, extentOffset: 4),
              ),
              const TextEditingValue(
                text: '123456',
                selection: TextSelection.collapsed(offset: 6),
                composing: TextRange(start: 1, end: 6),
              ),
            ]) {
              record(
                {'kind': 'length', 'limit': 5, 'mode': mode.name},
                LengthLimitingTextInputFormatter(5, maxLengthEnforcement: mode),
                old,
                next,
              );
            }
          }
        }
      }
    }
    print('NATIVELY_TEXT_FIELD_ORACLE=${jsonEncode({'cases': cases})}');
  });
}
