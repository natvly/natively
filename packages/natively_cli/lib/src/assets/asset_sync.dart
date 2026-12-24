import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Result of synchronising assets declared under `natively.assets`.
class NativelyAssetSyncResult {
  const NativelyAssetSyncResult({
    required this.assetCount,
    required this.configured,
    required this.platforms,
  });

  /// Number of distinct project assets copied to each available native target.
  final int assetCount;

  /// Whether `pubspec.yaml` contains a `natively.assets` declaration.
  final bool configured;

  /// Native platform asset bundles updated by this synchronisation.
  final List<String> platforms;
}

/// Synchronises `natively.assets` into Natively-owned native asset bundles.
///
/// Phase 9 intentionally supports the conventional block-list form only:
///
/// ```yaml
/// natively:
///   assets:
///     - assets/
///     - branding/logo.png
/// ```
///
/// Asset keys stay project-relative. Native hosts hide their managed bundle
/// prefixes so `AssetImage('assets/photo.jpg')` has the same key on Android
/// and iOS.
NativelyAssetSyncResult syncNativelyAssets(Directory projectDirectory) {
  final project = projectDirectory.absolute;
  final pubspec = File('${project.path}/pubspec.yaml');
  if (!pubspec.existsSync()) {
    throw StateError('No pubspec.yaml found in ${project.path}.');
  }

  final manifest = _NativelyAssetManifest.parse(pubspec.readAsStringSync());
  final assets = _resolveAssets(project, manifest.entries);
  if (assets.containsKey('font_manifest.json')) {
    throw const FormatException(
      'font_manifest.json is reserved for bundled font identity.',
    );
  }
  final nativeOnlyAssets = <String>{};
  final fonts = _resolveFonts(project, assets, nativeOnlyAssets);
  final fontManifest = jsonEncode({'version': 1, 'fonts': fonts});
  if (fonts.length > 256 || utf8.encode(fontManifest).length > 1024 * 1024) {
    throw const FormatException('Bundled font manifest exceeds native limits.');
  }
  final platforms = <String>[];

  final androidApp = Directory('${project.path}/android/app');
  if (androidApp.existsSync()) {
    final root = Directory(
      '${project.path}/android/app/src/main/assets/natively_assets',
    );
    _replaceManagedDirectory(root, assets, fontManifest: fontManifest);
    platforms.add('android');
  }

  final iosRunner = Directory('${project.path}/ios/Runner');
  if (iosRunner.existsSync()) {
    final root = Directory('${project.path}/ios/Runner/NativelyAssets');
    // ADR-0038: iOS icons are SF Symbols only, so Natively's own Material icon
    // font is not bundled or registered there. Application and other package
    // fonts are unchanged.
    final iosFonts = [
      for (final face in fonts)
        if (!_isAndroidOnlyIconFont(face)) face,
    ];
    final excluded = {
      for (final face in fonts)
        if (_isAndroidOnlyIconFont(face)) face['asset'],
    };
    if (excluded.contains(
      'packages/natively_widgets/assets/MaterialIcons-Regular.otf',
    )) {
      excluded.add(
        'packages/natively_widgets/assets/MaterialIcons_LICENSE.txt',
      );
      excluded.add('packages/natively_widgets/assets/MaterialIcons_NOTICE.md');
    }
    // Code attribution and its Flutter BSD license remain on both platforms.
    _replaceManagedDirectory(
      root,
      {
        for (final entry in assets.entries)
          if (!excluded.contains(entry.key)) entry.key: entry.value,
      },
      preservePlaceholder: true,
      fontManifest: jsonEncode({'version': 1, 'fonts': iosFonts}),
    );
    platforms.add('ios');
  }

  if (nativeOnlyAssets.contains(
    'packages/natively_widgets/assets/MaterialIcons-Regular.otf',
  )) {
    _invalidateLegacyMaterialFontOutputs(project);
  }

  return NativelyAssetSyncResult(
    assetCount: assets.length,
    configured: manifest.configured,
    platforms: List.unmodifiable(platforms),
  );
}

