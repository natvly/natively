import 'dart:io';
import 'common.dart';

const schemas = [
  'hitches',
  'hitches-updates',
  'hitches-renders',
  'hitches-framewait',
  'hitches-gpu',
  'hitches-frame-lifetimes',
];
Future<void> main(List<String> args) => entry(() async {
  require(
    args.length == 1,
    'Usage: dart tool/evidence/export_trace.dart CAPTURE_DIR',
  );
  final root = args.single;
  for (final name in ['toc', ...schemas]) {
    require(
      !File('$root/$name.xml').existsSync(),
      'Refusing to overwrite $name.xml',
    );
  }
  await command([
    'xcrun',
    'xctrace',
    'export',
    '--input',
    '$root/hitches.trace',
    '--toc',
    '--output',
    '$root/toc.xml',
  ]);
  require(
    File('$root/toc.xml').lengthSync() > 0,
    'Missing trace table of contents',
  );
  for (final schema in schemas) {
    await command([
      'xcrun',
      'xctrace',
      'export',
      '--input',
      '$root/hitches.trace',
      '--xpath',
      '/trace-toc/run[@number="1"]/data/table[@schema="$schema"]',
      '--output',
      '$root/$schema.xml',
    ]);
    require(
      File('$root/$schema.xml').lengthSync() > 0,
      'Missing trace table $schema',
    );
  }
});
