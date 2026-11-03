// Heterogeneous native evidence is checked against independent literal values.
// ignore_for_file: avoid_dynamic_calls
import 'dart:io';

import 'audit.dart';
import 'button_video.dart';
import 'common.dart';
import 'measurements.dart';
import 'range_video.dart';
import 'talkback.dart';

Future<void> main() => entry(() async {
  final tmp = Directory.systemTemp.createTempSync('evidence-analysis-');
  final root = tmp.path, dart = Platform.resolvedExecutable;
  var checks = 0;
  Future<void> run(List<String> args, {bool fails = false}) async {
    final p = await Process.run(args.first, args.skip(1).toList());
    require(
      fails ? p.exitCode != 0 : p.exitCode == 0,
      '${args.join(' ')}: ${p.stdout} ${p.stderr}',
    );
    checks++;
  }

  try {
    // A trace with independently chosen process IDs, swap IDs and durations.
    final trace = Directory('$root/trace')..createSync();
    File('${trace.path}/toc.xml').writeAsStringSync(
      '<trace-toc><start-date>2026-01-01T00:00:00Z</start-date></trace-toc>',
    );
    File('${trace.path}/test.log').writeAsStringSync(
      'RANGE_BEGIN time=1767225601.0\nRANGE_END time=1767225603.0\n',
    );
    writeJson('${trace.path}/attach.json', {'pid': 7});
    File('${trace.path}/display-probe.csv').writeAsStringSync(
      'epoch,offset,inset\n1767225601,10,5\nPAN,decelerating=true\n1767225603,20,6\n',
    );
    const schemas = [
      'hitches',
      'hitches-updates',
      'hitches-renders',
      'hitches-framewait',
      'hitches-gpu',
      'hitches-frame-lifetimes',
    ];
    for (final schema in schemas) {
      File('${trace.path}/$schema.xml').writeAsStringSync(
        '''<trace><schema><col><mnemonic>start</mnemonic></col><col><mnemonic>duration</mnemonic></col><col><mnemonic>process</mnemonic></col><col><mnemonic>swap-id</mnemonic></col></schema><row><v>2000000000</v><v>10000000</v><v id="p" fmt="App (7)">7</v><v>A</v></row><row><v>2500000000</v><v>20000000</v><v ref="p"/><v>A</v></row><row><v>2000000000</v><v>90000000</v><v fmt="Other (8)">8</v><v>B</v></row><row><v>5000000000</v><v>90000000</v><v ref="p"/><v>A</v></row></trace>''',
      );
    }
    await run([
      'swift',
      'tool/evidence/trace.swift',
      trace.path,
      '$root/trace.json',
    ]);
    final summary = readJson('$root/trace.json') as Map;
    for (final table
        in (summary['tables'] as Map).values.cast<Map<String, dynamic>>()) {
      require(
        table['count'] == 2 &&
            table['max_ms'] == 20 &&
            table['p95_ms'] == 10 &&
            table['over_8_333_ms'] == 2,
        'Trace filtering/statistics',
      );
    }
    require(
      jsonEqual(
        (summary['hitches'] as List)
            .first['associated_phases_ms']['hitches-gpu'],
        [10, 20],
      ),
      'Associated phases',
    );
    require(
      (summary['telemetry'] as Map)['first_offset'] == '10' &&
          (summary['telemetry'] as Map)['pans'] == 1,
      'Telemetry bounds',
    );
    checks++;
    final broken = File('${trace.path}/hitches.xml');
    broken.writeAsStringSync(
      broken.readAsStringSync().replaceAll('ref="p"', 'ref="missing"'),
    );
    await run([
      'swift',
      'tool/evidence/trace.swift',
      trace.path,
      '$root/bad.json',
    ], fails: true);

    // Red/white/blue intervals with exact half-second timestamps, lossless codec.
    final movie = '$root/screen.mp4';
    await run([
      executable('ffmpeg'),
      '-v',
      'error',
      '-f',
      'lavfi',
      '-i',
      'color=red:s=1320x2868:r=2:d=3,drawbox=color=white:t=fill:enable=between(n\\,2\\,3),drawbox=color=blue:t=fill:enable=gte(n\\,4)',
      '-c:v',
      'libx264',
      '-crf',
      '0',
      movie,
    ]);
    await run([
      dart,
      'tool/evidence/video.dart',
      'spine',
      movie,
      '$root/spine.json',
    ]);
    final spineResult = readJson('$root/spine.json') as Map;
    require(
      spineResult['frames'] == 30 &&
          (spineResult['complete_blank_candidates'] as List).length == 10,
      '10fps screening lost white interval',
    );
    checks++;
    await run([
      dart,
      'tool/evidence/video.dart',
      'white-rows',
      movie,
      '$root/rows.csv',
      '1',
      '1.5',
    ]);
    final rows = File('$root/rows.csv').readAsLinesSync();
    require(
      rows.length == 3 &&
          rows[1] == '1.000000,750,1' &&
          rows[2] == '1.500000,750,1',
      'Original interval/threshold semantics',
    );
    checks++;
    await run([
      dart,
      'tool/evidence/video.dart',
      'status-return',
      movie,
      '$root/status.json',
    ]);
    final status = readJson('$root/status.json') as Map;
    require(
      status['frames'] == 6 &&
          status['firstColoredFrame'] == 0 &&
          status['whiteInteriorCandidateFrames'] == 2 &&
          jsonEqual(status['spans'], [
            {
              'firstFrame': 2,
              'lastFrame': 3,
              'count': 2,
              'startPTS': 1.0,
              'endPTS': 1.5,
            },
          ]),
      'Status-return screening',
    );
    checks++;
    final range = Directory('$root/range')..createSync();
    File(movie).copySync('${range.path}/screen.mp4');
    writeJson('${range.path}/run.json', {'video_command_epoch': 100.0});
    File(
      '${range.path}/test.log',
    ).writeAsStringSync('RANGE_BEGIN time=100.0\nRANGE_END time=102.5\n');
    File('${range.path}/display-probe.csv').writeAsStringSync(
      'epoch,offset,height,width,decelerating\n100,0,2868,1320,false\n103,180,2868,1320,true\nPAN,decelerating=true\n',
    );
    await run([
      dart,
      'tool/evidence/range_video.dart',
      range.path,
      '$root/range.json',
    ]);
    final ranges = readJson('$root/range.json') as Map;
    require(
      ranges['frames_analyzed'] == 6 &&
          ranges['blank_candidate_frames'] == 2 &&
          ranges['decelerating_samples'] == 1 &&
          ranges['offset_end'] == 180,
      'Range correlation',
    );
    near((ranges['rows'] as List)[3]['offset'] as num, 90);
    checks++;
    require(interpolate(1, [0, 2], [0, 100]) == 50, 'Interpolation midpoint');
    final spans = activitySpans([0, 0, 0, 0, 0, 0, 0, 0, 20, 20, 20, 20]);
    require(
      jsonEqual(spans, [
        {'start': .13, 'duration': .07, 'max_delta': 20.0},
      ]),
      'EOF button span lost',
    );
    checks++;
    await run([
      dart,
      'tool/evidence/button_video.dart',
      movie,
      '$root/buttons.json',
    ]);
    require(
      (readJson('$root/buttons.json') as Map).length == 3,
      'Button crop inventory',
    );
    checks++;
    for (final runName in ['before4', 'after', 'after26']) {
      File('$root/control-$runName.log').writeAsStringSync(
        'IMAGE_RUN_BEGIN mode=empty date=1767225600\nIMAGE_RUN_END mode=empty date=1767225601\nIMAGE_RUN_BEGIN mode=images date=1767225600\nIMAGE_RUN_END mode=images date=1767225601\n',
      );
      File('$root/console-$runName.log').writeAsStringSync(
        '2026-01-01 01:00:00.100 IMG_RELEASE heldMS=10\n2026-01-01 01:00:00.200 IMG_RELEASE heldMS=30\n2026-01-01 01:00:00.300 IMG_PROGRESS requested=-5\n2026-01-01 01:00:00.400 IMG_BATCH batches=2 batchMS=3 loads=4 loadMS=5\n2026-01-01 01:00:02.000 IMG_RELEASE heldMS=999\n',
      );
    }
    final timings = imageTimings(root);
    final window = (timings['after'] as Map)['images'] as Map;
    require(
      window['hold_median_ms'] == 20 &&
          window['hold_p95_nearest_rank_ms'] == 30 &&
          window['max_requested_logical_pt'] == -5,
      'Timing distribution/timezone/window',
    );
    checks++;
    validateInstrumentation('OK (1 test)');
    for (final bad in [
      'no tests',
      'OK (1 test)\nFAILURES!!!',
      'OK (1 test)\nProcess crashed',
    ]) {
      var rejected = false;
      try {
        validateInstrumentation(bad);
      } catch (_) {
        rejected = true;
      }
      require(rejected, 'Instrumentation accepted $bad');
      checks++;
    }
    // Archived keyboard timeline must also match, not only the trace rows.
    const base = 'docs/tasks/phase_15_ios_keyboard_motion_evidence';
    final timeline = keyboardTimeline(
      File('$base/public-mounted.log').readAsStringSync(),
    );
    require(
      keyboardTimelineText(timeline) ==
          File('$base/timeline.txt').readAsStringSync(),
      'Archived timeline text parity',
    );
    checks++;
    await audit({
      'keyboard': {
        'log': '$base/public-mounted.log',
        'trace': '$base/trace.jsonl',
        'timelineText': '$base/timeline.txt',
        'records': 4510,
        'samples': 3996,
        'notifications': 4,
      },
    });
    checks++;
    stdout.writeln(
      'PASS: $checks independent media, trace, timing, instrumentation and archived timeline checks',
    );
  } finally {
    tmp.deleteSync(recursive: true);
  }
});
