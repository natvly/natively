import 'package:meta/meta.dart';

/// Pinned baseline metadata constants per `docs/COMPATIBILITY_BASELINE.md`.
abstract final class PinnedBaseline {
  /// The pinned Flutter baseline version.
  static const String flutterVersion = '3.47.2';

  /// The pinned Dart baseline version.
  static const String dartVersion = '3.13.2';

  /// Current schema version for conformance fixtures.
  static const int currentSchemaVersion = 1;
}

/// Explicit behavioural oracle used only for Phase 8 Stack fixtures.
abstract final class Phase8StackOracleBaseline {
  /// Flutter version used to regenerate Phase 8 Stack fixtures.
  static const String flutterVersion = '3.44.8';

  /// Dart version bundled with the Stack oracle Flutter SDK.
  static const String dartVersion = '3.12.2';

  /// Exact Flutter framework revision used by the Stack oracle.
  static const String frameworkRevision =
      '058e0af2c2b57e369d905a03ac9748b0ebf543c6';

  /// Exact Flutter engine revision used by the Stack oracle.
  static const String engineRevision =
      '0cd610717bde95fd88343c64f81c11ba4e5c0010';
}

/// Explicit behavioural oracle used for Phase 9 Container fixtures.
abstract final class Phase9ContainerOracleBaseline {
  /// Flutter version used to regenerate Phase 9 Container fixtures.
  static const String flutterVersion = '3.44.8';

  /// Dart version bundled with the Container oracle Flutter SDK.
  static const String dartVersion = '3.12.2';

  /// Exact Flutter framework revision used by the Container oracle.
  static const String frameworkRevision =
      '058e0af2c2b57e369d905a03ac9748b0ebf543c6';

  /// Exact Flutter engine revision used by the Container oracle.
  static const String engineRevision =
      '0cd610717bde95fd88343c64f81c11ba4e5c0010';
}

/// Metadata identifying the compatibility oracle that generated the fixture.
@immutable
class OracleMetadata {
  /// Constructs oracle metadata with explicit version tracking.
  const OracleMetadata({
    required this.flutterVersion,
    required this.dartVersion,
    required this.fixtureSchemaVersion,
    required this.generationDate,
    this.frameworkRevision,
    this.engineRevision,
    this.generator,
    this.notes,
  });

  /// Factory creating default pinned baseline oracle metadata.
  factory OracleMetadata.pinnedDefault({
    required String generationDate,
    String? notes,
  }) {
    return OracleMetadata(
      flutterVersion: PinnedBaseline.flutterVersion,
      dartVersion: PinnedBaseline.dartVersion,
      fixtureSchemaVersion: PinnedBaseline.currentSchemaVersion,
      generationDate: generationDate,
      notes: notes,
    );
  }

  /// Deserializes metadata from a JSON map.
  factory OracleMetadata.fromJson(Map<String, dynamic> json) {
    final dynamic schemaVersion = json['fixture_schema_version'];
    final dynamic flutter = json['flutter_version'];
    final dynamic dart = json['dart_version'];
    final dynamic date = json['generation_date'];

    if (schemaVersion is! int) {
      throw const FormatException('Missing or invalid fixture_schema_version');
    }
    if (flutter is! String || flutter.isEmpty) {
      throw const FormatException('Missing or invalid flutter_version');
    }
    if (dart is! String || dart.isEmpty) {
      throw const FormatException('Missing or invalid dart_version');
    }
    if (date is! String || date.isEmpty) {
      throw const FormatException('Missing or invalid generation_date');
    }

    final dynamic frameworkRevision = json['framework_revision'];
    final dynamic engineRevision = json['engine_revision'];
    final dynamic generator = json['generator'];
    if (frameworkRevision != null &&
        (frameworkRevision is! String || frameworkRevision.isEmpty)) {
      throw const FormatException('Invalid framework_revision');
    }
    if (engineRevision != null &&
        (engineRevision is! String || engineRevision.isEmpty)) {
      throw const FormatException('Invalid engine_revision');
    }
    if (generator != null && (generator is! String || generator.isEmpty)) {
      throw const FormatException('Invalid generator');
    }

    return OracleMetadata(
      flutterVersion: flutter,
      dartVersion: dart,
      fixtureSchemaVersion: schemaVersion,
      generationDate: date,
      frameworkRevision: frameworkRevision as String?,
      engineRevision: engineRevision as String?,
      generator: generator as String?,
      notes: json['notes'] as String?,
    );
  }

