import 'dart:io';

import '../cache/runtime_cache.dart';
import '../command_runner.dart';
import '../manifest/runtime_manifest.dart';

/// Represents the status of an environment check.
enum DoctorStatus { ready, warning, blocking }

/// A single diagnostic check item.
class DoctorCheck {
  const DoctorCheck({
    required this.title,
    required this.status,
    required this.details,
    this.remediation,
  });

  final String title;
  final DoctorStatus status;
  final List<String> details;
  final String? remediation;
}

/// Environment inspector interface to allow full mockability in unit tests.
abstract class PlatformEnvironmentInspector {
  bool get isMacOS;
  String? getEnv(String name);
  bool dirExists(String path);
  bool fileExists(String path);
  Future<ProcessResult?> runProcess(String executable, List<String> args);
}

/// Real platform inspector using [Platform] and [Process].
class RealPlatformEnvironmentInspector implements PlatformEnvironmentInspector {
  const RealPlatformEnvironmentInspector();

  @override
  bool get isMacOS => Platform.isMacOS;

  @override
  String? getEnv(String name) => Platform.environment[name];

  @override
  bool dirExists(String path) => Directory(path).existsSync();

  @override
  bool fileExists(String path) => File(path).existsSync();

  @override
  Future<ProcessResult?> runProcess(
    String executable,
    List<String> args,
  ) async {
    try {
      return await Process.run(executable, args);
    } on ProcessException {
      return null;
    }
  }
}

/// Diagnostics command for verifying Natively environment and toolchain readiness.
class DoctorCommand extends NativelyCommand {
  const DoctorCommand({
    this.cache,
    this.manifest,
    this.inspector = const RealPlatformEnvironmentInspector(),
  });

  final RuntimeCache? cache;
  final RuntimeManifest? manifest;
  final PlatformEnvironmentInspector inspector;

  @override
  String get name => 'doctor';

  @override
  String get description =>
      'Show diagnostic information about the Natively development environment.';

  @override
  String get usage => 'natively doctor';

  @override
  Future<int> run(
    List<String> args, {
    void Function(String line)? onOut,
    void Function(String line)? onErr,
  }) async {
    if (args.isNotEmpty) {
      (onErr ?? print)('Usage: $usage');
      return 64;
    }
    final out = onOut ?? print;
    final activeCache = cache ?? RuntimeCache();
    final activeManifest = manifest ?? RuntimeManifest.canonical;

    out('Diagnosing Natively development environment...\n');

    final checks = <DoctorCheck>[];

    activeManifest.validate();

    // 1. Natively CLI & Manifest
    checks.add(await _checkCli(activeManifest));

    try {
      final executable = NativelyCommand.developmentDart();
      checks.add(
        DoctorCheck(
          title: 'Development Dart',
          status: DoctorStatus.ready,
          details: [
            'Compatible stable development SDK: $executable',
            'Canonical repository SDK is 3.13.2; runtime Dart is checked separately.',
          ],
        ),
      );
    } on StateError catch (error) {
      checks.add(
        DoctorCheck(
          title: 'Development Dart',
          status: DoctorStatus.blocking,
          details: [error.message],
          remediation: 'Set NATIVELY_DART to stable Dart 3.13.2.',
        ),
      );
    }

    // 2. Managed Runtime
    checks.add(await _checkRuntime(activeCache, activeManifest));

    // 3. iOS Toolchain (macOS only)
    if (inspector.isMacOS) {
      checks.add(await _checkIos());
    }

    // 4. Android Toolchain
    checks.add(await _checkAndroid());

    // Print results
    var hasBlocking = false;
    var hasWarning = false;

    for (final check in checks) {
      final symbol = switch (check.status) {
        DoctorStatus.ready => '[✓]',
        DoctorStatus.warning => '[!]',
        DoctorStatus.blocking => '[✗]',
      };

      out('$symbol ${check.title}');
      for (final d in check.details) {
        out('    • $d');
      }
      if (check.remediation != null) {
        out('    ! Remediation: ${check.remediation}');
      }
      out('');

      if (check.status == DoctorStatus.blocking) {
        hasBlocking = true;
      } else if (check.status == DoctorStatus.warning) {
        hasWarning = true;
      }
    }

    if (hasBlocking) {
      out(
        'Doctor found blocking issues. Resolve the errors above to build and run Natively applications.',
      );
      return 1;
    } else if (hasWarning) {
      out(
        'Doctor found warnings. Some optional platforms or tooling may not be available.',
      );
      return 0;
    } else {
      out(
        'All Natively development environment checks passed successfully! Ready to build.',
      );
      return 0;
    }
  }

