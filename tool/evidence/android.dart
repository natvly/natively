// UIAutomator exposes a finite attribute-only node format; no XML dependency.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'common.dart';
import 'measurements.dart';

String unescape(String value) => value.replaceAllMapped(
  RegExp(r'&(#x[0-9a-fA-F]+|#[0-9]+|amp|lt|gt|quot|apos);'),
  (m) {
    final s = m[1]!;
    if (s.startsWith('#')) {
      return String.fromCharCode(
        int.parse(
          s.substring(s.startsWith('#x') ? 2 : 1),
          radix: s.startsWith('#x') ? 16 : 10,
        ),
      );
    }
    return {'amp': '&', 'lt': '<', 'gt': '>', 'quot': '"', 'apos': "'"}[s]!;
  },
);

List<Map<String, String>> nodes(String xml) {
  require(xml.contains('</hierarchy>'), 'Incomplete UI hierarchy');
  return RegExp(r'<node\s[^>]*>')
      .allMatches(xml)
      .map(
        (m) => {
          for (final a in RegExp(r'([\w-]+)="([^"]*)"').allMatches(m[0]!))
            a[1]!: unescape(a[2]!),
        },
      )
      .toList();
}

List<int> bounds(Map<String, String> node) {
  final b = RegExp(
    r'-?\d+',
  ).allMatches(node['bounds'] ?? '').map((m) => int.parse(m[0]!)).toList();
  require(
    b.length == 4 && b[2] > b[0] && b[3] > b[1],
    'Invalid node bounds: $node',
  );
  return b;
}

class Android {
  Android(this.serial, this.output) {
    require(
      serial.startsWith('emulator-'),
      'This driver only operates an explicitly selected emulator',
    );
    Directory(output).createSync(recursive: true);
  }
  final String serial;
  final String output;
  int sequence = 0;

  Future<String> run(List<String> args) async =>
      (await command([
            executable('adb'),
            '-s',
            serial,
            ...args,
          ], timeout: const Duration(seconds: 15))).stdout
          as String;

  Future<List<Map<String, String>>> tree() async {
    await run([
      'shell',
      'uiautomator',
      'dump',
      '/sdcard/natively-evidence-ui.xml',
    ]);
    final xml = await run(['shell', 'cat', '/sdcard/natively-evidence-ui.xml']);
    File('$output/ui-${sequence++}.xml').writeAsStringSync(xml);
    return nodes(xml);
  }

  Future<Map<String, String>> wait(String label) async {
    final end = DateTime.now().add(const Duration(seconds: 15));
    do {
      final matches = (await tree())
          .where((n) => n['text'] == label || n['content-desc'] == label)
          .toList();
      require(matches.length <= 1, 'Ambiguous target $label');
      if (matches.length == 1) return matches.single;
      await Future<void>.delayed(const Duration(milliseconds: 250));
    } while (DateTime.now().isBefore(end));
    throw StateError('Absent target: $label');
  }

  Future<void> tapNode(Map<String, String> n) async {
    require(n['enabled'] != 'false', 'Disabled target: $n');
    final b = bounds(n);
    await run([
      'shell',
      'input',
      'tap',
      '${(b[0] + b[2]) ~/ 2}',
      '${(b[1] + b[3]) ~/ 2}',
    ]);
  }

  Future<void> tap(String label) async => tapNode(await wait(label));
  Future<void> key(String key) async {
    await run(['shell', 'input', 'keyevent', key]);
  }

  Future<bool> ime() async => (await run([
    'shell',
    'dumpsys',
    'input_method',
  ])).contains('mInputShown=true');

  Future<void> shot(String name) async {
    final r = await Process.run(executable('adb'), [
      '-s',
      serial,
      'exec-out',
      'screencap',
      '-p',
    ], stdoutEncoding: null);
    require(r.exitCode == 0, 'Screenshot failed: ${r.stderr}');
    final bytes = r.stdout as List<int>;
    final start = bytes.indexOf(137);
    require(
      start >= 0 && bytes.skip(start).take(4).join(',') == '137,80,78,71',
      'Missing PNG signature',
    );
    File('$output/$name.png').writeAsBytesSync(bytes.sublist(start));
  }

  Future<void> restart([
    String package = 'com.natively.acceptance.searchacceptance',
    String activity = 'com.natively.counter.MainActivity',
  ]) async {
    await run(['shell', 'am', 'force-stop', package]);
    await run(['shell', 'am', 'start', '-W', '-n', '$package/$activity']);
  }

  Future<void> query(String text) async {
    final edits = (await tree())
        .where((n) => n['class'] == 'android.widget.EditText')
        .toList();
    require(edits.length == 1, 'Expected exactly one native editor');
    await tapNode(edits.single);
    await run(['shell', 'input', 'keycombination', '113', '29']);
    await run(['shell', 'input', 'text', text]);
    final current = (await tree())
        .where(
          (n) =>
              n['class'] == 'android.widget.EditText' && n['focused'] == 'true',
        )
        .toList();
    require(
      current.length == 1 && current.single['text'] == text,
      'Query input did not reach editor',
    );
  }
}

