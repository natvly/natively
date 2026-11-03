import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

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

  test('bundled root and package fonts have stable independent hashes', () {
    final project = createProject("""
name: font_app
flutter:
  fonts:
    - family: AppIcons
      fonts:
        - asset: fonts/app.otf
""");
    final fontBytes = [0x4f, 0x54, 0x54, 0x4f, 0, 0, 0, 0, 0, 0, 0, 0];
    File('${project.path}/fonts/app.otf')
      ..createSync(recursive: true)
      ..writeAsBytesSync(fontBytes);
    final package = Directory('${tempDir.path}/icons')..createSync();
    File('${package.path}/pubspec.yaml').writeAsStringSync("""
name: icons
flutter:
  fonts:
    - family: PackageIcons
      fonts:
        - asset: glyphs.ttf
          weight: 700
          style: italic
""");
    File('${package.path}/glyphs.ttf').writeAsBytesSync(fontBytes);
    File('${project.path}/.dart_tool/package_config.json')
      ..createSync(recursive: true)
      ..writeAsStringSync(
        jsonEncode({
          'configVersion': 2,
          'packages': [
            {'name': 'icons', 'rootUri': package.uri.toString()},
          ],
        }),
      );

    final result = syncNativelyAssets(project);
    expect(result.assetCount, 2);
    final android = File(
      '${project.path}/android/app/src/main/assets/natively_assets/font_manifest.json',
    );
    final ios = File(
      '${project.path}/ios/Runner/NativelyAssets/font_manifest.json',
    );
    expect(android.readAsStringSync(), ios.readAsStringSync());
    final manifest = jsonDecode(android.readAsStringSync()) as Map;
    expect(manifest, {
      'version': 1,
      'fonts': [
        {
          'package': null,
          'family': 'AppIcons',
          'asset': 'fonts/app.otf',
          'weight': 400,
          'style': 'normal',
          'sha256':
              'debb925b92a234412979cc5c30a5f6e22b40a9c165d053caf170b1f1fcbcb090',
        },
        {
          'package': 'icons',
          'family': 'PackageIcons',
          'asset': 'packages/icons/glyphs.ttf',
          'weight': 700,
          'style': 'italic',
          'sha256':
              'debb925b92a234412979cc5c30a5f6e22b40a9c165d053caf170b1f1fcbcb090',
        },
      ],
    });
    final original = ios.readAsStringSync();
    syncNativelyAssets(project);
    expect(ios.readAsStringSync(), original);
  });

  test('iOS omits only Natively\'s Material font and its license', () {
    final project = createProject("""
name: font_app
flutter:
  fonts:
    - family: MaterialIcons
      fonts:
        - asset: fonts/app.otf
natively:
  assets:
    - fonts/NOTICE.md
    - fonts/MaterialIcons_LICENSE.txt
""");
    final fontBytes = [0x4f, 0x54, 0x54, 0x4f, 0, 0, 0, 0, 0, 0, 0, 0];
    File('${project.path}/fonts/app.otf')
      ..createSync(recursive: true)
      ..writeAsBytesSync(fontBytes);
    for (final name in ['NOTICE.md', 'MaterialIcons_LICENSE.txt']) {
      File('${project.path}/fonts/$name').writeAsStringSync('App font credit');
    }
    final widgets = Directory('${tempDir.path}/natively_widgets')..createSync();
    File('${widgets.path}/pubspec.yaml').writeAsStringSync("""
name: natively_widgets
flutter:
  fonts:
    - family: WidgetText
      fonts:
        - asset: assets/text.otf
natively:
  fonts:
    - family: MaterialIcons
      fonts:
        - asset: assets/MaterialIcons-Regular.otf
  assets:
    - assets/MaterialIcons_LICENSE.txt
    - assets/MaterialIcons_NOTICE.md
    - assets/NOTICE.md
    - assets/text_LICENSE.txt
""");
    for (final name in ['MaterialIcons-Regular.otf', 'text.otf']) {
      File('${widgets.path}/assets/$name')
        ..createSync(recursive: true)
        ..writeAsBytesSync(fontBytes);
    }
    for (final entry in {
      'MaterialIcons_LICENSE.txt': 'Material font license',
      'MaterialIcons_NOTICE.md': 'Material font credit only',
      'NOTICE.md':
          'Material font, generated Dart identities and WidgetText credit',
      'text_LICENSE.txt': 'WidgetText license',
    }.entries) {
      File(
        '${widgets.path}/assets/${entry.key}',
      ).writeAsStringSync(entry.value);
    }
    final other = Directory('${tempDir.path}/other')..createSync();
    File('${other.path}/pubspec.yaml').writeAsStringSync('''
name: other
flutter:
  fonts:
    - family: MaterialIcons
      fonts:
        - asset: assets/MaterialIcons-Regular.otf
natively:
  assets:
    - assets/MaterialIcons_LICENSE.txt
    - assets/NOTICE.md
''');
    for (final name in [
      'MaterialIcons-Regular.otf',
      'MaterialIcons_LICENSE.txt',
      'NOTICE.md',
    ]) {
      File('${other.path}/assets/$name')
        ..createSync(recursive: true)
        ..writeAsBytesSync(
          name.endsWith('.otf') ? fontBytes : utf8.encode('Other font credit'),
        );
    }
    File('${project.path}/.dart_tool/package_config.json')
      ..createSync(recursive: true)
      ..writeAsStringSync(
        jsonEncode({
          'configVersion': 2,
          'packages': [
            {'name': 'natively_widgets', 'rootUri': widgets.uri.toString()},
            {'name': 'other', 'rootUri': other.uri.toString()},
          ],
        }),
      );

    syncNativelyAssets(project);
    final androidRoot =
        '${project.path}/android/app/src/main/assets/natively_assets';
    final iosRoot = '${project.path}/ios/Runner/NativelyAssets';
    List<String> families(String root) => [
      for (final face
          in (jsonDecode(File('$root/font_manifest.json').readAsStringSync())
                  as Map)['fonts']
              as List)
        (face as Map)['family'] as String,
    ];
    expect(families(androidRoot), [
      'MaterialIcons',
      'MaterialIcons',
      'WidgetText',
      'MaterialIcons',
    ]);
    expect(families(iosRoot), ['MaterialIcons', 'WidgetText', 'MaterialIcons']);
    const icons = 'packages/natively_widgets/assets/MaterialIcons-Regular.otf';
    expect(File('$androidRoot/$icons').existsSync(), isTrue);
    expect(File('$iosRoot/$icons').existsSync(), isFalse);
    expect(
      File('$iosRoot/packages/natively_widgets/assets/text.otf').existsSync(),
      isTrue,
    );
    expect(File('$iosRoot/fonts/app.otf').existsSync(), isTrue);
    const license =
        'packages/natively_widgets/assets/MaterialIcons_LICENSE.txt';
    expect(File('$iosRoot/$license').existsSync(), isFalse);
    expect(
      File('$androidRoot/$license').readAsBytesSync(),
      File(
        '${widgets.path}/assets/MaterialIcons_LICENSE.txt',
      ).readAsBytesSync(),
    );

    for (final key in [
      'fonts/NOTICE.md',
      'fonts/MaterialIcons_LICENSE.txt',
      'packages/natively_widgets/assets/NOTICE.md',
      'packages/natively_widgets/assets/text_LICENSE.txt',
      'packages/other/assets/MaterialIcons-Regular.otf',
      'packages/other/assets/MaterialIcons_LICENSE.txt',
      'packages/other/assets/NOTICE.md',
    ]) {
      expect(
        File('$iosRoot/$key').readAsBytesSync(),
        File('$androidRoot/$key').readAsBytesSync(),
        reason: key,
      );
    }

    final androidManifest = File(
      '$androidRoot/font_manifest.json',
    ).readAsStringSync();
    const fontNotice =
        'packages/natively_widgets/assets/MaterialIcons_NOTICE.md';
    expect(File('$androidRoot/$fontNotice').existsSync(), isTrue);
    expect(File('$iosRoot/$fontNotice').existsSync(), isFalse);
    for (final key in [icons, license, fontNotice]) {
      File('$iosRoot/$key')
        ..createSync(recursive: true)
        ..writeAsStringSync('stale generated copy');
    }
    File('$iosRoot/font_manifest.json').writeAsStringSync(androidManifest);
    syncNativelyAssets(project);
    expect(File('$iosRoot/$icons').existsSync(), isFalse);
    expect(File('$iosRoot/$license').existsSync(), isFalse);
    expect(File('$iosRoot/$fontNotice').existsSync(), isFalse);
    expect(families(iosRoot), ['MaterialIcons', 'WidgetText', 'MaterialIcons']);
    expect(
      File(
        '$iosRoot/packages/natively_widgets/assets/NOTICE.md',
      ).readAsStringSync(),
      contains('generated Dart identities'),
    );
    expect(
      File('$androidRoot/font_manifest.json').readAsStringSync(),
      androidManifest,
    );
  });

  test(
    'real Material assets have native-only font ownership and separate notices',
    () async {
      final widgetsUri = await Isolate.resolvePackageUri(
        Uri.parse('package:natively_widgets/natively_widgets.dart'),
      );
      final widgets = Directory.fromUri(widgetsUri!.resolve('../'));
      final project = createProject('name: material_attribution\n');
      File('${project.path}/.dart_tool/package_config.json')
        ..createSync(recursive: true)
        ..writeAsStringSync(
          jsonEncode({
            'configVersion': 2,
            'packages': [
              {'name': 'natively_widgets', 'rootUri': widgets.uri.toString()},
            ],
          }),
        );

      syncNativelyAssets(project);
      final iosRoot = '${project.path}/ios/Runner/NativelyAssets';
      final androidRoot =
          '${project.path}/android/app/src/main/assets/natively_assets';
      for (final name in [
        'MaterialIcons-Regular.otf',
        'MaterialIcons_LICENSE.txt',
        'MaterialIcons_NOTICE.md',
        'NOTICE.md',
        'FLUTTER_LICENSE',
      ]) {
        final key = 'packages/natively_widgets/assets/$name';
        expect(
          File('$androidRoot/$key').readAsBytesSync(),
          File('${widgets.path}/assets/$name').readAsBytesSync(),
        );
        expect(
          File('$iosRoot/$key').existsSync(),
          name == 'NOTICE.md' || name == 'FLUTTER_LICENSE',
          reason: key,
        );
      }
      final notice = File(
        '$iosRoot/packages/natively_widgets/assets/NOTICE.md',
      ).readAsStringSync();
      expect(
        notice,
        File('${widgets.path}/assets/NOTICE.md').readAsStringSync(),
      );
      expect(notice, contains('generated Dart Material icon identities'));
      expect(notice, contains('See FLUTTER_LICENSE'));
      expect(notice, isNot(contains('font by Google')));
      expect(notice, isNot(contains('MaterialIcons_LICENSE')));
      expect(
        File('${widgets.path}/assets/FLUTTER_LICENSE').readAsBytesSync(),
        File('${widgets.path}/FLUTTER_LICENSE').readAsBytesSync(),
      );
      final pubspec = File('${widgets.path}/pubspec.yaml').readAsStringSync();
      expect(
        pubspec,
        isNot(contains('flutter:')),
        reason: 'Flutter must not produce a second font asset',
      );
      final androidFonts =
          (jsonDecode(
                    File('$androidRoot/font_manifest.json').readAsStringSync(),
                  )
                  as Map)['fonts']
              as List;
      expect(androidFonts, hasLength(1));
      expect(
        (androidFonts.single as Map)['asset'],
        'packages/natively_widgets/assets/MaterialIcons-Regular.otf',
      );
      expect(
        jsonDecode(File('$iosRoot/font_manifest.json').readAsStringSync()),
        {'version': 1, 'fonts': <Object?>[]},
      );

      // Reproduce the managed runtime's old output graph, not a clean build.
      const key = 'packages/natively_widgets/assets/MaterialIcons-Regular.otf';
      final outputs = [
        '${project.path}/build/app/intermediates/flutter/release/flutter_assets/$key',
        '${project.path}/build/ios/Release-iphoneos/App.framework/flutter_assets/$key',
      ];
      final protected = [
        '${project.path}/build/ios/archive/Runner.xcarchive/Products/Applications/Runner.app/Frameworks/App.framework/flutter_assets/$key',
        '${project.path}/build/ios/iphoneos/Runner.app/Frameworks/App.framework/flutter_assets/$key',
        '${tempDir.path}/outside/flutter_assets/$key',
      ];
      final manifest = jsonEncode([
        {
          'family': 'packages/natively_widgets/MaterialIcons',
          'fonts': [
            {'asset': key},
          ],
        },
      ]);
      for (final path in [...outputs, ...protected]) {
        File(path)
          ..createSync(recursive: true)
          ..writeAsStringSync('old font');
        File(
          '${path.substring(0, path.length - key.length)}FontManifest.json',
        ).writeAsStringSync(manifest);
      }
      final stamp = File(
        '${project.path}/.dart_tool/flutter_build/old/aot_android_asset_bundle.stamp',
      )..createSync(recursive: true);
      stamp.writeAsStringSync(
        jsonEncode({
          'outputs': [...outputs, ...protected],
        }),
      );
      syncNativelyAssets(project);
      for (final path in outputs) {
        expect(File(path).existsSync(), isFalse, reason: path);
      }
      for (final path in protected) {
        expect(File(path).readAsStringSync(), 'old font', reason: path);
      }
      expect(
        stamp.existsSync(),
        isTrue,
        reason: 'Flutter needs the old graph to clean obsolete outputs',
      );
      // Once regenerated, an application-requested font with the same asset
      // path is not mistaken for the old dependency declaration.
      final applicationFont = File(outputs.first)
        ..writeAsStringSync('app font');
      File(
        '${outputs.first.substring(0, outputs.first.length - key.length)}FontManifest.json',
      ).writeAsStringSync(
        jsonEncode([
          {
            'family': 'ApplicationMaterial',
            'fonts': [
              {'asset': key},
            ],
          },
        ]),
      );
      syncNativelyAssets(project);
      expect(applicationFont.readAsStringSync(), 'app font');
    },
  );

  test('keeps the Material license when no corresponding font is excluded', () {
    final project = createProject('name: attribution_only\n');
    final widgets = Directory('${tempDir.path}/natively_widgets')..createSync();
    File('${widgets.path}/pubspec.yaml').writeAsStringSync('''
name: natively_widgets
natively:
  assets:
    - assets/MaterialIcons_LICENSE.txt
    - assets/NOTICE.md
''');
    for (final name in ['MaterialIcons_LICENSE.txt', 'NOTICE.md']) {
      File('${widgets.path}/assets/$name')
        ..createSync(recursive: true)
        ..writeAsStringSync('Retain attribution');
    }
    File('${project.path}/.dart_tool/package_config.json')
      ..createSync(recursive: true)
      ..writeAsStringSync(
        jsonEncode({
          'configVersion': 2,
          'packages': [
            {'name': 'natively_widgets', 'rootUri': widgets.uri.toString()},
          ],
        }),
      );

    syncNativelyAssets(project);
    for (final root in [
      'ios/Runner/NativelyAssets',
      'android/app/src/main/assets/natively_assets',
    ]) {
      for (final name in ['MaterialIcons_LICENSE.txt', 'NOTICE.md']) {
        expect(
          File(
            '${project.path}/$root/packages/natively_widgets/assets/$name',
          ).readAsStringSync(),
          'Retain attribution',
        );
      }
    }
  });

  test('duplicate font selectors fail before replacing managed evidence', () {
    final project = createProject("""
name: duplicate_fonts
flutter:
  fonts:
    - family: Icons
      fonts:
        - asset: fonts/a.otf
        - asset: fonts/b.otf
""");
    for (final name in ['a', 'b']) {
      File('${project.path}/fonts/$name.otf')
        ..createSync(recursive: true)
        ..writeAsBytesSync([0x4f, 0x54, 0x54, 0x4f, 0, 0, 0, 0, 0, 0, 0, 0]);
    }
    final sentinel = File('${project.path}/ios/Runner/NativelyAssets/sentinel')
      ..createSync(recursive: true)
      ..writeAsStringSync('preserved');
    expect(() => syncNativelyAssets(project), throwsFormatException);
    expect(sentinel.readAsStringSync(), 'preserved');
  });

  test('native-only fonts share validation with conventional fonts', () {
    final project = createProject('''
name: native_fonts
natively:
  fonts:
    - family: NativeText
      fonts:
        - asset: fonts/text.otf
          weight: 700
          style: italic
flutter:
  fonts:
    - family: FlutterText
      fonts:
        - asset: fonts/text.otf
''');
    File('${project.path}/fonts/text.otf')
      ..createSync(recursive: true)
      ..writeAsBytesSync([0x4f, 0x54, 0x54, 0x4f, 0, 0, 0, 0, 0, 0, 0, 0]);
    final original = File('${project.path}/pubspec.yaml').readAsStringSync();
    syncNativelyAssets(project);
    for (final root in [
      'ios/Runner/NativelyAssets',
      'android/app/src/main/assets/natively_assets',
    ]) {
      final manifest =
          jsonDecode(
                File(
                  '${project.path}/$root/font_manifest.json',
                ).readAsStringSync(),
              )
              as Map;
      final faces = (manifest['fonts'] as List).cast<Map<String, Object?>>();
      expect(faces.map((face) => face['family']), [
        'FlutterText',
        'NativeText',
      ]);
      expect(faces.last['weight'], 700);
      expect(faces.last['style'], 'italic');
      expect(File('${project.path}/$root/fonts/text.otf').existsSync(), isTrue);
    }
    expect(File('${project.path}/pubspec.yaml').readAsStringSync(), original);

    File(
      '${project.path}/pubspec.yaml',
    ).writeAsStringSync(original.replaceAll('FlutterText', 'NativeText'));
    // Distinct weights are allowed; identical selectors across both sections
    // must fail before managed bundles are replaced.
    syncNativelyAssets(project);
    File('${project.path}/pubspec.yaml').writeAsStringSync(
      original
          .replaceAll('FlutterText', 'NativeText')
          .replaceAll('weight: 700', 'weight: 400')
          .replaceAll('style: italic', 'style: normal'),
    );
    expect(() => syncNativelyAssets(project), throwsFormatException);
    File(
      '${project.path}/pubspec.yaml',
    ).writeAsStringSync('name: invalid\nnatively:\n  fonts: []\n');
    expect(() => syncNativelyAssets(project), throwsFormatException);
  });

  test('fonts reject traversal and symbolic source files', () {
    final project = createProject("""
name: invalid_font
flutter:
  fonts:
    - family: Icons
      fonts:
        - asset: ../outside.otf
""");
    expect(() => syncNativelyAssets(project), throwsFormatException);
    File('${project.path}/pubspec.yaml').writeAsStringSync("""
name: invalid_font
flutter:
  fonts:
    - family: Icons
      fonts:
        - asset: fonts/linked.otf
""");
    final outside = File('${tempDir.path}/outside.otf')
      ..writeAsBytesSync([0x4f, 0x54, 0x54, 0x4f, 0, 0, 0, 0, 0, 0, 0, 0]);
    Link('${project.path}/fonts/linked.otf')
      ..parent.createSync(recursive: true)
      ..createSync(outside.path);
    expect(() => syncNativelyAssets(project), throwsStateError);
  });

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
