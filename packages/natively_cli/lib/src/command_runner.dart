import 'dart:async';
import 'dart:io';

/// Base class for all Natively CLI commands.
abstract class NativelyCommand {
  const NativelyCommand();

  /// Resolve the running development SDK, never an unrelated executable on PATH.
  /// The provisional stable SDK range is distinct from the embedded runtime SDK.
  static String developmentDart({String? executable}) {
    final dart =
        executable ??
        Platform.environment['NATIVELY_DART'] ??
        Platform.resolvedExecutable;
    final result = Process.runSync(dart, ['--version']);
    final version = RegExp(
      r'Dart SDK version: (3)\.(\d+)\.(\d+) \(stable\)',
    ).firstMatch('${result.stdout}${result.stderr}');
    if (result.exitCode != 0 ||
        version == null ||
        int.parse(version[2]!) < 12) {
      throw StateError(
        'Natively development commands require stable Dart >=3.12.0 <4.0.0. '
        'Set NATIVELY_DART to a compatible SDK executable; canonical repository verification uses 3.13.2.',
      );
    }
    return dart;
  }

  /// The command name used on the CLI (e.g. `create`, `doctor`, `run`).
  String get name;

  /// A short one-line description of the command.
  String get description;

  /// Detailed usage syntax.
  String get usage => 'natively $name [arguments]';

  /// Executes the command with the provided [args].
  ///
  /// Returns an integer exit code (0 for success, non-zero for failure).
  Future<int> run(
    List<String> args, {
    void Function(String line)? onOut,
    void Function(String line)? onErr,
  });
}

/// Base class for commands that contain subcommands (e.g. `natively runtime info`).
abstract class NativelySubcommandHost extends NativelyCommand {
  const NativelySubcommandHost();

  /// Map of registered subcommands by name.
  Map<String, NativelyCommand> get subcommands;

  @override
  Future<int> run(
    List<String> args, {
    void Function(String line)? onOut,
    void Function(String line)? onErr,
  }) async {
    final out = onOut ?? print;
    final err = onErr ?? print;

    if (args.isEmpty || args.first == '--help' || args.first == '-h') {
      printUsage(onOut: out);
      return 0;
    }

    final subName = args.first;
    final subcommand = subcommands[subName];
    if (subcommand == null) {
      err('Unknown subcommand "$subName" for "natively $name".');
      printUsage(onOut: err);
      return 1;
    }

    if (args.skip(1).any((a) => a == '--help' || a == '-h')) {
      out('${subcommand.description}\nUsage: ${subcommand.usage}');
      return 0;
    }
    return subcommand.run(args.sublist(1), onOut: out, onErr: err);
  }

  void printUsage({required void Function(String line) onOut}) {
    onOut('$description\n');
    onOut('Usage: $usage\n');
    onOut('Available subcommands:');
    final maxLen = subcommands.keys.fold(
      0,
      (max, k) => k.length > max ? k.length : max,
    );
    for (final entry in subcommands.entries) {
      final padded = entry.key.padRight(maxLen + 2);
      onOut('  $padded ${entry.value.description}');
    }
  }
}

/// Orchestrates command registration, parsing, help output, and dispatching.
class NativelyCommandRunner {
  NativelyCommandRunner();

  final Map<String, NativelyCommand> _commands = {};

  /// Registers a command.
  void addCommand(NativelyCommand command) {
    _commands[command.name] = command;
  }

  /// Looks up a registered command by [name].
  NativelyCommand? getCommand(String name) => _commands[name];

  /// List of registered commands.
  Iterable<NativelyCommand> get commands => _commands.values;

  /// Dispatches the given command-line [args].
  Future<int> run(
    List<String> args, {
    void Function(String line)? onOut,
    void Function(String line)? onErr,
  }) async {
    final out = onOut ?? print;
    final err = onErr ?? print;

    if (args.isEmpty || args.first == '--help' || args.first == '-h') {
      printUsage(onOut: out);
      return 0;
    }

    if (args.length == 1 && (args.first == '--version' || args.first == '-v')) {
      return run(['version'], onOut: out, onErr: err);
    }
    final commandName = args.first;
    final restArgs = args.sublist(1);

    final command = _commands[commandName];
    if (command == null) {
      err('Unknown command: "$commandName"');
      printUsage(onOut: err);
      return 1;
    }

    if (restArgs.contains('--help') || restArgs.contains('-h')) {
      if (command is NativelySubcommandHost) {
        return command.run(restArgs, onOut: out, onErr: err);
      } else {
        out('${command.description}\n');
        out('Usage: ${command.usage}');
      }
      return 0;
    }

    try {
      return await command.run(restArgs, onOut: out, onErr: err);
    } catch (e) {
      err('Error executing "natively $commandName": $e');
      return 1;
    }
  }

  /// Prints the top-level CLI usage instructions.
  void printUsage({required void Function(String line) onOut}) {
    onOut('''Natively CLI - Cross-platform Native UI Framework

Usage: natively <command> [arguments]

Available commands:''');

    final maxLen = _commands.keys.fold(
      0,
      (max, k) => k.length > max ? k.length : max,
    );
    for (final cmd in _commands.values) {
      final padded = cmd.name.padRight(maxLen + 2);
      onOut('  $padded ${cmd.description}');
    }
    onOut(
      '\nUse "natively <command> --help" for more information about a command.',
    );
  }
}