Future<void> entries(Android a) async {
  require(
    (await a.run(['shell', 'wm', 'size'])).contains('1080x2424'),
    'Keyboard key coordinates require the archived 1080x2424 keyboard configuration',
  );
  for (final entry in ['adaptive', 'icon', 'field', 'none']) {
    for (final placement in ['automatic', 'appBar']) {
      final mode = '$entry $placement';
      await a.restart();
      await a.tap(mode);
      await a.wait('Open search');
      await a.shot('$mode-idle');
      if (entry == 'none') {
        await a.tap('Open search');
      } else if (entry == 'icon') {
        await a.tap('Search');
      } else {
        final targets = (await a.tree())
            .where(
              (n) =>
                  n['text'] == 'Search documents' ||
                  (n['resource-id'] ?? '').endsWith('search_bar'),
            )
            .toList();
        require(targets.isNotEmpty, 'Missing native search entry');
        await a.tapNode(targets.last);
      }
      await a.wait('Close search');
      await a.query('report');
      require(await a.ime(), 'Keyboard absent');
      await a.shot('$mode-keyboard');
      await a.run(['shell', 'input', 'tap', '995', '2220']);
      await a.wait('Submitted 1 report');
      await a.tap('report report result');
      await a.wait('Activated 1');
      await a.shot('$mode-results');
      await a.key('4');
      if ((await a.tree()).any((n) => n['text'] == 'Close search')) {
        await a.key('4');
      }
      await a.wait('Open search');
      await a.shot('$mode-dismissed');
      await a.tap('Open search');
      await a.wait('Close search');
      await a.tap('Remove page');
      await a.wait('Search entries');
    }
  }
}

Future<void> extra(Android a) async {
  await a.restart();
  await a.tap('none automatic');
  await a.tap('Open leading');
  await a.wait('Close search');
  await a.query('report');
  await a.wait('report report result');
  await a.shot('direct-light');
  await a.tap('Change active style');
  await a.shot('explicit-style');
  await a.tap('Change active style');
  await a.tap('Change active theme');
  await a.wait('report report result');
  await a.shot('dark-cleared');
  await a.tap('Change active theme');
  await a.query('error');
  await a.wait('Unable to load documents');
  await a.shot('error');
  await a.query('empty');
  await a.wait('No documents');
  await a.shot('empty');
  await a.query('team');
  await a.wait('team report result');
  await a.tap('Close search');
  await a.wait('Open search');
  await a.tap('Open action');
  await a.wait('Close search');
  await a.tap('Close search');
  await a.tap('Retention false');
  for (var i = 0; i < 2; i++) {
    await a.tap('Open search');
    await a.wait('Close search');
    await a.tap('Close search');
    await a.wait('Open search');
  }
  await a.tap('Inspect counts');
  await a.wait('Mounts 3 disposals 2');
  await a.wait('Submission 0 activation 0 leading 1 action 1');
  await a.shot('retained-counts');
  await a.tap('Retention true');
  await a.tap('Inspect counts');
  await a.wait('Mounts 3 disposals 3');
  await a.tap('Return home');
  await a.wait('Search entries');
}

Future<void> policy(Android a) async {
  final results = <Object>[];
  for (final mode in ['manual', 'onDrag', 'interactive']) {
    await a.tap('Policy $mode');
    await a.tap('Open programmatically');
    await a.query('report');
    require(await a.ime(), 'Missing keyboard');
    await a.shot('$mode-before');
    final b = bounds(await a.wait('Result 1'));
    final x = (b[0] + b[2]) ~/ 2;
    final y = (b[1] + b[3]) ~/ 2;
    await a.run([
      'shell',
      'input',
      'swipe',
      '$x',
      '$y',
      '$x',
      '${y + 220}',
      '650',
    ]);
    final after = await a.ime();
    require(after == (mode == 'manual'), 'Search dismissal policy $mode');
    await a.shot('$mode-after');
    await a.wait('report');
    if (after) await a.key('4');
    await a.tap('Back');
    await a.tap('Ordinary editor');
    await a.run(['shell', 'input', 'text', 'ordinary']);
    require(await a.ime(), 'Ordinary keyboard absent');
    final edit = (await a.tree()).singleWhere(
      (n) => n['class'] == 'android.widget.EditText',
    );
    final start = bounds(edit)[3] + 40;
    await a.run([
      'shell',
      'input',
      'swipe',
      '200',
      '$start',
      '200',
      '${start - 150}',
      '650',
    ]);
    final ordinary = await a.ime();
    require(ordinary == (mode == 'manual'), 'Ordinary dismissal policy $mode');
    await a.shot('$mode-ordinary-after');
    results.add({
      'policy': mode,
      'inputShownBefore': true,
      'inputShownAfter': after,
      'dragStart': [x, y],
      'query': 'report',
      'ordinaryInputShownAfter': ordinary,
    });
    if (ordinary) await a.key('4');
    await a.restart();
  }
  writeJson('${a.output}/android-policy-results.json', results);
}

