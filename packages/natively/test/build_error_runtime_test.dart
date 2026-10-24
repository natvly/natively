import 'package:natively_engine/natively_engine.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_runtime/natively_runtime.dart';
import 'package:test/test.dart';

class _FailingWidget extends Widget {
  const _FailingWidget();

  @override
  Element createElement() => _FailingElement(this);
}

class _FailingElement extends Element {
  _FailingElement(super.widget);

  bool invalid = true;
  int attempts = 0;

  @override
  void performRebuild() {
    attempts++;
    if (invalid) throw UnsupportedError('invalid configuration');
    super.performRebuild();
  }
}

class _Runtime implements RuntimeAdapter {
  final callbacks = <void Function()>[];
  late void Function() reassemble;

  @override
  bool get runsOnPlatformThread => true;

  @override
  void schedule(void Function() callback) => callbacks.add(callback);

  @override
  void installLifecycleHooks({
    required void Function() reassemble,
    required void Function() restart,
  }) {
    this.reassemble = reassemble;
  }
}

void main() {
  test('queued runtime frames do not retry or acknowledge failed builds', () {
    final engine = NativelyEngine();
    final adapter = _Runtime();
    final element = _FailingElement(const _FailingWidget())
      ..assignScheduler(engine.dirtyQueue)
      ..mount(null, null);
    var acknowledgements = 0;
    final session = RuntimeSession(
      adapter: adapter,
      engine: engine,
      reassembleTree: element.markNeedsBuild,
      disposeTree: () {
        element.deactivate();
        element.unmount();
      },
      closeEvents: () {},
      resetHost: () {},
      afterFlush: () => acknowledgements++,
    );
    addTearDown(session.close);
    engine.dirtyQueue.onWorkScheduled = session.requestFlush;
    session.start();
    engine.dirtyQueue.scheduleBuildFor(element);
    expect(adapter.callbacks.removeAt(0), throwsUnsupportedError);
    expect(adapter.callbacks, isEmpty);
    expect(element.attempts, 1);
    expect(acknowledgements, 0);

    // Existing platform-frame requests must not turn into success callbacks.
    session.requestFlush();
    adapter.callbacks.removeAt(0)();
    expect(element.attempts, 1);
    expect(acknowledgements, 0);

    element.invalid = false;
    adapter.reassemble();
    expect(adapter.callbacks, hasLength(1));
    adapter.callbacks.removeAt(0)();
    expect(element.attempts, 2);
    expect(acknowledgements, 1);
    expect(engine.dirtyQueue.hasUnresolvedBuildFailure, isFalse);
  });
}
