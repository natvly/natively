import 'dart:convert';
import 'dart:io';

const _marker = 'NATIVELY_TEXT_FIELD_ORACLE=';

Future<void> main(List<String> arguments) async {
  if (arguments.length != 1 &&
      !(arguments.length == 2 && arguments[1] == '--formatters')) {
    stderr.writeln(
      'Usage: dart run tool/flutter_text_field_oracle/generate.dart '
      '/path/to/flutter/bin/flutter [--formatters]',
    );
    exitCode = 64;
    return;
  }

  final formatters = arguments.length == 2;
  final source = formatters ? 'formatter_oracle_test.dart' : 'oracle_test.dart';
  final outputName = formatters
      ? 'text_input_formatters.json'
      : 'text_field_geometry.json';
  final flutter = File(arguments.first).absolute;
  if (!flutter.existsSync()) {
    throw StateError('Flutter executable does not exist: ${flutter.path}');
  }
  final version = await Process.run(flutter.path, const <String>[
    '--version',
    '--machine',
  ]);
  if (version.exitCode != 0) {
    throw ProcessException(
      flutter.path,
      const <String>['--version', '--machine'],
      '${version.stdout}\n${version.stderr}',
      version.exitCode,
    );
  }
  final metadata = jsonDecode(version.stdout as String) as Map<String, dynamic>;
  if (metadata['frameworkVersion'] != '3.47.2' ||
      metadata['dartSdkVersion'] != '3.13.2') {
    throw StateError(
      'Wrong oracle SDK. Required Flutter 3.47.2 / Dart 3.13.2, got '
      '${metadata['frameworkVersion']} / ${metadata['dartSdkVersion']}.',
    );
  }

  final repository = Directory.current.absolute;
  final temporary = await Directory.systemTemp.createTemp(
    'natively_text_field_oracle_',
  );
  try {
    await File('${temporary.path}/pubspec.yaml').writeAsString('''
name: natively_text_field_oracle
environment:
  sdk: 3.13.2
dependencies:
  flutter:
    sdk: flutter
dev_dependencies:
  flutter_test:
    sdk: flutter
''');
    final testDirectory = Directory('${temporary.path}/test')..createSync();
    await File(
      '${repository.path}/tool/flutter_text_field_oracle/$source',
    ).copy('${testDirectory.path}/oracle_test.dart');

    final pub = await Process.run(flutter.path, const <String>[
      'pub',
      'get',
    ], workingDirectory: temporary.path);
    if (pub.exitCode != 0) {
      throw ProcessException(
        flutter.path,
        const <String>['pub', 'get'],
        '${pub.stdout}\n${pub.stderr}',
        pub.exitCode,
      );
    }
    final test = await Process.run(flutter.path, const <String>[
      'test',
      '--reporter=expanded',
      'test/oracle_test.dart',
    ], workingDirectory: temporary.path);
    if (test.exitCode != 0) {
      throw ProcessException(
        flutter.path,
        const <String>['test', 'test/oracle_test.dart'],
        '${test.stdout}\n${test.stderr}',
        test.exitCode,
      );
    }
    final markerLine = (test.stdout as String)
        .split('\n')
        .firstWhere((line) => line.contains(_marker));
    final fixture =
        jsonDecode(
              markerLine.substring(
                markerLine.indexOf(_marker) + _marker.length,
              ),
            )
            as Map<String, dynamic>;
    fixture['oracle'] = <String, dynamic>{
      'flutter_version': metadata['frameworkVersion'],
      'dart_version': metadata['dartSdkVersion'],
      'framework_revision': metadata['frameworkRevision'],
      'engine_revision': metadata['engineRevision'],
      'fixture_schema_version': 1,
      'generation_date': DateTime.now().toUtc().toIso8601String(),
      'generator': 'tool/flutter_text_field_oracle/generate.dart',
    };

    final output = File(
      '${repository.path}/tool/flutter_text_field_oracle/fixtures/$outputName',
    );
    output.parent.createSync(recursive: true);
    await output.writeAsString(
      formatters
          ? '{\n  "oracle": ${jsonEncode(fixture['oracle'])},\n  "cases": [\n${(fixture['cases'] as List<dynamic>).map((row) => '    ${jsonEncode(row)}').join(',\n')}\n  ]\n}\n'
          : '${const JsonEncoder.withIndent('  ').convert(fixture)}\n',
    );
    stdout.writeln('Wrote ${output.path}');
  } finally {
    await temporary.delete(recursive: true);
  }
}