  /// Flutter version used as behavioural reference.
  final String flutterVersion;

  /// Dart version packaged with that Flutter version.
  final String dartVersion;

  /// Integer schema version of this fixture format.
  final int fixtureSchemaVersion;

  /// ISO-8601 date when this fixture expectation was generated.
  final String generationDate;

  /// Optional exact Flutter framework revision used by the oracle.
  final String? frameworkRevision;

  /// Optional exact Flutter engine revision used by the oracle.
  final String? engineRevision;

  /// Optional repository-relative generator identifier.
  final String? generator;

  /// Optional context or notes about the environment.
  final String? notes;

  /// Serializes to JSON map.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'flutter_version': flutterVersion,
    'dart_version': dartVersion,
    'fixture_schema_version': fixtureSchemaVersion,
    'generation_date': generationDate,
    if (frameworkRevision != null) 'framework_revision': frameworkRevision,
    if (engineRevision != null) 'engine_revision': engineRevision,
    if (generator != null) 'generator': generator,
    if (notes != null) 'notes': notes,
  };

  /// Validates whether this metadata matches the pinned compatibility baseline.
  bool get matchesPinnedBaseline =>
      flutterVersion == PinnedBaseline.flutterVersion &&
      dartVersion == PinnedBaseline.dartVersion;

  /// Validates the exact Phase 8 Stack behavioural oracle profile.
  bool get matchesPhase8StackOracleBaseline =>
      flutterVersion == Phase8StackOracleBaseline.flutterVersion &&
      dartVersion == Phase8StackOracleBaseline.dartVersion &&
      frameworkRevision == Phase8StackOracleBaseline.frameworkRevision &&
      engineRevision == Phase8StackOracleBaseline.engineRevision;

  /// Validates the exact Phase 9 Container behavioural oracle profile.
  bool get matchesPhase9ContainerOracleBaseline =>
      flutterVersion == Phase9ContainerOracleBaseline.flutterVersion &&
      dartVersion == Phase9ContainerOracleBaseline.dartVersion &&
      frameworkRevision == Phase9ContainerOracleBaseline.frameworkRevision &&
      engineRevision == Phase9ContainerOracleBaseline.engineRevision;
}

/// The observable result expected from evaluating a conformance fixture.
@immutable
class ObservableResult {
  /// Constructs an observable result expectation.
  const ObservableResult({
    this.width,
    this.height,
    this.offsetX,
    this.offsetY,
    this.isError = false,
    this.errorType,
    this.errorMessageContains,
    this.childResults = const <ObservableResult>[],
  });

  /// Deserializes from a JSON map.
  factory ObservableResult.fromJson(Map<String, dynamic> json) {
    final dynamic rawChildren = json['children'];
    final childList = <ObservableResult>[];
    if (rawChildren is List) {
      for (final dynamic child in rawChildren) {
        if (child is Map<String, dynamic>) {
          childList.add(ObservableResult.fromJson(child));
        }
      }
    }

    return ObservableResult(
      width: (json['width'] as num?)?.toDouble(),
      height: (json['height'] as num?)?.toDouble(),
      offsetX: (json['offset_x'] as num?)?.toDouble(),
      offsetY: (json['offset_y'] as num?)?.toDouble(),
      isError: json['is_error'] as bool? ?? false,
      errorType: json['error_type'] as String?,
      errorMessageContains: json['error_message_contains'] as String?,
      childResults: childList,
    );
  }

  /// Expected resolved width.
  final double? width;

  /// Expected resolved height.
  final double? height;

  /// Expected child x-offset within parent.
  final double? offsetX;

  /// Expected child y-offset within parent.
  final double? offsetY;

  /// Whether the input scenario is expected to fail or assert.
  final bool isError;

  /// Error category / classification (e.g. UnboundedFlex, InvalidConstraints).
  final String? errorType;

  /// Substring expected in error message if isError is true.
  final String? errorMessageContains;

  /// Nested child observable results.
  final List<ObservableResult> childResults;

