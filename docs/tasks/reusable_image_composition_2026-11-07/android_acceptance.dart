import 'dart:io';

const adb = '/Users/binemmanuel/Library/Android/sdk/platform-tools/adb';
final serial =
    Platform.environment['IMAGE_ACCEPTANCE_DEVICE'] ?? 'emulator-5556';
final evidence = Directory(
  Platform.environment['IMAGE_ACCEPTANCE_EVIDENCE'] ??
      '${File(Platform.script.toFilePath()).parent.path}/evidence/android-api24',
);

Future<String> command(List<String> args) async {
  final result = await Process.run(adb, ['-s', serial, ...args]);
  if (result.exitCode != 0) {
    throw StateError('${args.join(' ')}: ${result.stderr}');
  }
  return result.stdout as String;
}

Future<String> tree() async {
  await command(['shell', 'uiautomator', 'dump', '/sdcard/image-window.xml']);
  return command(['shell', 'cat', '/sdcard/image-window.xml']);
}

List<Map<String, String>> nodes(String xml) => [
  for (final node in RegExp(r'<node\s[^>]+>').allMatches(xml))
    {
      for (final a in RegExp(r'([\w-]+)="([^"]*)"').allMatches(node[0]!))
        a[1]!: a[2]!,
    },
];

Future<void> tap(String label, {int index = 0}) async {
  final matches = nodes(
    await tree(),
  ).where((n) => n['text'] == label || n['content-desc'] == label).toList();
  if (matches.length <= index) throw StateError('Missing $label ($index)');
  final bounds = RegExp(
    r'\d+',
  ).allMatches(matches[index]['bounds']!).map((m) => int.parse(m[0]!)).toList();
  await command([
    'shell',
    'input',
    'tap',
    '${(bounds[0] + bounds[2]) ~/ 2}',
    '${(bounds[1] + bounds[3]) ~/ 2}',
  ]);
}

Future<void> capture(String name) async {
  await File('${evidence.path}/$name.xml').writeAsString(await tree());
  final shot = await Process.run(adb, [
    '-s',
    serial,
    'exec-out',
    'screencap',
    '-p',
  ], stdoutEncoding: null);
  await File(
    '${evidence.path}/$name.png',
  ).writeAsBytes(shot.stdout as List<int>);
  await File(
    '${evidence.path}/$name-hierarchy.txt',
  ).writeAsString(await command(['shell', 'dumpsys', 'activity', 'top']));
  stdout.writeln('Captured $name');
}

Future<void> expectText(String text) async {
  final xml = await tree();
  if (!xml.contains(text)) throw StateError('Expected $text');
  stdout.writeln('Observed $text');
}

Future<void> main(List<String> args) async {
  await evidence.create(recursive: true);
  switch (args.first) {
    case 'capture':
      await capture(args[1]);
    case 'tap':
      await tap(args[1], index: args.length > 2 ? int.parse(args[2]) : 0);
    case 'exercise':
      await tap('Open profile');
      await tap('Open profile', index: 1);
      await expectText('Opened 11');
      await tap('Disable profile buttons');
      await tap('Open profile');
      await tap('Open profile', index: 1);
      await expectText('Opened 11');
      await capture('disabled');
      await tap('Enable profile buttons');
      await tap('Resize avatars');
      await tap('Toggle direction');
      await tap('Toggle theme');
      await tap('Toggle text size');
      await capture('rtl-large');
    case 'rapid':
      // Resolve coordinates once so the two real input events beat the delayed response.
      final xml = await tree();
      final n = nodes(xml).firstWhere((n) => n['text'] == 'Next source');
      final b = RegExp(
        r'\d+',
      ).allMatches(n['bounds']!).map((m) => int.parse(m[0]!)).toList();
      final x = '${(b[0] + b[2]) ~/ 2}';
      final y = '${(b[1] + b[3]) ~/ 2}';
      await command(['shell', 'input', 'tap', x, y]);
      await command(['shell', 'input', 'tap', x, y]);
      await capture('rapid-aba');
      await Future<void>.delayed(const Duration(seconds: 4));
      await capture('rapid-aba-settled');
      await expectText('Source 3: slow-a');
    case 'scroll':
      final xml = await tree();
      final n = nodes(xml).firstWhere((n) => n['scrollable'] == 'true');
      final b = RegExp(
        r'\d+',
      ).allMatches(n['bounds']!).map((m) => int.parse(m[0]!)).toList();
      await command([
        'shell',
        'input',
        'swipe',
        '${(b[0] + b[2]) ~/ 2}',
        '${b[3] - 100}',
        '${(b[0] + b[2]) ~/ 2}',
        '${b[1] + 100}',
        '700',
      ]);
      await capture(args.length > 1 ? args[1] : 'scrolled');
    default:
      throw ArgumentError(
        'capture NAME | tap LABEL [INDEX] | exercise | rapid | scroll [NAME]',
      );
  }
}
