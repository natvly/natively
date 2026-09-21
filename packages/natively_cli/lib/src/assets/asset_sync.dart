import 'dart:convert';
import 'dart:io';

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
  final platforms = <String>[];

  final androidApp = Directory('${project.path}/android/app');
  if (androidApp.existsSync()) {
    final root = Directory(
      '${project.path}/android/app/src/main/assets/natively_assets',
    );
    _replaceManagedDirectory(root, assets);
    platforms.add('android');
  }

  final iosRunner = Directory('${project.path}/ios/Runner');
  if (iosRunner.existsSync()) {
    final root = Directory('${project.path}/ios/Runner/NativelyAssets');
    _replaceManagedDirectory(root, assets, preservePlaceholder: true);
    platforms.add('ios');
  }

  return NativelyAssetSyncResult(
    assetCount: assets.length,
    configured: manifest.configured,
    platforms: List.unmodifiable(platforms),
  );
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
  final prefix = '${project.path}${Platform.pathSeparator}';
  final absolute = File(path).absolute.path;
  if (!absolute.startsWith(prefix)) {
    throw StateError('Natively asset escaped the project directory: $path');
  }
  return absolute.substring(prefix.length).replaceAll('\\', '/');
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

void _replaceManagedDirectory(
  Directory root,
  Map<String, File> assets, {
  bool preservePlaceholder = false,
}) {
  if (root.existsSync()) {
    root.deleteSync(recursive: true);
  }
  root.createSync(recursive: true);

  if (preservePlaceholder) {
    File('${root.path}/.gitkeep').writeAsStringSync('');
  }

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
