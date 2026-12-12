import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'common.dart';

/// Stops only the remote screenrecord process started by this invocation.
Future<void> main(List<String> args) => entry(() async {
  require(
    args.length == 2 && RegExp(r'^emulator-\d+$').hasMatch(args[0]),
    'Usage: android_record.dart EMULATOR /sdcard/UNIQUE_NAME.mp4',
  );
  final remote = args[1];
  require(
    RegExp(r'^/sdcard/[a-zA-Z0-9_.-]+\.mp4$').hasMatch(remote),
    'Unsafe recording path',
  );
  final adb = [executable('adb'), '-s', args[0]];
  final pid = Completer<String>();
  var stopping = false;
  Future<void>? stop;
  final interrupt = ProcessSignal.sigint.watch().listen((_) {
    stopping = true;
    stop ??= () async {
      final value = await pid.future.timeout(const Duration(seconds: 10));
      await command([
        ...adb,
        'shell',
        'kill',
        '-2',
        value,
      ], timeout: const Duration(seconds: 15));
    }();
  });
  Process? recorder;
  try {
    recorder = await Process.start(adb.first, [
      ...adb.skip(1),
      'shell',
      'echo \$\$; exec screenrecord --bit-rate 3000000 $remote',
    ]);
    final output = () async {
      await for (final line
          in recorder!.stdout
              .transform(utf8.decoder)
              .transform(const LineSplitter())) {
        if (!pid.isCompleted && RegExp(r'^\d+$').hasMatch(line.trim())) {
          pid.complete(line.trim());
        }
        stdout.writeln(line);
      }
    }();
    final errors = stderr.addStream(recorder.stderr);
    final code = await recorder.exitCode;
    await output;
    await errors;
    if (stop != null) await stop;
    require(
      code == 0 || (stopping && [130, 143].contains(code)),
      'screenrecord exited $code',
    );
  } finally {
    await interrupt.cancel();
    recorder?.kill();
  }
});
