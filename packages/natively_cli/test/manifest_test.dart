import 'dart:io';
import 'dart:isolate';

import 'package:natively_cli/natively_cli.dart';
import 'package:natively_cli/src/runtime/runtime_tooling_patch.dart';
import 'package:test/test.dart';

void main() {
  group('RuntimeManifest', () {
    test('packaged JSON and executable manifest agree', () async {
      final uri = await Isolate.resolvePackageUri(
        Uri.parse('package:natively_cli/src/manifest/runtime_manifest.json'),
      );
      final packaged = RuntimeManifest.fromJsonString(
        File.fromUri(uri!).readAsStringSync(),
      );
      expect(packaged.toJson(), RuntimeManifest.canonical.toJson());
    });

    test('schema omission and unsafe cache identity are rejected', () {
      final missing = {...RuntimeManifest.canonical.toJson()}
        ..remove('manifestSchemaVersion');
      expect(RuntimeManifest.fromJson(missing).validate, throwsStateError);
      final traversal = {
        ...RuntimeManifest.canonical.toJson(),
        'nativelyVersion': '../outside',
      };
      expect(RuntimeManifest.fromJson(traversal).validate, throwsStateError);
    });

    test('canonical manifest defines exact pinned revisions', () {
      const manifest = RuntimeManifest.canonical;
      expect(manifest.manifestSchemaVersion, '1.0.0');
      expect(manifest.nativelyVersion, '0.2.0-beta.2');
      expect(
        manifest.flutterZeroRemote,
        'https://github.com/knopp/flutter_zero.git',
      );
      expect(
        manifest.flutterZeroRevision,
        'c61ae743ad8c7cf5ebd3152dd62442708f9987c7',
      );
      expect(
        manifest.flutterEngineRevision,
        'b62b9c7c4cbc13604b7b1dba48f9cd157e814671',
      );
      expect(manifest.compatibleDartSdkVersion, '3.15.0-37.0.dev');
      expect(manifest.flutterStorageBaseUrl, 'https://engine.flutter0.dev');
      expect(
        manifest.runtimeId,
        '0.2.0-beta.2-c61ae743ad8c7cf5ebd3152dd62442708f9987c7-$runtimeToolingPatchDigest',
      );

      // Must validate without throwing.
      expect(manifest.validate, returnsNormally);
    });

    test('round-trips through JSON serialization and deserialization', () {
      const original = RuntimeManifest.canonical;
      final json = original.toJson();
      final reconstructed = RuntimeManifest.fromJson(json);

      expect(
        reconstructed.manifestSchemaVersion,
        original.manifestSchemaVersion,
      );
      expect(reconstructed.nativelyVersion, original.nativelyVersion);
      expect(reconstructed.flutterZeroRemote, original.flutterZeroRemote);
      expect(reconstructed.flutterZeroRevision, original.flutterZeroRevision);
      expect(
        reconstructed.flutterEngineRevision,
        original.flutterEngineRevision,
      );
      expect(
        reconstructed.compatibleDartSdkVersion,
        original.compatibleDartSdkVersion,
      );
      expect(
        reconstructed.flutterStorageBaseUrl,
        original.flutterStorageBaseUrl,
      );
      expect(reconstructed.runtimeId, original.runtimeId);
    });

    test('validation catches empty or invalid fields', () {
      const invalidSchema = RuntimeManifest(
        manifestSchemaVersion: '2.0.0',
        nativelyVersion: '0.1.0',
        flutterZeroRemote: 'remote',
        flutterZeroRevision: 'rev',
        flutterEngineRevision: 'eng',
        compatibleDartSdkVersion: 'dart',
        flutterStorageBaseUrl: 'storage',
      );
      expect(invalidSchema.validate, throwsA(isA<StateError>()));

      const emptyRevision = RuntimeManifest(
        manifestSchemaVersion: '1.0.0',
        nativelyVersion: '0.1.0',
        flutterZeroRemote: 'remote',
        flutterZeroRevision: '',
        flutterEngineRevision: 'eng',
        compatibleDartSdkVersion: 'dart',
        flutterStorageBaseUrl: 'storage',
      );
      expect(emptyRevision.validate, throwsA(isA<StateError>()));
    });
  });
}
