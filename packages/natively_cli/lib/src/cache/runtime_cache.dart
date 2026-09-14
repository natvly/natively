import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../manifest/runtime_manifest.dart';

/// Manages local toolchain caching, integrity verification, and provisioning.
class RuntimeCache {
  RuntimeCache({String? cacheRoot, Map<String, String>? environment})
    : cacheRoot = resolveCacheRoot(
        cacheRoot,
        environment ?? Platform.environment,
      );

  static String resolveCacheRoot(
    String? explicit,
    Map<String, String> environment,
  ) {
    return explicit ??
        environment['NATIVELY_CACHE_DIR'] ??
        '${environment['NATIVELY_HOME'] ?? '${environment['HOME'] ?? '.'}/.natively'}/runtimes';
  }

  final String cacheRoot;

  /// Returns the root directory for a given manifest's cached runtime.
  Directory getRuntimeDir(RuntimeManifest manifest) {
    return Directory('$cacheRoot/${manifest.runtimeId}');
  }

  /// Returns the flutter-zero SDK directory within the cached runtime.
  Directory getFlutterZeroDir(RuntimeManifest manifest) {
    return Directory('${getRuntimeDir(manifest).path}/flutter-zero');
  }

  /// Returns the path to the managed `flutter` executable.
  String getFlutterExecutable(RuntimeManifest manifest) {
    return '${getFlutterZeroDir(manifest).path}/bin/flutter';
  }

  /// File containing cache status metadata.
  File getMetadataFile(RuntimeManifest manifest) {
    return File('${getRuntimeDir(manifest).path}/metadata.json');
  }

  /// Verifies whether the runtime in cache is complete, uncorrupted, and matches the pinned revision.
  bool isRuntimeVerified(RuntimeManifest manifest) {
    manifest.validate();
    return _verifyDirectory(getRuntimeDir(manifest), manifest);
  }

  bool _verifyDirectory(Directory directory, RuntimeManifest manifest) {
    try {
      final metadata = jsonDecode(
        File('${directory.path}/metadata.json').readAsStringSync(),
      );
      if (metadata is! Map || metadata['status'] != 'ready') return false;
      for (final entry in manifest.toJson().entries) {
        if (metadata[entry.key] != entry.value) return false;
      }
      final sdk = '${directory.path}/flutter-zero';
      if (!Directory('$sdk/.git').existsSync()) return false;
      final revision = Process.runSync('git', [
        'rev-parse',
        'HEAD',
      ], workingDirectory: sdk);
      if (revision.exitCode != 0 ||
          revision.stdout.toString().trim() != manifest.flutterZeroRevision) {
        return false;
      }
      final clean = Process.runSync('git', [
        'diff',
        'HEAD',
        '--exit-code',
      ], workingDirectory: sdk);
      if (clean.exitCode != 0) return false;
      for (final stamp in [
        'engine',
        'engine-dart-sdk',
        'android-sdk',
        if (Platform.isMacOS) 'ios-sdk',
      ]) {
        if (File('$sdk/bin/cache/$stamp.stamp').readAsStringSync().trim() !=
            manifest.flutterEngineRevision) {
          return false;
        }
      }
      if (File('$sdk/bin/cache/dart-sdk/version').readAsStringSync().trim() !=
          manifest.compatibleDartSdkVersion) {
        return false;
      }
      final engineIdentity = jsonDecode(
        File('$sdk/bin/cache/engine_stamp.json').readAsStringSync(),
      );
      if (engineIdentity is! Map ||
          engineIdentity['content_hash'] != manifest.flutterEngineRevision) {
        return false;
      }
      final files = [
        'bin/flutter',
        'bin/cache/dart-sdk/bin/dart',
        'bin/cache/flutter_tools.snapshot',
        'bin/cache/artifacts/engine/common/flutter_patched_sdk/platform_strong.dill',
        'bin/cache/artifacts/engine/common/flutter_patched_sdk/vm_outline_strong.dill',
        'bin/cache/artifacts/engine/${Platform.isMacOS ? 'darwin-x64' : 'linux-x64'}/frontend_server_aot.dart.snapshot',
        for (final arch in ['arm', 'arm64', 'x64'])
          for (final mode in ['profile', 'release'])
            'bin/cache/artifacts/engine/android-$arch-$mode/${Platform.isMacOS ? 'darwin-x64' : 'linux-x64'}/gen_snapshot',
        if (Platform.isMacOS)
          for (final mode in ['ios', 'ios-profile', 'ios-release'])
            'bin/cache/artifacts/engine/$mode/Flutter.xcframework/Info.plist',
        if (Platform.isMacOS)
          for (final mode in ['ios', 'ios-profile', 'ios-release'])
            'bin/cache/artifacts/engine/$mode/Flutter.xcframework/ios-arm64/Flutter.framework/Flutter',
        if (Platform.isMacOS)
          'bin/cache/artifacts/engine/ios/Flutter.xcframework/ios-arm64_x86_64-simulator/Flutter.framework/Flutter',
      ];
      for (final path in files) {
        final file = File('$sdk/$path');
        if (!file.existsSync() || file.lengthSync() == 0) return false;
      }
      for (final path in ['bin/flutter', 'bin/cache/dart-sdk/bin/dart']) {
        if (Process.runSync('test', ['-x', '$sdk/$path']).exitCode != 0) {
          return false;
        }
      }
      final dart = Process.runSync('$sdk/bin/cache/dart-sdk/bin/dart', [
        '--version',
      ]);
      if (dart.exitCode != 0 ||
          !'${dart.stdout}${dart.stderr}'.contains(
            'Dart SDK version: ${manifest.compatibleDartSdkVersion} ',
          )) {
        return false;
      }
      return true;
    } on FileSystemException {
      return false;
    } on FormatException {
      return false;
    } on ProcessException {
      return false;
    }
  }

