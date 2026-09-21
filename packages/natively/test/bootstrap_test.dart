import 'dart:convert';
import 'dart:ffi';
import 'dart:typed_data';

import 'package:natively/natively.dart';
import 'package:natively/src/bootstrap.dart' show DefaultRuntimeAdapter;
import 'package:natively/testing.dart';
import 'package:natively_ffi/natively_ffi.dart';
import 'package:natively_runtime/natively_runtime.dart';
import 'package:test/test.dart';

final DynamicLibrary _processLib = DynamicLibrary.process();
final Pointer<Uint8> Function(int) _posixMalloc = _processLib
    .lookupFunction<
      Pointer<Uint8> Function(IntPtr),
      Pointer<Uint8> Function(int)
    >('malloc');
final void Function(Pointer<Void>) _posixFree = _processLib
    .lookupFunction<Void Function(Pointer<Void>), void Function(Pointer<Void>)>(
      'free',
    );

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
  _MockBindings({
    this.abiVer = nativelyWireAbiVersion,
    this.hostReady = 1,
    this.mainThread = true,
  });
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

  Pointer<NativeFunction<NativeEventCallback>>? dispatcherCallback;

  @override
  void Function(Pointer<NativeFunction<NativeEventCallback>> callback)
  get registerEventDispatcher => (pointer) {
    dispatcherCallback = pointer != nullptr ? pointer : null;
    dispatcherRegistered = pointer != nullptr;
    if (failBridge && dispatcherRegistered) {
      throw StateError('injected bridge failure');
    }
  };

  void dispatchNativeEvent(int nodeId, String eventType, Uint8List? payload) {
    if (dispatcherCallback == null) return;
    final fn = dispatcherCallback!
        .asFunction<void Function(int, Pointer<Char>, Pointer<Uint8>, int)>();
    final encoded = utf8.encode(eventType);
    final eventTypePtr = _posixMalloc(encoded.length + 1);
    Pointer<Uint8> payloadPtr = nullptr;
    try {
      for (var i = 0; i < encoded.length; i++) {
        eventTypePtr[i] = encoded[i];
      }
      eventTypePtr[encoded.length] = 0;

      if (payload != null && payload.isNotEmpty) {
        payloadPtr = _posixMalloc(payload.length);
        final list = payloadPtr.asTypedList(payload.length);
        list.setAll(0, payload);
      }

      fn(
        nodeId,
        eventTypePtr.cast<Char>(),
        payloadPtr,
        payload != null ? payload.length : 0,
      );
    } finally {
      _posixFree(eventTypePtr.cast<Void>());
      if (payloadPtr != nullptr) {
        _posixFree(payloadPtr.cast<Void>());
      }
    }
  }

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

  NativeEnvironmentSnapshot? testEnvironment = const NativeEnvironmentSnapshot(
    logicalWidth: 393.0,
    logicalHeight: 852.0,
    devicePixelRatio: 3.0,
    paddingLeft: 0.0,
    paddingTop: 59.0,
    paddingRight: 0.0,
    paddingBottom: 34.0,
    viewPaddingLeft: 0.0,
    viewPaddingTop: 59.0,
    viewPaddingRight: 0.0,
    viewPaddingBottom: 34.0,
    viewInsetsLeft: 0.0,
    viewInsetsTop: 0.0,
    viewInsetsRight: 0.0,
    viewInsetsBottom: 0.0,
    orientation: 0,
    textDirection: 1,
  );

  @override
  NativeGetEnvironmentFn? get getEnvironment => null;

  @override
  NativeEnvironmentSnapshot? queryEnvironment() => testEnvironment;

  @override
  void Function(int commits, int materialized)? get reportMetrics => null;

  @override
  NativeClipboardSetTextFn? get clipboardSetText => null;

  @override
  NativeClipboardGetTextFn? get clipboardGetText => null;

  @override
  NativeClipboardHasTextFn? get clipboardHasText => null;
}

class _RecordingClipboardService implements ClipboardPlatformService {
  @override
  ClipboardData? getData(String format) => null;

  @override
  bool hasStrings() => false;

  @override
  void setData(ClipboardData data) {}
}

class _TestWidget extends StatelessWidget {
  const _TestWidget({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return SizedBox(width: 200, height: 50, child: Text(title));
  }
}

class _ButtonProbe extends StatelessWidget {
  const _ButtonProbe({required this.onPressed});

  final void Function() onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 200,
      height: 50,
      child: Button(title: 'Probe', onPressed: onPressed),
    );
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
    test('session close releases injected clipboard platform service', () {
      final clipboardService = _RecordingClipboardService();
      setBootstrapTestOverrides(
        bindings: _MockBindings(),
        adapter: _FakeAdapter(),
        viewportSize: const Size(393, 852),
        clipboardService: clipboardService,
      );

      runApp(const _TestWidget(title: 'clipboard lifecycle'));
      expect(identical(Clipboard.instance, clipboardService), isTrue);

      activeSessionForTesting!.close();
      expect(identical(Clipboard.instance, clipboardService), isFalse);
    });

