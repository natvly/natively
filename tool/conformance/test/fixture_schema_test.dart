import 'dart:convert';
import 'dart:io';

import 'package:natively_conformance/conformance.dart';
import 'package:test/test.dart';

void main() {
  group('ConformanceFixture Schema', () {
    test('parses canonical schema_v1_template.json', () {
      final file =
          File('tool/conformance/fixtures/schema_v1_template.json').existsSync()
          ? File('tool/conformance/fixtures/schema_v1_template.json')
          : File('fixtures/schema_v1_template.json');
      expect(file.existsSync(), isTrue, reason: 'Template fixture must exist');

      final jsonMap =
          jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      final fixture = ConformanceFixture.fromJson(jsonMap);

      expect(fixture.id, 'schema_v1_template');
      expect(fixture.category, 'layout_kernel');
      expect(fixture.oracle.flutterVersion, '3.47.2');
      expect(fixture.oracle.dartVersion, '3.13.2');
      expect(fixture.oracle.fixtureSchemaVersion, 1);
      expect(fixture.oracle.matchesPinnedBaseline, isTrue);

      expect(fixture.expectedResult.width, 100.0);
      expect(fixture.expectedResult.height, 50.0);
      expect(fixture.expectedResult.isError, isFalse);

      // Verify round-trip serialization
      final reencoded = fixture.toJson();
      expect(reencoded['id'], fixture.id);
      expect(
        (reencoded['oracle'] as Map<String, dynamic>)['flutter_version'],
        '3.47.2',
      );
      expect(
        (reencoded['oracle'] as Map<String, dynamic>)['dart_version'],
        '3.13.2',
      );
    });

    test('rejects fixture missing required oracle metadata', () {
      final invalidMap = <String, dynamic>{
        'id': 'invalid_001',
        'category': 'test',
        'description': 'test description',
        'oracle': <String, dynamic>{
          'flutter_version': '3.47.2',
          // missing dart_version and fixture_schema_version
        },
        'input': <String, dynamic>{},
        'expected_result': <String, dynamic>{'width': 10.0},
      };

      expect(
        () => ConformanceFixture.fromJson(invalidMap),
        throwsFormatException,
      );
    });

    test(
      'detects baseline mismatch when oracle does not match pinned version',
      () {
        final metadata = OracleMetadata(
          flutterVersion: '3.40.0', // different version
          dartVersion: '3.10.0',
          fixtureSchemaVersion: 1,
          generationDate: '2026-01-01T00:00:00Z',
        );

        expect(metadata.matchesPinnedBaseline, isFalse);
      },
    );
  });
}
