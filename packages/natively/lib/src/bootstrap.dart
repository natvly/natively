import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_ffi/natively_ffi.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_runtime/natively_runtime.dart';
import 'package:natively_widgets/natively_widgets.dart';

import 'hot_restart_stub.dart' if (dart.library.ui) 'hot_restart_real.dart';

/// Default initial viewport size for the root layout container.
const Size defaultInitialViewportSize = Size(200.0, 120.0);

/// Signature for reporting instrumentation metrics (commits, materialized nodes).
typedef MetricsReportFn = void Function(int commits, int materialized);

/// Active application session state.
NativelySession? _activeSession;
bool _bootstrapping = false;

/// Test override hook to inject mock bindings or custom adapters in tests.
NativelyFfiBindings? _testBindingsOverride;
RuntimeAdapter? _testAdapterOverride;
Size? _testViewportSizeOverride;

/// For testing only: injects mock bindings and adapter.
void setBootstrapTestOverrides({
  NativelyFfiBindings? bindings,
  RuntimeAdapter? adapter,
  Size? viewportSize,
}) {
  _testBindingsOverride = bindings;
  _testAdapterOverride = adapter;
  _testViewportSizeOverride = viewportSize;
}

/// For testing only: clears test overrides.
void clearBootstrapTestOverrides() {
  _testBindingsOverride = null;
  _testAdapterOverride = null;
  _testViewportSizeOverride = null;
}

/// For testing only: returns the current active session.
NativelySession? get activeSessionForTesting => _activeSession;

/// Canonical default runtime adapter using timers and Flutter Zero lifecycle hooks.
class DefaultRuntimeAdapter implements RuntimeAdapter {
  DefaultRuntimeAdapter({required this.runsOnPlatformThread});

  @override
  final bool runsOnPlatformThread;

  @override
  void schedule(void Function() callback) {
    Timer.run(callback);
  }

  @override
  void installLifecycleHooks({
    required void Function() reassemble,
    required void Function() restart,
  }) {
    if (!registerPlatformHotRestart(restart)) {
      throw UnsupportedError(
        'The pinned Flutter Zero hot restart hook is required.',
      );
    }
    _restart = restart;
    if (!_extensionInstalled) {
      developer.registerExtension('ext.flutter.reassemble', (
        _,
        parameters,
      ) async {
        _reassemble?.call();
        return developer.ServiceExtensionResponse.result('{}');
      });
      _extensionInstalled = true;
    }
    _reassemble = reassemble;
  }

  static bool _extensionInstalled = false;
  static void Function()? _reassemble;
  void Function()? _restart;

  void removeLifecycleHooks() {
    final restart = _restart;
    if (restart != null) unregisterPlatformHotRestart(restart);
    _restart = null;
    _reassemble = null;
  }
}

/// Encapsulates an active application runtime session.
class NativelySession {
  NativelySession({
    required this.bindings,
    required this.consumer,
    required this.engine,
    required this.layoutOwner,
    required this.rootElement,
    required this.runtimeSession,
    required this.eventBridge,
    this.reportMetrics,
  });

  final NativelyFfiBindings bindings;
  final FfiMutationConsumer consumer;
  final NativelyEngine engine;
  final LayoutOwner layoutOwner;
  final NativeControlRootElement rootElement;
  final RuntimeSession runtimeSession;
  final FfiEventBridge eventBridge;
  final MetricsReportFn? reportMetrics;
  bool _isClosed = false;

  bool get isClosed => _isClosed;

  /// Deterministically updates the root widget for repeated [runApp] calls.
  void updateRoot(Widget newApp) {
    if (_isClosed) return;
    rootElement.update(NativeControlRoot(child: newApp));
    rootElement.markNeedsBuild();
    runtimeSession.requestFlush();
  }

  /// Closes the session and resets native host and engine state.
  void close() {
    if (_isClosed) return;
    _isClosed = true;
    if (identical(_activeSession, this)) _activeSession = null;
    runtimeSession.close();
  }
}

/// Canonical Natively application entry point.
///
/// Owns or initialises everything necessary to execute a Natively application
/// on iOS and Android:
/// - Resolves the platform C ABI host bindings.
/// - Validates ABI protocol version and host readiness.
/// - Establishes the canonical engine, layout owner, and mutation consumer.
/// - Mounts the root element under [NativeControlRoot].
/// - Wires native event dispatching and deferred frame scheduling.
/// - Mounts the content root into the platform container.
/// - Handles repeated calls, hot reload, hot restart, and teardown deterministically.
void runApp(Widget app) {
  if (_bootstrapping) throw StateError('runApp cannot reenter bootstrap.');
  final active = _activeSession;
  if (active != null && active.bindings.isMainThread?.call() != true) {
    throw StateError('runApp requires platform-thread execution.');
  }
  _bootstrapping = true;
  try {
    _runApp(app);
  } finally {
    _bootstrapping = false;
  }
}

