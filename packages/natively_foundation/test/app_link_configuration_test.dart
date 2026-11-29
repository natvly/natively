import 'package:natively_foundation/natively_foundation.dart';
import 'package:test/test.dart';

void main() {
  test('maps an admitted HTTPS prefix to one application location', () {
    final links = AppLinkConfiguration.parse('''
      {"version":1,"https":[{"origin":"https://Example.COM","pathPrefix":"/app"}]}
    ''');

    expect(links.https.single.host, 'example.com');
    expect(links.map('https://example.com/app').toString(), '/');

    final location = links.map(
      'https://EXAMPLE.com/app/store/42?tag=first&other=x&tag=second',
    );
    expect(location.path, '/store/42');
    expect(location.queryParametersAll['tag'], ['first', 'second']);
    expect(location.queryParametersAll['other'], ['x']);
  });

  test('root prefix admits the origin root and descendants', () {
    final links = AppLinkConfiguration.parse('''
      {"version":1,"https":[{"origin":"https://example.com"}]}
    ''');

    expect(links.map('https://example.com').toString(), '/');
    expect(links.map('https://example.com/store').toString(), '/store');
  });

  test('mapping preserves encoded path, query values and fragment', () {
    final links = AppLinkConfiguration.parse('''
      {"version":1,"https":[{"origin":"https://example.com","pathPrefix":"/app"}]}
    ''');

    final location = links.map(
      'https://example.com/app/store/caf%C3%A9?tag=a%20b&tag=c%2Bd#chap%2Fitre',
    );

    expect(
      location.toString(),
      '/store/caf%C3%A9?tag=a%20b&tag=c%2Bd#chap%2Fitre',
    );
    expect(location.fragment, 'chap%2Fitre');
    expect(location.pathSegments, ['store', 'café']);
    expect(location.queryParametersAll['tag'], ['a b', 'c+d']);
  });

  test('configuration rejects overlapping or invalid associations', () {
    for (final source in [
      '{"version":2,"https":[{"origin":"https://example.com"}]}',
      '{"version":1,"https":[]}',
      '{"version":1,"https":[{"origin":"http://example.com"}]}',
      '{"version":1,"https":[{"origin":"https://example.com:443"}]}',
      '{"version":1,"https":[{"origin":"https://example.com","pathPrefix":"/a//b"}]}',
      '{"version":1,"https":[{"origin":"https://example.com","pathPrefix":"/a%2fb"}]}',
      '{"version":1,"https":[{"origin":"https://example.com","pathPrefix":"/a b"}]}',
      '{"version":1,"https":[{"origin":"https://example.com","pathPrefix":"/a"},{"origin":"https://example.com","pathPrefix":"/a/b"}]}',
    ]) {
      expect(() => AppLinkConfiguration.parse(source), throwsFormatException);
    }
  });

  test('mapping rejects malformed, unmatched and ambiguous external URIs', () {
    final links = AppLinkConfiguration.parse('''
      {"version":1,"https":[{"origin":"https://example.com","pathPrefix":"/app"}]}
    ''');

    for (final uri in [
      'http://example.com/app',
      'https://other.com/app',
      'https://example.com/application',
      'https://example.com/app#%ZZ',
      'https://example.com:443/app',
      'https://user@example.com/app',
      'https://example.com/app/%GG',
      'https://example.com/app/%2Fsecret',
      'https://example.com/app/../secret',
      'https://example.com//app',
    ]) {
      expect(() => links.map(uri), throwsFormatException, reason: uri);
    }
  });
}