void _invalidateLegacyMaterialFontOutputs(Directory project) {
  final cache = Directory('${project.path}/.dart_tool/flutter_build');
  if (!cache.existsSync()) return;
  final projectRoot = '${project.resolveSymbolicLinksSync()}/';
  const fontKey = 'packages/natively_widgets/assets/MaterialIcons-Regular.otf';
  const assetStamps = {
    'copy_assets.stamp',
    'android_asset_bundle.stamp',
    'aot_android_asset_bundle.stamp',
    'debug_ios_bundle_flutter_assets.stamp',
    'profile_ios_bundle_flutter_assets.stamp',
    'release_ios_bundle_flutter_assets.stamp',
  };
  for (final generation in cache.listSync(followLinks: false)) {
    if (generation is! Directory) continue;
    for (final name in assetStamps) {
      final stamp = File('${generation.path}/$name');
      if (!stamp.existsSync()) continue;
      // These are disposable toolchain caches; malformed stamps are left to
      // Flutter to rebuild. Never inspect or mutate an app, archive or IPA.
      Object? decoded;
      try {
        decoded = jsonDecode(stamp.readAsStringSync());
      } on FormatException {
        continue;
      }
      if (decoded is! Map || decoded['outputs'] is! List) continue;
      for (final output in decoded['outputs'] as List) {
        if (output is! String ||
            !output.endsWith('/flutter_assets/$fontKey') ||
            output.contains('.app/') ||
            output.contains('.xcarchive/')) {
          continue;
        }
        final font = File(output);
        if (FileSystemEntity.typeSync(output, followLinks: false) !=
                FileSystemEntityType.file ||
            !font.resolveSymbolicLinksSync().startsWith(projectRoot)) {
          continue;
        }
        final manifest = File(
          '${output.substring(0, output.length - fontKey.length)}FontManifest.json',
        );
        if (!manifest.existsSync()) continue;
        Object? faces;
        try {
          faces = jsonDecode(manifest.readAsStringSync());
        } on FormatException {
          continue;
        }
        if (faces is! List ||
            !faces.any(
              (face) =>
                  face is Map &&
                  face['family'] == 'packages/natively_widgets/MaterialIcons' &&
                  face['fonts'] is List &&
                  (face['fonts'] as List).any(
                    (entry) => entry is Map && entry['asset'] == fontKey,
                  ),
            )) {
          continue;
        }
        // Dependency pubspecs are absent from this runtime's asset depfile.
        // A missing recorded output forces its existing asset target to rerun,
        // regenerate manifests and clean obsolete outputs. Application requests
        // are read again by Flutter and restored from their declarations.
        font.deleteSync();
      }
    }
  }
}

Map<String, File> _resolveAssets(Directory project, List<String> entries) {
  final assets = <String, File>{};

  for (final entry in entries) {
    final relative = _normaliseAssetPath(entry);
    final sourcePath = '${project.path}/$relative';
    final type = FileSystemEntity.typeSync(sourcePath, followLinks: false);

    switch (type) {
      case FileSystemEntityType.file:
        assets[relative] = File(sourcePath);
        break;
      case FileSystemEntityType.directory:
        final directory = Directory(sourcePath);
        for (final entity in directory.listSync(
          recursive: true,
          followLinks: false,
        )) {
          if (entity is Link) {
            throw StateError(
              'Natively asset directories cannot contain symbolic links: '
              '${_projectRelative(project, entity.path)}',
            );
          }
          if (entity is! File) continue;
          final childRelative = _projectRelative(project, entity.path);
          assets[childRelative] = entity;
        }
        break;
      case FileSystemEntityType.link:
        throw StateError(
          'Natively asset entries cannot be symbolic links: "$entry".',
        );
      case FileSystemEntityType.notFound:
        throw StateError(
          'Natively asset "$entry" does not exist. Paths under '
          'natively.assets are resolved relative to pubspec.yaml.',
        );
      default:
        throw StateError(
          'Natively asset "$entry" is not a regular file or directory.',
        );
    }
  }

  final orderedKeys = assets.keys.toList()..sort();
  return {for (final key in orderedKeys) key: assets[key]!};
}

