import 'package:test/test.dart';

import '../bin/install.dart' as installer;

void main() {
  test('beta upgrades skip drafts, incomplete and non-beta releases', () {
    final release = <String, dynamic>{
      'tag_name': 'v0.2.0-beta.1',
      'draft': false,
      'prerelease': true,
      'assets': [
        {'name': 'natively-sdk.tar.gz'},
        {'name': 'natively-sdk.tar.gz.sha256'},
      ],
    };
    final skipped = [
      {...release, 'draft': true, 'tag_name': 'v0.2.0-beta.3'},
      {...release, 'assets': <Object>[], 'tag_name': 'v0.2.0-beta.2'},
      {...release, 'prerelease': false, 'tag_name': 'v0.1.1'},
      {...release, 'tag_name': 'v0.3.0-rc.1'},
    ];

    expect(() => installer.betaDownload(skipped), throwsStateError);
    expect(
      installer.betaDownload([...skipped, release]).toString(),
      'https://github.com/natvly/natively/releases/download/v0.2.0-beta.1/',
    );
  });
}
