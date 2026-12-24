import 'dart:convert';
import 'dart:io';

/// Standalone bootstrap, also invoked by the installed CLI for upgrades.
Future<void> main(List<String> args) async {
  if (args.isNotEmpty) throw ArgumentError('The installer takes no arguments.');
  if (!Platform.isMacOS && !Platform.isWindows) {
    throw UnsupportedError(
      'The Natively SDK installer supports macOS and Windows.',
    );
  }
  final variable = Platform.isWindows ? 'USERPROFILE' : 'HOME';
  final home = Platform.environment[variable];
  if (home == null || home.isEmpty) {
    throw StateError('Set $variable before installing the Natively SDK.');
  }
  await install(Directory('$home/.natively/sdk'), await betaChannel());
}

String _archiveName(bool windows) =>
    windows ? 'natively-sdk-windows.zip' : 'natively-sdk.tar.gz';

String get _curl => Platform.isWindows ? 'curl.exe' : '/usr/bin/curl';

/// GitHub's latest download URL skips prereleases. Stay on the beta channel
/// across upgrades and ignore draft or incomplete releases.
Future<Uri> betaChannel() async {
  final response = await Process.run(_curl, [
    '--fail',
    '--silent',
    '--show-error',
    '--proto',
    '=https',
    '--max-time',
    '30',
    'https://api.github.com/repos/natvly/natively/releases?per_page=100',
  ]);
  if (response.exitCode != 0) {
    throw StateError(
      'Unable to check Natively beta releases: ${response.stderr}',
    );
  }
  return betaDownload(jsonDecode(response.stdout as String) as List);
}

Uri betaDownload(List<dynamic> releases, {bool? windows}) {
  final archive = _archiveName(windows ?? Platform.isWindows);
  for (final release in releases.cast<Map<String, dynamic>>()) {
    final tag = release['tag_name'] as String;
    if (release['draft'] != false ||
        release['prerelease'] != true ||
        !RegExp(r'^v\d+\.\d+\.\d+-beta\.\d+$').hasMatch(tag)) {
      continue;
    }

    final assets = (release['assets'] as List)
        .cast<Map<String, dynamic>>()
        .map((asset) => asset['name'])
        .toSet();
    if (assets.containsAll([archive, '$archive.sha256'])) {
      return Uri.https(
        'github.com',
        '/natvly/natively/releases/download/$tag/',
      );
    }
  }
  throw StateError(
    'No Natively beta release has both $archive and its checksum.',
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

      final windows = Platform.isWindows;
      final archive = _archiveName(windows);
      Future<void> fetch(String asset) async {
        await run(_curl, [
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
      final installed = _activeDirectory(home, windows: windows);
      final installedDigest = installed == null
          ? null
          : File('${installed.path}/.digest');
      if (installedDigest != null &&
          installedDigest.existsSync() &&
          installedDigest.readAsStringSync().trim() == digest) {
        stdout.writeln('Natively is up to date.');
        stdout.writeln('SDK commands: ${_commandsDirectory(home, windows)}');
        return;
      }
      await fetch(archive);
      final checksum = windows
          ? await run('powershell.exe', [
              '-NoProfile',
              '-NonInteractive',
              '-Command',
              r'$env:PSModulePath = "$PSHOME\Modules"; '
                  "(Get-FileHash -Algorithm SHA256 -LiteralPath '$archive' -ErrorAction Stop).Hash",
            ])
          : (await run('/usr/bin/shasum', [
              '-a',
              '256',
              archive,
            ])).split(RegExp(r'\s+')).first;
      if (checksum.toLowerCase() != digest) {
        throw StateError('SDK checksum mismatch.');
      }
      if (windows) {
        await run('powershell.exe', [
          '-NoProfile',
          '-NonInteractive',
          '-Command',
          r'$env:PSModulePath = "$PSHOME\Modules"; '
              "Expand-Archive -LiteralPath '$archive' -DestinationPath sdk -ErrorAction Stop",
        ]);
        if (!File('${candidate.path}/bin/natively.bat').existsSync()) {
          throw StateError('The SDK archive is missing natively.bat.');
        }
      } else {
        await run('/usr/bin/tar', ['-xzf', archive, '-C', candidate.path]);
      }
      final info = windows
          ? await run(Platform.resolvedExecutable, [
              '--packages=${candidate.path}/.dart_tool/package_config.json',
              '${candidate.path}/packages/natively_cli/bin/natively.dart',
              '--version',
            ])
          : await run('${candidate.path}/bin/natively', ['--version']);
      if (!info.startsWith('Natively CLI version ')) {
        throw StateError('Invalid Natively release.');
      }
      File('${candidate.path}/.digest').writeAsStringSync(digest);
      final generationName =
          'generation-${work.uri.pathSegments.where((s) => s.isNotEmpty).last}';
      final generation = candidate.renameSync('${home.path}/$generationName');
      try {
        if (windows) {
          _activateWindows(home, work, generationName);
        } else {
          final replacement = Link('${work.path}/next')
            ..createSync(generation.absolute.path);
          replacement.renameSync('${home.path}/current');
        }
      } catch (_) {
        generation.deleteSync(recursive: true);
        rethrow;
      }
      stdout.writeln(info);
      stdout.writeln('SDK commands: ${_commandsDirectory(home, windows)}');
    } finally {
      work.deleteSync(recursive: true);
    }
  } finally {
    lock.closeSync();
  }
}

String _commandsDirectory(Directory home, bool windows) =>
    windows ? '${home.path}/bin' : '${home.path}/current/bin';

Directory? _activeDirectory(Directory home, {required bool windows}) {
  if (!windows) {
    final active = Directory('${home.path}/current');
    return active.existsSync() ? active : null;
  }
  final selection = File('${home.path}/current.txt');
  if (!selection.existsSync()) return null;
  final name = selection.readAsStringSync().trim();
  if (!RegExp(r'^generation-[.a-zA-Z0-9_-]+$').hasMatch(name)) {
    throw const FormatException('Invalid Windows SDK generation.');
  }
  return Directory('${home.path}/$name');
}

void _activateWindows(Directory home, Directory work, String generation) {
  final bin = Directory('${home.path}/bin')..createSync();
  final launcher = File('${bin.path}/natively.bat');
  // Preserve a stable Path entry across upgrades. Publish the new selection
  // last, by replacing a regular file on the same volume.
  if (!launcher.existsSync()) {
    (File('${work.path}/launcher.bat')..writeAsStringSync(
          _windowsLauncher.replaceAll('\n', '\r\n'),
          flush: true,
        ))
        .renameSync(launcher.path);
  }
  (File('${work.path}/current.txt')
        ..writeAsStringSync('$generation\r\n', flush: true))
      .renameSync('${home.path}/current.txt');
}

const _windowsLauncher = r'''@echo off
setlocal
set "natively_generation="
set /p "natively_generation="<"%~dp0..\current.txt"
if not defined natively_generation (
  echo No active Natively SDK. Run dart install.dart. 1>&2
  exit /b 1
)
"%~dp0..\%natively_generation%\bin\natively.bat" %*
''';
