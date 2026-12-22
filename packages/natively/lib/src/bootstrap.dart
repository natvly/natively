import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'dart:typed_data';

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_ffi/natively_ffi.dart';
import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart'
    show
        NativeChangeSet,
        NativeMutation,
        NativeNavigationEvent,
        NativeNode,
        NativeNodeId,
        NativePublicationIdentity,
        NativeValue,
        MutationBatch,
        PublicationStageMutation,
        PublicationPublishMutation,
        SetPropertyMutation;
import 'package:natively_runtime/natively_runtime.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/natively_widgets.dart' as native_environment;

import 'ffi_measurement_service.dart';
import 'hot_restart_stub.dart' if (dart.library.ui) 'hot_restart_real.dart';
import 'system_color_schemes.dart';

String _nativeCommitAdvice(NativelyHostException error, Widget? owner) {
  final status = NativeHostErrorCode.tryFromCode(error.errorCode);
  return switch (status) {
    NativeHostErrorCode.errorInvalidNavigation when owner is AppBar =>
      'AppBar has no Navigator ancestor. On iOS, AppBar needs a page '
          'whose navigation controller can display the bar.\n'
          'If App builds your Scaffold, use runApp(const NativeApp(home: App())); '
          'or move the Scaffold into an existing Navigator page.',
    NativeHostErrorCode.errorInvalidNavigation =>
      'The host rejected a navigation update. Check that the affected page '
          'or dialog belongs to the intended Navigator. If this repeats, report '
          'the route and the navigation steps that triggered it.',
    NativeHostErrorCode.errorPublicationScopeMismatch =>
      'The update crossed a native content boundary. If this happened after '
          'hot reload, try a hot restart. If it repeats, report the widget tree '
          'before and after the change.',
    NativeHostErrorCode.errorInvalidGeometry =>
      'Check the affected layout for infinite or negative dimensions and '
          'non-finite positions. Include the parent constraints in a bug report.',
    NativeHostErrorCode.errorUnsupportedVersion ||
    NativeHostErrorCode.errorUnsupportedViewType ||
    NativeHostErrorCode.errorNavigationUnavailable ||
    NativeHostErrorCode.errorPublicationPlatformUnavailable =>
      'Check that the app packages and native SDK versions match. Run '
          'natively pub get and rebuild the app after updating the native SDK.',
    _ =>
      'The native host could not apply the widget update. If this repeats, '
          'report the triggering action, platform, natively --version output '
          'and the full error below.',
  };
}

/// Signature for reporting instrumentation metrics (commits, materialized nodes).
typedef MetricsReportFn = void Function(int commits, int materialized);

/// Active application session state.
NativelySession? _activeSession;
bool _bootstrapping = false;

/// Test override hook to inject mock bindings or custom adapters in tests.
NativelyFfiBindings? _testBindingsOverride;
RuntimeAdapter? _testAdapterOverride;
Size? _testViewportSizeOverride;
IntrinsicMeasurementService? _testMeasurementServiceOverride;
NativeEnvironmentSnapshot? _testEnvironmentSnapshotOverride;
ClipboardPlatformService? _testClipboardServiceOverride;
IngressBridgeBindings? _testIngressBridgeOverride;
AppLinkConfiguration? _testLinkConfigurationOverride;

/// Test-only transport functions for the existing native ingress bridge.
typedef IngressBridgeBindings = ({
  NativeIngressDelivery? Function() readInitial,
  NativeIngressDelivery? Function() readNext,
  void Function(void Function()) bind,
  void Function(NativeIngressDelivery) acknowledge,
  void Function() close,
});

/// For testing only: injects mock bindings and adapter.
void setBootstrapTestOverrides({
  NativelyFfiBindings? bindings,
  RuntimeAdapter? adapter,
  Size? viewportSize,
  IntrinsicMeasurementService? measurementService,
  NativeEnvironmentSnapshot? environmentSnapshot,
  ClipboardPlatformService? clipboardService,
  IngressBridgeBindings? ingressBridge,
  AppLinkConfiguration? linkConfiguration,
}) {
  _testBindingsOverride = bindings;
  _testAdapterOverride = adapter;
  _testViewportSizeOverride = viewportSize;
  _testMeasurementServiceOverride = measurementService;
  _testEnvironmentSnapshotOverride = environmentSnapshot;
  _testClipboardServiceOverride = clipboardService;
  _testIngressBridgeOverride = ingressBridge;
  _testLinkConfigurationOverride = linkConfiguration;
}

