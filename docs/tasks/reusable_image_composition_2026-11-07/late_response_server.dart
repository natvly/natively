import 'dart:convert';
import 'dart:io';

/// Outlives an application restart. Control releases the old cohort after the new UI is ready.
Future<void> main() async {
  final fixture = Directory(
    '${File(Platform.script.toFilePath()).parent.path}/../../../examples/image_composition/assets',
  );
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 19846);
  final held = <HttpRequest>[];
  var release = false;
  var sequence = 0;
  stdout.writeln('Listening on ${server.port}');
  server.listen((request) async {
    if (request.uri.path == '/__release') {
      release = true;
      request.response.write('Releasing ${held.length} old requests');
      await request.response.close();
      for (final old in held) {
        try {
          old.response.add(
            File('${fixture.path}/square.png').readAsBytesSync(),
          );
          await old.response.close().timeout(const Duration(seconds: 1));
          stdout.writeln('Released old square response');
        } catch (error) {
          stdout.writeln(
            'Old connection already cancelled: ${error.runtimeType}',
          );
        }
      }
      held.clear();
      return;
    }
    if (request.uri.path == '/__new') {
      release = true;
      request.response.write('Subsequent requests receive wide images');
      await request.response.close();
      return;
    }
    if (request.uri.path == '/__status') {
      request.response.write(
        jsonEncode({
          'held': held.length,
          'requests': sequence,
          'newCohort': release,
        }),
      );
      await request.response.close();
      return;
    }
    sequence++;
    stdout.writeln(
      'Request $sequence ${request.uri} ${release ? "new" : "held"}',
    );
    request.response.headers.contentType = ContentType('image', 'png');
    if (!release) {
      held.add(request);
    } else {
      request.response.add(File('${fixture.path}/wide.png').readAsBytesSync());
      await request.response.close();
    }
  });
}
