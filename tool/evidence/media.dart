import 'dart:io';
import 'common.dart';

/// Native video extraction and side-by-side assembly. Timings are supplied by
/// the retained evidence recipe, never inferred from a passing test outcome.
Future<void> media(Map<String, dynamic> c) async {
  final ffmpeg = executable('ffmpeg');
  final out = c['output'] as String;
  require(!Directory(out).existsSync(), 'Output must not exist: $out');
  Directory(out).createSync(recursive: true);
  final cells = <Map<String, Object?>>[];
  for (final raw in c['frames'] as List? ?? []) {
    final f = raw as Map<String, dynamic>;
    final path = '$out/${f['name']}.png';
    final sampled = f['frameIndex'] != null;
    if (sampled) {
      require(
        f['frameIndex'] is int &&
            (f['frameIndex'] as int) >= 0 &&
            (f['sampleFps'] as num) > 0,
        'Invalid sampled-frame selection',
      );
    }
    final filters = [
      if (sampled) 'fps=${f['sampleFps']},select=eq(n\\,${f['frameIndex']})',
      if (f['filter'] != null) f['filter'] as String,
    ];
    await command([
      ffmpeg,
      '-v',
      'error',
      '-y',
      if (!sampled) ...['-ss', '${f['time']}'],
      '-i',
      f['video'] as String,
      '-frames:v',
      '1',
      if (filters.isNotEmpty) ...['-vf', filters.join(',')],
      path,
    ]);
    require(File(path).lengthSync() > 0, 'Missing extracted frame');
    if (f['box'] != null) {
      cells.add({
        'image': path,
        'box': f['box'],
        'label': f['label'] ?? f['name'],
        if (f['crop'] != null) 'crop': f['crop'],
      });
    }
  }
  if (c['sheet'] != null) {
    final sheet = Map<String, dynamic>.from(c['sheet'] as Map);
    sheet['cells'] = [...cells, ...(sheet['cells'] as List? ?? [])];
    final path = '$out/sheet-config.json';
    writeJson(path, sheet);
    await command([
      'swift',
      'tool/evidence/images.swift',
      'sheet',
      path,
      '$out/contact-sheet.png',
    ]);
  }
  for (final raw in c['motions'] as List? ?? []) {
    final m = raw as Map<String, dynamic>;
    final inputs = (m['inputs'] as List).cast<Map<String, dynamic>>();
    require(inputs.length == 2, 'Motion comparisons require two sources');
    final args = [ffmpeg, '-v', 'error', '-y'];
    final filters = <String>[];
    for (var i = 0; i < 2; i++) {
      final v = inputs[i];
      args.addAll([
        '-ss',
        '${v['start']}',
        '-t',
        '${v['duration']}',
        '-i',
        v['video'] as String,
      ]);
      filters.add(
        '[$i:v]setpts=PTS-STARTPTS,fps=20,${v['filter']},setsar=1,tpad=stop_mode=clone:stop_duration=${m['duration']}[v$i]',
      );
    }
    filters.add('[v0][v1]hstack=inputs=2[v]');
    args.addAll([
      '-filter_complex',
      filters.join(';'),
      '-map',
      '[v]',
      '-t',
      '${m['duration']}',
      '-an',
      '-c:v',
      'libx264',
      '-crf',
      '28',
      '-pix_fmt',
      'yuv420p',
      '$out/${m['name']}.mp4',
    ]);
    await command(args);
    await command([
      ffmpeg,
      '-v',
      'error',
      '-y',
      '-i',
      '$out/${m['name']}.mp4',
      '-vf',
      'fps=1,scale=289:320,tile=6x2',
      '-frames:v',
      '1',
      '$out/${m['name']}-contact.png',
    ]);
  }
  require(
    (c['frames'] as List? ?? []).isNotEmpty ||
        c['sheet'] != null ||
        (c['motions'] as List? ?? []).isNotEmpty,
    'Empty media recipe',
  );
  writeJson('$out/media-recipe.json', c);
}

Future<void> main(List<String> args) => entry(() async {
  require(args.length == 1, 'Usage: dart tool/evidence/media.dart CONFIG.json');
  await media(readJson(args.single) as Map<String, dynamic>);
});
