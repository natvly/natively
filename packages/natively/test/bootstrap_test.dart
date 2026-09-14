import 'dart:ffi';

import 'package:natively/natively.dart';
import 'package:natively/src/bootstrap.dart' show DefaultRuntimeAdapter;
import 'package:natively/testing.dart';
import 'package:natively_ffi/natively_ffi.dart';
import 'package:natively_runtime/natively_runtime.dart';
import 'package:test/test.dart';

class _FakeAdapter implements RuntimeAdapter {
  _FakeAdapter({
    this.failStart = false,
    this.failSchedule = false,
    this.runsOnPlatformThread = true,
  });
  bool failStart;
  bool failSchedule;

  @override
  final bool runsOnPlatformThread;
  final List<void Function()> scheduled = [];
  void Function()? reassembleHook;
  void Function()? restartHook;

  @override
  void schedule(void Function() callback) {
    if (failSchedule) throw StateError("injected scheduling failure");
    scheduled.add(callback);
  }

  @override
  void installLifecycleHooks({
    required void Function() reassemble,
    required void Function() restart,
  }) {
    reassembleHook = reassemble;
    restartHook = restart;
    if (failStart) throw StateError("injected start failure");
  }

  void drain() {
    while (scheduled.isNotEmpty) {
      final cb = scheduled.removeAt(0);
      cb();
    }
  }
}

class _ThrowingLifecycleAdapter extends DefaultRuntimeAdapter {
  _ThrowingLifecycleAdapter() : super(runsOnPlatformThread: true);

  final List<void Function()> scheduled = [];
  bool removalAttempted = false;

  @override
  void schedule(void Function() callback) => scheduled.add(callback);

  @override
  void installLifecycleHooks({
    required void Function() reassemble,
    required void Function() restart,
  }) {}

  @override
  void removeLifecycleHooks() {
    removalAttempted = true;
    throw StateError('injected lifecycle teardown failure');
  }
}

class _MockBindings implements NativelyFfiBindings {
  _MockBindings({this.abiVer = 1, this.hostReady = 1, this.mainThread = true});
  final bool mainThread;
  bool failCommit = false;
  bool failBridge = false;
  bool failMount = false;
  bool dispatcherRegistered = false;

  final int abiVer;
  final int hostReady;

  int resetCount = 0;
  int mountCount = 0;
  int lastMountedNodeId = -1;
  int applyCount = 0;

  @override
  int Function() get abiVersion =>
      () => abiVer;

  @override
  int Function()? get isHostReady =>
      () => hostReady;

  @override
  void Function() get reset =>
      () => resetCount++;

  @override
  int Function(int nodeId) get mountContentRoot => (nodeId) {
    mountCount++;
    lastMountedNodeId = nodeId;
    return failMount ? -19 : 0;
  };

  @override
  int Function(Pointer<Uint8> bytes, int length) get applyMutations =>
      (bytes, length) {
        if (failCommit) throw StateError("injected commit failure");
        applyCount++;
        return 0;
      };

  @override
  void Function(Pointer<NativeFunction<NativeEventCallback>> callback)
  get registerEventDispatcher => (pointer) {
    dispatcherRegistered = pointer != nullptr;
    if (failBridge && dispatcherRegistered) {
      throw StateError('injected bridge failure');
    }
  };

  @override
  void Function(Pointer<Void> hostView) get setRootView => (_) {};

  @override
  Pointer<Void> Function(int nodeId) get getView =>
      (_) => nullptr;

  @override
  int Function() get viewCount =>
      () => 0;

  @override
  int Function(int nodeId, Pointer<Char> eventType) get triggerEvent =>
      (_, _) => 0;

  @override
  bool Function()? get isMainThread =>
      () => mainThread;

  @override
  NativeMeasureTextFn? get measureText => null;

  @override
  void Function(int commits, int materialized)? get reportMetrics => null;
}

class _TestWidget extends StatelessWidget {
  const _TestWidget({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return SizedBox(width: 200, height: 50, child: Text(title));
  }
}

var _dynamicTitle = 'First';

class _ReloadableWidget extends StatefulWidget {
  const _ReloadableWidget();

