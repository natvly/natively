import 'dart:convert';
import 'dart:io';

const _baseline = {
  'frameworkVersion': '3.47.2',
  'dartSdkVersion': '3.13.2',
  'frameworkRevision': 'd3b14c876900e553bc736ca19295fc09e3853e8e',
  'engineRevision': 'a804b261645ef8c13eb3d5c44a5c2fb0340c5539',
  'engineContentHash': '1cf1c4773fb941c4c74a7f8bb144a8837596c0f4',
};

Future<void> main(List<String> arguments) async {
  if (arguments.length != 1) {
    stderr.writeln('Usage: dart run_oracle.dart /path/to/pinned/flutter');
    exitCode = 64;
    return;
  }

  final task = File.fromUri(Platform.script).parent;
  final oracle = Directory('${task.path}/oracle');
  final evidence = Directory('${task.path}/evidence')
    ..createSync(recursive: true);
  final sdk = Directory(arguments.single).absolute;
  final flutter = '${sdk.path}/bin/flutter';
  final dart = '${sdk.path}/bin/dart';
  final versionResult = await Process.run(flutter, ['--version', '--machine']);
  if (versionResult.exitCode != 0) {
    stderr.write(versionResult.stderr);
    exitCode = versionResult.exitCode;
    return;
  }

  final version =
      jsonDecode(versionResult.stdout as String) as Map<String, dynamic>;
  for (final entry in _baseline.entries) {
    if (version[entry.key] != entry.value) {
      stderr.writeln('Pinned SDK mismatch: ${entry.key}');
      exitCode = 65;
      return;
    }
  }
  _writeJson('${evidence.path}/sdk-version.json', version);

  final commands = <({String name, String executable, List<String> args})>[
    (name: 'pub-get', executable: flutter, args: ['pub', 'get', '--offline']),
    (
      name: 'format',
      executable: dart,
      args: ['format', '--output=none', '--set-exit-if-changed', 'lib', 'test'],
    ),
    (name: 'analyze', executable: flutter, args: ['analyze', '--no-pub']),
    (
      name: 'test',
      executable: flutter,
      args: ['test', '--no-pub', '--reporter', 'expanded'],
    ),
  ];
  final results = <Map<String, Object?>>[];

  for (final command in commands) {
    final result = await Process.run(
      command.executable,
      command.args,
      workingDirectory: oracle.path,
    );
    File(
      '${evidence.path}/${command.name}.txt',
    ).writeAsStringSync('${result.stdout}\n${result.stderr}');
    results.add({
      'name': command.name,
      'arguments': command.args,
      'exitCode': result.exitCode,
    });
    stdout.writeln('${command.name}: ${result.exitCode}');
    if (result.exitCode != 0) {
      exitCode = result.exitCode;
      break;
    }
  }

  _writeJson('${evidence.path}/run-summary.json', {
    'recordedAtUtc': DateTime.now().toUtc().toIso8601String(),
    'baseline': _baseline,
    'scope': 'Flutter reference only; no Natively/native acceptance',
    'results': results,
  });
}

void _writeJson(String path, Object value) => File(
  path,
).writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(value)}\n');
