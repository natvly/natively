import 'dart:io';

import 'package:natively_cli/src/runtime/runtime_progress.dart';

/// Renders managed-runtime progress for humans while remaining deterministic
/// when output is captured by tests or CI.
class RuntimeProgressRenderer {
  RuntimeProgressRenderer({
    required this.onLine,
    this.verbose = false,
    bool? useColor,
    bool? interactive,
    void Function(String text)? onLive,
  }) : useColor = useColor ?? _defaultColorSupport(),
       interactive = interactive ?? stdout.hasTerminal,
       _onLive = onLive ?? stdout.write;

  final void Function(String line) onLine;
  final bool verbose;
  final bool useColor;
  final bool interactive;
  final void Function(String text) _onLive;

  var _hasLiveLine = false;

  static bool _defaultColorSupport() {
    final environment = Platform.environment;
    if (environment.containsKey('NO_COLOR')) return false;
    if (environment['TERM'] == 'dumb') return false;
    return stdout.supportsAnsiEscapes;
  }

  void render(RuntimeProgressEvent event) {
    switch (event.kind) {
      case RuntimeProgressKind.cacheHit:
        _finishLiveLine();
        onLine('${_green('✓')} ${event.message}');
        break;
      case RuntimeProgressKind.stage:
        _finishLiveLine();
        final prefix = event.stage == null
            ? ''
            : '${_dim('[${event.stage}/${event.totalStages}]')} ';
        onLine('$prefix${_cyan(event.message)}');
        break;
      case RuntimeProgressKind.process:
        _renderProcessOutput(event);
        break;
      case RuntimeProgressKind.success:
        _finishLiveLine();
        onLine('${_green('✓')} ${_green(event.message)}');
        break;
      case RuntimeProgressKind.info:
        _finishLiveLine();
        onLine(_yellow(event.message));
        break;
    }
  }

  void finish() => _finishLiveLine();

  void _renderProcessOutput(RuntimeProgressEvent event) {
    final line = event.message.trim();
    if (line.isEmpty) return;

    final progressLike = _looksLikeLiveProgress(line);
    final meaningful = _looksMeaningful(line);

    if (interactive && progressLike) {
      _onLive('\r\x1B[2K${_formatLiveProgress(event, line)}');
      _hasLiveLine = true;
      return;
    }

    if (verbose || meaningful) {
      _finishLiveLine();
      final prefix = event.source == null ? '' : '${_dim('${event.source}:')} ';
      onLine('  $prefix$line');
    }
  }

  String _formatLiveProgress(RuntimeProgressEvent event, String line) {
    final source = event.source == null ? '' : '${event.source}: ';
    final match = RegExp(r'(\d{1,3})%').firstMatch(line);
    if (match == null) {
      return '${_blue('↓')} ${_blue(source)}$line';
    }

    var percent = int.parse(match.group(1)!);
    if (percent > 100) percent = 100;
    final completed = percent * 20 ~/ 100;
    final remaining = 20 - completed;
    final bar = '${_repeat('█', completed)}${_repeat('░', remaining)}';
    final label = line.substring(0, match.start).trimRight();
    final detail = line.substring(match.end).trim();
    final suffix = detail.isEmpty ? '' : ' $detail';
    return '${_blue('↓')} ${_blue(source)}$label ${_blue(bar)} ${_blue('$percent%')}$suffix';
  }

  String _repeat(String value, int count) =>
      List<String>.filled(count, value, growable: false).join();

  bool _looksLikeLiveProgress(String line) {
    final lower = line.toLowerCase();
    return RegExp(r'\b\d{1,3}%').hasMatch(line) ||
        lower.contains('receiving objects') ||
        lower.contains('resolving deltas') ||
        lower.contains('compressing objects') ||
        lower.contains('download') && lower.contains('%');
  }

  bool _looksMeaningful(String line) {
    final lower = line.toLowerCase();
    return _looksLikeLiveProgress(line) ||
        lower.contains('downloading') ||
        lower.contains('downloaded') ||
        lower.contains('building flutter tool') ||
        lower.contains('material fonts') ||
        lower.contains('flutter_patched_sdk') ||
        lower.contains('sky_engine') ||
        lower.contains('gen_snapshot') ||
        lower.contains('unzip') ||
        lower.contains('extract') ||
        lower.contains('install');
  }

  void _finishLiveLine() {
    if (!_hasLiveLine) return;
    _onLive('\n');
    _hasLiveLine = false;
  }

  String _cyan(String value) => _style(value, '36');
  String _green(String value) => _style(value, '32');
  String _yellow(String value) => _style(value, '33');
  String _blue(String value) => _style(value, '34');
  String _dim(String value) => _style(value, '2');

  String _style(String value, String code) {
    if (!useColor) return value;
    return '\x1B[${code}m$value\x1B[0m';
  }
}
