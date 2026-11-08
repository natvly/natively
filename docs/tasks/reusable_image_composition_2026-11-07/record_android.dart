import 'dart:io';

/// Host-side timestamped recording for API 24 targets without a screenrecord encoder.
Future<void> main(List<String> args) async {
  final directory = await Directory.systemTemp.createTemp(
    'natively-image-recording-',
  );
  final clock = Stopwatch()..start();
  final samples = <(String, int)>[];
  final seconds = int.parse(args[0]);
  while (clock.elapsed.inSeconds < seconds) {
    final result = await Process.run(
      '/Users/binemmanuel/Library/Android/sdk/platform-tools/adb',
      ['-s', 'emulator-5556', 'exec-out', 'screencap', '-p'],
      stdoutEncoding: null,
    );
    if (result.exitCode != 0) throw StateError('${result.stderr}');
    final path = '${directory.path}/${samples.length}.png';
    await File(path).writeAsBytes(result.stdout as List<int>);
    samples.add((path, clock.elapsedMilliseconds));
    await Future<void>.delayed(const Duration(milliseconds: 120));
  }
  final manifest = StringBuffer('ffconcat version 1.0\n');
  for (var index = 0; index < samples.length; index++) {
    manifest.writeln("file '${samples[index].$1}'");
    if (index + 1 < samples.length) {
      manifest.writeln(
        'duration ${(samples[index + 1].$2 - samples[index].$2) / 1000}',
      );
    }
  }
  final list = File('${directory.path}/frames.txt');
  await list.writeAsString('$manifest');
  final encode = await Process.run('ffmpeg', [
    '-y',
    '-loglevel',
    'error',
    '-safe',
    '0',
    '-f',
    'concat',
    '-i',
    list.path,
    '-vf',
    'scale=540:-2,fps=10',
    '-c:v',
    'libx264',
    '-pix_fmt',
    'yuv420p',
    args[1],
  ]);
  if (encode.exitCode != 0) throw StateError('${encode.stderr}');
  stdout.writeln(
    '${samples.length} timestamped display samples in ${clock.elapsedMilliseconds} ms → ${args[1]}',
  );
  await directory.delete(recursive: true);
}
