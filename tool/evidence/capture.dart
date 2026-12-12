import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'common.dart';

/// Runs native test commands without interpreting their test results as visuals.
/// Background processes are always stopped, including on failed tests.
class LoggedProcess {
  LoggedProcess(this.process, this.sink, this.drained) {
    process.exitCode.then((code) => completedExitCode = code);
  }

  int? completedExitCode;

  final Process process;
  final IOSink sink;
  final Future<void> drained;

  static Future<LoggedProcess> start(
    List<String> args,
    String log, {
    void Function(String)? onLine,
  }) async {
    final file = File(log)..parent.createSync(recursive: true);
    final sink = file.openWrite();
    late final Process process;
    try {
      process = await Process.start(args.first, args.skip(1).toList());
    } catch (_) {
      await sink.close();
      rethrow;
    }
    Future<void> consume(Stream<List<int>> stream) async {
      await for (final line
          in stream.transform(utf8.decoder).transform(const LineSplitter())) {
        sink.writeln(line);
        onLine?.call(line);
      }
    }

    final drained =
        Future.wait([consume(process.stdout), consume(process.stderr)]).then((
          _,
        ) async {
          await sink.close();
        });
    return LoggedProcess(process, sink, drained);
  }

  Future<int> finish([Duration timeout = const Duration(minutes: 20)]) async {
    final code = await process.exitCode.timeout(timeout);
    await drained;
    return code;
  }

  Future<void> stop() async {
    final priorExit = completedExitCode;
    if (priorExit != null) {
      await drained;
      require(
        priorExit == 0,
        'Background process ${process.pid} exited $priorExit',
      );
      return;
    }
    process.kill(ProcessSignal.sigint);
    try {
      await finish(const Duration(seconds: 30));
    } on TimeoutException {
      process.kill(ProcessSignal.sigkill);
      await finish(const Duration(seconds: 10));
      throw StateError('Process ${process.pid} did not stop cleanly');
    }
  }
}

List<String> strings(Object? value) => (value as List).cast<String>();

/// JSON configuration permits the archived project/fixture to be restored at
/// any path. Commands are argument arrays, never evaluated as shell source.
Future<void> capture(Map<String, dynamic> config) async {
  final out = config['output'] as String;
  require(!Directory(out).existsSync(), 'Output must not exist: $out');
  Directory(out).createSync(recursive: true);
  final commandTimeout = Duration(
    seconds: config['commandTimeoutSeconds'] as int? ?? 1200,
  );
  final background = <LoggedProcess>[];
  final work = <Future<void>>[];
  final triggered = <int>{};
  final failures = <Object>[];
  final timestamps = <String, double>{};
  final start = DateTime.now().millisecondsSinceEpoch / 1000;
  LoggedProcess? test;
  int? code;

  try {
    for (final args in (config['before'] as List? ?? const [])) {
      await command(strings(args), timeout: commandTimeout);
    }
    for (final item in (config['background'] as List? ?? const [])) {
      final spec = item as Map<String, dynamic>;
      background.add(
        await LoggedProcess.start(
          strings(spec['command']),
          '$out/${spec['log']}',
        ),
      );
    }
    final triggers = (config['triggers'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    test = await LoggedProcess.start(
      strings(config['test']),
      '$out/test.log',
      onLine: (line) {
        for (var i = 0; i < triggers.length; i++) {
          final spec = triggers[i];
          final match = RegExp(spec['pattern'] as String).firstMatch(line);
          if (match == null ||
              (spec['once'] == true && triggered.contains(i))) {
            continue;
          }
          triggered.add(i);
          List<String> args() => strings(spec['command']).map((arg) {
            for (var group = 0; group <= match.groupCount; group++) {
              arg = arg.replaceAll('{$group}', match.group(group) ?? '');
            }
            return arg;
          }).toList();
          // Keep every failure observable; the test may emit multiple markers
          // before a delayed pressed-state capture completes.
          work.add(
            () async {
              await Future<void>.delayed(
                Duration(milliseconds: (spec['delayMs'] as int?) ?? 0),
              );
              if (spec['timestamp'] != null) {
                timestamps[spec['timestamp'] as String] =
                    DateTime.now().millisecondsSinceEpoch / 1000;
              }
              if (spec['background'] == true) {
                background.add(
                  await LoggedProcess.start(args(), '$out/${spec['log']}'),
                );
              } else {
                await command(args(), timeout: commandTimeout);
              }
            }().catchError((Object error) {
              failures.add(error);
            }),
          );
        }
      },
    );
    code = await test.finish(
      Duration(seconds: config['timeoutSeconds'] as int? ?? 1200),
    );
    await Future.wait(work);
    require(failures.isEmpty, failures.join("\n"));
    require(code == 0, 'Native test exited $code; see $out/test.log');
    final log = File('$out/test.log').readAsStringSync();
    for (final pattern
        in (config['requiredPatterns'] as List? ?? []).cast<String>()) {
      require(
        RegExp(pattern, multiLine: true).hasMatch(log),
        'Missing success evidence: $pattern',
      );
    }
    for (final pattern
        in (config['forbiddenPatterns'] as List? ?? []).cast<String>()) {
      require(
        !RegExp(pattern, multiLine: true).hasMatch(log),
        'Failure evidence: $pattern',
      );
    }
    for (var i = 0; i < triggers.length; i++) {
      require(
        triggers[i]['required'] != true || triggered.contains(i),
        'Required capture marker missing: ${triggers[i]['pattern']}',
      );
    }
  } finally {
    if (code == null && test != null) {
      try {
        await test.stop();
        code = await test.process.exitCode;
      } catch (error) {
        failures.add(error);
      }
    }
    await Future.wait(work);
    for (final args in (config['beforeStop'] as List? ?? const [])) {
      try {
        await command(strings(args), timeout: commandTimeout);
      } catch (error) {
        failures.add(error);
      }
    }
    for (final process in [
      if (code == null && test != null) test,
      ...background.reversed,
    ]) {
      try {
        await process.stop();
      } catch (error) {
        failures.add(error);
      }
    }
    // Restoration is unconditional; evidence collection in `after` is success-only.
    for (final args in (config['cleanup'] as List? ?? const [])) {
      try {
        await command(strings(args), timeout: commandTimeout);
      } catch (error) {
        failures.add(error);
        stderr.writeln('Cleanup failed: $error');
      }
    }
    writeJson('$out/run.json', {
      'start_unix': start,
      ...timestamps,
      'end_unix': DateTime.now().millisecondsSinceEpoch / 1000,
      'exit': code,
      'command': config['test'],
      'triggered': triggered.toList(),
      'failures': failures.map((e) => e.toString()).toList(),
    });
  }
  require(failures.isEmpty, failures.join('\n'));
  for (final args in (config['after'] as List? ?? const [])) {
    await command(strings(args), timeout: commandTimeout);
  }
  for (final path
      in (config['requiredFiles'] as List? ?? const []).cast<String>()) {
    require(
      File(path).existsSync() && File(path).lengthSync() > 0,
      'Missing/empty capture: $path',
    );
  }
}

Future<void> main(List<String> args) => entry(() async {
  require(
    args.length == 1,
    'Usage: dart tool/evidence/capture.dart CONFIG.json',
  );
  await capture(readJson(args.single) as Map<String, dynamic>);
});
