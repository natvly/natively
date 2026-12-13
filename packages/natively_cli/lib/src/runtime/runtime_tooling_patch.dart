import 'dart:io';

// ADR-0039: exact patch against the pinned Flutter Zero revision.
// Flutter source context is covered by Flutter's BSD-3-Clause LICENSE.
// Git blob SHA-1 identifies these bytes; verification also compares the entire diff.
const runtimeToolingPatchDigest = '7a0c9c169818c8d7ec250a16536df47dd44798a5';

const runtimeToolingPatch =
    r'''diff --git a/packages/flutter_tools/lib/src/base/command_help.dart b/packages/flutter_tools/lib/src/base/command_help.dart
index 1fca7096c3a3b4f9ca1d0a770bf8f043b7430601..7b876f108cdcb2042b0633628f7009c3647a1858 100644
--- a/packages/flutter_tools/lib/src/base/command_help.dart
+++ b/packages/flutter_tools/lib/src/base/command_help.dart
@@ -80,7 +80,7 @@ class CommandHelp {
'''
    ' \n'
    r'''   late final CommandHelpOption d = _makeOption(
     'd',
-    'Detach (terminate "flutter run" but leave application running).',
+    'Detach (terminate "natively run" but leave application running).',
   );
'''
    ' \n'
    r'''   late final CommandHelpOption f = _makeOption(
@@ -133,7 +133,7 @@ class CommandHelp {
     'debugDumpRenderTree',
   );
'''
    ' \n'
    r'''-  late final CommandHelpOption v = _makeOption('v', 'Open Flutter DevTools.');
+  late final CommandHelpOption v = _makeOption('v', 'Open DevTools.');
'''
    ' \n'
    r'''   late final CommandHelpOption w = _makeOption(
     'w',
diff --git a/packages/flutter_tools/lib/src/compile.dart b/packages/flutter_tools/lib/src/compile.dart
index 11073e13828c8ab05d393267a57bd422cff59a3b..cffceb395a17dc5cd1f885501a6cb1efbcc0d7a4 100644
--- a/packages/flutter_tools/lib/src/compile.dart
+++ b/packages/flutter_tools/lib/src/compile.dart
@@ -377,6 +377,20 @@ class KernelCompiler {
       ];
     }
 
+    final ({String packagesPath, String scheme, List<String> roots})? creationInputs =
+        buildMode == BuildMode.debug && trackWidgetCreation && targetModel == TargetModel.flutter
+        ? nativelyCreationInputs(
+            _fileSystem,
+            packageConfig,
+            packagesPath,
+            scheme: fileSystemScheme,
+            roots: fileSystemRoots ?? const <String>[],
+            extraOptions: extraFrontEndOptions,
+          )
+        : null;
+    final String? compilerPackagesPath = creationInputs?.packagesPath ?? packagesPath;
+    final String? compilerScheme = creationInputs?.scheme ?? fileSystemScheme;
+    final List<String>? compilerRoots = creationInputs?.roots ?? fileSystemRoots;
     final List<String> command =
         commandToStartFrontendServer +
         <String>[
@@ -394,16 +408,16 @@ class KernelCompiler {
             // The --target-os flag only makes sense for whole program compilation.
             if (targetOS != null) ...<String>['--target-os', targetOS],
           ],
-          if (packagesPath != null) ...<String>['--packages', packagesPath],
+          if (compilerPackagesPath != null) ...<String>['--packages', compilerPackagesPath],
           if (outputFilePath != null) ...<String>['--output-dill', outputFilePath],
           if (depFilePath != null &&
               (fileSystemRoots == null || fileSystemRoots.isEmpty)) ...<String>[
             '--depfile',
             depFilePath,
           ],
-          if (fileSystemRoots != null)
-            for (final String root in fileSystemRoots) ...<String>['--filesystem-root', root],
-          if (fileSystemScheme != null) ...<String>['--filesystem-scheme', fileSystemScheme],
+          if (compilerRoots != null)
+            for (final String root in compilerRoots) ...<String>['--filesystem-root', root],
+          if (compilerScheme != null) ...<String>['--filesystem-scheme', compilerScheme],
           if (initializeFromDill != null) ...<String>[
             '--incremental',
             '--initialize-from-dill',
@@ -765,6 +779,7 @@ class DefaultResidentCompiler implements ResidentCompiler {
        fileSystemScheme = buildInfo.fileSystemScheme,
        assumeInitializeFromDillUpToDate = buildInfo.assumeInitializeFromDillUpToDate,
        frontendServerStarterPath = buildInfo.frontendServerStarterPath,
+       _fileSystem = fileSystem,
        _logger = logger,
        _stdoutHandler = stdoutHandler ?? StdoutHandler(logger: logger, fileSystem: fileSystem),
        dartDefines = buildInfo.dartDefines,
@@ -783,6 +798,7 @@ class DefaultResidentCompiler implements ResidentCompiler {
     }
   }
 
+  final FileSystem _fileSystem;
   final Logger _logger;
   final ProcessManager _processManager;
   final Artifacts artifacts;
@@ -895,6 +911,7 @@ class DefaultResidentCompiler implements ResidentCompiler {
       return _compile(
         mainUri,
         request.outputPath,
+        packageConfig: request.packageConfig,
         additionalSourceUri: additionalSourceUri,
         nativeAssetsUri: nativeAssets,
       );
@@ -952,6 +969,7 @@ class DefaultResidentCompiler implements ResidentCompiler {
   Future<CompilerOutput?> _compile(
     String scriptUri,
     String? outputPath, {
+    required PackageConfig packageConfig,
     String? additionalSourceUri,
     String? nativeAssetsUri,
   }) async {
@@ -974,6 +992,23 @@ class DefaultResidentCompiler implements ResidentCompiler {
       ];
     }
 
+    final ({String packagesPath, String scheme, List<String> roots})? creationInputs =
+        buildMode == BuildMode.debug &&
+            trackWidgetCreation &&
+            targetModel == TargetModel.flutter &&
+            !testCompilation
+        ? nativelyCreationInputs(
+            _fileSystem,
+            packageConfig,
+            packagesPath,
+            scheme: fileSystemScheme,
+            roots: fileSystemRoots,
+            extraOptions: extraFrontEndOptions,
+          )
+        : null;
+    final String? compilerPackagesPath = creationInputs?.packagesPath ?? packagesPath;
+    final String? compilerScheme = creationInputs?.scheme ?? fileSystemScheme;
+    final List<String> compilerRoots = creationInputs?.roots ?? fileSystemRoots;
     final command = <String>[
       ...commandToStartFrontendServer,
       '--sdk-root',
@@ -993,12 +1028,12 @@ class DefaultResidentCompiler implements ResidentCompiler {
         '--libraries-spec',
         librariesSpec!,
       ],
-      if (packagesPath != null) ...<String>['--packages', packagesPath!],
+      if (compilerPackagesPath != null) ...<String>['--packages', compilerPackagesPath],
       ...buildModeOptions(buildMode, dartDefines),
       if (trackWidgetCreation) '--track-creation-locations',
       if (includeUnsupportedPlatformLibraryStubs) '--include-unsupported-platform-library-stubs',
-      for (final String root in fileSystemRoots) ...<String>['--filesystem-root', root],
-      if (fileSystemScheme != null) ...<String>['--filesystem-scheme', fileSystemScheme!],
+      for (final String root in compilerRoots) ...<String>['--filesystem-root', root],
+      if (compilerScheme != null) ...<String>['--filesystem-scheme', compilerScheme],
       if (initializeFromDill != null) ...<String>['--initialize-from-dill', initializeFromDill!],
       if (assumeInitializeFromDillUpToDate) '--assume-initialize-from-dill-up-to-date',
       if (additionalSourceUri != null) ...<String>[
diff --git a/packages/flutter_tools/lib/src/dart/package_map.dart b/packages/flutter_tools/lib/src/dart/package_map.dart
index 2cd7926c9e8d3a5e52acfa34c375e4bf8df2b2eb..42092c4c61bf68289cf058bc4ac59ef099d41345 100644
--- a/packages/flutter_tools/lib/src/dart/package_map.dart
+++ b/packages/flutter_tools/lib/src/dart/package_map.dart
@@ -4,6 +4,7 @@
 
 import 'dart:isolate';
 
+import 'package:crypto/crypto.dart';
 import 'package:meta/meta.dart';
 import 'package:package_config/package_config.dart';
 
@@ -12,6 +13,7 @@ import '../base/file_system.dart';
 import '../base/logger.dart';
 import '../base/platform.dart';
 import '../context/tool_context.dart';
+import '../convert.dart';
 
 /// Whether to ignore [Isolate.packageConfigSync] and force the fallback
 /// path in [currentPackageConfig].
@@ -175,3 +177,106 @@ extension PackageConfigWorkspaceExtension on PackageConfig {
     return Uri(scheme: 'package', path: '${bestMatch.name}/$rest');
   }
 }
+
+const _nativelyCreationReader = 'src/creation_location_v1.dart';
+const _nativelyCreationScheme = 'org-dartlang-root';
+const _nativelyCreationSource = """
+import 'dart:developer' show CreationLocation;
+
+({String file, int line, int column})? readWidgetCreationLocation(Object widget) {
+  final location = CreationLocation.of(widget);
+  return location == null
+      ? null
+      : (file: location.file, line: location.line, column: location.column);
+}
+""";
+
+bool hasNativelyCreationLocationReader(FileSystem fs, PackageConfig config) {
+  final Uri? uri = config['natively_runtime']?.packageUriRoot.resolve(_nativelyCreationReader);
+  return uri?.scheme == _fileScheme && fs.file(uri).existsSync();
+}
+
+/// Prepares compiler-only inputs. Pub resolution and asset discovery keep the
+/// original package map. The frontend resolves only the reader from the overlay.
+({String packagesPath, String scheme, List<String> roots})? nativelyCreationInputs(
+  FileSystem fs,
+  PackageConfig config,
+  String? packagesPath, {
+  required String? scheme,
+  required List<String> roots,
+  required List<String>? extraOptions,
+}) {
+  if (packagesPath == null ||
+      !hasNativelyCreationLocationReader(fs, config) ||
+      (extraOptions?.any(
+            (String option) =>
+                option == '--packages' ||
+                option.startsWith('--packages=') ||
+                option == '--filesystem-root' ||
+                option.startsWith('--filesystem-root=') ||
+                option == '--filesystem-scheme' ||
+                option.startsWith('--filesystem-scheme='),
+          ) ??
+          false)) {
+    return null;
+  }
+
+  final Package runtime = config['natively_runtime']!;
+  final File reader = fs.file(runtime.packageUriRoot.resolve(_nativelyCreationReader));
+  final String volume = fs.path.rootPrefix(reader.path);
+  final String overlayScheme = scheme ?? _nativelyCreationScheme;
+  String relativeToVolume(Uri uri) =>
+      fs.path.split(fs.path.relative(fs.file(uri).path, from: volume)).join('/');
+
+  final Map<String, Object?> document = PackageConfig.toJson(config);
+  final List<Object?> packages = document['packages']! as List<Object?>;
+  for (final entry in packages.cast<Map<String, Object?>>()) {
+    if (entry['name'] == runtime.name) {
+      entry['rootUri'] = Uri(
+        scheme: overlayScheme,
+        host: '',
+        path: '/${relativeToVolume(runtime.root)}/',
+      ).toString();
+      break;
+    }
+  }
+
+  final String packageJson = json.encode(document);
+  final fingerprint = sha256
+      .convert(utf8.encode('$packageJson\n$_nativelyCreationSource'))
+      .toString();
+  final Directory cache = fs
+      .file(packagesPath)
+      .absolute
+      .parent
+      .childDirectory('natively_creation_locations');
+  final Directory inputs = cache.childDirectory(fingerprint);
+  final String readerPath = relativeToVolume(reader.uri);
+  if (!inputs.existsSync()) {
+    cache.createSync(recursive: true);
+    final Directory staging = cache.createTempSync('.stage-');
+    try {
+      staging.childFile('package_config.json').writeAsStringSync(packageJson);
+      staging.childDirectory('overlay').childFile(readerPath)
+        ..createSync(recursive: true)
+        ..writeAsStringSync(_nativelyCreationSource);
+      try {
+        staging.renameSync(inputs.path);
+      } on FileSystemException {
+        // Another compiler may have published exactly these inputs.
+        if (!inputs.existsSync()) {
+          rethrow;
+        }
+      }
+    } finally {
+      if (staging.existsSync()) {
+        staging.deleteSync(recursive: true);
+      }
+    }
+  }
+  return (
+    packagesPath: inputs.childFile('package_config.json').path,
+    scheme: overlayScheme,
+    roots: <String>[inputs.childDirectory('overlay').path, ...roots, volume],
+  );
+}
diff --git a/packages/flutter_tools/lib/src/ios/code_signing.dart b/packages/flutter_tools/lib/src/ios/code_signing.dart
index 0f965ba4cfebac1d56d67cbfb6db214cfcbe43a1..ffb1a83fe6da275d407c57b345702365b963e537 100644
--- a/packages/flutter_tools/lib/src/ios/code_signing.dart
+++ b/packages/flutter_tools/lib/src/ios/code_signing.dart
@@ -435,7 +435,7 @@ class XcodeCodeSigningSettings {
       if (identity == null) {
         _logger.printError(
           'Saved signing certificate "$savedCertChoice" is not a valid development '
-          'certificate. To clear, use "flutter config --clear-ios-signing-settings"',
+          'certificate. To clear, use "natively config --clear-ios-signing-settings"',
         );
       }
     }
@@ -658,7 +658,7 @@ class XcodeCodeSigningSettings {
     if (validCodeSigningIdentities.contains(identity)) {
       if (printStatus) {
         _logger.printStatus(
-          'Found saved certificate choice "$identity". To clear, use "flutter config '
+          'Found saved certificate choice "$identity". To clear, use "natively config '
           '--clear-ios-signing-settings".',
         );
       }
@@ -771,7 +771,7 @@ class XcodeCodeSigningSettings {
'''
    ' \n'
    r'''     if (savedCertChoice != null || savedProfile != null) {
       _logger.printError(
-        'Code-signing settings are already set. To reset them, use "flutter config '
+        'Code-signing settings are already set. To reset them, use "natively config '
         '--clear-ios-signing-settings"',
       );
       return;
diff --git a/packages/flutter_tools/lib/src/ios/devices.dart b/packages/flutter_tools/lib/src/ios/devices.dart
index 2de2db0dc49863cf037a62c1b0c260b943f76f6d..e51011f92823239437c7a45f245aa1e2baf811f4 100644
--- a/packages/flutter_tools/lib/src/ios/devices.dart
+++ b/packages/flutter_tools/lib/src/ios/devices.dart
@@ -589,6 +589,27 @@ class IOSDevice extends Device {
       platformArgs,
       interfaceType: connectionInterface,
     );
+
+    // The VM service validates Host against its bind address. A wildcard bind
+    // cannot authenticate requests addressed to the device's concrete address.
+    String? wirelessServiceHost;
+    if (isCoreDevice && isWirelesslyConnected && debuggingOptions.debuggingEnabled) {
+      final devices = await _coreDeviceControl.getCoreDevices();
+      final device = devices.where((device) => device.udid == id).firstOrNull;
+      final address = device?.connectionProperties?.tunnelIPAddress;
+      final parsedAddress = address == null ? null : InternetAddress.tryParse(address);
+      if (parsedAddress == null ||
+          parsedAddress.isLoopback ||
+          parsedAddress.isMulticast ||
+          parsedAddress.rawAddress.every((byte) => byte == 0)) {
+        throwToolExit(
+          'Cannot determine the paired device tunnel address for secure wireless debugging.',
+        );
+      }
+      wirelessServiceHost = address;
+      launchArguments.removeWhere((argument) => argument.startsWith('--vm-service-host='));
+      launchArguments.add('--vm-service-host=$address');
+    }
     Status startAppStatus = _logger.startProgress('Installing and launching...');
 
     IOSDeploymentMethod? deploymentMethod;
@@ -713,6 +734,7 @@ class IOSDevice extends Device {
         localUri = await _discoverDartVMForCoreDevice(
           debuggingOptions: debuggingOptions,
           packageId: packageId,
+          wirelessServiceHost: wirelessServiceHost,
           vmServiceDiscovery: vmServiceDiscovery,
           package: package,
           deviceLogReader: deviceLogReader,
@@ -942,6 +964,7 @@ class IOSDevice extends Device {
   /// does not work on wireless devices, so only use mDNS for wireless devices.
   /// Wireless devices require using the device IP as the host.
   Future<Uri?> _discoverDartVMForCoreDevice({
+    String? wirelessServiceHost,
     required String packageId,
     required DebuggingOptions debuggingOptions,
     ProtocolDiscovery? vmServiceDiscovery,
@@ -991,7 +1014,7 @@ class IOSDevice extends Device {
     if (deviceLogReader is SharedIOSDeviceLogReader) {
       deviceLogReader.removeLogInterceptorByIdentifier(kJITCrashLogInterceptorIdentifier);
     }
-    return localUri;
+    return wirelessServiceHost == null ? localUri : localUri?.replace(host: wirelessServiceHost);
   }
 
   /// Listen to device logs for crash on iOS 18.4+ due to JIT restriction. If
diff --git a/packages/flutter_tools/lib/src/resident_runner.dart b/packages/flutter_tools/lib/src/resident_runner.dart
index 405626d51dbb268a3570d2ac581089be2be89892..2d23a26094954039422233dbdfc736babf21d3dc 100644
--- a/packages/flutter_tools/lib/src/resident_runner.dart
+++ b/packages/flutter_tools/lib/src/resident_runner.dart
@@ -1469,7 +1469,7 @@ abstract class ResidentRunner extends ResidentHandlers {
         }
'''
    ' \n'
    r'''         logger.printStatus(
-          'The Flutter DevTools debugger and profiler '
+          'The DevTools debugger and profiler '
           'on ${device.device!.name} is available at: ${urlToDisplayString(devToolsUri)}',
         );
       }
@@ -1479,7 +1479,7 @@ abstract class ResidentRunner extends ResidentHandlers {
'''
    ' \n'
    r'''   @override
   void printHelp({required bool details}) {
-    logger.printStatus('Flutter run key commands.');
+    logger.printStatus('Natively run key commands.');
     // Don't print the command in the case where the runner implements reload as
     // restart since it's misleading.
     if (canHotReload && !reloadIsRestart) {
diff --git a/packages/flutter_tools/lib/src/runner/flutter_command.dart b/packages/flutter_tools/lib/src/runner/flutter_command.dart
index 21192e1c5fb0b4c2416dc5feb25e4f64de4f8599..61608eb8bd97f1472f7a1db27df454369b317f6e 100644
--- a/packages/flutter_tools/lib/src/runner/flutter_command.dart
+++ b/packages/flutter_tools/lib/src/runner/flutter_command.dart
@@ -945,6 +945,7 @@ abstract class FlutterCommand extends Command<void> {
       );
     }
     final BuildMode buildMode = forcedBuildMode ?? getBuildMode();
+    final bool usesNativelyCreationReader = hasNativelyCreationLocationReader(_fs, packageConfig);
     if (buildMode != BuildMode.release && codeSizeDirectory != null) {
       throwToolExit('"--${FlutterOptions.kAnalyzeSize}" can only be used on release builds.');
     }
@@ -990,11 +991,16 @@ abstract class FlutterCommand extends Command<void> {
     }
     _addFlutterVersionToDartDefines(_flutterVersion, dartDefines);
     _addFeatureFlagsToDartDefines(dartDefines);
+    if (usesNativelyCreationReader && buildMode == BuildMode.debug && trackWidgetCreation) {
+      // Keep incremental caches compiled with the ordinary reader distinct.
+      dartDefines.add('natively.internal.creationLocationReader=1');
+    }
 
     return BuildInfo(
       buildMode,
       flavor,
-      trackWidgetCreation: trackWidgetCreation,
+      trackWidgetCreation:
+          trackWidgetCreation && (!usesNativelyCreationReader || buildMode == BuildMode.debug),
       frontendServerStarterPath: getValue(BuildInfoOptions.frontendServerStarterPath),
       extraFrontEndOptions: extraFrontEndOptions.isNotEmpty ? extraFrontEndOptions : null,
       extraGenSnapshotOptions: extraGenSnapshotOptions.isNotEmpty ? extraGenSnapshotOptions : null,
diff --git a/packages/flutter_tools/test/general.shard/base/command_help_test.dart b/packages/flutter_tools/test/general.shard/base/command_help_test.dart
index 70a17afb0aa5417c1edf8c3b1aed034dae463edc..558c72d229c5ecfe0370e3145f34a615f9ee1c7a 100644
--- a/packages/flutter_tools/test/general.shard/base/command_help_test.dart
+++ b/packages/flutter_tools/test/general.shard/base/command_help_test.dart
@@ -226,7 +226,7 @@ void main() {
         expect(
           commandHelp.d.toString(),
           equals(
-            '\x1B[1md\x1B[22m Detach (terminate "flutter run" but leave application running).',
+            '\x1B[1md\x1B[22m Detach (terminate "natively run" but leave application running).',
           ),
         );
         expect(
@@ -277,7 +277,7 @@ void main() {
             '\x1B[1mt\x1B[22m Dump rendering tree to the console.                          \x1B[90m(debugDumpRenderTree)\x1B[39m\x1B[22m',
           ),
         );
-        expect(commandHelp.v.toString(), equals('\x1B[1mv\x1B[22m Open Flutter DevTools.'));
+        expect(commandHelp.v.toString(), equals('\x1B[1mv\x1B[22m Open DevTools.'));
         expect(
           commandHelp.w.toString(),
           equals(
@@ -335,7 +335,7 @@ void main() {
         expect(commandHelp.c.toString(), equals('c Clear the screen'));
         expect(
           commandHelp.d.toString(),
-          equals('d Detach (terminate "flutter run" but leave application running).'),
+          equals('d Detach (terminate "natively run" but leave application running).'),
         );
         expect(commandHelp.g.toString(), equals('g Run source code generators.'));
         expect(commandHelp.hWithDetails.toString(), equals('h Repeat this help message.'));
@@ -373,7 +373,7 @@ void main() {
             't Dump rendering tree to the console.                          (debugDumpRenderTree)',
           ),
         );
-        expect(commandHelp.v.toString(), equals('v Open Flutter DevTools.'));
+        expect(commandHelp.v.toString(), equals('v Open DevTools.'));
         expect(
           commandHelp.w.toString(),
           equals(
diff --git a/packages/flutter_tools/test/general.shard/dart/package_map_test.dart b/packages/flutter_tools/test/general.shard/dart/package_map_test.dart
index b15aa1e466fbba522fdac36c10e23929b09d52be..c97f3527d9fd965510102ad67a7dd0656b274ab5 100644
--- a/packages/flutter_tools/test/general.shard/dart/package_map_test.dart
+++ b/packages/flutter_tools/test/general.shard/dart/package_map_test.dart
@@ -13,6 +13,76 @@ import '../../src/common.dart';
 import '../../src/fakes.dart';
 
 void main() {
+  test('Natively debug compiler inputs replace only the versioned reader', () {
+    final FileSystem fs = MemoryFileSystem.test();
+    final File original = fs.file('/app/.dart_tool/package_config.json')
+      ..createSync(recursive: true)
+      ..writeAsStringSync('ordinary package map');
+    final PackageConfig config = PackageConfig(<Package>[
+      Package('app', Uri.parse('file:///app/'), packageUriRoot: Uri.parse('lib/')),
+      Package(
+        'natively_runtime',
+        Uri.parse('file:///runtime%20source/'),
+        packageUriRoot: Uri.parse('lib/'),
+        languageVersion: LanguageVersion(3, 12),
+      ),
+    ]);
+    final File fallback = fs.file('/runtime source/lib/src/creation_location_v1.dart');
+    expect(hasNativelyCreationLocationReader(fs, config), isFalse);
+    fallback
+      ..createSync(recursive: true)
+      ..writeAsStringSync('fallback');
+    expect(hasNativelyCreationLocationReader(fs, config), isTrue);
+
+    final result = nativelyCreationInputs(
+      fs,
+      config,
+      original.path,
+      scheme: 'org-dartlang-root',
+      roots: <String>['/additional'],
+      extraOptions: null,
+    )!;
+    expect(result.roots.skip(1), <String>['/additional', '/']);
+    final File reader = fs
+        .directory(result.roots.first)
+        .childFile('runtime source/lib/src/creation_location_v1.dart');
+    expect(reader.readAsStringSync(), contains('CreationLocation.of(widget)'));
+    final PackageConfig selected = PackageConfig.parseString(
+      fs.file(result.packagesPath).readAsStringSync(),
+      fs.file(result.packagesPath).uri,
+    );
+    expect(selected['app']!.packageUriRoot, Uri.parse('file:///app/lib/'));
+    expect(
+      selected['natively_runtime']!.packageUriRoot,
+      Uri.parse('org-dartlang-root:///runtime%20source/lib/'),
+    );
+    expect(selected['natively_runtime']!.languageVersion, LanguageVersion(3, 12));
+    expect(fallback.readAsStringSync(), 'fallback');
+    expect(original.readAsStringSync(), 'ordinary package map');
+    expect(
+      nativelyCreationInputs(
+        fs,
+        config,
+        original.path,
+        scheme: result.scheme,
+        roots: <String>['/additional'],
+        extraOptions: null,
+      )!.packagesPath,
+      result.packagesPath,
+    );
+    expect(
+      nativelyCreationInputs(
+        fs,
+        config,
+        original.path,
+        scheme: result.scheme,
+        roots: <String>[],
+        extraOptions: <String>['--packages=custom.json'],
+      ),
+      isNull,
+    );
+  });
+
   group('findPackageConfigFile', () {
     late FileSystem fileSystem;
 
diff --git a/packages/flutter_tools/test/general.shard/ios/code_signing_test.dart b/packages/flutter_tools/test/general.shard/ios/code_signing_test.dart
index 219e6020d5b47a6239de05e7ce4e69e455f9003e..6d6c66f7b6dc1e304e89eab3c980f736e48b306d 100644
--- a/packages/flutter_tools/test/general.shard/ios/code_signing_test.dart
+++ b/packages/flutter_tools/test/general.shard/ios/code_signing_test.dart
@@ -1101,7 +1101,7 @@ Or run on an iOS simulator without code signing
         expect(
           logger.statusText,
           contains(
-            'Found saved certificate choice "iPhone Developer: Profile 3 (3333CCCC33)". To clear, use "flutter config --clear-ios-signing-settings"',
+            'Found saved certificate choice "iPhone Developer: Profile 3 (3333CCCC33)". To clear, use "natively config --clear-ios-signing-settings"',
           ),
         );
         expect(
@@ -1447,7 +1447,7 @@ Or run on an iOS simulator without code signing
         expect(
           logger.statusText,
           contains(
-            'Found saved certificate choice "iPhone Developer: Profile 3 (3333CCCC33)". To clear, use "flutter config --clear-ios-signing-settings"',
+            'Found saved certificate choice "iPhone Developer: Profile 3 (3333CCCC33)". To clear, use "natively config --clear-ios-signing-settings"',
           ),
         );
         expect(
diff --git a/packages/flutter_tools/test/general.shard/ios/ios_device_start_prebuilt_test.dart b/packages/flutter_tools/test/general.shard/ios/ios_device_start_prebuilt_test.dart
index d7d79f35fd1a6c35485683817d81d5d35e883878..c68dc41d23cc0ee89a49f537d156b926d0b464fc 100644
--- a/packages/flutter_tools/test/general.shard/ios/ios_device_start_prebuilt_test.dart
+++ b/packages/flutter_tools/test/general.shard/ios/ios_device_start_prebuilt_test.dart
@@ -837,6 +837,44 @@ void main() {
 
   group('IOSDevice.startApp for CoreDevice', () {
     group('in debug mode', () {
+      for (final address in <String?>[null, 'invalid', '0.0.0.0', '::', '127.0.0.1', 'ff02::1']) {
+        testUsingContext(
+          'rejects unusable wireless tunnel address $address before launch',
+          () async {
+            final fileSystem = MemoryFileSystem.test();
+            final launcher = FakeIOSCoreDeviceLauncher();
+            final device = setUpIOSDevice(
+              processManager: FakeProcessManager.empty(),
+              fileSystem: fileSystem,
+              isCoreDevice: true,
+              interfaceType: DeviceConnectionInterface.wireless,
+              coreDeviceControl: FakeIOSCoreDeviceControl(tunnelAddress: address),
+              coreDeviceLauncher: launcher,
+            );
+            final app = PrebuiltIOSApp(
+              projectBundleId: 'app',
+              bundleName: 'Runner',
+              uncompressedBundle: fileSystem.currentDirectory,
+              applicationPackage: fileSystem.currentDirectory,
+            );
+            await expectLater(
+              device.startApp(
+                app,
+                prebuiltApplication: true,
+                debuggingOptions: DebuggingOptions.enabled(BuildInfo.debug),
+                platformArgs: <String, dynamic>{},
+              ),
+              throwsToolExit(message: 'Cannot determine the paired device tunnel address'),
+            );
+            expect(launcher.launchedWithLLDB, isFalse);
+          },
+          overrides: {
+            Xcode: () => FakeXcode(currentVersion: Version(26, 0, 0)),
+            Analytics: () => FakeAnalytics(),
+          },
+        );
+      }
+
       testUsingContext(
         'uses LLDB with Xcode 26+',
         () async {
@@ -900,6 +938,76 @@ void main() {
         },
       );
 
+      testUsingContext(
+        'wireless CoreDevice binds and discovers the same tunnel address',
+        () async {
+          final FileSystem fileSystem = MemoryFileSystem.test();
+          final processManager = FakeProcessManager.empty();
+          final Directory bundleLocation = fileSystem.currentDirectory;
+          final fakeAnalytics = FakeAnalytics();
+          final fakeLauncher = FakeIOSCoreDeviceLauncher();
+          final IOSDevice device = setUpIOSDevice(
+            processManager: processManager,
+            fileSystem: fileSystem,
+            isCoreDevice: true,
+            interfaceType: DeviceConnectionInterface.wireless,
+            coreDeviceControl: FakeIOSCoreDeviceControl(tunnelAddress: 'fd00::123'),
+            coreDeviceLauncher: fakeLauncher,
+            analytics: fakeAnalytics,
+          );
+          final IOSApp iosApp = PrebuiltIOSApp(
+            projectBundleId: 'app',
+            bundleName: 'Runner',
+            uncompressedBundle: bundleLocation,
+            applicationPackage: bundleLocation,
+          );
+          final DeviceLogReader deviceLogReader = IOSDeviceLogReader.test(
+            iMobileDevice: FakeIMobileDevice(),
+            xcode: FakeXcode(currentVersion: Version(26, 0, 0)),
+            isCoreDevice: true,
+          );
+
+          device.portForwarder = const NoOpDevicePortForwarder();
+          device.setLogReader(iosApp, deviceLogReader);
+
+          // Start writing messages to the log reader.
+          Timer.run(() {
+            fakeLauncher.coreDeviceLogForwarder.addLog('Foo');
+            fakeLauncher.coreDeviceLogForwarder.addLog(
+              'The Dart VM service is listening on http://127.0.0.1:456',
+            );
+          });
+
+          final LaunchResult launchResult = await device.startApp(
+            iosApp,
+            prebuiltApplication: true,
+            debuggingOptions: DebuggingOptions.enabled(BuildInfo.debug),
+            platformArgs: <String, dynamic>{},
+          );
+
+          expect(launchResult.started, true);
+          expect(launchResult.hasVmService, true);
+          expect(launchResult.vmServiceUri!.host, 'fd00::123');
+          expect(fakeLauncher.arguments, contains('--vm-service-host=fd00::123'));
+          expect(fakeLauncher.arguments, isNot(contains('--vm-service-host=0.0.0.0')));
+          expect(fakeLauncher.arguments, isNot(contains('--disable-service-auth-codes')));
+          expect(fakeLauncher.launchedWithLLDB, true);
+          expect(fakeLauncher.launchedWithXcode, false);
+          expect(fakeAnalytics.sentEvents, [
+            Event.appleUsageEvent(
+              workflow: 'ios-physical-deployment',
+              parameter: IOSDeploymentMethod.coreDeviceWithLLDB.name,
+              result: 'debugging success',
+            ),
+          ]);
+        },
+        overrides: {
+          Xcode: () => FakeXcode(currentVersion: Version(26, 0, 0)),
+          Analytics: () => FakeAnalytics(),
+          MDnsVmServiceDiscovery: () => FakeMDnsVmServiceDiscovery(),
+        },
+      );
+
       testUsingContext(
         'calls prepareDeviceSupport when Xcode version is >= 16.3',
         () async {
@@ -2232,7 +2340,21 @@ class FakeXcodeDebug extends Fake implements XcodeDebug {
   }
 }
 
-class FakeIOSCoreDeviceControl extends Fake implements IOSCoreDeviceControl {}
+class FakeIOSCoreDeviceControl extends Fake implements IOSCoreDeviceControl {
+  FakeIOSCoreDeviceControl({this.tunnelAddress});
+  final String? tunnelAddress;
+
+  @override
+  Future<List<IOSCoreDevice>> getCoreDevices({
+    Duration timeout = const Duration(seconds: 5),
+    Completer<void>? cancelCompleter,
+  }) async => [
+    IOSCoreDevice.fromBetaJson({
+      'hardwareProperties': {'udid': '123'},
+      'connectionProperties': {'tunnelIPAddress': tunnelAddress},
+    }, logger: BufferLogger.test()),
+  ];
+}
 
 class FakeXcode extends Fake implements Xcode {
   FakeXcode({this.currentVersion});
@@ -2250,6 +2372,7 @@ class FakeIOSCoreDeviceLauncher extends Fake implements IOSCoreDeviceLauncher {
   bool lldbLaunchResult;
   bool xcodeLaunchResult;
   bool launchWithoutLLDBResult;
+  List<String> arguments = [];
   bool launchedWithLLDB = false;
   bool launchedWithoutLLDB = false;
   bool launchedWithXcode = false;
@@ -2272,6 +2395,7 @@ class FakeIOSCoreDeviceLauncher extends Fake implements IOSCoreDeviceLauncher {
     required BuildMode mode,
     required ShutdownHooks shutdownHooks,
   }) async {
+    arguments = launchArguments;
     launchedWithLLDB = true;
     return lldbLaunchResult;
   }
diff --git a/packages/flutter_tools/test/general.shard/resident_runner_test.dart b/packages/flutter_tools/test/general.shard/resident_runner_test.dart
index b479f16350526ace0c82620e1fab2ba0d403fbfb..2097aeff8d3321a5a7ddce542d9b6ec5d8939478 100644
--- a/packages/flutter_tools/test/general.shard/resident_runner_test.dart
+++ b/packages/flutter_tools/test/general.shard/resident_runner_test.dart
@@ -1173,7 +1173,7 @@ flutter:
         testLogger.statusText,
         equals(
           <dynamic>[
-            'Flutter run key commands.',
+            'Natively run key commands.',
             commandHelp.r,
             commandHelp.R,
             commandHelp.s,
@@ -1223,7 +1223,7 @@ flutter:
         testLogger.statusText,
         equals(
           <dynamic>[
-            'Flutter run key commands.',
+            'Natively run key commands.',
             commandHelp.r,
             commandHelp.R,
             commandHelp.hWithoutDetails,
@@ -1262,7 +1262,7 @@ flutter:
         testLogger.statusText,
         equals(
           <dynamic>[
-            'Flutter run key commands.',
+            'Natively run key commands.',
             commandHelp.s,
             commandHelp.hWithDetails,
             commandHelp.c,
@@ -1297,7 +1297,7 @@ flutter:
         testLogger.statusText,
         equals(
           <dynamic>[
-            'Flutter run key commands.',
+            'Natively run key commands.',
             commandHelp.hWithoutDetails,
             commandHelp.c,
             commandHelp.q,
diff --git a/packages/flutter_tools/test/general.shard/resident_web_runner_test.dart b/packages/flutter_tools/test/general.shard/resident_web_runner_test.dart
index 394ff4eb07b47512c5e0806372e5846b52199012..2829bd2e4431994c01471b21fe40dcc7a3280854 100644
--- a/packages/flutter_tools/test/general.shard/resident_web_runner_test.dart
+++ b/packages/flutter_tools/test/general.shard/resident_web_runner_test.dart
@@ -737,7 +737,7 @@ name: my_app
         'Waiting for connection from debug service on FakeDevice...\n'
         'Debug service listening on ws://127.0.0.1/abcd/\n'
         'A Dart VM Service on FakeDevice is available at: http://127.0.0.1/abcd/\n'
-        'The Flutter DevTools debugger and profiler on FakeDevice is available at: http://127.0.0.1/abcd/\n'
+        'The DevTools debugger and profiler on FakeDevice is available at: http://127.0.0.1/abcd/\n'
         '\n'
         'first\n'
         '\n'
@@ -786,7 +786,7 @@ name: my_app
         'Debug service listening on ws://127.0.0.1/abcd/\n'
         'A Dart VM Service on FakeDevice is available at: http://127.0.0.1/abcd/\n'
         'The Dart Tooling Daemon is available at: ws://127.0.0.1/efgh/\n'
-        'The Flutter DevTools debugger and profiler on FakeDevice is available at: http://127.0.0.1/abcd/\n',
+        'The DevTools debugger and profiler on FakeDevice is available at: http://127.0.0.1/abcd/\n',
       );
     },
     overrides: <Type, Generator>{
diff --git a/packages/flutter_tools/test/integration.shard/devtools_uri_test.dart b/packages/flutter_tools/test/integration.shard/devtools_uri_test.dart
index 088af04636a63feb3999b8e4d81e3a54ef15b6e1..3bfc376a631424c8f9f368e7eea4b72eba5efe20 100644
--- a/packages/flutter_tools/test/integration.shard/devtools_uri_test.dart
+++ b/packages/flutter_tools/test/integration.shard/devtools_uri_test.dart
@@ -28,7 +28,7 @@ void main() {
   // Regression test for https://github.com/flutter/flutter/issues/126691
   testWithoutContext('flutter run --start-paused prints DevTools URI', () async {
     final completer = Completer<void>();
-    const matcher = 'The Flutter DevTools debugger and profiler on';
+    const matcher = 'The DevTools debugger and profiler on';
'''
    ' \n'
    r'''     final Process process = await processManager.start(<String>[
       flutterBin,
diff --git a/packages/flutter_tools/test/integration.shard/isolated/native_assets_flutter_run_test.dart b/packages/flutter_tools/test/integration.shard/isolated/native_assets_flutter_run_test.dart
index 9ef08e4d6d1d543feb60a26f301bb56f9bddbdfd..f9d7aab0747403e47c9ed08657d4ed924acd4538 100644
--- a/packages/flutter_tools/test/integration.shard/isolated/native_assets_flutter_run_test.dart
+++ b/packages/flutter_tools/test/integration.shard/isolated/native_assets_flutter_run_test.dart
@@ -53,7 +53,7 @@ void main() {
             exampleDirectory.path,
             <Transition>[
               Multiple.contains(
-                <Pattern>['Flutter run key commands.'],
+                <Pattern>['Natively run key commands.'],
                 handler: (String line) {
                   if (buildMode == 'debug') {
                     // Do a hot reload diff on the initial dill file.
@@ -154,7 +154,7 @@ void main() {
             // Both patterns have to match before the file is replaced: the app
             // has to have stored something through the copy it loaded first.
             Multiple.contains(
-              <Pattern>['Flutter run key commands.', _storedMarker],
+              <Pattern>['Natively run key commands.', _storedMarker],
               handler: (String line) {
                 try {
                   replaceWithCopy(bundledFrameworkBinaryMacOS(exampleDirectory, 'debug'));
diff --git a/packages/flutter_tools/test/integration.shard/observatory_port_test.dart b/packages/flutter_tools/test/integration.shard/observatory_port_test.dart
index f3a9c8b7d1850d6302ace2afd2d354903d8fd6d1..3885b68e38ce6b78a500bf6ff26e2ff69737a98a 100644
--- a/packages/flutter_tools/test/integration.shard/observatory_port_test.dart
+++ b/packages/flutter_tools/test/integration.shard/observatory_port_test.dart
@@ -25,7 +25,7 @@ Future<void> waitForVmServiceMessage(Process process, int port) async {
   process.stdout.transform(utf8.decoder).listen((String line) {
     printOnFailure(line);
     if (line.contains(
-      'The Flutter DevTools debugger and profiler on Flutter test device is available at',
+      'The DevTools debugger and profiler on Flutter test device is available at',
     )) {
       if (line.contains('http://127.0.0.1:$port')) {
         completer.complete();
diff --git a/packages/flutter_tools/test/integration.shard/overall_experience_test.dart b/packages/flutter_tools/test/integration.shard/overall_experience_test.dart
index 2285cefdcdc426e2289338a80259021735a19ffc..014e339586eba82becdc7940b3d4cd5b903a4af6 100644
--- a/packages/flutter_tools/test/integration.shard/overall_experience_test.dart
+++ b/packages/flutter_tools/test/integration.shard/overall_experience_test.dart
@@ -101,7 +101,7 @@ void main() {
         testDirectory,
         <Transition>[
           Multiple(
-            <Pattern>['Flutter run key commands.', 'called paint'],
+            <Pattern>['Natively run key commands.', 'called paint'],
             handler: (String line) {
               pid = int.parse(fileSystem.file(pidFile).readAsStringSync());
               processManager.killPid(pid, ProcessSignal.sigusr1);
@@ -193,7 +193,7 @@ void main() {
         testDirectory,
         <Transition>[
           Multiple(
-            <Pattern>['Flutter run key commands.', 'called main', 'called paint'],
+            <Pattern>['Natively run key commands.', 'called main', 'called paint'],
             handler: (String line) {
               return 'r';
             },
@@ -294,7 +294,7 @@ void main() {
           Barrier(RegExp(r'^A Dart VM Service on Flutter test device is available at: ')),
           Barrier(
             RegExp(
-              r'^The Flutter DevTools debugger and profiler on Flutter test device is available at: ',
+              r'^The DevTools debugger and profiler on Flutter test device is available at: ',
             ),
             handler: (String line) {
               return 'r';
@@ -384,7 +384,7 @@ void main() {
     // The idea is to verify that we're not outputting spurious messages.
     // WHEN EDITING THIS TEST PLEASE CAREFULLY CONSIDER WHETHER THE NEW OUTPUT IS AN IMPROVEMENT.
     final String testDirectory = fileSystem.path.join(flutterRoot, 'examples', 'hello_world');
-    final finalLine = RegExp(r'^The Flutter DevTools');
+    final finalLine = RegExp(r'^The DevTools');
     final ProcessTestResult result = await runFlutter(
       <String>['run', '-dflutter-tester'],
       testDirectory,
@@ -412,23 +412,23 @@ void main() {
         startsWith('Launching '),
         startsWith('Syncing files to device Flutter test device...'),
         '',
-        'Flutter run key commands.',
+        'Natively run key commands.',
         startsWith('r Hot reload.'),
         'R Hot restart.',
         'h List all available interactive commands.',
-        'd Detach (terminate "flutter run" but leave application running).',
+        'd Detach (terminate "natively run" but leave application running).',
         'c Clear the screen',
         'q Quit (terminate the application on the device).',
         '',
         startsWith('A Dart VM Service on Flutter test device is available at: http://'),
         startsWith(
-          'The Flutter DevTools debugger and profiler on Flutter test device is available at: http://',
+          'The DevTools debugger and profiler on Flutter test device is available at: http://',
         ),
         '',
-        'Flutter run key commands.',
+        'Natively run key commands.',
         startsWith('r Hot reload.'),
         'R Hot restart.',
-        'v Open Flutter DevTools.',
+        'v Open DevTools.',
         'w Dump widget hierarchy to the console.                                               (debugDumpApp)',
         't Dump rendering tree to the console.                                          (debugDumpRenderTree)',
         'L Dump layer tree to the console.                                               (debugDumpLayerTree)',
@@ -444,13 +444,13 @@ void main() {
         'a Toggle timeline events for all widget build methods.                    (debugProfileWidgetBuilds)',
         'g Run source code generators.',
         'h Repeat this help message.',
-        'd Detach (terminate "flutter run" but leave application running).',
+        'd Detach (terminate "natively run" but leave application running).',
         'c Clear the screen',
         'q Quit (terminate the application on the device).',
         '',
         startsWith('A Dart VM Service on Flutter test device is available at: http://'),
         startsWith(
-          'The Flutter DevTools debugger and profiler on Flutter test device is available at: http://',
+          'The DevTools debugger and profiler on Flutter test device is available at: http://',
         ),
         '',
         'Application finished.',
diff --git a/packages/flutter_tools/test/integration.shard/widget_preview_smoke_test.dart b/packages/flutter_tools/test/integration.shard/widget_preview_smoke_test.dart
index 76af3eacd9a9f262f9245b847c7543aafbdee8a3..4aca903acc4a5b0dbf280630a3bce22fab5f7ca8 100644
--- a/packages/flutter_tools/test/integration.shard/widget_preview_smoke_test.dart
+++ b/packages/flutter_tools/test/integration.shard/widget_preview_smoke_test.dart
@@ -145,7 +145,7 @@ void main() {
       await runWidgetPreview(
         tempDir: tempDir,
         expectedMessages: <Pattern>[
-          'The Flutter DevTools debugger and profiler on Chrome is available at: $devtoolsUri',
+          'The DevTools debugger and profiler on Chrome is available at: $devtoolsUri',
         ],
         devToolsServerAddress: devtoolsUri,
       );
''';

