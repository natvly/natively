import 'dart:io';

/// Standalone bootstrap, also invoked by the installed CLI for upgrades.
Future<void> main(List<String> args) async {
  if (args.isNotEmpty) throw ArgumentError('The installer takes no arguments.');
  final home = Platform.environment['HOME'];
  if (home == null || !Platform.isMacOS) {
    throw UnsupportedError(
      'The initial SDK installer requires macOS and HOME.',
    );
  }
  await install(
    Directory('$home/.natively/sdk'),
    Uri.parse(
      'https://github.com/natvly/natively/releases/latest/download/',
    ),
  );
}

Future<void> install(Directory home, Uri channel) async {
  if (channel.scheme != 'https' &&
      !(channel.scheme == 'http' && channel.host == '127.0.0.1')) {
    throw ArgumentError('Expected an HTTPS release channel.');
  }
  home.createSync(recursive: true);
  final lock = File(
    '${home.path}/install.lock',
  ).openSync(mode: FileMode.append);
  await lock.lock(FileLock.blockingExclusive);
  try {
    final work = home.createTempSync('.release-');
    final candidate = Directory('${work.path}/sdk')..createSync();
    try {
      Future<String> run(String executable, List<String> args) async {
        final result = await Process.run(
          executable,
          args,
          workingDirectory: work.path,
        );
        if (result.exitCode != 0) {
          throw StateError('$executable failed: ${result.stderr}');
        }
        return result.stdout.toString().trim();
      }

      const archive = 'natively-sdk.tar.gz';
      Future<void> fetch(String asset) async {
        await run('/usr/bin/curl', [
          '--fail',
          '--silent',
          '--show-error',
          '--location',
          '--proto',
          '=${channel.scheme}',
          '--max-time',
          '180',
          '--output',
          asset,
          channel.resolve(asset).toString(),
        ]);
      }

      await fetch('$archive.sha256');
      final digest = File(
        '${work.path}/$archive.sha256',
      ).readAsStringSync().trim().split(RegExp(r'\s+')).first;
      if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(digest)) {
        throw const FormatException('Invalid SDK checksum.');
      }
      final active = Link('${home.path}/current');
      if (active.existsSync() &&
          File('${active.path}/.digest').readAsStringSync().trim() == digest) {
        stdout.writeln('Natively is up to date.');
        return;
      }
      await fetch(archive);
      final checksum = await run('/usr/bin/shasum', ['-a', '256', archive]);
      if (!checksum.startsWith('$digest ')) {
        throw StateError('SDK checksum mismatch.');
      }
      await run('/usr/bin/tar', ['-xzf', archive, '-C', candidate.path]);
      final info = await run('${candidate.path}/bin/natively', ['--version']);
      if (!info.startsWith('Natively CLI version ')) {
        throw StateError('Invalid Natively release.');
      }
      File('${candidate.path}/.digest').writeAsStringSync(digest);
      final generation = candidate.renameSync(
        '${home.path}/generation-${work.uri.pathSegments.where((s) => s.isNotEmpty).last}',
      );
      final replacement = Link('${work.path}/next')
        ..createSync(generation.absolute.path);
      replacement.renameSync(active.path);
      stdout.writeln(info);
      stdout.writeln('SDK commands: ${active.path}/bin');
    } finally {
      work.deleteSync(recursive: true);
    }
  } finally {
    lock.closeSync();
  }
}