void _runApp(Widget app) {
  // 1. If an active session already exists, update the root widget deterministically.
  if (_activeSession != null && !_activeSession!._isClosed) {
    _activeSession!.updateRoot(app);
    return;
  }

  // 2. Resolve bindings: use test override if supplied, else platform bindings.
  if (_testBindingsOverride == null && !Platform.isIOS && !Platform.isAndroid) {
    throw UnsupportedError(
      'Unsupported target platform: ${Platform.operatingSystem}. '
      'Natively currently supports iOS and Android.',
    );
  }

  final bindings = _testBindingsOverride ?? NativelyFfiBindings.fromPlatform();
  final isMainThread = bindings.isMainThread?.call() ?? false;
  final adapter =
      _testAdapterOverride ??
      DefaultRuntimeAdapter(runsOnPlatformThread: isMainThread);
  if (!isMainThread || !adapter.runsOnPlatformThread) {
    throw StateError('The native runtime requires platform-thread execution.');
  }
  final reportMetrics = bindings.reportMetrics;

  // 3. Negotiate ABI protocol version.
  final version = bindings.abiVersion();
  if (version != 1) {
    throw StateError('Unsupported host ABI version: $version (expected: 1)');
  }

  // 4. Verify host readiness if host supports readiness reporting.
  if (bindings.isHostReady?.call() != 1) {
    throw StateError(
      'Native host is not ready for mutations. Root view must be attached.',
    );
  }

  // 5. Reset host state before initial mount.
  bindings.reset();

  // 6. Assemble engine and layout pipeline.
  final consumer = FfiMutationConsumer(bindings: bindings);
  final layoutOwner = LayoutOwner();
  final engine = NativelyEngine(consumer: consumer, layoutOwner: layoutOwner);

  // 7. Mount root element.
  final root = NativeControlRoot(child: app).createElement();
  engine.rootElement = root;
  FfiEventBridge? pendingBridge;
  RuntimeSession? pendingRuntime;
  var mounted = false;
  try {
    mounted = true;
    root.mount(null, null);
    root.layoutNode.attach(layoutOwner);

    final viewportSize =
        _testViewportSizeOverride ?? defaultInitialViewportSize;
    root.layoutNode.layout(BoxConstraints.tight(viewportSize));

    engine.materializer = DelegateNativeTreeMaterializer(
      root.materialise,
      hasPendingNativeChanges: () => root.hasPendingNativeChanges,
      materialiseIncrementalCallback: (_, previous) {
        final snapshot = root.materialiseIncremental(previous);
        return NativeMaterializationResult(
          snapshot: snapshot,
          changeSet: root.changeSet,
          materializedNodeCount: root.materializedNodeCount,
        );
      },
    );

    // 8. Wire runtime session and event bridge.
    late final RuntimeSession runtimeSession;

    final eventBridge = pendingBridge = FfiEventBridge(
      bindings: bindings,
      onEvent: (descriptor, [payload]) {
        engine.registerEventCallback(
          descriptor,
          (payload) => root.dispatchEvent(descriptor, payload),
        );
        engine.dispatchEvent(descriptor, payload);
        runtimeSession.requestFlush();
      },
    );

    void teardown(Element element) {
      element.deactivate();
      element.visitChildren(teardown);
      element.unmount();
    }

    void reassemble(Element element) {
      element.markNeedsBuild();
      element.visitChildren(reassemble);
    }

    void afterFlush() {
      reportMetrics?.call(consumer.commitCallCount, root.materializedNodeCount);
    }

    runtimeSession = pendingRuntime = RuntimeSession(
      adapter: adapter,
      engine: engine,
      reassembleTree: () => reassemble(root),
      disposeTree: () {
        final active = _activeSession;
        if (active?.runtimeSession == runtimeSession) {
          active!._isClosed = true;
          _activeSession = null;
        }
        teardown(root);
      },
      closeEvents: () {
        // Lifecycle hooks and the FFI event bridge are independently owned
        // teardown resources. Always attempt both so a lifecycle cleanup
        // failure cannot leave a callable native event dispatcher installed.
        final failures = <Object>[];
        if (adapter is DefaultRuntimeAdapter) {
          try {
            adapter.removeLifecycleHooks();
          } catch (error) {
            failures.add(error);
          }
        }
        try {
          eventBridge.close();
        } catch (error) {
          failures.add(error);
        }
        if (failures.isNotEmpty) {
          throw StateError(
            'Bootstrap event teardown failed: ${failures.join('; ')}',
          );
        }
      },
      resetHost: bindings.reset,
      afterFlush: afterFlush,
    );

    final session = NativelySession(
      bindings: bindings,
      consumer: consumer,
      engine: engine,
      layoutOwner: layoutOwner,
      rootElement: root,
      runtimeSession: runtimeSession,
      eventBridge: eventBridge,
      reportMetrics: reportMetrics,
    );

    // 9. Start runtime session and perform initial mutation commit.
    runtimeSession.start();
    runtimeSession.requestFlush();
    engine.flush();

    // 10. Mount content root on native host.
    final mountResult = bindings.mountContentRoot(root.nativeId.value);
    if (mountResult != 0) {
      throw StateError(
        'Content mount failed for node ${root.nativeId.value} with error code $mountResult',
      );
    }

    afterFlush();
    _activeSession = session;
  } catch (_) {
    if (pendingRuntime != null) {
      pendingRuntime.close();
    } else {
      pendingBridge?.close();
      if (mounted) {
        void dispose(Element element) {
          element.deactivate();
          element.visitChildren(dispose);
          element.unmount();
        }

        dispose(root);
      }
      engine.reset();
      bindings.reset();
    }
    rethrow;
  }
}
