import 'dart:convert';

/// Validated application-owned HTTPS associations used by tooling and bootstrap.
///
/// This value does not resolve routes or own a delivery. The native host keeps
/// the original external URI until the application bootstrap maps it.
final class AppLinkConfiguration {
  AppLinkConfiguration._(this.https);

  /// HTTPS origins and path prefixes accepted by [map].
  final List<AppLinkOrigin> https;

  /// Parses a version 1 natively_links.json document and rejects overlapping prefixes.
  static AppLinkConfiguration parse(String source) {
    final Object? decoded = jsonDecode(source);
    if (decoded is! Map<String, Object?> ||
        decoded.length != 2 ||
        decoded['version'] != 1 ||
        decoded['https'] is! List<Object?>) {
      throw const FormatException('Invalid natively_links.json structure.');
    }

    final values = decoded['https']! as List<Object?>;
    if (values.isEmpty) {
      throw const FormatException('At least one HTTPS origin is required.');
    }

    final entries = <AppLinkOrigin>[];
    for (final value in values) {
      if (value is! Map<String, Object?> ||
          !value.containsKey('origin') ||
          value.keys.any((key) => key != 'origin' && key != 'pathPrefix')) {
        throw const FormatException('Invalid HTTPS origin entry.');
      }

      final rawOrigin = value['origin'];
      final rawPrefix = value['pathPrefix'] ?? '/';
      if (rawOrigin is! String || rawPrefix is! String) {
        throw const FormatException('Origin and pathPrefix must be strings.');
      }

      final origin = _parseOrigin(rawOrigin);
      final prefix = _parsePrefix(rawPrefix);
      if (entries.any(
        (entry) =>
            entry.host == origin.host &&
            (_matchesPrefix(entry.pathPrefix, prefix) ||
                _matchesPrefix(prefix, entry.pathPrefix)),
      )) {
        throw FormatException(
          'Overlapping HTTPS path prefixes for ${origin.host}.',
        );
      }
      entries.add(AppLinkOrigin._(origin.host, prefix));
    }

    return AppLinkConfiguration._(List.unmodifiable(entries));
  }

  /// Maps an external URI to an application path with its query and fragment.
  Uri map(String externalUri) {
    if (externalUri.isEmpty ||
        RegExp(r'%(?![0-9A-Fa-f]{2})').hasMatch(externalUri)) {
      throw const FormatException('Malformed external URI escape.');
    }

    final match = RegExp(
      r'^https://([^/?#]+)(/[^?#]*)?(\?[^#]*)?(#.*)?$',
      caseSensitive: false,
    ).firstMatch(externalUri);
    if (match == null) {
      throw const FormatException(
        'Only hierarchical HTTPS links are admitted.',
      );
    }

    final authority = match.group(1)!;
    final uri = Uri.parse(externalUri);
    if (authority.contains('@') ||
        authority.contains(':') ||
        uri.userInfo.isNotEmpty ||
        uri.hasPort ||
        !_isDnsHost(uri.host)) {
      throw const FormatException('Unsupported external URI authority.');
    }

    final rawPath = match.group(2) ?? '/';
    if (rawPath.startsWith('//') ||
        RegExp(r'%(?:2f|5c|00)', caseSensitive: false).hasMatch(rawPath) ||
        rawPath.contains('\\') ||
        rawPath
            .split('/')
            .any((segment) => segment == '.' || segment == '..')) {
      throw const FormatException('Unsupported external URI path.');
    }

    for (final entry in https) {
      if (entry.host != uri.host.toLowerCase() ||
          !_matchesPrefix(entry.pathPrefix, rawPath)) {
        continue;
      }

      final path = entry.pathPrefix == '/'
          ? rawPath
          : rawPath.substring(entry.pathPrefix.length);
      final location = Uri.parse(
        '${path.isEmpty ? '/' : path}${match.group(3) ?? ''}${match.group(4) ?? ''}',
      );
      if (location.hasScheme ||
          location.hasAuthority ||
          !location.path.startsWith('/')) {
        throw const FormatException('Invalid mapped application location.');
      }
      return location;
    }

    throw const FormatException(
      'External HTTPS origin or prefix is not admitted.',
    );
  }
}

/// An exact HTTPS host and literal, segment-boundary path prefix.
final class AppLinkOrigin {
  const AppLinkOrigin._(this.host, this.pathPrefix);

  /// DNS host without the HTTPS scheme or a port.
  final String host;

  /// Path prefix required for a link to match this origin.
  final String pathPrefix;
}

Uri _parseOrigin(String raw) {
  if (!RegExp(r'^https://[^/?#]+$', caseSensitive: false).hasMatch(raw)) {
    throw const FormatException('Origin must be an HTTPS scheme and DNS host.');
  }
  final origin = Uri.parse(raw);
  if (raw.substring('https://'.length).contains(':') ||
      origin.userInfo.isNotEmpty ||
      origin.hasPort ||
      !_isDnsHost(origin.host)) {
    throw const FormatException('Origin must use a DNS host without a port.');
  }
  return origin;
}

String _parsePrefix(String raw) {
  if (raw == '/') return raw;

  if (raw.isEmpty ||
      !raw.startsWith('/') ||
      raw.startsWith('//') ||
      raw.contains('%') ||
      raw.contains('?') ||
      raw.contains('#') ||
      raw.contains('\\') ||
      (raw.length > 1 && raw.endsWith('/'))) {
    throw const FormatException('pathPrefix must be a literal absolute path.');
  }
  if (raw
      .split('/')
      .skip(1)
      .any(
        (segment) =>
            segment.isEmpty ||
            segment == '.' ||
            segment == '..' ||
            !RegExp(r'^[A-Za-z0-9._~-]+$').hasMatch(segment),
      )) {
    throw const FormatException('pathPrefix has invalid segments.');
  }
  return raw;
}

bool _matchesPrefix(String prefix, String path) =>
    prefix == '/' || path == prefix || path.startsWith('$prefix/');

bool _isDnsHost(String host) =>
    host.isNotEmpty &&
    host.length <= 253 &&
    host
        .split('.')
        .every(
          (label) =>
              label.isNotEmpty &&
              label.length <= 63 &&
              RegExp(
                r'^[a-zA-Z0-9](?:[a-zA-Z0-9-]*[a-zA-Z0-9])?$',
              ).hasMatch(label),
        );
