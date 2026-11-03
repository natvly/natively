import 'dart:async';
import 'dart:convert';
import 'dart:io';
import '../../../../tool/evidence/common.dart';

Map<String, String> ini(String path) => {
  for (final line in File(path).readAsLinesSync().where((s) => s.contains('=')))
    line.substring(0, line.indexOf('=')).trim(): line
        .substring(line.indexOf('=') + 1)
        .trim(),
};

void validateInstrumentation(String output) {
  require(
    RegExp(r'OK \(\d+ tests?\)').hasMatch(output),
    'Instrumentation did not report passing tests',
  );
  require(
    !RegExp(
      r'FAILURES!!!|INSTRUMENTATION_FAILED|Process crashed|INSTRUMENTATION_ABORTED',
    ).hasMatch(output),
    'Instrumentation failed',
  );
}

Future<void> main(List<String> args) => entry(() async {
  require(
    args.length >= 3,
    'Usage: dart run tool/evidence/talkback.dart EMULATOR OUTPUT avatar|dart|search|entry [REFERENCE ENTRY PLACEMENT]',
  );
  final serial = args[0],
      output = Directory(args[1])..createSync(recursive: true),
      profile = args[2];
  require(
    RegExp(r'^emulator-\d+$').hasMatch(serial),
    'Only emulator console input is supported',
  );
  require(
    ['avatar', 'dart', 'search', 'entry', 'console-smoke'].contains(profile),
    'Unknown profile',
  );
  if (profile == 'entry') {
    require(args.length == 6, 'entry requires reference, entry and placement');
  }
  final adb = [executable('adb'), '-s', serial];
  final home = Platform.environment['HOME']!;
  final avd = (await command([
    ...adb,
    'emu',
    'avd',
    'name',
  ])).stdout.toString().split('\n').first.trim();
  final config = ini(
    '${ini('$home/.android/avd/$avd.ini')['path']}/config.ini',
  );
  final size = RegExp(r'(\d+)x(\d+)')
      .allMatches(
        (await command([...adb, 'shell', 'wm', 'size'])).stdout.toString(),
      )
      .last;
  final sx = int.parse(config['hw.lcd.width']!) / int.parse(size[1]!);
  final sy = int.parse(config['hw.lcd.height']!) / int.parse(size[2]!);
  final socket = await Socket.connect(
    '127.0.0.1',
    int.parse(serial.split('-').last),
    timeout: const Duration(seconds: 3),
  );
  final lines = StreamIterator(
    socket
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter()),
  );
  Future<void> response() async {
    while (await lines.moveNext().timeout(const Duration(seconds: 3))) {
      require(
        !lines.current.startsWith('KO'),
        'Emulator rejected command: ${lines.current}',
      );
      if (lines.current == 'OK') return;
    }
    throw StateError('Emulator console disconnected');
  }

  Future<void> send(String value) async {
    socket.write('$value\n');
    await response();
  }

  Future<void> contact(num x, num y, bool down) => send(
    'event mouse ${(x * sx).round()} ${(y * sy).round()} 0 ${down ? 1 : 0}',
  );
  Future<void> delay(int ms) =>
      Future<void>.delayed(Duration(milliseconds: ms));
  Future<void> gesture(String kind) async {
    if (kind.startsWith('EXPLORE ')) {
      final xy = kind.split(' ').skip(1).map(int.parse).toList();
      await contact(xy[0], xy[1], true);
      await delay(150);
      await contact(xy[0], xy[1], false);
    } else if (kind == 'DOUBLE_TAP') {
      for (var i = 0; i < 2; i++) {
        await contact(540, 808, true);
        await delay(50);
        await contact(540, 808, false);
        await delay(90);
      }
    } else {
      require(kind == 'RIGHT' || kind == 'LEFT', 'Unknown gesture $kind');
      final a = kind == 'RIGHT' ? 270 : 810, b = kind == 'RIGHT' ? 810 : 270;
      await contact(a, 808, true);
      for (var i = 1; i < 10; i++) {
        await delay(18);
        await contact(a + (b - a) * i / 9, 808, true);
      }
      await contact(b, 808, false);
    }
  }

  Process? log, runner;
  final events = File('${output.path}/events.log').openWrite();
  try {
    await response();
    await send(
      'auth ${File('$home/.emulator_console_auth_token').readAsStringSync().trim()}',
    );
    if (profile == 'console-smoke') {
      for (final name in ['RIGHT', 'LEFT', 'EXPLORE 200 300', 'DOUBLE_TAP']) {
        await gesture(name);
        events.writeln('Console acknowledged $name');
      }
      stdout.writeln(
        'PASS: emulator console gesture transport; not TalkBack acceptance',
      );
      return;
    }
    await command([...adb, 'logcat', '-c']);
    log = await Process.start(adb.first, [
      ...adb.skip(1),
      'logcat',
      '-v',
      'brief',
      '-s',
      'SEARCH_A11Y:I',
      '*:S',
    ]);
    final logErrors = log.stderr.transform(utf8.decoder).join();
    final listener = () async {
      await for (final line
          in log!.stdout
              .transform(utf8.decoder)
              .transform(const LineSplitter())) {
        events.writeln(line);
        if (line.contains('GESTURE ')) {
          await gesture(line.split('GESTURE ').last.trim());
        }
      }
    }();
    final className = profile == 'avatar'
        ? 'CircularProgressAcceptanceTest#talkBackPassiveOverflowTraversalAndActivation'
        : profile == 'dart'
        ? 'SearchDartAccessibilityAcceptanceTest#asynchronousFocusedResultRemoval'
        : 'SearchAccessibilityAcceptanceTest#matchedNativeTraversal';
    final ref = args.length > 3 ? args[3] : 'dart';
    runner = await Process.start(adb.first, [
      ...adb.skip(1),
      'shell',
      'am',
      'instrument',
      '-w',
      '-e',
      'class',
      'com.natively.android.$className',
      if (profile != 'avatar') ...['-e', 'reference', ref],
      if (profile == 'entry') ...[
        '-e',
        'entry',
        args[4],
        '-e',
        'placement',
        args[5],
      ],
      '${profile == 'avatar' ? 'com.natively.counter' : 'com.natively.counter'}.test/androidx.test.runner.AndroidJUnitRunner',
    ]);
    final text = runner.stdout.transform(utf8.decoder).join();
    final errors = runner.stderr.transform(utf8.decoder).join();
    await Future.wait([
      runner.exitCode.timeout(const Duration(minutes: 10)).then((code) async {
        final result = '${await text}\n${await errors}';
        File('${output.path}/result.log').writeAsStringSync(result);
        require(code == 0, 'adb instrumentation failed');
        validateInstrumentation(result);
        await delay(1000);
        log!.kill();
      }),
      listener,
    ], eagerError: true);
    await logErrors;
    if (profile == 'entry') {
      for (final name in ['traversal', 'activated', 'closed']) {
        await command([
          ...adb,
          'pull',
          '/sdcard/Android/data/com.natively.counter/files/search-a11y-$ref-$name.png',
          '${output.path}/$name.png',
        ]);
      }
    }
  } finally {
    runner?.kill();
    log?.kill();
    socket.destroy();
    await events.close();
  }
});
