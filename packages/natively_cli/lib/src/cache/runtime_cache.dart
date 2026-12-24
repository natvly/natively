import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../manifest/runtime_manifest.dart';
import '../runtime/runtime_progress.dart';
import '../runtime/runtime_tooling_patch.dart';

/// Manages local toolchain caching, integrity verification, and provisioning.
class RuntimeCache {
  RuntimeCache({String? cacheRoot, Map<String, String>? environment})
    : cacheRoot = resolveCacheRoot(
        cacheRoot,
        environment ?? Platform.environment,
      );

  static String resolveCacheRoot(
    String? explicit,
    Map<String, String> environment, {
    bool? windows,
  }) {
    final home =
        environment[(windows ?? Platform.isWindows) ? 'USERPROFILE' : 'HOME'];
    return explicit ??
        environment['NATIVELY_CACHE_DIR'] ??
        '${environment['NATIVELY_HOME'] ?? '${home ?? '.'}/.natively'}/runtimes';
  }

  final String cacheRoot;

  /// Returns the root directory for a given manifest's cached runtime.
  Directory getRuntimeDir(RuntimeManifest manifest) {
    if (Platform.isWindows) {
      final selected = _selectedWindowsRuntime(manifest.runtimeId);
      if (selected != null) return selected;
    }
    return Directory('$cacheRoot/${manifest.runtimeId}');
  }

  File _runtimeSelection(String id) => File('$cacheRoot/$id.active');

  Directory? _selectedWindowsRuntime(String id) {
    final selection = _runtimeSelection(id);
    if (FileSystemEntity.typeSync(selection.path, followLinks: false) !=
        FileSystemEntityType.file) {
      return null;
    }
    final name = selection.readAsStringSync().trim();
    if (!RegExp(r'^\.generation_[a-zA-Z0-9_.-]+$').hasMatch(name)) {
      return null;
    }
    final directory = Directory('$cacheRoot/$name');
    return FileSystemEntity.typeSync(directory.path, followLinks: false) ==
            FileSystemEntityType.directory
        ? directory
        : null;
  }

  /// Returns the flutter-zero SDK directory within the cached runtime.
  Directory getFlutterZeroDir(RuntimeManifest manifest) {
    return Directory('${getRuntimeDir(manifest).path}/flutter-zero');
  }

  /// Returns the upstream Flutter Zero launcher used for provisioning.
  String getFlutterExecutable(RuntimeManifest manifest) =>
      '${getFlutterZeroDir(manifest).path}/bin/flutter${Platform.isWindows ? '.bat' : ''}';

