import 'dart:convert';
import 'dart:io';

void main() {
  const task = 'docs/tasks/app_bar_supplementary_content_2026-11-07';
  final ledger =
      jsonDecode(File('$task/RELOCATION.json').readAsStringSync())
          as Map<String, dynamic>;
  final entries = (ledger['files'] as List<dynamic>)
      .cast<Map<String, dynamic>>();

  for (final entry in entries) {
    final destination = entry['newPath'] as String;
    final original = entry['oldPath'] as String;
    final result = Process.runSync('shasum', ['-a', '256', destination]);

    if (result.exitCode != 0 ||
        !result.stdout.toString().startsWith('${entry['sha256']}  ') ||
        File(original).existsSync()) {
      throw StateError('Relocation integrity failed: $original → $destination');
    }
  }

  const responsibilities = [
    'app_bar_supplementary_content',
    'stretchable_image_decoration',
    'trailing_text_layout',
    'interactive_keyboard_geometry',
    'chat_example',
  ];
  var checkedLinks = 0;

  for (final responsibility in responsibilities) {
    final folder = Directory('docs/tasks/${responsibility}_2026-11-07');

    for (final file in folder.listSync().whereType<File>()) {
      if (!file.path.endsWith('.md')) continue;

      for (final match in RegExp(
        r'\]\(([^)]+)\)',
      ).allMatches(file.readAsStringSync())) {
        final target = match[1]!.split('#').first;

        if (target.isEmpty || Uri.parse(target).hasScheme) continue;

        final resolved = file.uri.resolve(target).toFilePath();
        checkedLinks += 1;

        if (!File(resolved).existsSync() && !Directory(resolved).existsSync()) {
          throw StateError('Missing link in ${file.path}: $target');
        }
      }
    }
  }

  stdout.writeln(
    '${entries.length} byte-preserved moves; $checkedLinks local links resolve.',
  );
}