String _projectRelative(Directory project, String path) {
  final prefix = '${project.path.replaceAll('\\', '/')}/';
  final absolute = File(path).absolute.path.replaceAll('\\', '/');
  if (!absolute.startsWith(prefix)) {
    throw StateError('Natively asset escaped the project directory: $path');
  }
  return absolute.substring(prefix.length);
}

String _normaliseAssetPath(String raw) {
  final path = raw.trim();
  if (path.isEmpty) {
    throw const FormatException(
      'natively.assets entries must be non-empty relative paths.',
    );
  }
  if (path.contains('\\')) {
    throw FormatException(
      'Natively asset paths must use forward slashes: "$raw".',
    );
  }
  if (path.startsWith('/') || RegExp(r'^[A-Za-z]:/').hasMatch(path)) {
    throw FormatException(
      'Natively asset paths must be relative to pubspec.yaml: "$raw".',
    );
  }

  final withoutTrailingSlash = path.endsWith('/')
      ? path.substring(0, path.length - 1)
      : path;
  final segments = withoutTrailingSlash.split('/');
  if (segments.isEmpty ||
      segments.any(
        (segment) => segment.isEmpty || segment == '.' || segment == '..',
      )) {
    throw FormatException('Natively asset path is not portable: "$raw".');
  }

  return segments.join('/');
}

/// Natively's Material icon font, rendered only by the Android icon path.
bool _isAndroidOnlyIconFont(Map<String, Object?> face) =>
    face['package'] == 'natively_widgets' &&
    face['family'] == 'MaterialIcons' &&
    face['asset'] ==
        'packages/natively_widgets/assets/MaterialIcons-Regular.otf';

void _replaceManagedDirectory(
  Directory root,
  Map<String, File> assets, {
  bool preservePlaceholder = false,
  required String fontManifest,
}) {
  if (root.existsSync()) {
    root.deleteSync(recursive: true);
  }
  root.createSync(recursive: true);

  if (preservePlaceholder) {
    File('${root.path}/.gitkeep').writeAsStringSync('');
  }

  File('${root.path}/font_manifest.json').writeAsStringSync(fontManifest);

  for (final entry in assets.entries) {
    final destination = File('${root.path}/${entry.key}');
    destination.parent.createSync(recursive: true);
    entry.value.copySync(destination.path);
  }
}

class _NativelyAssetManifest {
  const _NativelyAssetManifest({
    required this.configured,
    required this.entries,
  });

  final bool configured;
  final List<String> entries;