/// Uses a fixed patch format; user diff preferences are not runtime identity.
String? runtimeToolingDiff(String sdk) {
  final result = Process.runSync('git', [
    '-c',
    'diff.noprefix=false',
    '-c',
    'diff.mnemonicPrefix=false',
    '-c',
    'diff.suppressBlankEmpty=false',
    'diff',
    '--no-ext-diff',
    '--no-textconv',
    '--no-color',
    '--no-relative',
    '--src-prefix=a/',
    '--dst-prefix=b/',
    '--line-prefix=',
    '--no-renames',
    '--diff-algorithm=myers',
    '--indent-heuristic',
    '--unified=3',
    '--inter-hunk-context=0',
    '-O',
    '/dev/null',
    '--binary',
    '--full-index',
    'HEAD',
    '--',
  ], workingDirectory: sdk);
  return result.exitCode == 0 ? result.stdout.toString() : null;
}

/// Applies and verifies a patch in staging, never in an active runtime.
void applyRuntimeToolingPatch(
  Directory sdk, {
  required String patch,
  required String expectedDigest,
}) {
  final existing = runtimeToolingDiff(sdk.path);
  if (existing != '' && existing != patch) {
    throw StateError(
      'Runtime source has changes outside the approved tooling patch.',
    );
  }

  final patchFile = File('${sdk.parent.path}/tooling.patch');
  try {
    patchFile.writeAsStringSync(patch);
    final digestResult = Process.runSync('git', [
      'hash-object',
      '--no-filters',
      '--',
      patchFile.path,
    ], workingDirectory: sdk.path);
    if (digestResult.exitCode != 0) {
      throw StateError(
        'Cannot hash the staged runtime tooling patch: ${digestResult.stderr}',
      );
    }
    final actualDigest = digestResult.stdout.toString().trim();
    if (actualDigest != expectedDigest) {
      throw StateError(
        'Runtime tooling patch digest mismatch '
        '(expected $expectedDigest, got $actualDigest).',
      );
    }

    if (existing == '') {
      final applied = Process.runSync('git', [
        'apply',
        '--',
        patchFile.path,
      ], workingDirectory: sdk.path);
      if (applied.exitCode != 0) {
        throw StateError(
          'Cannot apply approved runtime tooling patch: ${applied.stderr}',
        );
      }
    }
    if (runtimeToolingDiff(sdk.path) != patch) {
      throw StateError('Runtime tooling patch verification failed.');
    }
  } finally {
    if (patchFile.existsSync()) patchFile.deleteSync();
  }
}
