import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'common.dart';

Future<void> main(List<String> args) => entry(() async {
  require(
    args.length == 1 && args.single != 'booted',
    'Usage: appearance_test.dart EXPLICIT_SIMULATOR',
  );
  final target = args.single;
  final prior = (await command([
    'xcrun',
    'simctl',
    'ui',
    target,
    'appearance',
  ])).stdout.toString().trim();
  final process = await Process.start(Platform.resolvedExecutable, [
    'tool/evidence/appearance.dart',
    target,
  ]);
  final ready = Completer<void>();
  final lines = process.stdout
      .transform(utf8.decoder)
      .transform(const LineSplitter())
      .listen((line) {
        if (line.startsWith('Appearance host:')) ready.complete();
      });
  final errors = process.stderr.transform(utf8.decoder).join();
  final client = HttpClient();
  try {
    await ready.future.timeout(const Duration(seconds: 10));
    for (final mode in ['dark', 'light', 'invalid']) {
      final request = await client.getUrl(
        Uri.parse('http://127.0.0.1:8769/$mode'),
      );
      final response = await request.close();
      await response.drain<void>();
      require(
        response.statusCode == (mode == 'invalid' ? 400 : 200),
        'Appearance response $mode',
      );
      if (mode != 'invalid') {
        require(
          (await command([
                'xcrun',
                'simctl',
                'ui',
                target,
                'appearance',
              ])).stdout.toString().trim() ==
              mode,
          'Appearance command not applied',
        );
      }
    }
    stdout.writeln(
      'PASS: appearance HTTP light/dark applied, invalid path rejected; prior appearance restored',
    );
  } finally {
    client.close(force: true);
    process.kill();
    await process.exitCode;
    await lines.cancel();
    require((await errors).isEmpty, 'Appearance server error');
    await command(['xcrun', 'simctl', 'ui', target, 'appearance', prior]);
  }
});
