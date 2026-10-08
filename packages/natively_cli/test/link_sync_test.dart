import 'dart:convert';
import 'dart:io';

import 'package:natively_cli/src/links/link_sync.dart';
import 'package:test/test.dart';

void main() {
  late Directory project;

  setUp(() {
    project = Directory.systemTemp.createTempSync('natively_links_');
    File('${project.path}/android/app/src/main/AndroidManifest.xml')
      ..createSync(recursive: true)
      ..writeAsStringSync('''<manifest><application><activity
  android:launchMode="singleTop">
  <intent-filter><action android:name="android.intent.action.MAIN"/></intent-filter>
</activity></application></manifest>''');
    File('${project.path}/ios/Runner.xcodeproj/project.pbxproj')
      ..createSync(recursive: true)
      ..writeAsStringSync('''
INFOPLIST_FILE = Runner/Info.plist;
INFOPLIST_FILE = Runner/Info.plist;
INFOPLIST_FILE = Runner/Info.plist;
''');
    Directory('${project.path}/ios/Runner').createSync(recursive: true);
  });

  tearDown(() => project.deleteSync(recursive: true));

  test('generates association files from one app-owned mapping', () {
    final source = '''{"version":1,"https":[
      {"origin":"https://example.com","pathPrefix":"/app"},
      {"origin":"https://other.com"}
    ]}''';
    File('${project.path}/natively_links.json').writeAsStringSync(source);

    final define = syncNativelyLinks(project);
    expect(define, startsWith('--dart-define=NATIVELY_LINKS_BASE64='));
    final encoded = define!.substring(
      '--dart-define=NATIVELY_LINKS_BASE64='.length,
    );
    expect(utf8.decode(base64Url.decode(encoded)), source);

    final manifest = File(
      '${project.path}/android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    expect(manifest, contains('android:autoVerify="true"'));
    expect(manifest, contains('android:host="example.com"'));
    expect(manifest, contains('android:pathPrefix="/app"'));
    expect(manifest, contains('android:host="other.com"'));
    expect(
      manifest,
      contains('<!-- NATIVELY_LINKS_START -->\n            <intent-filter'),
    );

    final entitlements = File(
      '${project.path}/ios/Runner/NativelyLinks.entitlements',
    ).readAsStringSync();
    expect(entitlements, contains('applinks:example.com'));
    expect(entitlements, contains('applinks:other.com'));

    final xcodeProject = File(
      '${project.path}/ios/Runner.xcodeproj/project.pbxproj',
    ).readAsStringSync();
    expect('CODE_SIGN_ENTITLEMENTS'.allMatches(xcodeProject).length, 3);

    syncNativelyLinks(project);
    expect(
      File(
        '${project.path}/android/app/src/main/AndroidManifest.xml',
      ).readAsStringSync(),
      manifest,
    );
    expect(
      'NATIVELY_LINKS_START'
          .allMatches(
            File(
              '${project.path}/android/app/src/main/AndroidManifest.xml',
            ).readAsStringSync(),
          )
          .length,
      1,
    );
  });

  test('invalid config does not mutate native projects', () {
    File('${project.path}/natively_links.json').writeAsStringSync('''
      {"version":1,"https":[{"origin":"http://example.com"}]}
    ''');
    final manifest = File(
      '${project.path}/android/app/src/main/AndroidManifest.xml',
    );
    final before = manifest.readAsStringSync();

    expect(() => syncNativelyLinks(project), throwsFormatException);
    expect(manifest.readAsStringSync(), before);
  });

  test('iOS entitlement conflict leaves Android association untouched', () {
    File('${project.path}/natively_links.json').writeAsStringSync('''
      {"version":1,"https":[{"origin":"https://example.com"}]}
    ''');
    final manifest = File(
      '${project.path}/android/app/src/main/AndroidManifest.xml',
    );
    final before = manifest.readAsStringSync();
    File(
      '${project.path}/ios/Runner.xcodeproj/project.pbxproj',
    ).writeAsStringSync('''
CODE_SIGN_ENTITLEMENTS = Runner/Other.entitlements;
INFOPLIST_FILE = Runner/Info.plist;
INFOPLIST_FILE = Runner/Info.plist;
INFOPLIST_FILE = Runner/Info.plist;
''');

    expect(() => syncNativelyLinks(project), throwsStateError);
    expect(manifest.readAsStringSync(), before);
    expect(
      File(
        '${project.path}/ios/Runner/NativelyLinks.entitlements',
      ).existsSync(),
      isFalse,
    );
  });

  test(
    'removing config disables managed associations without deleting files',
    () {
      final config = File('${project.path}/natively_links.json')
        ..writeAsStringSync('''
        {"version":1,"https":[{"origin":"https://example.com"}]}
      ''');
      syncNativelyLinks(project);

      config.deleteSync();
      expect(syncNativelyLinks(project), isNull);
      expect(
        File(
          '${project.path}/android/app/src/main/AndroidManifest.xml',
        ).readAsStringSync(),
        isNot(contains('android:autoVerify')),
      );
      expect(
        File(
          '${project.path}/ios/Runner.xcodeproj/project.pbxproj',
        ).readAsStringSync(),
        isNot(contains('CODE_SIGN_ENTITLEMENTS')),
      );
      expect(
        File(
          '${project.path}/ios/Runner/NativelyLinks.entitlements',
        ).existsSync(),
        isTrue,
      );
    },
  );
}
