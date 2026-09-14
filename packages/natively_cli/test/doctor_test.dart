import 'dart:io';

import 'package:natively_cli/natively_cli.dart';
import 'package:test/test.dart';

class _FakeInspector implements PlatformEnvironmentInspector {
  _FakeInspector({
    this.isMacOS = true,
    this.env = const {},
    this.existingDirs = const {},
    this.processResponses = const {},
  });

  @override
  final bool isMacOS;
  final Map<String, String> env;
  final Set<String> existingDirs;
  final Map<String, ProcessResult> processResponses;

  @override
  String? getEnv(String name) => env[name];

  @override
  bool dirExists(String path) => existingDirs.contains(path);

  @override
  bool fileExists(String path) => true;

  @override
  Future<ProcessResult?> runProcess(
    String executable,
    List<String> args,
  ) async {
    final key = '$executable ${args.join(' ')}';
    if (processResponses.containsKey(key)) {
      return processResponses[key];
    }
    if (processResponses.containsKey(executable)) {
      return processResponses[executable];
    }
    return ProcessResult(0, 1, '', 'command not found');
  }
}

void main() {
  group('DoctorCommand', () {
    late Directory tempDir;
    late RuntimeCache cache;
    late RuntimeManifest manifest;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('doctor_test_');
      cache = RuntimeCache(cacheRoot: tempDir.path);
      manifest = RuntimeManifest.canonical;
    });

    tearDown(() {
      try {
        tempDir.deleteSync(recursive: true);
      } catch (_) {}
    });

    test('reports warning when runtime is not yet provisioned', () async {
      final inspector = _FakeInspector(
        isMacOS: true,
        env: {'ANDROID_HOME': '/mock/android/sdk'},
        existingDirs: {
          '/mock/android/sdk',
          '/mock/android/sdk/platforms/android-36',
          '/mock/android/sdk/ndk/28.2.13676358',
          '/mock/android/sdk/cmake/3.22.1',
        },
        processResponses: {
          'xcode-select -p': ProcessResult(0, 0, '/Applications/Xcode.app', ''),
          'xcodebuild -version': ProcessResult(0, 0, 'Xcode 16.0', ''),
          'xcrun simctl list runtimes': ProcessResult(
            0,
            0,
            'iOS 18.0 (18A335)',
            '',
          ),
          '/mock/android/sdk/platform-tools/adb version': ProcessResult(
            0,
            0,
            'adb 1.0.41',
            '',
          ),
          'java -version': ProcessResult(0, 0, '', 'openjdk version "17.0.1"'),
        },
      );

      final outLines = <String>[];
      final doctor = DoctorCommand(
        cache: cache,
        manifest: manifest,
        inspector: inspector,
      );

      final code = await doctor.run([], onOut: outLines.add);
      expect(code, equals(0)); // Warning is non-blocking for doctor overall
      final output = outLines.join('\n');
      expect(output, contains('[!] Managed Runtime'));
      expect(output, contains('not yet provisioned in cache'));
      expect(output, contains('[✓] iOS Toolchain (Xcode)'));
      expect(output, contains('[✓] Android Toolchain'));
    });

    test(
      'rejects metadata-only runtime even when platform tools are present',
      () async {
        // Create valid runtime cache
        final rtDir = cache.getRuntimeDir(manifest)
          ..createSync(recursive: true);
        final fzDir = Directory('${rtDir.path}/flutter-zero/bin')
          ..createSync(recursive: true);
        File('${fzDir.path}/flutter').writeAsStringSync('#!/bin/sh\n');
        File('${rtDir.path}/metadata.json').writeAsStringSync('''{
        "status": "ready",
        "flutterZeroRevision": "${manifest.flutterZeroRevision}"
      }''');

        final inspector = _FakeInspector(
          isMacOS: true,
          env: {'ANDROID_HOME': '/mock/android/sdk'},
          existingDirs: {
            '/mock/android/sdk',
            '/mock/android/sdk/platforms/android-36',
            '/mock/android/sdk/ndk/28.2.13676358',
            '/mock/android/sdk/cmake/3.22.1',
          },
          processResponses: {
            'xcode-select -p': ProcessResult(
              0,
              0,
              '/Applications/Xcode.app',
              '',
            ),
            'xcodebuild -version': ProcessResult(0, 0, 'Xcode 16.0', ''),
            'xcrun simctl list runtimes': ProcessResult(
              0,
              0,
              'iOS 18.0 (18A335)',
              '',
            ),
            '/mock/android/sdk/platform-tools/adb version': ProcessResult(
              0,
              0,
              'adb 1.0.41',
              '',
            ),
            'java -version': ProcessResult(
              0,
              0,
              '',
              'openjdk version "17.0.1"',
            ),
          },
        );

        final outLines = <String>[];
        final doctor = DoctorCommand(
          cache: cache,
          manifest: manifest,
          inspector: inspector,
        );

        final code = await doctor.run([], onOut: outLines.add);
        expect(code, equals(1));
        final output = outLines.join('\n');
        expect(output, contains('[✗] Managed Runtime'));
        expect(output, contains('failed integrity verification'));
        expect(output, contains('Doctor found blocking issues'));
      },
    );

    test('reports blocking issue when runtime is corrupt', () async {
      // Create corrupt runtime cache (missing flutter executable)
      final rtDir = cache.getRuntimeDir(manifest)..createSync(recursive: true);
      File('${rtDir.path}/metadata.json').writeAsStringSync('''{
        "status": "corrupted"
      }''');

      final inspector = _FakeInspector(
        isMacOS: false,
        env: {'ANDROID_HOME': '/mock/android/sdk'},
        existingDirs: {
          '/mock/android/sdk',
          '/mock/android/sdk/platforms/android-36',
          '/mock/android/sdk/ndk/28.2.13676358',
          '/mock/android/sdk/cmake/3.22.1',
        },
        processResponses: {
          '/mock/android/sdk/platform-tools/adb version': ProcessResult(
            0,
            0,
            'adb 1.0.41',
            '',
          ),
          'java -version': ProcessResult(0, 0, '', 'openjdk version "17.0.1"'),
        },
      );

      final outLines = <String>[];
      final doctor = DoctorCommand(
        cache: cache,
        manifest: manifest,
        inspector: inspector,
      );

      final code = await doctor.run([], onOut: outLines.add);
      expect(code, equals(1));
      final output = outLines.join('\n');
      expect(output, contains('[✗] Managed Runtime'));
      expect(output, contains('failed integrity verification'));
      expect(output, contains('Doctor found blocking issues'));
    });

    test('reports blocking issue when Xcode is missing on macOS', () async {
      final inspector = _FakeInspector(
        isMacOS: true,
        processResponses: {
          'xcode-select -p': ProcessResult(
            0,
            1,
            '',
            'xcode-select: error: unable to get active developer directory',
          ),
        },
      );

      final outLines = <String>[];
      final doctor = DoctorCommand(
        cache: cache,
        manifest: manifest,
        inspector: inspector,
      );

      final code = await doctor.run([], onOut: outLines.add);
      expect(code, equals(1));
      final output = outLines.join('\n');
      expect(output, contains('[✗] iOS Toolchain (Xcode)'));
      expect(output, contains('Install Xcode from the Mac App Store'));
    });
  });
}
