import 'dart:convert';

import '../runtime/runtime_tooling_patch.dart';

/// Authoritative runtime manifest declaring exact toolchain and engine revisions.
class RuntimeManifest {
  const RuntimeManifest({
    required this.manifestSchemaVersion,
    required this.nativelyVersion,
    required this.flutterZeroRemote,
    required this.flutterZeroRevision,
    required this.flutterEngineRevision,
    required this.compatibleDartSdkVersion,
    required this.flutterStorageBaseUrl,
    this.toolingPatchDigest,
  });

  /// Canonical embedded manifest for Natively 0.2.0-beta.2.
  static const RuntimeManifest canonical = RuntimeManifest(
    manifestSchemaVersion: '1.0.0',
    nativelyVersion: '0.2.0-beta.2',
    flutterZeroRemote: 'https://github.com/knopp/flutter_zero.git',
    flutterZeroRevision: 'c61ae743ad8c7cf5ebd3152dd62442708f9987c7',
    flutterEngineRevision: 'b62b9c7c4cbc13604b7b1dba48f9cd157e814671',
    compatibleDartSdkVersion: '3.15.0-37.0.dev',
    flutterStorageBaseUrl: 'https://engine.flutter0.dev',
    toolingPatchDigest: runtimeToolingPatchDigest,
  );

  final String manifestSchemaVersion;
  final String nativelyVersion;
  final String flutterZeroRemote;
  final String flutterZeroRevision;
  final String flutterEngineRevision;
  final String compatibleDartSdkVersion;
  final String flutterStorageBaseUrl;
  final String? toolingPatchDigest;

  /// Unique deterministic cache identifier.
  String get runtimeId =>
      '$nativelyVersion-$flutterZeroRevision'
      '${toolingPatchDigest == null ? '' : '-$toolingPatchDigest'}';

  factory RuntimeManifest.fromJson(Map<String, dynamic> json) {
    return RuntimeManifest(
      manifestSchemaVersion: json['manifestSchemaVersion'] as String? ?? '',
      nativelyVersion: json['nativelyVersion'] as String? ?? '',
      flutterZeroRemote: json['flutterZeroRemote'] as String? ?? '',
      flutterZeroRevision: json['flutterZeroRevision'] as String? ?? '',
      flutterEngineRevision: json['flutterEngineRevision'] as String? ?? '',
      compatibleDartSdkVersion:
          json['compatibleDartSdkVersion'] as String? ?? '',
      flutterStorageBaseUrl: json['flutterStorageBaseUrl'] as String? ?? '',
      toolingPatchDigest: json['toolingPatchDigest'] as String?,
    );
  }

  factory RuntimeManifest.fromJsonString(String jsonString) {
    final dynamic decoded = jsonDecode(jsonString);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Runtime manifest must be a JSON object');
    }
    return RuntimeManifest.fromJson(decoded);
  }

  Map<String, dynamic> toJson() => {
    'manifestSchemaVersion': manifestSchemaVersion,
    'nativelyVersion': nativelyVersion,
    'flutterZeroRemote': flutterZeroRemote,
    'flutterZeroRevision': flutterZeroRevision,
    'flutterEngineRevision': flutterEngineRevision,
    'compatibleDartSdkVersion': compatibleDartSdkVersion,
    'flutterStorageBaseUrl': flutterStorageBaseUrl,
    if (toolingPatchDigest != null) 'toolingPatchDigest': toolingPatchDigest,
  };

  /// Asserts that all required manifest fields are present and valid.
  void validate() {
    if (toolingPatchDigest != null &&
        toolingPatchDigest != runtimeToolingPatchDigest) {
      throw StateError(
        'Unknown runtime tooling patch digest: $toolingPatchDigest',
      );
    }
    if (manifestSchemaVersion != '1.0.0') {
      throw StateError(
        'Unsupported runtime manifest schema version: $manifestSchemaVersion',
      );
    }
    if (!RegExp(
      r'^\d+\.\d+\.\d+(?:-[a-zA-Z0-9.-]+)?$',
    ).hasMatch(nativelyVersion)) {
      throw StateError('Runtime manifest nativelyVersion must not be empty');
    }
    if (flutterZeroRemote.isEmpty) {
      throw StateError('Runtime manifest flutterZeroRemote must not be empty');
    }
    if (!RegExp(r'^[0-9a-f]{40}$').hasMatch(flutterZeroRevision)) {
      throw StateError(
        'Runtime manifest flutterZeroRevision must not be empty',
      );
    }
    if (!RegExp(r'^[0-9a-f]{40}$').hasMatch(flutterEngineRevision)) {
      throw StateError(
        'Runtime manifest flutterEngineRevision must not be empty',
      );
    }
    if (flutterStorageBaseUrl.isEmpty ||
        Uri.tryParse(flutterStorageBaseUrl)?.scheme != 'https') {
      throw StateError(
        'Runtime artifact origin must be an explicit HTTPS URL.',
      );
    }
    if (compatibleDartSdkVersion.isEmpty) {
      throw StateError(
        'Runtime manifest compatibleDartSdkVersion must not be empty',
      );
    }
  }
}