    test(
      'ordinary native control events schedule a Dart event-loop wake turn',
      () {
        final bindings = _MockBindings();
        final adapter = _FakeAdapter();
        var presses = 0;
        setBootstrapTestOverrides(
          bindings: bindings,
          adapter: adapter,
          viewportSize: const Size(393, 852),
        );

        runApp(_ButtonProbe(onPressed: () => presses++));
        adapter.drain();
        expect(adapter.scheduled, isEmpty);

        bindings.dispatchNativeEvent(1, 'onPressed', null);

        expect(presses, 1);
        expect(adapter.scheduled.length, 1);
      },
    );

    test('failed bootstrap releases injected clipboard platform service', () {
      final clipboardService = _RecordingClipboardService();
      final bindings = _MockBindings()..failMount = true;
      setBootstrapTestOverrides(
        bindings: bindings,
        adapter: _FakeAdapter(),
        viewportSize: const Size(393, 852),
        clipboardService: clipboardService,
      );

      expect(
        () => runApp(const _TestWidget(title: 'clipboard failure')),
        throwsStateError,
      );
      expect(identical(Clipboard.instance, clipboardService), isFalse);
    });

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
      final mockBindings = _MockBindings(abiVer: 1);
      final fakeAdapter = _FakeAdapter();

      setBootstrapTestOverrides(bindings: mockBindings, adapter: fakeAdapter);