Future<void> scaffold(Android a) async {
  const package = 'com.natively.comparison.natively_spacing_flutter_public';
  final interactions = <Object>[];
  final samples = <Object>[];
  Future<void> tap(String label) async {
    final ns = await a.tree();
    final n = ns.singleWhere(
      (n) =>
          n['package'] == package &&
          (n['text'] == label || n['content-desc'] == label),
    );
    final b = bounds(n);
    final v = bounds(
      ns.firstWhere((n) => n['class'] == 'android.widget.ScrollView'),
    );
    final x = (b[0] + b[2]) ~/ 2;
    final y = (b[1] + b[3]) ~/ 2;
    require(
      n['clickable'] == 'true' &&
          n['enabled'] == 'true' &&
          x >= v[0] &&
          x < v[2] &&
          y >= v[1] &&
          y < v[3],
      'Target outside current viewport: $label',
    );
    await a.tapNode(n);
    interactions.add({
      'title': label,
      'bounds': b,
      'viewport': v,
      'point': [x, y],
    });
    await Future<void>.delayed(const Duration(seconds: 1));
  }

  Future<void> sample(
    String name,
    bool safe,
    bool resize,
    bool keyboard,
  ) async {
    await Future<void>.delayed(const Duration(seconds: 2));
    for (var i = 0; i < 12; i++) {
      final log = await a.run(['logcat', '-d', '-v', 'brief']);
      List<Map<String, dynamic>> records(String marker) =>
          LineSplitter.split(log)
              .where((l) => l.contains('$marker {'))
              .map(
                (l) =>
                    jsonDecode(l.split('$marker ').last)
                        as Map<String, dynamic>,
              )
              .toList();
      final ps = records('FLUTTER_POLICY');
      final bs = records('FLUTTER_BODY_MEDIA');
      if (ps.isNotEmpty && bs.isNotEmpty) {
        final p = ps.last;
        final b = bs.last;
        final media = p['rootMedia'] as Map<String, dynamic>;
        final inset = (media['I'] as List)[3] as num;
        final h = (p['scaffold'] as List)[3] as num;
        if (p['safeBar'] == safe &&
            p['resize'] == resize &&
            (inset > 0) == keyboard &&
            b['safeBar'] == safe &&
            b['resize'] == resize &&
            (!keyboard || inset > h / 4)) {
          p['case'] = name;
          p['bodyMedia'] = b['media'];
          validateScaffold(p);
          await a.tree();
          if (name == 'bare-resize-hidden' ||
              name == 'safe-noresize-keyboard') {
            await a.shot(name);
          }
          File('${a.output}/public-runtime.log').writeAsStringSync(log);
          samples.add(p);
          writeJson('${a.output}/measurements.json', samples);
          return;
        }
      }
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    throw StateError('No settled current media: $name');
  }

  await a.run(['logcat', '-c']);
  await a.restart(package, '.MainActivity');
  await tap('Top: off');
  await tap('Bottom: off');
  await sample('bare-resize-hidden', false, true, false);
  await tap('Bar safe: off');
  await sample('safe-resize-hidden', true, true, false);
  await tap('Focus visible');
  await sample('safe-resize-keyboard', true, true, true);
  await tap('Bar safe: on');
  await sample('bare-resize-keyboard', false, true, true);
  await tap('Resize: on');
  await sample('bare-noresize-keyboard', false, false, true);
  await tap('Bar safe: off');
  await sample('safe-noresize-keyboard', true, false, true);
  await tap('Hide keyboard');
  await sample('safe-noresize-hidden', true, false, false);
  await tap('Bar safe: on');
  await sample('bare-noresize-hidden', false, false, false);
  writeJson('${a.output}/interactions.json', interactions);
}

Future<void> main(List<String> args) => entry(() async {
  require(
    args.length == 3,
    'Usage: dart tool/evidence/android.dart entries|extra|policy|scaffold EMULATOR_SERIAL OUTPUT',
  );
  final a = Android(args[1], args[2]);
  switch (args[0]) {
    case 'entries':
      await entries(a);
    case 'extra':
      await extra(a);
    case 'policy':
      await policy(a);
    case 'scaffold':
      await scaffold(a);
    default:
      throw ArgumentError('Unknown flow');
  }
  stdout.writeln('PASS ${args[0]}');
});