  @override
  State<_ReloadableWidget> createState() => _ReloadableWidgetState();
}

class _ReloadableWidgetState extends State<_ReloadableWidget> {
  @override
  Widget build(BuildContext context) {
    return SizedBox(width: 200, height: 50, child: Text(_dynamicTitle));
  }
}

var _disposeCount = 0;

class _FailingWidget extends StatefulWidget {
  const _FailingWidget();
  @override
  State<_FailingWidget> createState() => _FailingState();
}

class _FailingState extends State<_FailingWidget> {
  @override
  Widget build(BuildContext context) =>
      throw StateError('initial build failed');
  @override
  void dispose() {
    _disposeCount++;
    super.dispose();
  }
}

void main() {
  tearDown(() {
    activeSessionForTesting?.close();
    clearBootstrapTestOverrides();
  });

  group('Natively canonical bootstrap (runApp)', () {
    test('missing Flutter Zero hot restart capability fails loudly', () {
      final adapter = DefaultRuntimeAdapter(runsOnPlatformThread: true);
      expect(
        () => adapter.installLifecycleHooks(reassemble: () {}, restart: () {}),
        throwsUnsupportedError,
      );
    });

    test('off-thread bootstrap has no host side effects', () {
      final bindings = _MockBindings(mainThread: false);
      setBootstrapTestOverrides(bindings: bindings, adapter: _FakeAdapter());
      expect(() => runApp(const _TestWidget(title: 'bad')), throwsStateError);
      expect(bindings.resetCount, 0);
      expect(bindings.dispatcherRegistered, isFalse);
      expect(bindings.applyCount, 0);
      expect(activeSessionForTesting, isNull);
    });

    test('initial build failure disposes state before runtime start', () {
      _disposeCount = 0;
      final bindings = _MockBindings();
      final adapter = _FakeAdapter();
      setBootstrapTestOverrides(bindings: bindings, adapter: adapter);
      expect(() => runApp(const _FailingWidget()), throwsStateError);
      expect(_disposeCount, 1);
      expect(adapter.restartHook, isNull);
      expect(activeSessionForTesting, isNull);
      expect(bindings.dispatcherRegistered, isFalse);
      runApp(const _TestWidget(title: 'retry'));
      expect(activeSessionForTesting, isNotNull);
    });

    test('adapter thread contract is checked before reset', () {
      final bindings = _MockBindings();
      setBootstrapTestOverrides(
        bindings: bindings,
        adapter: _FakeAdapter(runsOnPlatformThread: false),
      );
      expect(() => runApp(const _TestWidget(title: 'bad')), throwsStateError);
      expect(bindings.resetCount, 0);
      expect(bindings.dispatcherRegistered, isFalse);
    });

    for (final stage in ['bridge', 'start', 'schedule', 'commit', 'mount']) {
      test('failure during $stage rolls back and permits fresh bootstrap', () {
        final bindings = _MockBindings()
          ..failBridge = stage == 'bridge'
          ..failCommit = stage == 'commit'
          ..failMount = stage == 'mount';
        final adapter = _FakeAdapter(
          failStart: stage == 'start',
          failSchedule: stage == 'schedule',
        );
        setBootstrapTestOverrides(bindings: bindings, adapter: adapter);
        expect(() => runApp(const _TestWidget(title: 'bad')), throwsStateError);
        expect(activeSessionForTesting, isNull);
        expect(bindings.dispatcherRegistered, isFalse);
        adapter.reassembleHook?.call();
        adapter.restartHook?.call();
        adapter.drain();
        bindings
          ..failBridge = false
          ..failCommit = false
          ..failMount = false;
        adapter.failStart = false;
        adapter.failSchedule = false;
        runApp(const _TestWidget(title: 'retry'));
        expect(activeSessionForTesting, isNotNull);
        expect(bindings.dispatcherRegistered, isTrue);
      });
    }

    test(
      'initial bootstrap creates engine, commits initial batch, and mounts content root',
      () {
        final mockBindings = _MockBindings();
        final fakeAdapter = _FakeAdapter();

        setBootstrapTestOverrides(bindings: mockBindings, adapter: fakeAdapter);

        runApp(const _TestWidget(title: 'First'));

        expect(mockBindings.resetCount, 1);
        expect(mockBindings.applyCount, 1);
        expect(mockBindings.mountCount, 1);
        expect(mockBindings.lastMountedNodeId, 0);

        final session = activeSessionForTesting;
        expect(session, isNotNull);
        expect(session!.isClosed, isFalse);
      },
    );

    test(
      'repeated runApp call updates root element without creating duplicate engine or session',
      () {
        final mockBindings = _MockBindings();
        final fakeAdapter = _FakeAdapter();

        setBootstrapTestOverrides(bindings: mockBindings, adapter: fakeAdapter);

        runApp(const _TestWidget(title: 'First'));
        final session1 = activeSessionForTesting;
        expect(session1, isNotNull);
        expect(mockBindings.applyCount, 1);

        // Second runApp call with new widget.
        runApp(const _TestWidget(title: 'Second'));

        final session2 = activeSessionForTesting;
        // Must preserve the identical session instance.
        expect(identical(session1, session2), isTrue);

        // Drain scheduled flush.
        fakeAdapter.drain();
        expect(mockBindings.applyCount, 2);
      },
    );

    test('event bridge closes even when lifecycle hook removal fails', () {
      final bindings = _MockBindings();
      final adapter = _ThrowingLifecycleAdapter();
      setBootstrapTestOverrides(bindings: bindings, adapter: adapter);

      runApp(const _TestWidget(title: 'First'));
      final session = activeSessionForTesting;
      expect(session, isNotNull);
      expect(bindings.dispatcherRegistered, isTrue);

      expect(session!.close, throwsStateError);

      expect(adapter.removalAttempted, isTrue);
      expect(bindings.dispatcherRegistered, isFalse);
      expect(activeSessionForTesting, isNull);
    });

    test('hot restart clears session and resets host', () {
      final mockBindings = _MockBindings();
      final fakeAdapter = _FakeAdapter();

      setBootstrapTestOverrides(bindings: mockBindings, adapter: fakeAdapter);

      runApp(const _TestWidget(title: 'First'));
      expect(activeSessionForTesting, isNotNull);

      // Trigger hot restart listener.
      expect(fakeAdapter.restartHook, isNotNull);
      fakeAdapter.restartHook!();

      expect(activeSessionForTesting, isNull);
      expect(mockBindings.resetCount, 2); // 1 initial + 1 on restart
    });

    test('hot reload (reassemble) triggers framework rebuild and flush', () {
      final mockBindings = _MockBindings();
      final fakeAdapter = _FakeAdapter();

      setBootstrapTestOverrides(bindings: mockBindings, adapter: fakeAdapter);

      _dynamicTitle = 'Initial';
      runApp(const _ReloadableWidget());
      expect(mockBindings.applyCount, 1);

      // Simulate code change on reload.
      _dynamicTitle = 'UpdatedAfterReload';

      // Trigger reassemble hook.
      expect(fakeAdapter.reassembleHook, isNotNull);
      fakeAdapter.reassembleHook!();

      fakeAdapter.drain();
      expect(mockBindings.applyCount, 2);
    });

    test('rejects incompatible ABI version with clear StateError', () {
      final mockBindings = _MockBindings(abiVer: 99);
      final fakeAdapter = _FakeAdapter();

      setBootstrapTestOverrides(bindings: mockBindings, adapter: fakeAdapter);

      expect(
        () => runApp(const _TestWidget(title: 'Fail')),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('Unsupported host ABI version: 99'),
          ),
        ),
      );
    });

    test('rejects unready host with clear StateError', () {
      final mockBindings = _MockBindings(hostReady: 0);
      final fakeAdapter = _FakeAdapter();

      setBootstrapTestOverrides(bindings: mockBindings, adapter: fakeAdapter);

      expect(
        () => runApp(const _TestWidget(title: 'Fail')),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('Native host is not ready for mutations'),
          ),
        ),
      );
    });

    test('rejects unsupported desktop platform without test overrides', () {
      // Without test overrides on macOS desktop, runApp must fail-closed.
      clearBootstrapTestOverrides();

      expect(
        () => runApp(const _TestWidget(title: 'Fail')),
        throwsA(
          isA<UnsupportedError>().having(
            (e) => e.message,
            'message',
            contains('Unsupported target platform'),
          ),
        ),
      );
    });
  });
}