  static _NativelyAssetManifest parse(String source) {
    final lines = const LineSplitter().convert(source);
    int? nativelyLine;
    var nativelyIndent = 0;

    for (var index = 0; index < lines.length; index++) {
      final raw = lines[index];
      if (_isBlankOrComment(raw)) continue;
      final indent = _indentOf(raw, index + 1);
      if (indent != 0) continue;

      final content = raw.trim();
      if (RegExp(r'^natively\s*:\s*(?:#.*)?$').hasMatch(content)) {
        if (nativelyLine != null) {
          throw const FormatException(
            'pubspec.yaml contains more than one top-level natively section.',
          );
        }
        nativelyLine = index;
        nativelyIndent = indent;
      } else if (RegExp(r'^natively\s*:').hasMatch(content)) {
        throw const FormatException(
          'The natively section must use block mapping syntax. Use:\n'
          'natively:\n  assets:\n    - assets/',
        );
      }
    }

    if (nativelyLine == null) {
      return const _NativelyAssetManifest(configured: false, entries: []);
    }

    final blockLines = <({int index, int indent})>[];
    for (var index = nativelyLine + 1; index < lines.length; index++) {
      final raw = lines[index];
      if (_isBlankOrComment(raw)) continue;
      final indent = _indentOf(raw, index + 1);
      if (indent <= nativelyIndent) break;
      blockLines.add((index: index, indent: indent));
    }

    if (blockLines.isEmpty) {
      return const _NativelyAssetManifest(configured: false, entries: []);
    }

    final directIndent = blockLines
        .map((line) => line.indent)
        .reduce((a, b) => a < b ? a : b);
    int? assetsLine;
    int? assetsIndent;
    for (final line in blockLines) {
      if (line.indent != directIndent) continue;
      final content = lines[line.index].trim();
      if (RegExp(r'^assets\s*:\s*(?:#.*)?$').hasMatch(content)) {
        if (assetsLine != null) {
          throw const FormatException(
            'The natively section contains more than one assets key.',
          );
        }
        assetsLine = line.index;
        assetsIndent = line.indent;
      } else if (RegExp(r'^assets\s*:').hasMatch(content)) {
        throw const FormatException(
          'natively.assets must use block-list syntax, for example:\n'
          'natively:\n  assets:\n    - assets/',
        );
      }
    }

    if (assetsLine == null || assetsIndent == null) {
      return const _NativelyAssetManifest(configured: false, entries: []);
    }

    final entries = <String>[];
    for (var index = assetsLine + 1; index < lines.length; index++) {
      final raw = lines[index];
      if (_isBlankOrComment(raw)) continue;
      final indent = _indentOf(raw, index + 1);
      if (indent <= assetsIndent) break;

      final content = raw.trimLeft();
      if (!content.startsWith('-')) {
        throw FormatException(
          'Invalid natively.assets entry on pubspec.yaml line ${index + 1}. '
          'Expected "- relative/path".',
        );
      }
      final scalar = content.substring(1).trimLeft();
      if (scalar.isEmpty) {
        throw FormatException(
          'Empty natively.assets entry on pubspec.yaml line ${index + 1}.',
        );
      }
      entries.add(_parseScalar(scalar, index + 1));
    }

    return _NativelyAssetManifest(
      configured: true,
      entries: List.unmodifiable(entries),
    );
  }

  static bool _isBlankOrComment(String line) {
    final trimmed = line.trim();
    return trimmed.isEmpty || trimmed.startsWith('#');
  }

  static int _indentOf(String line, int lineNumber) {
    var indent = 0;
    for (final unit in line.codeUnits) {
      if (unit == 0x20) {
        indent++;
      } else if (unit == 0x09) {
        throw FormatException(
          'Tabs are not supported for indentation in pubspec.yaml '
          '(line $lineNumber).',
        );
      } else {
        break;
      }
    }
    return indent;
  }

  static String _parseScalar(String scalar, int lineNumber) {
    final value = scalar.trim();
    if (value.startsWith('"')) {
      final closing = _doubleQuoteEnd(value);
      if (closing == -1 || !_onlyCommentAfter(value, closing + 1)) {
        throw FormatException(
          'Invalid double-quoted natively.assets path on pubspec.yaml '
          'line $lineNumber.',
        );
      }
      try {
        final decoded = jsonDecode(value.substring(0, closing + 1));
        if (decoded is! String) throw const FormatException();
        return decoded;
      } on FormatException {
        throw FormatException(
          'Invalid double-quoted natively.assets path on pubspec.yaml '
          'line $lineNumber.',
        );
      }
    }

    if (value.startsWith("'")) {
      final closing = _singleQuoteEnd(value);
      if (closing == -1 || !_onlyCommentAfter(value, closing + 1)) {
        throw FormatException(
          'Invalid single-quoted natively.assets path on pubspec.yaml '
          'line $lineNumber.',
        );
      }
      return value.substring(1, closing).replaceAll("''", "'");
    }

    final commentIndex = _inlineCommentIndex(value);
    final unquoted =
        (commentIndex == -1 ? value : value.substring(0, commentIndex))
            .trimRight();
    if (unquoted.isEmpty ||
        unquoted.startsWith('[') ||
        unquoted.startsWith('{')) {
      throw FormatException(
        'Unsupported natively.assets value on pubspec.yaml line $lineNumber. '
        'Use a block list of relative paths.',
      );
    }
    return unquoted;
  }

