import 'dart:io';
import 'dart:isolate';

import 'package:natively_cli/natively_cli.dart';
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
      expect(manifest.nativelyVersion, '0.1.0');
      expect(
        manifest.flutterZeroRemote,
        'https://github.com/knopp/flutter_zero.git',
      );
      expect(
        manifest.flutterZeroRevision,
        '851a7be53b09c99a7ca52a5f32e5b627592ba1de',
      );
      expect(
        manifest.flutterEngineRevision,
        '4d75e2f08def56953383c330651a2101544b8836',
      );
      expect(manifest.compatibleDartSdkVersion, '3.14.0-95.1.beta');
      expect(manifest.flutterStorageBaseUrl, 'https://engine.flutter0.dev');
      expect(
        manifest.runtimeId,
        '0.1.0-851a7be53b09c99a7ca52a5f32e5b627592ba1de',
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
