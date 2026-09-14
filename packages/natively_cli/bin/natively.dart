import 'dart:io';

import 'package:natively_cli/natively_cli.dart';

void main(List<String> args) async {
  final runner = createDefaultCommandRunner();
  final exitCode = await runner.run(
    args,
    onOut: stdout.writeln,
    onErr: stderr.writeln,
  );
  exit(exitCode);
}
