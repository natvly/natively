import 'dart:io';

import 'package:natively_cli/src/assets/asset_sync.dart';
import 'package:test/test.dart';

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('natively_asset_sync_test_');
  });

  tearDown(() {
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  Directory createProject(String pubspec) {
    final project = Directory('${tempDir.path}/app')..createSync();
    File('${project.path}/pubspec.yaml').writeAsStringSync(pubspec);
    Directory('${project.path}/android/app').createSync(recursive: true);
    Directory('${project.path}/ios/Runner').createSync(recursive: true);
    return project;
  }

  test('syncs file and directory entries while preserving asset keys', () {
    final project = createProject('''
name: asset_test
natively:
  assets:
    - assets/
    - branding/logo.txt
''');
    File('${project.path}/assets/images/photo.txt')
      ..createSync(recursive: true)
      ..writeAsStringSync('photo');
    File('${project.path}/assets/root.txt')
      ..createSync(recursive: true)
      ..writeAsStringSync('root');
    File('${project.path}/branding/logo.txt')
      ..createSync(recursive: true)
      ..writeAsStringSync('logo');

    final result = syncNativelyAssets(project);

    expect(result.configured, isTrue);
    expect(result.assetCount, 3);
    expect(result.platforms, ['android', 'ios']);

    for (final relative in [
      'assets/images/photo.txt',
      'assets/root.txt',
      'branding/logo.txt',
    ]) {
      final android = File(
        '${project.path}/android/app/src/main/assets/natively_assets/$relative',
      );
      final ios = File('${project.path}/ios/Runner/NativelyAssets/$relative');
      expect(android.existsSync(), isTrue, reason: relative);
      expect(ios.existsSync(), isTrue, reason: relative);
      expect(android.readAsBytesSync(), ios.readAsBytesSync());
    }
  });

  test('de-duplicates files reached through overlapping declarations', () {
    final project = createProject('''
name: asset_test
natively:
  assets:
    - assets/
    - assets/photo.txt
''');
    File('${project.path}/assets/photo.txt')
      ..createSync(recursive: true)
      ..writeAsStringSync('photo');

    final result = syncNativelyAssets(project);

    expect(result.assetCount, 1);
  });

  test('accepts an empty declared directory', () {
    final project = createProject('''
name: asset_test
natively:
  assets:
    - assets/
''');
    Directory('${project.path}/assets').createSync(recursive: true);

    final result = syncNativelyAssets(project);

    expect(result.configured, isTrue);
    expect(result.assetCount, 0);
    expect(
      Directory(
        '${project.path}/android/app/src/main/assets/natively_assets',
      ).existsSync(),
      isTrue,
    );
    expect(
      File('${project.path}/ios/Runner/NativelyAssets/.gitkeep').existsSync(),
      isTrue,
    );
  });

  test('accepts quoted paths and inline comments', () {
    final project = createProject('''
name: asset_test
natively:
  assets:
    - "assets/image one.txt" # first image
    - 'assets/image two.txt'
''');
    File('${project.path}/assets/image one.txt')
      ..createSync(recursive: true)
      ..writeAsStringSync('one');
    File('${project.path}/assets/image two.txt')
      ..createSync(recursive: true)
      ..writeAsStringSync('two');

    final result = syncNativelyAssets(project);

    expect(result.assetCount, 2);
    expect(
      File(
        '${project.path}/ios/Runner/NativelyAssets/assets/image one.txt',
      ).existsSync(),
      isTrue,
    );
    expect(
      File(
        '${project.path}/android/app/src/main/assets/natively_assets/assets/image two.txt',
      ).existsSync(),
      isTrue,
    );
  });

  test('removes stale managed assets on the next sync', () {
    final project = createProject('''
name: asset_test
natively:
  assets:
    - assets/
''');
    final oldAsset = File('${project.path}/assets/old.txt')
      ..createSync(recursive: true)
      ..writeAsStringSync('old');

    syncNativelyAssets(project);
    expect(
      File(
        '${project.path}/android/app/src/main/assets/natively_assets/assets/old.txt',
      ).existsSync(),
      isTrue,
    );

    oldAsset.deleteSync();
    File('${project.path}/assets/new.txt').writeAsStringSync('new');
    syncNativelyAssets(project);

    expect(
      File(
        '${project.path}/android/app/src/main/assets/natively_assets/assets/old.txt',
      ).existsSync(),
      isFalse,
    );
    expect(
      File(
        '${project.path}/ios/Runner/NativelyAssets/assets/old.txt',
      ).existsSync(),
      isFalse,
    );
    expect(
      File(
        '${project.path}/android/app/src/main/assets/natively_assets/assets/new.txt',
      ).existsSync(),
      isTrue,
    );
  });

  test('removing natively.assets clears stale managed assets', () {
    final project = createProject('''
name: asset_test
natively:
  assets:
    - assets/file.txt
''');
    File('${project.path}/assets/file.txt')
      ..createSync(recursive: true)
      ..writeAsStringSync('asset');
    syncNativelyAssets(project);

    File(
      '${project.path}/pubspec.yaml',
    ).writeAsStringSync('name: asset_test\n');
    final result = syncNativelyAssets(project);

    expect(result.configured, isFalse);
    expect(result.assetCount, 0);
    expect(
      File(
        '${project.path}/android/app/src/main/assets/natively_assets/assets/file.txt',
      ).existsSync(),
      isFalse,
    );
    expect(
      File(
        '${project.path}/ios/Runner/NativelyAssets/assets/file.txt',
      ).existsSync(),
      isFalse,
    );
    expect(
      File('${project.path}/ios/Runner/NativelyAssets/.gitkeep').existsSync(),
      isTrue,
    );
  });

  test('fails before build when a declared asset does not exist', () {
    final project = createProject('''
name: asset_test
natively:
  assets:
    - assets/missing.png
''');

    expect(
      () => syncNativelyAssets(project),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('assets/missing.png'),
        ),
      ),
    );
  });

  test('rejects parent traversal and absolute asset paths', () {
    for (final path in ['../outside.png', '/tmp/outside.png']) {
      final project = createProject('''
name: asset_test
natively:
  assets:
    - $path
''');

      expect(
        () => syncNativelyAssets(project),
        throwsA(isA<FormatException>()),
      );
      project.deleteSync(recursive: true);
    }
  });

  test('only reads assets directly under the top-level natively section', () {
    final project = createProject('''
name: asset_test
flutter:
  assets:
    - flutter-only/
natively:
  tooling:
    assets:
      - nested-only/
''');

    final result = syncNativelyAssets(project);

    expect(result.configured, isFalse);
    expect(result.assetCount, 0);
  });

  test('rejects inline-list syntax instead of silently misreading it', () {
    final project = createProject('''
name: asset_test
natively:
  assets: [assets/]
''');

    expect(
      () => syncNativelyAssets(project),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('block-list syntax'),
        ),
      ),
    );
  });
}
