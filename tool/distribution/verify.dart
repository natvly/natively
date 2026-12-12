import 'dart:convert';
import 'dart:io';

import 'package:yaml/yaml.dart';

import '../../packages/natively_cli/bin/install.dart' as installer;

/// Exercises the real Pub client against temporary hosted package archives.
Future<void> main(List<String> args) async {
  final manifest = File.fromUri(
    Platform.script.resolve('../../packages/natively/pubspec.yaml'),
  );
  final version =
      (loadYaml(manifest.readAsStringSync()) as YamlMap)['version'] as String;
  final temp = Directory.systemTemp.createTempSync('natively-hosted-');
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final url = 'http://127.0.0.1:${server.port}';
  final dart = Platform.resolvedExecutable;
  final cache =
      Platform.environment['PUB_CACHE'] ??
      "${Platform.environment['HOME']}/.pub-cache";
  final environment = {
    'PUB_HOSTED_URL': url,
    'PUB_CACHE': '${temp.path}/cache',
  };

  Future<void> run(List<String> args) async {
    final result = await Process.run(
      dart,
      args,
      workingDirectory: temp.path,
      environment: environment,
    );
    if (result.exitCode != 0) {
      throw StateError('${result.stdout}\n${result.stderr}');
    }
  }

  try {
    await run([Platform.script.resolve('stage.dart').toFilePath(), 'packages']);
    final responses = <String, List<int>>{};
    final sources = [
      ...Directory('${temp.path}/packages').listSync().whereType<Directory>(),
      for (final external in [
        'collection-1.19.1',
        'characters-1.4.1',
        'material_color_utilities-0.13.0',
      ])
        Directory('$cache/hosted/pub.dev/$external'),
    ];
    for (final source in sources) {
      final manifest =
          loadYaml(File('${source.path}/pubspec.yaml').readAsStringSync())
              as YamlMap;
      final name = manifest['name'];
      final archive = '/archives/$name.tar.gz';
      final result = Process.runSync(
        'tar',
        ['-czf', '-', '-C', source.path, '.'],
        stdoutEncoding: null,
        environment: {'COPYFILE_DISABLE': '1'},
      );
      if (result.exitCode != 0) throw StateError(result.stderr.toString());
      responses[archive] = result.stdout as List<int>;
      final version = {
        'version': manifest['version'],
        'pubspec': manifest,
        'archive_url': '$url$archive',
      };
      responses['/api/packages/$name'] = utf8.encode(
        jsonEncode({
          'name': name,
          'latest': version,
          'versions': [version],
        }),
      );
    }
    server.listen((request) async {
      final body = responses[request.uri.path];
      if (body == null) {
        request.response.statusCode = 404;
      } else {
        request.response.add(body);
      }
      await request.response.close();
    });
    File('${temp.path}/pubspec.yaml').writeAsStringSync('''
name: hosted_consumer
environment:
  sdk: ^3.12.0
dependencies:
  natively: ^$version
''');
    File('${temp.path}/main.dart').writeAsStringSync("""
import 'package:natively/natively.dart';

void main() {
  print(const AlertDialog<bool>(title: Text('Hosted')).runtimeType);
  print(showDialog<bool>.runtimeType);
}
""");
    await run(['pub', 'get']);
    final lock =
        loadYaml(File('${temp.path}/pubspec.lock').readAsStringSync())
            as YamlMap;
    final packages = lock['packages'] as YamlMap;
    if (packages.length != 13 ||
        packages.values.cast<YamlMap>().any((p) => p['source'] != 'hosted')) {
      throw StateError(
        'Expected ten framework and three external hosted packages',
      );
    }
    final release = '${temp.path}/release';
    final pack = await Process.run('bash', [
      Platform.script.resolve('archive.sh').toFilePath(),
      release,
    ]);
    if (pack.exitCode != 0) throw StateError('${pack.stdout}\n${pack.stderr}');
    const asset = 'natively-sdk.tar.gz';
    for (final name in [asset, '$asset.sha256']) {
      responses['/$name'] = File('$release/$name').readAsBytesSync();
    }
    final installRoot = Directory('${temp.path}/installed sdk');
    final sdk = '${installRoot.path}/current';
    await installer.install(installRoot, Uri.parse('$url/'));
    final initial = Link(sdk).targetSync();
    await installer.install(installRoot, Uri.parse('$url/'));
    if (Link(sdk).targetSync() != initial) {
      throw StateError('Same SDK reinstalled');
    }
    responses['/$asset.sha256'] = utf8.encode('0' * 64);
    try {
      await installer.install(installRoot, Uri.parse('$url/'));
      throw StateError('Corrupt release activated');
    } on StateError catch (error) {
      if (!error.message.contains('checksum mismatch')) rethrow;
    }
    if (Link(sdk).targetSync() != initial) {
      throw StateError('Lost working installation');
    }
    File('$release/sdk/revision-test').writeAsStringSync('second release');
    final repack = Process.runSync('/usr/bin/tar', [
      '-czf',
      asset,
      '-C',
      'sdk',
      '.',
    ], workingDirectory: release);
    if (repack.exitCode != 0) throw StateError(repack.stderr.toString());
    final sum = Process.runSync('/usr/bin/shasum', [
      '-a',
      '256',
      asset,
    ], workingDirectory: release);
    responses['/$asset'] = File('$release/$asset').readAsBytesSync();
    responses['/$asset.sha256'] = utf8.encode(sum.stdout.toString());
    await installer.install(installRoot, Uri.parse('$url/'));
    if (Link(sdk).targetSync() == initial ||
        !File('$sdk/revision-test').existsSync() ||
        !Directory(initial).existsSync()) {
      throw StateError(
        'Upgrade failed to activate a new generation and retain the previous one',
      );
    }
    stdout.writeln(
      'Install, repeat, failed download recovery and upgrade passed.',
    );
    if (args.contains('--publish-check')) {
      for (final source in sources.take(10)) {
        final dry = await Process.run(
          dart,
          ['pub', 'publish', '--dry-run'],
          workingDirectory: source.path,
          environment: environment,
        );
        stdout.writeln(
          '${source.uri.pathSegments.reversed.skip(1).first} dry run: ${dry.exitCode}',
        );
        if (dry.exitCode != 0) {
          stderr.writeln(
            '${dry.stdout.toString().split("Validating package...").last}\n${dry.stderr}',
          );
          exitCode = 1;
        }
      }
    }
    Future<void> cli(
      String directory,
      List<String> args, {
      bool reject = false,
    }) async {
      final result = await Process.run(
        '$sdk/bin/natively',
        args,
        workingDirectory: directory,
        environment: {...environment, 'NATIVELY_DART': dart},
      );
      if ((result.exitCode == 0) == reject ||
          (reject &&
              !result.stderr.toString().contains('installed host requires'))) {
        throw StateError('$args\n${result.stdout}\n${result.stderr}');
      }
    }

    for (final app in ['first_app', 'second_app']) {
      await cli(temp.path, ['create', app]);
      final path = '${temp.path}/$app';
      if (Directory('$path/natively_sdk').existsSync()) {
        throw StateError('Unexpected snapshot');
      }
      await cli(path, ['pub', 'get']);
      final link = Link('$path/.dart_tool/natively');
      if (link.resolveSymbolicLinksSync() !=
          Directory(sdk).resolveSymbolicLinksSync()) {
        throw StateError('Wrong SDK');
      }
      final cmake = File(
        '$path/android/app/src/main/cpp/CMakeLists.txt',
      ).readAsStringSync();
      if (!cmake.contains(
        'Java_com_example_${app.replaceAll("_", "")}_MainActivity_nativeIngressBeginHost',
      )) {
        throw StateError('Wrong JNI binding');
      }
      if (app == 'first_app' && args.contains('--build')) {
        await cli(path, [
          'build',
          'ios',
          '--simulator',
          '--debug',
          '--config-only',
        ]);
        // Dart encodes the local registry port as %58 in the cache directory.
        // The managed compiler double-decodes it. Use the same package bytes
        // with the simple cache path shape of a normal pub.dev installation.
        final hosted = Directory(
          '${temp.path}/cache/hosted',
        ).listSync().whereType<Directory>().single;
        final alias = Link('${temp.path}/pub.dev')..createSync(hosted.path);
        final config = File('$path/.dart_tool/package_config.json');
        config.writeAsStringSync(
          config.readAsStringSync().replaceAll(
            hosted.uri.toString(),
            '${alias.uri}/',
          ),
        );
        await cli(path, ['build', 'apk', '--debug', '--no-pub']);
        await cli(path, [
          'build',
          'ios',
          '--simulator',
          '--debug',
          '--no-codesign',
          '--no-pub',
        ]);
      }
    }
    await server.close(force: true);
    await run(['pub', 'get', '--offline', '--enforce-lockfile']);
    await run(['main.dart']);
    stdout.writeln(
      'Hosted resolution, offline lockfile and standalone consumer passed.',
    );
    final framework = Directory('${temp.path}/cache/hosted')
        .listSync(recursive: true)
        .whereType<Directory>()
        .singleWhere((d) => d.path.endsWith('/natively-$version'));
    File(
      '${framework.path}/pubspec.yaml',
    ).writeAsStringSync('{"version":"9.9.9"}');
    await cli('${temp.path}/second_app', ['build', 'apk'], reject: true);
    stdout.writeln(
      'Two shared host projects and version mismatch rejection passed.',
    );
  } finally {
    await server.close(force: true);
    temp.deleteSync(recursive: true);
  }
}