  /// Serializes to JSON map.
  Map<String, dynamic> toJson() => <String, dynamic>{
    if (width != null) 'width': width,
    if (height != null) 'height': height,
    if (offsetX != null) 'offset_x': offsetX,
    if (offsetY != null) 'offset_y': offsetY,
    if (isError) 'is_error': true,
    if (errorType != null) 'error_type': errorType,
    if (errorMessageContains != null)
      'error_message_contains': errorMessageContains,
    if (childResults.isNotEmpty)
      'children': childResults.map((ObservableResult c) => c.toJson()).toList(),
  };
}

/// A complete behavioural conformance fixture.
@immutable
class ConformanceFixture {
  /// Constructs a complete conformance fixture.
  const ConformanceFixture({
    required this.id,
    required this.category,
    required this.description,
    required this.oracle,
    required this.input,
    required this.expectedResult,
  });

  /// Deserializes a fixture from JSON.
  factory ConformanceFixture.fromJson(Map<String, dynamic> json) {
    final dynamic id = json['id'];
    final dynamic category = json['category'];
    final dynamic desc = json['description'];
    final dynamic oracleJson = json['oracle'];
    final dynamic input = json['input'];
    final dynamic expectedJson = json['expected_result'];

    if (id is! String || id.isEmpty) {
      throw const FormatException('Missing or invalid fixture id');
    }
    if (category is! String || category.isEmpty) {
      throw const FormatException('Missing or invalid fixture category');
    }
    if (desc is! String || desc.isEmpty) {
      throw const FormatException('Missing or invalid fixture description');
    }
    if (oracleJson is! Map<String, dynamic>) {
      throw const FormatException('Missing or invalid oracle metadata');
    }
    if (input is! Map<String, dynamic>) {
      throw const FormatException('Missing or invalid input payload');
    }
    if (expectedJson is! Map<String, dynamic>) {
      throw const FormatException('Missing or invalid expected_result payload');
    }

    return ConformanceFixture(
      id: id,
      category: category,
      description: desc,
      oracle: OracleMetadata.fromJson(oracleJson),
      input: input,
      expectedResult: ObservableResult.fromJson(expectedJson),
    );
  }

  /// Unique identifier (e.g. `sized_box_001`).
  final String id;

  /// Semantic category (e.g. `layout_box`, `flex`, `padding`).
  final String category;

  /// Human-readable explanation of the invariant or scenario under test.
  final String description;

  /// Oracle metadata recording Flutter and Dart versions.
  final OracleMetadata oracle;

  /// Input parameters / tree configuration under test.
  final Map<String, dynamic> input;

  /// Observable result recorded from the oracle.
  final ObservableResult expectedResult;

  /// Whether this fixture carries the expected oracle metadata for its category.
  bool get matchesExpectedOracleBaseline {
    if (category == 'stack') {
      return oracle.matchesPhase8StackOracleBaseline;
    }
    if (category == 'container') {
      return oracle.matchesPhase9ContainerOracleBaseline;
    }
    return oracle.matchesPinnedBaseline;
  }

  /// Human-readable baseline used when reporting conformance failures.
  String get expectedOracleBaselineDescription {
    if (category == 'stack') {
      return 'Phase 8 Stack oracle: Flutter '
          '${Phase8StackOracleBaseline.flutterVersion} / Dart '
          '${Phase8StackOracleBaseline.dartVersion} '
          '(framework ${Phase8StackOracleBaseline.frameworkRevision}, '
          'engine ${Phase8StackOracleBaseline.engineRevision})';
    }
    if (category == 'container') {
      return 'Phase 9 Container oracle: Flutter '
          '${Phase9ContainerOracleBaseline.flutterVersion} / Dart '
          '${Phase9ContainerOracleBaseline.dartVersion} '
          '(framework ${Phase9ContainerOracleBaseline.frameworkRevision}, '
          'engine ${Phase9ContainerOracleBaseline.engineRevision})';
    }
    return 'repository compatibility baseline: Flutter '
        '${PinnedBaseline.flutterVersion} / Dart ${PinnedBaseline.dartVersion}';
  }

  /// Serializes fixture to JSON.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'category': category,
    'description': description,
    'oracle': oracle.toJson(),
    'input': input,
    'expected_result': expectedResult.toJson(),
  };
}
