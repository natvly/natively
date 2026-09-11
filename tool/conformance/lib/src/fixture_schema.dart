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

/// Metadata identifying the compatibility oracle that generated the fixture.
@immutable
class OracleMetadata {
  /// Constructs oracle metadata with explicit version tracking.
  const OracleMetadata({
    required this.flutterVersion,
    required this.dartVersion,
    required this.fixtureSchemaVersion,
    required this.generationDate,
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

    return OracleMetadata(
      flutterVersion: flutter,
      dartVersion: dart,
      fixtureSchemaVersion: schemaVersion,
      generationDate: date,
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

  /// Optional context or notes about the environment.
  final String? notes;

  /// Serializes to JSON map.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'flutter_version': flutterVersion,
    'dart_version': dartVersion,
    'fixture_schema_version': fixtureSchemaVersion,
    'generation_date': generationDate,
    if (notes != null) 'notes': notes,
  };

  /// Validates whether this metadata matches the pinned compatibility baseline.
  bool get matchesPinnedBaseline =>
      flutterVersion == PinnedBaseline.flutterVersion &&
      dartVersion == PinnedBaseline.dartVersion;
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