  /// Launch the verified snapshot directly on Windows so application arguments
  /// are passed to Dart without being parsed again by a batch shell.
  static ({String executable, List<String> arguments}) flutterCommand(
    String sdk,
    List<String> arguments, {
    bool? windows,
  }) {
    if (!(windows ?? Platform.isWindows)) {
      return (executable: '$sdk/bin/flutter', arguments: arguments);
    }
    return (
      executable: '$sdk/bin/cache/dart-sdk/bin/dart.exe',
      arguments: [
        '--packages=$sdk/packages/flutter_tools/.dart_tool/package_config.json',
        '$sdk/bin/cache/flutter_tools.snapshot',
        ...arguments,
      ],
    );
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
      if (!_toolingMatches(sdk, manifest)) return false;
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
      final windows = Platform.isWindows;
      final host = windows
          ? 'windows-x64'
          : (Platform.isMacOS ? 'darwin-x64' : 'linux-x64');
      final launcher = windows ? 'bin/flutter.bat' : 'bin/flutter';
      final dartPath = windows
          ? 'bin/cache/dart-sdk/bin/dart.exe'
          : 'bin/cache/dart-sdk/bin/dart';
      final files = [
        launcher,
        dartPath,
        'bin/cache/flutter_tools.snapshot',
        if (windows) 'packages/flutter_tools/.dart_tool/package_config.json',
        'bin/cache/artifacts/engine/common/flutter_patched_sdk/platform_strong.dill',
        'bin/cache/artifacts/engine/common/flutter_patched_sdk/vm_outline_strong.dill',
        'bin/cache/artifacts/engine/$host/frontend_server_aot.dart.snapshot',
        for (final arch in ['arm', 'arm64', 'x64'])
          for (final mode in ['profile', 'release'])
            'bin/cache/artifacts/engine/android-$arch-$mode/$host/gen_snapshot${windows ? '.exe' : ''}',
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
      if (!windows) {
        for (final path in [launcher, dartPath]) {
          if (Process.runSync('test', ['-x', '$sdk/$path']).exitCode != 0) {
            return false;
          }
        }
      }
      final dart = Process.runSync('$sdk/$dartPath', ['--version']);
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
    RuntimeProgressCallback? onProgressEvent,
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
          onProgressEvent: onProgressEvent,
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
    RuntimeProgressCallback? onProgressEvent,
    String? localSourceOverride,
    bool replace = false,
  }) async {
    manifest.validate();
    final interruptedBackup = Directory(
      '$cacheRoot/.previous_${manifest.runtimeId}',
    );
    if (!Platform.isWindows && interruptedBackup.existsSync()) {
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
      _emitProgress(
        onProgress: onProgress,
        onProgressEvent: onProgressEvent,
        event: RuntimeProgressEvent(
          kind: RuntimeProgressKind.cacheHit,
          message: 'Using verified cached runtime (${manifest.runtimeId})',
        ),
      );
      return getFlutterZeroDir(manifest).resolveSymbolicLinksSync();
    }

    _emitProgress(
      onProgress: onProgress,
      onProgressEvent: onProgressEvent,
      event: RuntimeProgressEvent(
        kind: RuntimeProgressKind.info,
        message:
            'Runtime ${manifest.runtimeId} not found or corrupted locally. Provisioning...',
      ),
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
      final totalStages = Platform.isMacOS ? 5 : 4;
      if (localSource != null) {
        _emitProgress(
          onProgress: onProgress,
          onProgressEvent: onProgressEvent,
          event: RuntimeProgressEvent(
            kind: RuntimeProgressKind.stage,
            message: 'Copying local Flutter Zero runtime',
            stage: 1,
            totalStages: totalStages,
          ),
        );
        _copyDirectory(Directory(localSource), flutterZeroTarget);
      } else {
        _emitProgress(
          onProgress: onProgress,
          onProgressEvent: onProgressEvent,
          event: RuntimeProgressEvent(
            kind: RuntimeProgressKind.stage,
            message: 'Downloading Flutter Zero',
            stage: 1,
            totalStages: totalStages,
          ),
        );
        final cloneResult = await _runStreamingProcess(
          'git',
          [
            'clone',
            '--progress',
            if (Platform.isWindows) ...[
              '--config',
              'core.autocrlf=false',
              '--config',
              'core.longpaths=true',
            ],
            manifest.flutterZeroRemote,
            flutterZeroTarget.path,
          ],
          source: 'git',
          onProgress: onProgress,
          onProgressEvent: onProgressEvent,
        );
        if (cloneResult.exitCode != 0) {
          throw StateError(
            'Failed to clone Flutter Zero from ${manifest.flutterZeroRemote}:\n${cloneResult.stderr}',
          );
        }
      }

      _emitProgress(
        onProgress: onProgress,
        onProgressEvent: onProgressEvent,
        event: RuntimeProgressEvent(
          kind: RuntimeProgressKind.stage,
          message: 'Checking pinned runtime revision',
          stage: 2,
          totalStages: totalStages,
        ),
      );
      if (localSource == null) {
        final checkoutResult = await _runStreamingProcess(
          'git',
          ['checkout', manifest.flutterZeroRevision],
          workingDirectory: flutterZeroTarget.path,
          source: 'git',
          onProgress: onProgress,
          onProgressEvent: onProgressEvent,
        );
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

      _applyToolingPatch(flutterZeroTarget, manifest);

      final toolchainEnvironment = {
        'FLUTTER_ROOT': flutterZeroTarget.path,
        'FLUTTER_STORAGE_BASE_URL': manifest.flutterStorageBaseUrl,
        'FLUTTER_PREBUILT_ENGINE_VERSION': manifest.flutterEngineRevision,
        'FLUTTER_REALM': '',
      };

      _emitProgress(
        onProgress: onProgress,
        onProgressEvent: onProgressEvent,
        event: RuntimeProgressEvent(
          kind: RuntimeProgressKind.stage,
          message: 'Downloading Dart SDK and Android engine artefacts',
          stage: 3,
          totalStages: totalStages,
        ),
      );
      final androidProvision = await _runStreamingProcess(
        Platform.isWindows
            ? r'bin\flutter.bat'
            : '${flutterZeroTarget.path}/bin/flutter',
        ['precache', '--android'],
        workingDirectory: Platform.isWindows ? flutterZeroTarget.path : null,
        runInShell: Platform.isWindows,
        environment: toolchainEnvironment,
        source: 'android',
        onProgress: onProgress,
        onProgressEvent: onProgressEvent,
      );
      if (androidProvision.exitCode != 0) {
        throw StateError(
          'Android toolchain provisioning failed: ${androidProvision.stderr}',
        );
      }

      if (Platform.isMacOS) {
        _emitProgress(
          onProgress: onProgress,
          onProgressEvent: onProgressEvent,
          event: RuntimeProgressEvent(
            kind: RuntimeProgressKind.stage,
            message: 'Downloading iOS engine artefacts',
            stage: 4,
            totalStages: totalStages,
          ),
        );
        final iosProvision = await _runStreamingProcess(
          '${flutterZeroTarget.path}/bin/flutter',
          ['precache', '--ios'],
          environment: toolchainEnvironment,
          source: 'ios',
          onProgress: onProgress,
          onProgressEvent: onProgressEvent,
        );
        if (iosProvision.exitCode != 0) {
          throw StateError(
            'iOS toolchain provisioning failed: ${iosProvision.stderr}',
          );
        }
      }

      _emitProgress(
        onProgress: onProgress,
        onProgressEvent: onProgressEvent,
        event: RuntimeProgressEvent(
          kind: RuntimeProgressKind.stage,
          message: 'Verifying and installing runtime',
          stage: totalStages,
          totalStages: totalStages,
        ),
      );
      _emitLegacyProgress(onProgress, 'Writing runtime metadata...');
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
        Platform.isWindows
            ? '.generation_'
            : '.generation_${manifest.runtimeId}_',
      );
      generation.deleteSync();
      stagingDir.renameSync(generation.path);
      final activation = Link('${stagingDir.path}.activation');
      final backup = Directory('$cacheRoot/.previous_${manifest.runtimeId}');
      var legacyMoved = false;
      try {
        final name = generation.uri.pathSegments
            .where((s) => s.isNotEmpty)
            .last;
        if (Platform.isWindows) {
          final selection = File(activation.path);
          try {
            selection.writeAsStringSync('$name\n', flush: true);
            selection.renameSync(_runtimeSelection(manifest.runtimeId).path);
          } finally {
            if (selection.existsSync()) selection.deleteSync();
          }
        } else {
          activation.createSync(name);
          if (FileSystemEntity.typeSync(targetDir.path, followLinks: false) ==
              FileSystemEntityType.directory) {
            targetDir.renameSync(backup.path);
            legacyMoved = true;
          }
          activateRuntimeLink(activation, targetDir.path);
        }
      } catch (_) {
        if (legacyMoved) backup.renameSync(targetDir.path);
        generation.deleteSync(recursive: true);
        rethrow;
      } finally {
        if (activation.existsSync()) activation.deleteSync();
      }
      // Superseded generations remain available to running commands until prune.
      _emitProgress(
        onProgress: onProgress,
        onProgressEvent: onProgressEvent,
        event: const RuntimeProgressEvent(
          kind: RuntimeProgressKind.success,
          message: 'Natively runtime ready',
        ),
      );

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
  List<Directory> listCachedRuntimes() => _cachedRuntimes().values.toList();

  Iterable<String> listCachedRuntimeIds() => _cachedRuntimes().keys;

  Map<String, Directory> _cachedRuntimes() {
    final root = Directory(cacheRoot);
    if (!root.existsSync()) return {};
    final entries = <String, Directory>{};
    for (final entry in root.listSync()) {
      if (entry is Directory) {
        final name = entry.uri.pathSegments.reversed.skip(1).first;
        if (!name.startsWith('.')) entries.putIfAbsent(name, () => entry);
      } else if (Platform.isWindows && entry is File) {
        final name = entry.uri.pathSegments.last;
        if (!name.startsWith('.') && name.endsWith('.active')) {
          final id = name.substring(0, name.length - '.active'.length);
          final selected = _selectedWindowsRuntime(id);
          if (selected != null) entries[id] = selected;
        }
      }
    }
    return entries;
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
    final all = _cachedRuntimes();
    var pruned = 0;
    for (final MapEntry(key: name, value: dir) in all.entries) {
      if (!force && name == activeManifest.runtimeId) {
        continue; // preserve active runtime
      }
      final entry = Link(dir.path);
      final selection = _runtimeSelection(name);
      if (Platform.isWindows && selection.existsSync()) {
        // Retire the selection first. The generation sweep handles its files.
        selection.deleteSync();
      } else if (FileSystemEntity.typeSync(dir.path, followLinks: false) ==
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
    RuntimeProgressCallback? onProgressEvent,
    String? localSourceOverride,
  }) async {
    return ensureRuntime(
      manifest,
      onProgress: onProgress,
      onProgressEvent: onProgressEvent,
      localSourceOverride: localSourceOverride,
      replace: true,
    );
  }

  Future<_StreamingProcessResult> _runStreamingProcess(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
    Map<String, String>? environment,
    bool runInShell = false,
    required String source,
    void Function(String message)? onProgress,
    RuntimeProgressCallback? onProgressEvent,
  }) async {
    final process = await Process.start(
      executable,
      arguments,
      workingDirectory: workingDirectory,
      environment: environment,
      runInShell: runInShell,
    );
    final stdoutBuffer = StringBuffer();
    final stderrBuffer = StringBuffer();

    Future<void> forward(Stream<List<int>> stream, StringBuffer capture) async {
      final pending = StringBuffer();
      await for (final chunk in stream.transform(utf8.decoder)) {
        pending.write(chunk);
        var text = pending.toString();
        var boundary = _nextOutputBoundary(text);
        while (boundary >= 0) {
          final line = text.substring(0, boundary);
          final separatorLength =
              boundary + 1 < text.length &&
                  text.codeUnitAt(boundary) == 13 &&
                  text.codeUnitAt(boundary + 1) == 10
              ? 2
              : 1;
          text = text.substring(boundary + separatorLength);
          _emitProcessLine(
            line,
            source: source,
            capture: capture,
            onProgress: onProgress,
            onProgressEvent: onProgressEvent,
          );
          boundary = _nextOutputBoundary(text);
        }
        pending
          ..clear()
          ..write(text);
      }
      final tail = pending.toString();
      if (tail.isNotEmpty) {
        _emitProcessLine(
          tail,
          source: source,
          capture: capture,
          onProgress: onProgress,
          onProgressEvent: onProgressEvent,
        );
      }
    }

    await Future.wait([
      forward(process.stdout, stdoutBuffer),
      forward(process.stderr, stderrBuffer),
    ]);
    final exitCode = await process.exitCode;
    return _StreamingProcessResult(
      exitCode: exitCode,
      stdout: stdoutBuffer.toString(),
      stderr: stderrBuffer.toString(),
    );
  }

  int _nextOutputBoundary(String value) {
    final newline = value.indexOf('\n');
    final carriageReturn = value.indexOf('\r');
    if (newline < 0) return carriageReturn;
    if (carriageReturn < 0) return newline;
    return newline < carriageReturn ? newline : carriageReturn;
  }

  void _emitProcessLine(
    String rawLine, {
    required String source,
    required StringBuffer capture,
    void Function(String message)? onProgress,
    RuntimeProgressCallback? onProgressEvent,
  }) {
    final line = rawLine.trim();
    if (line.isEmpty) return;
    capture.writeln(line);
    final event = RuntimeProgressEvent(
      kind: RuntimeProgressKind.process,
      message: line,
      source: source,
    );
    onProgressEvent?.call(event);
    if (_isMeaningfulProcessProgress(line)) {
      onProgress?.call(line);
    }
  }

  bool _isMeaningfulProcessProgress(String line) {
    final lower = line.toLowerCase();
    return RegExp(r'\b\d{1,3}%').hasMatch(line) ||
        lower.contains('downloading') ||
        lower.contains('downloaded') ||
        lower.contains('receiving objects') ||
        lower.contains('resolving deltas') ||
        lower.contains('compressing objects') ||
        lower.contains('building flutter tool') ||
        lower.contains('material fonts') ||
        lower.contains('flutter_patched_sdk') ||
        lower.contains('sky_engine') ||
        lower.contains('gen_snapshot') ||
        lower.contains('unzip') ||
        lower.contains('extract') ||
        lower.contains('install');
  }

  void _emitProgress({
    required void Function(String message)? onProgress,
    required RuntimeProgressCallback? onProgressEvent,
    required RuntimeProgressEvent event,
  }) {
    onProgressEvent?.call(event);
    _emitLegacyProgress(onProgress, event.message);
  }

  void _emitLegacyProgress(
    void Function(String message)? onProgress,
    String message,
  ) {
    onProgress?.call(message);
  }

  bool _toolingMatches(String sdk, RuntimeManifest manifest) {
    final expected = manifest.toolingPatchDigest == null
        ? ''
        : runtimeToolingPatch;
    return runtimeToolingDiff(sdk) == expected;
  }

  void _applyToolingPatch(Directory sdk, RuntimeManifest manifest) {
    if (manifest.toolingPatchDigest == null) return;

    applyRuntimeToolingPatch(
      sdk,
      patch: runtimeToolingPatch,
      expectedDigest: manifest.toolingPatchDigest!,
    );

    // Only staging is modified. A copied snapshot can still contain the old tool.
    for (final name in ['flutter_tools.snapshot', 'flutter_tools.stamp']) {
      final file = File('${sdk.path}/bin/cache/$name');
      if (file.existsSync()) file.deleteSync();
    }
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

class _StreamingProcessResult {
  const _StreamingProcessResult({
    required this.exitCode,
    required this.stdout,
    required this.stderr,
  });

  final int exitCode;
  final String stdout;
  final String stderr;
}
