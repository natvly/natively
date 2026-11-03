// Inspects final containers and .app directories; does not modify artifacts.
import 'dart:convert';
import 'dart:io';

void main(List<String> args) {
  if (args.isEmpty) {
    stderr.writeln('Usage: dart verify_artifacts.dart <apk|aab|ipa|app> ...');
    exit(64);
  }
  const font = 'packages/natively_widgets/assets/MaterialIcons-Regular.otf';
  final source = Directory.fromUri(
    Platform.script.resolve('../../../packages/natively_widgets/assets/'),
  );
  final evidence = <Map<String, Object?>>[];
  for (final argument in args) {
    final file = File(argument).absolute;
    final app = Directory(argument).absolute;
    final directory = app.existsSync();
    final ios = directory || argument.endsWith('.ipa');
    final aab = argument.endsWith('.aab');
    final entries = directory
        ? app
              .listSync(recursive: true)
              .whereType<File>()
              .map((entry) => entry.path.substring(app.path.length + 1))
              .toList()
        : (Process.runSync('unzip', ['-Z1', file.path]).stdout as String)
              .split('\n')
              .where((entry) => entry.isNotEmpty && !entry.endsWith('/'))
              .toList();
    final assetRoots = entries
        .where(
          (entry) => entry.endsWith(
            ios
                ? 'NativelyAssets/font_manifest.json'
                : 'assets/natively_assets/font_manifest.json',
          ),
        )
        .toList();
    _require(assetRoots.length == 1, 'Exactly one native manifest: $argument');
    final root = assetRoots.single.replaceFirst('font_manifest.json', '');
    final packageRoot = '${root}packages/natively_widgets/assets/';

    List<int> read(String entry) {
      if (directory) return File('${app.path}/$entry').readAsBytesSync();
      final result = Process.runSync('unzip', [
        '-p',
        file.path,
        entry,
      ], stdoutEncoding: null);
      _require(result.exitCode == 0, 'Cannot read $entry');
      return result.stdout as List<int>;
    }

    final fonts = entries.where((entry) => entry.endsWith('/$font')).toList();
    _require(
      fonts.length == (ios ? 0 : 1),
      'Wrong Material font count: $fonts',
    );
    final manifest =
        jsonDecode(utf8.decode(read(assetRoots.single)))
            as Map<String, Object?>;
    final faces = (manifest['fonts'] as List).cast<Map<String, Object?>>();
    final material = faces
        .where(
          (face) =>
              face['package'] == 'natively_widgets' &&
              face['family'] == 'MaterialIcons',
        )
        .toList();
    _require(
      material.length == (ios ? 0 : 1),
      'Wrong native Material selector',
    );
    if (!ios) {
      _require(
        fonts.single == '$root$font',
        'Font is outside native loader root',
      );
      _require(material.single['asset'] == font, 'Wrong native font path');
      _require(
        material.single['sha256'] ==
            'd9865b671a09d683d13a863089d8825e0f61a37696ce5d7d448bc8023aa62453',
        'Font manifest hash differs from the unmodified font',
      );
      _require(
        base64Encode(read(fonts.single)) ==
            base64Encode(
              File(
                '${source.path}/MaterialIcons-Regular.otf',
              ).readAsBytesSync(),
            ),
        'Font bytes changed',
      );
    }
    for (final name in [
      'MaterialIcons_LICENSE.txt',
      'MaterialIcons_NOTICE.md',
    ]) {
      final matches = entries
          .where(
            (entry) =>
                entry.endsWith('/packages/natively_widgets/assets/$name'),
          )
          .toList();
      _require(matches.length == (ios ? 0 : 1), 'Wrong $name inventory');
      if (!ios) {
        _require(matches.single == '$packageRoot$name', 'Wrong notice path');
        _require(
          base64Encode(read(matches.single)) ==
              base64Encode(File('${source.path}/$name').readAsBytesSync()),
          '$name differs',
        );
      }
    }
    for (final name in ['NOTICE.md', 'FLUTTER_LICENSE']) {
      _require(
        base64Encode(read('$packageRoot$name')) ==
            base64Encode(File('${source.path}/$name').readAsBytesSync()),
        '$name differs',
      );
    }
    final notice = utf8.decode(read('${packageRoot}NOTICE.md'));
    _require(
      notice.contains('generated Dart Material icon identities') &&
          !notice.contains('Material Icons font by Google') &&
          !notice.contains('MaterialIcons_LICENSE'),
      'Obsolete combined notice',
    );
    final flutterPrefix = ios
        ? '${directory ? '' : 'Payload/Runner.app/'}Frameworks/App.framework/flutter_assets/'
        : '${aab ? 'base/' : ''}assets/flutter_assets/';
    final flutterManifest =
        jsonDecode(utf8.decode(read('${flutterPrefix}FontManifest.json')))
            as List;
    _require(
      !flutterManifest.any(
        (face) =>
            (face as Map)['family'] ==
            'packages/natively_widgets/MaterialIcons',
      ),
      'Stale Flutter manifest',
    );
    final compressedNotices = utf8.decode(
      gzip.decode(read('${flutterPrefix}NOTICES.Z')),
    );
    if (ios) {
      _require(
        !compressedNotices.contains('Material Icons font by Google') &&
            !compressedNotices.contains('MaterialIcons_LICENSE.txt'),
        'Obsolete font attribution in compressed Flutter notices',
      );
    }
    evidence.add({
      'artifact': directory ? app.path : file.path,
      'kind': ios ? (directory ? 'app' : 'ipa') : (aab ? 'aab' : 'apk'),
      'materialFonts': fonts,
      'nativeMaterialSelectors': material,
      'packagedNotices':
          entries
              .where(
                (entry) =>
                    entry.startsWith(packageRoot) && !entry.endsWith('.otf'),
              )
              .toList()
            ..sort(),
      'flutterMaterialSelectorAbsent': true,
      if (ios) 'obsoleteFontNoticeAbsentFromCompressedNotices': true,
      'checks': 'PASS',
    });
  }
  stdout.writeln(const JsonEncoder.withIndent('  ').convert(evidence));
}

void _require(bool condition, String message) {
  if (!condition) throw StateError(message);
}
