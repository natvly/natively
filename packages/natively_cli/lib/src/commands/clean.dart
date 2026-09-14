import 'dart:io';

import '../command_runner.dart';

/// Cleans project build artifacts and temporary files.
class CleanCommand extends NativelyCommand {
  const CleanCommand();

  @override
  String get name => 'clean';

  @override
  String get description =>
      'Delete project build directories and intermediate compiler artifacts.';

  @override
  String get usage => 'natively clean';

  @override
  Future<int> run(
    List<String> args, {
    void Function(String line)? onOut,
    void Function(String line)? onErr,
  }) async {
    if (args.isNotEmpty) {
      (onErr ?? print)('Usage: $usage');
      return 64;
    }
    var failed = false;
    final out = onOut ?? print;
    final projectDir = Directory.current;

    final pubspec = File('${projectDir.path}/pubspec.yaml');
    if (!pubspec.existsSync()) {
      (onErr ?? print)(
        'No pubspec.yaml found in ${projectDir.path}. Run this command in a Natively project directory.',
      );
      return 1;
    }

    out('Cleaning project build artifacts in "${projectDir.path}"...\n');

    final targets = [
      'build',
      '.dart_tool',
      'ios/build',
      'ios/Pods',
      'ios/.symlinks',
      'android/.gradle',
      'android/build',
      'android/app/build',
    ];

    var cleanedCount = 0;
    for (final relPath in targets) {
      final dir = Directory('${projectDir.path}/$relPath');
      if (dir.existsSync()) {
        try {
          dir.deleteSync(recursive: true);
          out('  ✓ Removed $relPath/');
          cleanedCount++;
        } on FileSystemException catch (e) {
          failed = true;
          out('  ! Failed to remove $relPath/: $e');
        }
      }
    }

    if (cleanedCount == 0) {
      out('Project was already clean.');
    } else {
      out('\nCleaned $cleanedCount artifact directories successfully.');
    }
    out(
      'Note: The managed Natively runtime cache (~/.natively/runtimes) was preserved.',
    );
    out(
      'To manage runtime caches, use "natively runtime prune" or "natively runtime verify".',
    );

    return failed ? 1 : 0;
  }
}