      expect(
        () => runApp(const _TestWidget(title: 'Fail')),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('Unsupported host ABI version: 1'),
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

  group('Natively environment bootstrap and dynamic propagation', () {
    test(
      'initial environment snapshot synchronously configures viewport and MediaQuery',
      () {
        final mockBindings = _MockBindings();
        mockBindings.testEnvironment = const NativeEnvironmentSnapshot(
          logicalWidth: 390.0,
          logicalHeight: 844.0,
          devicePixelRatio: 3.0,
          paddingLeft: 0.0,
          paddingTop: 47.0,
          paddingRight: 0.0,
          paddingBottom: 34.0,
          viewPaddingLeft: 0.0,
          viewPaddingTop: 47.0,
          viewPaddingRight: 0.0,
          viewPaddingBottom: 34.0,
          viewInsetsLeft: 0.0,
          viewInsetsTop: 0.0,
          viewInsetsRight: 0.0,
          viewInsetsBottom: 0.0,
          systemGestureInsetsLeft: 8.0,
          systemGestureInsetsTop: 0.0,
          systemGestureInsetsRight: 8.0,
          systemGestureInsetsBottom: 16.0,
          textScaleFactor: 1.2,
          orientation: 0,
          textDirection: 1, // LTR
        );
        final fakeAdapter = _FakeAdapter();
        setBootstrapTestOverrides(bindings: mockBindings, adapter: fakeAdapter);

        runApp(const _TestWidget(title: 'EnvTest'));
        final session = activeSessionForTesting!;
        expect(session.currentMediaQueryData.size, const Size(390, 844));
        expect(session.currentMediaQueryData.devicePixelRatio, 3.0);
        expect(session.currentMediaQueryData.textScaleFactor, 1.2);
        expect(
          session.currentMediaQueryData.systemGestureInsets,
          const EdgeInsets.fromLTRB(8, 0, 8, 16),
        );
        expect(
          session.currentMediaQueryData.padding,
          const EdgeInsets.only(top: 47, bottom: 34),
        );
        expect(session.currentMediaQueryData.orientation, Orientation.portrait);
        expect(session.currentTextDirection, TextDirection.ltr);
        expect(
          session.rootElement.layoutNode.constraints,
          BoxConstraints.tight(const Size(390, 844)),
        );
      },
    );

    test(
      'dynamic environment event updates session metrics without app restart',
      () {
        final mockBindings = _MockBindings();
        final fakeAdapter = _FakeAdapter();
        setBootstrapTestOverrides(bindings: mockBindings, adapter: fakeAdapter);

        runApp(const _TestWidget(title: 'DynamicEnv'));
        final session = activeSessionForTesting!;
        expect(session.currentMediaQueryData.size, const Size(393, 852));
        const updatedSnapshot = NativeEnvironmentSnapshot(
          logicalWidth: 844.0,
          logicalHeight: 390.0,
          devicePixelRatio: 3.0,
          paddingLeft: 47.0,
          paddingTop: 0.0,
          paddingRight: 47.0,
          paddingBottom: 21.0,
          viewPaddingLeft: 47.0,
          viewPaddingTop: 0.0,
          viewPaddingRight: 47.0,
          viewPaddingBottom: 21.0,
          viewInsetsLeft: 0.0,
          viewInsetsTop: 0.0,
          viewInsetsRight: 0.0,
          viewInsetsBottom: 0.0,
          systemGestureInsetsLeft: 20.0,
          systemGestureInsetsTop: 0.0,
          systemGestureInsetsRight: 20.0,
          systemGestureInsetsBottom: 12.0,
          textScaleFactor: 1.35,
          orientation: 1, // landscape
          textDirection: 0, // RTL
        );
        final encoded = NativeEnvironmentCodec.encode(updatedSnapshot);
        mockBindings.dispatchNativeEvent(
          0,
          '__natively_environment__',
          encoded,
        );

        expect(session.currentMediaQueryData.size, const Size(844, 390));
        expect(
          session.currentMediaQueryData.orientation,
          Orientation.landscape,
        );
        expect(session.currentTextDirection, TextDirection.rtl);
        expect(session.currentMediaQueryData.textScaleFactor, 1.35);
        expect(
          session.currentMediaQueryData.systemGestureInsets,
          const EdgeInsets.fromLTRB(20, 0, 20, 12),
        );
        expect(
          session.rootElement.layoutNode.constraints,
          BoxConstraints.tight(const Size(844, 390)),
        );
      },
    );

    test(
      'viewport change updates root constraints and marks geometry changed without recreating native root',
      () {
        final mockBindings = _MockBindings();
        final fakeAdapter = _FakeAdapter();
        setBootstrapTestOverrides(bindings: mockBindings, adapter: fakeAdapter);

        runApp(const _TestWidget(title: 'ResizeTest'));
        final session = activeSessionForTesting!;
        expect(mockBindings.applyCount, 1);

        const resizedSnapshot = NativeEnvironmentSnapshot(
          logicalWidth: 500.0,
          logicalHeight: 900.0,
          devicePixelRatio: 2.0,
          paddingLeft: 0,
          paddingTop: 24,
          paddingRight: 0,
          paddingBottom: 16,
          viewPaddingLeft: 0,
          viewPaddingTop: 24,
          viewPaddingRight: 0,
          viewPaddingBottom: 16,
          viewInsetsLeft: 0,
          viewInsetsTop: 0,
          viewInsetsRight: 0,
          viewInsetsBottom: 0,
          orientation: 0,
          textDirection: 1,
        );
        final encoded = NativeEnvironmentCodec.encode(resizedSnapshot);
        mockBindings.dispatchNativeEvent(
          0,
          '__natively_environment__',
          encoded,
        );

        final initialRoot = session.rootElement;
        expect(
          session.rootElement.layoutNode.constraints,
          BoxConstraints.tight(const Size(500, 900)),
        );
        expect(identical(session.rootElement, initialRoot), isTrue);

        fakeAdapter.drain();
        expect(mockBindings.applyCount, 2);
      },
    );

    test(
      'full end-to-end environment update: native event -> Dart MediaQuery/Directionality -> SafeArea/Stack layout -> native frame mutation -> retained identity',
      () {
        final mockBindings = _MockBindings();
        final fakeAdapter = _FakeAdapter();
        setBootstrapTestOverrides(bindings: mockBindings, adapter: fakeAdapter);

        // Initial tree in portrait: SafeArea containing Stack with PositionedDirectional
        runApp(
          const SafeArea(
            child: Stack(
              children: [
                PositionedDirectional(
                  start: 10,
                  top: 10,
                  child: SizedBox(width: 80, height: 80, child: Text('Child')),
                ),
              ],
            ),
          ),
        );
        final session = activeSessionForTesting!;
        fakeAdapter.drain();
        expect(mockBindings.applyCount, 1);
        final initialRootElement = session.rootElement;

        // Verify initial portrait state: width 393, height 852, top inset 59
        expect(session.currentMediaQueryData.orientation, Orientation.portrait);
        expect(session.currentMediaQueryData.padding.top, 59.0);

        // Native host transitions to landscape + RTL:
        // Width: 852, Height: 393, Left inset: 59, Top inset: 0, Orientation: 1 (landscape), TextDirection: 0 (RTL)
        const landscapeSnapshot = NativeEnvironmentSnapshot(
          logicalWidth: 852.0,
          logicalHeight: 393.0,
          devicePixelRatio: 3.0,
          paddingLeft: 59.0,
          paddingTop: 0.0,
          paddingRight: 59.0,
          paddingBottom: 21.0,
          viewPaddingLeft: 59.0,
          viewPaddingTop: 0.0,
          viewPaddingRight: 59.0,
          viewPaddingBottom: 21.0,
          viewInsetsLeft: 0.0,
          viewInsetsTop: 0.0,
          viewInsetsRight: 0.0,
          viewInsetsBottom: 0.0,
          orientation: 1, // landscape
          textDirection: 0, // RTL
        );

        // Dispatch through native event transport
        mockBindings.dispatchNativeEvent(
          0,
          '__natively_environment__',
          NativeEnvironmentCodec.encode(landscapeSnapshot),
        );

        // Verify Dart received snapshot and updated environment state
        expect(
          session.currentMediaQueryData.orientation,
          Orientation.landscape,
        );
        expect(session.currentTextDirection, TextDirection.rtl);
        expect(session.currentMediaQueryData.size, const Size(852, 393));

        // Drain scheduler to apply layout updates and emit native mutation batch
        fakeAdapter.drain();

        // Verify native root identity was retained
        expect(identical(session.rootElement, initialRootElement), isTrue);
        // Verify mutations were emitted to native host
        expect(mockBindings.applyCount, 2);
      },
    );

    test('malformed environment transport payload is safely ignored', () {
      final mockBindings = _MockBindings();
      final fakeAdapter = _FakeAdapter();
      setBootstrapTestOverrides(bindings: mockBindings, adapter: fakeAdapter);

      runApp(const _TestWidget(title: 'MalformedTest'));
      final session = activeSessionForTesting!;
      final initialData = session.currentMediaQueryData;

      // Truncated payload.
      mockBindings.dispatchNativeEvent(
        0,
        '__natively_environment__',
        Uint8List(50),
      );
      expect(session.currentMediaQueryData, initialData);

      // Invalid magic bytes.
      final badMagic = Uint8List(NativeEnvironmentCodec.packetSize);
      badMagic[0] = 0xFF;
      mockBindings.dispatchNativeEvent(0, '__natively_environment__', badMagic);
      expect(session.currentMediaQueryData, initialData);
    });

    test('unchanged environment snapshot does not trigger redundant flush', () {
      final mockBindings = _MockBindings();
      final fakeAdapter = _FakeAdapter();
      setBootstrapTestOverrides(bindings: mockBindings, adapter: fakeAdapter);

      runApp(const _TestWidget(title: 'DedupeTest'));
      final session = activeSessionForTesting!;
      final initialData = session.currentMediaQueryData;
      final initialDir = session.currentTextDirection;

      // Drain any callbacks scheduled during startup.
      fakeAdapter.drain();

      // Calling updateEnvironment with identical data should no-op.
      session.updateEnvironment(initialData, initialDir);
      expect(fakeAdapter.scheduled, isEmpty);
    });

    test(
      'bootstrap throws StateError when native host environment is missing',
      () {
        final mockBindings = _MockBindings()..testEnvironment = null;
        final fakeAdapter = _FakeAdapter();
        setBootstrapTestOverrides(bindings: mockBindings, adapter: fakeAdapter);

        expect(
          () => runApp(const _TestWidget(title: 'MissingEnv')),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              contains('Failed to obtain native environment snapshot'),
            ),
          ),
        );
      },
    );

    test(
      'runtime environment update rejects zero viewport before mutating session state',
      () {
        final mockBindings = _MockBindings();
        final fakeAdapter = _FakeAdapter();
        setBootstrapTestOverrides(bindings: mockBindings, adapter: fakeAdapter);

        runApp(const _TestWidget(title: 'RuntimeZeroViewport'));
        final session = activeSessionForTesting!;
        final before = session.currentMediaQueryData;

        expect(
          () => session.updateEnvironment(
            before.copyWith(size: const Size(0, 852)),
            session.currentTextDirection,
          ),
          throwsStateError,
        );
        expect(session.currentMediaQueryData, before);
      },
    );

    test(
      'bootstrap throws StateError when native viewport dimensions are non-positive',
      () {
        final mockBindings = _MockBindings()
          ..testEnvironment = const NativeEnvironmentSnapshot(
            logicalWidth: 0.0,
            logicalHeight: 800.0,
            devicePixelRatio: 2.0,
            paddingLeft: 0,
            paddingTop: 0,
            paddingRight: 0,
            paddingBottom: 0,
            viewPaddingLeft: 0,
            viewPaddingTop: 0,
            viewPaddingRight: 0,
            viewPaddingBottom: 0,
            viewInsetsLeft: 0,
            viewInsetsTop: 0,
            viewInsetsRight: 0,
            viewInsetsBottom: 0,
            orientation: 0,
            textDirection: 1,
          );
        final fakeAdapter = _FakeAdapter();
        setBootstrapTestOverrides(bindings: mockBindings, adapter: fakeAdapter);

        expect(
          () => runApp(const _TestWidget(title: 'ZeroWidthEnv')),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              contains('Invalid native viewport dimensions'),
            ),
          ),
        );
      },
    );
  });
}