  /// Ensures the pinned runtime is present and verified in cache, provisioning if absent.
  static final Map<String, Future<void>> _operations = {};

  Future<String> ensureRuntime(
    RuntimeManifest manifest, {
    void Function(String)? onProgress,
    String? localSourceOverride,
    bool replace = false,
  }) async {
    final key = Directory(cacheRoot).absolute.path;
    final previous = _operations[key];
    final done = Completer<void>();
    _operations[key] = done.future;
    try {
      if (previous != null) await previous;
      Directory(cacheRoot).createSync(recursive: true);
      final lock = await File(
        '$cacheRoot/.provision.lock',
      ).open(mode: FileMode.append);
      try {
        await lock.lock(FileLock.blockingExclusive);
        return await _provisionRuntime(
          manifest,
          onProgress: onProgress,
          localSourceOverride: localSourceOverride,
          replace: replace,
        );
      } finally {
        await lock.close();
      }
    } finally {
      done.complete();
      if (identical(_operations[key], done.future)) {
        unawaited(_operations.remove(key));
      }
    }
  }

  Future<String> _provisionRuntime(
    RuntimeManifest manifest, {
    void Function(String message)? onProgress,
    String? localSourceOverride,
    bool replace = false,
  }) async {
    manifest.validate();
    final interruptedBackup = Directory(
      '$cacheRoot/.previous_${manifest.runtimeId}',
    );
    if (interruptedBackup.existsSync()) {
      if (!getRuntimeDir(manifest).existsSync()) {
        interruptedBackup.renameSync(getRuntimeDir(manifest).path);
      } else if (FileSystemEntity.typeSync(
                getRuntimeDir(manifest).path,
                followLinks: false,
              ) ==
              FileSystemEntityType.directory &&
          !isRuntimeVerified(manifest)) {
        throw StateError(
          'Interrupted replacement needs recovery; previous runtime retained at ${interruptedBackup.path}',
        );
      }
    }

    if (!replace && isRuntimeVerified(manifest)) {
      onProgress?.call('Using verified cached runtime (${manifest.runtimeId})');
      return getFlutterZeroDir(manifest).resolveSymbolicLinksSync();
    }

    onProgress?.call(
      'Runtime ${manifest.runtimeId} not found or corrupted locally. Provisioning...',
    );

    final targetDir = getRuntimeDir(manifest);
    final rootDir = Directory(cacheRoot);
    if (!rootDir.existsSync()) {
      rootDir.createSync(recursive: true);
    }

    // Provision into staging directory for atomic installation.
    final stagingDir = rootDir.createTempSync('.tmp_');

    try {
      final flutterZeroTarget = Directory('${stagingDir.path}/flutter-zero');

      final localSource =
          localSourceOverride ??
          Platform.environment['NATIVELY_LOCAL_FLUTTER_ZERO'];

      if (localSource != null && !Directory(localSource).existsSync()) {
        throw StateError(
          'Configured local runtime source does not exist: $localSource',
        );
      }
      if (localSource != null) {
        onProgress?.call('Provisioning from local source: $localSource');
        _copyDirectory(Directory(localSource), flutterZeroTarget);
      } else {
        onProgress?.call(
          'Downloading pinned runtime from ${manifest.flutterZeroRemote}...',
        );
        final cloneResult = await Process.run('git', [
          'clone',
          manifest.flutterZeroRemote,
          flutterZeroTarget.path,
        ]);
        if (cloneResult.exitCode != 0) {
          throw StateError(
            'Failed to clone Flutter Zero from ${manifest.flutterZeroRemote}:\n${cloneResult.stderr}',
          );
        }

        onProgress?.call(
          'Checking out revision ${manifest.flutterZeroRevision}...',
        );
        final checkoutResult = await Process.run('git', [
          'checkout',
          manifest.flutterZeroRevision,
        ], workingDirectory: flutterZeroTarget.path);
        if (checkoutResult.exitCode != 0) {
          throw StateError(
            'Failed to checkout revision ${manifest.flutterZeroRevision}:\n${checkoutResult.stderr}',
          );
        }
      }

      // A checkout is required; missing Git metadata is not a weaker verification mode.
      final gitDir = Directory('${flutterZeroTarget.path}/.git');
      if (!gitDir.existsSync()) {
        throw StateError('Runtime Git metadata is missing.');
      }
      if (gitDir.existsSync()) {
        final gitRev = Process.runSync('git', [
          'rev-parse',
          'HEAD',
        ], workingDirectory: flutterZeroTarget.path);
        if (gitRev.exitCode != 0) {
          throw StateError(
            'Failed to read git revision in provisioned runtime',
          );
        }
        final actualRev = (gitRev.stdout as String).trim();
        if (actualRev != manifest.flutterZeroRevision) {
          throw StateError(
            'Runtime revision mismatch: expected ${manifest.flutterZeroRevision}, got $actualRev',
          );
        }
      }

      onProgress?.call('Provisioning Dart and platform engine artefacts...');
      final provision = await Process.run(
        '${flutterZeroTarget.path}/bin/flutter',
        ['precache', '--android', if (Platform.isMacOS) '--ios'],
        environment: {
          'FLUTTER_ROOT': flutterZeroTarget.path,
          'FLUTTER_STORAGE_BASE_URL': manifest.flutterStorageBaseUrl,
          'FLUTTER_PREBUILT_ENGINE_VERSION': manifest.flutterEngineRevision,
          'FLUTTER_REALM': '',
        },
      );
      if (provision.exitCode != 0) {
        throw StateError('Toolchain provisioning failed: ${provision.stderr}');
      }

      onProgress?.call('Writing runtime metadata...');
      // Write metadata file.
      final metadataFile = File('${stagingDir.path}/metadata.json');
      metadataFile.writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert({
          'status': 'ready',
          ...manifest.toJson(),
          'provisionedAt': DateTime.now().toUtc().toIso8601String(),
        }),
      );

      if (!_verifyDirectory(stagingDir, manifest)) {
        throw StateError(
          'Provisioned runtime failed completeness/revision checks.',
        );
      }
      final generation = rootDir.createTempSync(
        '.generation_${manifest.runtimeId}_',
      );
      generation.deleteSync();
      stagingDir.renameSync(generation.path);
      final activation = Link('${stagingDir.path}.activation');
      final backup = Directory('$cacheRoot/.previous_${manifest.runtimeId}');
      var legacyMoved = false;
      try {
        activation.createSync(
          generation.uri.pathSegments.where((s) => s.isNotEmpty).last,
        );
        if (FileSystemEntity.typeSync(targetDir.path, followLinks: false) ==
            FileSystemEntityType.directory) {
          targetDir.renameSync(backup.path);
          legacyMoved = true;
        }
        activateRuntimeLink(activation, targetDir.path);
      } catch (_) {
        if (legacyMoved) backup.renameSync(targetDir.path);
        generation.deleteSync(recursive: true);
        rethrow;
      } finally {
        if (activation.existsSync()) activation.deleteSync();
      }
      // Superseded generations remain available to running commands until prune.
      onProgress?.call('Runtime ready.');

      return getFlutterZeroDir(manifest).resolveSymbolicLinksSync();
    } catch (e) {
      if (stagingDir.existsSync()) {
        stagingDir.deleteSync(recursive: true);
      }
      rethrow;
    }
  }

  /// Single-filesystem activation boundary, overridable for failure-injection tests.
  void activateRuntimeLink(Link replacement, String target) {
    replacement.renameSync(target);
  }

  Directory get runtimesDir => Directory(cacheRoot);

  bool isRuntimeInstalled(RuntimeManifest manifest) =>
      getRuntimeDir(manifest).existsSync();

  bool verifyRuntime(RuntimeManifest manifest) => isRuntimeVerified(manifest);

  Directory runtimeDirectory(RuntimeManifest manifest) =>
      getFlutterZeroDir(manifest);

  /// Lists all cached runtime directories.
  List<Directory> listCachedRuntimes() {
    final root = Directory(cacheRoot);
    if (!root.existsSync()) return [];
    return root.listSync().whereType<Directory>().where((d) {
      final name = d.uri.pathSegments.reversed.skip(1).first;
      return !name.startsWith('.');
    }).toList();
  }

  /// Removes cached runtimes.
  ///
  /// By default, preserves the [activeManifest] runtime. If [force] is true, deletes even the active one.
  int pruneRuntimes({
    required RuntimeManifest activeManifest,
    bool force = false,
  }) {
    if (!Directory(cacheRoot).existsSync()) return 0;
    if (_operations.containsKey(Directory(cacheRoot).absolute.path)) {
      throw StateError('Cannot prune while runtime provisioning is active.');
    }
    final lock = File(
      '$cacheRoot/.provision.lock',
    ).openSync(mode: FileMode.append);
    try {
      lock.lockSync(FileLock.exclusive);
      return _pruneUnlocked(activeManifest: activeManifest, force: force);
    } finally {
      lock.closeSync();
    }
  }

  int _pruneUnlocked({
    required RuntimeManifest activeManifest,
    required bool force,
  }) {
    final all = listCachedRuntimes();
    var pruned = 0;
    for (final dir in all) {
      final name = dir.uri.pathSegments.reversed.skip(1).first;
      if (!force && name == activeManifest.runtimeId) {
        continue; // preserve active runtime
      }
      final entry = Link(dir.path);
      if (FileSystemEntity.typeSync(dir.path, followLinks: false) ==
          FileSystemEntityType.link) {
        entry.deleteSync();
      } else {
        dir.deleteSync(recursive: true);
      }
      pruned++;
    }
    final retained = listCachedRuntimes()
        .map((d) => d.resolveSymbolicLinksSync())
        .toSet();
    for (final generation in Directory(
      cacheRoot,
    ).listSync(followLinks: false).whereType<Directory>()) {
      final name = generation.uri.pathSegments.where((s) => s.isNotEmpty).last;
      if ((name.startsWith('.generation_') || name.startsWith('.previous_')) &&
          !retained.contains(generation.resolveSymbolicLinksSync())) {
        generation.deleteSync(recursive: true);
        pruned++;
      }
    }
    return pruned;
  }

  /// Reprovisions the runtime from scratch, replacing any corrupt copy atomically.
  Future<String> repairRuntime(
    RuntimeManifest manifest, {
    void Function(String message)? onProgress,
    String? localSourceOverride,
  }) async {
    return ensureRuntime(
      manifest,
      onProgress: onProgress,
      localSourceOverride: localSourceOverride,
      replace: true,
    );
  }

  void _copyDirectory(Directory source, Directory destination) {
    destination.createSync(recursive: true);
    for (final entity in source.listSync(recursive: false)) {
      if (entity is Directory) {
        final name = entity.uri.pathSegments.reversed.skip(1).first;
        _copyDirectory(entity, Directory('${destination.path}/$name'));
      } else if (entity is File) {
        final name = entity.uri.pathSegments.last;
        entity.copySync('${destination.path}/$name');
      }
    }
  }
}