  static int _doubleQuoteEnd(String value) {
    var escaped = false;
    for (var index = 1; index < value.length; index++) {
      final unit = value.codeUnitAt(index);
      if (escaped) {
        escaped = false;
        continue;
      }
      if (unit == 0x5C) {
        escaped = true;
        continue;
      }
      if (unit == 0x22) return index;
    }
    return -1;
  }

  static int _singleQuoteEnd(String value) {
    var index = 1;
    while (index < value.length) {
      if (value.codeUnitAt(index) != 0x27) {
        index++;
        continue;
      }
      if (index + 1 < value.length && value.codeUnitAt(index + 1) == 0x27) {
        index += 2;
        continue;
      }
      return index;
    }
    return -1;
  }

  static bool _onlyCommentAfter(String value, int start) {
    final trailing = value.substring(start).trim();
    return trailing.isEmpty || trailing.startsWith('#');
  }

  static int _inlineCommentIndex(String value) {
    for (var index = 0; index < value.length; index++) {
      if (value.codeUnitAt(index) != 0x23) continue;
      if (index == 0 || value.codeUnitAt(index - 1) == 0x20) return index;
    }
    return -1;
  }
}

/// Fonts remain in the existing managed asset bundle. Package selectors are
/// resolved from package_config; applications never pass native file paths.
List<Map<String, Object?>> _resolveFonts(
  Directory project,
  Map<String, File> assets,
  Set<String> nativeOnlyAssets,
) {
  final sources = <(String?, Directory)>[(null, project)];
  final packageConfig = File('${project.path}/.dart_tool/package_config.json');
  if (packageConfig.existsSync()) {
    final decoded =
        jsonDecode(packageConfig.readAsStringSync()) as Map<String, Object?>;
    for (final raw in decoded['packages'] as List) {
      final entry = raw as Map<String, Object?>;
      final directory = Directory.fromUri(
        packageConfig.uri.resolve(entry['rootUri'] as String),
      );
      if (directory.absolute.path == project.path ||
          directory.resolveSymbolicLinksSync() ==
              project.resolveSymbolicLinksSync()) {
        continue;
      }
      sources.add((entry['name'] as String, directory));
    }
  }

  final faces = <Map<String, Object?>>[];
  final selectors = <String>{};
  for (final (package, directory) in sources) {
    final spec = File('${directory.path}/pubspec.yaml');
    if (!spec.existsSync()) continue;
    final source = spec.readAsStringSync();
    if (package != null) {
      final packageAssets = _NativelyAssetManifest.parse(source);
      for (final entry in _resolveAssets(
        directory,
        packageAssets.entries,
      ).entries) {
        final key = 'packages/$package/${entry.key}';
        if (assets.containsKey(key) && assets[key]!.path != entry.value.path) {
          throw FormatException('Package asset collision: $key');
        }
        assets[key] = entry.value;
      }
    }
    final lines = const LineSplitter().convert(source);
    String? fontOwner;
    var inFonts = false;
    String? family, asset;
    var weight = 400, style = 'normal';
    var fontsIndent = -1;

    void finishFace() {
      if (asset == null) return;
      if (family == null ||
          family.isEmpty ||
          weight < 100 ||
          weight > 900 ||
          weight % 100 != 0 ||
          !const ['normal', 'italic'].contains(style)) {
        throw FormatException('Invalid font face in ${spec.path}.');
      }
      final relative = _normaliseAssetPath(asset!);
      final file = File('${directory.path}/$relative');
      if (!file.existsSync() ||
          FileSystemEntity.typeSync(file.path, followLinks: false) !=
              FileSystemEntityType.file ||
          !file
              .resolveSymbolicLinksSync()
              .replaceAll('\\', '/')
              .startsWith(
                '${directory.resolveSymbolicLinksSync().replaceAll('\\', '/')}/',
              )) {
        throw StateError('Missing or escaping font: ${file.path}');
      }
      final bytes = file.readAsBytesSync();
      if (bytes.length > 32 * 1024 * 1024) {
        throw FormatException('Bundled font exceeds 32 MiB: ${file.path}');
      }
      if (bytes.length < 12 ||
          !(bytes[0] == 0 && bytes[1] == 1 && bytes[2] == 0 && bytes[3] == 0 ||
              ascii.decode(bytes.take(4).toList(), allowInvalid: true) ==
                  'OTTO')) {
        throw FormatException(
          'Fonts must be standalone OpenType/TrueType faces: ${file.path}',
        );
      }
      final key = package == null ? relative : 'packages/$package/$relative';
      final selector = jsonEncode([package, family, weight, style]);
      if (!selectors.add(selector)) {
        throw FormatException('Duplicate bundled font selector: $selector');
      }
      if (assets.containsKey(key) && assets[key]!.path != file.path) {
        throw FormatException('Font asset collision: $key');
      }
      assets[key] = file;
      if (fontOwner == 'natively') nativeOnlyAssets.add(key);
      faces.add({
        'package': package,
        'family': family,
        'asset': key,
        'weight': weight,
        'style': style,
        'sha256': _sha256(bytes),
      });
      asset = null;
      weight = 400;
      style = 'normal';
    }

    for (var index = 0; index < lines.length; index++) {
      final raw = lines[index];
      if (_NativelyAssetManifest._isBlankOrComment(raw)) continue;
      final indent = _NativelyAssetManifest._indentOf(raw, index + 1);
      final content = raw.trim();
      if (indent == 0) {
        if (inFonts) finishFace();
        // Flutter declarations remain supported for application/package text
        // fonts. Native-only declarations avoid a second Flutter asset copy.
        fontOwner = switch (content) {
          'flutter:' => 'flutter',
          'natively:' => 'natively',
          _ => null,
        };
        family = null;
        inFonts = false;
        continue;
      }
      if (fontOwner == null) continue;
      if (content.startsWith('fonts:') && !inFonts) {
        if (content != 'fonts:') {
          throw FormatException(
            '$fontOwner.fonts must use a block list: ${spec.path}',
          );
        }
        inFonts = true;
        fontsIndent = indent;
        continue;
      }
      if (!inFonts) continue;
      if (indent <= fontsIndent) {
        finishFace();
        inFonts = false;
        continue;
      }
      final field = content.startsWith('- ') ? content.substring(2) : content;
      if (field.startsWith('family:')) {
        finishFace();
        family = _NativelyAssetManifest._parseScalar(
          field.substring(7),
          index + 1,
        );
      } else if (field == 'fonts:') {
        continue;
      } else if (field.startsWith('asset:')) {
        finishFace();
        asset = _NativelyAssetManifest._parseScalar(
          field.substring(6),
          index + 1,
        );
      } else if (field.startsWith('weight:')) {
        weight = int.parse(field.substring(7).trim());
      } else if (field.startsWith('style:')) {
        style = field.substring(6).trim();
      } else {
        throw FormatException(
          'Unsupported $fontOwner.fonts syntax: ${spec.path}:${index + 1}',
        );
      }
    }
    if (inFonts) finishFace();
  }
  faces.sort((a, b) {
    for (final field in ['package', 'family', 'weight', 'style', 'asset']) {
      final left = a[field], right = b[field];
      final comparison = field == 'weight'
          ? (left as int).compareTo(right as int)
          : (left as String? ?? '').compareTo(right as String? ?? '');
      if (comparison != 0) return comparison;
    }
    return 0;
  });
  return faces;
}

