import 'dart:async';
import 'dart:convert';
import 'dart:io';

void require(bool condition, Object message) {
  if (!condition) throw StateError('$message');
}

Future<ProcessResult> command(
  List<String> args, {
  String? cwd,
  Duration timeout = const Duration(minutes: 20),
}) async {
  require(args.isNotEmpty, 'Empty command');
  final process = await Process.start(
    args.first,
    args.skip(1).toList(),
    workingDirectory: cwd,
  );
  final output = process.stdout.transform(utf8.decoder).join();
  final errors = process.stderr.transform(utf8.decoder).join();
  late final ProcessResult result;
  try {
    result = await (() async => ProcessResult(
      process.pid,
      await process.exitCode,
      await output,
      await errors,
    ))().timeout(timeout);
  } on TimeoutException {
    process.kill(ProcessSignal.sigkill);
    await process.exitCode;
    rethrow;
  }
  require(
    result.exitCode == 0,
    '${args.join(' ')} failed (${result.exitCode}): ${result.stderr}\n${result.stdout}',
  );
  return result;
}

String executable(String name) =>
    Platform.environment[name.toUpperCase()] ?? name;

dynamic readJson(String path) => jsonDecode(File(path).readAsStringSync());

void writeJson(String path, Object? value) {
  final file = File(path);
  file.parent.createSync(recursive: true);
  file.writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(value)}\n',
  );
}

double rounded(num value, int digits) =>
    double.parse(value.toStringAsFixed(digits));

void near(num actual, num expected, [double tolerance = .01]) =>
    require((actual - expected).abs() < tolerance, '$actual != $expected');

bool jsonEqual(Object? a, Object? b) {
  if (a is Map && b is Map) {
    return a.length == b.length &&
        a.keys.every((k) => b.containsKey(k) && jsonEqual(a[k], b[k]));
  }
  if (a is List && b is List) {
    return a.length == b.length &&
        List.generate(a.length, (i) => i).every((i) => jsonEqual(a[i], b[i]));
  }
  return a == b;
}

Future<void> entry(Future<void> Function() body) async {
  try {
    await body();
  } catch (error, stack) {
    stderr.writeln(error);
    if (Platform.environment['EVIDENCE_DEBUG'] == '1') stderr.writeln(stack);
    exitCode = 1;
  }
}
