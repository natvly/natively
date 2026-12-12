import 'dart:async';
import 'dart:isolate';

import 'package:natively/natively.dart'
    show FrameworkErrorDetails, setFrameworkErrorObserver;
import 'package:natively_engine/natively_engine.dart';
import 'package:natively_foundation/natively_foundation.dart'
    show reportFrameworkError;
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_runtime/natively_runtime.dart';
import 'package:test/test.dart';

class _FailingWidget extends Widget {
  const _FailingWidget();

  @override
  Element createElement() => _FailingElement(this);
}

class _RejectedLeaf extends Widget {
  const _RejectedLeaf();

  @override
  Element createElement() => throw UnsupportedError('invalid configuration');
}

class _UnprintableError implements Exception {
  @override
  String toString() => throw StateError('error description unavailable');
}

class _FailingElement extends Element {
  _FailingElement(super.widget);

  bool invalid = true;
  void Function()? afterRebuild;
  int attempts = 0;

  @override
  void performRebuild() {
    attempts++;
    if (invalid) inflateWidget(const _RejectedLeaf(), null);
    super.performRebuild();
    afterRebuild?.call();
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
  tearDown(() => setFrameworkErrorObserver(null));

  test(
    'the default reporter prints without invoking the root uncaught logger',
    () {
      final output = <String>[];
      final zone = Zone.root.fork(
        specification: ZoneSpecification(
          print: (_, _, _, line) => output.add(line),
        ),
      );
      final stack = StackTrace.current;
      reportFrameworkError(
        'build',
        UnsupportedError('invalid configuration'),
        stack,
        zone: zone,
        context: 'Widget ancestry: _RejectedLeaf',
      );
      expect(output.single, startsWith('Natively build failed\n'));
      expect(
        output.single,
        contains('Unsupported operation: invalid configuration'),
      );
      expect(output.single, contains('Widget ancestry: _RejectedLeaf'));
      expect(output.single, endsWith(stack.toString()));
    },
  );

  test('observer receives original details in its registration zone', () {
    final output = <String>[];
    final observed = <FrameworkErrorDetails>[];
    final observedZones = <Zone>[];
    final outputZone = Zone.current.fork(
      specification: ZoneSpecification(
        print: (_, _, _, line) => output.add(line),
      ),
    );
    final registrationZone = Zone.current.fork();
    final error = _UnprintableError();
    final stack = StackTrace.current;

    registrationZone.run(() {
      setFrameworkErrorObserver((details) {
        observed.add(details);
        observedZones.add(Zone.current);
      });
    });
    reportFrameworkError(
      'layout',
      error,
      stack,
      zone: outputZone,
      context: 'A widget',
    );
    expect(observed.single.exception, same(error));
    expect(observed.single.stack, same(stack));
    expect(observed.single.operation, 'layout');
    expect(observed.single.context, 'A widget');
    expect(observedZones.single, same(registrationZone));
    expect(output.single, contains('_UnprintableError'));
    expect(output.single, endsWith(stack.toString()));

    final replacement = <FrameworkErrorDetails>[];
    setFrameworkErrorObserver(replacement.add);
    reportFrameworkError('changes', error, stack, zone: outputZone);
    setFrameworkErrorObserver(null);
    reportFrameworkError('changes', error, stack, zone: outputZone);
    expect(observed, hasLength(1));
    expect(replacement.single.exception, same(error));
    expect(output, hasLength(3));
  });

  test(
    'observer failures and synchronous reentry preserve independent errors',
    () async {
      final output = <String>[];
      final observed = <FrameworkErrorDetails>[];
      final uncaught = <Object>[];
      final done = Completer<void>();
      final stack = StackTrace.current;
      final primary = StateError('primary layout error');
      final nested = StateError('nested report from observer');
      final sync = StateError('synchronous observer error');
      final async = StateError('returned observer Future error');
      final independent = StateError('independent app Future error');
      await runZonedGuarded(
        () async {
          final pending = Completer<void>();
          setFrameworkErrorObserver((details) {
            observed.add(details);
            if (identical(details.exception, primary)) {
              reportFrameworkError('nested', nested, stack);
              Error.throwWithStackTrace(sync, stack);
            }
            if (details.operation == 'build') return pending.future;
          });
          reportFrameworkError('layout', primary, stack);
          reportFrameworkError(
            'build',
            StateError('another managed error'),
            stack,
          );
          reportFrameworkError(
            'native event',
            StateError('independent managed event'),
            stack,
          );
          pending.completeError(async, stack);
          unawaited(Future<void>.error(independent, stack));
          await Future<void>.delayed(Duration.zero);
          done.complete();
        },
        (error, _) => uncaught.add(error),
        zoneSpecification: ZoneSpecification(
          print: (_, _, _, line) => output.add(line),
        ),
      );
      await done.future;

      expect(observed.map((item) => item.operation), [
        'layout',
        'build',
        'native event',
      ]);
      expect(uncaught, [same(independent)]);
      expect(
        output.where((line) => line.startsWith('Natively nested failed')),
        hasLength(1),
      );
      final observerReports = output.where(
        (line) => line.startsWith('Natively framework error observer failed'),
      );
      expect(
        observerReports.where(
          (line) => line.contains('synchronous observer error'),
        ),
        hasLength(1),
      );
      expect(
        observerReports.where(
          (line) => line.contains('returned observer Future error'),
        ),
        hasLength(1),
      );
    },
  );

  test('a new isolate starts with its own default observer state', () async {
    final reports = <FrameworkErrorDetails>[];
    setFrameworkErrorObserver(reports.add);
    final output = await Isolate.run(() {
      final lines = <String>[];
      final zone = Zone.current.fork(
        specification: ZoneSpecification(
          print: (_, _, _, line) => lines.add(line),
        ),
      );
      reportFrameworkError(
        'build',
        StateError('new isolate'),
        StackTrace.current,
        zone: zone,
      );
      return lines;
    });
    expect(reports, isEmpty);
    expect(output.single, startsWith('Natively build failed'));
  });

  test('queued runtime frames do not retry or acknowledge failed builds', () {
    final engine = NativelyEngine();
    final adapter = _Runtime();
    final element = _FailingElement(const _FailingWidget())
      ..assignScheduler(engine.dirtyQueue)
      ..mount(null, null);
    var acknowledgements = 0;
    final failures = <FrameworkFlushFailure>[];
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
      onFlushFailure: failures.add,
    );
    addTearDown(session.close);
    engine.dirtyQueue.onWorkScheduled = session.requestFlush;
    session.start();
    engine.dirtyQueue.scheduleBuildFor(element);
    adapter.callbacks.removeAt(0)();
    expect(failures.single.error, isUnsupportedError);
    expect(
      failures.single.stack.toString(),
      contains('_RejectedLeaf.createElement'),
    );
    expect(failures.single.ancestry.first, isA<_RejectedLeaf>());
    expect(failures.single.ancestry.last, same(element.widget));
    expect(adapter.callbacks, isEmpty);
    expect(element.attempts, 1);
    expect(acknowledgements, 0);
    expect(failures, hasLength(1));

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

  test(
    'a reconciliation loop exhausts the budget without scheduling itself again',
    () {
      final engine = NativelyEngine();
      final adapter = _Runtime();
      final element = _FailingElement(const _FailingWidget())
        ..invalid = false
        ..assignScheduler(engine.dirtyQueue)
        ..mount(null, null);
      final peer = _FailingElement(const _FailingWidget())
        ..invalid = false
        ..assignScheduler(engine.dirtyQueue)
        ..mount(null, null)
        ..rebuild();
      element.afterRebuild = peer.markNeedsBuild;
      peer.afterRebuild = element.markNeedsBuild;
      final failures = <FrameworkFlushFailure>[];
      var completedFrames = 0;
      final session = RuntimeSession(
        adapter: adapter,
        engine: engine,
        reassembleTree: element.markNeedsBuild,
        disposeTree: () {
          element.deactivate();
          element.unmount();
          peer.deactivate();
          peer.unmount();
        },
        closeEvents: () {},
        resetHost: () {},
        onFlushFailure: failures.add,
        afterFlush: () => completedFrames++,
      );
      addTearDown(session.close);
      engine.dirtyQueue.onWorkScheduled = session.requestFlush;
      session.start();
      engine.dirtyQueue.scheduleBuildFor(element);

      adapter.callbacks.removeAt(0)();
      expect(failures.single.phase, 'reconciliation');
      expect(
        failures.single.error.toString(),
        contains('maximum rebuild limit'),
      );
      expect(completedFrames, 0);
      expect(adapter.callbacks, isEmpty);

      element.afterRebuild = null;
      peer.afterRebuild = null;
      adapter.reassemble();
      adapter.callbacks.removeAt(0)();
      expect(failures, hasLength(1));
      expect(completedFrames, 1);
    },
  );
}