// FIPS 180-4 SHA-256 over immutable packaged bytes. Kept private to asset sync
// rather than introducing another resource service or a framework dependency.
String _sha256(Uint8List input) {
  const k = [
    0x428a2f98,
    0x71374491,
    0xb5c0fbcf,
    0xe9b5dba5,
    0x3956c25b,
    0x59f111f1,
    0x923f82a4,
    0xab1c5ed5,
    0xd807aa98,
    0x12835b01,
    0x243185be,
    0x550c7dc3,
    0x72be5d74,
    0x80deb1fe,
    0x9bdc06a7,
    0xc19bf174,
    0xe49b69c1,
    0xefbe4786,
    0x0fc19dc6,
    0x240ca1cc,
    0x2de92c6f,
    0x4a7484aa,
    0x5cb0a9dc,
    0x76f988da,
    0x983e5152,
    0xa831c66d,
    0xb00327c8,
    0xbf597fc7,
    0xc6e00bf3,
    0xd5a79147,
    0x06ca6351,
    0x14292967,
    0x27b70a85,
    0x2e1b2138,
    0x4d2c6dfc,
    0x53380d13,
    0x650a7354,
    0x766a0abb,
    0x81c2c92e,
    0x92722c85,
    0xa2bfe8a1,
    0xa81a664b,
    0xc24b8b70,
    0xc76c51a3,
    0xd192e819,
    0xd6990624,
    0xf40e3585,
    0x106aa070,
    0x19a4c116,
    0x1e376c08,
    0x2748774c,
    0x34b0bcb5,
    0x391c0cb3,
    0x4ed8aa4a,
    0x5b9cca4f,
    0x682e6ff3,
    0x748f82ee,
    0x78a5636f,
    0x84c87814,
    0x8cc70208,
    0x90befffa,
    0xa4506ceb,
    0xbef9a3f7,
    0xc67178f2,
  ];
  final bytes = Uint8List(((input.length + 9 + 63) ~/ 64) * 64)
    ..setAll(0, input);
  bytes[input.length] = 0x80;
  final data = ByteData.sublistView(bytes);
  data.setUint64(bytes.length - 8, input.length * 8);
  final hash = [
    0x6a09e667,
    0xbb67ae85,
    0x3c6ef372,
    0xa54ff53a,
    0x510e527f,
    0x9b05688c,
    0x1f83d9ab,
    0x5be0cd19,
  ];
  int rotate(int v, int n) => ((v >>> n) | (v << (32 - n))) & 0xffffffff;
  final w = List<int>.filled(64, 0);
  for (var block = 0; block < bytes.length; block += 64) {
    for (var i = 0; i < 16; i++) {
      w[i] = data.getUint32(block + i * 4);
    }
    for (var i = 16; i < 64; i++) {
      final a = w[i - 15], b = w[i - 2];
      w[i] =
          (w[i - 16] +
              (rotate(a, 7) ^ rotate(a, 18) ^ (a >>> 3)) +
              w[i - 7] +
              (rotate(b, 17) ^ rotate(b, 19) ^ (b >>> 10))) &
          0xffffffff;
    }
    var a = hash[0],
        b = hash[1],
        c = hash[2],
        d = hash[3],
        e = hash[4],
        f = hash[5],
        g = hash[6],
        h = hash[7];
    for (var i = 0; i < 64; i++) {
      final t1 =
          (h +
              (rotate(e, 6) ^ rotate(e, 11) ^ rotate(e, 25)) +
              ((e & f) ^ ((~e) & g)) +
              k[i] +
              w[i]) &
          0xffffffff;
      final t2 =
          ((rotate(a, 2) ^ rotate(a, 13) ^ rotate(a, 22)) +
              ((a & b) ^ (a & c) ^ (b & c))) &
          0xffffffff;
      h = g;
      g = f;
      f = e;
      e = (d + t1) & 0xffffffff;
      d = c;
      c = b;
      b = a;
      a = (t1 + t2) & 0xffffffff;
    }
    final state = [a, b, c, d, e, f, g, h];
    for (var i = 0; i < 8; i++) {
      hash[i] = (hash[i] + state[i]) & 0xffffffff;
    }
  }
  return hash.map((v) => v.toRadixString(16).padLeft(8, '0')).join();
}