  Future<DoctorCheck> _checkCli(RuntimeManifest manifest) async {
    return DoctorCheck(
      title: 'Natively CLI',
      status: DoctorStatus.ready,
      details: [
        'Version ${manifest.nativelyVersion}',
        'Pinned runtime: ${manifest.runtimeId}',
        'Pinned Flutter Zero revision: ${manifest.flutterZeroRevision.substring(0, 10)}',
      ],
    );
  }

  Future<DoctorCheck> _checkRuntime(
    RuntimeCache cache,
    RuntimeManifest manifest,
  ) async {
    final isInstalled = cache.isRuntimeInstalled(manifest);
    if (!isInstalled) {
      return DoctorCheck(
        title: 'Managed Runtime',
        status: DoctorStatus.warning,
        details: [
          'Runtime ${manifest.runtimeId} is not yet provisioned in cache (${cache.runtimesDir.path}).',
          'It will be automatically downloaded and verified on first "natively run" or "natively build".',
        ],
        remediation:
            'Run "natively runtime repair" to provision the runtime eagerly.',
      );
    }

    final isVerified = cache.verifyRuntime(manifest);
    if (!isVerified) {
      return DoctorCheck(
        title: 'Managed Runtime',
        status: DoctorStatus.blocking,
        details: [
          'Runtime ${manifest.runtimeId} is present at ${cache.runtimesDir.path} but failed integrity verification.',
        ],
        remediation:
            'Run "natively runtime repair" to safely re-provision the runtime.',
      );
    }

    return DoctorCheck(
      title: 'Managed Runtime',
      status: DoctorStatus.ready,
      details: [
        'Runtime ${manifest.runtimeId} verified and ready.',
        'Location: ${cache.runtimeDirectory(manifest).path}',
        'Engine revision: ${manifest.flutterEngineRevision.substring(0, 10)}',
      ],
    );
  }

  Future<DoctorCheck> _checkIos() async {
    final xcodeSelect = await inspector.runProcess('xcode-select', ['-p']);
    if (xcodeSelect == null || xcodeSelect.exitCode != 0) {
      return const DoctorCheck(
        title: 'iOS Toolchain (Xcode)',
        status: DoctorStatus.blocking,
        details: ['Xcode command line tools or Xcode app not configured.'],
        remediation:
            'Install Xcode from the Mac App Store and run "sudo xcode-select --switch /Applications/Xcode.app".',
      );
    }

    final xcodePath = xcodeSelect.stdout.toString().trim();
    final xcodeVer = await inspector.runProcess('xcodebuild', ['-version']);
    if (xcodeVer == null || xcodeVer.exitCode != 0) {
      return const DoctorCheck(
        title: 'iOS Toolchain (Xcode)',
        status: DoctorStatus.blocking,
        details: ['xcodebuild -version failed.'],
        remediation: 'Install and select full Xcode.',
      );
    }
    final versionStr = xcodeVer.stdout.toString().split('\n').first;

    // Check simctl
    final simctl = await inspector.runProcess('xcrun', [
      'simctl',
      'list',
      'runtimes',
    ]);
    final hasSimRuntimes =
        simctl != null &&
        simctl.exitCode == 0 &&
        simctl.stdout.toString().contains('iOS');

    if (!hasSimRuntimes) {
      return DoctorCheck(
        title: 'iOS Toolchain (Xcode)',
        status: DoctorStatus.warning,
        details: [versionStr, 'No iOS Simulator runtime found.'],
        remediation:
            'Open Xcode > Settings > Platforms and install an iOS Simulator runtime.',
      );
    }

    return DoctorCheck(
      title: 'iOS Toolchain (Xcode)',
      status: DoctorStatus.ready,
      details: [
        versionStr,
        'Xcode path: $xcodePath',
        'iOS Simulator runtimes available.',
      ],
    );
  }

