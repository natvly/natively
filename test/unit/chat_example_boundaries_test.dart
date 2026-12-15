import 'dart:io';

import 'package:test/test.dart';

void main() {
  final root = Directory('test/fixtures/chat');

  test('Chat flat menu stays within the public native menu owner', () {
    final source = File(
      'test/fixtures/chat/features/chat/presentation/widgets/chat_options.dart',
    ).readAsStringSync();

    expect(source, contains('return MenuAnchor('));
    expect(source, isNot(contains('FallbackActions')));
    for (final internal in [
      'NativeControlRootElement',
      'measurementContext',
      'appBarMenuVersion',
      'osMajorVersion',
      'Platform.isIOS',
      'as Element',
      'package:natively_widgets/',
    ]) {
      expect(source, isNot(contains(internal)));
    }
  });

  test('domain, data and controller imports point inward', () {
    for (final file in root.listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      final text = file.readAsStringSync();
      final imports = RegExp(
        r'''(?:import|export)\s+['"]([^'"]+)['"]''',
      ).allMatches(text).map((match) => match[1]!);

      for (final uri in imports) {
        expect(uri, isNot(contains('counter')), reason: file.path);
        if (file.path.contains('/domain/')) {
          expect(uri, isNot(startsWith('package:')), reason: file.path);
          expect(uri, isNot(startsWith('dart:')), reason: file.path);
          expect(uri, isNot(contains('../')), reason: file.path);
        } else if (file.path.contains('/data/')) {
          // Data adapters may use the app's HTTP transport. App imports still
          // point inward to the domain or to another file in the same layer.
          expect(
            uri.startsWith('../domain/') ||
                !uri.contains('/') ||
                uri == 'package:nitro_http/nitro_http.dart',
            isTrue,
            reason: '${file.path} imports $uri',
          );
        } else if (file.path.endsWith('/chat_controller.dart')) {
          expect(
            uri.startsWith('../domain/') || uri == 'message_rows.dart',
            isTrue,
            reason: file.path,
          );
        }
      }
    }
  });

  test('Counter contains no task-owned chat wiring', () {
    expect(
      File('templates/app/lib/chat_example.dart.tmpl').existsSync(),
      isFalse,
    );
    expect(Directory('templates/app/lib/chat').existsSync(), isFalse);
    for (final file in Directory(
      'templates/app/lib',
    ).listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart.tmpl')) continue;
      expect(
        file.readAsStringSync(),
        isNot(contains("'chat/")),
        reason: file.path,
      );
    }
  });
}
