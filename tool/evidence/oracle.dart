import 'dart:convert';
import 'dart:io';
import 'common.dart';

Map<String, dynamic> sdkDocument(String text) {
  // A cold SDK may print bootstrap progress before its machine-readable object.
  final start = text.indexOf('{');
  require(start >= 0, 'SDK did not publish version JSON');
  return jsonDecode(text.substring(start)) as Map<String, dynamic>;
}

/// Runs the existing independent Flutter templates in an isolated project.
Future<void> main(List<String> args) => entry(() async {
  require(
    args.length == 4 &&
        ['flex', 'stack'].contains(args[0]) &&
        args[1] == '--flutter',
    'Usage: oracle.dart flex|stack --flutter FLUTTER NEW_OUTPUT_DIRECTORY',
  );
  final kind = args[0];
  final flutter = File(args[2]).absolute.path;
  final output = Directory(args[3]).absolute;
  require(
    !output.existsSync(),
    'Output must not exist; repository fixtures are never overwritten',
  );
  final version = await command([flutter, '--version', '--machine']);
  final sdk = sdkDocument(version.stdout as String);
  require(
    sdk['frameworkVersion'] == (kind == 'stack' ? '3.44.8' : '3.47.2') &&
        sdk['dartSdkVersion'].toString().split(' ').first ==
            (kind == 'stack' ? '3.12.2' : '3.13.2'),
    'Wrong oracle SDK: $sdk',
  );
  if (kind == 'stack') {
    require(
      sdk['frameworkRevision'] == '058e0af2c2b57e369d905a03ac9748b0ebf543c6' &&
          sdk['engineRevision'] == '0cd610717bde95fd88343c64f81c11ba4e5c0010',
      'Wrong Stack oracle revisions',
    );
  } else {
    require(
      sdk['frameworkRevision'] == 'd3b14c876900e553bc736ca19295fc09e3853e8e' &&
          sdk['engineRevision'] == 'a804b261645ef8c13eb3d5c44a5c2fb0340c5539',
      'Wrong Flex oracle revisions',
    );
  }
  final temporary = Directory.systemTemp.createTempSync('natively-oracle-');
  try {
    final fixtures = Directory('${temporary.path}/fixtures')..createSync();
    for (final file in Directory(
      'tool/conformance/fixtures',
    ).listSync().whereType<File>().where((f) => f.path.endsWith('.json'))) {
      final value = readJson(file.path) as Map<String, dynamic>;
      if (kind == 'stack'
          ? value['category'] == 'stack'
          : file.uri.pathSegments.last.startsWith('flex_')) {
        file.copySync('${fixtures.path}/${file.uri.pathSegments.last}');
      }
    }
    require(fixtures.listSync().isNotEmpty, 'No oracle inputs');
    final project = Directory('${temporary.path}/project')..createSync();
    File('${project.path}/pubspec.yaml').writeAsStringSync(
      'name: natively_oracle\nenvironment:\n  sdk: ">=3.0.0 <4.0.0"\ndependencies:\n  flutter:\n    sdk: flutter\ndev_dependencies:\n  flutter_test:\n    sdk: flutter\n',
    );
    Directory('${project.path}/test').createSync();
    File(
      'tool/flutter_${kind}_oracle/oracle_test.dart.template',
    ).copySync('${project.path}/test/oracle_test.dart');
    writeJson('${project.path}/sdk.json', sdk);
    for (final commandArgs in [
      ['pub', 'get'],
      ['test', 'test/oracle_test.dart'],
    ]) {
      final r = await Process.run(
        flutter,
        commandArgs,
        workingDirectory: project.path,
        environment: {'${kind.toUpperCase()}_FIXTURES_DIR': fixtures.path},
      );
      require(r.exitCode == 0, '${r.stdout}\n${r.stderr}');
    }
    final generated = fixtures.listSync().whereType<File>().toList();
    for (final f in generated) {
      final v = readJson(f.path) as Map<String, dynamic>;
      final provenance = v['oracle'] as Map<String, dynamic>;
      require(
        provenance['framework_revision'] == sdk['frameworkRevision'] &&
            provenance['engine_revision'] == sdk['engineRevision'] &&
            v.containsKey('expected_result'),
        'Invalid oracle provenance: ${f.path}',
      );
    }
    output.createSync(recursive: true);
    for (final f in generated) {
      f.copySync('${output.path}/${f.uri.pathSegments.last}');
    }
    stdout.writeln(
      'Generated ${generated.length} reviewed-candidate fixtures in ${output.path}',
    );
  } finally {
    temporary.deleteSync(recursive: true);
  }
});
