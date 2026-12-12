import 'package:natively/natively.dart';

import 'form_screen.dart';

// Seed only the system clipboard. Exercise insertion through the editor's native
// Paste menu, not a controller assignment or synthetic typing.
void main() {
  runApp(const FormScreen());
  final sample = List.generate(
    140,
    (index) =>
        'Paragraph ${index + 1}: Native editing keeps selection and scrolling '
        'under platform control.',
  ).join('\n');
  Clipboard.setData(ClipboardData(text: sample));
  if (Clipboard.getData(Clipboard.kTextPlain)?.text != sample) {
    throw StateError('Native clipboard did not retain the acceptance sample.');
  }
}
