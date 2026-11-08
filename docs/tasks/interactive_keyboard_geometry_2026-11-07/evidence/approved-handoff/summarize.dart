import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

void main(List<String> arguments) {
  final rows = File(arguments.single).readAsLinesSync().map((s) => jsonDecode(s) as Map<String, dynamic>).toList();
  var lastTop = -1.0;
  var maxError = 0.0;
  var count = 0;
  final identities = <Object?>{};
  for (final row in rows) {
    final t = row['t'] as num;
    if (t > 23) break;
    final guide = row['observationPaint'] as List;
    final editor = row['editorPaint'] as List;
    final model = row['observationModel'] as List;
    if (editor.length != 4 || guide.length != 4) continue;
    identities.add(row['editor']);
    final top = (guide[1] as num).toDouble();
    if (top < 921 && row['focused'] == true) {
      final error = (top - (editor[1] as num) - (editor[3] as num) - 2).abs();
      maxError = math.max(maxError,error);
      count++;
    }
    if ((top-lastTop).abs()>8 || lastTop<0) {
      print('t=${t.toStringAsFixed(3)} guide=${top.toStringAsFixed(2)} model=${model[1]} editorY=${editor[1]} h=${editor[3]} focus=${row['focused']}');
      lastTop=top;
    }
  }
  print('identities=$identities focusedVisibleSamples=$count maxEdgeError=$maxError');
}
