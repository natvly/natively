import 'dart:io';

// ADR-0039: exact patch against the pinned Flutter Zero revision.
// Flutter source context is covered by Flutter's BSD-3-Clause LICENSE.
// Git blob SHA-1 identifies these bytes; verification also compares the entire diff.
const runtimeToolingPatchDigest = 'f98b486b54eb4fa6237be0c29842fd0ef5c76412';

const runtimeToolingPatch =
    r'''diff --git a/packages/flutter_tools/lib/src/ios/devices.dart b/packages/flutter_tools/lib/src/ios/devices.dart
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
      patchFile.path,
    ]);
    if (digestResult.exitCode != 0 ||
        digestResult.stdout.toString().trim() != expectedDigest) {
      throw StateError('Runtime tooling patch digest mismatch.');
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
