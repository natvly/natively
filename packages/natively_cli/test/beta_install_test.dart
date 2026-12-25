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

    expect(
      () => installer.betaDownload(skipped, windows: false),
      throwsStateError,
    );
    expect(
      installer.betaDownload([...skipped, release], windows: false).toString(),
      'https://github.com/natvly/natively/releases/download/v0.2.0-beta.1/',
    );
  });

  test('Windows chooses the latest beta with a ZIP and its checksum', () {
    Map<String, dynamic> beta(String version, List<String> assets) => {
      'tag_name': version,
      'draft': false,
      'prerelease': true,
      'assets': [
        for (final name in assets) {'name': name},
      ],
    };
    final releases = [
      beta('v0.2.0-beta.3', [
        'natively-sdk.tar.gz',
        'natively-sdk.tar.gz.sha256',
      ]),
      beta('v0.2.0-beta.2', ['natively-sdk-windows.zip']),
      beta('v0.2.0-beta.1', [
        'natively-sdk-windows.zip',
        'natively-sdk-windows.zip.sha256',
      ]),
    ];

    expect(
      installer.betaDownload(releases, windows: true).toString(),
      'https://github.com/natvly/natively/releases/download/v0.2.0-beta.1/',
    );
    expect(
      installer.betaDownload(releases, windows: false).toString(),
      'https://github.com/natvly/natively/releases/download/v0.2.0-beta.3/',
    );
  });
}
