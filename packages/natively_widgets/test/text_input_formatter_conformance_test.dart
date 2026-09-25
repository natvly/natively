import 'dart:convert';
import 'dart:io';

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

TextEditingValue decode(Map<String, dynamic> value) => TextEditingValue(
  text: value['text'] as String,
  selection: TextSelection(
    baseOffset: value['base'] as int,
    extentOffset: value['extent'] as int,
    affinity: value['upstream'] == true
        ? TextAffinity.upstream
        : TextAffinity.downstream,
    isDirectional: value['directional'] as bool,
  ),
  composing: TextRange(start: value['start'] as int, end: value['end'] as int),
);

void main() {
  var directory = Directory.current;
  while (!File(
    '${directory.path}/tool/flutter_text_field_oracle/fixtures/text_input_formatters.json',
  ).existsSync()) {
    if (directory.parent.path == directory.path) {
      throw StateError('Oracle fixture not found');
    }
    directory = directory.parent;
  }
  final fixture =
      jsonDecode(
            File(
              '${directory.path}/tool/flutter_text_field_oracle/fixtures/text_input_formatters.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>;
  final cases = fixture['cases'] as List<dynamic>;
  test(
    'complete editing values match ${cases.length} pinned Flutter oracle cases',
    () {
      for (final (index, dynamic raw) in cases.indexed) {
        final row = raw as Map<String, dynamic>;
        if (row['kind'] == 'truncate') {
          expect(
            LengthLimitingTextInputFormatter.truncate(
              decode(row['new'] as Map<String, dynamic>),
              row['limit'] as int,
            ),
            decode(row['result'] as Map<String, dynamic>),
            reason: 'oracle case $index: $row',
          );
          continue;
        }
        final TextInputFormatter formatter = row['kind'] == 'filter'
            ? FilteringTextInputFormatter(
                RegExp(row['pattern'] as String),
                allow: row['allow'] as bool,
                replacementString: row['replacement'] as String,
              )
            : LengthLimitingTextInputFormatter(
                row['limit'] as int,
                maxLengthEnforcement: MaxLengthEnforcement.values.byName(
                  row['mode'] as String,
                ),
              );
        expect(
          formatter.formatEditUpdate(
            decode(row['old'] as Map<String, dynamic>),
            decode(row['new'] as Map<String, dynamic>),
          ),
          decode(row['result'] as Map<String, dynamic>),
          reason: 'oracle case $index: $row',
        );
      }
    },
  );
}
