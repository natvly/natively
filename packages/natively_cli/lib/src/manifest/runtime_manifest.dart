import 'dart:convert';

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
  });

  /// Canonical embedded manifest for Natively 0.1.0.
  static const RuntimeManifest canonical = RuntimeManifest(
    manifestSchemaVersion: '1.0.0',
    nativelyVersion: '0.1.0',
    flutterZeroRemote: 'https://github.com/knopp/flutter_zero.git',
    flutterZeroRevision: '851a7be53b09c99a7ca52a5f32e5b627592ba1de',
    flutterEngineRevision: '4d75e2f08def56953383c330651a2101544b8836',
    compatibleDartSdkVersion: '3.14.0-95.1.beta',
    flutterStorageBaseUrl: 'https://engine.flutter0.dev',
  );

  final String manifestSchemaVersion;
  final String nativelyVersion;
  final String flutterZeroRemote;
  final String flutterZeroRevision;
  final String flutterEngineRevision;
  final String compatibleDartSdkVersion;
  final String flutterStorageBaseUrl;

  /// Unique deterministic cache identifier.
  String get runtimeId => '$nativelyVersion-$flutterZeroRevision';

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
  };

  /// Asserts that all required manifest fields are present and valid.
  void validate() {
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