/// For testing only: clears test overrides.
void clearBootstrapTestOverrides() {
  _testBindingsOverride = null;
  _testAdapterOverride = null;
  _testViewportSizeOverride = null;
  _testMeasurementServiceOverride = null;
  _testEnvironmentSnapshotOverride = null;
  _testClipboardServiceOverride = null;
  _testIngressBridgeOverride = null;
  _testLinkConfigurationOverride = null;
  Clipboard.reset();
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

String? _describeDebugWidgetCreation(Widget widget) {
  String? source;
  assert(() {
    try {
      final location = readWidgetCreationLocation(widget);
      if (location != null) {
        source =
            '${objectRuntimeType(widget, 'Widget')} at '
            '${location.file}:${location.line}:${location.column}';
      }
    } catch (_) {
      // Missing optional creation metadata must preserve the primary report.
    }
    return true;
  }());
  return source;
}

/// Internal root scope injecting [Directionality] and [MediaQuery] around the user application.
class _NativelyRootScope extends StatelessWidget {
  const _NativelyRootScope({
    required this.child,
    required this.mediaQueryData,
    required this.textDirection,
    required this.animationClock,
    this.systemColors,
    this.ingress,
  });

  final Widget child;
  final MediaQueryData mediaQueryData;
  final TextDirection textDirection;
  final ImplicitAnimationClock animationClock;
  final SystemColorSchemes? systemColors;
  final _AppLinkIngress? ingress;

  @override
  Widget build(BuildContext context) {
    final app = ingress == null
        ? child
        : NavigationIngressScope(
            initialLocation: ingress!.initialLocation,
            initialError: ingress!.initialError,
            initialErrorStack: ingress!.initialErrorStack,
            onRootReady: ingress!.onRootReady,
            child: child,
          );
    return Directionality(
      textDirection: textDirection,
      child: MediaQuery(
        data: mediaQueryData,

        child: ImplicitAnimationClockScope(
          clock: animationClock,

          child: SystemColorScope(systemColors, child: app),
        ),
      ),
    );
  }
}

/// Session-owned ingress delivery. Native retains URI identity; the existing
/// root Navigator alone resolves policy and commits routes.
class _AppLinkIngress {
  _AppLinkIngress(this.bridge, this.configuration, this.errorZone) {
    try {
      initialDelivery = bridge.readInitial();
    } on FormatException catch (error, stack) {
      // A native rejection has no delivery identity to acknowledge. Keep the
      // startup route empty and report through the framework error observer.
      initialError = error;
      initialErrorStack = stack;
      return;
    }
    final original = initialDelivery;
    if (original != null) {
      try {
        initialLocation = configuration.map(original.originalUri);
      } catch (error, stack) {
        initialError = error;
        initialErrorStack = stack;
      }
    }
  }

  final IngressBridgeBindings bridge;
  final AppLinkConfiguration configuration;
  final Zone errorZone;

  NativeIngressDelivery? initialDelivery;
  Uri? initialLocation;
  Object? initialError;
  StackTrace? initialErrorStack;
  NavigatorState? _root;
  bool _closed = false;
  bool _drainScheduled = false;
  final Map<int, int> _highestAcceptedSequenceByHost = {};

  void onRootReady(NavigatorState navigator, Future<void> startup) {
    if (_closed || _root != null) return;
    _root = navigator;

    final cold = initialDelivery;
    if (cold != null) {
      bridge.acknowledge(cold);
      _remember(cold);
      initialDelivery = null;
      initialLocation = null;
      initialError = null;
      initialErrorStack = null;
    }

    bridge.bind(_scheduleDrain);
    _scheduleDrain();
    unawaited(
      startup.then<void>(
        (_) {},
        onError: (Object error, StackTrace stack) => _report(error, stack),
      ),
    );
  }

  void _scheduleDrain() {
    if (_closed || _drainScheduled) return;
    _drainScheduled = true;
    scheduleMicrotask(() {
      _drainScheduled = false;
      if (_closed) return;
      try {
        _drain();
      } catch (error, stack) {
        _report(error, stack);
      }
    });
  }

  void _drain() {
    final navigator = _root;
    if (navigator == null) return;

    while (!_closed) {
      final delivery = bridge.readNext();
      if (delivery == null) return;

      try {
        if (_alreadyAccepted(delivery)) continue;
        _remember(delivery);
        final location = configuration.map(delivery.originalUri);
        final operation = navigator.goPath(location.toString());
        unawaited(
          operation.then<void>(
            (_) {},
            onError: (Object error, StackTrace stack) => _report(error, stack),
          ),
        );
      } catch (error, stack) {
        _report(error, stack);
      } finally {
        bridge.acknowledge(delivery);
      }
    }
  }

  bool _alreadyAccepted(NativeIngressDelivery delivery) {
    final highest = _highestAcceptedSequenceByHost[delivery.hostIncarnation];
    return highest != null && delivery.sequence <= highest;
  }

  void _remember(NativeIngressDelivery delivery) {
    // The native store reads pending deliveries in sequence order for each
    // host. A replay may be acknowledged again, but cannot resolve twice.
    _highestAcceptedSequenceByHost[delivery.hostIncarnation] =
        delivery.sequence;
  }

  void _report(Object error, StackTrace stack) {
    if (isReportedNavigationFailure(error)) return;
    if (error is NavigationFailure &&
        error.message == 'Router intent was superseded') {
      return;
    }
    reportFrameworkError('app link handling', error, stack, zone: errorZone);
  }

  void close() {
    if (_closed) return;
    _closed = true;
    _root = null;
    bridge.close();
  }
}

/// Converts native application metrics using the shared widget-side mapping.
MediaQueryData snapshotToMediaQueryData(NativeEnvironmentSnapshot snapshot) =>
    native_environment.snapshotToMediaQueryData(snapshot);

/// Encapsulates an active application runtime session.
class NativelySession {
  NativelySession._({
    required this.bindings,
    required this.consumer,
    required this.engine,
    required this.layoutOwner,
    required this.rootElement,
    required this.runtimeSession,
    required this.eventBridge,
    required this.measurementService,
    required this._errorZone,
    required this._animationClock,
    this._queryButtonContext,
    this._ingress,
    required Widget initialApp,
    required MediaQueryData initialMediaQuery,
    required TextDirection initialTextDirection,
    required Size initialViewportSize,
    required String? initialSystemColors,
    this.measurementCache,
    this.reportMetrics,
  }) : _currentApp = initialApp,
       _currentMediaQueryData = initialMediaQuery,
       _currentTextDirection = initialTextDirection,
       _systemColorsPayload = initialSystemColors,
       _systemColors = decodeSystemColorSchemes(initialSystemColors),
       _viewportSize = initialViewportSize;

  final NativelyFfiBindings bindings;
  final FfiMutationConsumer consumer;
  final NativelyEngine engine;
  final LayoutOwner layoutOwner;
  final NativeControlRootElement rootElement;
  final RuntimeSession runtimeSession;
  final FfiEventBridge eventBridge;
  final IntrinsicMeasurementService measurementService;
  final _AppLinkIngress? _ingress;
  final MeasurementCache? measurementCache;
  final MetricsReportFn? reportMetrics;
  final Zone _errorZone;
  final ImplicitAnimationClock _animationClock;
  final ConfiguredButtonMeasurementContext Function()? _queryButtonContext;
  bool _isClosed = false;

  Widget _currentApp;
  bool _rootConfigurationPending = false;
  bool _configuringRoot = false;
  MediaQueryData _currentMediaQueryData;
  TextDirection _currentTextDirection;
  String? _systemColorsPayload;
  SystemColorSchemes? _systemColors;
  Size _viewportSize;

  bool get isClosed => _isClosed;

  /// The active environment metrics configured for the root scope.
  MediaQueryData get currentMediaQueryData => _currentMediaQueryData;

  /// The active default text direction configured for the root scope.
  TextDirection get currentTextDirection => _currentTextDirection;

  bool _refreshConfiguredButtonContext() {
    final query = _queryButtonContext;
    if (query == null) return true;

    try {
      final context = query();
      context.validate();
      rootElement.updateMeasurementContext(context);
      return true;
    } catch (error, stack) {
      rootElement.updateMeasurementContext(null);
      reportFrameworkError(
        'refresh of native button context',
        error,
        stack,
        zone: _errorZone,
      );
      return false;
    }
  }

  /// Submits the next root widget to the ordinary framework frame.
  void updateRoot(Widget newApp) {
    if (_isClosed) return;
    final previousApp = _currentApp;
    final hadPendingConfiguration = _rootConfigurationPending;
    _currentApp = newApp;
    _rootConfigurationPending = true;
    try {
      runtimeSession.requestFlush();
    } catch (_) {
      _currentApp = previousApp;
      _rootConfigurationPending = hadPendingConfiguration;
      rethrow;
    }
  }

  void _configurePendingRoot() {
    if (!_rootConfigurationPending) return;
    _rootConfigurationPending = false;

    final app = _currentApp;
    final data = _currentMediaQueryData;
    final direction = _currentTextDirection;
    final viewport = _viewportSize;
    _configuringRoot = true;
    try {
      final query = _queryButtonContext;
      if (query != null) {
        try {
          rootElement.updateMeasurementContext(query());
        } catch (_) {
          rootElement.updateMeasurementContext(null);
          rethrow;
        }
      }

      rootElement.update(
        NativeControlRoot(
          measurementService: measurementService,
          navigationSessionEpoch: rootElement.navigationSessionEpoch,
          supportsDetachedOrdinaryRemoval:
              rootElement.supportsDetachedOrdinaryRemoval,
          textScaleFactor: data.textScaleFactor,
          supportsSectionHeading: rootElement.supportsSectionHeading,
          listTileVersion: rootElement.listTileVersion,
          supportsGroupedListAppBar: rootElement.supportsGroupedListAppBar,
          supportsSearchScrollPolicy: rootElement.supportsSearchScrollPolicy,
          supportsOrdinaryScrollIndicatorInset:
              rootElement.supportsOrdinaryScrollIndicatorInset,
          supportsIOSContentInsetAdjustmentBehavior:
              rootElement.supportsIOSContentInsetAdjustmentBehavior,
          supportsGroupedListScrollIndicator:
              rootElement.supportsGroupedListScrollIndicator,
          switchVersion: rootElement.switchVersion,
          sliderVersion: rootElement.sliderVersion,
          linearProgressVersion: rootElement.linearProgressVersion,
          segmentedButtonVersion: rootElement.segmentedButtonVersion,
          refreshIndicatorVersion: rootElement.refreshIndicatorVersion,
          timePickerVersion: rootElement.timePickerVersion,
          datePickerVersion: rootElement.datePickerVersion,
          floatingDialogVersion: rootElement.floatingDialogVersion,
          stockDialogVersion: rootElement.stockDialogVersion,
          colorSnapshotService: rootElement.colorSnapshotService,

          child: _NativelyRootScope(
            mediaQueryData: data,
            textDirection: direction,
            animationClock: _animationClock,
            systemColors: _systemColors,
            ingress: _ingress,
            child: app,
          ),
        ),
      );
      rootElement.markNeedsBuild();
      layoutOwner.stageRootConstraints(BoxConstraints.tight(viewport));
    } finally {
      _configuringRoot = false;
    }
  }

  void _requestFlushForRootInvalidation() {
    // The active configuration frame already drains the work it creates.
    // An explicit new configuration requests a separate frame directly.
    if (!_configuringRoot) runtimeSession.requestFlush();
  }

  /// Updates the root environment without application restart.
  void updateEnvironment(MediaQueryData data, TextDirection direction) {
    if (_isClosed) return;
    final newSize = data.size;
    if (!newSize.width.isFinite ||
        !newSize.height.isFinite ||
        newSize.width <= 0 ||
        newSize.height <= 0) {
      throw StateError(
        'Invalid environment viewport dimensions: ${newSize.width}x${newSize.height}. '
        'Runtime environment updates must keep both dimensions strictly positive.',
      );
    }
    if (!data.devicePixelRatio.isFinite || data.devicePixelRatio <= 0) {
      throw StateError(
        'Invalid environment devicePixelRatio: ${data.devicePixelRatio}.',
      );
    }
    if (!data.textScaleFactor.isFinite || data.textScaleFactor <= 0) {
      throw StateError(
        'Invalid environment textScaleFactor: ${data.textScaleFactor}.',
      );
    }
    final palette = bindings.querySystemColorSchemes();
    final currentColors = palette == _systemColorsPayload
        ? _systemColors
        : decodeSystemColorSchemes(palette);
    _systemColorsPayload = palette;
    if (_currentMediaQueryData == data &&
        _currentTextDirection == direction &&
        _systemColors == currentColors) {
      final previousContext = rootElement.measurementContext;
      if (!_rootConfigurationPending &&
          !_configuringRoot &&
          _refreshConfiguredButtonContext() &&
          previousContext != rootElement.measurementContext) {
        if (rootElement.buildFailed) _rootConfigurationPending = true;
        runtimeSession.requestFlush();
      }
      return;
    }
    _currentMediaQueryData = data;
    _currentTextDirection = direction;
    _systemColors = currentColors;
    _viewportSize = newSize;
    _rootConfigurationPending = true;
    runtimeSession.requestFlush();
  }

  /// For testing only: injects an environment update without app restart.
  void updateEnvironmentForTesting(NativeEnvironmentSnapshot snapshot) {
    updateEnvironment(
      snapshotToMediaQueryData(snapshot),
      snapshot.textDirection == 0 ? TextDirection.rtl : TextDirection.ltr,
    );
  }

  /// Closes the session and resets native host and engine state.
  void close() {
    _isClosed = true;
    _ingress?.close();
    measurementCache?.clear();
    Clipboard.reset();
    runtimeSession.close();
    rootElement.updateMeasurementContext(null);
    if (identical(_activeSession, this)) _activeSession = null;
  }
}

/// Canonical Natively application entry point.
///
/// Call from the platform UI thread in a generated iOS or Android application.
/// Host admission failures throw synchronously. Application configuration,
/// build, layout and native commit run in the managed frame after this call;
/// returning does not mean the first screen has been attached.
///
/// Repeated calls reuse the active session and update its root. The latest
/// unconsumed configuration wins. Compatible State and native identity survive
/// updates and hot reload; hot restart resets the application and native host.
/// Native Swift/Kotlin changes require a native rebuild.
///
/// Managed framework failures are reported through the default diagnostic and
/// [setFrameworkErrorObserver], rather than the Dart uncaught-error channel.
/// A failed application frame preserves the committed projection; corrected
/// input can recover in the same session. This does not intercept independent
/// application errors or errors thrown synchronously to the caller.
///
/// Owns or initialises everything necessary to execute a Natively application
/// on iOS and Android:
/// - Resolves the platform C ABI host bindings.
/// - Validates ABI protocol version and host readiness.
/// - Establishes the canonical engine, layout owner, and mutation consumer.
/// - Schedules the application tree under [NativeControlRoot].
/// - Wires native event dispatching and deferred frame scheduling.
/// - Attaches the native content root after the first successful app frame.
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

  // Finish a failed teardown before allowing another application to mount.
  _activeSession?.close();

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
  if (version != nativelyWireAbiVersion) {
    throw StateError(
      'Unsupported host ABI version: $version '
      '(expected: $nativelyWireAbiVersion)',
    );
  }

  if (bindings.supportsScopedRetirement?.call() != 1) {
    throw StateError(
      'Native host ABI v4 lacks scoped Navigator retirement support. '
      'Rebuild the native host with its matching Natively source distribution.',
    );
  }

  if (bindings.supportsZeroEditNavigation?.call() != 1) {
    throw StateError(
      'Native host lacks zero-edit navigation transaction support. '
      'Rebuild the native host with its matching Natively source distribution.',
    );
  }

  // 4. Verify host readiness if host supports readiness reporting.
  if (bindings.isHostReady?.call() != 1) {
    throw StateError(
      'Native host is not ready for mutations. Root view must be attached.',
    );
  }

  // 5. Reset host state before initial mount.
  var lastNativeEpoch = bindings.navigationEpoch();
  void resetHost() {
    bindings.reset();
    final nextEpoch = bindings.navigationEpoch();
    if (nextEpoch <= 0 || nextEpoch <= lastNativeEpoch) {
      throw StateError(
        'Native reset did not publish a fresh navigation epoch.',
      );
    }
    lastNativeEpoch = nextEpoch;
  }

  resetHost();
  final navigationEpoch = lastNativeEpoch;
  if (_testBindingsOverride == null) {
    NativelyFfiBindings.enableIosBelowBarPrimaryScrollMetrics(navigationEpoch);
  }

  // The CLI supplies the same validated source used for OS associations.
  const encodedLinks = String.fromEnvironment('NATIVELY_LINKS_BASE64');
  _AppLinkIngress? ingress;
  if (_testIngressBridgeOverride != null) {
    final configuration = _testLinkConfigurationOverride;
    if (configuration == null) {
      throw StateError('Test ingress requires a link configuration.');
    }
    ingress = _AppLinkIngress(
      _testIngressBridgeOverride!,
      configuration,
      Zone.current,
    );
  } else if (encodedLinks.isNotEmpty && _testBindingsOverride == null) {
    final configuration = AppLinkConfiguration.parse(
      utf8.decode(base64.decode(encodedLinks)),
    );
    final nativeBridge = FfiIngressBridge.fromPlatform(navigationEpoch);
    final bridge = (
      readInitial: nativeBridge.readInitial,
      readNext: nativeBridge.readNext,
      bind: nativeBridge.bind,
      acknowledge: nativeBridge.acknowledge,
      close: nativeBridge.close,
    );
    try {
      ingress = _AppLinkIngress(bridge, configuration, Zone.current);
    } catch (_) {
      nativeBridge.close();
      rethrow;
    }
  }

  // 5b. Query initial environment snapshot synchronously from native host.
  final NativeEnvironmentSnapshot? initialEnv =
      _testEnvironmentSnapshotOverride ?? bindings.queryEnvironment();

  final Size viewportSize;
  final MediaQueryData initialMediaQuery;
  final TextDirection initialTextDirection;

  if (initialEnv != null) {
    if (initialEnv.logicalWidth <= 0 || initialEnv.logicalHeight <= 0) {
      throw StateError(
        'Invalid native viewport dimensions: ${initialEnv.logicalWidth}x${initialEnv.logicalHeight}. '
        'Viewport width and height must be strictly positive before the initial frame.',
      );
    }
    viewportSize =
        _testViewportSizeOverride ??
        Size(initialEnv.logicalWidth, initialEnv.logicalHeight);
    initialMediaQuery = snapshotToMediaQueryData(initialEnv);
    initialTextDirection = initialEnv.textDirection == 0
        ? TextDirection.rtl
        : TextDirection.ltr;
  } else if (_testViewportSizeOverride != null) {
    viewportSize = _testViewportSizeOverride!;
    initialMediaQuery = MediaQueryData(
      size: viewportSize,
      devicePixelRatio: 1.0,
    );
    initialTextDirection = TextDirection.ltr;
  } else {
    throw StateError(
      'Failed to obtain native environment snapshot during bootstrap. '
      'The native host must report a valid 192-byte NATE v3 root environment before the initial frame.',
    );
  }

  // 6. Assemble engine, layout pipeline, and measurement service.
  final consumer = FfiMutationConsumer(bindings: bindings);
  final layoutOwner = LayoutOwner();
  final engine = NativelyEngine(consumer: consumer, layoutOwner: layoutOwner);

  final MeasurementCache? measurementCache;
  final IntrinsicMeasurementService measurementService;

  if (_testMeasurementServiceOverride != null) {
    measurementService = _testMeasurementServiceOverride!;
    measurementCache = null;
  } else if (bindings.measureText != null) {
    measurementCache = MeasurementCache();
    final ffiService = FfiMeasurementService(bindings: bindings);
    measurementService = CachedIntrinsicMeasurementService(
      delegate: ffiService,
      cache: measurementCache,
    );
  } else if (_testBindingsOverride != null) {
    final fake = FakeIntrinsicMeasurementService();
    fake.setHandler(
      (req) => MeasurementResult(
        size: Size(req.content.length * 8.0, req.fontSize * 1.2),
      ),
    );
    measurementService = fake;
    measurementCache = null;
  } else {
    measurementCache = null;
    measurementService = const _NoOpMeasurementService();
  }

  // 7. Initialize platform services (Clipboard).
  var clipboardServiceInstalled = false;
  if (_testClipboardServiceOverride != null) {
    Clipboard.instance = _testClipboardServiceOverride!;
    clipboardServiceInstalled = true;
  } else if (bindings.clipboardSetText != null) {
    Clipboard.instance = FfiClipboardService(bindings: bindings);
    clipboardServiceInstalled = true;
  }

  final errorZone = Zone.current;
  final animationClock = ImplicitAnimationClock(
    requestDisplayFrame: bindings.requestRuntimeFrame,
    scheduleTurn: (callback) {
      adapter.schedule(() {
        try {
          callback();
        } catch (error, stack) {
          reportFrameworkError(
            'implicit animation completion',
            error,
            stack,
            zone: errorZone,
          );
        }
      });
    },
  );

  // 8. Mount the infrastructure shell. Only an application frame can commit it.
  final root = NativeControlRoot(
    navigationSessionEpoch: navigationEpoch,
    supportsDetachedOrdinaryRemoval:
        bindings.applyDetachedOrdinaryRemoval != null,
    measurementService: measurementService,
    textScaleFactor: initialMediaQuery.textScaleFactor,
    supportsSectionHeading: bindings.listSectionHeadingVersion?.call() == 1,
    listTileVersion: bindings.listTileVersion?.call() ?? 0,
    supportsGroupedListAppBar: bindings.groupedListAppBarVersion?.call() == 1,
    supportsSearchScrollPolicy: bindings.searchScrollPolicyVersion?.call() == 1,
    supportsOrdinaryScrollIndicatorInset:
        bindings.ordinaryScrollIndicatorVersion?.call() == 1,
    supportsIOSContentInsetAdjustmentBehavior:
        bindings.contentInsetAdjustmentVersion?.call() == 1,
    supportsGroupedListScrollIndicator:
        bindings.groupedListScrollIndicatorVersion?.call() == 1,
    switchVersion: bindings.switchVersion?.call() ?? 0,
    sliderVersion: bindings.sliderVersion?.call() ?? 0,
    linearProgressVersion: bindings.linearProgressVersion?.call() ?? 0,
    segmentedButtonVersion: bindings.segmentedButtonVersion?.call() ?? 0,
    refreshIndicatorVersion: bindings.refreshIndicatorVersion?.call() ?? 0,
    timePickerVersion: bindings.timePickerVersion?.call() ?? 0,
    datePickerVersion: bindings.datePickerVersion?.call() ?? 0,
    floatingDialogVersion: bindings.floatingDialogVersion?.call() ?? 0,
    stockDialogVersion: bindings.stockDialogVersion?.call() ?? 0,
    colorSnapshotService: FfiColorSnapshotService(bindings: bindings),

    child: _NativelyRootScope(
      mediaQueryData: initialMediaQuery,
      textDirection: initialTextDirection,
      animationClock: animationClock,

      child: const SizedBox.shrink(),
    ),
  ).createElement();
  engine.rootElement = root;
  FfiEventBridge? pendingBridge;
  FfiLazyRangeBridge? pendingRangeBridge;
  FfiStandaloneAccessoryLayoutBridge? pendingAccessoryLayoutBridge;
  RuntimeSession? pendingRuntime;
  final pendingPublished =
      <
        NativePublicationIdentity,
        ({
          int revision,
          NativeNode boundary,
          Map<NativeNodeId, NativeNode> candidateNodes,
          Map<NativeNodeId, NativeNode> coupledNodes,
          ({List<NativeNodeId> roots, Map<NativeNodeId, NativeNode> nodes})
          entries,
          Set<NativeNodeId> candidatePresentationRoots,
        })
      >{};
  var mounted = false;
  NativelySession? sessionRef;
  final queryButtonContext = bindings.measurementAbiVersion?.call() == 3
      ? measurementService.queryButtonContext
      : null;
  try {
    mounted = true;
    root.mount(null, null);
    layoutOwner.rootNode = root.layoutNode;

    engine.stageFailedDestinationControls = (previous) {
      final commands = root.stageFailedDestinationControls(previous);
      if (commands.isEmpty) return null;
      return NativeMaterializationResult(
        snapshot: previous,
        additionalMutations: commands,
        promoteSnapshotOnCommit: false,
        onCommitSuccess: root.acknowledgePendingMutations,
        onCommitFailure: root.rollbackPendingMutations,
      );
    };
    engine.blocksFailedLayoutRetry = (node) =>
        root
            .navigationActivityForLayoutFailure(node)
            ?.blocksFailedLayoutRetry
            ?.call() ??
        false;

    engine.materializer = DelegateNativeTreeMaterializer(
      root.materialise,
      hasPendingNativeChanges: () => root.hasPendingNativeChanges,
      materialiseIncrementalCallback: (_, previous) {
        final terminalControl = root.stagePublicationTerminalControl();
        if (terminalControl != null) {
          return NativeMaterializationResult(
            snapshot: previous,
            observedDiffBase: previous,
            preCommitMutations: [terminalControl],
            promoteSnapshotOnCommit: false,
            onCommitSuccess: root.acknowledgePendingMutations,
            onCommitFailure: root.rollbackPendingMutations,
          );
        }

        final observations = root.captureNativeObservations(previous);
        final desired = root.materialiseIncremental(previous);
        final publication = root.resolvePublicationBoundaries(
          previous,
          desired,
        );
        final open = publication?.opens.firstOrNull;
        if (open != null) {
          return NativeMaterializationResult(
            snapshot: previous,
            observedDiffBase: previous,
            preCommitMutations: [open],
            promoteSnapshotOnCommit: false,
            onCommitSuccess: () => root.confirmPublicationOpen(open),
          );
        }

        final retiredAcknowledgements = root
            .stageRetiredNavigationAcknowledgements();
        if (retiredAcknowledgements.isNotEmpty) {
          return NativeMaterializationResult(
            snapshot: previous,
            observedDiffBase: previous,
            additionalMutations: retiredAcknowledgements,
            promoteSnapshotOnCommit: false,
            onCommitSuccess: root.acknowledgePendingMutations,
            onCommitFailure: root.rollbackPendingMutations,
          );
        }

        for (final request
            in publication?.candidates ??
                const <
                  ({
                    NativePublicationIdentity identity,
                    Set<NativeNodeId> candidateIds,
                  })
                >[]) {
          final identity = request.identity;
          if (root.isPublicationCandidateTerminalFor(identity) ||
              root.isPublicationPublishPendingFor(identity)) {
            continue;
          }
          final candidate = root.publicationCandidateSnapshot(
            desired,
            request.candidateIds,
            identity: identity,
          );
          final staged = root.stagedPublicationSnapshotFor(identity);
          final stageDiff = const NativeDiffer().diff(
            previous: staged,
            next: candidate,
          );
          final stageMutations = staged.isEmpty
              ? const <NativeMutation>[]
              : root.stagePublicationMutations(
                  request.candidateIds,
                  deferContentReady: stageDiff.isNotEmpty,
                );
          final requirements = root.currentPublicationRequirements(
            identity: identity,
          );
          final priorRequirements = root.publicationRequirementsFor(identity);
          final requirementsChanged =
              requirements.length != priorRequirements.length ||
              List.generate(
                requirements.length,
                (index) => requirements[index] == priorRequirements[index],
              ).any((equal) => !equal);

          if (!root.hasPublicationStageFor(identity) ||
              root.needsPublicationRestage(identity) ||
              stageDiff.isNotEmpty ||
              stageMutations.isNotEmpty ||
              requirementsChanged) {
            final stage = PublicationStageMutation(
              identity: identity,
              stageRevision: root.nextPublicationStageRevisionFor(identity),
              requiredPresentations: requirements,
              mutations: [...stageDiff.mutations, ...stageMutations],
            );
            return NativeMaterializationResult(
              snapshot: previous,
              observedDiffBase: previous,
              preCommitMutations: [stage],
              promoteSnapshotOnCommit: false,
              onCommitSuccess: () {
                root.confirmPublicationStage(stage, candidate);
                root.acknowledgePendingMutations();
              },
              onCommitFailure: root.rollbackPendingMutations,
            );
          }

          if (root.isPublicationCandidateDrawableFor(identity) &&
              !root.publicationWaitsForRetainedNavigation(identity)) {
            final revision = root.nextPublicationStageRevisionFor(identity) - 1;
            final target = root.publicationScopedSnapshot(
              identity,
              previous,
              desired,
            );
            return NativeMaterializationResult(
              snapshot: target,
              observedDiffBase: previous,
              changeSet: NativeChangeSet.full,
              promoteSnapshotOnCommit: false,
              buildCommitBatch: (canonical) {
                return MutationBatch([
                  PublicationPublishMutation(
                    identity: identity,
                    stageRevision: revision,
                    mutations: canonical.mutations,
                  ),
                ]);
              },
              onCommitSuccess: () {
                root.confirmPublicationPublishSubmitted(identity, revision);
                pendingPublished[identity] = (
                  revision: revision,
                  boundary: target[identity.boundaryNodeId]!,
                  candidateNodes: {
                    for (final id in request.candidateIds) id: target[id]!,
                  },
                  coupledNodes: root.publicationCoupledNodes(identity),
                  entries: root.publicationEntryNodes(identity),
                  candidatePresentationRoots: target.presentationRootIds
                      .intersection(request.candidateIds),
                );
              },
              onCommitFailure: () {
                root.rejectPublicationPublishSubmission(identity, revision);
                pendingPublished.remove(identity);
              },
              onCommitRejected: (error) =>
                  error is NativelyHostException &&
                  error.errorCode ==
                      NativeHostErrorCode.errorPublicationNotDrawable.code &&
                  root.handleRejectedTabPublication(identity, revision),
            );
          }
        }

        final snapshot = publication?.published ?? desired;
        final pendingMutations = root.stagePendingMutations(
          excludedNodeIds: publication?.excludedIds ?? const {},
        );
        final focusEffects =
            <
              NativeNodeId,
              ({List<NativeMutation> mutations, bool Function() isCurrent})
            >{};
        var effectsConsumed = false;

        return NativeMaterializationResult(
          snapshot: snapshot,
          observedDiffBase: observations.snapshot,
          changeSet: publication == null
              ? root.changeSet
              : NativeChangeSet.full,
          materializedNodeCount: root.materializedNodeCount,
          additionalMutations: pendingMutations,
          buildCommitBatch: (ordinary) {
            final configuration = <NativeMutation>[];
            for (final mutation in ordinary.mutations) {
              if (mutation is SetPropertyMutation &&
                  mutation.name == 'isFocused' &&
                  !(publication?.excludedIds.contains(mutation.id) ?? false)) {
                final element = root.nativeControl(mutation.id);
                final isCurrent = element is NativeControlElement
                    ? element.captureFocusIntent(mutation.value)
                    : null;
                if (isCurrent != null) {
                  focusEffects[mutation.id] = (
                    mutations: [mutation],
                    isCurrent: isCurrent,
                  );
                  continue;
                }
              }
              configuration.add(mutation);
            }

            // Existing action-key traversal restores the native selection after
            // responder acquisition. Keep those queued commands with its focus
            // effect; ordinary declarative editing corrections stay in place.
            configuration.removeWhere((mutation) {
              if (mutation is! SetPropertyMutation ||
                  (mutation.name != 'selectionBase' &&
                      mutation.name != 'selectionExtent') ||
                  !pendingMutations.contains(mutation)) {
                return false;
              }
              final effect = focusEffects[mutation.id];
              if (effect == null) return false;
              effect.mutations.add(mutation);
              return true;
            });
            final oldRoot = publication?.detachedRemovalRoot;
            return oldRoot == null
                ? MutationBatch(configuration)
                : MutationBatch.detachedRemoval(
                    configuration,
                    oldRoot: oldRoot,
                  );
          },
          onCommitSuccess: () {
            if (publication?.detachedRemovalRoot case final oldRoot?) {
              root.confirmDetachedOrdinaryRemoval(oldRoot);
            }
            observations.acknowledge();
            root.acknowledgePendingMutations(snapshot: snapshot);
          },
          onCommitFailure: root.rollbackPendingMutations,
          afterCommit: () {
            if (effectsConsumed) return;
            effectsConsumed = true;

            // One responder hand-off is one native batch, gaining editor
            // first. UIKit moves the first responder and keeps its keyboard
            // when the destination becomes first responder; resigning the old
            // editor first (or in an earlier batch) starts a keyboard hide that
            // UIKit then cancels, so the keyboard leaves and returns.
            final gains = <NativeMutation>[];
            final losses = <NativeMutation>[];
            for (final entry in focusEffects.entries) {
              final effect = entry.value;
              if (!root.mounted ||
                  root.isTearingDown ||
                  !root.hasCommittedNativeNode(entry.key) ||
                  !effect.isCurrent()) {
                continue;
              }

              final intent = effect.mutations.first as SetPropertyMutation;
              final gainsFocus = intent.value == const NativeValue.bool(true);
              (gainsFocus ? gains : losses).addAll(effect.mutations);
            }

            if (gains.isNotEmpty || losses.isNotEmpty) {
              consumer.consume(MutationBatch([...gains, ...losses]));
            }
          },
        );
      },
    );

    // 8. Wire runtime session and event bridge.
    late final RuntimeSession runtimeSession;

    final eventBridge = pendingBridge = FfiEventBridge(
      bindings: bindings,
      onEvent: (descriptor, [payload]) {
        if (descriptor.eventType == '__natively_runtime_frame__') {
          final runtime = pendingRuntime;
          if (runtime == null) return;
          // Synthetic flushes retain an empty payload. Display pulses can also
          // advance shared layout animations while a native scroll is tracking.
          if (payload is Uint8List && payload.length == 8) {
            final micros = ByteData.sublistView(
              payload,
            ).getInt64(0, Endian.little);
            animationClock.advance(
              engine.state == EngineState.idle
                  ? Duration(microseconds: micros)
                  : null,
            );
          }
          runtime.flushPendingNow();
          return;
        }

        if (descriptor.eventType == '__natively_environment__') {
          void applyEnvironment(Object? bytes) {
            if (bytes is! Uint8List) {
              throw const FormatException(
                'Missing native environment snapshot.',
              );
            }
            final snapshot = NativeEnvironmentCodec.decodeRoot(bytes);
            sessionRef?.updateEnvironment(
              snapshotToMediaQueryData(snapshot),
              snapshot.textDirection == 0
                  ? TextDirection.rtl
                  : TextDirection.ltr,
            );
          }

          if (engine.defersAccessoryIngress) {
            engine.registerEventCallback(descriptor, applyEnvironment);
            engine.dispatchEvent(descriptor, payload);
          } else {
            applyEnvironment(payload);
          }
          return;
        }

        if (descriptor.eventType == 'publication') {
          engine.registerEventCallback(descriptor, (eventPayload) {
            if (eventPayload is! Uint8List) return;

            try {
              final event = NativePublicationCodec.decodeEvent(
                eventPayload,
                expectedBoundaryId: descriptor.nodeId.value,
              );
              if (event.identity.sessionEpoch != navigationEpoch) return;
              if (event.tag == 1) {
                root.observePublicationDrawable(
                  event.identity,
                  event.stageRevision,
                );
                return;
              }
              if (event.tag == 5) {
                root.observePublicationStatus(event.identity, event.phase);
                return;
              }
              if (event.tag == 3 || event.tag == 4) {
                if (root.observePublicationTerminal(
                  event.identity,
                  event.stageRevision,
                  event.phase,
                )) {
                  pendingPublished.remove(event.identity);
                }
                return;
              }

              if (event.tag != 2) return;
              final pending = pendingPublished[event.identity];
              if (pending == null ||
                  pending.revision != event.stageRevision ||
                  !root.matchesPublicationPublished(
                    event.identity,
                    event.stageRevision,
                  )) {
                return;
              }
              final baseline = engine.committedSnapshot;
              final promoted = root.publicationScopedSnapshotFromProjection(
                event.identity,
                baseline,
                targetBoundary: pending.boundary,
                candidateNodes: pending.candidateNodes,
                coupledNodes: pending.coupledNodes,
                entries: pending.entries,
                candidatePresentationRoots: pending.candidatePresentationRoots,
              );
              if (!engine.promotePublishedSnapshot(baseline, promoted)) return;
              root.confirmPublicationPublished(
                event.identity,
                event.stageRevision,
                promoted,
              );
              pendingPublished.remove(event.identity);
            } on FormatException {
              // Stale or malformed evidence cannot promote Dart state.
            }
          });
          engine.dispatchEvent(descriptor, payload);
          return;
        }

        engine.registerEventCallback(descriptor, (payload) {
          if (descriptor.eventType == 'navigation') {
            // Decode inside the engine event guard, after any active commit.
            // A malformed proof must reach the owning Navigator as a failure,
            // never masquerade as a successful or absent terminal event.
            Object navigationPayload;
            try {
              if (payload is! Uint8List) {
                throw const FormatException('Missing navigation payload');
              }
              navigationPayload = NativeNavigationCodec.decodeEvent(
                payload,
                expectedNavigatorId: descriptor.nodeId.value,
              );
              if (navigationPayload is NativeNavigationEvent) {
                root.observeStagedRouteMetrics(navigationPayload);
              }
            } on FormatException catch (error) {
              navigationPayload = error;
            }
            root.dispatchEvent(descriptor, navigationPayload);
            return;
          }
          root.dispatchEvent(descriptor, payload);
        });
        engine.dispatchEvent(descriptor, payload);

        // NativeCallable.isolateLocal enters Dart synchronously from the
        // platform thread. A user callback such as an async onPressed can
        // therefore reach its first `await` before any framework work has been
        // scheduled. Ensure there is a later Dart event-loop turn so the
        // resulting microtask continuation can resume after native ingress
        // unwinds. Scroll events use their dedicated platform-frame path and
        // must not add a timer on every native scroll sample.
        if (descriptor.eventType != 'scroll' &&
            descriptor.eventType != 'scrollAnimationEnd') {
          pendingRuntime?.requestEventLoopTurn();
        }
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

    void attachContentRoot() {
      final status = bindings.mountContentRoot(root.nativeId.value);
      if (status != 0) {
        throw NativelyHostException(
          status,
          'Content mount failed for node ${root.nativeId.value}.',
        );
      }
    }

    var rootContentReady = false;
    void afterFlush() {
      if (!rootContentReady) {
        rootContentReady = true;
        root.didMountNativeContentRoot();
      }
      animationClock.didCommit();
      reportMetrics?.call(consumer.commitCallCount, root.materializedNodeCount);
    }

    Iterable<Widget> widgetAncestry(Element? element) sync* {
      for (var current = element; current != null; current = current.parent) {
        if (current.mounted) yield current.widget;
      }
    }

    String describeAncestry(Iterable<Widget> ancestry) => ancestry
        .map((widget) => objectRuntimeType(widget, 'Widget'))
        .join(' ← ');

    Iterable<Widget> flushFailureAncestry(FrameworkFlushFailure failure) {
      if (failure.ancestry.isNotEmpty) return failure.ancestry;

      Element? owner;
      // A navigation rejection alone does not identify the offending widget.
      // Only diagnose a missing page when the mounted iOS tree proves it.
      if (failure.error case NativelyHostException(:final errorCode)
          when failure.phase == 'native commit' &&
              errorCode == NativeHostErrorCode.errorInvalidNavigation.code &&
              root.measurementContext?.platform == 1) {
        void findUnownedBar(Element element) {
          if (owner != null || !element.isActive) return;
          if (element.widget is Navigator) return;
          if (element.widget is AppBar) {
            owner = element;
            return;
          }
          element.visitChildren(findUnownedBar);
        }

        findUnownedBar(root);
        return widgetAncestry(owner);
      }

      final layoutNode = failure.layoutNode;
      if (layoutNode != null) {
        void findOwner(Element element) {
          if (owner != null || !element.isActive) return;
          if (element is LayoutElement &&
              !element.hasNativeOwnedGeometry &&
              identical(element.layoutNode, layoutNode)) {
            owner = element;
          } else {
            element.visitChildren(findOwner);
          }
        }

        findOwner(root);
      }

      return widgetAncestry(owner);
    }

    void reportFlushFailure(FrameworkFlushFailure failure) {
      final refill = failure.phase == 'native projection'
          ? root.takeRefillFailureDiagnostic(
              failure.error,
              describeCreation: _describeDebugWidgetCreation,
            )
          : null;
      if (refill?.repeated ?? false) return;

      final layoutNode = failure.layoutNode;
      final layoutActivity = layoutNode == null
          ? null
          : root.navigationActivityForLayoutFailure(layoutNode);
      if (layoutNode != null) {
        layoutActivity?.onContentFailure?.call(failure.error, failure.stack);
      } else {
        associateNavigationContentFailure(
          failure.ancestry,
          failure.error,
          failure.stack,
        );
      }

      Iterable<Widget> ancestry = failure.ancestry;
      try {
        ancestry = flushFailureAncestry(failure);
      } catch (_) {
        // Partially reconciled layout can leave the owning Element unavailable.
      }

      String? route;
      try {
        route = layoutNode == null
            ? describeNavigationContentFailure(ancestry)
            : layoutActivity?.describeContentFailure?.call();
      } catch (_) {
        // Route descriptions may read application-supplied metadata.
      }
      final path = describeAncestry(ancestry);
      final owner = ancestry.firstOrNull;
      final creation = refill == null && owner != null
          ? _describeDebugWidgetCreation(owner)
          : null;
      String? constraints;
      try {
        constraints = layoutNode?.constraints.toString();
      } catch (_) {
        // Constraints are optional report metadata.
      }
      final context = [
        if (failure.phase == 'native commit' &&
            failure.error is NativelyHostException)
          _nativeCommitAdvice(failure.error as NativelyHostException, owner),
        if (refill != null) refill.context,
        if (route != null) 'Destination: $route',
        if (creation != null) 'Widget creation: $creation',
        if (path.isNotEmpty) 'Widget ancestry: $path',
        if (layoutNode != null && path.isEmpty)
          'Layout node: ${objectRuntimeType(layoutNode, 'LayoutNode')}',
        if (constraints != null) 'Constraints: $constraints',
      ];

      reportFrameworkError(
        failure.phase,
        failure.error,
        failure.stack,
        zone: errorZone,
        context: context.isEmpty ? null : context.join('\n'),
      );
    }

    engine.onEventError = (descriptor, error, stack) {
      final element = root.nativeControl(descriptor.nodeId);
      final ancestry = widgetAncestry(element);
      final owner = ancestry.firstOrNull;
      final creation = owner == null
          ? null
          : _describeDebugWidgetCreation(owner);
      final path = describeAncestry(ancestry);
      final context = [
        if (creation != null) 'Widget creation: $creation',
        if (path.isNotEmpty) 'Widget ancestry: $path',
      ];
      reportFrameworkError(
        'native event "${descriptor.eventType}" for node ${descriptor.nodeId.value}',
        error,
        stack,
        zone: errorZone,
        context: context.isEmpty ? null : context.join('\n'),
      );
    };

    runtimeSession = pendingRuntime = RuntimeSession(
      adapter: adapter,
      engine: engine,
      reassembleTree: () {
        final session = sessionRef!;
        if (root.buildFailed) session._rootConfigurationPending = true;
        if (session._rootConfigurationPending ||
            session._refreshConfiguredButtonContext()) {
          reassemble(root);
        }
      },
      disposeTree: () {
        animationClock.close();
        final active = _activeSession;
        if (active?.runtimeSession == runtimeSession) {
          active!._isClosed = true;
          _activeSession = null;
          Clipboard.reset();
        }
        teardown(root);
      },
      closeEvents: () {
        // The runtime restart hook enters here without NativelySession.close.
        // A failed host reset must still prevent updates to the stopped app.
        final active = _activeSession;
        if (active?.runtimeSession == runtimeSession) active!._isClosed = true;
        // Lifecycle hooks and the FFI event bridge are independently owned
        // teardown resources. Always attempt both so a lifecycle cleanup
        // failure cannot leave a callable native event dispatcher installed.
        final failures = <Object>[];
        try {
          ingress?.close();
        } catch (error) {
          failures.add(error);
        }
        if (adapter is DefaultRuntimeAdapter) {
          try {
            adapter.removeLifecycleHooks();
          } catch (error) {
            failures.add(error);
          }
        }
        try {
          pendingAccessoryLayoutBridge?.close();
        } catch (error) {
          failures.add(error);
        }
        try {
          pendingRangeBridge?.close();
        } catch (error) {
          failures.add(error);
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
      resetHost: resetHost,
      attachContentRoot: attachContentRoot,
      afterFlush: afterFlush,
      onFlushFailure: reportFlushFailure,
    );

    engine.dirtyQueue.onWorkScheduled = runtimeSession.requestFlush;

    pendingRangeBridge = FfiLazyRangeBridge(
      bindings: bindings,
      onPrepare: (id, offset, width, height, start, end) =>
          runtimeSession.prepareVisibleRange(() {
            final viewport = root.nativeControl(NativeNodeId(id));
            if (viewport is! LazyScrollViewElement || !viewport.isActive) {
              return RangePreparationResult.closed;
            }
            if (!viewport.acceptsVisibleRange(
              offset,
              width,
              height,
              start,
              end,
            )) {
              return RangePreparationResult.constraints;
            }
            if (!root.rangeWorkIsConfinedTo(viewport)) {
              return RangePreparationResult.scope;
            }
            try {
              return engine.prepareVisibleRange(
                scope: viewport,
                layoutScope: viewport.layoutNode,
                nativeScope: viewport.nativeId,
                prepare: () => viewport.prepareVisibleRange(offset, start, end),
                isReady: () =>
                    viewport.visibleRangeIsReady(offset, start, end) &&
                    !root.hasRangeBlockingPublication,
                materialise: (previous) {
                  final observations = root.captureNativeObservations(previous);
                  final snapshot = root.materialiseIncremental(previous);
                  if (root.hasRangeBlockingPublication) {
                    throw StateError(
                      'Visible range escaped into publication work.',
                    );
                  }
                  return NativeMaterializationResult(
                    snapshot: snapshot,
                    observedDiffBase: observations.snapshot,
                    changeSet: root.changeSet,
                    onCommitSuccess: () {
                      observations.acknowledge();
                      root.acknowledgePendingMutations(snapshot: snapshot);
                    },
                  );
                },
                onError: (error, stack) => reportFrameworkError(
                  'visible range preparation',
                  error,
                  stack,
                  zone: errorZone,
                ),
                onFlushFailure: reportFlushFailure,
              );
            } finally {
              viewport.finishVisibleRange();
            }
          }).index,
    );
    if (!pendingRangeBridge.available) {
      print(
        'Natively: synchronous lazy-range preparation v1 unavailable; '
        'using asynchronous preparation.',
      );
    }

    if (Platform.isIOS && _testBindingsOverride == null) {
      pendingAccessoryLayoutBridge = FfiStandaloneAccessoryLayoutBridge(
        prepare: (footer, accessory, offer) {
          final session = sessionRef;
          if (session == null ||
              session._isClosed ||
              !identical(_activeSession, session)) {
            return 2;
          }
          if (session._rootConfigurationPending) return 1;
          final presentation = standaloneAccessoryLayoutRoot(
            root.nativeControl(NativeNodeId(footer)),
            NativeNodeId(accessory),
            offer,
          );
          if (presentation == null) return 3;

          try {
            return engine.prepareStandaloneAccessoryLayout(
              scope: presentation,
              layoutScope: presentation.layoutNode,
              prepareAndApply: () {
                final prepared = root.prepareStandaloneAccessoryFrames(
                  presentation,
                  Size(offer.logicalWidth, offer.logicalHeight),
                );
                if (prepared == null) return 3;
                runtimeSession.requestFlush();
                if (!consumer.applyStandaloneAccessoryFrames(
                  MutationBatch(prepared.frames),
                  (bytes, length) => pendingAccessoryLayoutBridge!.apply(
                    footer,
                    accessory,
                    bytes,
                    length,
                  ),
                )) {
                  return 4;
                }
                prepared.acknowledge();
                return 0;
              },
            );
          } finally {
            if (engine.defersAccessoryIngress) runtimeSession.requestFlush();
          }
        },
      );
    }

    final session = sessionRef = NativelySession._(
      bindings: bindings,
      consumer: consumer,
      engine: engine,
      layoutOwner: layoutOwner,
      rootElement: root,
      runtimeSession: runtimeSession,
      eventBridge: eventBridge,
      measurementService: measurementService,
      errorZone: errorZone,
      animationClock: animationClock,
      queryButtonContext: queryButtonContext,
      ingress: ingress,
      initialApp: app,
      initialMediaQuery: initialMediaQuery,
      initialSystemColors: bindings.querySystemColorSchemes(),
      initialTextDirection: initialTextDirection,
      initialViewportSize: viewportSize,
      measurementCache: measurementCache,
      reportMetrics: reportMetrics,
    );
    engine.configureRoot = session._configurePendingRoot;
    root.onWorkScheduled = session._requestFlushForRootInvalidation;
    layoutOwner.onNeedsLayout = session._requestFlushForRootInvalidation;

    // 9. Admit the session, then schedule the first application projection.
    runtimeSession.start();
    _activeSession = session;
    session.updateRoot(app);
  } catch (error, stack) {
    void cleanup(String stage, void Function() action) {
      try {
        action();
      } catch (cleanupError, cleanupStack) {
        reportFrameworkError(
          'bootstrap cleanup ($stage)',
          cleanupError,
          cleanupStack,
          zone: errorZone,
          context: 'Cleanup after the initial runApp failure.',
        );
      }
    }

    try {
      final runtime = pendingRuntime;
      if (runtime != null) {
        // Runtime owns event ingress and closes it before attempting reset.
        runtime.close(
          onFailure: (failure) => reportFrameworkError(
            'bootstrap cleanup (${failure.phase})',
            failure.error,
            failure.stack,
            zone: errorZone,
            context: 'Cleanup after the initial runApp failure.',
          ),
        );
      } else {
        cleanup('app link ingress', () => ingress?.close());
        cleanup('visible range bridge', () => pendingRangeBridge?.close());
        cleanup(
          'accessory layout bridge',
          () => pendingAccessoryLayoutBridge?.close(),
        );
        cleanup('native event bridge', () => pendingBridge?.close());
        cleanup('native host reset and tree release', () {
          resetHost();
          if (mounted) {
            void dispose(Element element) {
              element.deactivate();
              element.visitChildren(dispose);
              element.unmount();
            }

            dispose(root);
          }
          engine.reset();
        });
      }
    } finally {
      if (clipboardServiceInstalled) {
        Clipboard.reset();
      }
    }
    Error.throwWithStackTrace(error, stack);
  }
}

class _NoOpMeasurementService extends IntrinsicMeasurementService {
  const _NoOpMeasurementService();

  @override
  MeasurementResult measure(MeasurementRequest request) {
    throw UnsupportedError(
      'Text layout requires native text measurement support on the host.',
    );
  }

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) {
    return requests.map(measure).toList();
  }
}
