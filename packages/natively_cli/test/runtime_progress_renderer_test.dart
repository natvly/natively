import 'package:natively_cli/natively_cli.dart';
import 'package:natively_cli/src/terminal/runtime_progress_renderer.dart';
import 'package:test/test.dart';

void main() {
  test('renders coloured stage and live transfer progress interactively', () {
    final lines = <String>[];
    final live = <String>[];
    final renderer = RuntimeProgressRenderer(
      onLine: lines.add,
      onLive: live.add,
      interactive: true,
      useColor: true,
    );

    renderer.render(
      const RuntimeProgressEvent(
        kind: RuntimeProgressKind.stage,
        message: 'Downloading Flutter Zero',
        stage: 1,
        totalStages: 5,
      ),
    );
    renderer.render(
      const RuntimeProgressEvent(
        kind: RuntimeProgressKind.process,
        message: 'Receiving objects: 42% (420/1000), 12.3 MiB | 4.2 MiB/s',
        source: 'git',
      ),
    );
    renderer.finish();

    expect(lines.single, contains('[1/5]'));
    expect(lines.single, contains('\x1B['));
    expect(live.join(), contains('42%'));
    expect(live.join(), contains('████████'));
    expect(live.join(), contains('git:'));
    expect(live.join(), contains('\r\x1B[2K'));
  });

  test('non-interactive no-colour output stays deterministic', () {
    final lines = <String>[];
    final live = <String>[];
    final renderer = RuntimeProgressRenderer(
      onLine: lines.add,
      onLive: live.add,
      interactive: false,
      useColor: false,
    );

    renderer.render(
      const RuntimeProgressEvent(
        kind: RuntimeProgressKind.stage,
        message: 'Downloading iOS engine artefacts',
        stage: 4,
        totalStages: 5,
      ),
    );
    renderer.render(
      const RuntimeProgressEvent(
        kind: RuntimeProgressKind.process,
        message: 'Downloading ios tools... 67%',
        source: 'ios',
      ),
    );

    expect(lines, [
      '[4/5] Downloading iOS engine artefacts',
      '  ios: Downloading ios tools... 67%',
    ]);
    expect(lines.join(), isNot(contains('\x1B[')));
    expect(live, isEmpty);
  });

  test('verbose mode surfaces otherwise quiet subprocess output', () {
    final lines = <String>[];
    final renderer = RuntimeProgressRenderer(
      onLine: lines.add,
      onLive: (_) {},
      interactive: false,
      useColor: false,
      verbose: true,
    );

    renderer.render(
      const RuntimeProgressEvent(
        kind: RuntimeProgressKind.process,
        message: 'Checking engine cache stamp',
        source: 'android',
      ),
    );

    expect(lines.single, '  android: Checking engine cache stamp');
  });
}
