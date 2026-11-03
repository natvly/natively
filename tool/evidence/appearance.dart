import 'dart:io';
import 'common.dart';

Future<void> main(List<String> args) => entry(() async {
  require(
    args.length == 1,
    'Usage: dart tool/evidence/appearance.dart SIMULATOR_UDID',
  );
  require(args.single != 'booted', 'Select a simulator explicitly');
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 8769);
  stdout.writeln('Appearance host: http://127.0.0.1:8769');
  await for (final request in server) {
    final appearance = request.uri.path.substring(1);
    if (request.method != 'GET' || !['light', 'dark'].contains(appearance)) {
      request.response.statusCode = 400;
    } else {
      try {
        await command([
          'xcrun',
          'simctl',
          'ui',
          args.single,
          'appearance',
          appearance,
        ]);
      } catch (error) {
        request.response.statusCode = 500;
        request.response.write(error);
      }
    }
    await request.response.close();
  }
});