  Future<DoctorCheck> _checkAndroid() async {
    final details = <String>[];
    var isBlocking = false;

    String? remediation;

    // Check ANDROID_HOME or ANDROID_SDK_ROOT
    final localAppData = inspector.getEnv('LOCALAPPDATA');
    final windows = localAppData != null && !inspector.isMacOS;
    final androidHome =
        inspector.getEnv('ANDROID_HOME') ??
        inspector.getEnv('ANDROID_SDK_ROOT') ??
        (windows
            ? '$localAppData/Android/Sdk'
            : inspector.getEnv('HOME') == null
            ? null
            : '${inspector.getEnv('HOME')}/${inspector.isMacOS ? 'Library/Android/sdk' : 'Android/Sdk'}');
    if (androidHome == null || !inspector.dirExists(androidHome)) {
      details.add('ANDROID_HOME is not set or directory does not exist.');
      isBlocking = true;
      remediation ??=
          'Set ANDROID_HOME to your Android SDK installation directory.';
    } else {
      details.add('Android SDK: $androidHome');
      for (final required in [
        windows ? 'platforms/android-37' : 'platforms/android-36',
        'ndk/28.2.13676358',
        'cmake/3.22.1',
      ]) {
        if (!inspector.dirExists('$androidHome/$required')) {
          isBlocking = true;
          details.add('Missing Android SDK component: $required');
          remediation ??=
              'Install the listed components using Android SDK Manager.';
        }
      }
      final adb = await inspector.runProcess(
        '$androidHome/platform-tools/${windows ? 'adb.exe' : 'adb'}',
        ['version'],
      );
      if (adb == null || adb.exitCode != 0) {
        isBlocking = true;
        details.add('Android platform-tools/adb is unavailable.');
      }
    }

    // Check Java / JDK
    final javaRes = await inspector.runProcess('java', ['-version']);
    if (javaRes == null || javaRes.exitCode != 0) {
      details.add('Java/JDK is not found on PATH.');
      isBlocking = true;
      remediation ??= 'Install OpenJDK or set JAVA_HOME.';
    } else {
      final javaFirstLine =
          (javaRes.stderr.toString().isNotEmpty
                  ? javaRes.stderr
                  : javaRes.stdout)
              .toString()
              .split('\n')
              .first;
      details.add('Java: $javaFirstLine');
      final major = RegExp(r'version "(\d+)').firstMatch(javaFirstLine);
      if (major == null || int.parse(major[1]!) < 17) {
        isBlocking = true;
        details.add('JDK 17 or newer is required.');
      }
    }

    if (androidHome == null && javaRes == null) {
      isBlocking = true;
    }

    if (inspector.fileExists('pubspec.yaml')) {
      for (final path in [
        windows ? 'android/gradlew.bat' : 'android/gradlew',
        'android/gradle/wrapper/gradle-wrapper.jar',
        'android/gradle/wrapper/gradle-wrapper.properties',
      ]) {
        if (!inspector.fileExists(path)) {
          isBlocking = true;
          details.add('Project Gradle wrapper file missing: $path');
        }
      }
      details.add(
        'Gradle version comes from the project wrapper; execution is checked by build.',
      );
    }
    final status = isBlocking ? DoctorStatus.blocking : DoctorStatus.ready;

    return DoctorCheck(
      title: 'Android Toolchain',
      status: status,
      details: details,
      remediation: remediation,
    );
  }
}
