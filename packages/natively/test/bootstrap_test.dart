import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:typed_data';

import 'package:natively/natively.dart';
import 'package:natively/src/bootstrap.dart' show DefaultRuntimeAdapter;
import 'package:natively/testing.dart';
import 'package:natively_engine/natively_engine.dart';
import 'package:natively_ffi/natively_ffi.dart';
import 'package:natively_foundation/natively_foundation.dart'
    show AppLinkConfiguration, VoidCallback;
import 'package:natively_framework/natively_framework.dart'
    show StatefulElement;
import 'package:natively_layout/natively_layout.dart'
    show
        LayoutNode,
        MultiChildLayoutNode,
        StackLayoutNode,
        StackFit,
        IntrinsicMeasurementService,
        MeasurementRequest,
        MeasurementResult,
        ParagraphMeasurementRequest,
        ConfiguredButtonMeasurementContext,
        ConfiguredButtonMeasurementRequest,
        StaticAppBarMeasurementRequest;
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_runtime/natively_runtime.dart';
import 'package:natively_widgets/natively_widgets.dart'
    show MultiChildLayoutElement, MultiChildLayoutWidget;
import 'package:natively_widgets/src/native_control.dart';
import 'package:natively_widgets/src/navigation/activity.dart';
import 'package:natively_widgets/src/navigation/mounted_host.dart';
import 'package:natively_widgets/src/navigation/navigation_shell.dart'
    show standaloneAccessoryLayoutRoot;
import 'package:natively_widgets/src/navigation/navigator.dart'
    show NavigationIngressScope;
import 'package:natively_widgets/src/navigation/transaction.dart';
import 'package:test/test.dart';

import '../../natively_widgets/test/support/fixed_action_leaf.dart';
import 'fixtures/async_document_results.dart';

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

// Exercises measured configuration through the real application transaction.
class _MeasuredBootstrapWidget extends MultiChildLayoutWidget {
  const _MeasuredBootstrapWidget({required this.body, this.fail});

  final Widget body;
  final bool Function()? fail;

  @override
  MultiChildLayoutElement createElement() => _MeasuredBootstrapElement(this);

  @override
  LayoutNode createLayoutNode() =>
      throw StateError('Element installs callback');

  @override
  void updateLayoutNode(BuildContext context, LayoutNode layoutNode) {
    layoutNode.markNeedsLayout();
  }
}

class _MeasuredBootstrapElement extends MultiChildLayoutElement {
  _MeasuredBootstrapElement(super.widget);

  @override
  List<Widget> get childConfigurations => [
    _BootstrapBodyBoundary(body: (widget as _MeasuredBootstrapWidget).body),
    const SafeArea(bottom: false, child: SizedBox(height: 56)),
    const SizedBox(height: 48),
  ];

  @override
  MultiChildLayoutNode createLayoutNode() => MultiChildLayoutNode.measuredSlots(
    configureBody: (top, _, height, obstruction, contentBottom) {
      final configuration = widget as _MeasuredBootstrapWidget;
      final media = MediaQuery.of(this);
      scheduler!.runLayoutConfiguration(children.first, () {
        (children.first as _BootstrapBodyElement).configure(
          media.copyWith(padding: media.padding.copyWith(top: top)),
        );
        if (configuration.fail?.call() ?? false) {
          throw StateError('injected measured layout failure');
        }
      });
      return (true, 0);
    },
  );
}

class _BootstrapBodyBoundary extends MultiChildLayoutWidget {
  const _BootstrapBodyBoundary({required this.body});

  final Widget body;

  @override
  MultiChildLayoutElement createElement() => _BootstrapBodyElement(this);

  @override
  LayoutNode createLayoutNode() => StackLayoutNode(fit: StackFit.expand);

  @override
  void updateLayoutNode(BuildContext context, LayoutNode layoutNode) {}
}

class _BootstrapBodyElement extends MultiChildLayoutElement {
  _BootstrapBodyElement(super.widget);

  Widget _configuration = const SizedBox.shrink();

  @override
  List<Widget> get childConfigurations => [_configuration];

  void configure(MediaQueryData media) {
    _configuration = MediaQuery(
      data: media,
      child: (widget as _BootstrapBodyBoundary).body,
    );
    configureChild(0, _configuration);
  }
}

class _BootstrapMediaConsumer extends StatefulWidget {
  const _BootstrapMediaConsumer(this.observe);

  final void Function(State, MediaQueryData) observe;

  @override
  State<_BootstrapMediaConsumer> createState() =>
      _BootstrapMediaConsumerState();
}

class _BootstrapMediaConsumerState extends State<_BootstrapMediaConsumer> {
  @override
  Widget build(BuildContext context) {
    widget.observe(this, MediaQuery.of(context));
    return const DecoratedBox(decoration: BoxDecoration());
  }
}

class _MountObservedControl extends NativeControl {
  const _MountObservedControl(this.onMounted);
  final void Function() onMounted;
  @override
  NativeViewType get viewType => const NativeViewType('UIView');
  @override
  Map<String, NativeValue> get properties => const {};
  @override
  NativeControlElement createElement() => _MountObservedElement(this);
}

class _MountObservedElement extends NativeControlElement {
  _MountObservedElement(super.widget);
  @override
  void mount(Element? parent, Object? slot) {
    super.mount(parent, slot);
    root.whenNativeNodeMounted(
      nativeId,
      (control as _MountObservedControl).onMounted,
    );
  }
}

class _DestinationBuildFailure extends StatelessWidget {
  const _DestinationBuildFailure(this.fail);

  final Never Function() fail;

  @override
  Widget build(BuildContext context) => fail();
}

class _RecoverableDestination extends StatelessWidget {
  const _RecoverableDestination(this.onBuild);

  final void Function(BuildContext) onBuild;

  @override
  Widget build(BuildContext context) {
    onBuild(context);
    return const _PublicationLeaf();
  }
}

class _UninspectableRouteSettings extends RouteSettings {
  @override
  String? get name => throw StateError('route name is unavailable');
}

class _LayoutFailureControl extends NativeControl {
  const _LayoutFailureControl(this.beforeLayout, {this.inspectLayout});

  final void Function() beforeLayout;
  final void Function()? inspectLayout;

  @override
  NativeViewType get viewType => const NativeViewType('UIView');

  @override
  Map<String, NativeValue> get properties => const {};

  @override
  NativeControlElement createElement() => _LayoutFailureElement(this);

  @override
  LayoutNode createLayoutNode(NativeControlRootElement root) =>
      _FailingLayoutNode(beforeLayout);

  @override
  void updateLayoutNode(LayoutNode node, NativeControlRootElement root) {
    (node as _FailingLayoutNode).beforeLayout = beforeLayout;
    node.markNeedsLayout();
  }
}

class _LayoutFailureElement extends NativeControlElement {
  _LayoutFailureElement(super.widget);

  @override
  LayoutNode get layoutNode {
    (widget as _LayoutFailureControl).inspectLayout?.call();
    return super.layoutNode;
  }
}

class _AppBarLayoutFailurePage extends StatelessWidget {
  const _AppBarLayoutFailurePage({required this.body});

  final Widget body;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,

      children: [
        const Scaffold(
          appBar: AppBar(
            leading: TextButton(onPressed: null, child: Text('Back')),
          ),
        ),

        body,
      ],
    );
  }
}

class _FailingLayoutNode extends LayoutNode {
  _FailingLayoutNode(this.beforeLayout);

  void Function() beforeLayout;

  @override
  void performLayout() {
    beforeLayout();
    size = constraints!.smallest;
  }

  @override
  void visitChildren(void Function(LayoutNode child) visitor) {}
}

Future<void> _exerciseDiagnostics(
  Future<void> Function() exercise, {
  required List<String> output,
  required List<(Object, StackTrace)> errors,
  List<(Object, StackTrace)>? uncaught,
}) async {
  final done = Completer<void>();
  final zoneErrors = uncaught ?? [];
  runZonedGuarded(
    () {
      setFrameworkErrorObserver(
        (details) => errors.add((details.exception, details.stack)),
      );
      unawaited(
        exercise().then<void>(
          (_) => done.complete(),
          onError: done.completeError,
        ),
      );
    },
    (error, stack) => zoneErrors.add((error, stack)),
    zoneSpecification: ZoneSpecification(
      print: (_, _, _, line) => output.add(line),
    ),
  );
  try {
    await done.future;
    if (uncaught == null) expect(zoneErrors, isEmpty);
  } finally {
    setFrameworkErrorObserver(null);
  }
}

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
  void Function()? onSchedule;
  void Function()? onRunScheduled;
  void Function()? reassembleHook;
  void Function()? restartHook;

  @override
  void schedule(void Function() callback) {
    if (failSchedule) throw StateError("injected scheduling failure");
    onSchedule?.call();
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
      onRunScheduled?.call();
      cb();
    }
  }
}

const _shellDestinations = [
  NavigationDestination(
    icon: Icon.adaptive(material: Icons.home, sfSymbol: SFSymbols.house),
    label: 'Chats',
  ),
  NavigationDestination(
    icon: Icon.adaptive(
      material: Icons.settings,
      sfSymbol: SFSymbols.gearshape,
    ),
    label: 'Settings',
  ),
];

class _ShellCounter extends StatefulWidget {
  const _ShellCounter(this.label, {this.onBuild});

  final String label;
  final void Function()? onBuild;

  @override
  State<_ShellCounter> createState() => _ShellCounterState();
}

class _ShellCounterState extends State<_ShellCounter> {
  int count = 0;

  @override
  Widget build(BuildContext context) {
    widget.onBuild?.call();
    return Center(
      child: TextButton(
        onPressed: () => setState(() => count++),

        child: Text('${widget.label} $count'),
      ),
    );
  }
}

NativeEnvironmentSnapshot _accessoryAllocation(
  double width, {
  double height = 48,
  double keyboardOverlap = 0,
  double scale = 3,
}) {
  return NativeEnvironmentSnapshot(
    logicalWidth: width,
    logicalHeight: height,
    devicePixelRatio: scale,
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
    viewInsetsBottom: keyboardOverlap,
    orientation: width > height ? 1 : 0,
    textDirection: 1,
  );
}

class _StandaloneBarFixture extends StatefulWidget {
  const _StandaloneBarFixture({required this.withStack, required this.onState});

  final bool withStack;
  final void Function(_StandaloneBarFixtureState state) onState;

  @override
  State<_StandaloneBarFixture> createState() => _StandaloneBarFixtureState();
}

class _StandaloneBarFixtureState extends State<_StandaloneBarFixture> {
  final intents = <int>[];
  int selected = 0;
  bool accepts = false;
  bool active = true;

  @override
  void initState() {
    super.initState();
    widget.onState(this);
  }

  void select(int index) => setState(() => selected = index);

  void disable() => setState(() => active = false);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: widget.withStack
          ? IndexedStack(
              index: selected,
              children: const [_ShellCounter('First'), _ShellCounter('Second')],
            )
          : const _ShellCounter('First'),

      bottomNavigationBar: NavigationBar(
        selectedIndex: selected,
        onDestinationSelected: active
            ? (index) {
                intents.add(index);
                if (accepts) select(index);
              }
            : null,
        destinations: [
          _shellDestinations.first,

          const NavigationDestination(
            icon: Icon.adaptive(
              material: Icons.settings,
              sfSymbol: SFSymbols.gearshape,
            ),
            label: 'Disabled item',
            enabled: false,
          ),
        ],
      ),
    );
  }
}

class _FakeIngressBridge {
  NativeIngressDelivery? initial;
  final List<NativeIngressDelivery> pending = [];
  final List<NativeIngressDelivery> acknowledged = [];
  void Function()? listener;
  bool closed = false;

  IngressBridgeBindings get bindings => (
    readInitial: () => initial,
    readNext: () => pending.isEmpty ? null : pending.removeAt(0),
    bind: (callback) => listener = callback,
    acknowledge: (delivery) {
      if (identical(initial, delivery)) initial = null;
      acknowledged.add(delivery);
    },
    close: () {
      closed = true;
      listener = null;
    },
  );

  void deliver(NativeIngressDelivery delivery) {
    pending.add(delivery);
    listener?.call();
  }
}

class _RecordingRouterDriver implements RouterDriver {
  _RecordingRouterDriver(this.delegate);

  final RouterDriver delegate;
  final List<RouterIntent> intents = [];
  final List<RouterSnapshot> resolvedSnapshots = [];
  final List<RouterSnapshot> committed = [];

  @override
  Uri get defaultLocation => delegate.defaultLocation;

  @override
  FutureOr<RouterConfiguration> resolve(
    RouterIntent intent,
    RouterSnapshot snapshot,
  ) {
    intents.add(intent);
    resolvedSnapshots.add(snapshot);
    return delegate.resolve(intent, snapshot);
  }

  @override
  Uri locationForName(
    String name, {
    Map<String, String> pathParameters = const {},
    Map<String, List<String>> queryParameters = const {},
  }) => delegate.locationForName(
    name,
    pathParameters: pathParameters,
    queryParameters: queryParameters,
  );

  @override
  void didCommit(RouterSnapshot snapshot) {
    committed.add(snapshot);
    delegate.didCommit(snapshot);
  }
}

class _MountedIngressFixture {
  _MountedIngressFixture(
    RouterDriver? router, {
    Widget? body,
    String? initialUri,
    _MockBindings? hostBindings,
    IntrinsicMeasurementService? measurementService,
  }) : bindings = hostBindings ?? _MockBindings(),
       adapter = _FakeAdapter(),
       ingress = _FakeIngressBridge() {
    if (initialUri != null) {
      ingress.initial = NativeIngressDelivery(
        hostIncarnation: 1,
        sequence: 1,
        sessionEpoch: bindings.epoch + 1,
        originalUri: initialUri,
      );
    }
    setBootstrapTestOverrides(
      bindings: bindings,
      adapter: adapter,
      measurementService: measurementService,
      ingressBridge: ingress.bindings,
      linkConfiguration: AppLinkConfiguration.parse(
        '{"version":1,"https":[{"origin":"https://example.test","pathPrefix":"/app"}]}',
      ),
    );
    runApp(body ?? NativeApp.router(router: router!));
  }

  final _MockBindings bindings;
  final _FakeAdapter adapter;
  final _FakeIngressBridge ingress;
  final _presentations = <int, List<NativeNavigationPresentation>>{};
  final _settledTransactions = <NavigationTransactionIdentity>{};

  List<NativeNavigationPresentation> get presentations =>
      _presentations.values.firstOrNull ?? const [];

  List<NativeNavigationCommand> get commands => bindings.batches
      .expand((batch) => batch.mutations)
      .whereType<NavigationMutation>()
      .map((mutation) => mutation.command)
      .toList();

  List<NativeNavigationCommand> get preparations => commands
      .where(
        (command) =>
            command.action == NativeNavigationAction.prepare &&
            command.identity.epoch == bindings.epoch,
      )
      .toList();

  Future<void> pump() async {
    adapter.drain();
    await Future<void>.delayed(Duration.zero);
    adapter.drain();
  }

  void deliverEvent(NativeNavigationEvent event) {
    bindings.dispatchNativeEvent(
      event.identity.navigatorId,
      'navigation',
      NativeNavigationCodec.encodeEvent(event),
    );
    adapter.drain();
  }

  Future<NativeNavigationCommand> settleNext({
    NavigationOutcome outcome = NavigationOutcome.committed,
    int metricsGeneration = 1,
    bool publishIOSCandidate = false,
  }) async {
    await pump();
    Iterable<PublicationStageMutation> stages() => bindings.batches
        .expand((batch) => batch.mutations)
        .whereType<PublicationStageMutation>();
    final prepare = [
      ...preparations,
      if (publishIOSCandidate)
        ...stages()
            .expand((stage) => stage.mutations)
            .whereType<NavigationMutation>()
            .map((mutation) => mutation.command)
            .where(
              (command) => command.action == NativeNavigationAction.prepare,
            ),
    ].firstWhere((command) => !_settledTransactions.contains(command.identity));
    final current = _presentations.putIfAbsent(
      prepare.identity.navigatorId,
      () => [],
    );
    final next = List<NativeNavigationPresentation>.of(current);
    final released = <int>[];

    for (final edit in prepare.edits) {
      if (edit.kind == NativeNavigationEditKind.remove) {
        released.add(edit.presentationId);
        next.removeAt(edit.index);
      } else if (edit.kind == NativeNavigationEditKind.insert) {
        next.insert(edit.index, edit.incoming!);
      } else {
        released.add(edit.presentationId);
        next[edit.index] = edit.incoming!;
      }
      if (edit.incoming case final incoming?) {
        deliverEvent(
          NativeNavigationEvent.metrics(
            prepare.identity,
            incoming.presentationId,
            metricsGeneration,
            bindings.testEnvironment!,
          ),
        );
      }
    }

    await pump();
    if (publishIOSCandidate) {
      final incoming = prepare.edits
          .map((edit) => edit.incoming?.presentationId)
          .toSet();
      final stage = stages()
          .where(
            (stage) => stage.requiredPresentations.any(
              (required) =>
                  required.navigatorNodeId.value ==
                      prepare.identity.navigatorId &&
                  incoming.contains(required.presentationId),
            ),
          )
          .lastOrNull;
      if (stage != null) {
        for (final (tag, phase) in [(1, 2), (2, 4)]) {
          bindings.dispatchNativeEvent(
            stage.identity.boundaryNodeId.value,
            'publication',
            _publicationEvent(stage.identity, stage.stageRevision, tag, phase),
          );
          await pump();
        }
      }
    }
    expect(
      commands.any(
        (command) =>
            command.identity == prepare.identity &&
            command.action == NativeNavigationAction.begin,
      ),
      isTrue,
    );
    deliverEvent(NativeNavigationEvent.began(prepare.identity));
    final committed = outcome == NavigationOutcome.committed;
    deliverEvent(
      NativeNavigationEvent.settled(
        prepare.identity,
        outcome,
        prepare.identity.baseRevision + (committed ? 1 : 0),
        outcome == NavigationOutcome.rolledBack ? -1 : 0,
        committed ? next : current,
      ),
    );
    deliverEvent(
      NativeNavigationEvent.released(
        prepare.identity,
        committed
            ? released
            : [
                for (final edit in prepare.edits)
                  if (edit.incoming != null) edit.incoming!.presentationId,
              ],
      ),
    );
    await pump();

    if (committed) {
      current
        ..clear()
        ..addAll(next);
    }
    _settledTransactions.add(prepare.identity);
    return prepare;
  }
}

class _IngressRetainedPage extends StatefulWidget {
  const _IngressRetainedPage(this.query, this.onState);

  final String? query;
  final void Function(State<_IngressRetainedPage>) onState;

  @override
  State<_IngressRetainedPage> createState() => _IngressRetainedPageState();
}

class _IngressRetainedPageState extends State<_IngressRetainedPage> {
  @override
  void initState() {
    super.initState();
    widget.onState(this);
  }

  @override
  Widget build(BuildContext context) => Text(widget.query ?? 'none');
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
  @override
  int Function()? get colorVersion => null;

  @override
  NativeResolveColorFn? get resolveColor => null;

  @override
  Null get applyDetachedOrdinaryRemoval => null;

  @override
  int Function()? get switchVersion => null;

  @override
  int Function()? get sliderVersion => null;

  @override
  int Function()? get linearProgressVersion => null;

  @override
  int Function()? get segmentedButtonVersion => null;

  @override
  int Function()? get refreshIndicatorVersion => null;

  @override
  int Function()? get timePickerVersion => null;

  @override
  int Function()? get datePickerVersion => null;

  @override
  int Function()? get floatingDialogVersion => null;
  @override
  int Function()? get stockDialogVersion => null;

  @override
  int Function()? get textParagraphOptionsVersion => null;

  @override
  int Function()? get searchResultsReleasePublication => null;

  @override
  int Function()? get appBarSearchResultsLifecycleVersion => null;

  @override
  int Function()? get lazyRangePreparationAbiVersion => null;

  @override
  void Function(Pointer<NativeFunction<NativePrepareVisibleRange>>)?
  get setLazyRangePreparer => null;

  int? buttonAbi;

  @override
  int Function()? get styledButtonMeasurementAbiVersion => null;

  @override
  int Function()? get contentButtonMeasurementAbiVersion => null;

  @override
  int Function()? get nativeButtonTypographyAbiVersion => null;

  @override
  int Function()? get nativeButtonIconMetricsAbiVersion => null;

  @override
  int Function()? get labelButtonVariantsAbiVersion => null;

  @override
  int Function()? get appBarButtonHostingAbiVersion => null;

  @override
  int Function()? get appBarContentAbiVersion => null;

  @override
  int Function()? get appBarPaintVersion => null;

  @override
  int Function()? get appBarEdgeSurfaceVersion => null;

  @override
  int Function()? get appBarStatusIconVersion => null;

  @override
  int Function()? get iosGlassVersion => null;

  @override
  int Function()? get iosGlassMorphVersion => null;

  @override
  int Function()? get glassFallbackVersion => null;

  @override
  int Function()? get nativeImageAbiVersion => null;

  @override
  int Function()? get paragraphMetricsVersion => null;

  @override
  int Function()? get decorationImageStretchVersion => null;

  @override
  int Function()? get appBarMenuAbiVersion => null;

  @override
  int Function()? get appBarSearchAbiVersion => null;

  @override
  int Function()? get appBarSubtreeAbiVersion => null;

  // Keep the mock compatible with bindings before and after the separately
  // introduced optional capabilities, without requiring their production diff.
  @override
  // ignore: override_on_non_overriding_member
  int Function()? get circularProgressAbiVersion => null;

  @override
  // ignore: override_on_non_overriding_member
  int Function()? get passiveAppBarActionsAbiVersion => null;

  @override
  int Function()? get appBarSearchPlacementVersion => null;
  @override
  int Function()? get appBarSearchEntryVersion => null;

  @override
  int Function()? get nativeThemeAbiVersion => null;

  @override
  int Function()? get navigationArtworkVersion => null;

  @override
  int Function()? get platformSheetOptionsVersion => null;

  @override
  int Function()? get navigationBarOptionsVersion => null;

  @override
  int Function()? get iosNavigationBarAppearanceVersion => null;
  @override
  int Function()? get iosStandalonePersistentSearchVersion => null;
  @override
  int Function()? get iosNavigationBarBadgeAppearanceVersion => null;

  @override
  int Function()? get detachedSearchVersion => null;

  @override
  int Function()? get scrollKeyboardDismissalVersion => null;

  @override
  int Function()? get scrollPagingVersion => null;

  @override
  int Function()? get listSectionHeadingVersion => null;

  @override
  int Function()? get listTileVersion => null;

  @override
  int Function()? get groupedListAppBarVersion => null;

  @override
  int Function()? get searchScrollPolicyVersion => null;

  @override
  int Function()? get ordinaryScrollIndicatorVersion => null;

  @override
  int Function()? get contentInsetAdjustmentVersion => null;

  @override
  int Function()? get groupedListScrollIndicatorVersion => null;

  @override
  int Function()? get staticAppBarMeasurementAbiVersion => null;

  @override
  int Function()? get measurementAbiVersion =>
      buttonAbi == null ? null : () => buttonAbi!;

  _MockBindings({
    this.abiVer = nativelyWireAbiVersion,
    this.hostReady = 1,
    this.mainThread = true,
  });
  final bool mainThread;
  bool failCommit = false;
  bool failBridge = false;
  bool failMount = false;
  bool failReset = false;
  void Function()? onReset;
  void Function()? onApply;
  int Function(MutationBatch)? nativeCommitStatus;
  bool dispatcherRegistered = false;

  final int abiVer;
  final int hostReady;
  bool scopedRetirementSupported = true;
  bool zeroEditNavigationSupported = true;

  int resetCount = 0;
  int epoch = 40;
  bool unavailableEpoch = false;
  bool retainEpochOnReset = false;
  int mountCount = 0;
  int lastMountedNodeId = -1;
  int applyCount = 0;
  final batches = <MutationBatch>[];

  @override
  int Function() get abiVersion =>
      () => abiVer;

  @override
  int Function()? get supportsScopedRetirement =>
      scopedRetirementSupported ? () => 1 : null;

  @override
  int Function()? get supportsZeroEditNavigation =>
      zeroEditNavigationSupported ? () => 1 : null;

  @override
  int Function()? get isHostReady =>
      () => hostReady;

  @override
  void Function() get reset => () {
    resetCount++;
    onReset?.call();
    if (failReset) throw StateError('injected reset failure');
    if (!retainEpochOnReset) epoch++;
  };

  @override
  int Function() get navigationEpoch =>
      () => unavailableEpoch ? 0 : epoch;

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
        onApply?.call();
        applyCount++;
        final batch = const BinaryMutationBatchDecoder().decode(
          Uint8List.fromList(bytes.asTypedList(length)),
        );
        final status = nativeCommitStatus?.call(batch) ?? 0;
        if (status != 0) return status;
        batches.add(batch);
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
  NativeMeasureTextWithDiagnosticsFn? get measureTextWithDiagnostics => null;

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

  String? systemColorSchemes;

  @override
  NativeGetEnvironmentFn? get getSystemColorSchemes => null;

  @override
  String? querySystemColorSchemes() => systemColorSchemes;

  @override
  void Function(int commits, int materialized)? get reportMetrics => null;

  @override
  void Function()? requestRuntimeFrame;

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

class _NavigationIngressProbe extends NativeControl {
  const _NavigationIngressProbe(this.receive);
  final void Function(Object?) receive;
  @override
  NativeViewType get viewType => const NativeViewType('UIView');
  @override
  Map<String, NativeValue> get properties => const {};
  @override
  Map<String, Function> get callbacks => {'navigation': receive};
}

class _DisposalRoute<T> extends NativePageRoute<T> {
  _DisposalRoute({required super.builder, super.settings});
  final nextChanges = <Route<dynamic>?>[];
  final poppedNext = <Route<dynamic>>[];
  void Function()? onReveal;
  @override
  void didChangeNext(Route<dynamic>? nextRoute) {
    expect(isActive, isTrue);
    nextChanges.add(nextRoute);
    super.didChangeNext(nextRoute);
  }

  @override
  void didPopNext(Route<dynamic> nextRoute) {
    expect(isCurrent, isTrue);
    poppedNext.add(nextRoute);
    super.didPopNext(nextRoute);
    onReveal?.call();
  }

  int disposalCount = 0;
  NavigatorState? ownerAtDisposal;
  @override
  void dispose() {
    disposalCount++;
    ownerAtDisposal = navigator;
    super.dispose();
  }
}

class _ContextCheck extends StatelessWidget {
  const _ContextCheck(this.builder);
  final Widget Function(BuildContext) builder;
  @override
  Widget build(BuildContext context) => builder(context);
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
      child: FixedActionLeaf(label: 'Probe', onPressed: onPressed),
    );
  }
}

class _DiagnosticTypeButton extends FixedActionLeaf {
  const _DiagnosticTypeButton(this.typeUnavailable, {required super.onPressed})
    : super(label: 'Probe');

  final bool Function() typeUnavailable;

  @override
  Type get runtimeType {
    if (typeUnavailable()) throw StateError('widget type unavailable');
    return super.runtimeType;
  }
}

class _ReplacementOrderRoot extends StatefulWidget {
  const _ReplacementOrderRoot(this.trace);

  final List<String> trace;

  @override
  StatefulElement createElement() => _ReplacementOrderElement(this);

  @override
  State<_ReplacementOrderRoot> createState() => _ReplacementOrderState();
}

class _ReplacementOrderElement extends StatefulElement {
  _ReplacementOrderElement(super.widget);

  List<String> get trace => (widget as _ReplacementOrderRoot).trace;

  @override
  void markNeedsBuild() {
    trace.add('markNeedsBuild');
    super.markNeedsBuild();
  }

  @override
  void performRebuild() {
    trace.add('performRebuild');
    super.performRebuild();
  }

  @override
  Element? updateChild(Element? child, Widget? newWidget, Object? newSlot) {
    if (child?.widget is _ReplacementOld && newWidget is _ReplacementNew) {
      trace.add('updateChild incompatible replacement');
    }
    return super.updateChild(child, newWidget, newSlot);
  }
}

class _ReplacementOrderState extends State<_ReplacementOrderRoot> {
  bool retired = false;

  void retire() {
    widget.trace.add('setState begins');
    setState(() {
      retired = true;
      widget.trace.add('State mutated');
    });
    widget.trace.add('setState returns');
  }

  @override
  Widget build(BuildContext context) => retired
      ? _ReplacementNew(widget.trace)
      : _ReplacementOld(widget.trace, retire);
}

class _ReplacementOld extends NativeControl {
  const _ReplacementOld(this.trace, this.onPressed);

  final List<String> trace;
  final void Function() onPressed;

  @override
  NativeViewType get viewType => const NativeViewType('UIView');

  @override
  Map<String, NativeValue> get properties => const {};

  @override
  Map<String, Function> get callbacks => {'onPressed': onPressed};

  @override
  NativeControlElement createElement() => _ReplacementOldElement(this);
}

class _ReplacementOldElement extends NativeControlElement {
  _ReplacementOldElement(super.widget);

  @override
  void deactivate() {
    (widget as _ReplacementOld).trace.add('old deactivated');
    super.deactivate();
  }
}

class _ReplacementNew extends NativeControl {
  const _ReplacementNew(this.trace);

  final List<String> trace;

  @override
  NativeViewType get viewType => const NativeViewType('UIView');

  @override
  Map<String, NativeValue> get properties => const {};

  @override
  NativeControlElement createElement() => _ReplacementNewElement(this);
}

class _ReplacementNewElement extends NativeControlElement {
  _ReplacementNewElement(super.widget);

  @override
  void mount(Element? parent, Object? slot) {
    (widget as _ReplacementNew).trace.add('new mounted');
    super.mount(parent, slot);
  }
}

class _PublicationSiblingRoot extends StatefulWidget {
  const _PublicationSiblingRoot(this.onReady);

  final void Function(_PublicationSiblingState) onReady;

  @override
  State<_PublicationSiblingRoot> createState() => _PublicationSiblingState();
}

class _PublicationSiblingState extends State<_PublicationSiblingRoot> {
  bool removeFirst = false;
  bool removeSecond = false;

  @override
  void initState() {
    super.initState();
    widget.onReady(this);
  }

  void removeBoth() => setState(() {
    removeFirst = true;
    removeSecond = true;
  });

  @override
  Widget build(BuildContext context) => _PublicationGroup(
    child: Row(
      textDirection: TextDirection.ltr,
      children: [
        SizedBox(
          width: 196,
          height: 852,
          child: _PublicationGroup(
            child: removeFirst ? null : const _PublicationLeaf(),
          ),
        ),
        SizedBox(
          width: 197,
          height: 852,
          child: _PublicationGroup(
            child: removeSecond ? null : const _PublicationLeaf(),
          ),
        ),
      ],
    ),
  );
}

class _PublicationGroup extends NativeControl {
  const _PublicationGroup({required super.child});

  @override
  NativeViewType get viewType => const NativeViewType('UIView');

  @override
  Map<String, NativeValue> get properties => const {};
}

class _PublicationLeaf extends NativeControl {
  const _PublicationLeaf({this.onPressed});

  final void Function()? onPressed;

  @override
  NativeViewType get viewType => const NativeViewType('UIView');

  @override
  Map<String, NativeValue> get properties => const {};

  @override
  Map<String, Function> get callbacks => {'onPressed': ?onPressed};
}

class _OrdinaryRefillFixture extends StatelessWidget {
  const _OrdinaryRefillFixture(this.content);

  final Widget? content;

  @override
  Widget build(BuildContext context) {
    return _PublicationGroup(child: SizedBox.expand(child: content));
  }
}

class _ResponsiveFlexFixture extends StatelessWidget {
  const _ResponsiveFlexFixture({required this.keyed});

  final bool keyed;

  @override
  Widget build(BuildContext context) {
    return _PublicationGroup(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth > 600;
          final summaryKey = keyed ? const ValueKey('summary') : null;
          final actionKey = keyed ? const ValueKey('action') : null;

          return Flex(
            direction: wide ? Axis.vertical : Axis.horizontal,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 20,

            children: [
              if (wide)
                SizedBox(key: summaryKey, child: const _ResponsiveSummary())
              else
                Expanded(key: summaryKey, child: const _ResponsiveSummary()),

              if (wide)
                TextButton(
                  key: actionKey,
                  onPressed: () {},
                  child: const Text('View suppliers'),
                )
              else
                Expanded(
                  key: actionKey,

                  child: TextButton(
                    onPressed: () {},
                    child: const Text('View suppliers'),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _ResponsiveSummary extends StatelessWidget {
  const _ResponsiveSummary();

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        Expanded(child: SizedBox(height: 30, child: _PublicationLeaf())),

        Expanded(child: SizedBox(height: 30, child: _PublicationLeaf())),
      ],
    );
  }
}

class _ReloadedStackSlot extends StatelessWidget {
  const _ReloadedStackSlot(this.positioned, this.buildAction, {this.invalid});

  final bool Function() positioned;
  final Widget Function() buildAction;
  final bool Function()? invalid;

  @override
  Widget build(BuildContext context) {
    final action = buildAction();
    return _PublicationGroup(
      child: SizedBox(
        width: 200,
        height: 200,

        child: Stack(
          alignment: Alignment.center,

          children: [
            const _ShellCounter('Retained'),

            if (invalid?.call() == true)
              Center(child: Positioned(top: 10, child: action))
            else if (positioned())
              Positioned(top: 10, child: Center(child: action))
            else
              Center(widthFactor: 1, heightFactor: 1, child: action),

            const Positioned(bottom: 0, child: Text('Stable suffix')),
          ],
        ),
      ),
    );
  }
}

class _NestedRuleReloadFixture extends StatelessWidget {
  const _NestedRuleReloadFixture(
    this.visible, {
    this.trailingHeight,
    this.panelColor,
  });

  final bool Function() visible;
  final double Function()? trailingHeight;
  final Color Function()? panelColor;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topLeft,

      child: SizedBox(
        width: 300,
        height: 350,

        child: ListView(
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.all(Radius.circular(12)),

              child: Container(
                decoration: const BoxDecoration(color: Color(0xffeeffee)),

                child: Column(
                  mainAxisSize: MainAxisSize.min,

                  children: [
                    Container(
                      color: panelColor?.call() ?? const Color(0xffdddddd),

                      child: Column(
                        mainAxisSize: MainAxisSize.min,

                        children: [
                          if (visible())
                            Container(
                              key: const ValueKey('rule'),
                              width: 150,
                              height: 8,
                              color: const Color(0xff176c42),
                            ),

                          const SizedBox(height: 12),

                          const _ShellCounter('Retained'),
                        ],
                      ),
                    ),

                    SizedBox(height: trailingHeight?.call() ?? 16),
                  ],
                ),
              ),
            ),

            const _ShellCounter('Sibling'),
          ],
        ),
      ),
    );
  }
}

class _DividerReloadFixture extends StatelessWidget {
  const _DividerReloadFixture({
    required this.showDivider,
    required this.keyed,
    required this.refill,
  });

  final bool Function() showDivider;
  final bool keyed;
  final bool refill;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topLeft,

      child: _PublicationGroup(
        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            if (showDivider())
              Container(
                key: keyed ? const ValueKey('divider') : null,
                width: 150,
                height: 8,
                color: const Color(0xff176c42),
              )
            else if (refill)
              SizedBox(key: keyed ? const ValueKey('refill') : null, height: 3),

            const SizedBox(height: 12),

            const _ShellCounter('Retained'),
          ],
        ),
      ),
    );
  }
}

class _CoupledPublicationRoot extends StatefulWidget {
  const _CoupledPublicationRoot(this.onReady);

  final void Function(_CoupledPublicationState) onReady;

  @override
  State<_CoupledPublicationRoot> createState() => _CoupledPublicationState();
}

class _CoupledPublicationState extends State<_CoupledPublicationRoot> {
  bool removed = false;
  int taps = 0;
  int removedTaps = 0;

  @override
  void initState() {
    super.initState();
    widget.onReady(this);
  }

  void remove() => setState(() => removed = true);

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topLeft,
    child: _PublicationGroup(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!removed)
            SizedBox(
              key: const ValueKey('removed'),
              width: 100,
              height: 50,
              child: _PublicationLeaf(onPressed: () => removedTaps++),
            ),

          SizedBox(
            key: const ValueKey('retained'),
            width: 100,
            height: 50,
            child: _PublicationLeaf(onPressed: () => taps++),
          ),
        ],
      ),
    ),
  );
}

Uint8List _publicationEvent(
  NativePublicationIdentity identity,
  int revision,
  int tag,
  int phase,
) {
  final data = ByteData(60);
  data.setUint16(0, 1, Endian.little);
  data.setUint8(2, tag);
  data.setUint32(3, 53, Endian.little);
  data.setUint64(7, identity.sessionEpoch, Endian.little);
  data.setUint64(15, identity.boundaryNodeId.value, Endian.little);
  data.setUint64(23, identity.publicationId, Endian.little);
  data.setUint64(31, identity.expectedPublishedGeneration, Endian.little);
  data.setUint64(39, identity.candidateRootId.value, Endian.little);
  data.setUint64(47, revision, Endian.little);
  data.setUint8(55, phase);
  return data.buffer.asUint8List();
}

void _publishPendingOrdinaryEntries(
  _MockBindings bindings,
  _FakeAdapter adapter,
) {
  final session = activeSessionForTesting!;
  final held = session.engine.committedSnapshot;
  final open = bindings.batches
      .expand((batch) => batch.mutations)
      .whereType<PublicationOpenMutation>()
      .last;
  final stage = bindings.batches
      .expand((batch) => batch.mutations)
      .whereType<PublicationStageMutation>()
      .last;
  expect(open.identity.candidateRootId.value, 0);
  expect(stage.mutations, isEmpty);
  expect(
    held.nodes.values.map((node) => node.properties['text']),
    contains(const NativeValue.string('Searching documents…')),
  );

  bindings.dispatchNativeEvent(
    open.identity.boundaryNodeId.value,
    'publication',
    _publicationEvent(open.identity, stage.stageRevision, 1, 2),
  );
  adapter.drain();
  final publish = bindings.batches
      .expand((batch) => batch.mutations)
      .whereType<PublicationPublishMutation>()
      .last;
  expect(publish.mutations.whereType<RemoveChildMutation>(), isNotEmpty);
  expect(session.engine.committedSnapshot, same(held));
  bindings.dispatchNativeEvent(
    open.identity.boundaryNodeId.value,
    'publication',
    _publicationEvent(open.identity, stage.stageRevision + 1, 2, 4),
  );
  expect(session.engine.committedSnapshot, same(held));
  bindings.dispatchNativeEvent(
    open.identity.boundaryNodeId.value,
    'publication',
    _publicationEvent(open.identity, stage.stageRevision, 2, 4),
  );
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

var _reloadThemeColor = Colors.black;
State? _themeState;
Brightness? _observedThemeBrightness;
bool? _observedThemeContrast;
bool? _observedThemeMotion;

class _ReloadableTheme extends StatefulWidget {
  const _ReloadableTheme();

  @override
  State<_ReloadableTheme> createState() => _ReloadableThemeState();
}

class _ReloadableThemeState extends State<_ReloadableTheme> {
  @override
  Widget build(BuildContext context) {
    _themeState = this;
    final brightness = MediaQuery.platformBrightnessOf(context);
    _observedThemeBrightness = brightness;
    _observedThemeContrast = MediaQuery.highContrastOf(context);
    _observedThemeMotion = MediaQuery.disableAnimationsOf(context);
    return Theme(
      data: ThemeData(
        brightness: brightness,
        backgroundColor: _reloadThemeColor,
      ),
      child: const _ThemeContainer(),
    );
  }
}

class _ThemeContainer extends StatelessWidget {
  const _ThemeContainer();

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(color: Theme.backgroundColorOf(context)),
  );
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

class _AsyncSearchResults extends StatefulWidget {
  const _AsyncSearchResults(this.ready);

  final void Function(_AsyncSearchResultsState) ready;

  @override
  State<_AsyncSearchResults> createState() => _AsyncSearchResultsState();
}

class _AsyncSearchResultsState extends State<_AsyncSearchResults> {
  bool loading = true;
  final completion = Completer<List<String>>();
  List<String> rows = const [];

  @override
  void initState() {
    super.initState();
    widget.ready(this);
    completion.future.then((value) {
      if (!mounted) return;
      setState(() {
        loading = false;
        rows = value;
      });
    });
  }

  void beginReload() => setState(() => loading = true);

  void finishReload(List<String> value) => setState(() {
    rows = value;
    loading = false;
  });

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (loading) const Text('Searching documents…'),
      Expanded(
        child: ListView(
          children: [for (final row in rows) Text(row, key: ValueKey(row))],
        ),
      ),
    ],
  );
}

class _ButtonContextMeasurement extends IntrinsicMeasurementService {
  int platform = 1;
  int? osMajorVersion;
  int iosMappingVersion = 1;
  int appBarButtonHostingVersion = 0;
  int subtreeVersion = 0;
  int searchVersion = 0;
  int detachedSearchVersion = 0;
  int navigationOptions = 0;
  int glassVersion = 0;
  int labelButtonVariantsVersion = 0;
  int serial = 1;
  int contextQueries = 0;
  int fits = 0;
  bool failContext = false;
  String locale = 'en';
  MeasurementResult Function(ParagraphMeasurementRequest)? paragraph;
  double Function(String configuration)? navigationBarHeight;

  @override
  double measureNavigationBar({
    required double width,
    required double maxHeight,
    required String configuration,
  }) => navigationBarHeight!(configuration);

  @override
  ConfiguredButtonMeasurementContext queryButtonContext() {
    contextQueries++;
    if (failContext) throw StateError('context unavailable');
    return ConfiguredButtonMeasurementContext(
      nativeButtonTypographyVersion: 1,
      nativeButtonIconMetricsVersion: 1,
      appBarButtonHostingVersion: appBarButtonHostingVersion,
      appBarSubtreeVersion: subtreeVersion,
      appBarSearchVersion: searchVersion,
      appBarSearchResultsLifecycleVersion: searchVersion,
      searchResultsReleasePublication: searchVersion,
      detachedSearchVersion: detachedSearchVersion,
      navigationBarOptionsVersion: navigationOptions,
      iosGlassVersion: glassVersion,
      labelButtonVariantsVersion: labelButtonVariantsVersion,
      platform: platform,
      mappingVersion: platform == 2 ? 3 : iosMappingVersion,
      metricContextSerial: serial,
      density: 2,
      locale: locale,
      resourceIdentity: 'native fixture',
      osMajorVersion: osMajorVersion,
      osMinorVersion: osMajorVersion == null ? null : 0,
      osPatchVersion: osMajorVersion == null ? null : 0,
      staticAppBarMeasurementVersion: platform == 2
          ? (searchVersion == 0 ? 2 : 3)
          : 0,
    );
  }

  @override
  MeasurementResult measureAppBar(StaticAppBarMeasurementRequest request) {
    request.validate();
    return MeasurementResult(size: Size(request.width, 61));
  }

  @override
  MeasurementResult measureButton(ConfiguredButtonMeasurementRequest request) {
    expect(request.context.metricContextSerial, serial);
    expect(request.context.locale, locale);
    fits++;
    return const MeasurementResult(size: Size(82, 31));
  }

  @override
  MeasurementResult measure(MeasurementRequest request) =>
      const MeasurementResult(size: Size(50, 20));

  @override
  MeasurementResult measureParagraph(ParagraphMeasurementRequest request) =>
      paragraph?.call(request) ?? measure(request.text);

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) =>
      requests.map(measure).toList();
}

class _ResultsLifetimeProbe extends StatefulWidget {
  const _ResultsLifetimeProbe({
    required this.controller,
    required this.ready,
    super.key,
  });

  final AppBarSearchController controller;
  final void Function(_ResultsLifetimeProbeState) ready;

  @override
  State<_ResultsLifetimeProbe> createState() => _ResultsLifetimeProbeState();
}

class _ResultsLifetimeProbeState extends State<_ResultsLifetimeProbe> {
  bool disposed = false;
  int edits = 0;

  void _changed() {
    edits++;
  }

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
    widget.ready(this);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    disposed = true;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      TextButton(onPressed: () {}, child: const Text('Result lifetime'));
}

class _QueryCompositionOwner extends StatefulWidget {
  const _QueryCompositionOwner({
    required this.controller,
    required this.builder,
    required this.ready,
  });

  final AppBarSearchController controller;
  final Widget Function(BuildContext, String) builder;
  final void Function(_QueryCompositionOwnerState) ready;

  @override
  State<_QueryCompositionOwner> createState() => _QueryCompositionOwnerState();
}

class _QueryCompositionOwnerState extends State<_QueryCompositionOwner> {
  bool retain = true;
  AppBarSearchController? replacement;

  @override
  void initState() {
    super.initState();
    widget.ready(this);
  }

  void retention(bool value) => setState(() => retain = value);
  void refresh() => setState(() {});
  void replace(AppBarSearchController value) =>
      setState(() => replacement = value);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      search: AppBarSearch(
        controller: replacement ?? widget.controller,
        retainResultsOnClose: retain,
        resultsBuilder: widget.builder,
      ),
    ),
    body: const Text('Origin'),
  );
}

class _SystemThemeReader extends StatelessWidget {
  const _SystemThemeReader(this.onTheme);

  final void Function(ThemeData) onTheme;

  @override
  Widget build(BuildContext context) {
    onTheme(Theme.of(context));
    return const Text('Palette probe');
  }
}

String _systemColorsFixture(int light, int dark) {
  const roles = '''primary onPrimary primaryContainer onPrimaryContainer
primaryFixed primaryFixedDim onPrimaryFixed onPrimaryFixedVariant
secondary onSecondary secondaryContainer onSecondaryContainer
secondaryFixed secondaryFixedDim onSecondaryFixed onSecondaryFixedVariant
tertiary onTertiary tertiaryContainer onTertiaryContainer
tertiaryFixed tertiaryFixedDim onTertiaryFixed onTertiaryFixedVariant
error onError errorContainer onErrorContainer surface onSurface surfaceDim
surfaceBright surfaceContainerLowest surfaceContainerLow surfaceContainer
surfaceContainerHigh surfaceContainerHighest onSurfaceVariant outline
outlineVariant shadow scrim inverseSurface onInverseSurface inversePrimary
surfaceTint''';
  Map<String, int> palette(int value) => {
    for (final role in roles.split(RegExp(r'\s+'))) role: value,
    'surface': value + 0x100,
  };
  return jsonEncode({
    'version': 1,
    'light': palette(light),
    'dark': palette(dark),
  });
}

class _ImplicitLayoutRow extends StatelessWidget {
  const _ImplicitLayoutRow({
    required this.width,
    this.topPadding = 0,
    this.reduceMotion = false,
    this.duration = const Duration(seconds: 1),
    this.onEnd,
  });

  final double width;
  final double topPadding;
  final bool reduceMotion;
  final Duration duration;
  final VoidCallback? onEnd;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(
      context,
    ).copyWith(disableAnimations: reduceMotion);

    return MediaQuery(
      data: media,

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          AnimatedContainer(
            width: width,
            height: 40,
            color: const Color(0xffbb4422),
            duration: duration,
            onEnd: onEnd,
          ),

          AnimatedPadding(
            padding: EdgeInsets.only(top: topPadding),
            duration: const Duration(seconds: 1),

            child: Container(
              width: 20,
              height: 20,
              color: const Color(0xff446688),
            ),
          ),
        ],
      ),
    );
  }
}

class _ImplicitStackProbe extends StatelessWidget {
  const _ImplicitStackProbe({required this.expanded, required this.direction});

  final bool expanded;
  final TextDirection direction;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: direction,

      child: Stack(
        alignment: Alignment.topLeft,

        children: [
          AnimatedAlign(
            alignment: expanded
                ? AlignmentDirectional.bottomStart
                : Alignment.topLeft,
            widthFactor: expanded ? 3 : 1,
            heightFactor: expanded ? 3 : 1,
            duration: const Duration(seconds: 1),

            child: Container(
              width: 20,
              height: 20,
              color: const Color(0xffbb4422),
            ),
          ),

          AnimatedPositioned.fromRect(
            rect: expanded
                ? const Rect.fromLTWH(60, 160, 40, 60)
                : const Rect.fromLTWH(20, 120, 20, 20),
            duration: const Duration(seconds: 1),

            child: Container(color: const Color(0xff446688)),
          ),

          AnimatedPositionedDirectional(
            start: expanded ? 30 : 10,
            top: expanded ? 50 : 10,
            width: 40,
            height: 20,
            duration: const Duration(seconds: 1),

            child: Container(color: const Color(0xff228866)),
          ),
        ],
      ),
    );
  }
}

void main() {
  group('implicit layout animation', () {
    late _MockBindings bindings;
    late _FakeAdapter adapter;
    late int frameRequests;

    void start({bool displayFrames = true}) {
      frameRequests = 0;
      bindings = _MockBindings();
      if (displayFrames) {
        bindings.requestRuntimeFrame = () => frameRequests++;
      }
      adapter = _FakeAdapter();
      setBootstrapTestOverrides(
        bindings: bindings,
        adapter: adapter,
        viewportSize: const Size(400, 300),
      );
    }

    NativeNode painted(int color) {
      return activeSessionForTesting!.engine.committedSnapshot.nodes.values
          .singleWhere(
            (node) =>
                node.properties['backgroundColor'] == NativeColorValue(color),
          );
    }

    void display(int elapsedMilliseconds) {
      final data = ByteData(8)
        ..setInt64(0, elapsedMilliseconds * 1000, Endian.little);
      bindings.dispatchNativeEvent(
        0,
        '__natively_runtime_frame__',
        data.buffer.asUint8List(),
      );
    }

    tearDown(() {
      activeSessionForTesting?.close();
      clearBootstrapTestOverrides();
    });

    test('coalesces layout, retargets, and delivers after endpoint commit', () {
      start();
      final ends = <double>[];
      runApp(const _ImplicitLayoutRow(width: 80));
      adapter.drain();
      expect(frameRequests, 0);
      final moving = painted(0xffbb4422).id;
      final sibling = painted(0xff446688).id;
      expect(painted(0xff446688).frame.left, 80);

      runApp(
        _ImplicitLayoutRow(
          width: 240,
          topPadding: 40,
          onEnd: () => fail('The superseded run must not end.'),
        ),
      );
      adapter.drain();
      expect(frameRequests, 1);
      display(10000);
      final commits = bindings.batches.length;
      display(10250);
      expect(bindings.batches.length, commits + 1);
      expect(painted(0xffbb4422).frame.width, 120);
      expect(painted(0xff446688).frame.topLeft, const Offset(120, 10));
      bindings.dispatchNativeEvent(0, '__natively_runtime_frame__', null);
      display(10249);
      expect(bindings.batches.length, commits + 1);
      expect(painted(0xffbb4422).id, moving);
      expect(painted(0xff446688).id, sibling);

      adapter.reassembleHook!();
      adapter.drain();
      expect(painted(0xffbb4422).frame.width, 120);
      expect(painted(0xffbb4422).id, moving);

      runApp(
        _ImplicitLayoutRow(
          width: 160,
          topPadding: 40,
          onEnd: () {
            ends.add(painted(0xffbb4422).frame.width);
            runApp(
              const _ImplicitLayoutRow(
                width: 100,
                topPadding: 40,
                duration: Duration.zero,
              ),
            );
          },
        ),
      );
      adapter.drain();
      expect(painted(0xffbb4422).frame.width, 120);
      display(10260);
      display(10510);
      expect(painted(0xffbb4422).frame.width, 130);
      display(11261);
      expect(painted(0xffbb4422).frame.width, 160);
      expect(ends, isEmpty);
      adapter.drain();
      expect(ends, [160]);
      expect(painted(0xffbb4422).frame.width, 100);
      expect(painted(0xffbb4422).id, moving);
    });

    test(
      'Stack positions and alignment factors resolve in either direction',
      () {
        start();
        runApp(
          const _ImplicitStackProbe(
            expanded: false,
            direction: TextDirection.rtl,
          ),
        );
        adapter.drain();
        final rectId = painted(0xff446688).id;
        expect(painted(0xff228866).frame.left, 350);

        runApp(
          const _ImplicitStackProbe(
            expanded: true,
            direction: TextDirection.rtl,
          ),
        );
        adapter.drain();
        display(1000);
        display(1500);
        expect(painted(0xffbb4422).frame.topLeft, const Offset(10, 10));
        expect(painted(0xff446688).frame, const Rect.fromLTWH(40, 140, 30, 40));
        expect(painted(0xff228866).frame, const Rect.fromLTWH(340, 30, 40, 20));

        runApp(
          const _ImplicitStackProbe(
            expanded: true,
            direction: TextDirection.ltr,
          ),
        );
        adapter.drain();
        expect(painted(0xffbb4422).frame.topLeft, const Offset(0, 10));
        expect(painted(0xff228866).frame.left, 20);
        expect(painted(0xff446688).id, rectId);
      },
    );

    test(
      'rounded indicator commits width and fill in the same native frame',
      () {
        start();
        const startColor = Color(0xff204060);
        const endColor = Color(0xff6080a0);
        const radius = BorderRadius.all(Radius.circular(4));
        const duration = Duration(milliseconds: 500);

        void show(bool selected) {
          runApp(
            Center(
              child: AnimatedContainer(
                width: selected ? 24 : 8,
                height: 8,
                duration: duration,
                decoration: BoxDecoration(
                  color: selected ? endColor : startColor,
                  borderRadius: radius,
                ),
              ),
            ),
          );
          adapter.drain();
        }

        show(false);
        final original = painted(startColor.value);
        expect(original.frame.size, const Size(8, 8));
        expect(
          original.properties['borderRadius'],
          const NativeValue.double(4),
        );

        show(true);
        display(1000);
        final commits = bindings.batches.length;
        display(1250);
        expect(bindings.batches.length, commits + 1);
        final halfway = painted(0xff406080);
        expect(halfway.id, original.id);
        expect(halfway.frame.size, const Size(16, 8));
        expect(halfway.properties['borderRadius'], const NativeValue.double(4));
        expect(
          bindings.batches.last.mutations.whereType<SetPropertyMutation>().map(
            (m) => m.name,
          ),
          equals(['backgroundColor']),
        );

        show(false);
        expect(painted(0xff406080).frame.width, 16);
        display(1300);
        display(1425);
        expect(painted(0xff385878).frame.width, 14);
        display(1801);
        expect(painted(startColor.value).frame.size, const Size(8, 8));
        expect(painted(startColor.value).id, original.id);
      },
    );

    test(
      'decoration fields project through the original native property path',
      () {
        start();
        const a = BoxDecoration(
          color: Color(0xff204060),
          borderRadius: BorderRadius.all(Radius.circular(4)),
          border: Border.fromBorderSide(
            BorderSide(width: 2, color: Color(0xff204060)),
          ),
          boxShadow: [
            BoxShadow(
              color: Color(0x40204060),
              offset: Offset(2, 4),
              blurRadius: 2,
            ),
          ],
          gradient: LinearGradient(
            colors: [Color(0xff204060), Color(0xff6080a0)],
          ),
          image: DecorationImage(image: AssetImage('a.png'), opacity: 0.2),
        );
        const b = BoxDecoration(
          borderRadius: BorderRadius.all(Radius.circular(8)),
          border: Border.fromBorderSide(
            BorderSide(width: 6, color: Color(0xff6080a0)),
          ),
          boxShadow: [
            BoxShadow(
              color: Color(0x806080a0),
              offset: Offset(6, 8),
              blurRadius: 6,
              spreadRadius: 2,
            ),
          ],
          gradient: LinearGradient(
            colors: [Color(0xff6080a0), Color(0xff80a0c0), Color(0xffa0c0e0)],
            stops: [0, 0.25, 1],
            begin: Alignment.topLeft,
          ),
          image: DecorationImage(image: AssetImage('a.png'), opacity: 0.8),
        );

        void show(Decoration decoration) {
          runApp(
            Center(
              child: AnimatedContainer(
                width: 48,
                height: 48,
                duration: const Duration(milliseconds: 500),
                decoration: decoration,

                child: const SizedBox.shrink(),
              ),
            ),
          );
          adapter.drain();
        }

        show(a);
        show(b);
        display(1000);
        display(1250);
        final middle = painted(0x80204060);
        final props = middle.properties;
        expect(props['borderRadius'], const NativeValue.double(6));
        expect(props['borderWidth'], const NativeValue.double(4));
        expect(props['borderColor'], const NativeColorValue(0xff406080));
        expect(
          props['shadows'],
          const NativeValue.string('${0x60406080},4.0,6.0,4.0,1.0,0'),
        );
        expect(
          props['gradientType'],
          const NativeValue.string('linear,-1.0,-0.5,1.0,0.0,0'),
        );
        expect(
          props['gradientStops'],
          const NativeValue.string('0.0,0.25,1.0'),
        );
        expect(
          props['gradientColors'],
          const NativeValue.string('${0xff406080},${0xff587898},${0xff80a0c0}'),
        );
        expect(props['imageOpacity'], const NativeValue.double(0.5));
        final uri = props['imageUri'];

        display(1501);
        show(
          const BoxDecoration(
            color: Color(0xff106040),
            shape: BoxShape.circle,
            image: DecorationImage(image: AssetImage('b.png')),
          ),
        );
        display(1600);
        display(1849);
        final beforeSwitch =
            activeSessionForTesting!.engine.committedSnapshot.nodes[middle.id]!;
        expect(beforeSwitch.properties['imageUri'], uri);
        expect(beforeSwitch.properties['shape'], isNull);
        display(1850);
        final afterSwitch =
            activeSessionForTesting!.engine.committedSnapshot.nodes[middle.id]!;
        expect(afterSwitch.properties['imageUri'], isNot(uri));
        expect(
          afterSwitch.properties['shape'],
          NativeValue.int(BoxShape.circle.index),
        );
        expect(afterSwitch.properties['borderRadius'], isNull);
      },
    );

    test(
      'AnimatedContainer follows the Container color/decoration argument contract',
      () {
        const color = Color(0xff204060);
        const duration = Duration.zero;
        final fromColor = AnimatedContainer(color: color, duration: duration);
        expect(fromColor.decoration, const BoxDecoration(color: color));
        expect(
          () => AnimatedContainer(
            color: color,
            decoration: const BoxDecoration(),
            duration: duration,
          ),
          throwsA(isA<AssertionError>()),
        );
      },
    );

    test('older hosts still commit the endpoint before completion', () {
      start(displayFrames: false);
      var ends = 0;
      runApp(const _ImplicitLayoutRow(width: 80));
      adapter.drain();

      runApp(
        _ImplicitLayoutRow(
          width: 160,
          onEnd: () {
            expect(painted(0xff446688).frame.left, 160);
            ends++;
          },
        ),
      );
      adapter.scheduled.removeAt(0)();
      expect(painted(0xffbb4422).frame.width, 160);
      expect(ends, 0);
      adapter.drain();
      expect(ends, 1);
      expect(frameRequests, 0);
    });

    test('reduced motion follows the pinned five-percent duration', () {
      start();
      var ends = 0;
      runApp(const _ImplicitLayoutRow(width: 80, reduceMotion: true));
      adapter.drain();
      runApp(
        _ImplicitLayoutRow(width: 160, reduceMotion: true, onEnd: () => ends++),
      );
      adapter.drain();
      display(1000);
      display(1025);
      expect(painted(0xffbb4422).frame.width, 120);
      expect(ends, 0);
      display(1051);
      expect(painted(0xffbb4422).frame.width, 160);
      adapter.drain();
      expect(ends, 1);
    });

    test('a timestamped display pulse still services a lazy scroll update', () {
      start(displayFrames: false);
      final built = <int>{};
      runApp(
        ListView.builder(
          itemCount: 100,
          itemExtent: 40,
          padding: EdgeInsets.zero,

          itemBuilder: (_, index) {
            built.add(index);
            return SizedBox(height: 40, child: Text('Item $index'));
          },
        ),
      );
      adapter.drain();
      final scroll = activeSessionForTesting!
          .engine
          .committedSnapshot
          .nodes
          .values
          .singleWhere((node) => node.properties['contentHeight'] != null);
      expect(built, isNot(contains(50)));

      final offset = ByteData(8)..setFloat64(0, 2000, Endian.little);
      bindings.dispatchNativeEvent(
        scroll.id.value,
        'scroll',
        offset.buffer.asUint8List(),
      );
      expect(built, isNot(contains(50)));
      display(1000);
      expect(built, contains(50));
      expect(frameRequests, 0);
    });

    test(
      'removal and hot restart discard queued completion and frame work',
      () {
        start();
        var ends = 0;
        runApp(const _ImplicitLayoutRow(width: 80));
        adapter.drain();
        runApp(_ImplicitLayoutRow(width: 160, onEnd: () => ends++));
        adapter.drain();
        display(1000);
        display(1025);

        runApp(const SizedBox.shrink());
        adapter.drain();
        final requests = frameRequests;
        display(3000);
        expect(frameRequests, requests);
        expect(ends, 0);

        runApp(const _ImplicitLayoutRow(width: 80));
        adapter.drain();
        runApp(_ImplicitLayoutRow(width: 160, onEnd: () => ends++));
        adapter.drain();
        display(4000);
        display(5001);
        expect(ends, 0);
        adapter.restartHook!();
        expect(activeSessionForTesting, isNull);
        adapter.drain();
        expect(ends, 0);
        expect(bindings.dispatcherRegistered, isFalse);
      },
    );
  });

  for (final (mode, brightness, useSystemColors, hasSystemColors, hasFallback)
      in [
        (ThemeMode.light, Brightness.light, true, true, true),
        (ThemeMode.dark, Brightness.dark, true, true, false),
        (ThemeMode.light, Brightness.light, false, true, true),
        (ThemeMode.light, Brightness.light, true, false, true),
      ]) {
    test(
      'app palette follows $mode, opt-in=$useSystemColors, system=$hasSystemColors',
      () async {
        final bindings = _MockBindings()
          ..systemColorSchemes = hasSystemColors
              ? _systemColorsFixture(0xff101010, 0xff808080)
              : null;
        final fallback = hasFallback
            ? ColorScheme.fromSeed(
                seedColor: const Color(0xff123456),
                brightness: brightness,
              )
            : null;
        final theme = ThemeData(
          brightness: brightness,
          useSystemColors: useSystemColors,
          colorScheme: fallback,
          accentColor: const Color(0xff0011aa),
          backgroundColor: const Color(0xff0011bb),
        );
        final observations = <ThemeData>[];
        final fixture = _MountedIngressFixture(
          null,
          hostBindings: bindings,
          body: NativeApp(
            theme: theme,
            darkTheme: mode == ThemeMode.dark ? theme : null,
            themeMode: mode,

            home: _SystemThemeReader(observations.add),
          ),
        );
        addTearDown(() {
          activeSessionForTesting?.close();
          clearBootstrapTestOverrides();
        });
        await fixture.settleNext();

        final followsSystem = useSystemColors && hasSystemColors;
        final starting = brightness == Brightness.light
            ? 0xff101010
            : 0xff808080;
        expect(
          observations.last.colorScheme?.primary,
          followsSystem ? Color(starting) : fallback?.primary,
        );
        if (followsSystem) {
          expect(
            observations.last.colorScheme!.surface,
            Color(starting + 0x100),
          );
        }
        expect(observations.last.brightness, brightness);
        expect(observations.last.accentColor, theme.accentColor);
        expect(observations.last.backgroundColor, theme.backgroundColor);
        final count = observations.length;

        final unchangedEnvironment = NativeEnvironmentCodec.encodeRoot(
          bindings.testEnvironment!,
        );
        bindings.dispatchNativeEvent(
          0,
          '__natively_environment__',
          unchangedEnvironment,
        );
        await fixture.pump();
        final afterUnchangedEnvironment = observations.length;

        if (hasSystemColors) {
          bindings.systemColorSchemes = _systemColorsFixture(
            0xff303030,
            0xffc0c0c0,
          );
        }
        bindings.dispatchNativeEvent(
          0,
          '__natively_environment__',
          unchangedEnvironment,
        );
        await fixture.pump();

        final updated = brightness == Brightness.light
            ? 0xff303030
            : 0xffc0c0c0;
        expect(
          observations.last.colorScheme?.primary,
          followsSystem ? Color(updated) : fallback?.primary,
        );
        expect(observations.last.accentColor, theme.accentColor);
        expect(observations.last.backgroundColor, theme.backgroundColor);
        expect(observations.last.brightness, brightness);
        expect(observations.length > afterUnchangedEnvironment, followsSystem);
        expect(afterUnchangedEnvironment, count);

        bindings.systemColorSchemes = null;
        bindings.dispatchNativeEvent(
          0,
          '__natively_environment__',
          unchangedEnvironment,
        );
        await fixture.pump();
        expect(observations.last.colorScheme, fallback);
      },
    );
  }

  group('acknowledged ordinary editor focus', () {
    late _MockBindings bindings;
    late _FakeAdapter adapter;
    late FocusNode focus;
    late TextEditingController editor;
    late NativelyEngine engine;
    late NativeNodeId editorId;

    List<SetPropertyMutation> focusMutations() => bindings.batches
        .expand((batch) => batch.mutations)
        .whereType<SetPropertyMutation>()
        .where((mutation) => mutation.name == 'isFocused')
        .toList();

    setUp(() {
      bindings = _MockBindings();
      adapter = _FakeAdapter();
      focus = FocusNode();
      editor = TextEditingController();
      setBootstrapTestOverrides(bindings: bindings, adapter: adapter);
      runApp(
        SizedBox(
          width: 250,
          height: 60,

          child: TextField(focusNode: focus, controller: editor),
        ),
      );
      adapter.drain();
      engine = activeSessionForTesting!.engine;
      editorId = engine.committedSnapshot.nodes.values
          .singleWhere((node) => node.eventTypes.contains('focusChange'))
          .id;
      bindings.batches.clear();
    });

    tearDown(() {
      if (engine.rootElement?.isActive == false) engine.rootElement!.activate();
      activeSessionForTesting?.close();
      if (!focus.isDisposed) focus.dispose();
      editor.dispose();
    });

    test(
      'focus applies synchronously once after configuration, while idle',
      () {
        final states = <EngineState>[];
        bindings.onApply = () => states.add(engine.state);
        focus.requestFocus();
        engine.flush();

        expect(focusMutations().map((mutation) => mutation.value), [
          const NativeBoolValue(true),
        ]);
        expect(states.last, EngineState.idle);
        engine.flush();
        adapter.drain();
        expect(focusMutations(), hasLength(1));
      },
    );

    for (final invalidation in [
      'superseded',
      'cleared',
      'disposed',
      'inactive root',
      'native observation',
      'ABA',
    ]) {
      test('$invalidation request cannot execute after acknowledgement', () {
        final event = NativeEventDescriptor(
          nodeId: editorId,
          eventType: 'invalidate',
        );
        var invalidated = false;
        engine.registerEventCallback(event, (_) {
          switch (invalidation) {
            case 'superseded':
            case 'cleared':
              focus.unfocus();
            case 'disposed':
              focus.dispose();
            case 'inactive root':
              engine.rootElement!.deactivate();
            case 'native observation':
              Function.apply(
                (engine.rootElement! as NativeControlRootElement)
                    .nativeControl(editorId)!
                    .callbacks['focusChange']!,
                [
                  Uint8List.fromList([0]),
                ],
              );
            case 'ABA':
              focus.unfocus();
              focus.requestFocus();
          }
        });
        bindings.onApply = () {
          if (invalidated) return;
          invalidated = true;
          engine.dispatchEvent(event);
        };
        editor.text = 'configuration must precede the effect';
        focus.requestFocus();
        engine.flush();

        expect(focusMutations(), isEmpty);
        bindings.onApply = null;
        if (invalidation == 'ABA') {
          engine.flush();
          expect(focusMutations().map((mutation) => mutation.value), [
            const NativeBoolValue(true),
          ]);
          engine.flush();
          expect(focusMutations(), hasLength(1));
        }
        if (invalidation == 'native observation') {
          engine.flush();
          expect(
            focusMutations(),
            isEmpty,
            reason: 'Do not replay an adopted native focus value',
          );
        }
      });
    }

    test('already consumed result cannot execute a focus request twice', () {
      final original =
          engine.materializer! as IncrementalNativeTreeMaterializer;
      void Function()? captured;
      engine.materializer = DelegateNativeTreeMaterializer(
        original.materialise,
        materialiseIncrementalCallback: (element, previous) {
          final result = original.materialiseIncremental(
            rootElement: element,
            previous: previous,
          );
          captured = result.afterCommit;
          return result;
        },
      );
      focus.requestFocus();
      engine.flush();
      expect(focusMutations(), hasLength(1));
      captured!();
      captured!();
      expect(focusMutations(), hasLength(1));
    });

    test('failed configuration cannot apply focus', () {
      focus.requestFocus();
      bindings.failCommit = true;
      expect(engine.flush, throwsStateError);
      expect(focusMutations(), isEmpty);
      bindings.failCommit = false;
      focus.unfocus();
      engine.flush();
      expect(
        focusMutations().any(
          (mutation) => mutation.value == const NativeBoolValue(true),
        ),
        isFalse,
      );
    });

    test(
      'effect failure is surfaced without configuration rollback or retry',
      () {
        focus.requestFocus();
        bindings.onApply = () {
          if (engine.state == EngineState.idle) {
            throw StateError('effect failed');
          }
        };
        expect(engine.flush, throwsStateError);
        expect(engine.hasPendingFailedCommit, isFalse);
        expect(
          engine.committedSnapshot[editorId]!.properties['isFocused'],
          const NativeBoolValue(true),
        );
        bindings.onApply = null;
        engine.flush();
        adapter.drain();
        expect(focusMutations(), isEmpty);
      },
    );
  });

  group('editor focus hand-off', () {
    late _MockBindings bindings;
    late _FakeAdapter adapter;
    late FocusNode first;
    late FocusNode second;
    late NativelyEngine engine;

    setUp(() {
      bindings = _MockBindings();
      adapter = _FakeAdapter();
      first = FocusNode();
      second = FocusNode();
      setBootstrapTestOverrides(bindings: bindings, adapter: adapter);
      runApp(
        Column(
          children: [
            SizedBox(
              width: 250,
              height: 60,
              child: TextField(focusNode: first),
            ),

            SizedBox(
              width: 250,
              height: 60,
              child: TextField(focusNode: second),
            ),
          ],
        ),
      );
      adapter.drain();
      engine = activeSessionForTesting!.engine;
    });

    tearDown(() {
      activeSessionForTesting?.close();
      first.dispose();
      second.dispose();
    });

    test('moving focus is one native batch with the gaining editor first', () {
      final editors = engine.committedSnapshot.nodes.values
          .where((node) => node.eventTypes.contains('focusChange'))
          .toList();
      expect(editors, hasLength(2));

      first.requestFocus();
      engine.flush();
      bindings.batches.clear();

      // UIKit hands the first responder and its keyboard to the destination
      // only when the destination acquires focus while the old editor still
      // holds it. A separate or earlier resign starts a keyboard hide.
      second.requestFocus();
      engine.flush();

      final focusBatches = bindings.batches
          .map(
            (batch) => batch.mutations
                .whereType<SetPropertyMutation>()
                .where((mutation) => mutation.name == 'isFocused')
                .map((mutation) => (mutation.id, mutation.value))
                .toList(),
          )
          .where((focus) => focus.isNotEmpty)
          .toList();
      expect(focusBatches, [
        [
          (editors[1].id, const NativeBoolValue(true)),
          (editors[0].id, const NativeBoolValue(false)),
        ],
      ]);
    });
  });

  for (final variant in [
    'glass',
    'filled',
    'tonal',
    'outlined',
    'elevated',
    'text',
  ]) {
    test('reassembly can replace one unkeyed Stack slot around $variant', () {
      final bindings = _MockBindings()..buttonAbi = 3;
      final adapter = _FakeAdapter();
      final reports = <FrameworkErrorDetails>[];
      setFrameworkErrorObserver(reports.add);
      setBootstrapTestOverrides(
        bindings: bindings,
        adapter: adapter,
        measurementService: _ButtonContextMeasurement()
          ..osMajorVersion = 27
          ..iosMappingVersion = 9
          ..glassVersion = 2
          ..labelButtonVariantsVersion = 1,
      );

      var positioned = true;
      var taps = 0;
      void tap() => taps++;
      const label = Text('Action');
      runApp(
        _ReloadedStackSlot(
          () => positioned,
          () => switch (variant) {
            'glass' => GlassContainer(
              child: TextButton(onPressed: tap, child: label),
            ),
            'filled' => FilledButton(onPressed: tap, child: label),
            'tonal' => FilledButton.tonal(onPressed: tap, child: label),
            'outlined' => OutlinedButton(onPressed: tap, child: label),
            'elevated' => ElevatedButton(onPressed: tap, child: label),
            _ => label,
          },
        ),
      );
      adapter.drain();
      final session = activeSessionForTesting!;
      final engine = session.engine;
      NativeNode nodeWith(String property, String value) =>
          engine.committedSnapshot.nodes.values.singleWhere(
            (node) => node.properties[property] == NativeValue.string(value),
          );
      NativeNode action() =>
          nodeWith(variant == 'text' ? 'text' : 'title', 'Action');
      NativeNode slotRoot(NativeNode action) => variant == 'glass'
          ? engine.committedSnapshot[action.parentId!]!
          : action;

      final retained = nodeWith('title', 'Retained 0').id;
      final suffix = nodeWith('text', 'Stable suffix').id;
      final initial = action();
      final initialTop = slotRoot(initial).dartFrame!.top;
      if (variant == 'glass') {
        expect(slotRoot(initial).viewType.value, 'GlassContainer');
      }
      bindings.dispatchNativeEvent(retained.value, 'onPressed', null);
      adapter.drain();

      var oldAction = initial;
      for (final next in [false, true]) {
        positioned = next;
        bindings.batches.clear();
        adapter.reassembleHook!();
        adapter.drain();

        expect(reports, isEmpty);
        expect(activeSessionForTesting, same(session));
        expect(bindings.resetCount, 1);
        expect(session.rootElement.openPublicationIdentity, isNull);
        final batch = bindings.batches.single;
        final current = action();
        expect(current.id, isNot(oldAction.id));
        expect(engine.committedSnapshot.contains(oldAction.id), isFalse);
        expect(
          batch.mutations.whereType<DeleteNodeMutation>().map((m) => m.id),
          contains(oldAction.id),
        );
        expect(
          batch.mutations.whereType<CreateNodeMutation>().map((m) => m.id),
          contains(current.id),
        );
        expect(nodeWith('title', 'Retained 1').id, retained);
        expect(nodeWith('text', 'Stable suffix').id, suffix);
        expect(
          slotRoot(current).dartFrame!.top,
          next ? initialTop : greaterThan(initialTop),
        );

        if (variant != 'text') {
          bindings.dispatchNativeEvent(oldAction.id.value, 'onPressed', null);
          bindings.dispatchNativeEvent(current.id.value, 'onPressed', null);
          adapter.drain();
          expect(taps, next ? 2 : 1);
        }
        oldAction = current;
      }
    });
  }

  for (final initiallyPositioned in [true, false]) {
    test(
      'reassembly recovers after correcting a failed Stack slot (positioned=$initiallyPositioned)',
      () {
        final bindings = _MockBindings()..buttonAbi = 3;
        final adapter = _FakeAdapter();
        final reports = <FrameworkErrorDetails>[];
        setFrameworkErrorObserver(reports.add);
        setBootstrapTestOverrides(
          bindings: bindings,
          adapter: adapter,
          measurementService: _ButtonContextMeasurement(),
        );

        var invalid = false;
        var positioned = initiallyPositioned;
        var taps = 0;
        runApp(
          _ReloadedStackSlot(
            () => positioned,
            () => TextButton(
              onPressed: () => taps++,

              child: const Text('Action'),
            ),
            invalid: () => invalid,
          ),
        );
        adapter.drain();
        final session = activeSessionForTesting!;
        final engine = session.engine;
        NativeNode button(String label) =>
            engine.committedSnapshot.nodes.values.singleWhere(
              (node) => node.properties['title'] == NativeValue.string(label),
            );
        final retained = button('Retained 0').id;
        final action = button('Action');

        bindings.dispatchNativeEvent(retained.value, 'onPressed', null);
        adapter.drain();
        final lastPublished = engine.committedSnapshot;

        invalid = true;
        bindings.batches.clear();
        adapter.reassembleHook!();
        adapter.drain();
        expect(
          reports.single.exception.toString(),
          contains('actual nearest layout ancestor: Center'),
        );
        expect(reports.single.operation, 'build');
        expect(engine.committedSnapshot, same(lastPublished));
        expect(bindings.batches, isEmpty);

        invalid = false;
        positioned = !initiallyPositioned;
        adapter.reassembleHook!();
        adapter.drain();
        expect(reports, hasLength(1));
        expect(activeSessionForTesting, same(session));
        expect(bindings.resetCount, 1);
        expect(button('Retained 1').id, retained);
        final corrected = button('Action');
        expect(corrected.id, isNot(action.id));
        expect(
          corrected.dartFrame!.top,
          initiallyPositioned
              ? greaterThan(action.dartFrame!.top)
              : lessThan(action.dartFrame!.top),
        );
        bindings.dispatchNativeEvent(corrected.id.value, 'onPressed', null);
        adapter.drain();
        expect(taps, 1);
      },
    );
  }

  for (final keyed in [false, true]) {
    test(
      'responsive Flex replaces multiple siblings at once (keyed: $keyed)',
      () {
        final bindings = _MockBindings()..buttonAbi = 3;
        final adapter = _FakeAdapter();
        final reports = <FrameworkErrorDetails>[];
        setFrameworkErrorObserver(reports.add);
        setBootstrapTestOverrides(
          bindings: bindings,
          adapter: adapter,
          measurementService: _ButtonContextMeasurement(),
        );

        runApp(_ResponsiveFlexFixture(keyed: keyed));
        adapter.drain();
        final session = activeSessionForTesting!;
        final environment = session.currentMediaQueryData;

        NativeNode buttonIn(NativeTreeSnapshot snapshot) => snapshot
            .nodes
            .values
            .singleWhere((node) => node.viewType.value == 'TextButton');

        for (final width in [700.0, 393.0, 700.0]) {
          final previous = buttonIn(session.engine.committedSnapshot);
          session.updateEnvironment(
            environment.copyWith(size: Size(width, 852)),
            TextDirection.ltr,
          );
          adapter.drain();

          expect(reports.map((error) => error.exception), isEmpty);
          final button = buttonIn(session.engine.committedSnapshot);
          expect(button.id, isNot(previous.id));
          expect(button.frame.top, width > 600 ? 50.0 : 0.0);
          expect(session.rootElement.openPublicationIdentity, isNull);
        }
      },
    );
  }

  test('an unchanged rejected publication refill reports once', () {
    final bindings = _MockBindings()..buttonAbi = 3;
    final adapter = _FakeAdapter();
    final reports = <FrameworkErrorDetails>[];
    setFrameworkErrorObserver(reports.add);
    setBootstrapTestOverrides(
      bindings: bindings,
      adapter: adapter,
      measurementService: _ButtonContextMeasurement(),
    );

    runApp(const _OrdinaryRefillFixture(_PublicationLeaf()));
    adapter.drain();
    final session = activeSessionForTesting!;
    final published = session.engine.committedSnapshot;

    runApp(const _OrdinaryRefillFixture(null));
    adapter.drain();
    final open = session.rootElement.openPublicationIdentity!;
    expect(open.candidateRootId.value, 0);
    expect(session.rootElement.hasPublicationStageFor(open), isTrue);
    final acceptedBatchCount = bindings.batches.length;
    expect(reports, isEmpty);

    const firstRefill = _OrdinaryRefillFixture(
      DecoratedBox(key: ValueKey('first refill'), decoration: BoxDecoration()),
    );
    runApp(firstRefill);
    adapter.drain();
    final reportsAfterReplacement = reports.length;
    void retryUnchangedProjection() {
      session.rootElement.markNativeStructureChanged();
      session.runtimeSession.requestFlush();
      adapter.drain();
    }

    retryUnchangedProjection();
    printOnFailure(
      'reports after replacement: $reportsAfterReplacement, '
      'after explicit frame: ${reports.length}',
    );
    expect(reports, hasLength(1));
    expect(reports.single.operation, 'native projection');
    expect(reports.single.exception, isA<StateError>());
    expect(
      reports.single.context,
      contains('The removal already accepted OPEN.'),
    );
    expect(
      reports.single.context,
      contains('Published child ancestry: _PublicationLeaf'),
    );
    expect(
      reports.single.context,
      contains('Refill widget ancestry: DecoratedBox'),
    );
    expect(reports.single.context, contains('_OrdinaryRefillFixture'));
    expect(reports.single.context, isNot(contains('bootstrap_test.dart:')));
    expect(
      reports.single.exception.toString(),
      contains(
        'Unopened replacement must refill the original ordinary slot only.',
      ),
    );
    expect(
      reports.single.stack.toString(),
      contains(
        'NativeControlRootElement._normalizeUnopenedSameSlotReplacement',
      ),
    );
    expect(session.engine.committedSnapshot, same(published));
    expect(bindings.batches, hasLength(acceptedBatchCount));

    session.rootElement.markNativeStructureChanged();
    expect(session.engine.flush, throwsStateError);
    expect(reports, hasLength(1));

    runApp(
      const _OrdinaryRefillFixture(
        DecoratedBox(
          key: ValueKey('distinct refill'),
          decoration: BoxDecoration(),
        ),
      ),
    );
    adapter.drain();
    expect(reports, hasLength(2));
    retryUnchangedProjection();
    expect(reports, hasLength(2));
    expect(session.engine.committedSnapshot, same(published));
    expect(bindings.batches, hasLength(acceptedBatchCount));

    runApp(const _OrdinaryRefillFixture(null));
    adapter.drain();
    expect(reports, hasLength(2));
    runApp(firstRefill);
    adapter.drain();
    expect(reports, hasLength(3));
    retryUnchangedProjection();
    expect(reports, hasLength(3));

    runApp(const _OrdinaryRefillFixture(null));
    adapter.drain();
    final stage = bindings.batches
        .expand((batch) => batch.mutations)
        .whereType<PublicationStageMutation>()
        .single;
    bindings.dispatchNativeEvent(
      open.boundaryNodeId.value,
      'publication',
      _publicationEvent(open, stage.stageRevision, 1, 2),
    );
    adapter.drain();
    bindings.dispatchNativeEvent(
      open.boundaryNodeId.value,
      'publication',
      _publicationEvent(open, stage.stageRevision, 2, 4),
    );
    adapter.drain();
    expect(reports, hasLength(3));
    expect(session.rootElement.openPublicationIdentity, isNull);
    expect(session.engine.committedSnapshot.nodeCount, published.nodeCount - 1);
  });

  for (final platform in [1, 2]) {
    test(
      'query builder async fixture publishes loading and current results on platform $platform',
      () async {
        final bindings = _MockBindings()..buttonAbi = 3;
        final adapter = _FakeAdapter();
        setBootstrapTestOverrides(
          bindings: bindings,
          adapter: adapter,
          measurementService: _ButtonContextMeasurement()
            ..platform = platform
            ..searchVersion = 1,
        );
        final controller = AppBarSearchController(text: 'Report');
        final audit = ResultsAudit();
        final requests = <String, Completer<List<String>>>{};
        Future<List<String>> load(String query) =>
            (requests[query] = Completer<List<String>>()).future;
        late _QueryCompositionOwnerState composition;
        runApp(
          _QueryCompositionOwner(
            controller: controller,
            ready: (state) => composition = state,
            builder: (context, query) => AsyncDocumentResults(
              key: const ValueKey('documents'),
              query: query,
              load: load,
              audit: audit,
            ),
          ),
        );
        adapter.drain();
        final session = activeSessionForTesting!;
        final search = session.engine.committedSnapshot.nodes.values
            .singleWhere((n) => n.viewType.value == 'AppBarSearch');
        void required(bool value) => bindings.dispatchNativeEvent(
          search.id.value,
          'searchResultsRequired',
          Uint8List.fromList([value ? 1 : 0]),
        );
        bindings.dispatchNativeEvent(
          search.id.value,
          'searchEnvironment',
          NativeEnvironmentCodec.encodeRoot(bindings.testEnvironment!),
        );
        required(true);
        adapter.drain();
        final root = session
            .engine
            .committedSnapshot[search.id]!
            .properties['resultsRoot'];
        final settled = <String>{};
        void publish() {
          while (true) {
            adapter.drain();
            final stages = bindings.batches
                .expand((b) => b.mutations)
                .whereType<PublicationStageMutation>()
                .where(
                  (stage) => !settled.contains(
                    '${stage.identity}:${stage.stageRevision}',
                  ),
                )
                .toList();
            if (stages.isEmpty) return;
            for (final stage in stages) {
              settled.add('${stage.identity}:${stage.stageRevision}');
              bindings.dispatchNativeEvent(
                stage.identity.boundaryNodeId.value,
                'publication',
                _publicationEvent(stage.identity, stage.stageRevision, 1, 2),
              );
              adapter.drain();
              bindings.dispatchNativeEvent(
                stage.identity.boundaryNodeId.value,
                'publication',
                _publicationEvent(stage.identity, stage.stageRevision, 2, 4),
              );
            }
          }
        }

        bool hasText(String text) => session
            .engine
            .committedSnapshot
            .nodes
            .values
            .any((n) => n.properties.values.contains(NativeValue.string(text)));
        expect(hasText('Loading documents'), isTrue);
        requests['Report']!.complete([
          'Report document 1',
          'Report document 2',
        ]);
        await Future<void>.delayed(Duration.zero);
        publish();
        expect(hasText('Report document 1'), isTrue);
        expect(audit.mounts, 1);
        controller.text = 'Team';
        publish();
        expect(hasText('Loading documents'), isTrue);
        requests['Team']!.complete(['Team document 1']);
        await Future<void>.delayed(Duration.zero);
        publish();
        expect(hasText('Team document 1'), isTrue);
        expect(hasText('Report document 1'), isFalse);
        expect(audit.mounts, 1);
        expect(
          session
              .engine
              .committedSnapshot[search.id]!
              .properties['resultsRoot'],
          root,
        );
        required(false);
        publish();
        controller.text = 'hidden';
        publish();
        expect(audit.queries, ['Report', 'Team']);
        required(true);
        publish();
        expect(audit.queries, ['Report', 'Team', 'hidden']);
        requests['hidden']!.complete([]);
        await Future<void>.delayed(Duration.zero);
        publish();
        expect(hasText('No documents'), isTrue);
        expect(audit.disposals, 0);

        // Application futures may finish out of order. Neither stale successes
        // nor stale failures may replace the current query's rendered branch.
        controller.text = 'old success';
        publish();
        controller.text = 'old failure';
        publish();
        controller.text = 'current';
        publish();
        requests['current']!.complete(['Current document']);
        await Future<void>.delayed(Duration.zero);
        publish();
        requests['old success']!.complete(['Stale document']);
        requests['old failure']!.completeError(StateError('Stale failure'));
        await Future<void>.delayed(Duration.zero);
        publish();
        expect(hasText('Current document'), isTrue);
        expect(hasText('Stale document'), isFalse);
        expect(hasText('Unable to load documents'), isFalse);
        final requestCount = audit.queries.length;
        composition.refresh();
        publish();
        expect(audit.queries, hasLength(requestCount));

        controller.text = 'hidden completion';
        publish();
        required(false);
        publish();
        controller.text = 'latest hidden';
        composition.refresh();
        publish();
        expect(requests.containsKey('latest hidden'), isFalse);
        requests['hidden completion']!.complete(['Hidden document']);
        await Future<void>.delayed(Duration.zero);
        publish();
        expect(hasText('Hidden document'), isTrue);
        required(true);
        publish();
        expect(audit.queries.last, 'latest hidden');
        requests['latest hidden']!.completeError(StateError('Current failure'));
        await Future<void>.delayed(Duration.zero);
        publish();
        expect(hasText('Unable to load documents'), isTrue);

        required(false);
        publish();
        composition.retention(false);
        publish();
        expect(audit.disposals, 1);
        composition.retention(true);
        publish();
        expect(audit.mounts, 1, reason: 'Hidden enable cannot revive State');
        final replacement = AppBarSearchController(text: 'Replacement');
        composition.replace(replacement);
        publish();
        required(true);
        publish();
        expect(audit.mounts, 2);
        expect(audit.queries.last, 'Replacement');
        controller.text = 'retired controller';
        publish();
        expect(audit.queries.last, 'Replacement');
        composition.retention(false);
        publish();
        required(false);
        publish();
        expect(audit.disposals, 2);
        requests['Replacement']!.complete(['Too late']);
        await Future<void>.delayed(Duration.zero);
        publish();
        expect(hasText('Too late'), isFalse);
        required(true);
        publish();
        expect(audit.mounts, 3);
        session.close();
        expect(audit.disposals, 3);
        expect(replacement.isAttached, isFalse);
      },
    );
  }

  for (final platform in [1, 2]) {
    test(
      'bootstrap results completed-close boundary survives coalesced reopening on platform $platform',
      () {
        final bindings = _MockBindings()..buttonAbi = 3;
        final adapter = _FakeAdapter();
        setBootstrapTestOverrides(
          bindings: bindings,
          adapter: adapter,
          measurementService: _ButtonContextMeasurement()
            ..platform = platform
            ..searchVersion = 1,
        );
        final controller = AppBarSearchController();
        final states = <_ResultsLifetimeProbeState>[];
        late _QueryCompositionOwnerState composition;
        runApp(
          _QueryCompositionOwner(
            controller: controller,
            ready: (state) => composition = state,
            builder: (context, query) => _ResultsLifetimeProbe(
              key: const ValueKey('same'),
              controller: controller,
              ready: states.add,
            ),
          ),
        );
        adapter.drain();
        final session = activeSessionForTesting!;
        final search = session.engine.committedSnapshot.nodes.values
            .singleWhere((n) => n.viewType.value == 'AppBarSearch');
        void required(bool value) => bindings.dispatchNativeEvent(
          search.id.value,
          'searchResultsRequired',
          Uint8List.fromList([value ? 1 : 0]),
        );
        bindings.dispatchNativeEvent(
          search.id.value,
          'searchEnvironment',
          NativeEnvironmentCodec.encodeRoot(bindings.testEnvironment!),
        );
        adapter.drain();
        expect(states, isEmpty, reason: 'Geometry does not authorize mounting');
        required(true);
        adapter.drain();
        expect(states, hasLength(1));
        final first = states.single;
        composition.retention(false);
        adapter.drain();
        final before = session.engine.committedSnapshot;
        final rootId = before[search.id]!.properties['resultsRoot'];
        final buttonId = before.nodes.values
            .singleWhere((n) => n.viewType.value == 'TextButton')
            .id;
        required(false);
        required(true);
        adapter.drain();
        expect(first.disposed, isTrue);
        expect(states, hasLength(2));
        expect(states.last, isNot(same(first)));
        final open = bindings.batches
            .expand((batch) => batch.mutations)
            .whereType<PublicationOpenMutation>()
            .last;
        final stage = bindings.batches
            .expand((batch) => batch.mutations)
            .whereType<PublicationStageMutation>()
            .last;
        expect(open.oldRootId.value, isNot(0));
        expect(open.identity.candidateRootId.value, isNot(0));
        expect(open.additionalExitRootIds, isEmpty);
        expect(
          stage.mutations.whereType<CreateNodeMutation>().first.viewType.value,
          'UIView',
        );
        expect(
          session.engine.committedSnapshot,
          same(before),
          reason: 'Mounting is not publication',
        );
        bindings.dispatchNativeEvent(
          open.identity.boundaryNodeId.value,
          'publication',
          _publicationEvent(open.identity, stage.stageRevision, 1, 2),
        );
        adapter.drain();
        bindings.dispatchNativeEvent(
          open.identity.boundaryNodeId.value,
          'publication',
          _publicationEvent(open.identity, stage.stageRevision + 1, 2, 4),
        );
        expect(
          session.engine.committedSnapshot,
          same(before),
          reason: 'Wrong revision cannot promote',
        );
        bindings.dispatchNativeEvent(
          open.identity.boundaryNodeId.value,
          'publication',
          _publicationEvent(open.identity, stage.stageRevision, 2, 4),
        );
        final after = session.engine.committedSnapshot;
        expect(after[search.id]!.properties['resultsRoot'], rootId);
        expect(after.contains(buttonId), isFalse);
        controller.text = 'new query';
        expect(first.edits, 0);
        expect(states.last.edits, 1);
        required(false);
        adapter.drain();
        expect(states.last.disposed, isTrue);
        bindings.dispatchNativeEvent(
          search.id.value,
          'searchEnvironment',
          NativeEnvironmentCodec.encodeRoot(bindings.testEnvironment!),
        );
        adapter.drain();
        expect(states, hasLength(2));
      },
    );
  }
  for (final platform in [1, 2]) {
    test(
      'bootstrap retained results cleanup rejects until native retirement release on platform $platform',
      () {
        final bindings = _MockBindings()..buttonAbi = 3;
        final adapter = _FakeAdapter();
        setBootstrapTestOverrides(
          bindings: bindings,
          adapter: adapter,
          measurementService: _ButtonContextMeasurement()
            ..platform = platform
            ..searchVersion = 1,
        );
        final controller = AppBarSearchController();
        final states = <_ResultsLifetimeProbeState>[];
        late _QueryCompositionOwnerState composition;
        runApp(
          _QueryCompositionOwner(
            controller: controller,
            ready: (state) => composition = state,
            builder: (context, query) => _ResultsLifetimeProbe(
              controller: controller,
              ready: states.add,
            ),
          ),
        );
        adapter.drain();
        final session = activeSessionForTesting!;
        final search = session.engine.committedSnapshot.nodes.values
            .singleWhere((node) => node.viewType.value == 'AppBarSearch');
        bindings.dispatchNativeEvent(
          search.id.value,
          'searchEnvironment',
          NativeEnvironmentCodec.encodeRoot(bindings.testEnvironment!),
        );
        void required(bool value) => bindings.dispatchNativeEvent(
          search.id.value,
          'searchResultsRequired',
          Uint8List.fromList([value ? 1 : 0]),
        );
        required(true);
        adapter.drain();
        final before = session.engine.committedSnapshot;
        final button = before.nodes.values.singleWhere(
          (node) => node.viewType.value == 'TextButton',
        );
        final envelope = before[button.parentId!]!;
        NativeHostElement? branch;
        void visit(Element element) {
          if (element.widget is TextButton &&
              element is NativeHostElement &&
              element.nativeId == button.id) {
            branch = element;
          }
          element.visitChildren(visit);
        }

        visit(session.rootElement);
        expect(branch, isNotNull);
        session.rootElement.retainNativeBranch(
          branch!,
          navigatorId: envelope.id,
          hasUnreleasedTransaction: () => true,
        );
        adapter.drain();
        required(false);
        adapter.drain();
        expect(states.single.disposed, isFalse);
        final protectedBaseline = session.engine.committedSnapshot;
        composition.retention(false);
        expect(session.engine.flush, throwsStateError);
        expect(
          bindings.batches
              .expand((batch) => batch.mutations)
              .whereType<PublicationOpenMutation>(),
          isEmpty,
        );
        expect(session.engine.committedSnapshot.nodes, protectedBaseline.nodes);
        expect(session.rootElement.nativeControl(button.id), same(branch));
        session.rootElement.releaseNativeBranch(branch!);
        adapter.drain();
        final stage = bindings.batches
            .expand((batch) => batch.mutations)
            .whereType<PublicationStageMutation>()
            .last;
        bindings.dispatchNativeEvent(
          stage.identity.boundaryNodeId.value,
          'publication',
          _publicationEvent(stage.identity, stage.stageRevision, 1, 2),
        );
        adapter.drain();
        final publish = bindings.batches
            .expand((batch) => batch.mutations)
            .whereType<PublicationPublishMutation>()
            .single;
        bindings.dispatchNativeEvent(
          publish.identity.boundaryNodeId.value,
          'publication',
          _publicationEvent(publish.identity, publish.stageRevision, 2, 4),
        );
        adapter.drain();
        expect(states.single.disposed, isTrue);
        expect(session.engine.committedSnapshot.contains(button.id), isFalse);
        expect(session.rootElement.nativeControl(button.id), isNull);
        required(true);
        adapter.drain();
        expect(states, hasLength(2));
        expect(states.last.disposed, isFalse);
      },
    );
  }

  for (final platform in [1, 2]) {
    for (final phase in ['OPEN', 'STAGE']) {
      for (final repeated in [false, true]) {
        test(
          'bootstrap results completed-close boundary survives reopening after cleanup $phase on platform $platform repeated=$repeated',
          () {
            final bindings = _MockBindings()..buttonAbi = 3;
            final adapter = _FakeAdapter();
            setBootstrapTestOverrides(
              bindings: bindings,
              adapter: adapter,
              measurementService: _ButtonContextMeasurement()
                ..platform = platform
                ..searchVersion = 1,
            );
            final controller = AppBarSearchController();
            final states = <_ResultsLifetimeProbeState>[];
            late _QueryCompositionOwnerState composition;
            runApp(
              _QueryCompositionOwner(
                controller: controller,
                ready: (state) => composition = state,
                builder: (context, query) => _ResultsLifetimeProbe(
                  key: const ValueKey('same'),
                  controller: controller,
                  ready: states.add,
                ),
              ),
            );
            adapter.drain();
            final session = activeSessionForTesting!;
            final search = session.engine.committedSnapshot.nodes.values
                .singleWhere((n) => n.viewType.value == 'AppBarSearch');
            void required(bool value) => bindings.dispatchNativeEvent(
              search.id.value,
              'searchResultsRequired',
              Uint8List.fromList([value ? 1 : 0]),
            );
            bindings.dispatchNativeEvent(
              search.id.value,
              'searchEnvironment',
              NativeEnvironmentCodec.encodeRoot(bindings.testEnvironment!),
            );
            adapter.drain();
            expect(
              states,
              isEmpty,
              reason: 'Geometry does not authorize mounting',
            );
            required(true);
            adapter.drain();
            expect(states, hasLength(1));
            final first = states.single;
            final before = session.engine.committedSnapshot;
            final rootId = before[search.id]!.properties['resultsRoot'];
            final buttonId = before.nodes.values
                .singleWhere((n) => n.viewType.value == 'TextButton')
                .id;
            required(false);
            adapter.drain();
            expect(
              first.disposed,
              isFalse,
              reason: 'Hidden retention is not release',
            );
            composition.retention(false);
            if (phase == 'OPEN') {
              final previousOpens = bindings.batches
                  .expand((batch) => batch.mutations)
                  .whereType<PublicationOpenMutation>()
                  .length;
              // Execute ordinary scheduled frames only until OPEN has crossed the
              // host boundary. Deliver reopening before the next STAGE frame.
              while (bindings.batches
                      .expand((batch) => batch.mutations)
                      .whereType<PublicationOpenMutation>()
                      .length ==
                  previousOpens) {
                expect(adapter.scheduled, isNotEmpty);
                adapter.scheduled.removeAt(0)();
              }
              expect(
                bindings.batches.last.mutations
                    .whereType<PublicationStageMutation>(),
                isEmpty,
              );
            } else {
              adapter.drain();
            }
            // Changing policy cannot cancel cleanup already accepted by the
            // publication owner, even if reopening shares this scheduled build.
            composition.retention(true);
            required(true);
            adapter.drain();
            expect(first.disposed, isTrue);
            expect(states, hasLength(2));
            expect(states.last, isNot(same(first)));
            if (repeated) {
              final unpublishedLifetime = states.last;
              composition.retention(false);
              adapter.drain();
              required(false);
              adapter.drain();
              expect(unpublishedLifetime.disposed, isTrue);
              required(true);
              adapter.drain();
              expect(states, hasLength(3));
              expect(states.last, isNot(same(unpublishedLifetime)));
            }
            final open = bindings.batches
                .expand((batch) => batch.mutations)
                .whereType<PublicationOpenMutation>()
                .last;
            final stage = bindings.batches
                .expand((batch) => batch.mutations)
                .whereType<PublicationStageMutation>()
                .last;
            expect(open.oldRootId.value, isNot(0));
            expect(open.identity.candidateRootId.value, 0);
            expect(open.additionalExitRootIds, isEmpty);
            expect(stage.mutations, isEmpty);
            expect(
              session.engine.committedSnapshot.nodes,
              before.nodes,
              reason: 'Mounting is not publication',
            );
            bindings.dispatchNativeEvent(
              open.identity.boundaryNodeId.value,
              'publication',
              _publicationEvent(open.identity, stage.stageRevision, 1, 2),
            );
            bindings.failCommit = true;
            expect(session.engine.flush, throwsStateError);
            expect(session.engine.committedSnapshot.nodes, before.nodes);
            bindings.failCommit = false;
            session.engine.flush();
            adapter.drain();
            bindings.dispatchNativeEvent(
              open.identity.boundaryNodeId.value,
              'publication',
              _publicationEvent(open.identity, stage.stageRevision + 1, 2, 4),
            );
            expect(
              session.engine.committedSnapshot.nodes,
              before.nodes,
              reason: 'Wrong revision cannot promote',
            );
            bindings.dispatchNativeEvent(
              open.identity.boundaryNodeId.value,
              'publication',
              _publicationEvent(open.identity, stage.stageRevision, 2, 4),
            );
            adapter.drain();
            final after = session.engine.committedSnapshot;
            expect(after[search.id]!.properties['resultsRoot'], rootId);
            expect(after.contains(buttonId), isFalse);
            controller.text = 'new query';
            expect(first.edits, 0);
            expect(states.last.edits, 1);
            composition.retention(false);
            adapter.drain();
            required(false);
            adapter.drain();
            expect(states.last.disposed, isTrue);
            bindings.dispatchNativeEvent(
              search.id.value,
              'searchEnvironment',
              NativeEnvironmentCodec.encodeRoot(bindings.testEnvironment!),
            );
            adapter.drain();
            expect(states, hasLength(repeated ? 3 : 2));
          },
        );
      }
    }
  }

  for (final platform in [1, 2]) {
    test(
      'bootstrap retains the published projection when loading restarts before removal publishes on platform $platform',
      () async {
        final bindings = _MockBindings()..buttonAbi = 3;
        final adapter = _FakeAdapter();
        setBootstrapTestOverrides(
          bindings: bindings,
          adapter: adapter,
          measurementService: _ButtonContextMeasurement()
            ..platform = platform
            ..searchVersion = 1,
        );
        final controller = AppBarSearchController();
        var taps = 0;
        late _AsyncSearchResultsState state;
        runApp(
          Scaffold(
            appBar: AppBar(
              search: AppBarSearch(
                controller: controller,
                results: _AsyncSearchResults((ready) => state = ready),
              ),
            ),
            body: TextButton(
              onPressed: () => taps++,
              child: const Text('Unchanged page'),
            ),
          ),
        );
        adapter.drain();
        final session = activeSessionForTesting!;
        final search = session.engine.committedSnapshot.nodes.values
            .singleWhere((node) => node.viewType.value == 'AppBarSearch');
        bindings.dispatchNativeEvent(
          search.id.value,
          'searchResultsRequired',
          Uint8List.fromList([1]),
        );
        bindings.dispatchNativeEvent(
          search.id.value,
          'searchEnvironment',
          NativeEnvironmentCodec.encodeRoot(bindings.testEnvironment!),
        );
        adapter.drain();
        final published = session.engine.committedSnapshot;
        final retainedState = state;
        final loading = published.nodes.values.singleWhere(
          (node) =>
              node.properties['text'] ==
              const NativeValue.string('Searching documents…'),
        );
        final scroll = published.nodes.values.singleWhere(
          (node) => node.viewType.value == 'UIScrollView',
        );
        final button = published.nodes.values.singleWhere(
          (node) => node.viewType.value == 'TextButton',
        );
        final scrollElement = session.rootElement.nativeControl(scroll.id);
        final buttonElement = session.rootElement.nativeControl(button.id);
        expect(scrollElement, isNotNull);
        expect(buttonElement, isNotNull);
        bindings.dispatchNativeEvent(button.id.value, 'onPressed', null);
        expect(taps, 1);

        state.completion.complete(['Annual report']);
        await Future<void>.delayed(Duration.zero);
        adapter.drain();
        final opens = bindings.batches
            .expand((batch) => batch.mutations)
            .whereType<PublicationOpenMutation>()
            .toList();
        expect(opens, hasLength(1));
        expect(opens.single.identity.candidateRootId.value, 0);
        expect(session.engine.committedSnapshot, same(published));
        final open = opens.single;
        final stage = bindings.batches
            .expand((batch) => batch.mutations)
            .whereType<PublicationStageMutation>()
            .single;
        expect(open.oldRootId, loading.id);
        expect(stage.identity, open.identity);
        expect(stage.mutations, isEmpty);
        expect(session.rootElement.openPublicationIdentity, open.identity);
        expect(
          session.rootElement.hasPublicationStageFor(open.identity),
          isTrue,
        );
        final staged = session.rootElement.stagedPublicationSnapshotFor(
          open.identity,
        );
        expect(session.rootElement.nativeControl(loading.id), isNull);
        expect(
          published.presentationRootIds,
          isNot(contains(open.identity.boundaryNodeId)),
        );
        expect(
          search.properties['resultsRoot'],
          isNot(NativeValue.int(open.identity.boundaryNodeId.value)),
        );
        final batchesBeforeRestart = bindings.batches.length;
        final appliesBeforeRestart = bindings.applyCount;
        final mountsBeforeRestart = bindings.mountCount;
        final resetsBeforeRestart = bindings.resetCount;

        // ADR-0026 permits ordinary same-slot normalization only before OPEN.
        // This loading refill follows OPEN and STAGE, with DRAWABLE/PUBLISHED
        // deliberately withheld. Its boundary is inside the results lifetime,
        // not the presentation root eligible for hidden-results cleanup.
        // The normalizer must reject before coupled-removal validation.
        final reports = <FrameworkErrorDetails>[];
        setFrameworkErrorObserver(reports.add);
        state.beginReload();
        adapter.drain();
        expect(
          reports.single.exception,
          isA<StateError>().having(
            (error) => error.message,
            'reason',
            'Unopened replacement must refill the original ordinary slot only.',
          ),
        );
        expect(session.engine.committedSnapshot, same(published));
        expect(bindings.batches, hasLength(batchesBeforeRestart));
        expect(bindings.applyCount, appliesBeforeRestart);
        expect(bindings.mountCount, mountsBeforeRestart);
        expect(bindings.resetCount, resetsBeforeRestart);
        expect(session.rootElement.openPublicationIdentity, open.identity);
        expect(
          session.rootElement.stagedPublicationSnapshotFor(open.identity),
          same(staged),
        );
        expect(
          session.rootElement.nextPublicationStageRevisionFor(open.identity),
          stage.stageRevision + 1,
        );
        expect(session.rootElement.nativeControl(loading.id), isNull);
        expect(
          session.rootElement.nativeControl(scroll.id),
          same(scrollElement),
        );
        expect(
          session.rootElement.nativeControl(button.id),
          same(buttonElement),
        );
        expect(state, same(retainedState));
        expect(state.mounted, isTrue);
        bindings.dispatchNativeEvent(button.id.value, 'onPressed', null);
        expect(taps, 2);
        expect(session.engine.committedSnapshot, same(published));
        expect(bindings.applyCount, appliesBeforeRestart);

        // Withdraw only the unadmitted refill. The original removal can still
        // finish through its existing identity and exact acknowledgement path.
        state.finishReload(['Annual report']);
        adapter.drain();
        expect(session.engine.committedSnapshot.nodes, published.nodes);
        expect(
          session.engine.committedSnapshot.presentationRootIds,
          published.presentationRootIds,
        );
        expect(bindings.batches, hasLength(batchesBeforeRestart));
        _publishPendingOrdinaryEntries(bindings, adapter);
        adapter.drain();
        final completed = session.engine.committedSnapshot;
        expect(completed.contains(loading.id), isFalse);
        expect(session.rootElement.openPublicationIdentity, isNull);
        expect(completed[scroll.id], isNotNull);
        expect(completed[button.id], published[button.id]);
        expect(
          completed.nodes.values.map((node) => node.properties['text']),
          contains(const NativeValue.string('Annual report')),
        );
        expect(
          session.rootElement.nativeControl(scroll.id),
          same(scrollElement),
        );
        expect(
          session.rootElement.nativeControl(button.id),
          same(buttonElement),
        );
        expect(state, same(retainedState));
        expect(state.mounted, isTrue);
        bindings.dispatchNativeEvent(button.id.value, 'onPressed', null);
        expect(taps, 3);
      },
    );
  }

  for (final platform in [1, 2]) {
    test(
      'bootstrap publishes asynchronous search loading removal and result insertion on platform $platform',
      () async {
        final bindings = _MockBindings()..buttonAbi = 3;
        final adapter = _FakeAdapter();
        setBootstrapTestOverrides(
          bindings: bindings,
          adapter: adapter,
          measurementService: _ButtonContextMeasurement()
            ..platform = platform
            ..searchVersion = 1,
        );
        final controller = AppBarSearchController();
        late _AsyncSearchResultsState state;
        runApp(
          Scaffold(
            appBar: AppBar(
              search: AppBarSearch(
                controller: controller,
                results: _AsyncSearchResults((ready) => state = ready),
              ),
            ),
            body: const Text('Unchanged page'),
          ),
        );
        adapter.drain();
        final session = activeSessionForTesting!;
        final search = session.engine.committedSnapshot.nodes.values
            .singleWhere((node) => node.viewType.value == 'AppBarSearch');
        bindings.dispatchNativeEvent(
          search.id.value,
          'searchResultsRequired',
          Uint8List.fromList([1]),
        );
        bindings.dispatchNativeEvent(
          search.id.value,
          'searchEnvironment',
          NativeEnvironmentCodec.encodeRoot(bindings.testEnvironment!),
        );
        adapter.drain();
        state.completion.complete(['Annual report', 'Research notes']);
        await Future<void>.delayed(Duration.zero);
        adapter.drain();
        _publishPendingOrdinaryEntries(bindings, adapter);
        final text = session.engine.committedSnapshot.nodes.values
            .map((node) => node.properties['text'])
            .toList();
        expect(text, contains(const NativeValue.string('Annual report')));
        expect(text, contains(const NativeValue.string('Research notes')));
        expect(
          text,
          isNot(contains(const NativeValue.string('Searching documents…'))),
        );
      },
    );
  }

  for (final platform in [1, 2]) {
    test(
      'bootstrap publishes retained result exits during coupled loading removal on platform $platform',
      () async {
        final bindings = _MockBindings()..buttonAbi = 3;
        final adapter = _FakeAdapter();
        setBootstrapTestOverrides(
          bindings: bindings,
          adapter: adapter,
          measurementService: _ButtonContextMeasurement()
            ..platform = platform
            ..searchVersion = 1,
        );
        final controller = AppBarSearchController();
        late _AsyncSearchResultsState state;
        runApp(
          Scaffold(
            appBar: AppBar(
              search: AppBarSearch(
                controller: controller,
                results: _AsyncSearchResults((ready) => state = ready),
              ),
            ),
            body: const Text('Unchanged page'),
          ),
        );
        adapter.drain();
        final session = activeSessionForTesting!;
        final search = session.engine.committedSnapshot.nodes.values
            .singleWhere((node) => node.viewType.value == 'AppBarSearch');
        bindings.dispatchNativeEvent(
          search.id.value,
          'searchResultsRequired',
          Uint8List.fromList([1]),
        );
        bindings.dispatchNativeEvent(
          search.id.value,
          'searchEnvironment',
          NativeEnvironmentCodec.encodeRoot(bindings.testEnvironment!),
        );
        adapter.drain();
        state.completion.complete([
          'Annual report',
          'Product roadmap',
          'Team handbook',
        ]);
        await Future<void>.delayed(Duration.zero);
        adapter.drain();
        _publishPendingOrdinaryEntries(bindings, adapter);
        adapter.drain();
        state.beginReload();
        adapter.drain();
        final prior = session.engine.committedSnapshot;
        final scroll = prior.nodes.values.singleWhere(
          (node) => node.viewType.value == 'UIScrollView',
        );
        expect(scroll.children, hasLength(3));
        final survivor = scroll.children[1];
        state.finishReload(['Product roadmap']);
        adapter.drain();
        _publishPendingOrdinaryEntries(bindings, adapter);
        adapter.drain();
        final next = session.engine.committedSnapshot;
        expect(next[scroll.id]!.children, [survivor]);
        expect(next[survivor]!.id, survivor);
        for (final removed in scroll.children.where((id) => id != survivor)) {
          expect(next.contains(removed), isFalse);
        }
        expect(state.mounted, isTrue);

        // Expected order comes from the application input, not the admission
        // resolver. A surviving key must retain its ID through mixed updates.
        state.beginReload();
        adapter.drain();
        state.finishReload(['Product roadmap', 'Research notes']);
        adapter.drain();
        _publishPendingOrdinaryEntries(bindings, adapter);
        adapter.drain();
        final mixed = session.engine.committedSnapshot;
        expect(mixed[scroll.id]!.children.first, survivor);
        expect(mixed[scroll.id]!.children, hasLength(2));
        expect(
          mixed[mixed[scroll.id]!.children.last]!.properties['text'],
          const NativeValue.string('Research notes'),
        );

        state.beginReload();
        adapter.drain();
        state.finishReload([]);
        adapter.drain();
        _publishPendingOrdinaryEntries(bindings, adapter);
        adapter.drain();
        expect(session.engine.committedSnapshot[scroll.id]!.children, isEmpty);

        state.beginReload();
        adapter.drain();
        state.finishReload(['Annual report', 'Product roadmap']);
        adapter.drain();
        _publishPendingOrdinaryEntries(bindings, adapter);
        adapter.drain();
        final restored = session.engine.committedSnapshot;
        expect(
          restored[scroll.id]!.children.map(
            (id) => restored[id]!.properties['text'],
          ),
          [
            const NativeValue.string('Annual report'),
            const NativeValue.string('Product roadmap'),
          ],
        );
        expect(state.mounted, isTrue);
      },
    );
  }

  test(
    'bootstrap publishes ordinary asynchronous loading removal and result insertion',
    () async {
      final bindings = _MockBindings()..buttonAbi = 3;
      final adapter = _FakeAdapter();
      setBootstrapTestOverrides(
        bindings: bindings,
        adapter: adapter,
        measurementService: _ButtonContextMeasurement(),
      );
      late _AsyncSearchResultsState state;
      runApp(
        Container(
          color: const Color(0xffffffff),
          child: _AsyncSearchResults((ready) => state = ready),
        ),
      );
      adapter.drain();
      state.completion.complete(['Annual report', 'Research notes']);
      await Future<void>.delayed(Duration.zero);
      adapter.drain();
      _publishPendingOrdinaryEntries(bindings, adapter);
      final text = activeSessionForTesting!
          .engine
          .committedSnapshot
          .nodes
          .values
          .map((node) => node.properties['text'])
          .toList();
      expect(text, contains(const NativeValue.string('Annual report')));
      expect(
        text,
        isNot(contains(const NativeValue.string('Searching documents…'))),
      );
      final session = activeSessionForTesting!;
      final scroll = session.engine.committedSnapshot.nodes.values.singleWhere(
        (node) => node.viewType.value == 'UIScrollView',
      );
      final survivor = scroll.children.last;
      for (final rows in <List<String>>[
        ['Research notes'],
        ['Research notes', 'Team handbook'],
        [],
        ['Annual report'],
      ]) {
        state.beginReload();
        adapter.drain();
        state.finishReload(rows);
        adapter.drain();
        _publishPendingOrdinaryEntries(bindings, adapter);
        adapter.drain();
        final next = session.engine.committedSnapshot;
        expect(
          next[scroll.id]!.children.map((id) => next[id]!.properties['text']),
          rows.map(NativeValue.string),
        );
        if (rows.contains('Research notes')) {
          expect(next[scroll.id]!.children.first, survivor);
        }
        expect(state.mounted, isTrue);
      }
    },
  );

  group('configured button context bootstrap', () {
    test(
      'seed before fit, native equal-packet context refresh and no polling',
      () {
        final bindings = _MockBindings()..buttonAbi = 3;
        final adapter = _FakeAdapter();
        final measurement = _ButtonContextMeasurement();
        setBootstrapTestOverrides(
          bindings: bindings,
          adapter: adapter,
          measurementService: measurement,
        );
        runApp(const TextButton(onPressed: null, child: Text('Save')));
        adapter.drain();
        final session = activeSessionForTesting!;
        final id = session.engine.committedSnapshot.nodes.values
            .singleWhere((node) => node.viewType.value == 'TextButton')
            .id;
        expect(measurement.contextQueries, 1);
        expect(measurement.fits, 1);
        final before = bindings.applyCount;
        final environment = NativeEnvironmentCodec.encodeRoot(
          bindings.queryEnvironment()!,
        );
        bindings.dispatchNativeEvent(
          0,
          '__natively_environment__',
          environment,
        );
        adapter.drain();
        expect(measurement.contextQueries, 2);
        expect(measurement.fits, 1);
        expect(bindings.applyCount, before);

        measurement.serial = 2;
        measurement.locale = 'fr';
        bindings.dispatchNativeEvent(
          0,
          '__natively_environment__',
          environment,
        );
        adapter.drain();
        expect(measurement.contextQueries, 3);
        expect(measurement.fits, 2);
        expect(bindings.applyCount, before + 1);
        final node = session.engine.committedSnapshot.nodes[id]!;
        expect(
          node.properties['buttonMetricContext'],
          const NativeValue.int(2),
        );
        expect(node.properties['buttonLocale'], const NativeValue.string('fr'));
        session.engine.flush();
        expect(measurement.contextQueries, 3);
        expect(measurement.fits, 2);
      },
    );

    test(
      'refresh failure reports, blocks commit and recovers with equal media',
      () {
        final bindings = _MockBindings()..buttonAbi = 3;
        final adapter = _FakeAdapter();
        final measurement = _ButtonContextMeasurement();
        final errors = <Object>[];
        setBootstrapTestOverrides(
          bindings: bindings,
          adapter: adapter,
          measurementService: measurement,
        );
        setFrameworkErrorObserver((details) => errors.add(details.exception));
        runApp(const TextButton(onPressed: null, child: Text('Save')));
        adapter.drain();
        final session = activeSessionForTesting!;
        final before = session.engine.committedSnapshot;
        final commits = bindings.applyCount;
        final environment = NativeEnvironmentCodec.encodeRoot(
          bindings.queryEnvironment()!,
        );
        measurement.failContext = true;
        bindings.dispatchNativeEvent(
          0,
          '__natively_environment__',
          environment,
        );
        adapter.drain();
        expect(errors, hasLength(1));
        expect(session.rootElement.measurementContext, isNull);
        expect(session.engine.committedSnapshot, same(before));
        expect(bindings.applyCount, commits);
        measurement.failContext = false;
        measurement.serial = 2;
        bindings.dispatchNativeEvent(
          0,
          '__natively_environment__',
          environment,
        );
        adapter.drain();
        expect(errors, hasLength(1));
        expect(session.rootElement.measurementContext!.metricContextSerial, 2);
        expect(
          session.engine.committedSnapshot.nodes.keys.toSet(),
          before.nodes.keys.toSet(),
        );
        expect(bindings.applyCount, commits + 1);
        expect(session.engine.dirtyQueue.hasLiveScheduledWork, isFalse);
      },
    );

    test(
      'reload refresh retains identity; restart clears context and seeds anew',
      () {
        final bindings = _MockBindings()..buttonAbi = 3;
        final adapter = _FakeAdapter();
        final measurement = _ButtonContextMeasurement();
        setBootstrapTestOverrides(
          bindings: bindings,
          adapter: adapter,
          measurementService: measurement,
        );
        const button = TextButton(
          onPressed: null,
          child: Text('Save', key: ValueKey('title')),
        );
        runApp(button);
        adapter.drain();
        final session = activeSessionForTesting!;
        final before = session.engine.committedSnapshot.nodes.keys.toSet();
        measurement.serial = 2;
        adapter.reassembleHook!();
        adapter.drain();
        expect(measurement.contextQueries, 2);
        expect(session.engine.committedSnapshot.nodes.keys.toSet(), before);
        adapter.restartHook!();
        expect(session.isClosed, isTrue);
        expect(activeSessionForTesting, isNull);
        measurement.serial = 3;
        runApp(button);
        adapter.drain();
        expect(
          activeSessionForTesting!
              .rootElement
              .measurementContext!
              .metricContextSerial,
          3,
        );
        expect(measurement.contextQueries, 3);
      },
    );

    test(
      'legacy capability supports ordinary Text and raw native leaves, rejects configured controls',
      () {
        final bindings = _MockBindings();
        final adapter = _FakeAdapter();
        final measurement = _ButtonContextMeasurement();
        setBootstrapTestOverrides(
          bindings: bindings,
          adapter: adapter,
          measurementService: measurement,
        );
        runApp(const Text('Ordinary'));
        adapter.drain();
        runApp(const FixedActionLeaf(label: 'Generic', onPressed: null));
        adapter.drain();
        expect(measurement.contextQueries, 0);
        expect(measurement.fits, 0);
        activeSessionForTesting!.close();
        final reports = <FrameworkErrorDetails>[];
        setFrameworkErrorObserver(reports.add);
        runApp(const TextButton(onPressed: null, child: Text('Save')));
        adapter.drain();
        expect(reports.single.exception, isA<UnsupportedError>());
        expect(
          activeSessionForTesting!.engine.committedSnapshot.isEmpty,
          isTrue,
        );
        expect(measurement.contextQueries, 0);
      },
    );
  });
  for (final failFirstCommit in [false, true]) {
    test('hot reload commits nested rule removal and reflow together '
        '(failed first commit: $failFirstCommit)', () {
      final bindings = _MockBindings()..buttonAbi = 3;
      final adapter = _FakeAdapter();
      final reports = <FrameworkErrorDetails>[];
      setFrameworkErrorObserver(reports.add);
      setBootstrapTestOverrides(
        bindings: bindings,
        adapter: adapter,
        measurementService: _ButtonContextMeasurement(),
      );
      addTearDown(() {
        activeSessionForTesting?.close();
        clearBootstrapTestOverrides();
        setFrameworkErrorObserver(null);
      });

      var visible = true;
      runApp(_NestedRuleReloadFixture(() => visible));
      adapter.drain();
      final engine = activeSessionForTesting!.engine;

      NativeNode nodeWith(String property, NativeValue value) => engine
          .committedSnapshot
          .nodes
          .values
          .singleWhere((node) => node.properties[property] == value);

      NativeNode button(String title) =>
          nodeWith('title', NativeValue.string(title));

      final rule = nodeWith(
        'backgroundColor',
        const NativeColorValue(0xff176c42),
      );
      final parent = engine.committedSnapshot[rule.parentId!]!;
      final outer = nodeWith(
        'backgroundColor',
        const NativeColorValue(0xffeeffee),
      );
      final scroll = engine.committedSnapshot.nodes.values.singleWhere(
        (node) => node.viewType == const NativeViewType('UIScrollView'),
      );
      final retained = button('Retained 0');
      final sibling = button('Sibling 0');
      bindings.dispatchNativeEvent(retained.id.value, 'onPressed', null);
      adapter.drain();

      final before = engine.committedSnapshot;
      final beforeBatches = bindings.batches.length;
      MutationBatch? rejected;
      var rejectCommits = failFirstCommit;
      bindings.nativeCommitStatus = (batch) {
        if (rejectCommits) {
          expect(engine.committedSnapshot, same(before));
          rejected = batch;
          return -19;
        }
        return 0;
      };

      visible = false;
      adapter.reassembleHook!();
      adapter.drain();
      if (failFirstCommit) {
        expect(rejected, isNotNull);
        expect(reports, isNotEmpty);
        expect(reports.map((report) => report.operation).toSet(), {
          'native commit',
        });
        expect(engine.committedSnapshot, same(before));
        expect(bindings.batches, hasLength(beforeBatches));
        rejectCommits = false;
        reports.clear();
        adapter.reassembleHook!();
        adapter.drain();
      } else {
        expect(reports, isEmpty);
      }

      final batch = bindings.batches.skip(beforeBatches).single;
      expect(batch.mutations.whereType<PublicationOpenMutation>(), isEmpty);
      expect(batch.mutations.whereType<DeleteNodeMutation>().map((m) => m.id), [
        rule.id,
      ]);
      final changedFrames = {
        for (final mutation in batch.mutations.whereType<SetFrameMutation>())
          mutation.id: mutation.frame,
      };
      expect(changedFrames[parent.id]!.height, parent.frame.height - 8);
      expect(changedFrames[outer.id]!.height, outer.frame.height - 8);
      expect(changedFrames[sibling.id]!.top, sibling.frame.top - 8);
      final after = engine.committedSnapshot;
      expect(after[rule.id], isNull);
      expect(after[scroll.id]!.frame, scroll.frame);
      final contentHeight =
          (scroll.properties['contentHeight']! as NativeDoubleValue).value;
      final resizedContent = NativeValue.double(contentHeight - 8);
      expect(
        batch.mutations.whereType<SetPropertyMutation>(),
        contains(
          SetPropertyMutation(
            id: scroll.id,
            name: 'contentHeight',
            value: resizedContent,
          ),
        ),
      );
      expect(after[scroll.id]!.properties['contentHeight'], resizedContent);
      expect(button('Retained 1').id, retained.id);

      bindings.dispatchNativeEvent(retained.id.value, 'onPressed', null);
      adapter.drain();
      expect(button('Retained 2').id, retained.id);

      for (var i = 0; i < 2; i++) {
        visible = true;
        adapter.reassembleHook!();
        adapter.drain();
        final restored = nodeWith(
          'backgroundColor',
          const NativeColorValue(0xff176c42),
        );
        expect(restored.id, isNot(rule.id));
        expect(button('Retained 2').frame, retained.frame);
        expect(button('Sibling 0').id, sibling.id);
        if (i == 0) {
          visible = false;
          adapter.reassembleHook!();
          adapter.drain();
          expect(engine.committedSnapshot[restored.id], isNull);
        }
      }
      expect(reports, isEmpty);
    });
  }

  test(
    'hot reload removes a child and updates the retained panel atomically',
    () {
      final bindings = _MockBindings()..buttonAbi = 3;
      final adapter = _FakeAdapter();
      final reports = <FrameworkErrorDetails>[];
      setFrameworkErrorObserver(reports.add);
      setBootstrapTestOverrides(
        bindings: bindings,
        adapter: adapter,
        measurementService: _ButtonContextMeasurement(),
      );
      addTearDown(() {
        activeSessionForTesting?.close();
        clearBootstrapTestOverrides();
        setFrameworkErrorObserver(null);
      });

      var visible = true;
      runApp(
        _NestedRuleReloadFixture(
          () => visible,
          trailingHeight: () => visible ? 16 : 24,
          panelColor: () => visible ? Colors.white : Colors.black,
        ),
      );
      adapter.drain();
      final engine = activeSessionForTesting!.engine;
      final rule = engine.committedSnapshot.nodes.values.singleWhere(
        (node) =>
            node.properties['backgroundColor'] ==
            const NativeColorValue(0xff176c42),
      );
      final parentId = rule.parentId!;
      final beforeBatches = bindings.batches.length;

      visible = false;
      adapter.reassembleHook!();
      adapter.drain();
      expect(reports.map((report) => report.exception.toString()), isEmpty);
      final batch = bindings.batches.skip(beforeBatches).single;
      expect(batch.mutations.whereType<PublicationOpenMutation>(), isEmpty);
      expect(
        batch.mutations.whereType<DeleteNodeMutation>().single.id,
        rule.id,
      );
      expect(
        engine.committedSnapshot[parentId]!.properties['backgroundColor'],
        const NativeColorValue(0xff000000),
      );
    },
  );

  test('an opened removal cannot acquire a resized native ancestor', () {
    final bindings = _MockBindings()..buttonAbi = 3;
    final adapter = _FakeAdapter();
    final reports = <FrameworkErrorDetails>[];
    setFrameworkErrorObserver(reports.add);
    setBootstrapTestOverrides(
      bindings: bindings,
      adapter: adapter,
      measurementService: _ButtonContextMeasurement(),
    );
    addTearDown(() {
      activeSessionForTesting?.close();
      clearBootstrapTestOverrides();
      setFrameworkErrorObserver(null);
    });

    var visible = true;
    var trailingHeight = 16.0;
    runApp(
      _NestedRuleReloadFixture(
        () => visible,
        trailingHeight: () => trailingHeight,
      ),
    );
    adapter.drain();
    final engine = activeSessionForTesting!.engine;
    final before = engine.committedSnapshot;

    visible = false;
    trailingHeight = 24;
    adapter.reassembleHook!();
    adapter.drain();
    expect(reports, isEmpty);
    final mutations = bindings.batches.expand((batch) => batch.mutations);
    final open = mutations.whereType<PublicationOpenMutation>().single;
    final stage = mutations.whereType<PublicationStageMutation>().single;
    expect(engine.committedSnapshot, same(before));

    trailingHeight = 25;
    final beforeBatches = bindings.batches.length;
    adapter.reassembleHook!();
    adapter.drain();
    expect(reports, isNotEmpty);
    expect(reports.map((report) => report.exception.toString()).toSet(), {
      'Bad state: Coupled removal exceeds its physical publication boundary.',
    });
    expect(bindings.batches, hasLength(beforeBatches));
    expect(engine.committedSnapshot, same(before));

    trailingHeight = 24;
    adapter.reassembleHook!();
    adapter.drain();
    void acknowledge(int tag, int phase) {
      bindings.dispatchNativeEvent(
        open.identity.boundaryNodeId.value,
        'publication',
        _publicationEvent(open.identity, stage.stageRevision, tag, phase),
      );
      adapter.drain();
    }

    acknowledge(1, 2);
    expect(mutations.whereType<PublicationPublishMutation>(), hasLength(1));
    expect(engine.committedSnapshot.nodes, before.nodes);
    acknowledge(2, 4);
    expect(engine.committedSnapshot[open.oldRootId], isNull);
  });

  for (final (keyed, refill) in [(false, false), (true, false), (true, true)]) {
    test(
      'reload removes a divider with a layout-only slot (keyed=$keyed, refill=$refill)',
      () {
        final bindings = _MockBindings()..buttonAbi = 3;
        final adapter = _FakeAdapter();
        final reports = <FrameworkErrorDetails>[];
        setFrameworkErrorObserver(reports.add);
        setBootstrapTestOverrides(
          bindings: bindings,
          adapter: adapter,
          measurementService: _ButtonContextMeasurement(),
        );

        var visible = true;
        runApp(
          _DividerReloadFixture(
            showDivider: () => visible,
            keyed: keyed,
            refill: refill,
          ),
        );
        adapter.drain();
        final session = activeSessionForTesting!;
        final engine = session.engine;
        NativeNode button(String title) =>
            engine.committedSnapshot.nodes.values.singleWhere(
              (node) => node.properties['title'] == NativeValue.string(title),
            );

        final originalButton = button('Retained 0');
        final buttonId = originalButton.id;
        final parentId = originalButton.parentId!;
        final oldDivider = engine.committedSnapshot[parentId]!.children.first;
        bindings.dispatchNativeEvent(buttonId.value, 'onPressed', null);
        adapter.drain();
        final before = engine.committedSnapshot;

        visible = false;
        bindings.batches.clear();
        adapter.reassembleHook!();
        adapter.drain();
        expect(reports, isEmpty);
        expect(engine.committedSnapshot, same(before));
        final mutations = bindings.batches.expand((batch) => batch.mutations);
        final open = mutations.whereType<PublicationOpenMutation>().single;
        final stage = mutations.whereType<PublicationStageMutation>().single;
        expect(open.oldRootId, oldDivider);
        expect(open.identity.candidateRootId.value, 0);
        expect(stage.mutations, isEmpty);

        void publicationEvent(int revision, int tag, int phase) {
          bindings.dispatchNativeEvent(
            open.identity.boundaryNodeId.value,
            'publication',
            _publicationEvent(open.identity, revision, tag, phase),
          );
          adapter.drain();
        }

        publicationEvent(stage.stageRevision, 1, 2);
        final publish = mutations
            .whereType<PublicationPublishMutation>()
            .single;
        expect(publish.mutations.whereType<CreateNodeMutation>(), isEmpty);
        publicationEvent(stage.stageRevision + 1, 2, 4);
        expect(engine.committedSnapshot, same(before));
        publicationEvent(stage.stageRevision, 2, 4);
        expect(engine.committedSnapshot[oldDivider], isNull);
        final after = button('Retained 1');
        expect(after.id, buttonId);
        expect(
          after.dartFrame!.top,
          originalButton.dartFrame!.top - (refill ? 5 : 8),
        );

        bindings.dispatchNativeEvent(buttonId.value, 'onPressed', null);
        adapter.drain();
        visible = true;
        adapter.reassembleHook!();
        adapter.drain();
        expect(reports, isEmpty);
        expect(session.rootElement.openPublicationIdentity, isNull);
        expect(button('Retained 2').id, buttonId);
        expect(button('Retained 2').dartFrame, originalButton.dartFrame);
        final restored = engine.committedSnapshot[parentId]!.children.first;
        expect(restored, isNot(oldDivider));
        expect(restored, isNot(buttonId));
      },
    );
  }

  test('bootstrap publishes coupled removal only after exact native proof', () {
    final bindings = _MockBindings();
    final adapter = _FakeAdapter();
    setBootstrapTestOverrides(bindings: bindings, adapter: adapter);
    late _CoupledPublicationState state;
    runApp(_CoupledPublicationRoot((ready) => state = ready));
    final session = activeSessionForTesting!;
    adapter.drain();
    final original = session.engine.committedSnapshot;
    final parent = original.nodes.values.singleWhere(
      (node) => node.children.length == 2,
    );
    final retainedId = parent.children.last;
    final removedId = parent.children.first;
    NativeHostElement? retainedElement;
    void inspect(Element element) {
      if (element is NativeHostElement && element.nativeId == retainedId) {
        retainedElement = element;
      }
      element.visitChildren(inspect);
    }

    inspect(session.rootElement);
    final originalElement = retainedElement;
    expect(originalElement, isNotNull);
    expect(parent.frame, const Rect.fromLTWH(0, 0, 100, 100));
    expect(original[retainedId]!.frame, const Rect.fromLTWH(0, 50, 100, 50));
    final baselineBatchCount = bindings.batches.length;

    state.remove();
    adapter.drain();
    expect(session.engine.committedSnapshot, same(original));
    final handoff = bindings.batches.skip(baselineBatchCount).toList();
    final open = handoff
        .expand((batch) => batch.mutations)
        .whereType<PublicationOpenMutation>()
        .single;
    final stage = handoff
        .expand((batch) => batch.mutations)
        .whereType<PublicationStageMutation>()
        .single;
    expect(open.oldRootId, removedId);
    expect(stage.mutations, isEmpty);
    expect(
      handoff.expand((batch) => batch.mutations).whereType<SetFrameMutation>(),
      isEmpty,
    );

    bindings.dispatchNativeEvent(
      open.identity.boundaryNodeId.value,
      'publication',
      _publicationEvent(open.identity, stage.stageRevision, 1, 2),
    );
    bindings.failCommit = true;
    expect(session.engine.flush, throwsStateError);
    expect(session.engine.committedSnapshot, same(original));
    bindings.failCommit = false;
    session.engine.flush();
    adapter.drain();
    final publish = bindings.batches
        .expand((batch) => batch.mutations)
        .whereType<PublicationPublishMutation>()
        .single;
    expect(session.engine.committedSnapshot, same(original));
    expect(publish.mutations.whereType<CreateNodeMutation>(), isEmpty);
    expect(
      publish.mutations
          .whereType<SetFrameMutation>()
          .map((mutation) => mutation.id)
          .toSet(),
      {parent.id, retainedId},
    );

    bindings.dispatchNativeEvent(
      open.identity.boundaryNodeId.value,
      'publication',
      _publicationEvent(open.identity, stage.stageRevision + 1, 2, 4),
    );
    expect(session.engine.committedSnapshot, same(original));
    bindings.dispatchNativeEvent(
      open.identity.boundaryNodeId.value,
      'publication',
      _publicationEvent(open.identity, stage.stageRevision, 2, 4),
    );
    final published = session.engine.committedSnapshot;
    expect(published[removedId], isNull);
    expect(published[parent.id]!.frame, const Rect.fromLTWH(0, 0, 100, 50));
    expect(published[retainedId]!.frame, const Rect.fromLTWH(0, 0, 100, 50));
    expect(state.mounted, isTrue);
    inspect(session.rootElement);
    expect(retainedElement, same(originalElement));
    expect(retainedElement!.mounted, isTrue);
    bindings.dispatchNativeEvent(removedId.value, 'onPressed', Uint8List(0));
    expect(state.removedTaps, 0);
    bindings.dispatchNativeEvent(retainedId.value, 'onPressed', Uint8List(0));
    expect(state.taps, 1);
    bindings.dispatchNativeEvent(
      open.identity.boundaryNodeId.value,
      'publication',
      _publicationEvent(open.identity, stage.stageRevision, 2, 4),
    );
    expect(session.engine.committedSnapshot, same(published));
  });

  for (final reverse in [false, true]) {
    test(
      'bootstrap promotes two pending no-slot publications: reverse=$reverse',
      () {
        final bindings = _MockBindings();
        final adapter = _FakeAdapter();
        setBootstrapTestOverrides(bindings: bindings, adapter: adapter);
        late _PublicationSiblingState state;
        runApp(_PublicationSiblingRoot((ready) => state = ready));
        final session = activeSessionForTesting!;
        adapter.drain();
        final original = session.engine.committedSnapshot;
        state.removeBoth();
        adapter.drain();

        final opens = bindings.batches
            .expand((batch) => batch.mutations)
            .whereType<PublicationOpenMutation>()
            .toList();
        final stages = bindings.batches
            .expand((batch) => batch.mutations)
            .whereType<PublicationStageMutation>()
            .toList();
        expect(opens, hasLength(2));
        expect(stages, hasLength(2));
        expect(
          opens.map((open) => open.identity.boundaryNodeId).toSet(),
          hasLength(2),
        );
        expect(session.engine.committedSnapshot, same(original));

        for (final stage in stages) {
          bindings.dispatchNativeEvent(
            stage.identity.boundaryNodeId.value,
            'publication',
            _publicationEvent(stage.identity, stage.stageRevision, 1, 2),
          );
        }
        adapter.drain();
        final publishes = bindings.batches
            .expand((batch) => batch.mutations)
            .whereType<PublicationPublishMutation>()
            .toList();
        expect(publishes, hasLength(2));
        final ordered = reverse ? publishes.reversed.toList() : publishes;

        for (final (index, publish) in ordered.indexed) {
          bindings.dispatchNativeEvent(
            publish.identity.boundaryNodeId.value,
            'publication',
            _publicationEvent(publish.identity, publish.stageRevision, 2, 4),
          );
          final current = session.engine.committedSnapshot;
          expect(
            current[opens
                .singleWhere((open) => open.identity == publish.identity)
                .oldRootId],
            isNull,
          );
          if (index == 0) {
            final other = ordered.last.identity;
            expect(
              current[opens
                  .singleWhere((open) => open.identity == other)
                  .oldRootId],
              isNotNull,
            );
            bindings.dispatchNativeEvent(
              publish.identity.boundaryNodeId.value,
              'publication',
              _publicationEvent(publish.identity, publish.stageRevision, 5, 4),
            );
            bindings.dispatchNativeEvent(
              publish.identity.boundaryNodeId.value,
              'publication',
              _publicationEvent(publish.identity, publish.stageRevision, 2, 4),
            );
            expect(session.engine.committedSnapshot, same(current));
          }
        }
        final finalSnapshot = session.engine.committedSnapshot;
        for (final open in opens) {
          expect(finalSnapshot[open.oldRootId], isNull);
        }
      },
    );
  }

  test('native callback defers incompatible replacement to one flush', () {
    final trace = <String>[];
    final bindings = _MockBindings()
      ..onApply = () => trace.add('native commit');
    final adapter = _FakeAdapter();
    adapter.onSchedule = () => trace.add('requestFlush scheduled');
    adapter.onRunScheduled = () => trace.add('scheduled callback begins');
    setBootstrapTestOverrides(bindings: bindings, adapter: adapter);

    runApp(_ReplacementOrderRoot(trace));
    adapter.drain();
    final session = activeSessionForTesting!;
    final originalMaterializer =
        session.engine.materializer! as IncrementalNativeTreeMaterializer;
    session.engine.materializer = DelegateNativeTreeMaterializer(
      originalMaterializer.materialise,
      hasPendingNativeChanges: () =>
          session.rootElement.hasPendingNativeChanges,
      materialiseIncrementalCallback: (root, previous) {
        trace.add('materialization');
        return originalMaterializer.materialiseIncremental(
          rootElement: root,
          previous: previous,
        );
      },
    );

    NativeControlElement? old;
    void find(Element element) {
      if (element is NativeControlElement &&
          element.widget is _ReplacementOld) {
        old = element;
      }
      element.visitChildren(find);
    }

    find(session.rootElement);
    final oldNodeId = old!.nativeId.value;
    adapter.drain();
    trace.clear();

    trace.add('native callback begins');
    bindings.dispatchNativeEvent(oldNodeId, 'onPressed', null);
    trace.add('native callback unwound');
    expect(trace, [
      'native callback begins',
      'setState begins',
      'State mutated',
      'markNeedsBuild',
      'requestFlush scheduled',
      'setState returns',
      'native callback unwound',
    ]);
    expect(old!.mounted, isTrue);
    expect(old!.parent, isNotNull);

    adapter.drain();
    expect(trace, [
      'native callback begins',
      'setState begins',
      'State mutated',
      'markNeedsBuild',
      'requestFlush scheduled',
      'setState returns',
      'native callback unwound',
      'scheduled callback begins',
      'performRebuild',
      'updateChild incompatible replacement',
      'old deactivated',
      'requestFlush scheduled',
      'new mounted',
      'materialization',
      'native commit',
      'scheduled callback begins',
    ]);
    expect(old!.mounted, isFalse);
  });

  test(
    'navigation ingress decodes copied payload and rejects mismatched targets',
    () {
      final bindings = _MockBindings();
      final adapter = _FakeAdapter();
      setBootstrapTestOverrides(bindings: bindings, adapter: adapter);
      final received = <Object?>[];
      runApp(
        SizedBox(
          width: 100,
          height: 100,
          child: _NavigationIngressProbe(received.add),
        ),
      );
      adapter.drain();
      NativeControlElement? target;
      void find(Element element) {
        if (element is NativeControlElement &&
            element.widget is _NavigationIngressProbe) {
          target = element;
        }
        element.visitChildren(find);
      }

      find(activeSessionForTesting!.rootElement);
      final node = target!.nativeId.value;
      final event = NativeNavigationEvent.began(
        NavigationTransactionIdentity(1, node, 1, 0),
      );
      bindings.dispatchNativeEvent(
        node,
        'navigation',
        NativeNavigationCodec.encodeEvent(event),
      );
      expect(received.single, event);
      final wrong = NativeNavigationEvent.began(
        NavigationTransactionIdentity(1, node + 1, 1, 0),
      );
      bindings.dispatchNativeEvent(
        node,
        'navigation',
        NativeNavigationCodec.encodeEvent(wrong),
      );
      expect(received.last, isA<FormatException>());
      bindings.dispatchNativeEvent(node, 'navigation', null);
      expect(received.last, isA<FormatException>());
      expect(received.length, 3);
    },
  );

  tearDown(() {
    setFrameworkErrorObserver(null);
    activeSessionForTesting?.close();
    clearBootstrapTestOverrides();
  });

  group('standalone navigation bar', () {
    for (final withStack in [false, true]) {
      test(
        'controlled selection and independent Android body with stack=$withStack',
        () {
          final bindings = _MockBindings()..buttonAbi = 3;
          final adapter = _FakeAdapter();
          late _StandaloneBarFixtureState state;
          setBootstrapTestOverrides(
            bindings: bindings,
            adapter: adapter,
            measurementService: _ButtonContextMeasurement()
              ..platform = 2
              ..navigationBarHeight = (configuration) =>
                  (jsonDecode(configuration) as List<dynamic>).first == 0
                  ? 64
                  : 70,
          );
          runApp(
            _StandaloneBarFixture(
              withStack: withStack,
              onState: (value) => state = value,
            ),
          );
          adapter.drain();

          final engine = activeSessionForTesting!.engine;
          NativeNode bar() => engine.committedSnapshot.nodes.values.singleWhere(
            (node) => node.viewType.value == 'NavigationBar',
          );
          final id = bar().id;
          List<dynamic> configuration() =>
              jsonDecode(
                    (bar().properties['navigationBar'] as NativeStringValue)
                        .value,
                  )
                  as List<dynamic>;
          NativeNode body(String title) =>
              engine.committedSnapshot.nodes.values.singleWhere(
                (node) => node.properties['title'] == NativeValue.string(title),
              );

          void intent(int index) {
            bindings.dispatchNativeEvent(
              id.value,
              'tabIntent',
              Uint8List.fromList([index]),
            );
            adapter.drain();
          }

          expect(bar().frame.height, 98);
          expect(
            bar().properties['navigationBarBottomInset'],
            const NativeValue.double(34),
          );
          expect(configuration().take(3), [0, true, false]);
          expect(bar().eventTypes, ['tabIntent']);
          expect(engine.committedSnapshot.presentationRootIds, isEmpty);
          final bodyId = body('First 0').id;
          bindings.dispatchNativeEvent(bodyId.value, 'onPressed', null);
          adapter.drain();
          expect(body('First 1').id, bodyId);

          intent(0);
          intent(1);
          expect(state.intents, [0]);
          expect(configuration().first, 0);

          state.select(1);
          adapter.drain();
          expect(configuration().first, 1);
          expect(bar().frame.height, 104);
          expect(bar().id, id);
          expect(state.intents, [0]);
          expect(body('First 1').id, bodyId);

          state.accepts = true;
          intent(0);
          expect(state.intents, [0, 0]);
          expect(configuration().first, 0);
          expect(body('First 1').id, bodyId);

          state.disable();
          adapter.drain();
          intent(0);
          expect(state.intents, [0, 0]);
          expect(configuration().take(3), [0, false, false]);
        },
      );
    }
  });

  group('public paired navigation shell', () {
    const branches = [
      NavigationBranch(key: ValueKey('chats'), body: _ShellCounter('Chats')),
      NavigationBranch(
        key: ValueKey('settings'),
        body: _ShellCounter('Settings'),
      ),
    ];

    for (final bound in [false, true]) {
      test('reports Feed/Saved selected index during switch, bound=$bound', () {
        final adapter = _FakeAdapter();
        final bindings = _MockBindings()..buttonAbi = 3;
        final reports = <FrameworkErrorDetails>[];
        setFrameworkErrorObserver(reports.add);
        setBootstrapTestOverrides(
          bindings: bindings,
          adapter: adapter,
          measurementService: _ButtonContextMeasurement()..platform = 2,
        );
        late NavigationShell shell;
        runApp(
          NavigationShell.builder(
            branches: const [
              NavigationBranch(
                key: ValueKey('feed'),
                body: _ShellCounter('Feed'),
              ),

              NavigationBranch(
                key: ValueKey('saved'),
                body: _ShellCounter('Saved'),
              ),
            ],

            builder: (_, current) {
              shell = current;
              return Scaffold(
                body: current,

                bottomNavigationBar: NavigationBar(
                  selectedIndex: bound ? current.currentIndex : 0,
                  onDestinationSelected: current.goBranch,

                  destinations: const [
                    NavigationDestination(
                      label: 'Feed',
                      icon: Icon.adaptive(
                        material: Icons.home,
                        sfSymbol: SFSymbols.house,
                      ),
                    ),

                    NavigationDestination(
                      label: 'Saved',
                      icon: Icon.adaptive(
                        material: Icons.bookmark,
                        sfSymbol: SFSymbols.bookmark,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
        adapter.drain();
        expect(reports, isEmpty);
        final engine = activeSessionForTesting!.engine;
        final host = engine.committedSnapshot.nodes.values.singleWhere(
          (node) => node.viewType.value == 'NavigationShell',
        );

        bindings.dispatchNativeEvent(
          host.id.value,
          'tabIntent',
          Uint8List.fromList([1]),
        );
        adapter.drain();
        expect(shell.currentIndex, 1);
        if (bound) {
          expect(reports, isEmpty);
          final wire =
              engine.committedSnapshot[host.id]!.properties['navigationShell']!;
          expect(
            (jsonDecode((wire as NativeStringValue).value) as List).first,
            1,
          );
        } else {
          expect(
            reports.single.exception,
            isA<StateError>().having(
              (error) => error.message,
              'message',
              allOf(
                contains('NavigationBar.selectedIndex is 0'),
                contains('NavigationShell.currentIndex is 1'),
                contains('selectedIndex: shell.currentIndex'),
              ),
            ),
          );
        }
      });
    }

    for (final rejectRefreshed in [false, true]) {
      test(
        'restages an initial iOS tab after rejection (repeat: $rejectRefreshed)',
        () async {
          final bindings = _MockBindings()..buttonAbi = 3;
          final adapter = _FakeAdapter();
          final reports = <FrameworkErrorDetails>[];
          final attempts = <PublicationPublishMutation>[];
          setBootstrapTestOverrides(
            bindings: bindings,
            adapter: adapter,
            measurementService: _ButtonContextMeasurement()
              ..platform = 1
              ..iosMappingVersion = 4,
          );
          setFrameworkErrorObserver(reports.add);
          bindings.nativeCommitStatus = (batch) {
            final publish = batch.mutations
                .whereType<PublicationPublishMutation>()
                .singleOrNull;
            if (publish == null) return 0;
            attempts.add(publish);
            return attempts.length == 1 || rejectRefreshed
                ? NativeHostErrorCode.errorPublicationNotDrawable.code
                : 0;
          };

          runApp(
            NavigationShell.builder(
              branches: [
                NavigationBranch(
                  routes: [
                    NativeRoute<void>(
                      path: '/browse',
                      builder: (_, _) => const Text('Browse list'),
                    ),
                  ],
                ),

                branches.last,
              ],

              builder: (_, shell) => Scaffold(
                body: shell,

                bottomNavigationBar: NavigationBar(
                  selectedIndex: shell.currentIndex,
                  onDestinationSelected: shell.goBranch,
                  destinations: _shellDestinations,
                ),
              ),
            ),
          );
          adapter.drain();
          final engine = activeSessionForTesting!.engine;
          final shell = engine.committedSnapshot.nodes.values.singleWhere(
            (node) => node.viewType.value == 'NavigationShell',
          );
          final environment = bindings.testEnvironment!;
          bindings.dispatchNativeEvent(
            shell.id.value,
            'tabViewport',
            Uint8List.fromList([
              0,
              ...NativeEnvironmentCodec.encodeRoot(environment),
            ]),
          );
          adapter.drain();
          await Future<void>.delayed(Duration.zero);
          adapter.drain();

          Iterable<PublicationStageMutation> stages() => bindings.batches
              .expand((batch) => batch.mutations)
              .whereType<PublicationStageMutation>();
          final prepare = stages()
              .expand((stage) => stage.mutations)
              .whereType<NavigationMutation>()
              .single
              .command;
          bindings.dispatchNativeEvent(
            prepare.identity.navigatorId,
            'navigation',
            NativeNavigationCodec.encodeEvent(
              NativeNavigationEvent.metrics(
                prepare.identity,
                prepare.edits.single.incoming!.presentationId,
                2,
                environment,
              ),
            ),
          );
          adapter.drain();
          final prior = stages().last;
          final baseline = engine.committedSnapshot;

          void signal(int revision, int tag, int phase) {
            bindings.dispatchNativeEvent(
              prior.identity.boundaryNodeId.value,
              'publication',
              _publicationEvent(prior.identity, revision, tag, phase),
            );
            adapter.drain();
          }

          signal(prior.stageRevision, 1, 2);
          final refreshed = stages().last;
          expect(attempts, hasLength(1));
          expect(reports, isEmpty);
          expect(engine.committedSnapshot, same(baseline));
          expect(refreshed.identity, prior.identity);
          expect(refreshed.stageRevision, prior.stageRevision + 1);
          expect(refreshed.requiredPresentations, prior.requiredPresentations);
          expect(refreshed.mutations, isEmpty);

          signal(prior.stageRevision, 1, 2);
          expect(attempts, hasLength(1));
          signal(refreshed.stageRevision, 1, 2);
          expect(attempts, hasLength(2));
          expect(attempts.last.stageRevision, refreshed.stageRevision);
          expect(engine.committedSnapshot, same(baseline));

          if (rejectRefreshed) {
            expect(reports.single.exception, isA<NativelyHostException>());
            signal(refreshed.stageRevision, 1, 2);
            signal(refreshed.stageRevision, 2, 4);
            expect(attempts, hasLength(2));
            expect(stages().last, same(refreshed));
            expect(engine.committedSnapshot, same(baseline));
            expect(reports, hasLength(1));
            return;
          }

          signal(prior.stageRevision, 2, 4);
          expect(engine.committedSnapshot, same(baseline));
          signal(refreshed.stageRevision, 2, 4);
          expect(
            engine.committedSnapshot[prior.identity.candidateRootId],
            isNotNull,
          );
          expect(reports, isEmpty);
        },
      );
    }

    for (final (platform, os, admitsSearch, options, automatic) in [
      (1, 26, true, 0, null),
      (1, 18, false, 0, null),
      (2, 37, false, 0, null),
      (1, 26, true, 1, null),
      (1, 18, false, 1, null),
      (2, 37, false, 1, null),
      (1, 26, true, 0, true),
      (1, 26, true, 6, false),
      (1, 26, true, 7, false),
      (1, 27, true, 7, false),
      (1, 18, false, 0, false),
      (2, 37, false, 0, false),
    ]) {
      test('paired Search on platform $platform OS $os, host options $options, '
          'automatic activation $automatic', () {
        final search = AppBarSearchController();
        final intents = <int>[];
        late NavigationShell shell;
        final bindings = _MockBindings()..buttonAbi = 3;
        final adapter = _FakeAdapter();
        final searchEnabled = options != 1;
        final reports = <FrameworkErrorDetails>[];
        setBootstrapTestOverrides(
          bindings: bindings,
          adapter: adapter,
          measurementService: _ButtonContextMeasurement()
            ..platform = platform
            ..iosMappingVersion = 4
            ..osMajorVersion = os
            ..navigationOptions = options,
        );
        setFrameworkErrorObserver(reports.add);
        runApp(
          NavigationShell.builder(
            branches: branches,
            builder: (_, current) {
              shell = current;
              return Scaffold(
                body: current,

                bottomNavigationBar: NavigationBar(
                  selectedIndex: current.currentIndex,
                  onDestinationSelected: intents.add,
                  ios: IOSNavigationBarOptions(
                    automaticallyActivatesSearch: automatic,
                  ),
                  destinations: [
                    _shellDestinations.first,

                    NavigationDestination.search(
                      icon: _shellDestinations.last.icon,
                      label: 'Search',
                      enabled: searchEnabled,
                      search: AppBarSearch(
                        controller: search,
                        results: const Text('Search results'),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
        adapter.drain();

        if (automatic == false && admitsSearch && options < 7) {
          expect(
            reports.single.exception,
            isA<UnsupportedError>().having(
              (error) => error.message,
              'message',
              contains('host capability 7'),
            ),
          );
          expect(bindings.mountCount, 0);
          activeSessionForTesting?.close();
          search.dispose();
          return;
        }

        final snapshot = activeSessionForTesting!.engine.committedSnapshot;
        final host = snapshot.nodes.values.singleWhere(
          (node) => node.viewType.value == 'NavigationShell',
        );
        final configuration =
            jsonDecode(
                  (host.properties['navigationShell']! as NativeStringValue)
                      .value,
                )
                as List<dynamic>;
        expect(
          configuration.length,
          (admitsSearch ? 3 : 2) + (options == 0 ? 0 : 1),
        );
        if (options != 0) {
          final metadata = configuration.last as Map<String, Object?>;
          expect(metadata['version'], automatic == false ? 7 : 1);
          expect(metadata['enabled'], searchEnabled ? null : [true, false]);
          expect(
            metadata['iosAutomaticallyActivatesSearch'],
            automatic == false ? false : null,
          );
        }
        expect(search.isAttached, admitsSearch);
        expect(host.eventTypes, {'tabIntent', 'tabViewport'});

        if (admitsSearch) {
          expect(host.children.single.value, configuration[2]);
          expect(
            snapshot[host.children.single]!.viewType.value,
            'AppBarSearch',
          );
          bindings.dispatchNativeEvent(
            host.id.value,
            'tabIntent',
            Uint8List.fromList([1]),
          );
          expect(intents, [if (searchEnabled) 1]);
          expect(shell.currentIndex, 0);

          shell.goBranch(1);
          adapter.drain();
          bindings.dispatchNativeEvent(
            host.id.value,
            'tabIntent',
            Uint8List.fromList([0]),
          );
          adapter.drain();
          expect(shell.currentIndex, 1);
          expect(intents, [if (searchEnabled) 1, 0]);

          shell.goBranch(0);
          adapter.drain();
          expect(shell.currentIndex, 0);
          expect(intents, [if (searchEnabled) 1, 0]);
        }

        activeSessionForTesting!.close();
        search.dispose();
      });
    }

    for (final (platform, os, expected) in [
      (
        1,
        17,
        <String, Object?>{
          'version': 1,
          'enabled': [true, false],
        },
      ),
      (
        1,
        18,
        <String, Object?>{
          'version': 2,
          'enabled': [true, false],
          'iosMode': 'tabSidebar',
        },
      ),
      (
        1,
        26,
        <String, Object?>{
          'version': 2,
          'enabled': [true, false],
          'iosMode': 'tabSidebar',
          'iosMinimizeBehavior': 'onScrollUp',
        },
      ),
      (
        1,
        27,
        <String, Object?>{
          'version': 5,
          'enabled': [true, false],
          'iosMode': 'tabSidebar',
          'iosMinimizeBehavior': 'onScrollUp',
          'iosProminentDestinationIndex': 0,
        },
      ),
      (
        2,
        37,
        <String, Object?>{
          'version': 1,
          'enabled': [true, false],
        },
      ),
    ]) {
      test('paired footer iOS policies project on $platform OS $os', () {
        final adapter = _FakeAdapter();
        final bindings = _MockBindings()..buttonAbi = 3;
        setBootstrapTestOverrides(
          bindings: bindings,
          adapter: adapter,
          measurementService: _ButtonContextMeasurement()
            ..platform = platform
            ..iosMappingVersion = 4
            ..osMajorVersion = os
            ..navigationOptions = platform == 1 ? (os >= 27 ? 5 : 2) : 1,
        );
        runApp(
          NavigationShell.builder(
            branches: branches,
            builder: (_, shell) {
              return Scaffold(
                body: shell,

                bottomNavigationBar: NavigationBar(
                  selectedIndex: shell.currentIndex,
                  onDestinationSelected: shell.goBranch,
                  ios: const .new(
                    mode: .tabSidebar,
                    minimizeBehavior: .onScrollUp,
                    prominentDestinationIndex: 0,
                  ),
                  destinations: [
                    _shellDestinations.first,

                    NavigationDestination(
                      label: 'Other',
                      icon: _shellDestinations.last.icon,
                      enabled: false,
                    ),
                  ],
                ),
              );
            },
          ),
        );
        adapter.drain();
        final session = activeSessionForTesting!;
        final host = session.engine.committedSnapshot.nodes.values.singleWhere(
          (node) => node.viewType.value == 'NavigationShell',
        );
        final declaration =
            jsonDecode(
                  (host.properties['navigationShell']! as NativeStringValue)
                      .value,
                )
                as List<Object?>;
        expect(declaration.last, {...expected, 'rtl': false});
        session.close();
      });
    }

    for (final (index, capability, error) in [
      (-1, 5, isA<RangeError>()),
      (2, 5, isA<RangeError>()),
      (1, 5, isA<ArgumentError>()),
      (
        0,
        4,
        isA<UnsupportedError>().having(
          (error) => error.message,
          'message',
          contains('host capability 5'),
        ),
      ),
    ]) {
      test(
        'paired prominence validates index $index with host $capability',
        () {
          final adapter = _FakeAdapter();
          final bindings = _MockBindings()..buttonAbi = 3;
          final reports = <FrameworkErrorDetails>[];
          setBootstrapTestOverrides(
            bindings: bindings,
            adapter: adapter,
            measurementService: _ButtonContextMeasurement()
              ..platform = 1
              ..osMajorVersion = 27
              ..iosMappingVersion = 4
              ..navigationOptions = capability,
          );
          setFrameworkErrorObserver(reports.add);
          final search = AppBarSearchController();

          runApp(
            NavigationShell.builder(
              branches: branches,
              builder: (_, shell) {
                return Scaffold(
                  body: shell,

                  bottomNavigationBar: NavigationBar(
                    ios: IOSNavigationBarOptions(
                      prominentDestinationIndex: index,
                    ),

                    destinations: [
                      _shellDestinations.first,

                      NavigationDestination.search(
                        icon: _shellDestinations.last.icon,
                        label: 'Search',
                        search: AppBarSearch(
                          controller: search,
                          resultsBuilder: (_, _) => const Text('Results'),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          );
          adapter.drain();

          expect(reports.single.exception, error);
          expect(bindings.mountCount, 0);
          activeSessionForTesting?.close();
          search.dispose();
        },
      );
    }

    for (final (version, capability) in [(27, 11), (27, 10), (26, 11)]) {
      test(
        'standalone hosted scroll acknowledgement on iOS $version host $capability',
        () {
          final adapter = _FakeAdapter();
          final bindings = _MockBindings()..buttonAbi = 3;
          setBootstrapTestOverrides(
            bindings: bindings,
            adapter: adapter,
            measurementService: _ButtonContextMeasurement()
              ..platform = 1
              ..osMajorVersion = version
              ..iosMappingVersion = 4
              ..navigationOptions = capability
              ..navigationBarHeight = (configuration) {
                expect(
                  configuration,
                  isNot(contains('iosHostedPrimaryScroll')),
                );
                return 83;
              },
          );

          final bodies = {
            for (final key in ['A', 'B'])
              key: SingleChildScrollView(
                key: ValueKey(key),

                child: const SizedBox(height: 1200, child: Text('Messages')),
              ),
          };

          void show(
            String key, {
            bool withBar = true,
            bool withMinimization = true,
          }) {
            runApp(
              Scaffold(
                appBar: const AppBar(title: Text('Inbox')),

                body: bodies[key]!,

                bottomNavigationBar: withBar
                    ? NavigationBar(
                        destinations: _shellDestinations,
                        ios: IOSNavigationBarOptions(
                          minimizeBehavior: withMinimization
                              ? IOSTabBarMinimizeBehavior.onScrollDown
                              : null,
                        ),
                      )
                    : null,
              ),
            );
            adapter.drain();
          }

          show('A');
          final engine = activeSessionForTesting!.engine;
          NativeNode node(String type) => engine.committedSnapshot.nodes.values
              .singleWhere((node) => node.viewType.value == type);
          NativeNode scroll() => node('UIScrollView');
          final bar = node('NavigationBar');
          final first = scroll().id.value;
          final padded = scroll().properties['contentHeight'];
          expect(
            scroll().properties['contentScrollView'],
            const NativeValue.bool(true),
          );
          expect(padded, isNot(const NativeValue.double(1200)));

          Map<String, Object?> options() {
            final raw =
                node('NavigationBar').properties['navigationBar']!
                    as NativeStringValue;
            return (jsonDecode(raw.value) as List).last as Map<String, Object?>;
          }

          void acknowledge(int scrollId) {
            final data = ByteData(8)..setUint64(0, scrollId, Endian.little);
            bindings.dispatchNativeEvent(
              bar.id.value,
              'tabHostedScroll',
              data.buffer.asUint8List(),
            );
            adapter.drain();
          }

          expect(options()['iosPrimaryScroll'], first);
          if (version < 27 || capability < 11) {
            expect(options()['version'], 3);
            expect(bar.eventTypes, isNot(contains('tabHostedScroll')));
            return;
          }
          expect(options()['version'], 11);
          expect(options()['iosHostedPrimaryScroll'], true);
          expect(bar.eventTypes, contains('tabHostedScroll'));
          acknowledge(first);
          expect(
            scroll().properties['contentHeight'],
            const NativeValue.double(1200),
          );

          show('B');
          final second = scroll().id.value;
          expect(node('NavigationBar').id, bar.id);
          expect(second, isNot(first));
          expect(options()['iosPrimaryScroll'], second);
          expect(options()['iosHostedPrimaryScroll'], true);
          expect(
            scroll().properties['contentScrollView'],
            const NativeValue.bool(true),
          );
          expect(scroll().properties['contentHeight'], padded);
          acknowledge(first);
          expect(scroll().properties['contentHeight'], padded);
          acknowledge(second);
          expect(
            scroll().properties['contentHeight'],
            const NativeValue.double(1200),
          );
          acknowledge(0);
          expect(scroll().properties['contentHeight'], padded);
          acknowledge(second);
          show('B', withMinimization: false);
          expect(
            node('NavigationBar').eventTypes,
            isNot(contains('tabHostedScroll')),
          );
          expect(scroll().properties['contentHeight'], padded);
          show('B');
          expect(scroll().id.value, second);
          expect(node('NavigationBar').eventTypes, contains('tabHostedScroll'));
          expect(scroll().properties['contentHeight'], padded);
          acknowledge(second);
          expect(
            scroll().properties['contentHeight'],
            const NativeValue.double(1200),
          );
          show('B', withBar: false);
          acknowledge(second);
          expect(engine.committedSnapshot[bar.id], isNull);
        },
      );
    }

    for (final withControls in [false, true]) {
      test(
        'standalone accessory cold geometry and reversal, controls=$withControls',
        () {
          final adapter = _FakeAdapter();
          final bindings = _MockBindings()..buttonAbi = 3;
          final measuredWidths = <double>[];
          const initialWidth = 348.0;
          const searchWidth = 334.0;
          final contentInsets = withControls ? 84 : 20;
          final measurement = _ButtonContextMeasurement()
            ..osMajorVersion = 27
            ..iosMappingVersion = 4
            ..navigationOptions = 11
            ..searchVersion = 1
            ..detachedSearchVersion = 1
            ..navigationBarHeight = ((_) => 83)
            ..paragraph = (request) {
              if (request.text.content == 'Now Playing') {
                measuredWidths.add(request.text.maxWidth);
                expect(request.direction, TextDirection.rtl);
                return MeasurementResult(
                  size: Size(
                    request.text.maxWidth,
                    request.text.maxWidth == initialWidth - contentInsets
                        ? 16
                        : 32,
                  ),
                );
              }
              return const MeasurementResult(size: Size(32, 16));
            };
          setBootstrapTestOverrides(
            bindings: bindings,
            adapter: adapter,
            measurementService: measurement,
          );
          final search = AppBarSearchController();
          var builderCalls = 0;
          var taps = 0;
          runApp(
            Scaffold(
              body: const SizedBox.expand(),

              bottomNavigationBar: NavigationBar(
                ios: IOSNavigationBarOptions(
                  bottomAccessory: (_, _) {
                    builderCalls++;
                    return Directionality(
                      textDirection: TextDirection.rtl,

                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),

                        child: Row(
                          children: [
                            const Expanded(child: Text('Now Playing')),

                            if (withControls)
                              SizedBox(
                                width: 32,
                                height: 32,

                                child: TextButton(
                                  onPressed: () => taps++,

                                  child: const Text('Play'),
                                ),
                              ),

                            if (withControls)
                              SizedBox(
                                width: 32,
                                height: 32,

                                child: TextButton(
                                  onPressed: () => taps++,

                                  child: const Text('Skip'),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                destinations: [
                  _shellDestinations.first,

                  NavigationDestination.search(
                    icon: _shellDestinations.last.icon,
                    label: 'Search',
                    search: AppBarSearch(
                      controller: search,
                      resultsBuilder: (_, _) => const Text('Results'),
                    ),
                  ),
                ],
              ),
            ),
          );
          adapter.drain();

          final session = activeSessionForTesting!;
          final engine = session.engine;
          final root = engine.rootElement! as NativeControlRootElement;
          final footer = engine.committedSnapshot.nodes.values.singleWhere(
            (node) => node.viewType.value == 'NavigationBar',
          );
          final options =
              jsonDecode(
                    (footer.properties['navigationBar'] as NativeStringValue)
                        .value,
                  )
                  as List;
          final rootId = NativeNodeId(
            (options.last as Map)['iosBottomAccessoryRoot'] as int,
          );
          final initialEnvironment = _accessoryAllocation(initialWidth);
          final allocation = ByteData(16)
            ..setUint64(0, rootId.value, Endian.little)
            ..setFloat64(8, 139, Endian.little);
          bindings.dispatchNativeEvent(
            footer.id.value,
            'tabAccessoryViewport',
            Uint8List.fromList([
              0x81,
              ...allocation.buffer.asUint8List(),
              ...NativeEnvironmentCodec.encodeRoot(initialEnvironment),
            ]),
          );
          adapter.drain();
          final snapshot = engine.committedSnapshot;
          final title = snapshot.nodes.values.singleWhere(
            (node) =>
                node.properties['text'] ==
                const NativeValue.string('Now Playing'),
          );
          final offered = NativeEnvironmentCodec.decodeRoot(
            NativeEnvironmentCodec.encodeRoot(
              _accessoryAllocation(searchWidth, keyboardOverlap: 48),
            ),
          );
          final footerElement = root.nativeControl(footer.id);
          final presentation = standaloneAccessoryLayoutRoot(
            footerElement,
            rootId,
            offered,
          )!;
          final scaled = NativeEnvironmentCodec.decodeRoot(
            NativeEnvironmentCodec.encodeRoot(
              _accessoryAllocation(searchWidth, scale: 2),
            ),
          );
          expect(
            standaloneAccessoryLayoutRoot(footerElement, rootId, scaled),
            isNull,
          );
          expect(
            standaloneAccessoryLayoutRoot(
              footerElement,
              NativeNodeId(rootId.value + 999),
              offered,
            ),
            isNull,
          );
          final coldWidth = searchWidth - contentInsets;
          expect(measuredWidths, [initialWidth - contentInsets]);
          final event = NativeEventDescriptor(
            nodeId: title.id,
            eventType: 'fixture',
          );
          final ingress = <int>[];
          engine.registerEventCallback(
            event,
            (payload) => ingress.add(payload! as int),
          );
          expect(
            engine.prepareStandaloneAccessoryLayout(
              scope: presentation,
              layoutScope: presentation.layoutNode,
              prepareAndApply: () {
                final prepared = root.prepareStandaloneAccessoryFrames(
                  presentation,
                  const Size(searchWidth, 48),
                )!;
                final frames = prepared.frames
                    .whereType<SetFrameMutation>()
                    .toList();
                expect(frames, hasLength(withControls ? 3 : 1));
                expect(
                  frames.singleWhere((frame) => frame.id == title.id).frame,
                  Rect.fromLTWH(withControls ? 74 : 10, 8, coldWidth, 32),
                );
                expect(engine.committedSnapshot, same(snapshot));
                expect(
                  presentation.layoutNode.size,
                  const Size(initialWidth, 48),
                );
                expect(
                  engine.prepareStandaloneAccessoryLayout(
                    scope: presentation,
                    layoutScope: presentation.layoutNode,
                    prepareAndApply: () => fail('recursive layout ran'),
                  ),
                  1,
                );
                engine.dispatchEvent(event, 1);
                prepared.acknowledge();
                return 0;
              },
            ),
            0,
          );
          engine.dispatchEvent(event, 2);
          expect(ingress, isEmpty);
          expect(measuredWidths.last, coldWidth);
          expect(builderCalls, 1);

          // No viewport change arrives when UIKit returns to its original
          // width before publishing the first sample. The normal diff must
          // still restore the physically applied frame.
          bindings.batches.clear();
          if (withControls) {
            bindings.nativeCommitStatus = (_) => -13;
            expect(engine.flush, throwsA(isA<NativelyHostException>()));
            expect(engine.committedSnapshot, same(snapshot));
            bindings.nativeCommitStatus = null;
          }
          final scope = engine.flush();
          expect(ingress, [1, 2]);
          expect(
            scope.mutations,
            contains(SetFrameMutation(id: title.id, frame: title.frame)),
          );
          expect(engine.committedSnapshot[title.id]!.frame, title.frame);
          expect(engine.flush().mutations, isEmpty);

          for (final width in [searchWidth, initialWidth]) {
            expect(
              engine.prepareStandaloneAccessoryLayout(
                scope: presentation,
                layoutScope: presentation.layoutNode,
                prepareAndApply: () {
                  root
                      .prepareStandaloneAccessoryFrames(
                        presentation,
                        Size(width, 48),
                      )!
                      .acknowledge();
                  return 0;
                },
              ),
              0,
            );
          }
          expect(engine.flush().mutations, isEmpty);

          if (withControls) {
            final play = snapshot.nodes.values.singleWhere(
              (node) =>
                  node.properties['title'] == const NativeValue.string('Play'),
            );
            bindings.dispatchNativeEvent(play.id.value, 'onPressed', null);
            adapter.drain();
            expect(taps, 1);
          }
          expect(builderCalls, 1);
          session.close();
          expect(
            standaloneAccessoryLayoutRoot(footerElement, rootId, offered),
            isNull,
          );
          search.dispose();
        },
      );
    }

    test(
      'paired legacy viewport accepts only the current accessory and pane',
      () async {
        final adapter = _FakeAdapter();
        final bindings = _MockBindings()..buttonAbi = 3;
        final reports = <FrameworkErrorDetails>[];
        setFrameworkErrorObserver(reports.add);
        setBootstrapTestOverrides(
          bindings: bindings,
          adapter: adapter,
          measurementService: _ButtonContextMeasurement()
            ..platform = 1
            ..osMajorVersion = 18
            ..iosMappingVersion = 4
            ..navigationOptions = 13,
        );

        void show({required bool accessory}) {
          runApp(
            NavigationShell.builder(
              branches: const [
                NavigationBranch(
                  key: ValueKey('scroll'),

                  body: SingleChildScrollView(
                    child: SizedBox(
                      height: 1200,
                      child: Text('Primary scroll'),
                    ),
                  ),
                ),

                NavigationBranch(
                  key: ValueKey('static'),

                  body: SizedBox.expand(
                    child: DecoratedBox(
                      decoration: BoxDecoration(color: Color(0xFF124579)),
                    ),
                  ),
                ),
              ],
              builder: (_, shell) {
                return Scaffold(
                  body: shell,

                  bottomNavigationBar: NavigationBar(
                    selectedIndex: shell.currentIndex,
                    onDestinationSelected: shell.goBranch,
                    destinations: _shellDestinations,
                    ios: IOSNavigationBarOptions(
                      bottomAccessory: accessory
                          ? (_, _) => const Text('Accessory')
                          : null,
                    ),
                  ),
                );
              },
            ),
          );
          adapter.drain();
        }

        show(accessory: true);
        final engine = activeSessionForTesting!.engine;
        final shell = engine.committedSnapshot.nodes.values.singleWhere(
          (node) => node.viewType.value == 'NavigationShell',
        );
        final options =
            (jsonDecode(
                          (shell.properties['navigationShell']
                                  as NativeStringValue)
                              .value,
                        )
                        as List)
                    .last
                as Map;
        expect(options['version'], 13);
        final rootId = options['iosBottomAccessoryRoot'] as int;
        final environment = NativeEnvironmentCodec.encodeRoot(
          _accessoryAllocation(348, height: 620),
        );

        Future<void> viewport(
          int index, {
          int? owner,
          double clearance = 64,
          bool malformed = false,
        }) async {
          final attachment = ByteData(16)
            ..setUint64(0, owner ?? 0, Endian.little)
            ..setFloat64(8, clearance, Endian.little);
          bindings.dispatchNativeEvent(
            shell.id.value,
            'tabViewport',
            Uint8List.fromList([
              index | (owner == null ? 0 : 0x80),
              if (owner != null) ...attachment.buffer.asUint8List(),
              ...environment,
              if (malformed) 0,
            ]),
          );
          adapter.drain();
          await Future<void>.delayed(Duration.zero);
          adapter.drain();
        }

        Iterable<NativeNode> scrolls() => engine.committedSnapshot.nodes.values
            .where((node) => node.viewType.value == 'UIScrollView');
        NativeNode staticBody() =>
            engine.committedSnapshot.nodes.values.singleWhere(
              (node) =>
                  node.properties['backgroundColor'] ==
                  const NativeColorValue(0xFF124579),
            );

        await viewport(0);
        await viewport(0, owner: rootId + 1);
        await viewport(1, owner: rootId);
        await viewport(0, owner: rootId, clearance: double.infinity);
        await viewport(0, owner: rootId, malformed: true);
        expect(scrolls(), isEmpty);
        expect(reports, hasLength(2));
        expect(
          reports.map((report) => report.exception),
          everyElement(isA<ArgumentError>()),
        );

        await viewport(0, owner: rootId);
        final scroll = scrolls().single;
        expect(scroll.frame.height, 620);
        expect(
          scroll.properties['contentHeight'],
          const NativeValue.double(1264),
        );

        bindings.dispatchNativeEvent(
          shell.id.value,
          'tabIntent',
          Uint8List.fromList([1]),
        );
        adapter.drain();
        await viewport(1, owner: rootId);
        expect(staticBody().frame.height, 556);
        await viewport(1, owner: rootId, clearance: 0);
        expect(staticBody().frame.height, 620);
        await viewport(1, owner: rootId);
        expect(staticBody().frame.height, 556);

        show(accessory: false);
        await viewport(1);
        await viewport(1, owner: rootId);
        expect(staticBody().frame.height, 620);
        expect(engine.committedSnapshot[scroll.id], isNotNull);
      },
    );

    for (final (platform, version, capability, wireVersion) in [
      (1, 26, 10, 10),
      (1, 26, 12, 10),
      (1, 26, 13, 10),
      (1, 26, 9, null),
      (1, 18, 11, null),
      (1, 18, 12, 12),
      (1, 18, 13, 13),
      (1, 17, 13, 12),
      (1, 15, 12, 12),
      (1, 14, 12, null),
      (2, 37, 1, null),
    ]) {
      test(
        'standalone accessory for platform $platform OS $version host $capability',
        () {
          final adapter = _FakeAdapter();
          final bindings = _MockBindings()..buttonAbi = 3;
          final placements = <IOSTabAccessoryPlacement>[];
          var accessoryBuilds = 0;
          setBootstrapTestOverrides(
            bindings: bindings,
            adapter: adapter,
            measurementService: _ButtonContextMeasurement()
              ..platform = platform
              ..osMajorVersion = version
              ..iosMappingVersion = 4
              ..navigationOptions = capability
              ..navigationBarHeight = (configuration) {
                expect(
                  configuration,
                  isNot(contains('iosBottomAccessoryRoot')),
                );
                return 83;
              },
          );
          void show({
            bool withAccessory = true,
            bool withScroll = true,
            bool withOtherScroll = false,
            String? label,
          }) {
            runApp(
              Scaffold(
                body: IndexedStack(
                  index: withOtherScroll ? 2 : (withScroll ? 0 : 1),
                  sizing: .expand,
                  children: [
                    if (wireVersion == 13)
                      ListView.builder(
                        itemCount: 24,
                        itemExtent: 50,
                        padding: EdgeInsets.zero,
                        itemBuilder: (_, _) => const SizedBox(height: 50),
                      )
                    else
                      const SingleChildScrollView(
                        child: SizedBox(
                          height: 1200,
                          child: Text('Ordinary body'),
                        ),
                      ),

                    const DecoratedBox(
                      decoration: BoxDecoration(color: Color(0xFF124578)),
                    ),

                    if (wireVersion == 10 || wireVersion == 13)
                      ListView.builder(
                        itemCount: 25,
                        itemExtent: 50,
                        padding: EdgeInsets.zero,
                        itemBuilder: (_, _) => const SizedBox(height: 50),
                      ),
                  ],
                ),

                bottomNavigationBar: NavigationBar(
                  destinations: _shellDestinations,
                  ios: IOSNavigationBarOptions(
                    bottomAccessory: withAccessory
                        ? (_, placement) {
                            placements.add(placement);
                            return _ShellCounter(
                              label ?? placement.name,
                              onBuild: () => accessoryBuilds++,
                            );
                          }
                        : null,
                  ),
                ),
              ),
            );
            adapter.drain();
          }

          show();
          final engine = activeSessionForTesting!.engine;
          NativeNode bar() => engine.committedSnapshot.nodes.values.singleWhere(
            (node) => node.viewType.value == 'NavigationBar',
          );
          NativeNode scroll() => engine.committedSnapshot.nodes.values
              .firstWhere((node) => node.viewType.value == 'UIScrollView');
          final encoded =
              bar().properties['navigationBar'] as NativeStringValue;
          final metadata = (jsonDecode(encoded.value) as List).last;
          expect(placements, isEmpty);
          if (wireVersion == null) {
            expect(encoded.value, isNot(contains('iosBottomAccessoryRoot')));
            expect(bar().eventTypes, isNot(contains('tabAccessoryViewport')));
            return;
          }
          final legacy = wireVersion == 12 || wireVersion == 13;
          final underlap = wireVersion == 13;
          final rootId = (metadata as Map)['iosBottomAccessoryRoot'] as int;
          expect(metadata['version'], wireVersion);
          expect(bar().children, isEmpty);
          void allocate(
            int placement,
            double clearance, {
            int? owner,
            double width = 348,
          }) {
            final values = ByteData(16)
              ..setUint64(0, owner ?? rootId, Endian.little)
              ..setFloat64(8, clearance, Endian.little);
            bindings.dispatchNativeEvent(
              bar().id.value,
              'tabAccessoryViewport',
              Uint8List.fromList([
                placement | 0x80,
                ...values.buffer.asUint8List(),
                ...NativeEnvironmentCodec.encodeRoot(
                  _accessoryAllocation(
                    width,
                    height: underlap ? 64 : (legacy ? 52 : 48),
                  ),
                ),
              ]),
            );
            adapter.drain();
          }

          final root = NativeNodeId(rootId);
          final initialBar = bar().frame;
          final initialScroll = scroll().frame;
          expect(engine.committedSnapshot[root]!.children, isEmpty);
          final clearance = underlap ? 64.0 : (legacy ? 52.0 : 139.0);
          allocate(1, clearance, owner: rootId + 1);
          expect(placements, isEmpty);
          allocate(1, clearance);
          expect(placements.last, IOSTabAccessoryPlacement.regular);
          if (legacy) {
            expect(bar().frame.height, initialBar.height);
            expect(bar().frame.top, initialBar.top + clearance);
            expect(
              scroll().frame.height,
              underlap ? initialScroll.height : initialScroll.height - 52,
            );
            expect(
              scroll().properties['contentHeight'],
              NativeValue.double(underlap ? 1323 : 1259),
            );
          } else {
            expect(bar().frame.height, 139);
            expect(
              scroll().properties['contentHeight'],
              // 1200 pt of content, 59 pt of top safe area, and 139 pt
              // of resting bar and accessory clearance in this environment.
              const NativeValue.double(1398),
            );
            final selectedScrollId = scroll().id;
            NativeValue? extent(NativeNodeId id) =>
                engine.committedSnapshot[id]!.properties['contentHeight'];

            bindings.batches.clear();
            show(withOtherScroll: true);
            expect(extent(selectedScrollId), const NativeValue.double(1398));
            show();
            expect(extent(selectedScrollId), const NativeValue.double(1398));
            expect(
              bindings.batches
                  .expand((batch) => batch.mutations)
                  .whereType<ScrollToMutation>(),
              isEmpty,
            );

            show(withOtherScroll: true);
            allocate(1, 142);
            expect(extent(selectedScrollId), const NativeValue.double(1259));
            allocate(1, clearance);
            expect(extent(selectedScrollId), const NativeValue.double(1259));
            show();
            expect(extent(selectedScrollId), const NativeValue.double(1398));
          }
          if (underlap) {
            final selectedScrollId = scroll().id;
            final endpoint = 1323 - scroll().frame.height;
            final offset = ByteData(8)..setFloat64(0, endpoint, Endian.little);
            bindings.dispatchNativeEvent(
              selectedScrollId.value,
              'scroll',
              offset.buffer.asUint8List(),
            );
            adapter.drain();
            bindings.batches.clear();
            final otherScrollId = engine.committedSnapshot.nodes.values
                .singleWhere(
                  (node) =>
                      node.viewType.value == 'UIScrollView' &&
                      node.id != selectedScrollId,
                )
                .id;

            NativeValue? extent(NativeNodeId id) =>
                engine.committedSnapshot[id]!.properties['contentHeight'];

            expect(extent(otherScrollId), const NativeValue.double(1250));
            show(withOtherScroll: true);
            expect(scroll().frame.height, initialScroll.height);
            expect(extent(selectedScrollId), const NativeValue.double(1323));
            expect(extent(otherScrollId), const NativeValue.double(1373));

            show();
            expect(extent(selectedScrollId), const NativeValue.double(1323));
            expect(extent(otherScrollId), const NativeValue.double(1373));

            bindings.dispatchNativeEvent(
              0,
              '__natively_environment__',
              NativeEnvironmentCodec.encodeRoot(
                _accessoryAllocation(393, height: 852, keyboardOverlap: 320),
              ),
            );
            adapter.drain();
            expect(extent(selectedScrollId), const NativeValue.double(1200));
            expect(extent(otherScrollId), const NativeValue.double(1309));
            bindings.dispatchNativeEvent(
              0,
              '__natively_environment__',
              NativeEnvironmentCodec.encodeRoot(bindings.queryEnvironment()!),
            );
            adapter.drain();
            expect(extent(selectedScrollId), const NativeValue.double(1323));
            expect(extent(otherScrollId), const NativeValue.double(1309));
            show(withOtherScroll: true);
            show();

            show(withScroll: false);
            expect(extent(selectedScrollId), const NativeValue.double(1200));
            expect(extent(otherScrollId), const NativeValue.double(1250));
            final staticBody = engine.committedSnapshot.nodes.values
                .singleWhere(
                  (node) =>
                      node.properties['backgroundColor'] ==
                      const NativeColorValue(0xFF124578),
                );
            expect(staticBody.frame.height, initialScroll.height - 64);
            show();
            expect(scroll().id, selectedScrollId);
            expect(scroll().frame.height, initialScroll.height);
            expect(
              scroll().properties['contentHeight'],
              const NativeValue.double(1323),
            );
            expect(
              bindings.batches
                  .expand((batch) => batch.mutations)
                  .whereType<ScrollToMutation>()
                  .where((mutation) => mutation.id == selectedScrollId),
              isEmpty,
            );
          }
          final button = engine.committedSnapshot.nodes.values.singleWhere(
            (node) =>
                node.properties['title'] ==
                const NativeValue.string('regular 0'),
          );
          final builderCount = placements.length;
          final widgetCount = accessoryBuilds;
          allocate(1, clearance, width: 312);
          expect(engine.committedSnapshot[root]!.frame.width, 312);
          if (!legacy) {
            allocate(1, 142, width: 312);
            expect(bar().frame.height, 142);
          }
          expect(placements, hasLength(builderCount));
          expect(accessoryBuilds, widgetCount);
          allocate(1, clearance);
          bindings.dispatchNativeEvent(button.id.value, 'onPressed', null);
          adapter.drain();
          if (legacy) {
            expect(
              engine.committedSnapshot[button.id]!.properties['title'],
              const NativeValue.string('regular 1'),
            );
          } else {
            allocate(2, 0);
            expect(placements.last, IOSTabAccessoryPlacement.inline);
            expect(bar().frame.height, 139);
            expect(
              engine.committedSnapshot[button.id]!.properties['title'],
              const NativeValue.string('inline 1'),
            );
            allocate(1, 148);
            expect(bar().frame.height, 148);
            expect(
              scroll().properties['contentHeight'],
              const NativeValue.double(1407),
            );
          }
          show(label: 'Updated');
          expect(
            engine.committedSnapshot[button.id]!.properties['title'],
            const NativeValue.string('Updated 1'),
          );

          final barId = bar().id;
          final scrollId = scroll().id;
          if (underlap) {
            show(withOtherScroll: true);
            show();
          }
          show(withAccessory: false);
          if (underlap) {
            final other = engine.committedSnapshot.nodes.values.singleWhere(
              (node) =>
                  node.viewType.value == 'UIScrollView' && node.id != scrollId,
            );
            expect(
              other.properties['contentHeight'],
              const NativeValue.double(1309),
            );
          }
          expect(engine.committedSnapshot[root], isNull);
          expect(bar().eventTypes, isNot(contains('tabAccessoryViewport')));
          expect(
            scroll().properties['contentHeight'],
            NativeValue.double(legacy ? 1259 : 1342),
          );
          expect(scroll().frame, initialScroll);
          expect(bar().frame, initialBar);
          show();
          expect(bar().id, barId);
          expect(scroll().id, scrollId);
          final readded =
              (jsonDecode(
                            (bar().properties['navigationBar']
                                    as NativeStringValue)
                                .value,
                          )
                          as List)
                      .last
                  as Map;
          final replacement = readded['iosBottomAccessoryRoot'] as int;
          expect(replacement, isNot(rootId));
          allocate(1, clearance);
          expect(
            engine.committedSnapshot[NativeNodeId(replacement)]!.children,
            isEmpty,
          );
          allocate(1, clearance, owner: replacement);
          expect(
            engine.committedSnapshot[NativeNodeId(replacement)]!.children,
            isNotEmpty,
          );
        },
      );
    }

    for (final (platform, version, capability, wireVersion) in [
      (1, 26, 8, 8),
      (1, 26, 12, 8),
      (1, 26, 7, null),
      (1, 18, 11, null),
      (1, 18, 12, 12),
      (1, 15, 12, 12),
      (1, 14, 12, null),
      (2, 37, 1, null),
    ]) {
      test(
        'paired accessory projects for platform $platform OS $version host $capability',
        () {
          final adapter = _FakeAdapter();
          final bindings = _MockBindings()..buttonAbi = 3;
          final reports = <FrameworkErrorDetails>[];
          final placements = <IOSTabAccessoryPlacement>[];
          var accessoryBuilds = 0;
          setBootstrapTestOverrides(
            bindings: bindings,
            adapter: adapter,
            measurementService: _ButtonContextMeasurement()
              ..platform = platform
              ..osMajorVersion = version
              ..iosMappingVersion = 4
              ..navigationOptions = capability,
          );
          setFrameworkErrorObserver(reports.add);

          void show({required bool withAccessory, String? label}) {
            runApp(
              NavigationShell.builder(
                branches: branches,
                builder: (_, shell) {
                  return Scaffold(
                    body: shell,

                    bottomNavigationBar: NavigationBar(
                      selectedIndex: shell.currentIndex,
                      onDestinationSelected: shell.goBranch,
                      ios: IOSNavigationBarOptions(
                        bottomAccessory: withAccessory
                            ? (_, placement) {
                                placements.add(placement);
                                return _ShellCounter(
                                  label ?? placement.name,
                                  onBuild: () => accessoryBuilds++,
                                );
                              }
                            : null,
                      ),
                      destinations: _shellDestinations,
                    ),
                  );
                },
              ),
            );
            adapter.drain();
          }

          show(withAccessory: true);
          if (platform == 1 && version >= 26 && capability < 8) {
            expect(reports.single.exception, isA<UnsupportedError>());
            expect(bindings.mountCount, 0);
            return;
          }
          final session = activeSessionForTesting!;
          final engine = session.engine;
          final shell = engine.committedSnapshot.nodes.values.singleWhere(
            (node) => node.viewType.value == 'NavigationShell',
          );
          final wire = shell.properties['navigationShell'] as NativeStringValue;
          final fields =
              (jsonDecode(wire.value) as List<Object?>).last
                  as Map<String, Object?>;
          expect(placements, isEmpty);
          if (wireVersion == null) {
            expect(fields['iosBottomAccessoryRoot'], isNull);
            expect(shell.eventTypes, isNot(contains('tabAccessoryViewport')));
            session.close();
            return;
          }
          final legacy = wireVersion == 12;
          expect(fields['version'], wireVersion);
          final rootId = fields['iosBottomAccessoryRoot'] as int;
          final root = NativeNodeId(rootId);
          expect(engine.committedSnapshot[root]!.children, isEmpty);
          expect(shell.eventTypes, contains('tabAccessoryViewport'));
          void allocation(int placement, int owner, {double width = 348}) {
            final id = ByteData(8)..setUint64(0, owner, Endian.little);
            bindings.dispatchNativeEvent(
              shell.id.value,
              'tabAccessoryViewport',
              Uint8List.fromList([
                placement,
                ...id.buffer.asUint8List(),
                ...NativeEnvironmentCodec.encodeRoot(
                  _accessoryAllocation(width, height: legacy ? 52 : 48),
                ),
              ]),
            );
            adapter.drain();
          }

          NativeNode button(String label) {
            return engine.committedSnapshot.nodes.values.singleWhere(
              (node) => node.properties['title'] == NativeValue.string(label),
            );
          }

          allocation(1, rootId + 1);
          expect(placements, isEmpty);
          allocation(1, rootId);
          final regular = button('regular 0');
          final builderCount = placements.length;
          final widgetCount = accessoryBuilds;
          allocation(1, rootId, width: 312);
          expect(engine.committedSnapshot[root]!.frame.width, 312);
          expect(placements, hasLength(builderCount));
          expect(accessoryBuilds, widgetCount);
          bindings.dispatchNativeEvent(regular.id.value, 'onPressed', null);
          adapter.drain();
          expect(button('regular 1').id, regular.id);
          if (!legacy) {
            allocation(2, rootId);
            expect(button('inline 1').id, regular.id);
            allocation(1, rootId);
            expect(button('regular 1').id, regular.id);
          }
          show(withAccessory: true, label: 'Updated');
          expect(button('Updated 1').id, regular.id);
          show(withAccessory: false);
          expect(engine.committedSnapshot[root], isNull);
          expect(
            engine.committedSnapshot[shell.id]!.eventTypes,
            isNot(contains('tabAccessoryViewport')),
          );
          show(withAccessory: true);
          final updated = engine.committedSnapshot[shell.id]!;
          final updatedWire =
              updated.properties['navigationShell'] as NativeStringValue;
          final updatedFields =
              (jsonDecode(updatedWire.value) as List).last as Map;
          final replacement = updatedFields['iosBottomAccessoryRoot'] as int;
          expect(replacement, isNot(rootId));
          allocation(1, rootId);
          expect(
            engine.committedSnapshot[NativeNodeId(replacement)]!.children,
            isEmpty,
          );
          allocation(1, replacement);
          expect(
            engine.committedSnapshot[NativeNodeId(replacement)]!.children,
            isNotEmpty,
          );
          expect(reports, isEmpty);
          session.close();
        },
      );
    }

    for (final paired in [false, true]) {
      test(
        'retained accessory observes route media and theme, paired=$paired',
        () {
          final adapter = _FakeAdapter();
          final bindings = _MockBindings()..buttonAbi = 3;
          setBootstrapTestOverrides(
            bindings: bindings,
            adapter: adapter,
            measurementService: _ButtonContextMeasurement()
              ..platform = 1
              ..osMajorVersion = 26
              ..iosMappingVersion = 4
              ..navigationOptions = 10
              ..navigationBarHeight = (_) => 83,
          );
          final reads = <(double, Brightness)>[];
          final bar = NavigationBar(
            destinations: _shellDestinations,
            ios: IOSNavigationBarOptions(
              bottomAccessory: (context, placement) {
                reads.add((
                  MediaQuery.sizeOf(context).width,
                  Theme.of(context).brightness,
                ));
                return _ShellCounter(placement.name);
              },
            ),
          );
          final fixture = paired
              ? NavigationShell.builder(
                  branches: branches,
                  builder: (_, shell) {
                    return Scaffold(body: shell, bottomNavigationBar: bar);
                  },
                )
              : Scaffold(
                  body: const Text('Ordinary body'),

                  bottomNavigationBar: bar,
                );

          void present(double width, Brightness brightness) {
            runApp(
              Theme(
                data: ThemeData(brightness: brightness),

                child: MediaQuery(
                  data: MediaQueryData(size: Size(width, 800)),

                  child: fixture,
                ),
              ),
            );
            adapter.drain();
          }

          present(390, Brightness.light);
          final engine = activeSessionForTesting!.engine;
          final type = paired ? 'NavigationShell' : 'NavigationBar';
          final owner = engine.committedSnapshot.nodes.values.singleWhere(
            (node) => node.viewType.value == type,
          );
          final raw =
              owner.properties[paired ? 'navigationShell' : 'navigationBar']!
                  as NativeStringValue;
          final options = (jsonDecode(raw.value) as List).last as Map;
          final root = options['iosBottomAccessoryRoot'] as int;

          void allocate(double width) {
            final payload = ByteData(paired ? 8 : 16)
              ..setUint64(0, root, Endian.little);
            if (!paired) payload.setFloat64(8, 139, Endian.little);
            bindings.dispatchNativeEvent(
              owner.id.value,
              'tabAccessoryViewport',
              Uint8List.fromList([
                paired ? 1 : 0x81,
                ...payload.buffer.asUint8List(),
                ...NativeEnvironmentCodec.encodeRoot(
                  _accessoryAllocation(width),
                ),
              ]),
            );
            adapter.drain();
          }

          allocate(348);
          expect(reads.last, (390, Brightness.light));
          final firstBuilds = reads.length;
          allocate(320);
          expect(reads, hasLength(firstBuilds));
          expect(
            engine.committedSnapshot[NativeNodeId(root)]!.frame.width,
            320,
          );

          present(420, Brightness.light);
          expect(reads.last, (420, Brightness.light));
          present(420, Brightness.dark);
          expect(reads.last, (420, Brightness.dark));
          expect(
            engine.committedSnapshot[NativeNodeId(root)]!.frame.width,
            320,
          );
        },
      );
    }

    const mode = IOSNavigationBarOptions(mode: .tabSidebar);
    const minimize = IOSNavigationBarOptions(minimizeBehavior: .onScrollDown);
    const prominence = IOSNavigationBarOptions(prominentDestinationIndex: 1);
    const persistentSearch = IOSNavigationBarOptions(
      automaticallyActivatesSearch: false,
    );
    const both = IOSNavigationBarOptions(
      mode: .tabSidebar,
      minimizeBehavior: .onScrollDown,
    );

    for (final (platform, os, options, requiredCapability) in [
      (2, 37, both, null),
      (1, 17, both, null),
      (1, 18, minimize, null),
      (1, 25, minimize, null),
      (2, 37, prominence, null),
      for (final os in [17, 18, 25, 26]) (1, os, prominence, null),
      (2, 37, persistentSearch, null),
      (1, 25, persistentSearch, null),
      for (final mode in IOSTabPresentation.values)
        for (final os in [18, 25])
          for (final policy in [null, IOSTabBarMinimizeBehavior.onScrollDown])
            (
              1,
              os,
              IOSNavigationBarOptions(mode: mode, minimizeBehavior: policy),
              null,
            ),
      (1, 26, minimize, 3),
      (1, 26, mode, 4),
    ]) {
      test('standalone iOS policy on platform $platform OS $os '
          '(mode: ${options.mode?.name}, minimize: ${options.minimizeBehavior?.name}, '
          'prominence: ${options.prominentDestinationIndex}, '
          'automatic Search: ${options.automaticallyActivatesSearch})', () {
        final adapter = _FakeAdapter();
        final bindings = _MockBindings()..buttonAbi = 3;
        final reports = <FrameworkErrorDetails>[];
        final intents = <int>[];
        setBootstrapTestOverrides(
          bindings: bindings,
          adapter: adapter,
          measurementService: _ButtonContextMeasurement()
            ..platform = platform
            ..osMajorVersion = os
            ..iosMappingVersion = 4
            ..navigationOptions = platform == 1 ? 2 : 1
            ..navigationBarHeight = (_) => 64,
        );
        setFrameworkErrorObserver(reports.add);
        void show(IOSNavigationBarOptions? ios, int selected) {
          runApp(
            Scaffold(
              body: const Text('Ordinary standalone body'),

              bottomNavigationBar: NavigationBar(
                ios: ios,
                selectedIndex: selected,
                onDestinationSelected: intents.add,
                destinations: _shellDestinations,
              ),
            ),
          );
          adapter.drain();
        }

        show(options, 0);
        if (requiredCapability != null) {
          expect(
            reports.single.exception,
            isA<UnsupportedError>().having(
              (error) => error.message,
              'message',
              contains('host capability $requiredCapability'),
            ),
          );
          expect(bindings.mountCount, 0);
          return;
        }

        expect(reports, isEmpty);
        final nodes =
            activeSessionForTesting!.engine.committedSnapshot.nodes.values;
        expect(
          nodes.any(
            (node) => node.properties.values.contains(
              const NativeValue.string('Ordinary standalone body'),
            ),
          ),
          isTrue,
        );
        final bar = nodes.singleWhere(
          (node) => node.viewType.value == 'NavigationBar',
        );
        // The detached measurement returns content height. The mounted
        // legacy/Material bars reserve the route's 34-point bottom inset.
        expect(bar.frame.height, platform == 1 && os >= 26 ? 64 : 98);
        expect(bar.frame.bottom, 852);
        final wire = bar.properties['navigationBar']! as NativeStringValue;
        expect(wire.value, isNot(contains('iosMode')));
        expect(wire.value, isNot(contains('iosMinimizeBehavior')));
        expect(wire.value, isNot(contains('iosProminentDestinationIndex')));
        expect(wire.value, isNot(contains('iosAutomaticallyActivatesSearch')));
        bindings.dispatchNativeEvent(
          bar.id.value,
          'tabIntent',
          Uint8List.fromList([1]),
        );
        adapter.drain();
        expect(intents, [1]);
        final engine = activeSessionForTesting!.engine;
        show(null, 0);
        expect(
          engine.committedSnapshot[bar.id]?.properties['navigationBar'],
          wire,
        );
        show(null, 1);
        expect(
          (jsonDecode(
                    (engine
                                .committedSnapshot[bar.id]!
                                .properties['navigationBar']!
                            as NativeStringValue)
                        .value,
                  )
                  as List<Object?>)
              .first,
          1,
        );
        show(options, 0);
        final restored = engine.committedSnapshot[bar.id]!;
        expect(restored.properties['navigationBar'], wire);
        expect(intents, [1]);
      });
    }

    for (final (capability, mode, minimize) in [
      (5, null, null),
      (6, null, null),
      (
        6,
        IOSTabPresentation.tabSidebar,
        IOSTabBarMinimizeBehavior.onScrollDown,
      ),
    ]) {
      test(
        'standalone prominence uses v6 with host $capability and mode $mode',
        () {
          final adapter = _FakeAdapter();
          final bindings = _MockBindings()..buttonAbi = 3;
          final reports = <FrameworkErrorDetails>[];
          final intents = <int>[];
          setBootstrapTestOverrides(
            bindings: bindings,
            adapter: adapter,
            measurementService: _ButtonContextMeasurement()
              ..platform = 1
              ..osMajorVersion = 27
              ..iosMappingVersion = 4
              ..navigationOptions = capability
              ..navigationBarHeight = (_) => 64,
          );
          setFrameworkErrorObserver(reports.add);

          void show(int? prominent) {
            runApp(
              Scaffold(
                body: const Text('Standalone body'),

                bottomNavigationBar: NavigationBar(
                  ios: IOSNavigationBarOptions(
                    mode: mode,
                    minimizeBehavior: minimize,
                    prominentDestinationIndex: prominent,
                  ),
                  onDestinationSelected: intents.add,
                  destinations: _shellDestinations,
                ),
              ),
            );
            adapter.drain();
          }

          show(1);
          if (capability < 6) {
            expect(
              reports.single.exception,
              isA<UnsupportedError>().having(
                (error) => error.message,
                'message',
                contains('host capability 6'),
              ),
            );
            expect(bindings.mountCount, 0);
            return;
          }

          final engine = activeSessionForTesting!.engine;
          final bar = engine.committedSnapshot.nodes.values.singleWhere(
            (node) => node.viewType.value == 'NavigationBar',
          );
          final expected = <String, Object?>{
            if (mode != null) 'iosMode': mode.name,
            if (minimize != null) 'iosMinimizeBehavior': minimize.name,
          };
          List<dynamic> configuration() =>
              jsonDecode(
                    (engine
                                .committedSnapshot[bar.id]!
                                .properties['navigationBar']!
                            as NativeStringValue)
                        .value,
                  )
                  as List<dynamic>;

          expect(configuration().last, {
            ...expected,
            'version': 6,
            'iosProminentDestinationIndex': 1,
          });
          expect(bar.eventTypes, {
            'tabIntent',
            mode == null ? 'tabChrome' : 'tabObstruction',
          });
          bindings.dispatchNativeEvent(
            bar.id.value,
            'tabIntent',
            Uint8List.fromList([1]),
          );
          adapter.drain();
          show(0);
          expect(
            (configuration().last as Map)['iosProminentDestinationIndex'],
            0,
          );
          show(null);
          if (mode == null) {
            expect(configuration(), hasLength(4));
            expect(engine.committedSnapshot[bar.id]!.eventTypes, {'tabIntent'});
          } else {
            expect(configuration().last, {...expected, 'version': 4});
          }
          expect(intents, [1]);
          expect(reports, isEmpty);
        },
      );
    }

    for (final policy in IOSTabBarMinimizeBehavior.values) {
      test(
        'standalone minimization forwards ${policy.name} and the visible body scroll',
        () {
          final adapter = _FakeAdapter();
          final bindings = _MockBindings()..buttonAbi = 3;
          setBootstrapTestOverrides(
            bindings: bindings,
            adapter: adapter,
            measurementService: _ButtonContextMeasurement()
              ..platform = 1
              ..osMajorVersion = 26
              ..iosMappingVersion = 4
              ..navigationOptions = 3
              ..navigationBarHeight = (_) => 64,
          );

          void show(int index) {
            runApp(
              Scaffold(
                body: IndexedStack(
                  index: index,
                  children: const [
                    SingleChildScrollView(
                      child: SizedBox(
                        height: 1200,
                        child: Text('Retained scroll'),
                      ),
                    ),

                    Text('Non-scrolling branch'),
                  ],
                ),

                bottomNavigationBar: NavigationBar(
                  selectedIndex: index,
                  ios: IOSNavigationBarOptions(minimizeBehavior: policy),
                  destinations: _shellDestinations,
                ),
              ),
            );
            adapter.drain();
          }

          show(0);
          final engine = activeSessionForTesting!.engine;

          NativeNode bar() => engine.committedSnapshot.nodes.values.singleWhere(
            (node) => node.viewType.value == 'NavigationBar',
          );

          Map<String, Object?> options() {
            final value =
                bar().properties['navigationBar']! as NativeStringValue;
            return (jsonDecode(value.value) as List<dynamic>).last
                as Map<String, Object?>;
          }

          final barId = bar().id;
          final scroll = engine.committedSnapshot.nodes.values
              .singleWhere((node) => node.viewType.value == 'UIScrollView')
              .id;
          expect(options(), {
            'version': 3,
            'iosMinimizeBehavior': policy.name,
            'iosPrimaryScroll': scroll.value,
          });
          show(1);
          expect(bar().id, barId);
          expect(options().containsKey('iosPrimaryScroll'), isFalse);
          expect(engine.committedSnapshot[scroll], isNotNull);
          show(0);
          expect(options()['iosPrimaryScroll'], scroll.value);
        },
      );
    }

    test(
      'standalone sidebar consumes physical obstruction and compact reset',
      () {
        final adapter = _FakeAdapter();
        final bindings = _MockBindings()..buttonAbi = 3;
        final reports = <FrameworkErrorDetails>[];
        setBootstrapTestOverrides(
          bindings: bindings,
          adapter: adapter,
          measurementService: _ButtonContextMeasurement()
            ..platform = 1
            ..osMajorVersion = 26
            ..iosMappingVersion = 4
            ..navigationOptions = 4
            ..navigationBarHeight = (_) => 64,
        );
        setFrameworkErrorObserver(reports.add);
        runApp(
          Scaffold(
            body: const SizedBox.expand(child: Text('Sidebar body')),

            bottomNavigationBar: NavigationBar(
              ios: const .new(mode: .tabSidebar),
              destinations: _shellDestinations,
            ),
          ),
        );
        adapter.drain();
        final engine = activeSessionForTesting!.engine;
        final bar = engine.committedSnapshot.nodes.values.singleWhere(
          (node) => node.viewType.value == 'NavigationBar',
        );
        expect(bar.eventTypes, {'tabIntent', 'tabObstruction'});
        expect(
          (bar.properties['navigationBar']! as NativeStringValue).value,
          contains('"iosMode":"tabSidebar"'),
        );

        NativeNode body() => engine.committedSnapshot.nodes.values.singleWhere(
          (node) => node.properties.values.contains(
            const NativeValue.string('Sidebar body'),
          ),
        );

        void report(
          int presentation,
          double left,
          double top,
          double right,
          double bottom,
        ) {
          final payload = ByteData(36)
            ..setUint8(0, 1)
            ..setUint8(1, presentation)
            ..setFloat64(4, left, Endian.little)
            ..setFloat64(12, top, Endian.little)
            ..setFloat64(20, right, Endian.little)
            ..setFloat64(28, bottom, Endian.little);
          bindings.dispatchNativeEvent(
            bar.id.value,
            'tabObstruction',
            payload.buffer.asUint8List(),
          );
          adapter.drain();
        }

        final original = body().frame;
        report(1, 120, 90, 10, 25);
        expect(body().frame.left, original.left + 120);
        expect(body().frame.width, original.width - 130);
        report(0, 120, 0, 0, 0);
        expect(reports.single.exception, isA<FormatException>());
        expect(body().frame.left, original.left + 120);
        report(1, original.width, 90, 10, 25);
        expect(body().frame.left, original.left);
        expect(body().frame.width, original.width);
        report(1, 0, 90, 120, 25);
        expect(body().frame.left, original.left);
        expect(body().frame.width, original.width - 120);
        report(0, 0, 0, 0, 0);
        expect(body().frame, original);
      },
    );

    for (final (platform, os, capability) in [
      (1, 27, 16),
      (1, 27, 14),
      (1, 27, 9),
      (1, 27, 8),
      (1, 27, 0),
      (1, 26, 9),
      (2, 37, 1),
    ]) {
      test(
        'paired sidebar group on platform $platform OS $os host $capability',
        () async {
          final reports = <FrameworkErrorDetails>[];
          setFrameworkErrorObserver(reports.add);
          final branchIntents = <int>[];
          final sectionIntents = <String>[];
          var allowSection = true;
          var branchDisposition = 0;
          var failAlbums = false;
          late NavigationShell shell;
          NavigatorState? library;
          void Function()? deferredSelection;
          final fixture = _MountedIngressFixture(
            null,
            body: NavigationShell.builder(
              branches: [
                NavigationBranch(
                  routes: [
                    NativeRoute(
                      path: '/home',
                      builder: (_, _) => const _ShellCounter('Home'),
                    ),
                  ],
                ),

                NavigationBranch(
                  routes: [
                    NativeRoute(
                      path: '/library',
                      builder: (context, _) {
                        library = Navigator.of(context);
                        return const _ShellCounter('Library');
                      },
                      routes: [
                        NativeRoute(
                          path: 'artists',
                          builder: (_, _) => const _ShellCounter('Artists'),
                          routes: [
                            NativeRoute(
                              path: ':slug',
                              builder: (_, _) =>
                                  const _ShellCounter('Artist detail'),
                            ),
                          ],
                        ),

                        NativeRoute(
                          path: 'albums',
                          guard: (_) => failAlbums ? '/missing' : null,
                          builder: (_, _) => const _ShellCounter('Albums'),
                        ),
                      ],
                    ),
                  ],
                ),
              ],

              builder: (_, current) {
                shell = current;
                return Scaffold(
                  body: current,

                  bottomNavigationBar: NavigationBar(
                    selectedIndex: current.currentIndex,
                    destinations: _shellDestinations,
                    onDestinationSelected: (index) {
                      branchIntents.add(index);
                      if (branchDisposition == 1) current.goBranch(index);
                      if (branchDisposition == 2) {
                        deferredSelection = () => current.goBranch(index);
                      }
                    },
                    ios: IOSNavigationBarOptions(
                      mode: .tabSidebar,
                      customization: IOSNavigationBarCustomization(
                        id: 'test.paired.groups',
                        destinations: const [
                          IOSTabCustomization(id: 'home', placement: .fixed),

                          IOSTabCustomization(id: 'library'),
                        ],
                      ),
                      sidebarGroup: IOSNavigationSidebarGroup(
                        destinationIndex: 1,
                        sections: const [
                          IOSNavigationSidebarSection(
                            location: '/library',
                            label: 'Overview',
                            symbol: SFSymbols.book,
                          ),
                          IOSNavigationSidebarSection(
                            location: '/library/artists',
                            label: 'Artists',
                            symbol: SFSymbols.person,
                          ),
                          IOSNavigationSidebarSection(
                            location: '/library/albums',
                            label: 'Albums',
                            symbol: SFSymbols.recordCircle,
                            allowsHiding: true,
                            hiddenByDefault: true,
                          ),
                        ],
                        shouldSelectSection: (section) {
                          sectionIntents.add(section.location);
                          return allowSection;
                        },
                      ),
                    ),
                  ),
                );
              },
            ),
            hostBindings: _MockBindings()..buttonAbi = 3,
            measurementService: _ButtonContextMeasurement()
              ..platform = platform
              ..osMajorVersion = os
              ..iosMappingVersion = 4
              ..navigationOptions = capability,
          );
          await fixture.pump();
          final engine = activeSessionForTesting!.engine;
          final host = engine.committedSnapshot.nodes.values.singleWhere(
            (node) => node.viewType.value == 'NavigationShell',
          );
          Map<String, dynamic>? options() {
            final value = engine
                .committedSnapshot[host.id]!
                .properties['navigationShell']!;
            final encoded =
                jsonDecode((value as NativeStringValue).value) as List<dynamic>;
            final options = encoded.last;
            return options is Map<String, dynamic> ? options : null;
          }

          Map<String, dynamic>? group() =>
              options()?['iosSidebarGroup'] as Map<String, dynamic>?;

          final scoped = platform == 1 && os == 27 && capability >= 9;
          expect(host.eventTypes.contains('tabSectionIntent'), scoped);
          if (!scoped) {
            expect(group(), isNull);
            shell.goBranch(1);
            await fixture.pump();
            fixture.bindings.dispatchNativeEvent(
              host.id.value,
              'tabViewport',
              Uint8List.fromList([
                1,
                ...NativeEnvironmentCodec.encodeRoot(
                  fixture.bindings.testEnvironment!,
                ),
              ]),
            );
            await fixture.settleNext(
              publishIOSCandidate: platform == 1,
              metricsGeneration: 2,
            );
            expect(library!.committedLocation?.path, '/library');
            return;
          }
          final customization =
              options()?['iosCustomization'] as Map<String, dynamic>?;
          expect(
            customization?['sectionVisibility'],
            capability == 16
                ? [
                    [false, false],
                    [false, false],
                    [true, true],
                  ]
                : isNull,
          );
          expect(options()?['version'], capability);
          expect(group()?['destinationIndex'], 1);
          expect(group()?['sections'], [
            ['/library', 'Overview', 'book'],
            ['/library/artists', 'Artists', 'person'],
            ['/library/albums', 'Albums', 'record.circle'],
          ]);

          Future<void> tap(List<int> bytes) async {
            fixture.bindings.dispatchNativeEvent(
              host.id.value,
              'tabSectionIntent',
              Uint8List.fromList(bytes),
            );
            await fixture.pump();
          }

          await tap([0, 1]);
          expect(sectionIntents, isEmpty);
          await tap([1, 40]);
          expect(reports.removeLast().exception, isA<RangeError>());
          await tap([1]);
          expect(reports.removeLast().exception, isA<ArgumentError>());
          allowSection = false;
          await tap([1, 1]);
          expect(branchIntents, isEmpty);
          allowSection = true;
          await tap([1, 1]);
          expect(branchIntents, [1]);
          expect(shell.currentIndex, 0);
          branchDisposition = 2;
          await tap([1, 2]);
          expect(branchIntents, [1, 1]);
          expect(shell.currentIndex, 0);
          expect(group()?['selectedSection'], isNull);

          branchDisposition = 1;
          await tap([1, 1]);
          expect(branchIntents, [1, 1, 1]);
          expect(shell.currentIndex, 1);
          final environment = NativeEnvironmentCodec.encodeRoot(
            fixture.bindings.testEnvironment!,
          );
          fixture.bindings.dispatchNativeEvent(
            host.id.value,
            'tabViewport',
            Uint8List.fromList([1, ...environment]),
          );
          final initial = await fixture.settleNext(
            publishIOSCandidate: platform == 1,
            metricsGeneration: 2,
          );
          final artist = await fixture.settleNext(
            publishIOSCandidate: platform == 1,
            metricsGeneration: 2,
          );
          expect(artist.identity.navigatorId, initial.identity.navigatorId);
          expect(library!.committedLocation?.path, '/library/artists');
          expect(group()?['selectedSection'], 1);
          deferredSelection!();
          expect(library!.committedLocation?.path, '/library/artists');

          final detail = library!.goPath('/library/artists/sunset');
          await fixture.settleNext(
            publishIOSCandidate: platform == 1,
            metricsGeneration: 2,
          );
          await detail;
          expect(group()?['selectedSection'], 1);
          expect(sectionIntents, [
            '/library/artists',
            '/library/artists',
            '/library/albums',
            '/library/artists',
          ]);
          library!.pop();
          await fixture.settleNext(
            publishIOSCandidate: platform == 1,
            metricsGeneration: 2,
          );
          expect(group()?['selectedSection'], 1);
          library!.pop();
          await fixture.settleNext(
            publishIOSCandidate: platform == 1,
            metricsGeneration: 2,
          );
          expect(group()?['selectedSection'], 0);

          failAlbums = true;
          await tap([1, 2]);
          expect(reports.single.exception, isA<RouterPolicyException>());
          expect(library!.committedLocation?.path, '/library');
          expect(group()?['selectedSection'], 0);
          expect(branchIntents, [1, 1, 1]);
        },
      );
    }

    test('route declarations infer .new and scope paths and results', () async {
      late NavigationShell shell;
      late BuildContext chats;
      late BuildContext settings;
      late BuildContext localDetail;
      late BuildContext rootDetail;
      final fixture = _MountedIngressFixture(
        Router(
          defaultLocation: '/home',
          routes: [
            .new(
              path: '/home',
              builder: (_, _) {
                return NavigationShell.builder(
                  branches: [
                    NavigationBranch(
                      routes: [
                        .new(
                          path: '/chats',
                          builder: (context, _) {
                            chats = context;
                            return const _ShellCounter('Chats');
                          },
                        ),
                        NativeRoute<String>(
                          path: '/detail',
                          builder: (context, _) {
                            localDetail = context;
                            return const _ShellCounter('Local detail');
                          },
                        ),
                      ],
                    ),
                    NavigationBranch(
                      routes: [
                        .new(
                          path: '/settings',
                          builder: (context, _) {
                            settings = context;
                            return const _ShellCounter('Settings');
                          },
                        ),
                      ],
                    ),
                  ],
                  builder: (_, current) {
                    shell = current;
                    return Scaffold(
                      body: current,

                      bottomNavigationBar: NavigationBar(
                        selectedIndex: current.currentIndex,
                        destinations: _shellDestinations,
                        onDestinationSelected: current.goBranch,
                      ),
                    );
                  },
                );
              },
            ),
            .new(
              path: '/detail',
              builder: (context, _) {
                rootDetail = context;
                return const _ShellCounter('Root detail');
              },
            ),
          ],
        ),
        hostBindings: _MockBindings()..buttonAbi = 3,
        measurementService: _ButtonContextMeasurement()..platform = 2,
      );
      final root = await fixture.settleNext();
      final host = activeSessionForTesting!
          .engine
          .committedSnapshot
          .nodes
          .values
          .singleWhere((node) => node.viewType.value == 'NavigationShell');
      final environment = NativeEnvironmentCodec.encodeRoot(
        fixture.bindings.testEnvironment!,
      );

      Future<void> select(int index) async {
        shell.goBranch(index);
        await fixture.pump();
        fixture.bindings.dispatchNativeEvent(
          host.id.value,
          'tabViewport',
          Uint8List.fromList([index, ...environment]),
        );
        await fixture.pump();
      }

      await select(0);
      final branch = await fixture.settleNext();
      final chatsNavigator = Navigator.of(chats);
      final rootNavigator = Navigator.of(chats, rootNavigator: true);
      expect(branch.identity.navigatorId, isNot(root.identity.navigatorId));
      expect(chatsNavigator.committedLocation, Uri.parse('/chats'));
      expect(rootNavigator.committedLocation, Uri.parse('/home'));

      final result = chatsNavigator.pushPath<String>('/detail');
      final localPush = await fixture.settleNext();
      expect(localPush.identity.navigatorId, branch.identity.navigatorId);
      expect(Navigator.of(localDetail), same(chatsNavigator));

      await select(1);
      await fixture.settleNext();
      expect(Navigator.of(settings).committedLocation, Uri.parse('/settings'));
      expect(Navigator.of(settings, rootNavigator: true), same(rootNavigator));
      await select(0);
      expect(Navigator.of(localDetail), same(chatsNavigator));
      expect(chatsNavigator.committedLocation, Uri.parse('/detail'));
      Navigator.pop(localDetail, 'kept across tabs');
      await fixture.settleNext();
      expect(await result, 'kept across tabs');

      final rootResult = rootNavigator.pushPath<void>('/detail');
      final rootPush = await fixture.settleNext();
      expect(rootPush.identity.navigatorId, root.identity.navigatorId);
      expect(Navigator.of(rootDetail), same(rootNavigator));
      expect(chatsNavigator.committedLocation, Uri.parse('/chats'));
      Navigator.pop(rootDetail);
      await fixture.settleNext();
      await rootResult;
      expect(rootNavigator.committedLocation, Uri.parse('/home'));
      expect(Navigator.of(chats), same(chatsNavigator));
    });

    test('validates route declarations before mounting a shell', () {
      final chats = NavigationBranch(
        routes: [
          .new(path: '/chats', builder: (_, _) => const _ShellCounter('Chats')),
        ],
      );

      Widget buildWith(NavigationBranch branch) => NavigationShell.builder(
        branches: [chats, branch],
        builder: (_, _) => throw StateError('Builder must not run'),
      );

      expect(() => buildWith(chats), throwsArgumentError);
      expect(
        () => buildWith(const NavigationBranch(routes: [])),
        throwsArgumentError,
      );
      expect(
        () => buildWith(
          NavigationBranch(
            routes: [
              .new(path: '/users/:id', builder: (_, _) => const SizedBox()),
            ],
          ),
        ),
        throwsArgumentError,
      );
      expect(
        () => buildWith(
          NavigationBranch(
            routes: [
              .new(
                path: '/sheet',
                presentation: const .sheet(),
                builder: (_, _) => const SizedBox(),
              ),
            ],
          ),
        ),
        throwsArgumentError,
      );
      expect(
        () => buildWith(
          NavigationBranch(key: const ValueKey('other'), routes: chats.routes),
        ),
        returnsNormally,
      );
    });

    test(
      'controls selection and retains visited branch state and identity',
      () async {
        final intents = <int>[];
        var acceptsIntent = false;
        late NavigationShell shell;
        final fixture = _MountedIngressFixture(
          Router(
            defaultLocation: '/home',
            routes: [
              NativeRoute<void>(
                path: '/home',
                builder: (_, _) => NavigationShell.builder(
                  branches: branches,
                  builder: (_, current) {
                    shell = current;
                    return Scaffold(
                      body: current,

                      bottomNavigationBar: NavigationBar(
                        selectedIndex: current.currentIndex,
                        destinations: _shellDestinations,
                        onDestinationSelected: (index) {
                          intents.add(index);
                          if (acceptsIntent) current.goBranch(index);
                        },
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
          hostBindings: _MockBindings()..buttonAbi = 3,
          measurementService: _ButtonContextMeasurement()..platform = 2,
        );
        await fixture.settleNext();
        final engine = activeSessionForTesting!.engine;
        final host = engine.committedSnapshot.nodes.values.singleWhere(
          (node) => node.viewType.value == 'NavigationShell',
        );
        final environment = NativeEnvironmentCodec.encodeRoot(
          fixture.bindings.testEnvironment!,
        );

        List<dynamic> configuration() {
          final value =
              engine.committedSnapshot[host.id]!.properties['navigationShell'];
          return jsonDecode((value as NativeStringValue).value)
              as List<dynamic>;
        }

        Iterable<NativeNode> buttons(String title) =>
            engine.committedSnapshot.nodes.values.where(
              (node) => node.properties['title'] == NativeValue.string(title),
            );

        Future<void> viewport(int index) async {
          fixture.bindings.dispatchNativeEvent(
            host.id.value,
            'tabViewport',
            Uint8List.fromList([index, ...environment]),
          );
          await fixture.pump();
        }

        Future<void> tap(int index) async {
          fixture.bindings.dispatchNativeEvent(
            host.id.value,
            'tabIntent',
            Uint8List.fromList([index]),
          );
          await fixture.pump();
        }

        expect(host.eventTypes, containsAll(['tabIntent', 'tabViewport']));
        final destinations = configuration()[1] as List<dynamic>;
        expect(configuration()[0], 0);
        expect(destinations.map((item) => (item as List<dynamic>)[1]), [
          'Chats',
          'Settings',
        ]);
        final panes = destinations
            .map((item) => NativeNodeId((item as List<dynamic>)[0] as int))
            .toSet();
        expect(panes, hasLength(2));
        expect(
          engine.committedSnapshot.presentationRootIds,
          containsAll(panes),
        );
        expect(buttons('Chats 0'), isEmpty);
        await viewport(0);
        final chats = buttons('Chats 0').single.id;
        fixture.bindings.dispatchNativeEvent(chats.value, 'onPressed', null);
        await fixture.pump();
        expect(buttons('Chats 1').single.id, chats);

        await tap(1);
        expect(intents, [1]);
        expect(shell.currentIndex, 0);
        expect(configuration(), [0, destinations]);
        await viewport(1);
        expect(buttons('Settings 0'), isEmpty);

        acceptsIntent = true;
        await tap(1);
        expect(intents, [1, 1]);
        expect(shell.currentIndex, 1);
        expect(configuration(), [1, destinations]);

        await tap(0);
        await viewport(1);
        expect(configuration(), [0, destinations]);
        expect(buttons('Settings 0'), isEmpty);
        expect(buttons('Chats 1').single.id, chats);

        await tap(1);
        await viewport(1);
        final settings = buttons('Settings 0').single.id;
        fixture.bindings.dispatchNativeEvent(settings.value, 'onPressed', null);
        await fixture.pump();

        await tap(1);
        expect(intents, [1, 1, 0, 1, 1]);
        expect(configuration(), [1, destinations]);
        expect(buttons('Settings 1').single.id, settings);

        shell.goBranch(0);
        await fixture.pump();
        await viewport(0);
        expect(intents, [1, 1, 0, 1, 1]);
        expect(configuration(), [0, destinations]);
        expect(buttons('Chats 1').single.id, chats);
      },
    );

    test('requires a direct NavigationBar in the Scaffold bottom slot', () {
      final bindings = _MockBindings();
      final adapter = _FakeAdapter();
      final reports = <FrameworkErrorDetails>[];
      setBootstrapTestOverrides(bindings: bindings, adapter: adapter);
      setFrameworkErrorObserver(reports.add);

      runApp(
        NavigationShell.builder(
          branches: branches,
          builder: (_, shell) => Scaffold(
            body: shell,

            bottomNavigationBar: SizedBox(
              child: NavigationBar(destinations: _shellDestinations),
            ),
          ),
        ),
      );
      adapter.drain();
      expect(reports.single.operation, 'build');
      expect(
        reports.single.exception,
        isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('requires a NavigationBar'),
        ),
      );
      expect(bindings.mountCount, 0);
    });

    test('rejects duplicate branch keys before invoking the shell builder', () {
      expect(
        () => NavigationShell.builder(
          branches: [branches.first, branches.first],
          builder: (_, _) => throw StateError('Builder must not run'),
        ),
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            contains('distinct branch keys'),
          ),
        ),
      );
    });
  });

  group('Natively canonical bootstrap (runApp)', () {
    test(
      'staged page reserves a composed AppBar title before native allocation',
      () async {
        final bindings = _MockBindings()..buttonAbi = 3;
        final adapter = _FakeAdapter();
        final reports = <FrameworkErrorDetails>[];
        final scroll = ScrollController(initialScrollOffset: 40);
        addTearDown(scroll.dispose);
        setBootstrapTestOverrides(
          bindings: bindings,
          adapter: adapter,
          measurementService: _ButtonContextMeasurement()..subtreeVersion = 1,
        );
        setFrameworkErrorObserver(reports.add);
        runApp(const _PublicationGroup(child: _PublicationLeaf()));
        adapter.drain();

        runApp(
          _PublicationGroup(
            child: Navigator(
              onGenerateInitialRoutes: (_, _) => [
                NativePageRoute<void>(
                  builder: (_) => Scaffold(
                    appBar: const AppBar(
                      title: Row(
                        mainAxisSize: MainAxisSize.min,

                        children: [Text('Hosted title')],
                      ),
                    ),

                    body: SingleChildScrollView(
                      controller: scroll,

                      child: const SizedBox(
                        height: 1200,
                        child: Text('Page body'),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        adapter.drain();

        Iterable<NativeMutation> stagedMutations() => bindings.batches
            .expand((batch) => batch.mutations)
            .whereType<PublicationStageMutation>()
            .expand((stage) => stage.mutations);
        await Future<void>.delayed(Duration.zero);
        adapter.drain();
        final prepare = stagedMutations()
            .whereType<NavigationMutation>()
            .single
            .command;
        bindings.dispatchNativeEvent(
          prepare.identity.navigatorId,
          'navigation',
          NativeNavigationCodec.encodeEvent(
            NativeNavigationEvent.metrics(
              prepare.identity,
              prepare.edits.single.incoming!.presentationId,
              2,
              bindings.testEnvironment!,
            ),
          ),
        );
        adapter.drain();

        expect(reports, isEmpty);
        expect(stagedMutations().whereType<ScrollToMutation>(), isEmpty);
        Iterable<ScrollToMutation> ordinaryScrolls() => bindings.batches
            .expand((batch) => batch.mutations)
            .whereType<ScrollToMutation>();
        expect(ordinaryScrolls(), isEmpty);
        final reservation = stagedMutations()
            .whereType<RegisterEventMutation>()
            .singleWhere((event) => event.eventType == 'hostedBounds');
        expect(
          stagedMutations().whereType<InsertChildMutation>().where(
            (mutation) => mutation.parentId == reservation.id,
          ),
          isEmpty,
        );
        expect(
          stagedMutations().whereType<SetPropertyMutation>().map(
            (mutation) => mutation.value,
          ),
          contains(const NativeValue.string('Page body')),
        );
        final stage = bindings.batches
            .expand((batch) => batch.mutations)
            .whereType<PublicationStageMutation>()
            .last;
        bindings.dispatchNativeEvent(
          stage.identity.boundaryNodeId.value,
          'publication',
          _publicationEvent(stage.identity, stage.stageRevision, 1, 2),
        );
        adapter.drain();
        final publish = bindings.batches
            .expand((batch) => batch.mutations)
            .whereType<PublicationPublishMutation>()
            .single;
        bindings.dispatchNativeEvent(
          publish.identity.boundaryNodeId.value,
          'publication',
          _publicationEvent(publish.identity, publish.stageRevision, 2, 4),
        );
        adapter.drain();
        final engine = activeSessionForTesting!.engine;
        expect(engine.committedSnapshot[reservation.id]!.children, isEmpty);
        final jump = ordinaryScrolls().single;
        expect(jump.offset, 40);
        expect(
          engine.committedSnapshot[jump.id]!.viewType.value,
          'UIScrollView',
        );

        final bounds = ByteData(48)
          ..setUint32(0, 1, Endian.little)
          ..setUint32(4, 1, Endian.little)
          ..setUint64(8, 1, Endian.little)
          ..setFloat64(16, 200, Endian.little)
          ..setFloat64(24, 48, Endian.little)
          ..setFloat64(32, 100, Endian.little)
          ..setFloat64(40, 24, Endian.little);
        bindings.dispatchNativeEvent(
          reservation.id.value,
          'hostedBounds',
          bounds.buffer.asUint8List(),
        );
        adapter.drain();
        final snapshot = engine.committedSnapshot;
        final title = snapshot[snapshot[reservation.id]!.children.single]!;
        expect(
          title.properties['text'],
          const NativeValue.string('Hosted title'),
        );
        expect(reports, isEmpty);
      },
    );

    test(
      'measured real bootstrap stages first root before materialisation',
      () {
        final bindings = _MockBindings();
        final adapter = _FakeAdapter();
        final observed = <MediaQueryData>[];
        setBootstrapTestOverrides(bindings: bindings, adapter: adapter);
        bindings.onApply = () {
          expect(observed.last.size, const Size(393, 852));
          expect(observed.last.padding.top, 115); // 59 safe + 56 content.
          expect(bindings.mountCount, 0);
        };

        runApp(
          _MeasuredBootstrapWidget(
            body: _BootstrapMediaConsumer((_, media) => observed.add(media)),
          ),
        );
        adapter.drain();
        final session = activeSessionForTesting!;
        expect(
          session.rootElement.layoutNode.constraints,
          BoxConstraints.tight(const Size(393, 852)),
        );
        expect(bindings.applyCount, 1);
        expect(bindings.mountCount, 1);
        expect(session.layoutOwner.hasPendingLayout, isFalse);
        expect(session.engine.dirtyQueue.hasLiveScheduledWork, isFalse);
      },
    );

    test(
      'measured viewport coalesces current media and retries without publication',
      () {
        final bindings = _MockBindings();
        final adapter = _FakeAdapter();
        final observed = <MediaQueryData>[];
        final states = <State>[];
        var fail = false;
        final retainedBody = _BootstrapMediaConsumer((state, media) {
          states.add(state);
          observed.add(media);
        });
        setBootstrapTestOverrides(bindings: bindings, adapter: adapter);
        runApp(_MeasuredBootstrapWidget(body: retainedBody, fail: () => fail));
        adapter.drain();
        final session = activeSessionForTesting!;
        final root = session.rootElement;
        final ids = session.engine.committedSnapshot.nodes.keys.toSet();
        final initial = session.currentMediaQueryData;
        session.updateEnvironment(
          initial.copyWith(
            size: const Size(500, 900),
            padding: const EdgeInsets.only(top: 24),
          ),
          TextDirection.ltr,
        );
        session.updateEnvironment(
          initial.copyWith(
            size: const Size(600, 700),
            padding: const EdgeInsets.only(top: 30),
          ),
          TextDirection.ltr,
        );
        expect(
          root.layoutNode.constraints,
          BoxConstraints.tight(const Size(393, 852)),
        );
        expect(bindings.applyCount, 1);
        bindings.onApply = () {
          expect(observed.last.size, const Size(600, 700));
          expect(observed.last.padding.top, 86);
          expect(session.layoutOwner.hasPendingLayout, isFalse);
          expect(session.engine.dirtyQueue.hasLiveScheduledWork, isFalse);
        };
        adapter.drain();
        expect(
          root.layoutNode.constraints,
          BoxConstraints.tight(const Size(600, 700)),
        );
        expect(bindings.applyCount, 2);
        expect(session.engine.committedSnapshot.nodes.keys.toSet(), ids);

        // Same viewport: media alone changes measured T, retained body observes it.
        bindings.onApply = () => expect(observed.last.padding.top, 96);
        session.updateEnvironment(
          session.currentMediaQueryData.copyWith(
            padding: const EdgeInsets.only(top: 40),
          ),
          TextDirection.ltr,
        );
        adapter.drain();
        expect(observed.last.padding.top, 96);

        final commits = bindings.applyCount;
        final snapshot = session.engine.committedSnapshot;
        fail = true;
        session.updateEnvironment(
          session.currentMediaQueryData.copyWith(
            size: const Size(640, 720),
            padding: const EdgeInsets.only(top: 20),
          ),
          TextDirection.ltr,
        );
        expect(() => session.engine.flush(), throwsStateError);
        expect(bindings.applyCount, commits);
        expect(session.engine.committedSnapshot, same(snapshot));
        expect(session.layoutOwner.hasPendingLayout, isTrue);
        fail = false;
        bindings.onApply = () {
          expect(observed.last.size, const Size(640, 720));
          expect(observed.last.padding.top, 76);
        };
        session.engine.flush();
        expect(bindings.applyCount, commits);
        // Correcting a captured flag alone is not a framework invalidation.
        root.markNeedsBuild();
        session.engine.flush();
        expect(bindings.applyCount, commits + 1);
        expect(root.layoutNode.size, const Size(640, 720));
        expect(session.layoutOwner.hasPendingLayout, isFalse);
        expect(states.every((state) => identical(state, states.first)), isTrue);
        adapter.drain();
        expect(bindings.applyCount, commits + 1);
      },
    );

    test(
      'measured bootstrap reassembly retains identity and restart resets',
      () {
        final bindings = _MockBindings();
        final adapter = _FakeAdapter();
        final states = <State>[];
        final app = _MeasuredBootstrapWidget(
          body: _BootstrapMediaConsumer((state, _) => states.add(state)),
        );
        setBootstrapTestOverrides(bindings: bindings, adapter: adapter);
        runApp(app);
        adapter.drain();
        final session = activeSessionForTesting!;
        final ids = session.engine.committedSnapshot.nodes.keys.toSet();
        adapter.reassembleHook!();
        adapter.drain();
        expect(activeSessionForTesting, same(session));
        expect(states.last, same(states.first));
        expect(session.engine.committedSnapshot.nodes.keys.toSet(), ids);
        adapter.restartHook!();
        expect(session.rootElement.mounted, isFalse);
        expect(bindings.dispatcherRegistered, isFalse);
        runApp(app);
        adapter.drain();
        expect(activeSessionForTesting, isNot(same(session)));
        expect(states.last, isNot(same(states.first)));
        expect(bindings.resetCount, 3);
      },
    );

    test(
      'public extended Scaffold uses bootstrap reload and restart lifecycle',
      () {
        final bindings = _MockBindings();
        final adapter = _FakeAdapter();
        final states = <State>[];
        final observed = <MediaQueryData>[];
        final app = Scaffold(
          extendBodyBehindAppBar: true,
          appBar: const SizedBox(height: 56),
          body: _BootstrapMediaConsumer((state, media) {
            states.add(state);
            observed.add(media);
          }),
        );
        setBootstrapTestOverrides(bindings: bindings, adapter: adapter);
        bindings.onApply = () => expect(observed.last.padding.top, 115);
        runApp(app);
        adapter.drain();
        final session = activeSessionForTesting!;
        final ids = session.engine.committedSnapshot.nodes.keys.toSet();
        adapter.reassembleHook!();
        adapter.drain();
        expect(states.last, same(states.first));
        expect(session.engine.committedSnapshot.nodes.keys.toSet(), ids);

        bindings.onApply = () {
          expect(observed.last.size, const Size(500, 700));
          expect(observed.last.padding.top, 86);
        };
        session.updateEnvironment(
          session.currentMediaQueryData.copyWith(
            size: const Size(500, 700),
            padding: const EdgeInsets.only(top: 30),
          ),
          TextDirection.ltr,
        );
        adapter.drain();
        expect(states.last, same(states.first));
        expect(session.engine.committedSnapshot.nodes.keys.toSet(), ids);

        adapter.restartHook!();
        bindings.onApply = () => expect(observed.last.padding.top, 115);
        runApp(app);
        adapter.drain();
        expect(activeSessionForTesting, isNot(same(session)));
        expect(states.last, isNot(same(states.first)));
        expect(bindings.resetCount, 3);
      },
    );

    test('native malformed cold read reports once without Home', () async {
      final bindings = _MockBindings();
      final adapter = _FakeAdapter();
      final ingress = _FakeIngressBridge();
      final errors = <Object>[];

      setBootstrapTestOverrides(
        bindings: bindings,
        adapter: adapter,
        ingressBridge: (
          readInitial: () =>
              throw const FormatException('Invalid native ingress envelope.'),
          readNext: ingress.bindings.readNext,
          bind: ingress.bindings.bind,
          acknowledge: ingress.bindings.acknowledge,
          close: ingress.bindings.close,
        ),
        linkConfiguration: AppLinkConfiguration.parse(
          '{"version":1,"https":[{"origin":"https://example.test","pathPrefix":"/app"}]}',
        ),
      );

      setFrameworkErrorObserver((details) => errors.add(details.exception));
      runApp(
        NativeApp.router(
          router: Router(
            defaultLocation: '/',
            routes: [
              NativeRoute<void>(path: '/', builder: (_, _) => const SizedBox()),
            ],
          ),
        ),
      );
      adapter.drain();
      await Future<void>.delayed(Duration.zero);
      adapter.drain();

      expect(errors, hasLength(1));
      expect(errors.single, isA<FormatException>());
      expect(
        bindings.batches
            .expand((batch) => batch.mutations)
            .whereType<NavigationMutation>()
            .where(
              (mutation) =>
                  mutation.command.action == NativeNavigationAction.prepare,
            ),
        isEmpty,
      );
    });

    test('malformed cold URI reports once without preparing Home', () async {
      final bindings = _MockBindings();
      final adapter = _FakeAdapter();
      final ingress = _FakeIngressBridge();
      final errors = <Object>[];
      final delivery = NativeIngressDelivery(
        hostIncarnation: 1,
        sequence: 1,
        sessionEpoch: bindings.epoch + 1,
        originalUri: 'https://example.test/app/%ZZ',
      );
      ingress.initial = delivery;

      setBootstrapTestOverrides(
        bindings: bindings,
        adapter: adapter,
        ingressBridge: ingress.bindings,
        linkConfiguration: AppLinkConfiguration.parse(
          '{"version":1,"https":[{"origin":"https://example.test","pathPrefix":"/app"}]}',
        ),
      );

      setFrameworkErrorObserver((details) => errors.add(details.exception));
      runApp(
        NativeApp.router(
          router: Router(
            defaultLocation: '/',
            routes: [
              NativeRoute<void>(path: '/', builder: (_, _) => const SizedBox()),
            ],
          ),
        ),
      );
      adapter.drain();
      await Future<void>.delayed(Duration.zero);
      adapter.drain();

      expect(errors, hasLength(1));
      expect(errors.single, isA<FormatException>());
      expect(ingress.acknowledged, [same(delivery)]);
      expect(
        bindings.batches
            .expand((batch) => batch.mutations)
            .whereType<NavigationMutation>()
            .where(
              (mutation) =>
                  mutation.command.action == NativeNavigationAction.prepare,
            ),
        isEmpty,
      );
    });

    for (final (name, path, asynchronous) in [
      ('synchronous policy failure', '/protected', false),
      ('asynchronous policy failure', '/protected', true),
    ]) {
      test('$name cold URI reports once without preparing Home', () async {
        final bindings = _MockBindings();
        final adapter = _FakeAdapter();
        final ingress = _FakeIngressBridge();
        final errors = <Object>[];
        final delivery = NativeIngressDelivery(
          hostIncarnation: 1,
          sequence: 1,
          sessionEpoch: bindings.epoch + 1,
          originalUri: 'https://example.test/app$path',
        );
        ingress.initial = delivery;

        setBootstrapTestOverrides(
          bindings: bindings,
          adapter: adapter,
          ingressBridge: ingress.bindings,
          linkConfiguration: AppLinkConfiguration.parse(
            '{"version":1,"https":[{"origin":"https://example.test","pathPrefix":"/app"}]}',
          ),
        );

        setFrameworkErrorObserver((details) => errors.add(details.exception));
        runApp(
          NativeApp.router(
            router: Router(
              defaultLocation: '/',
              routes: [
                NativeRoute<void>(
                  path: '/',
                  builder: (_, _) => const SizedBox(),
                ),
                NativeRoute<void>(
                  path: '/protected',
                  guard: asynchronous
                      ? (_) async => throw StateError('policy failed')
                      : (_) => throw StateError('policy failed'),
                  builder: (_, _) => const SizedBox(),
                ),
              ],
            ),
          ),
        );
        adapter.drain();
        await Future<void>.delayed(Duration.zero);
        adapter.drain();

        expect(errors, hasLength(1));
        expect(ingress.acknowledged, [same(delivery)]);
        expect(
          bindings.batches
              .expand((batch) => batch.mutations)
              .whereType<NavigationMutation>()
              .where(
                (mutation) =>
                    mutation.command.action == NativeNavigationAction.prepare,
              ),
          isEmpty,
        );
      });
    }

    test('warm URI on imperative root reports once and preserves Home', () async {
      final bindings = _MockBindings();
      final adapter = _FakeAdapter();
      final ingress = _FakeIngressBridge();
      final errors = <Object>[];

      setBootstrapTestOverrides(
        bindings: bindings,
        adapter: adapter,
        ingressBridge: ingress.bindings,
        linkConfiguration: AppLinkConfiguration.parse(
          '{"version":1,"https":[{"origin":"https://example.test","pathPrefix":"/app"}]}',
        ),
      );

      setFrameworkErrorObserver((details) => errors.add(details.exception));
      runApp(const NativeApp(home: SizedBox()));
      adapter.drain();
      await Future<void>.delayed(Duration.zero);
      adapter.drain();

      final before = bindings.batches
          .expand((batch) => batch.mutations)
          .whereType<NavigationMutation>()
          .where(
            (mutation) =>
                mutation.command.action == NativeNavigationAction.prepare,
          )
          .length;
      expect(before, 1);
      expect(ingress.listener, isNotNull);

      final delivery = NativeIngressDelivery(
        hostIncarnation: 1,
        sequence: 1,
        sessionEpoch: bindings.epoch,
        originalUri: 'https://example.test/app/store/42',
      );
      ingress.deliver(delivery);
      await Future<void>.delayed(Duration.zero);
      adapter.drain();

      final after = bindings.batches
          .expand((batch) => batch.mutations)
          .whereType<NavigationMutation>()
          .where(
            (mutation) =>
                mutation.command.action == NativeNavigationAction.prepare,
          )
          .length;
      expect(after, before);
      expect(ingress.acknowledged, [same(delivery)]);

      expect(errors, hasLength(1));
      expect(errors.single, isA<StateError>());
    });

    test('warm native URI reaches a public driver as canonical go', () async {
      final driver = _RecordingRouterDriver(
        Router(
          defaultLocation: '/',
          routes: [
            NativeRoute<void>(path: '/', builder: (_, _) => const Text('Home')),
            NativeRoute<void>(
              path: '/store/:storeId',
              builder: (_, _) => const Text('Store'),
              routes: [
                NativeRoute<void>(
                  path: 'product/:productId',
                  builder: (_, _) => const Text('Product'),
                ),
              ],
            ),
          ],
        ),
      );
      final fixture = _MountedIngressFixture(driver);
      await fixture.settleNext();

      final delivery = NativeIngressDelivery(
        hostIncarnation: 1,
        sequence: 1,
        sessionEpoch: fixture.bindings.epoch,
        originalUri: 'https://example.test/app/store/42/product/100?ref=link',
      );
      fixture.ingress.deliver(delivery);
      await fixture.pump();

      expect(driver.intents.last.kind, RouterIntentKind.go);
      expect(
        driver.intents.last.location.toString(),
        '/store/42/product/100?ref=link',
      );
      final prepare = await fixture.settleNext();
      expect(
        prepare.edits.where((edit) => edit.incoming != null),
        hasLength(2),
      );
      expect(fixture.presentations, hasLength(2));
      expect(fixture.ingress.acknowledged, [same(delivery)]);
    });

    test(
      'identical warm URL openings acknowledge twice without replay',
      () async {
        final driver = _RecordingRouterDriver(
          Router(
            defaultLocation: '/',
            routes: [
              NativeRoute<void>(
                path: '/',
                builder: (_, _) => const Text('Home'),
              ),
            ],
          ),
        );
        final fixture = _MountedIngressFixture(driver);
        await fixture.settleNext();
        final preparationsBefore = fixture.preparations.length;
        final first = NativeIngressDelivery(
          hostIncarnation: 1,
          sequence: 1,
          sessionEpoch: fixture.bindings.epoch,
          originalUri: 'https://example.test/app/',
        );
        final second = NativeIngressDelivery(
          hostIncarnation: 1,
          sequence: 2,
          sessionEpoch: fixture.bindings.epoch,
          originalUri: first.originalUri,
        );

        fixture.ingress.deliver(first);
        // A second notification must not consume the same pending envelope twice.
        fixture.ingress.listener!();
        await fixture.pump();
        fixture.ingress.deliver(second);
        fixture.ingress.listener!();
        await fixture.pump();

        expect(first.originalUri, second.originalUri);
        expect(first.sequence, isNot(second.sequence));
        expect(driver.intents.map((intent) => intent.kind), [
          RouterIntentKind.go,
          RouterIntentKind.go,
          RouterIntentKind.go,
        ]);
        expect(fixture.ingress.acknowledged, [same(first), same(second)]);
        expect(fixture.preparations, hasLength(preparationsBefore));
        expect(fixture.ingress.pending, isEmpty);
      },
    );

    test('replayed warm envelope ID resolves only once', () async {
      final driver = _RecordingRouterDriver(
        Router(
          defaultLocation: '/',
          routes: [
            NativeRoute<void>(path: '/', builder: (_, _) => const Text('Home')),
            NativeRoute<void>(
              path: '/store/:storeId',
              builder: (_, _) => const Text('Store'),
            ),
          ],
        ),
      );
      final fixture = _MountedIngressFixture(driver);
      await fixture.settleNext();
      final delivery = NativeIngressDelivery(
        hostIncarnation: 1,
        sequence: 1,
        sessionEpoch: fixture.bindings.epoch,
        originalUri: 'https://example.test/app/store/42',
      );

      fixture.ingress.deliver(delivery);
      await fixture.pump();
      await fixture.settleNext();
      final resolutionsAfterFirst = driver.intents.length;
      final preparationsAfterFirst = fixture.preparations.length;
      final presentation = fixture.presentations.last;

      fixture.ingress.deliver(delivery);
      await fixture.pump();

      expect(driver.intents, hasLength(resolutionsAfterFirst));
      expect(fixture.preparations, hasLength(preparationsAfterFirst));
      expect(fixture.presentations.last, same(presentation));
      expect(fixture.ingress.acknowledged, [same(delivery), same(delivery)]);
    });

    test(
      'cold and warm links apply the router guard before mounting',
      () async {
        final decision = Completer<String?>();
        final candidates = <Uri>[];
        final built = <Uri>[];
        final router = Router(
          defaultLocation: '/',
          guard: (state) {
            candidates.add(state.location);
            return state.pathParameters['id'] == '42' ? decision.future : null;
          },
          routes: [
            NativeRoute<void>(path: '/', builder: (_, _) => const Text('Home')),
            NativeRoute<void>(
              path: '/store/:id',
              builder: (_, state) {
                built.add(state.location);
                return const Text('Store');
              },
            ),
            NativeRoute<void>(
              path: '/sign-in',
              builder: (_, state) {
                built.add(state.location);
                return const Text('Sign in');
              },
            ),
          ],
        );
        final fixture = _MountedIngressFixture(
          router,
          initialUri: 'https://example.test/app/store/42?tag=one&tag=two',
        );
        final cold = Uri.parse('/store/42?tag=one&tag=two');
        final signIn = Uri.parse('/sign-in');
        await fixture.pump();
        expect(candidates, [cold]);
        expect(fixture.preparations, isEmpty);
        expect(built, isEmpty);

        decision.complete('/sign-in');
        await fixture.settleNext();
        expect(candidates, [cold, signIn]);
        expect(built, contains(signIn));
        expect(built, isNot(contains(cold)));
        expect(fixture.ingress.acknowledged, hasLength(1));

        final delivery = NativeIngressDelivery(
          hostIncarnation: 1,
          sequence: 2,
          sessionEpoch: fixture.bindings.epoch,
          originalUri: 'https://example.test/app/store/43?from=link',
        );
        final warm = Uri.parse('/store/43?from=link');
        fixture.ingress.deliver(delivery);
        await fixture.settleNext();
        expect(candidates, [cold, signIn, warm]);
        expect(built, contains(warm));
        expect(fixture.ingress.acknowledged, hasLength(2));
        expect(fixture.ingress.acknowledged.last, same(delivery));
      },
    );

    test('newer warm URI supersedes an asynchronous guarded URI', () async {
      final slowGuard = Completer<String?>();
      final driver = _RecordingRouterDriver(
        Router(
          defaultLocation: '/',
          routes: [
            NativeRoute<void>(path: '/', builder: (_, _) => const Text('Home')),
            NativeRoute<void>(
              path: '/slow',
              guard: (_) => slowGuard.future,
              builder: (_, _) => const Text('Slow'),
            ),
            NativeRoute<void>(
              path: '/fast',
              builder: (_, _) => const Text('Fast'),
            ),
          ],
        ),
      );
      final fixture = _MountedIngressFixture(driver);
      await fixture.settleNext();
      final first = NativeIngressDelivery(
        hostIncarnation: 1,
        sequence: 1,
        sessionEpoch: fixture.bindings.epoch,
        originalUri: 'https://example.test/app/slow',
      );
      final second = NativeIngressDelivery(
        hostIncarnation: 1,
        sequence: 2,
        sessionEpoch: fixture.bindings.epoch,
        originalUri: 'https://example.test/app/fast',
      );

      fixture.ingress.deliver(first);
      await fixture.pump();
      expect(fixture.preparations, hasLength(1));

      fixture.ingress.deliver(second);
      await fixture.pump();
      expect(driver.intents.last.location.path, '/fast');
      expect(fixture.ingress.acknowledged, [same(first), same(second)]);

      await fixture.settleNext();
      final preparationsBeforeStaleCompletion = fixture.preparations.length;
      slowGuard.complete(null);
      await fixture.pump();

      expect(
        fixture.preparations,
        hasLength(preparationsBeforeStaleCompletion),
      );
      expect(driver.committed.last.committedLocation?.path, '/fast');
    });

    test(
      'invalid warm URI reports once and retains the committed page',
      () async {
        final driver = _RecordingRouterDriver(
          Router(
            defaultLocation: '/',
            routes: [
              NativeRoute<void>(
                path: '/',
                builder: (_, _) => const Text('Home'),
              ),
            ],
          ),
        );
        final errors = <Object>[];
        setFrameworkErrorObserver((details) => errors.add(details.exception));
        final fixture = _MountedIngressFixture(driver);
        await fixture.settleNext();
        final original = fixture.presentations.single;
        final delivery = NativeIngressDelivery(
          hostIncarnation: 1,
          sequence: 1,
          sessionEpoch: fixture.bindings.epoch,
          originalUri: 'https://example.test/app/%ZZ',
        );

        fixture.ingress.deliver(delivery);
        await fixture.pump();

        expect(errors, hasLength(1));
        expect(errors.single, isA<FormatException>());
        expect(fixture.ingress.acknowledged, [same(delivery)]);
        expect(fixture.preparations, hasLength(1));
        expect(fixture.presentations.single, same(original));
        expect(driver.committed.last.committedLocation?.path, '/');
      },
    );

    test('warm links retain a compatible parent State and presenter', () async {
      final states = <State<_IngressRetainedPage>>[];
      final driver = _RecordingRouterDriver(
        Router(
          defaultLocation: '/store/42/product/100',
          routes: [
            NativeRoute<void>(
              path: '/store/:storeId',
              builder: (_, _) => _IngressRetainedPage('store', states.add),
              routes: [
                NativeRoute<void>(
                  path: 'product/:productId',
                  builder: (_, state) =>
                      Text(state.pathParameters['productId']!),
                ),
              ],
            ),
          ],
        ),
      );
      final fixture = _MountedIngressFixture(driver);
      await fixture.settleNext();
      final originalParent = fixture.presentations.first;
      final originalSuffix = fixture.presentations.last;
      expect(states, hasLength(1));

      final delivery = NativeIngressDelivery(
        hostIncarnation: 1,
        sequence: 1,
        sessionEpoch: fixture.bindings.epoch,
        originalUri: 'https://example.test/app/store/42/product/101',
      );
      fixture.ingress.deliver(delivery);
      await fixture.pump();
      final prepare = await fixture.settleNext();

      expect(prepare.edits, isNotEmpty);
      expect(prepare.edits.every((edit) => edit.index == 1), isTrue);
      expect(fixture.presentations.first, same(originalParent));
      expect(
        fixture.presentations.last.presentationId,
        isNot(originalSuffix.presentationId),
      );
      expect(states, hasLength(1));
      expect(
        driver.committed.last.committedLocation?.path,
        '/store/42/product/101',
      );
      expect(fixture.ingress.acknowledged, [same(delivery)]);
    });

    test(
      'hot reload retains cold ingress state and accepts a new warm URI',
      () async {
        final driver = _RecordingRouterDriver(
          Router(
            defaultLocation: '/',
            routes: [
              NativeRoute<void>(
                path: '/',
                builder: (_, _) => const Text('Home'),
              ),
              NativeRoute<void>(
                path: '/store/:storeId',
                builder: (_, state) => Text(state.pathParameters['storeId']!),
              ),
            ],
          ),
        );
        final fixture = _MountedIngressFixture(
          driver,
          initialUri: 'https://example.test/app/store/42',
        );
        await fixture.settleNext();
        final cold = fixture.ingress.acknowledged.single;
        final originalRoot = activeSessionForTesting!.rootElement;
        final originalPresenter = fixture.presentations.single;

        fixture.adapter.reassembleHook!();
        await fixture.pump();

        expect(activeSessionForTesting!.rootElement, same(originalRoot));
        expect(fixture.preparations, hasLength(1));
        expect(fixture.presentations.single, same(originalPresenter));
        expect(fixture.ingress.acknowledged, [same(cold)]);

        final resolutionsBeforeReplay = driver.intents.length;
        fixture.ingress.deliver(cold);
        await fixture.pump();
        expect(driver.intents, hasLength(resolutionsBeforeReplay));
        expect(fixture.presentations.single, same(originalPresenter));

        final warm = NativeIngressDelivery(
          hostIncarnation: 1,
          sequence: 2,
          sessionEpoch: fixture.bindings.epoch,
          originalUri: 'https://example.test/app/store/99',
        );
        fixture.ingress.deliver(warm);
        await fixture.pump();
        await fixture.settleNext();

        expect(driver.committed.last.committedLocation?.path, '/store/99');
        expect(fixture.ingress.acknowledged, [
          same(cold),
          same(cold),
          same(warm),
        ]);
      },
    );

    test(
      'hot restart rejects old ingress callback and accepts new delivery',
      () async {
        final router = Router(
          defaultLocation: '/',
          routes: [
            NativeRoute<void>(path: '/', builder: (_, _) => const Text('Home')),
            NativeRoute<void>(
              path: '/store/:storeId',
              builder: (_, state) => Text(state.pathParameters['storeId']!),
            ),
          ],
        );
        final old = _MountedIngressFixture(
          router,
          initialUri: 'https://example.test/app/store/42',
        );
        await old.settleNext();
        final oldCallback = old.ingress.listener!;
        final oldEpoch = old.bindings.epoch;

        old.adapter.restartHook!();
        expect(old.ingress.closed, isTrue);
        expect(activeSessionForTesting, isNull);
        oldCallback();
        await old.pump();
        expect(old.bindings.epoch, greaterThan(oldEpoch));
        expect(old.ingress.acknowledged, hasLength(1));

        final fresh = _MountedIngressFixture(
          router,
          hostBindings: old.bindings,
        );
        await fresh.settleNext();
        expect(fresh.presentations, hasLength(1));
        expect(fresh.ingress.acknowledged, isEmpty);

        final warm = NativeIngressDelivery(
          hostIncarnation: 2,
          sequence: 1,
          sessionEpoch: fresh.bindings.epoch,
          originalUri: 'https://example.test/app/store/99',
        );
        fresh.ingress.deliver(warm);
        await fresh.pump();
        await fresh.settleNext();

        expect(fresh.ingress.acknowledged, [same(warm)]);
        expect(fresh.presentations, hasLength(1));
        expect(fresh.preparations.last.identity.epoch, greaterThan(oldEpoch));
      },
    );

    test('retired ingress root ignores late guarded URI result', () async {
      final pending = Completer<String?>();
      final oldDriver = _RecordingRouterDriver(
        Router(
          defaultLocation: '/',
          routes: [
            NativeRoute<void>(path: '/', builder: (_, _) => const Text('Home')),
            NativeRoute<void>(
              path: '/slow',
              guard: (_) => pending.future,
              builder: (_, _) => const Text('Slow'),
            ),
          ],
        ),
      );
      final old = _MountedIngressFixture(oldDriver);
      await old.settleNext();

      final delivery = NativeIngressDelivery(
        hostIncarnation: 1,
        sequence: 1,
        sessionEpoch: old.bindings.epoch,
        originalUri: 'https://example.test/app/slow',
      );
      old.ingress.deliver(delivery);
      await old.pump();
      expect(old.ingress.acknowledged, [same(delivery)]);
      expect(oldDriver.intents.last.location.path, '/slow');
      expect(old.preparations, hasLength(1));

      final oldEpoch = old.bindings.epoch;
      final oldPrepareCount = old.commands
          .where(
            (command) =>
                command.action == NativeNavigationAction.prepare &&
                command.identity.epoch == oldEpoch,
          )
          .length;
      old.adapter.restartHook!();
      expect(old.ingress.closed, isTrue);

      final freshDriver = _RecordingRouterDriver(
        Router(
          defaultLocation: '/',
          routes: [
            NativeRoute<void>(path: '/', builder: (_, _) => const Text('Home')),
          ],
        ),
      );
      final fresh = _MountedIngressFixture(
        freshDriver,
        hostBindings: old.bindings,
      );
      await fresh.settleNext();
      final freshPrepareCount = fresh.preparations.length;

      pending.complete(null);
      await old.pump();
      await fresh.pump();

      expect(
        old.commands.where(
          (command) =>
              command.action == NativeNavigationAction.prepare &&
              command.identity.epoch == oldEpoch,
        ),
        hasLength(oldPrepareCount),
      );
      expect(fresh.preparations, hasLength(freshPrepareCount));
      expect(oldDriver.committed.last.committedLocation?.path, '/');
      expect(freshDriver.committed.last.committedLocation?.path, '/');
      expect(
        freshDriver.intents.map((intent) => intent.location.path),
        isNot(contains('/slow')),
      );
    });

    test('warm URI waits for an accepted page transition', () async {
      final driver = _RecordingRouterDriver(
        Router(
          defaultLocation: '/',
          routes: [
            NativeRoute<void>(path: '/', builder: (_, _) => const Text('Home')),
            NativeRoute<void>(
              path: '/first',
              builder: (_, _) => const Text('First'),
            ),
            NativeRoute<void>(
              path: '/second',
              builder: (_, _) => const Text('Second'),
            ),
          ],
        ),
      );
      final fixture = _MountedIngressFixture(driver);
      await fixture.settleNext();

      final first = NativeIngressDelivery(
        hostIncarnation: 1,
        sequence: 1,
        sessionEpoch: fixture.bindings.epoch,
        originalUri: 'https://example.test/app/first',
      );
      final second = NativeIngressDelivery(
        hostIncarnation: 1,
        sequence: 2,
        sessionEpoch: fixture.bindings.epoch,
        originalUri: 'https://example.test/app/second',
      );

      fixture.ingress.deliver(first);
      await fixture.pump();
      final activePrepare = fixture.preparations.last;
      expect(fixture.preparations, hasLength(2));

      fixture.ingress.deliver(second);
      await fixture.pump();
      expect(fixture.preparations, hasLength(2));
      expect(fixture.ingress.acknowledged, [same(first), same(second)]);

      await fixture.settleNext();
      expect(driver.committed.last.committedLocation?.path, '/first');
      expect(driver.resolvedSnapshots.last.committedLocation?.path, '/first');
      final queuedPrepare = fixture.preparations.last;
      expect(
        queuedPrepare.identity.transactionId,
        isNot(activePrepare.identity.transactionId),
      );
      await fixture.settleNext();
      expect(driver.committed.last.committedLocation?.path, '/second');
    });

    for (final outcome in [
      NavigationOutcome.cancelled,
      NavigationOutcome.rolledBack,
    ]) {
      test('queued warm URI revalidates after ${outcome.name}', () async {
        final errors = <Object>[];
        setFrameworkErrorObserver((details) => errors.add(details.exception));
        {
          final driver = _RecordingRouterDriver(
            Router(
              defaultLocation: '/',
              routes: [
                NativeRoute<void>(
                  path: '/',
                  builder: (_, _) => const SizedBox(),
                ),
                NativeRoute<void>(
                  path: '/first',
                  builder: (_, _) => const SizedBox(),
                ),
                NativeRoute<void>(
                  path: '/second',
                  builder: (_, _) => const SizedBox(),
                ),
              ],
            ),
          );
          final fixture = _MountedIngressFixture(driver);
          await fixture.settleNext();
          final original = fixture.presentations.single;

          fixture.ingress.deliver(
            NativeIngressDelivery(
              hostIncarnation: 1,
              sequence: 1,
              sessionEpoch: fixture.bindings.epoch,
              originalUri: 'https://example.test/app/first',
            ),
          );
          await fixture.pump();
          final interrupted = fixture.preparations.last;

          fixture.ingress.deliver(
            NativeIngressDelivery(
              hostIncarnation: 1,
              sequence: 2,
              sessionEpoch: fixture.bindings.epoch,
              originalUri: 'https://example.test/app/second',
            ),
          );
          await fixture.pump();
          expect(fixture.preparations, hasLength(2));

          await fixture.settleNext(outcome: outcome);
          expect(driver.committed.last.committedLocation?.path, '/');
          expect(fixture.presentations.single, same(original));
          expect(driver.resolvedSnapshots.last.committedLocation?.path, '/');
          final resumed = fixture.preparations.last;
          expect(
            resumed.identity.transactionId,
            isNot(interrupted.identity.transactionId),
          );
          expect(
            resumed.identity.baseRevision,
            interrupted.identity.baseRevision,
          );
          await fixture.settleNext();
          expect(driver.committed.last.committedLocation?.path, '/second');
        }
        expect(errors, hasLength(1));
        expect(errors.single, isA<NavigationFailure>());
      });
    }

    test('newer warm URI supersedes a queued warm URI', () async {
      final driver = _RecordingRouterDriver(
        Router(
          defaultLocation: '/',
          routes: [
            NativeRoute<void>(path: '/', builder: (_, _) => const Text('Home')),
            NativeRoute<void>(
              path: '/first',
              builder: (_, _) => const Text('First'),
            ),
            NativeRoute<void>(
              path: '/second',
              builder: (_, _) => const Text('Second'),
            ),
            NativeRoute<void>(
              path: '/third',
              builder: (_, _) => const Text('Third'),
            ),
          ],
        ),
      );
      final fixture = _MountedIngressFixture(driver);
      await fixture.settleNext();

      for (final (sequence, path) in [
        (1, '/first'),
        (2, '/second'),
        (3, '/third'),
      ]) {
        fixture.ingress.deliver(
          NativeIngressDelivery(
            hostIncarnation: 1,
            sequence: sequence,
            sessionEpoch: fixture.bindings.epoch,
            originalUri: 'https://example.test/app$path',
          ),
        );
        await fixture.pump();
      }

      expect(fixture.preparations, hasLength(2));
      await fixture.settleNext();
      expect(fixture.preparations, hasLength(3));
      await fixture.settleNext();
      expect(driver.committed.last.committedLocation?.path, '/third');
      expect(
        driver.intents.map((intent) => intent.location.path),
        isNot(contains('/second')),
      );
    });

    test(
      'warm URI abandons redirected typed caller only after settlement',
      () async {
        late NavigatorState navigator;
        final driver = _RecordingRouterDriver(
          Router(
            defaultLocation: '/',
            routes: [
              NativeRoute<void>(
                path: '/',
                builder: (context, _) {
                  navigator = Navigator.of(context);
                  return const Text('Home');
                },
              ),
              NativeRoute<String>(
                path: '/account',
                guard: (_) => '/login',
                builder: (_, _) => const Text('Account'),
              ),
              NativeRoute<void>(
                path: '/login',
                builder: (_, _) => const Text('Login'),
              ),
              NativeRoute<void>(
                path: '/other',
                builder: (_, _) => const Text('Other'),
              ),
            ],
          ),
        );
        final fixture = _MountedIngressFixture(driver);
        await fixture.settleNext();

        final caller = navigator.pushPath<String>('/account');
        var callerCompleted = false;
        unawaited(caller.then((_) => callerCompleted = true));
        await fixture.settleNext();
        expect(driver.committed.last.committedLocation?.path, '/login');
        expect(callerCompleted, isFalse);

        final delivery = NativeIngressDelivery(
          hostIncarnation: 1,
          sequence: 1,
          sessionEpoch: fixture.bindings.epoch,
          originalUri: 'https://example.test/app/other',
        );
        fixture.ingress.deliver(delivery);
        await fixture.pump();
        expect(driver.intents.last.kind, RouterIntentKind.go);
        expect(driver.intents.last.location.path, '/other');
        expect(driver.committed.last.committedLocation?.path, '/login');
        expect(callerCompleted, isFalse);
        expect(fixture.ingress.acknowledged, [same(delivery)]);

        final prepare = await fixture.settleNext();
        expect(driver.committed.last.committedLocation?.path, '/other');
        expect(await caller, isNull);
        expect(callerCompleted, isTrue);
        expect(
          fixture.commands.where(
            (command) =>
                command.identity == prepare.identity &&
                command.action == NativeNavigationAction.acknowledgeSettlement,
          ),
          hasLength(1),
        );
      },
    );

    test(
      'query-only warm URI retains route State and native presenter',
      () async {
        final states = <State<_IngressRetainedPage>>[];
        final driver = _RecordingRouterDriver(
          Router(
            defaultLocation: '/store/42?tag=first',
            routes: [
              NativeRoute<void>(
                path: '/store/:storeId',
                builder: (_, state) => _IngressRetainedPage(
                  state.queryParameters['tag']?.single,
                  states.add,
                ),
              ),
            ],
          ),
        );
        final fixture = _MountedIngressFixture(driver);
        await fixture.settleNext();
        final original = fixture.presentations.single;
        expect(states, hasLength(1));

        final delivery = NativeIngressDelivery(
          hostIncarnation: 1,
          sequence: 1,
          sessionEpoch: fixture.bindings.epoch,
          originalUri: 'https://example.test/app/store/42?tag=second',
        );
        fixture.ingress.deliver(delivery);
        await fixture.pump();
        expect(fixture.preparations, hasLength(2));
        expect(fixture.preparations.last.edits, isEmpty);
        expect(
          driver.committed.last.committedLocation.toString(),
          '/store/42?tag=first',
        );
        final prepare = await fixture.settleNext();

        expect(driver.intents.last.location.toString(), '/store/42?tag=second');
        expect(
          driver.committed.last.committedLocation.toString(),
          '/store/42?tag=second',
        );
        expect(
          fixture.commands.where(
            (command) =>
                command.identity == prepare.identity &&
                command.action == NativeNavigationAction.acknowledgeSettlement,
          ),
          hasLength(1),
        );
        expect(states, hasLength(1));
        expect(states.single.widget.query, 'second');
        expect(fixture.presentations.single, original);
        expect(fixture.ingress.acknowledged, [same(delivery)]);
      },
    );

    for (final (status, platform) in [(-20, 1), (-20, 2), (-25, 1)]) {
      test(
        'native rejection $status on platform $platform scopes AppBar advice',
        () {
          final error = NativelyHostException(status);
          final bindings = _MockBindings()
            ..buttonAbi = 3
            ..onApply = () => throw error;
          final adapter = _FakeAdapter();
          final reports = <FrameworkErrorDetails>[];
          setFrameworkErrorObserver(reports.add);
          setBootstrapTestOverrides(
            bindings: bindings,
            adapter: adapter,
            measurementService: _ButtonContextMeasurement()
              ..platform = platform,
          );

          runApp(
            const Scaffold(
              appBar: AppBar(title: Text('Counter')),

              body: SizedBox(),
            ),
          );
          adapter.drain();

          final report = reports.single;
          expect(report.exception, same(error));
          expect(report.operation, 'native commit');
          if (status == -20 && platform == 1) {
            expect(report.context, contains('AppBar has no Navigator'));
            expect(report.context, contains('NativeApp(home: App())'));
            expect(report.context, contains('Widget ancestry: AppBar'));
            expect(report.context, contains('Scaffold'));
          } else if (status == -25) {
            expect(report.context, contains('hot restart'));
            expect(report.context, isNot(contains('NativeApp')));
          } else {
            expect(report.context, contains('navigation update'));
            expect(report.context, isNot(contains('NativeApp')));
          }
        },
      );
    }

    test('NativeApp home mounts one initial native page', () async {
      final bindings = _MockBindings();
      final adapter = _FakeAdapter();
      setBootstrapTestOverrides(bindings: bindings, adapter: adapter);

      runApp(const NativeApp(home: Text('Home')));
      adapter.drain();
      await Future<void>.delayed(Duration.zero);
      adapter.drain();

      final preparations = bindings.batches
          .expand((batch) => batch.mutations)
          .whereType<NavigationMutation>()
          .map((mutation) => mutation.command)
          .where((command) => command.action == NativeNavigationAction.prepare)
          .toList();
      expect(bindings.mountCount, 1);
      expect(preparations, hasLength(1));
      expect(
        preparations.single.edits.single.incoming!.kind,
        NavigationPresentation.page,
      );
    });

    test('NativeApp.router starts at the driver default location', () async {
      final bindings = _MockBindings();
      final adapter = _FakeAdapter();
      setBootstrapTestOverrides(bindings: bindings, adapter: adapter);
      final router = Router(
        defaultLocation: '/store/42',
        routes: [
          NativeRoute<void>(
            path: '/store/:storeId',
            builder: (_, state) => Text(state.pathParameters['storeId']!),
          ),
        ],
      );

      runApp(NativeApp.router(router: router));
      adapter.drain();
      await Future<void>.delayed(Duration.zero);
      adapter.drain();

      final preparations = bindings.batches
          .expand((batch) => batch.mutations)
          .whereType<NavigationMutation>()
          .map((mutation) => mutation.command)
          .where((command) => command.action == NativeNavigationAction.prepare)
          .toList();
      expect(bindings.mountCount, 1);
      expect(preparations, hasLength(1));
      expect(
        preparations.single.edits.single.incoming!.kind,
        NavigationPresentation.page,
      );
    });

    test(
      'cold ingress waits for async guard before native preparation',
      () async {
        final bindings = _MockBindings();
        final adapter = _FakeAdapter();
        setBootstrapTestOverrides(bindings: bindings, adapter: adapter);

        final decision = Completer<String?>();
        final visited = <Uri>[];
        Future<void>? startup;
        final router = Router(
          defaultLocation: '/',
          routes: [
            NativeRoute<void>(path: '/', builder: (_, _) => const Text('Home')),
            NativeRoute<void>(
              path: '/store/:storeId',
              guard: (state) {
                visited.add(state.location);
                return decision.future;
              },
              builder: (_, state) => Text(state.pathParameters['storeId']!),
            ),
          ],
        );

        List<NativeNavigationCommand> preparations() => bindings.batches
            .expand((batch) => batch.mutations)
            .whereType<NavigationMutation>()
            .map((mutation) => mutation.command)
            .where(
              (command) => command.action == NativeNavigationAction.prepare,
            )
            .toList();

        runApp(
          NavigationIngressScope(
            initialLocation: Uri.parse('/store/42?tag=one'),
            onRootReady: (_, operation) => startup = operation,
            child: NativeApp.router(router: router),
          ),
        );
        await Future<void>.delayed(Duration.zero);
        adapter.drain();

        expect(visited, [Uri.parse('/store/42?tag=one')]);
        expect(preparations(), isEmpty);
        expect(startup, isNotNull);

        decision.complete(null);
        await Future<void>.delayed(Duration.zero);
        adapter.drain();

        expect(preparations(), hasLength(1));
      },
    );

    test('cold ingress rejects an imperative-only root before preparation', () {
      final bindings = _MockBindings();
      final adapter = _FakeAdapter();
      setBootstrapTestOverrides(bindings: bindings, adapter: adapter);

      final failures = <FrameworkErrorDetails>[];
      setFrameworkErrorObserver(failures.add);
      runApp(
        NavigationIngressScope(
          initialLocation: Uri.parse('/store/42'),
          onRootReady: (_, _) {},
          child: const NativeApp(home: Text('Home')),
        ),
      );
      expect(failures, isEmpty);
      adapter.drain();
      expect(
        failures.single.exception,
        isA<StateError>().having(
          (error) => error.message,
          'message',
          'An external location requires a RouterDriver.',
        ),
      );

      final preparations = bindings.batches
          .expand((batch) => batch.mutations)
          .whereType<NavigationMutation>()
          .where(
            (mutation) =>
                mutation.command.action == NativeNavigationAction.prepare,
          );
      expect(preparations, isEmpty);
    });

    test('unmatched cold ingress prepares only the fallback page', () async {
      final built = <Uri>[];
      var homeBuilds = 0;
      const location = '/miss/caf%C3%A9?z=a%20b&t=2&z=c%2Bd#chap%2Fitre';
      final fixture = _MountedIngressFixture(
        Router(
          defaultLocation: '/',
          errorBuilder: (_, state) {
            built.add(state.location);
            return const Text('Custom fallback');
          },
          routes: [
            NativeRoute<void>(
              path: '/',
              builder: (_, _) {
                homeBuilds++;
                return const Text('Home');
              },
            ),
          ],
        ),
        initialUri: 'https://example.test/app$location',
      );

      final cold = await fixture.settleNext();
      expect(cold.edits, hasLength(1));
      expect(fixture.presentations, hasLength(1));
      expect(built.single.toString(), location);
      expect(homeBuilds, 0);
      expect(fixture.ingress.acknowledged, hasLength(1));
      final fallback = activeSessionForTesting!
          .engine
          .committedSnapshot
          .nodes
          .values
          .singleWhere(
            (node) =>
                node.properties['text'] ==
                const NativeValue.string('Custom fallback'),
          );
      expect(fallback.frame.top, 0);

      fixture.ingress.deliver(
        NativeIngressDelivery(
          hostIncarnation: 1,
          sequence: 2,
          sessionEpoch: fixture.bindings.epoch,
          originalUri: 'https://example.test/app/miss/warm?b=2&a=1#part',
        ),
      );
      await fixture.settleNext();
      expect(fixture.presentations, hasLength(1));
      expect(built.last.toString(), '/miss/warm?b=2&a=1#part');
      expect(homeBuilds, 0);
      expect(fixture.ingress.acknowledged, hasLength(2));
    });

    test(
      'default fallback body follows the requested application URI',
      () async {
        const first = '/missing/caf%C3%A9?z=a%20b&z=c%2Bd#intro';
        const later = '/missing/caf%C3%A9?z=second#details';
        final fixture = _MountedIngressFixture(
          Router(
            defaultLocation: '/',
            routes: [
              NativeRoute<void>(
                path: '/',
                builder: (_, _) => const Text('Home'),
              ),
            ],
          ),
          initialUri: 'https://example.test/app$first',
          hostBindings: _MockBindings()..buttonAbi = 3,
          measurementService: _ButtonContextMeasurement()..platform = 2,
        );

        Iterable<NativeValue?> textProperties() => activeSessionForTesting!
            .engine
            .committedSnapshot
            .nodes
            .values
            .map((node) => node.properties['text']);

        await fixture.settleNext();
        expect(
          textProperties(),
          contains(const NativeStringValue('No page was found for $first.')),
        );

        fixture.ingress.deliver(
          NativeIngressDelivery(
            hostIncarnation: 1,
            sequence: 2,
            sessionEpoch: fixture.bindings.epoch,
            originalUri: 'https://example.test/app$later',
          ),
        );
        await fixture.settleNext();
        expect(
          textProperties(),
          contains(const NativeStringValue('No page was found for $later.')),
        );
        expect(
          textProperties(),
          isNot(
            contains(const NativeStringValue('No page was found for $first.')),
          ),
        );
        expect(fixture.presentations, hasLength(1));
      },
    );

    test(
      'NativeApp.router reload retains its root and restart resolves again',
      () async {
        final bindings = _MockBindings();
        final adapter = _FakeAdapter();
        setBootstrapTestOverrides(bindings: bindings, adapter: adapter);
        final router = Router(
          defaultLocation: '/store/42',
          routes: [
            NativeRoute<void>(
              path: '/store/:storeId',
              builder: (_, state) => Text(state.pathParameters['storeId']!),
            ),
          ],
        );
        List<NativeNavigationCommand> preparations() => bindings.batches
            .expand((batch) => batch.mutations)
            .whereType<NavigationMutation>()
            .map((mutation) => mutation.command)
            .where(
              (command) => command.action == NativeNavigationAction.prepare,
            )
            .toList();

        runApp(NativeApp.router(router: router));
        adapter.drain();
        await Future<void>.delayed(Duration.zero);
        adapter.drain();
        final oldRoot = activeSessionForTesting!.rootElement;
        final oldPrepare = preparations().single;

        adapter.reassembleHook!();
        adapter.drain();
        expect(activeSessionForTesting!.rootElement, same(oldRoot));
        expect(preparations(), hasLength(1));

        adapter.restartHook!();
        expect(activeSessionForTesting, isNull);
        runApp(NativeApp.router(router: router));
        adapter.drain();
        await Future<void>.delayed(Duration.zero);
        adapter.drain();
        final newPrepare = preparations().last;
        expect(activeSessionForTesting!.rootElement, isNot(same(oldRoot)));
        expect(newPrepare.identity.epoch, isNot(oldPrepare.identity.epoch));
        expect(
          newPrepare.edits.single.incoming!.kind,
          NavigationPresentation.page,
        );
      },
    );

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
      final bindings = _MockBindings();
      final adapter = _FakeAdapter()..failSchedule = true;
      setBootstrapTestOverrides(
        bindings: bindings,
        adapter: adapter,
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

    test(
      'first failed build reports and leaves the native root unattached',
      () {
        _disposeCount = 0;
        final bindings = _MockBindings();
        final adapter = _FakeAdapter();
        setBootstrapTestOverrides(bindings: bindings, adapter: adapter);
        final reported = <FrameworkErrorDetails>[];
        setFrameworkErrorObserver(reported.add);
        runApp(const _FailingWidget());
        final session = activeSessionForTesting!;
        expect(reported, isEmpty);
        expect(bindings.applyCount, 0);
        expect(bindings.mountCount, 0);
        expect(_disposeCount, 0);

        adapter.drain();
        expect(_disposeCount, 1);
        expect(reported.single.operation, 'build');
        expect(
          reported.single.exception.toString(),
          contains('initial build failed'),
        );
        expect(
          reported.single.stack.toString(),
          contains('_FailingState.build'),
        );
        expect(session.engine.committedSnapshot.isEmpty, isTrue);
        expect(bindings.mountCount, 0);
        expect(bindings.dispatcherRegistered, isTrue);

        session.runtimeSession.requestFlush();
        adapter.drain();
        expect(reported, hasLength(1));
        expect(bindings.mountCount, 0);

        runApp(const SizedBox());
        adapter.drain();
        expect(activeSessionForTesting, same(session));
        expect(bindings.applyCount, 1);
        expect(bindings.mountCount, 1);
        expect(bindings.resetCount, 1);
      },
    );

    test('admission failure keeps its error when host cleanup fails', () {
      final bindings = _MockBindings();
      final adapter = _FakeAdapter();
      final setupError = StateError('the first frame could not be scheduled');
      final setupStack = StackTrace.current;
      final cleanupError = StateError('host reset rejected during cleanup');
      final cleanupStack = StackTrace.current;
      bindings.onReset = () {
        if (bindings.resetCount == 2) {
          Error.throwWithStackTrace(cleanupError, cleanupStack);
        }
      };
      final reported = <FrameworkErrorDetails>[];
      setFrameworkErrorObserver(reported.add);
      addTearDown(() => setFrameworkErrorObserver(null));
      setBootstrapTestOverrides(bindings: bindings, adapter: adapter);
      adapter.onSchedule = () =>
          Error.throwWithStackTrace(setupError, setupStack);

      try {
        runApp(const SizedBox());
        fail('Expected initial runApp to throw');
      } catch (error, stack) {
        expect(error, same(setupError));
        expect(stack, same(setupStack));
      }
      expect(reported.single.exception, same(cleanupError));
      expect(reported.single.stack, same(cleanupStack));
      expect(reported.single.operation, contains('native host reset'));
      expect(bindings.dispatcherRegistered, isFalse);
      expect(activeSessionForTesting!.isClosed, isTrue);

      adapter.onSchedule = null;
      runApp(const SizedBox());
      expect(activeSessionForTesting, isNotNull);
    });

    test(
      'repeated runApp reports root build failures in a scheduled frame',
      () {
        final bindings = _MockBindings();
        final adapter = _FakeAdapter();
        setBootstrapTestOverrides(bindings: bindings, adapter: adapter);
        final failure = StateError('invalid replacement application');
        final stack = StackTrace.current;
        final reported = <FrameworkErrorDetails>[];
        setFrameworkErrorObserver(reported.add);
        addTearDown(() => setFrameworkErrorObserver(null));
        runApp(const SizedBox());
        adapter.drain();
        final session = activeSessionForTesting!;
        final snapshot = session.engine.committedSnapshot;

        runApp(
          _DestinationBuildFailure(() {
            Error.throwWithStackTrace(failure, stack);
          }),
        );
        expect(reported, isEmpty);
        adapter.drain();
        expect(reported.single.exception, same(failure));
        expect(reported.single.stack, same(stack));
        expect(reported.single.operation, 'build');
        expect(session.engine.committedSnapshot, same(snapshot));

        session.runtimeSession.requestFlush();
        adapter.drain();
        expect(reported, hasLength(1));
        expect(session.engine.committedSnapshot, same(snapshot));

        runApp(const SizedBox(width: 20));
        adapter.drain();
        expect(activeSessionForTesting, same(session));
        expect(reported, hasLength(1));
        expect(session.engine.dirtyQueue.hasUnresolvedBuildFailure, isFalse);
      },
    );

    test('runApp coalesces requests and preserves one raised during build', () {
      final bindings = _MockBindings();
      final adapter = _FakeAdapter();
      setBootstrapTestOverrides(bindings: bindings, adapter: adapter);
      final builds = <String>[];
      final states = <State>[];
      final latest = _BootstrapMediaConsumer((state, _) {
        states.add(state);
        builds.add('during configuration');
      });
      runApp(_BootstrapMediaConsumer((state, _) => states.add(state)));
      adapter.drain();
      final session = activeSessionForTesting!;
      final root = session.rootElement;
      final ids = session.engine.committedSnapshot.nodes.keys.toSet();

      runApp(_BootstrapMediaConsumer((_, _) => builds.add('superseded')));
      runApp(
        _BootstrapMediaConsumer((state, _) {
          if (builds.isNotEmpty) return;
          states.add(state);
          builds.add('latest selected');
          runApp(latest);
        }),
      );
      expect(builds, isEmpty);
      adapter.scheduled.removeAt(0)();
      expect(builds, ['latest selected']);
      adapter.drain();
      expect(builds, ['latest selected', 'during configuration']);
      expect(states, everyElement(same(states.first)));
      expect(activeSessionForTesting!.rootElement, same(root));
      expect(session.engine.committedSnapshot.nodes.keys.toSet(), ids);
      expect(bindings.mountCount, 1);
    });

    test('a rejected scheduling request leaves the admitted app intact', () {
      final bindings = _MockBindings();
      final adapter = _FakeAdapter();
      setBootstrapTestOverrides(bindings: bindings, adapter: adapter);
      runApp(const SizedBox());
      adapter.drain();
      final session = activeSessionForTesting!;
      final snapshot = session.engine.committedSnapshot;
      var builds = 0;

      adapter.failSchedule = true;
      expect(
        () => runApp(_BootstrapMediaConsumer((_, _) => builds++)),
        throwsStateError,
      );
      adapter.failSchedule = false;
      session.runtimeSession.requestFlush();
      adapter.drain();

      expect(builds, 0);
      expect(session.engine.committedSnapshot, same(snapshot));
    });

    for (final phase in [
      'layout',
      'native commit',
      'native content root attachment',
    ]) {
      test('first $phase failure withholds readiness and permits recovery', () {
        final bindings = _MockBindings();
        final adapter = _FakeAdapter();
        final error = const NativelyHostException(
          -104,
          'Injected initial failure',
        );
        final stack = StackTrace.current;
        var failed = true;
        var ready = 0;
        void reject() => Error.throwWithStackTrace(error, stack);
        final app = phase == 'layout'
            ? _LayoutFailureControl(() {
                if (failed) reject();
              })
            : _MountObservedControl(() => ready++);
        if (phase == 'native commit') {
          bindings.onApply = () {
            if (failed) reject();
          };
        }
        bindings.failMount = phase == 'native content root attachment';
        final reported = <FrameworkErrorDetails>[];
        setFrameworkErrorObserver(reported.add);
        setBootstrapTestOverrides(bindings: bindings, adapter: adapter);

        runApp(app);
        final session = activeSessionForTesting!;
        expect(bindings.applyCount, 0);
        expect(bindings.mountCount, 0);
        adapter.drain();
        expect(reported.single.operation, phase);
        expect(ready, 0);
        expect(adapter.scheduled, isEmpty);
        if (phase == 'native content root attachment') {
          expect(bindings.applyCount, 1);
          expect(bindings.mountCount, 1);
          expect(
            reported.single.exception,
            isA<NativelyHostException>().having(
              (failure) => failure.errorCode,
              'native attachment status',
              -19,
            ),
          );
        } else {
          expect(reported.single.exception, same(error));
          expect(reported.single.stack, same(stack));
          expect(bindings.applyCount, 0);
          expect(bindings.mountCount, 0);
          expect(session.engine.committedSnapshot.isEmpty, isTrue);
        }

        failed = false;
        bindings.failMount = false;
        runApp(phase == 'layout' ? _LayoutFailureControl(() {}) : app);
        adapter.drain();
        expect(activeSessionForTesting, same(session));
        expect(bindings.resetCount, 1);
        expect(bindings.applyCount, 1);
        expect(
          bindings.mountCount,
          phase == 'native content root attachment' ? 2 : 1,
        );
        expect(reported, hasLength(1));
        if (phase != 'layout') expect(ready, 1);
      });
    }

    test('environment and reassembly before the first app frame coalesce', () {
      final bindings = _MockBindings();
      final adapter = _FakeAdapter();
      final viewports = <(Size, TextDirection)>[];
      setBootstrapTestOverrides(bindings: bindings, adapter: adapter);
      runApp(
        _BootstrapMediaConsumer((state, data) {
          viewports.add((data.size, Directionality.of(state.context)));
        }),
      );
      final session = activeSessionForTesting!;
      final environment = session.currentMediaQueryData.copyWith(
        size: const Size(510, 790),
      );
      session.updateEnvironment(environment, TextDirection.rtl);
      adapter.reassembleHook!();

      expect(viewports, isEmpty);
      expect(bindings.applyCount, 0);
      expect(bindings.mountCount, 0);
      adapter.drain();
      expect(viewports, [(environment.size, TextDirection.rtl)]);
      expect(session.rootElement.layoutNode.size, environment.size);
      expect(bindings.applyCount, 1);
      expect(bindings.mountCount, 1);
    });

    test('the first native text measurement can fail and recover', () {
      final bindings = _MockBindings();
      final adapter = _FakeAdapter();
      const failure = NativelyHostException(
        -105,
        'Injected native fitting failure',
      );
      final stack = StackTrace.current;
      final requests = <ParagraphMeasurementRequest>[];
      final measurement = _ButtonContextMeasurement()
        ..paragraph = (request) {
          requests.add(request);
          if (request.text.content == 'invalid') {
            Error.throwWithStackTrace(failure, stack);
          }
          return const MeasurementResult(size: Size(50, 20), baseline: 14);
        };
      final reports = <FrameworkErrorDetails>[];
      setFrameworkErrorObserver(reports.add);
      setBootstrapTestOverrides(
        bindings: bindings,
        adapter: adapter,
        measurementService: measurement,
      );
      runApp(
        const Align(
          alignment: Alignment.topLeft,

          child: SizedBox(width: 120, child: Text('invalid')),
        ),
      );
      final session = activeSessionForTesting!;
      expect(requests, isEmpty);

      adapter.drain();
      expect(requests.single.text.maxWidth, 120);
      expect(reports.single.exception, same(failure));
      expect(reports.single.stack, same(stack));
      expect(reports.single.operation, 'layout');
      expect(reports.single.context, contains('Constraints:'));
      expect(reports.single.context, contains('Widget ancestry: Text'));
      expect(bindings.applyCount, 0);
      expect(bindings.mountCount, 0);

      runApp(
        const Align(
          alignment: Alignment.topLeft,

          child: SizedBox(width: 120, child: Text('valid')),
        ),
      );
      adapter.drain();
      expect(requests.map((request) => request.text.content), [
        'invalid',
        'valid',
      ]);
      expect(reports, hasLength(1));
      expect(activeSessionForTesting, same(session));
      expect(bindings.applyCount, 1);
      expect(bindings.mountCount, 1);
    });

    test('restart invalidates an application frame before it builds', () {
      final bindings = _MockBindings();
      final adapter = _FakeAdapter();
      var builds = 0;
      setBootstrapTestOverrides(bindings: bindings, adapter: adapter);
      runApp(_BootstrapMediaConsumer((_, _) => builds++));
      final old = activeSessionForTesting!;
      adapter.restartHook!();
      adapter.drain();
      expect(old.isClosed, isTrue);
      expect(activeSessionForTesting, isNull);
      expect(builds, 0);
      expect(bindings.applyCount, 0);
      expect(bindings.mountCount, 0);

      runApp(_BootstrapMediaConsumer((_, _) => builds++));
      adapter.drain();
      expect(builds, 1);
      expect(bindings.applyCount, 1);
      expect(bindings.mountCount, 1);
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

    for (final stage in ['bridge', 'start', 'schedule']) {
      test('failure during $stage rolls back and permits fresh bootstrap', () {
        final bindings = _MockBindings()..failBridge = stage == 'bridge';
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
        bindings.failBridge = false;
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

        runApp(const SizedBox());

        expect(mockBindings.resetCount, 1);
        expect(mockBindings.applyCount, 0);
        expect(mockBindings.mountCount, 0);
        fakeAdapter.drain();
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

        runApp(
          const DecoratedBox(decoration: BoxDecoration(color: Colors.black)),
        );
        fakeAdapter.drain();
        final session1 = activeSessionForTesting;
        expect(session1, isNotNull);
        expect(mockBindings.applyCount, 1);

        // Second runApp call with new widget.
        runApp(
          const DecoratedBox(decoration: BoxDecoration(color: Colors.white)),
        );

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

    test('public Navigator nearest/root/missing lookup', () async {
      final bindings = _MockBindings();
      final adapter = _FakeAdapter();
      setBootstrapTestOverrides(bindings: bindings, adapter: adapter);
      late NavigatorState outer;
      NavigatorState? inner;
      runApp(
        _ContextCheck((context) {
          expect(Navigator.maybeOf(context), isNull);
          expect(Navigator.canPop(context), isFalse);
          expect(() => Navigator.of(context), throwsStateError);
          return Navigator(
            initialRoute: '/entry',
            onGenerateInitialRoutes: (state, name) {
              expect(name, '/entry');
              outer = state;
              return [
                NativePageRoute<void>(
                  builder: (context) {
                    expect(Navigator.of(context), same(outer));
                    return Navigator(
                      onGenerateInitialRoutes: (state, _) {
                        inner = state;
                        expect(Navigator.of(state.context), same(inner));
                        expect(
                          Navigator.of(state.context, rootNavigator: true),
                          same(outer),
                        );
                        return [
                          NativePageRoute<void>(
                            builder: (context) {
                              expect(Navigator.of(context), same(inner));
                              expect(
                                NavigationActivity.canImplyPageBack(context),
                                isFalse,
                              );
                              expect(
                                Navigator.of(context, rootNavigator: true),
                                same(outer),
                              );
                              return const SizedBox();
                            },
                          ),
                        ];
                      },
                    );
                  },
                ),
              ];
            },
          );
        }),
      );
      adapter.drain();
      for (var index = 0; index < 2; index++) {
        await Future<void>.delayed(Duration.zero);
        adapter.drain();
        final prepare = bindings.batches
            .expand((b) => b.mutations)
            .whereType<NavigationMutation>()
            .map((m) => m.command)
            .lastWhere((c) => c.action == NativeNavigationAction.prepare);
        final incoming = prepare.edits.single.incoming!;
        bindings.dispatchNativeEvent(
          prepare.identity.navigatorId,
          'navigation',
          NativeNavigationCodec.encodeEvent(
            NativeNavigationEvent.metrics(
              prepare.identity,
              incoming.presentationId,
              1,
              bindings.testEnvironment!,
            ),
          ),
        );
        adapter.drain();
      }
      expect(inner, isNotNull);
      expect(inner, isNot(same(outer)));
    });

    test(
      'Android implied up admits one pop and ignores a retired bar',
      () async {
        final bindings = _MockBindings()..buttonAbi = 3;
        final adapter = _FakeAdapter();
        setBootstrapTestOverrides(
          bindings: bindings,
          adapter: adapter,
          measurementService: _ButtonContextMeasurement()..platform = 2,
        );
        late NavigatorState navigator;
        runApp(
          Navigator(
            onGenerateInitialRoutes: (state, _) {
              navigator = state;
              return [NativePageRoute<void>(builder: (_) => const AppBar())];
            },
          ),
        );
        Future<void> pump() async {
          adapter.drain();
          await Future<void>.delayed(Duration.zero);
          adapter.drain();
        }

        List<NativeNavigationCommand> commands() => bindings.batches
            .expand((batch) => batch.mutations)
            .whereType<NavigationMutation>()
            .map((mutation) => mutation.command)
            .toList();
        void event(NativeNavigationEvent value) {
          bindings.dispatchNativeEvent(
            value.identity.navigatorId,
            'navigation',
            NativeNavigationCodec.encodeEvent(value),
          );
          adapter.drain();
        }

        Future<NativeNavigationPresentation> prepare() async {
          await pump();
          final command = commands().lastWhere(
            (c) => c.action == NativeNavigationAction.prepare,
          );
          final incoming = command.edits.single.incoming!;
          event(
            NativeNavigationEvent.metrics(
              command.identity,
              incoming.presentationId,
              1,
              bindings.testEnvironment!,
            ),
          );
          return incoming;
        }

        Future<void> settle(
          List<NativeNavigationPresentation> actual,
          List<int> exits,
        ) async {
          final begin = commands().lastWhere(
            (c) => c.action == NativeNavigationAction.begin,
          );
          event(NativeNavigationEvent.began(begin.identity));
          event(
            NativeNavigationEvent.settled(
              begin.identity,
              NavigationOutcome.committed,
              begin.identity.baseRevision + 1,
              0,
              actual,
            ),
          );
          final ack = commands().lastWhere(
            (c) => c.action == NativeNavigationAction.acknowledgeSettlement,
          );
          event(NativeNavigationEvent.released(ack.identity, exits));
          await pump();
        }

        final first = await prepare();
        await settle([first], []);
        final home = activeSessionForTesting!
            .engine
            .committedSnapshot
            .nodes
            .values
            .singleWhere((node) => node.viewType.value == 'AppBar');
        expect(
          home.properties['appBarImpliedUp'],
          const NativeValue.bool(false),
        );
        unawaited(
          navigator.push<void>(
            NativePageRoute<void>(builder: (_) => const AppBar()),
          ),
        );
        final second = await prepare();
        await settle([first, second], []);
        final detail = activeSessionForTesting!
            .engine
            .committedSnapshot
            .nodes
            .values
            .singleWhere(
              (node) => node.viewType.value == 'AppBar' && node.id != home.id,
            );
        expect(
          detail.properties['appBarImpliedUp'],
          const NativeValue.bool(true),
        );
        final before = commands()
            .where((c) => c.action == NativeNavigationAction.begin)
            .length;
        bindings.dispatchNativeEvent(detail.id.value, 'onPressed', null);
        bindings.dispatchNativeEvent(detail.id.value, 'onPressed', null);
        await pump();
        expect(
          commands()
              .where((c) => c.action == NativeNavigationAction.begin)
              .length,
          before + 1,
        );
        await settle([first], [second.presentationId]);
        final count = commands().length;
        bindings.dispatchNativeEvent(detail.id.value, 'onPressed', null);
        await pump();
        expect(commands().length, count);
        expect(navigator.canPop(), isFalse);
      },
    );

    for (final (staged, abandon, resetBeforeSuccessor, failInLayout) in [
      (false, false, false, false),
      (true, false, false, false),
      (false, true, false, false),
      (true, true, false, false),
      (true, true, true, false),
      (false, false, false, true),
      (true, false, false, true),
      (true, true, false, true),
    ]) {
      test('${staged ? 'staged UIKit' : 'Android'} ${abandon
              ? 'abandons failed preparation with ${staged && !resetBeforeSuccessor ? 'a successor' : 'a session reset'}'
              : staged
              ? 'recovers failed preparation on fresh metrics'
              : 'rolls back failed preparation and admits a new push'}'
          '${failInLayout ? ' after layout failure' : ''}', () async {
        final bindings = _MockBindings()..buttonAbi = 3;
        final adapter = _FakeAdapter();
        final primary = StateError('destination configuration unavailable');
        final stack = StackTrace.current;
        final successorFailure = StateError(
          'successor configuration unavailable',
        );
        final successorStack = StackTrace.current;
        final reports = <FrameworkErrorDetails>[];
        setFrameworkErrorObserver(reports.add);
        setBootstrapTestOverrides(
          bindings: bindings,
          adapter: adapter,
          measurementService: _ButtonContextMeasurement()
            ..platform = staged ? 1 : 2,
        );
        var invalid = true;
        var successorInvalid = staged && abandon;
        var attempts = 0;
        var contextUnavailable = false;
        var inspectionFailures = 0;
        void rejectDestinationWhileInvalid() {
          attempts++;
          if (invalid) {
            contextUnavailable = failInLayout;
            Error.throwWithStackTrace(primary, stack);
          }
        }

        late NavigatorState navigator;
        final destination = _DisposalRoute<void>(
          builder: (_) => failInLayout
              ? _LayoutFailureControl(
                  rejectDestinationWhileInvalid,
                  inspectLayout: () {
                    if (!contextUnavailable) return;
                    contextUnavailable = false;
                    inspectionFailures++;
                    throw StateError('destination layout context unavailable');
                  },
                )
              : _RecoverableDestination((context) {
                  rejectDestinationWhileInvalid();
                }),
        );
        final destinationFailures = <(Object, StackTrace)>[];
        if (staged && abandon) {
          unawaited(
            destination.popped.then<void>(
              (_) => fail('The explicitly abandoned page returned success.'),
              onError: (Object error, StackTrace stack) {
                destinationFailures.add((error, stack));
              },
            ),
          );
        }
        final home = NativePageRoute<void>(builder: (_) => const SizedBox());
        final app = Navigator(
          key: const ValueKey('recoverable navigator'),
          onGenerateInitialRoutes: (state, _) {
            navigator = state;
            return [staged ? destination : home];
          },
        );

        Future<void> pump() async {
          adapter.drain();
          await Future<void>.delayed(Duration.zero);
          adapter.drain();
        }

        final host = staged
            ? const _PublicationGroup(child: _PublicationLeaf())
            : app;
        runApp(host);
        await pump();
        final session = activeSessionForTesting!;

        Iterable<NativeMutation> mutations() =>
            bindings.batches.expand((batch) => batch.mutations);
        Iterable<NativeNavigationCommand> commands(
          NativeNavigationAction action,
        ) sync* {
          for (final mutation in mutations()) {
            final records = mutation is PublicationStageMutation
                ? mutation.mutations
                : [mutation];
            for (final entry in records.whereType<NavigationMutation>()) {
              if (entry.command.action == action) yield entry.command;
            }
          }
        }

        void dispatch(NativeNavigationEvent event) {
          bindings.dispatchNativeEvent(
            event.identity.navigatorId,
            'navigation',
            NativeNavigationCodec.encodeEvent(event),
          );
        }

        void measure(NativeNavigationCommand prepare, int generation) {
          final environment = generation == 1
              ? bindings.testEnvironment!
              : NativeEnvironmentSnapshot(
                  logicalWidth: generation == 2 ? 360 : 350,
                  logicalHeight: 780,
                  devicePixelRatio: 3,
                  paddingLeft: 0,
                  paddingTop: 59,
                  paddingRight: 0,
                  paddingBottom: 34,
                  viewPaddingLeft: 0,
                  viewPaddingTop: 59,
                  viewPaddingRight: 0,
                  viewPaddingBottom: 34,
                  viewInsetsLeft: 0,
                  viewInsetsTop: 0,
                  viewInsetsRight: 0,
                  viewInsetsBottom: 0,
                  orientation: 0,
                  textDirection: 1,
                );
          dispatch(
            NativeNavigationEvent.metrics(
              prepare.identity,
              prepare.edits.single.incoming!.presentationId,
              generation,
              environment,
            ),
          );
        }

        void publication(
          NativePublicationIdentity identity,
          int revision,
          int tag,
          int phase,
        ) {
          bindings.dispatchNativeEvent(
            identity.boundaryNodeId.value,
            'publication',
            _publicationEvent(identity, revision, tag, phase),
          );
        }

        Future<void> settle(
          NativeNavigationCommand prepare,
          List<NativeNavigationPresentation> projection,
        ) async {
          dispatch(NativeNavigationEvent.began(prepare.identity));
          dispatch(
            NativeNavigationEvent.settled(
              prepare.identity,
              NavigationOutcome.committed,
              prepare.identity.baseRevision + 1,
              0,
              projection,
            ),
          );
          await pump();
          expect(
            commands(
              NativeNavigationAction.acknowledgeSettlement,
            ).last.identity,
            prepare.identity,
          );
          dispatch(NativeNavigationEvent.released(prepare.identity, []));
          await pump();
        }

        NativeNavigationPresentation? retainedPage;
        if (staged) {
          runApp(_PublicationGroup(child: app));
        } else {
          final first = commands(NativeNavigationAction.prepare).single;
          retainedPage = first.edits.single.incoming!;
          measure(first, 1);
          await pump();
          await settle(first, [retainedPage]);
          unawaited(navigator.push(destination));
        }
        await pump();

        final prepared = commands(NativeNavigationAction.prepare).last;
        final navigatorId = NativeNodeId(prepared.identity.navigatorId);
        final retained = session.engine.committedSnapshot;
        final publishedNodes = mutations()
            .whereType<PublicationPublishMutation>();
        Iterable<NativeNavigationCommand> forDestination(
          NativeNavigationAction action,
        ) => commands(
          action,
        ).where((command) => command.identity == prepared.identity);
        expect(session.rootElement.isStagedNativeNode(navigatorId), staged);
        expect(publishedNodes, isEmpty);

        measure(prepared, 1);
        if (failInLayout) {
          // Inspect the first native frame. The next ordinary frame can
          // retry layout once new input has corrected the destination.
          bindings.dispatchNativeEvent(0, '__natively_runtime_frame__', null);
        } else {
          await pump();
        }
        expect(attempts, 1);
        expect(reports.single.exception, same(primary));
        expect(reports.single.stack, same(stack));
        expect(reports.single.operation, failInLayout ? 'layout' : 'build');
        expect(inspectionFailures, failInLayout ? 1 : 0);
        expect(session.engine.committedSnapshot, same(retained));
        expect(forDestination(NativeNavigationAction.contentReady), isEmpty);
        expect(forDestination(NativeNavigationAction.begin), isEmpty);
        expect(
          session.rootElement.hasCommittedNativeNode(navigatorId),
          !staged,
        );

        if (!failInLayout) {
          // A duplicate generation and an ordinary frame supply no new input.
          measure(prepared, 1);
          session.runtimeSession.requestFlush();
          await pump();
          expect(attempts, 1);
          expect(reports, hasLength(1));
          expect(session.engine.committedSnapshot, same(retained));
          expect(publishedNodes, isEmpty);
        }

        var recovering = prepared;
        NativePageRoute<void> finalDestination = destination;
        if (abandon) {
          finalDestination = NativePageRoute<void>(
            builder: (_) => _RecoverableDestination((context) {
              if (successorInvalid) {
                Error.throwWithStackTrace(successorFailure, successorStack);
              }
            }),
          );
          final successor = Navigator(
            key: const ValueKey('successor navigator'),
            onGenerateInitialRoutes: (_, _) => [finalDestination],
          );
          final oldEpoch = bindings.epoch;
          if (staged) {
            final failedStage = mutations()
                .whereType<PublicationStageMutation>()
                .last;
            final opens = mutations().whereType<PublicationOpenMutation>();
            final beforeReplacement = opens.length;
            // Reject ABORT and verify result settlement and release are
            // independent even while the host is unavailable.
            bindings.failCommit = true;
            final unrelated = SetPropertyMutation(
              id: retained.rootId!,
              name: 'hidden',
              value: const NativeValue.bool(false),
            );
            session.rootElement.queueMutation(unrelated);
            runApp(_PublicationGroup(child: successor));
            await pump();
            expect(destinationFailures.single.$1, isA<NavigationFailure>());
            expect(destinationFailures.single.$2, same(stack));
            expect(destination.disposalCount, 0);
            expect(destination.navigator, same(navigator));
            expect(opens, hasLength(beforeReplacement));
            expect(
              reports.where((report) => report.exception == primary),
              hasLength(1),
            );
            bindings.failCommit = false;
            session.runtimeSession.requestFlush();
            await pump();
            expect(
              mutations()
                  .whereType<PublicationAbortMutation>()
                  .lastOrNull
                  ?.identity,
              failedStage.identity,
              reason:
                  'Only the enclosing publication can release the staged Navigator.',
            );
            final abortBatch = bindings.batches.lastWhere(
              (batch) => batch.mutations.any(
                (mutation) => mutation is PublicationAbortMutation,
              ),
            );
            expect(abortBatch.mutations, hasLength(1));
            expect(session.engine.committedSnapshot, same(retained));
            publication(
              failedStage.identity,
              failedStage.stageRevision + 1,
              3,
              6,
            );
            await pump();
            expect(opens, hasLength(beforeReplacement));
            expect(destination.disposalCount, 0);

            bindings.failCommit = true;
            publication(failedStage.identity, failedStage.stageRevision, 3, 6);
            await pump();
            expect(opens, hasLength(beforeReplacement));
            expect(destination.disposalCount, 0);
            expect(destination.navigator, same(navigator));
            expect(session.engine.committedSnapshot, same(retained));
            if (resetBeforeSuccessor) {
              bindings.failCommit = false;
              adapter.restartHook!();
              await pump();
              expect(activeSessionForTesting, isNull);
              expect(bindings.epoch, greaterThan(oldEpoch));
              expect(destinationFailures, hasLength(1));
              expect(destination.disposalCount, 1);
              expect(destination.navigator, isNull);
              return;
            }

            bindings.failCommit = false;
            session.runtimeSession.requestFlush();
            await pump();
            expect(opens, hasLength(beforeReplacement + 1));
            expect(
              opens.last.identity.boundaryNodeId,
              failedStage.identity.boundaryNodeId,
            );
            expect(
              opens.last.identity.expectedPublishedGeneration,
              failedStage.identity.expectedPublishedGeneration,
            );
            expect(destination.disposalCount, 1);
            expect(destination.ownerAtDisposal, same(navigator));
            expect(destination.navigator, isNull);
            publication(failedStage.identity, failedStage.stageRevision, 3, 6);
            await pump();
            expect(destination.disposalCount, 1);
            expect(destinationFailures, hasLength(1));
            // The survivor's ordinary update can run only after the
            // isolated ABORT and must not replay with a duplicate terminal.
            expect(
              mutations().where((mutation) => mutation == unrelated),
              hasLength(1),
            );
          } else {
            final queued = NativePageRoute<void>(
              builder: (_) => const _PublicationLeaf(),
            );
            unawaited(navigator.push(queued));
            await pump();
            expect(commands(NativeNavigationAction.prepare).last, prepared);
            expect(commands(NativeNavigationAction.retireNavigator), isEmpty);
            expect(home.isCurrent, isTrue);
            expect(destination.navigator, same(navigator));
            adapter.restartHook!();
            await pump();
            expect(activeSessionForTesting, isNull);
            expect(destination.navigator, isNull);
            expect(bindings.epoch, greaterThan(oldEpoch));
            retainedPage = null;
            runApp(successor);
            await pump();
          }
          recovering = commands(NativeNavigationAction.prepare).last;
          expect(recovering.identity, isNot(prepared.identity));
        } else if (!staged) {
          await pump();
          final failure = forDestination(
            NativeNavigationAction.failPreparation,
          ).single;
          final incoming = prepared.edits.single.incoming!;
          expect(failure.presentationId, incoming.presentationId);
          expect(failure.generation, 1);

          measure(prepared, 2);
          await pump();
          expect(attempts, 1);
          expect(
            forDestination(NativeNavigationAction.failPreparation),
            hasLength(1),
          );

          dispatch(
            NativeNavigationEvent.settled(
              prepared.identity,
              NavigationOutcome.rolledBack,
              prepared.identity.baseRevision,
              -22,
              [retainedPage!],
            ),
          );
          await pump();
          expect(
            forDestination(NativeNavigationAction.acknowledgeSettlement),
            hasLength(1),
          );
          dispatch(
            NativeNavigationEvent.released(prepared.identity, [
              incoming.presentationId,
            ]),
          );
          await pump();
          expect(destination.disposalCount, 1);
          expect(home.isCurrent, isTrue);

          invalid = false;
          finalDestination = NativePageRoute<void>(
            builder: destination.builder,
          );
          unawaited(navigator.push(finalDestination));
          await pump();
          recovering = commands(NativeNavigationAction.prepare).last;
          expect(recovering.identity, isNot(prepared.identity));
        } else {
          invalid = false;
        }

        Iterable<NativeNavigationCommand> forRecovered(
          NativeNavigationAction action,
        ) => commands(
          action,
        ).where((command) => command.identity == recovering.identity);
        var recoveryGeneration = 2;
        if (successorInvalid) {
          measure(recovering, recoveryGeneration);
          await pump();
          final report = reports.singleWhere(
            (report) => identical(report.exception, successorFailure),
          );
          expect(report.stack, same(successorStack));
          expect(forRecovered(NativeNavigationAction.contentReady), isEmpty);
          expect(forRecovered(NativeNavigationAction.begin), isEmpty);
          expect(publishedNodes, isEmpty);
          expect(session.engine.committedSnapshot.nodes, retained.nodes);
          expect(destination.disposalCount, 1);
          expect(finalDestination.navigator, isNotNull);
          successorInvalid = false;
          recoveryGeneration++;
        }
        measure(recovering, recoveryGeneration);
        await pump();
        expect(attempts, abandon ? 1 : 2);
        expect(
          reports.where((report) => report.exception == primary),
          hasLength(1),
        );
        expect(
          forRecovered(NativeNavigationAction.contentReady).single.generation,
          recoveryGeneration,
        );
        if (staged) {
          expect(session.engine.committedSnapshot.nodes, retained.nodes);
          expect(publishedNodes, isEmpty);
          expect(forRecovered(NativeNavigationAction.begin), isEmpty);
          final stage = mutations().whereType<PublicationStageMutation>().last;
          expect(
            stage.requiredPresentations.single.metricsGeneration,
            recoveryGeneration,
          );
          publication(stage.identity, stage.stageRevision - 1, 1, 2);
          await pump();
          expect(publishedNodes, isEmpty);
          publication(stage.identity, stage.stageRevision, 1, 2);
          await pump();
          expect(publishedNodes.single.identity, stage.identity);
          expect(forRecovered(NativeNavigationAction.begin), isEmpty);
          publication(stage.identity, stage.stageRevision, 2, 4);
          await pump();
          expect(
            session.engine.committedSnapshot.contains(
              NativeNodeId(recovering.identity.navigatorId),
            ),
            isTrue,
          );
        }
        expect(forRecovered(NativeNavigationAction.begin), hasLength(1));
        await settle(recovering, [
          ?retainedPage,
          recovering.edits.single.incoming!,
        ]);
        expect(finalDestination.isCurrent, isTrue);
        expect(
          reports.where((report) => report.exception == primary),
          hasLength(1),
        );
      });
    }

    for (final (canInspectRoute, failInLayout) in [
      (true, false),
      (false, false),
      (true, true),
    ]) {
      test(
        'destination ${failInLayout ? 'layout' : 'build'} failure is reported before native rollback'
        '${failInLayout ? ' with unavailable layout ownership diagnostics' : ''}'
        '${canInspectRoute ? '' : ' even with failing diagnostic inspection'}',
        () async {
          final bindings = _MockBindings()..buttonAbi = 3;
          final adapter = _FakeAdapter();
          final output = <String>[];
          final uncaught = <(Object, StackTrace)>[];
          final original = UnsupportedError('destination content is invalid');
          StackTrace? originalStack;
          var attempts = 0;
          var contextUnavailable = false;
          var inspectionFailures = 0;

          Never rejectDestination() {
            attempts++;
            contextUnavailable = failInLayout;
            try {
              throw original;
            } catch (_, stack) {
              originalStack ??= stack;
              rethrow;
            }
          }

          late NavigatorState navigator;
          setBootstrapTestOverrides(
            bindings: bindings,
            adapter: adapter,
            measurementService: _ButtonContextMeasurement(),
          );

          await _exerciseDiagnostics(
            () async {
              final home = NativePageRoute<void>(
                builder: (_) => const SizedBox(),
              );
              final failing = NativePageRoute<void>(
                settings: canInspectRoute
                    ? const RouteSettings(name: 'broken-detail')
                    : _UninspectableRouteSettings(),
                builder: (_) => failInLayout
                    ? _LayoutFailureControl(
                        rejectDestination,
                        inspectLayout: () {
                          if (!contextUnavailable) return;
                          contextUnavailable = false;
                          inspectionFailures++;
                          throw StateError(
                            'destination layout owner unavailable',
                          );
                        },
                      )
                    : _DestinationBuildFailure(rejectDestination),
              );
              runApp(
                Navigator(
                  onGenerateInitialRoutes: (state, _) {
                    navigator = state;
                    return [home];
                  },
                ),
              );
              final session = activeSessionForTesting!;

              Future<void> pump() async {
                await Future<void>.delayed(Duration.zero);
                adapter.drain();
              }

              Iterable<NativeNavigationCommand> commands(
                NativeNavigationAction action,
              ) => bindings.batches
                  .expand((batch) => batch.mutations)
                  .whereType<NavigationMutation>()
                  .map((entry) => entry.command)
                  .where((command) => command.action == action);

              void event(NativeNavigationEvent event) {
                bindings.dispatchNativeEvent(
                  event.identity.navigatorId,
                  'navigation',
                  NativeNavigationCodec.encodeEvent(event),
                );
              }

              void frame() {
                bindings.dispatchNativeEvent(
                  0,
                  '__natively_runtime_frame__',
                  null,
                );
                adapter.drain();
              }

              NativeNavigationPresentation measure(
                NativeNavigationCommand prepare,
                int generation,
              ) {
                final incoming = prepare.edits.single.incoming!;
                event(
                  NativeNavigationEvent.metrics(
                    prepare.identity,
                    incoming.presentationId,
                    generation,
                    bindings.testEnvironment!,
                  ),
                );
                frame();
                return incoming;
              }

              void commit(
                NativeNavigationCommand prepare,
                List<NativeNavigationPresentation> projection,
              ) {
                event(NativeNavigationEvent.began(prepare.identity));
                event(
                  NativeNavigationEvent.settled(
                    prepare.identity,
                    NavigationOutcome.committed,
                    prepare.identity.baseRevision + 1,
                    0,
                    projection,
                  ),
                );
                frame();
                expect(
                  commands(
                    NativeNavigationAction.acknowledgeSettlement,
                  ).last.identity,
                  prepare.identity,
                );
                event(NativeNavigationEvent.released(prepare.identity, []));
                frame();
              }

              adapter.drain();
              await pump();
              final initial = commands(NativeNavigationAction.prepare).single;
              final first = measure(initial, 2);
              commit(initial, [first]);
              expect(home.isCurrent, isTrue);

              final result = navigator.push(failing);
              await pump();
              final prepared = commands(NativeNavigationAction.prepare).last;
              final rejected = measure(prepared, 1);
              measure(prepared, 2);
              expect(attempts, 1);
              expect(inspectionFailures, failInLayout ? 1 : 0);
              expect(
                commands(
                  NativeNavigationAction.contentReady,
                ).where((command) => command.identity == prepared.identity),
                isEmpty,
              );

              bindings.dispatchNativeEvent(
                prepared.identity.navigatorId,
                '__natively_diagnostic__',
                Uint8List.fromList(
                  utf8.encode(
                    'Natively navigation: preparation failed for navigator '
                    '${prepared.identity.navigatorId} transaction '
                    '${prepared.identity.transactionId}. Restoring the previous '
                    'navigation state.',
                  ),
                ),
              );
              final committed = session.engine.committedSnapshot;
              final unrelated = SetPropertyMutation(
                id: NativeNodeId(prepared.identity.navigatorId),
                name: 'visible',
                value: const NativeValue.bool(true),
              );
              session.rootElement.queueMutation(unrelated);

              void rollbackEvent(NativeNavigationCommand command) {
                event(
                  NativeNavigationEvent.settled(
                    command.identity,
                    NavigationOutcome.rolledBack,
                    command.identity.baseRevision,
                    -22,
                    [first],
                  ),
                );
              }

              rollbackEvent(initial);
              await pump();
              expect(
                commands(NativeNavigationAction.acknowledgeSettlement),
                hasLength(1),
              );
              expect(session.engine.committedSnapshot, same(committed));

              bindings.failCommit = true;
              rollbackEvent(prepared);
              await pump();
              expect(
                commands(NativeNavigationAction.acknowledgeSettlement),
                hasLength(1),
              );
              expect(session.engine.committedSnapshot, same(committed));
              expect(failing.navigator, same(navigator));

              bindings.failCommit = false;
              session.runtimeSession.requestFlush();
              await pump();
              expect(
                commands(NativeNavigationAction.acknowledgeSettlement),
                hasLength(2),
              );
              expect(bindings.batches.last.mutations, [
                isA<NavigationMutation>()
                    .having(
                      (mutation) => mutation.command.identity,
                      'identity',
                      prepared.identity,
                    )
                    .having(
                      (mutation) => mutation.command.outcome,
                      'outcome',
                      NavigationOutcome.rolledBack,
                    ),
              ]);
              expect(session.engine.committedSnapshot, same(committed));
              expect(failing.navigator, same(navigator));

              event(
                NativeNavigationEvent.released(prepared.identity, [
                  rejected.presentationId,
                ]),
              );
              await pump();
              expect(failing.navigator, isNull);
              expect(
                bindings.batches
                    .expand((batch) => batch.mutations)
                    .whereType<SetPropertyMutation>(),
                contains(unrelated),
              );

              // An initially ignored public result still rejects for the caller,
              // without a second uncaught report for the diagnosed rollback.
              final rollback = await result.then<Object?>(
                (_) => null,
                onError: (Object error, StackTrace _) => error,
              );
              expect(
                rollback,
                isA<NavigationFailure>().having(
                  (failure) => failure.outcome,
                  'outcome',
                  NavigationOutcome.rolledBack,
                ),
              );

              printOnFailure(
                'attempts=$attempts, errors=${uncaught.map((entry) => entry.$1)}\n'
                '${output.join('\n')}\n'
                'acknowledgements=${commands(NativeNavigationAction.acknowledgeSettlement).map((entry) => entry.identity.transactionId)}',
              );
              expect(home.isCurrent, isTrue);

              expect(attempts, 1);
              expect(uncaught, hasLength(2));
              expect(uncaught.first.$1, same(original));
              expect(uncaught.first.$2, same(originalStack));
              final diagnostic = output.singleWhere(
                (text) => text.startsWith(
                  failInLayout
                      ? 'Natively layout failed'
                      : 'Natively build failed',
                ),
              );
              expect(diagnostic, contains('destination content is invalid'));
              expect(
                diagnostic,
                contains(
                  failInLayout
                      ? 'Layout node: _FailingLayoutNode'
                      : 'Widget ancestry: _DestinationBuildFailure',
                ),
              );
              if (canInspectRoute) {
                expect(diagnostic, contains('broken-detail'));
              }
              expect(diagnostic, isNot(contains('route name is unavailable')));
              expect(diagnostic, contains('bootstrap_test.dart'));
              expect(
                output.indexOf(diagnostic),
                lessThan(
                  output.indexWhere(
                    (text) => text.startsWith(
                      'Natively navigation: preparation failed',
                    ),
                  ),
                ),
              );
              expect(
                output.where((line) => line.contains('was rolled back')),
                hasLength(1),
              );
              expect(
                output.where(
                  (line) => line.startsWith(
                    'Natively native rollback acknowledgement failed',
                  ),
                ),
                hasLength(1),
              );

              final healthy = NativePageRoute<void>(
                builder: (_) => const SizedBox(),
              );
              unawaited(navigator.push(healthy));
              await pump();
              final next = commands(NativeNavigationAction.prepare).last;
              expect(next.identity, isNot(prepared.identity));
              final second = measure(next, 2);
              commit(next, [first, second]);
              expect(healthy.isCurrent, isTrue);
            },
            output: output,
            errors: uncaught,
          );
        },
      );
    }

    for (final replace in [false, true]) {
      test(
        'async routed ${replace ? 'replace' : 'push'} reports a failed destination once',
        () async {
          final output = <String>[];
          final errors = <(Object, StackTrace)>[];
          final uncaught = <(Object, StackTrace)>[];
          final failure = StateError(
            'asynchronously resolved destination build failed',
          );
          final policyFailure = StateError('independent route policy failed');
          final stack = StackTrace.current;
          late NavigatorState navigator;

          await _exerciseDiagnostics(
            () async {
              final fixture = _MountedIngressFixture(
                Router(
                  defaultLocation: '/',
                  routes: [
                    NativeRoute<void>(
                      path: '/',
                      builder: (context, _) {
                        navigator = Navigator.of(context);
                        return const SizedBox();
                      },
                    ),
                    NativeRoute<void>(
                      path: '/broken',
                      guard: (_) async => null,
                      builder: (_, _) => _DestinationBuildFailure(
                        () => Error.throwWithStackTrace(failure, stack),
                      ),
                    ),
                    NativeRoute<void>(
                      path: '/denied',
                      guard: (_) async => throw policyFailure,
                      builder: (_, _) => const SizedBox(),
                    ),
                  ],
                ),
                hostBindings: _MockBindings()..buttonAbi = 3,
                measurementService: _ButtonContextMeasurement(),
              );
              await fixture.settleNext(metricsGeneration: 2);

              Future<void> open(String path) => replace
                  ? navigator.replacePath<void>(path)
                  : navigator.pushPath<void>(path);

              final denied = open('/denied');
              await fixture.pump();
              expect(fixture.preparations, hasLength(1));
              expect(errors, isEmpty);
              expect(uncaught.single.$1, same(policyFailure));
              expect(
                await denied.then<Object?>(
                  (_) => null,
                  onError: (Object error, StackTrace _) => error,
                ),
                same(policyFailure),
              );
              uncaught.clear();

              final result = open('/broken');
              await fixture.pump();
              final prepare = fixture.preparations.last;
              final incoming = prepare.edits
                  .map((edit) => edit.incoming)
                  .whereType<NativeNavigationPresentation>()
                  .single;
              fixture.deliverEvent(
                NativeNavigationEvent.metrics(
                  prepare.identity,
                  incoming.presentationId,
                  1,
                  fixture.bindings.testEnvironment!,
                ),
              );
              fixture.deliverEvent(
                NativeNavigationEvent.settled(
                  prepare.identity,
                  NavigationOutcome.rolledBack,
                  prepare.identity.baseRevision,
                  -22,
                  fixture.presentations,
                ),
              );
              await fixture.pump();

              expect(errors.map((entry) => entry.$1), [same(failure)]);
              expect(uncaught, isEmpty);
              expect(errors.single.$2.toString(), stack.toString());
              expect(navigator.committedLocation?.path, '/');
              final lateResult = await result.then<Object?>(
                (_) => null,
                onError: (Object error, StackTrace _) => error,
              );
              expect(
                lateResult,
                isA<NavigationFailure>().having(
                  (error) => error.outcome,
                  'outcome',
                  NavigationOutcome.rolledBack,
                ),
              );
            },
            output: output,
            errors: errors,
            uncaught: uncaught,
          );
        },
      );
    }

    test(
      'layout failure retains the committed projection and recovers',
      () async {
        final bindings = _MockBindings();
        final adapter = _FakeAdapter();
        final output = <String>[];
        final errors = <(Object, StackTrace)>[];
        final failure = StateError('injected layout error');
        var attempts = 0;
        StackTrace? originalStack;
        setBootstrapTestOverrides(bindings: bindings, adapter: adapter);

        await _exerciseDiagnostics(
          () async {
            runApp(_LayoutFailureControl(() {}));
            adapter.drain();
            final session = activeSessionForTesting!;
            final before = session.engine.committedSnapshot;
            final commitCount = bindings.applyCount;
            runApp(
              _LayoutFailureControl(() {
                attempts++;
                try {
                  throw failure;
                } catch (_, stack) {
                  originalStack = stack;
                  rethrow;
                }
              }),
            );

            adapter.drain();
            expect(attempts, 1);
            expect(adapter.scheduled, isEmpty);
            expect(bindings.applyCount, commitCount);
            expect(session.engine.committedSnapshot, same(before));
            expect(errors.single.$1, same(failure));
            expect(errors.single.$2.toString(), originalStack.toString());
            expect(
              output.singleWhere(
                (line) => line.startsWith('Natively layout failed'),
              ),
              contains('_LayoutFailureControl'),
            );

            runApp(_LayoutFailureControl(() {}));
            adapter.drain();
            expect(session.layoutOwner.hasPendingLayout, isFalse);
            expect(errors, hasLength(1));
          },
          output: output,
          errors: errors,
        );
      },
    );

    test(
      'layout diagnostics traverse past native-owned AppBar content',
      () async {
        final bindings = _MockBindings()..buttonAbi = 3;
        final adapter = _FakeAdapter();
        final output = <String>[];
        final observed = <(Object, StackTrace)>[];
        final failure = StateError('independent AppBar page layout failure');
        final stack = StackTrace.current;
        var attempts = 0;
        setBootstrapTestOverrides(
          bindings: bindings,
          adapter: adapter,
          measurementService: _ButtonContextMeasurement()
            ..platform = 2
            ..appBarButtonHostingVersion = 1,
        );

        await _exerciseDiagnostics(
          () async {
            runApp(
              _AppBarLayoutFailurePage(body: _LayoutFailureControl(() {})),
            );
            adapter.drain();
            final session = activeSessionForTesting!;
            final before = session.engine.committedSnapshot;
            final buttons = <NativeControlElement>[];
            void findButtons(Element element) {
              if (element is NativeControlElement &&
                  element.widget is TextButton) {
                buttons.add(element);
              }
              element.visitChildren(findButtons);
            }

            findButtons(session.rootElement);
            expect(buttons.single.hasNativeOwnedGeometry, isTrue);

            runApp(
              _AppBarLayoutFailurePage(
                body: _LayoutFailureControl(() {
                  attempts++;
                  Error.throwWithStackTrace(failure, stack);
                }),
              ),
            );
            bindings.dispatchNativeEvent(0, '__natively_runtime_frame__', null);
            adapter.drain();

            expect(observed.map((entry) => entry.$1), [same(failure)]);
            expect(observed.single.$2.toString(), stack.toString());
            final reports = output.where(
              (line) => line.startsWith('Natively layout failed'),
            );
            expect(reports.single, contains('_LayoutFailureControl'));
            expect(reports.single, contains('_AppBarLayoutFailurePage'));
            expect(
              output.any((line) => line.contains('has no Dart layout node')),
              isFalse,
            );
            expect(attempts, 1);
            expect(session.engine.committedSnapshot, same(before));
          },
          output: output,
          errors: observed,
        );
      },
    );

    test(
      'unavailable layout context preserves the original diagnostic',
      () async {
        final bindings = _MockBindings();
        final adapter = _FakeAdapter();
        final output = <String>[];
        final observed = <(Object, StackTrace)>[];
        final failure = StateError('original layout failure');
        final stack = StackTrace.current;
        var contextUnavailable = false;
        var inspectionFailures = 0;
        setBootstrapTestOverrides(bindings: bindings, adapter: adapter);

        await _exerciseDiagnostics(
          () async {
            runApp(_LayoutFailureControl(() {}));
            adapter.drain();
            runApp(
              _LayoutFailureControl(
                () {
                  contextUnavailable = true;
                  Error.throwWithStackTrace(failure, stack);
                },
                inspectLayout: () {
                  if (contextUnavailable) {
                    inspectionFailures++;
                    throw StateError('layout context unavailable');
                  }
                },
              ),
            );
            try {
              adapter.drain();
            } finally {
              contextUnavailable = false;
            }

            expect(inspectionFailures, 1);
            expect(observed.single.$1, same(failure));
            expect(observed.single.$2.toString(), stack.toString());
            final report = output.singleWhere(
              (line) => line.startsWith('Natively layout failed'),
            );
            expect(report, contains('original layout failure'));
            expect(report, contains('Layout node: _FailingLayoutNode'));
            expect(
              output.any((line) => line.contains('layout context unavailable')),
              isFalse,
            );
          },
          output: output,
          errors: observed,
        );
      },
    );

    test(
      'native callback and independent asynchronous errors keep their respective owners',
      () async {
        final bindings = _MockBindings();
        final adapter = _FakeAdapter();
        final output = <String>[];
        final errors = <(Object, StackTrace)>[];
        final uncaught = <(Object, StackTrace)>[];
        final sync = StateError('synchronous application callback');
        final async = StateError('asynchronous application callback');
        final unrelated = StateError(
          'independently scheduled application future',
        );
        var presses = 0;
        setBootstrapTestOverrides(bindings: bindings, adapter: adapter);

        await _exerciseDiagnostics(
          () async {
            runApp(
              _ButtonProbe(
                onPressed: () {
                  presses++;
                  if (presses == 1) throw sync;
                  unawaited(Future<void>.microtask(() => throw async));
                },
              ),
            );
            adapter.drain();
            bindings.dispatchNativeEvent(1, 'onPressed', null);
            bindings.dispatchNativeEvent(1, 'onPressed', null);
            unawaited(Future<void>.microtask(() => throw unrelated));
            adapter.drain();
            await Future<void>.delayed(Duration.zero);

            expect(presses, 2);
            expect(errors.map((entry) => entry.$1), [sync]);
            expect(uncaught.map((entry) => entry.$1), [async, unrelated]);
            final diagnostic = output.singleWhere(
              (line) => line.startsWith('Natively native event'),
            );
            expect(diagnostic, contains('"onPressed"'));
            expect(
              diagnostic,
              contains('FixedActionLeaf ← SizedBox ← _ButtonProbe'),
            );
            expect(diagnostic, contains('synchronous application callback'));
            expect(diagnostic, contains('bootstrap_test.dart'));
            expect(
              output.where((line) => line.contains('independently scheduled')),
              isEmpty,
            );
          },
          output: output,
          errors: errors,
          uncaught: uncaught,
        );
      },
    );

    test(
      'native event still reports its original cause when widget type is unavailable',
      () async {
        final bindings = _MockBindings();
        final adapter = _FakeAdapter();
        final output = <String>[];
        final errors = <(Object, StackTrace)>[];
        final error = StateError('original native callback failure');
        final stack = StackTrace.current;
        var typeUnavailable = false;
        setBootstrapTestOverrides(bindings: bindings, adapter: adapter);

        await _exerciseDiagnostics(
          () async {
            runApp(
              _DiagnosticTypeButton(
                () => typeUnavailable,
                onPressed: () {
                  typeUnavailable = true;
                  Error.throwWithStackTrace(error, stack);
                },
              ),
            );
            adapter.drain();
            try {
              bindings.dispatchNativeEvent(1, 'onPressed', null);
            } finally {
              typeUnavailable = false;
            }

            expect(errors.single.$1, same(error));
            expect(errors.single.$2.toString(), stack.toString());
            final report = output.singleWhere(
              (line) => line.startsWith('Natively native event'),
            );
            expect(report, contains('"onPressed" for node 1'));
            expect(report, contains('original native callback failure'));
            expect(report, contains('Widget ancestry: Widget'));
          },
          output: output,
          errors: errors,
        );
      },
    );

    test(
      'scheduled native commit failure is reported and preserves retry state',
      () async {
        final bindings = _MockBindings();
        final adapter = _FakeAdapter();
        final output = <String>[];
        final errors = <(Object, StackTrace)>[];
        setBootstrapTestOverrides(bindings: bindings, adapter: adapter);

        await _exerciseDiagnostics(
          () async {
            runApp(
              const DecoratedBox(
                decoration: BoxDecoration(color: Color(0xff112233)),
              ),
            );
            adapter.drain();
            final session = activeSessionForTesting!;
            final committed = session.engine.committedSnapshot;
            bindings.failCommit = true;
            runApp(
              const DecoratedBox(
                decoration: BoxDecoration(color: Color(0xff445566)),
              ),
            );
            adapter.drain();

            expect(session.engine.committedSnapshot, same(committed));
            expect(session.engine.hasPendingFailedCommit, isTrue);
            expect(adapter.scheduled, isEmpty);
            expect(
              errors.single.$1.toString(),
              contains('injected commit failure'),
            );
            expect(
              errors.single.$2.toString(),
              contains('bootstrap_test.dart'),
            );
            expect(
              output.where(
                (line) => line.startsWith('Natively native commit failed'),
              ),
              hasLength(1),
            );

            // A direct synchronous engine call still returns its error to its caller.
            expect(session.engine.flush, throwsStateError);
            expect(errors, hasLength(1));

            bindings.failCommit = false;
            session.runtimeSession.requestFlush();
            adapter.drain();
            expect(session.engine.hasPendingFailedCommit, isFalse);
            expect(session.engine.committedSnapshot, isNot(same(committed)));
          },
          output: output,
          errors: errors,
        );
      },
    );

    test(
      'framework-owned app link reports asynchronous policy failure once',
      () async {
        final output = <String>[];
        final errors = <(Object, StackTrace)>[];
        final failure = StateError('injected app link policy failure');

        await _exerciseDiagnostics(
          () async {
            final fixture = _MountedIngressFixture(
              Router(
                defaultLocation: '/',
                routes: [
                  NativeRoute<void>(
                    path: '/',
                    builder: (_, _) => const SizedBox(),
                  ),
                  NativeRoute<void>(
                    path: '/denied',
                    guard: (_) async => throw failure,
                    builder: (_, _) => const SizedBox(),
                  ),
                ],
              ),
            );
            await fixture.settleNext();
            final original = fixture.presentations.single;
            final delivery = NativeIngressDelivery(
              hostIncarnation: 1,
              sequence: 1,
              sessionEpoch: fixture.bindings.epoch,
              originalUri: 'https://example.test/app/denied',
            );
            fixture.ingress.deliver(delivery);
            await fixture.pump();

            expect(fixture.ingress.acknowledged, [delivery]);
            expect(fixture.preparations, hasLength(1));
            expect(fixture.presentations.single, same(original));
            expect(errors, hasLength(1));
            expect(
              output.singleWhere(
                (line) => line.startsWith('Natively app link handling'),
              ),
              contains('injected app link policy failure'),
            );
          },
          output: output,
          errors: errors,
        );
      },
    );

    test('public Navigator scope, committed queries and typed results', () async {
      final bindings = _MockBindings();
      final adapter = _FakeAdapter();
      setBootstrapTestOverrides(bindings: bindings, adapter: adapter);
      late NavigatorState navigator;
      late BuildContext homeContext;
      final homeFocus = FocusNode();
      var staleHomePresses = 0;
      final home = _DisposalRoute<void>(
        settings: const RouteSettings(name: 'home', arguments: 17),
        builder: (context) {
          homeContext = context;
          return Column(
            children: [
              SizedBox(
                width: 200,
                height: 50,
                child: TextField(focusNode: homeFocus),
              ),
              SizedBox(
                width: 200,
                height: 50,
                child: FixedActionLeaf(
                  label: 'Home action',
                  onPressed: () => staleHomePresses++,
                ),
              ),
            ],
          );
        },
      );
      runApp(
        Navigator(
          onGenerateInitialRoutes: (state, name) {
            navigator = state;
            expect(name, '/');
            expect(Navigator.of(state.context), same(state));
            return [home];
          },
        ),
      );
      Future<void> pump() async {
        await Future<void>.delayed(Duration.zero);
        adapter.drain();
      }

      List<NativeNavigationCommand> commands() => bindings.batches
          .expand((batch) => batch.mutations)
          .whereType<NavigationMutation>()
          .map((mutation) => mutation.command)
          .toList();
      void event(NativeNavigationEvent value) {
        bindings.dispatchNativeEvent(
          value.identity.navigatorId,
          'navigation',
          NativeNavigationCodec.encodeEvent(value),
        );
        adapter.drain();
      }

      Future<NativeNavigationPresentation> measurePush() async {
        await pump();
        final prepare = commands().lastWhere(
          (c) => c.action == NativeNavigationAction.prepare,
        );
        final incoming = prepare.edits.single.incoming!;
        event(
          NativeNavigationEvent.metrics(
            prepare.identity,
            incoming.presentationId,
            1,
            const NativeEnvironmentSnapshot(
              logicalWidth: 300,
              logicalHeight: 600,
              devicePixelRatio: 2,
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
            ),
          ),
        );
        return incoming;
      }

      void settle(List<NativeNavigationPresentation> actual) {
        final begin = commands().lastWhere(
          (c) => c.action == NativeNavigationAction.begin,
        );
        event(NativeNavigationEvent.began(begin.identity));
        final settlement = NativeNavigationEvent.settled(
          begin.identity,
          NavigationOutcome.committed,
          begin.identity.baseRevision + 1,
          0,
          actual,
        );
        event(settlement);
        event(settlement); // Duplicate ingress cannot duplicate lifecycle.
      }

      void release(List<int> exits) {
        final ack = commands().lastWhere(
          (c) => c.action == NativeNavigationAction.acknowledgeSettlement,
        );
        event(NativeNavigationEvent.released(ack.identity, exits));
      }

      adapter.drain();
      expect(home.isActive, isFalse);
      expect(navigator.canPop(), isFalse);
      final first = await measurePush();
      expect(Navigator.of(homeContext), same(navigator));
      expect(Navigator.of(homeContext, rootNavigator: true), same(navigator));
      expect(home.isActive, isFalse);
      settle([first]);
      release([]);
      await pump();
      expect(home.isCurrent, isTrue);
      expect(home.isFirst, isTrue);
      expect(home.settings.arguments, 17);
      final homeButtonNode = bindings.batches
          .expand((batch) => batch.mutations)
          .whereType<CreateNodeMutation>()
          .firstWhere((mutation) => mutation.viewType.value == 'UIButton')
          .id
          .value;
      homeFocus.requestFocus();
      expect(homeFocus.hasFocus, isTrue);
      final detail = _DisposalRoute<String>(builder: (_) => const SizedBox());
      final result = Navigator.push<String>(homeContext, detail);
      expect(result, same(detail.popped));
      final repeatedDetail = _DisposalRoute<String>(
        builder: (_) => const SizedBox(),
      );
      expect(Navigator.push<String>(homeContext, repeatedDetail), same(result));
      expect(repeatedDetail.isActive, isFalse);
      var resultCount = 0;
      final resultObserved = result.then((_) => resultCount++);
      final second = await measurePush();
      bindings.dispatchNativeEvent(homeButtonNode, 'onPressed', null);
      expect(
        staleHomePresses,
        0,
        reason:
            'A source route with a push in progress cannot accept another action',
      );
      expect(home.nextChanges, [null]);
      expect(detail.nextChanges, isEmpty);
      expect(homeFocus.hasFocus, isTrue);
      expect(navigator.canPop(), isFalse);
      expect(detail.isActive, isFalse);
      expect(home.isCurrent, isTrue);
      settle([first, second]);
      bindings.dispatchNativeEvent(homeButtonNode, 'onPressed', null);
      expect(
        staleHomePresses,
        0,
        reason: 'A settled route cannot deliver a queued stale native action',
      );
      release([]);
      await pump();
      expect(Navigator.canPop(homeContext), isTrue);
      expect(detail.isCurrent, isTrue);
      expect(detail.hasActiveRouteBelow, isTrue);
      expect(home.nextChanges, [null, detail]);
      expect(homeFocus.hasFocus, isFalse);
      homeFocus.requestFocus();
      expect(homeFocus.hasFocus, isFalse);
      expect(detail.nextChanges, [null]);
      expect(home.isCurrent, isFalse);
      final pushed = commands()
          .lastWhere(
            (c) => c.action == NativeNavigationAction.acknowledgeSettlement,
          )
          .identity;
      final cancelled = NavigationTransactionIdentity(
        pushed.epoch,
        pushed.navigatorId,
        2,
        pushed.baseRevision + 1,
      );
      event(
        NativeNavigationEvent.start(
          cancelled,
          second.lifetimeId,
          second.presentationId,
        ),
      );
      expect(detail.isCurrent, isTrue);
      event(
        NativeNavigationEvent.settled(
          cancelled,
          NavigationOutcome.cancelled,
          cancelled.baseRevision,
          0,
          [first, second],
        ),
      );
      release([]);
      await pump();
      expect(detail.disposalCount, 0);
      expect(detail.navigator, same(navigator));
      expect(detail.isCurrent, isTrue);
      expect(resultCount, 0);
      expect(home.poppedNext, isEmpty);
      expect(home.nextChanges, [null, detail]);
      expect(() => navigator.push(detail), throwsStateError);
      final before = commands().length;
      expect(() => navigator.pop<int>(42), throwsArgumentError);
      await pump();
      expect(commands().length, before);
      Navigator.pop<String>(homeContext, 'done');
      await pump();
      expect(detail.isCurrent, isTrue);
      settle([first]);
      await pump();
      expect(await result, 'done');
      expect(home.poppedNext, [detail]);
      expect(home.nextChanges, [null, detail]);
      await resultObserved;
      expect(detail.isActive, isFalse);
      expect(
        detail.navigator,
        same(navigator),
      ); // Native release still pending.
      expect(detail.disposalCount, 0);
      release([second.presentationId]);
      await pump();
      expect(detail.disposalCount, 1);
      expect(detail.ownerAtDisposal, same(navigator));
      release([second.presentationId]);
      await pump();
      expect(detail.disposalCount, 1);
      expect(detail.navigator, isNull);
      expect(home.isCurrent, isTrue);
      expect(resultCount, 1);
      expect(navigator.canPop(), isFalse);

      final failed = _DisposalRoute<String>(builder: (_) => const SizedBox());
      final failedResult = navigator.push(failed);
      final failureObserved = expectLater(
        failedResult,
        throwsA(isA<NavigationFailure>()),
      );
      final staged = await measurePush();
      final failedBegin = commands().lastWhere(
        (c) => c.action == NativeNavigationAction.begin,
      );
      event(NativeNavigationEvent.began(failedBegin.identity));
      event(
        NativeNavigationEvent.settled(
          failedBegin.identity,
          NavigationOutcome.rolledBack,
          failedBegin.identity.baseRevision,
          -1,
          [first],
        ),
      );
      await pump();
      await failureObserved;
      expect(failed.disposalCount, 0);
      expect(failed.navigator, same(navigator));
      expect(home.isCurrent, isTrue);
      release([staged.presentationId]);
      await pump();
      expect(failed.disposalCount, 1);
      expect(failed.ownerAtDisposal, same(navigator));
      expect(failed.navigator, isNull);
      bindings.dispatchNativeEvent(homeButtonNode, 'onPressed', null);
      expect(
        staleHomePresses,
        1,
        reason: 'The retained route accepts actions after rollback releases',
      );
      release([staged.presentationId]);
      await pump();
      expect(failed.disposalCount, 1);

      final exiting = _DisposalRoute<String>(builder: (_) => const SizedBox());
      final exitingResult = navigator.push(exiting);
      final exitingPresentation = await measurePush();
      settle([first, exitingPresentation]);
      release([]);
      await pump();
      final reentrant = _DisposalRoute<String>(
        builder: (_) => const SizedBox(),
      );
      late Future<String?> reentrantResult;
      var revealCount = 0;
      home.onReveal = () {
        revealCount++;
        expect(home.isCurrent, isTrue);
        expect(exiting.isActive, isFalse);
        expect(exiting.disposalCount, 0);
        reentrantResult = navigator.push(reentrant);
      };
      navigator.pop('revealed');
      await pump();
      final preparesBeforeReveal = commands()
          .where((c) => c.action == NativeNavigationAction.prepare)
          .length;
      settle([first]);
      await pump();
      expect(await exitingResult, 'revealed');
      expect(revealCount, 1);
      expect(reentrant.isActive, isFalse);
      expect(home.isCurrent, isTrue);
      expect(
        commands()
            .where((c) => c.action == NativeNavigationAction.prepare)
            .length,
        preparesBeforeReveal + 1,
      );
      expect(exiting.disposalCount, 0);
      release([exitingPresentation.presentationId]);
      final reentrantPresentation = await measurePush();
      expect(exiting.disposalCount, 1);
      final reentrantPrepare = commands().lastWhere(
        (c) => c.action == NativeNavigationAction.prepare,
      );
      final lastAck = commands().lastWhere(
        (c) => c.action == NativeNavigationAction.acknowledgeSettlement,
      );
      expect(
        reentrantPrepare.identity.baseRevision,
        lastAck.identity.baseRevision + 1,
      );
      settle([first, reentrantPresentation]);
      release([]);
      await pump();
      expect(reentrant.isCurrent, isTrue);
      home.onReveal = null;
      navigator.pop('finished');
      await pump();
      settle([first]);
      release([reentrantPresentation.presentationId]);
      await pump();
      expect(await reentrantResult, 'finished');
      expect(reentrant.disposalCount, 1);
    });

    test(
      'mounted navigation first route and push/pop use application runtime',
      () async {
        final bindings = _MockBindings();
        final adapter = _FakeAdapter();
        setBootstrapTestOverrides(bindings: bindings, adapter: adapter);
        late NavigationTransactions nav;
        final diagnostics = <String>[];
        var builds = 0;
        runApp(
          NavigationMountedHost(
            onMounted: (value) => nav = value,
            diagnostic: diagnostics.add,
            content: (entry) {
              builds++;
              return const SizedBox(width: 40, height: 50);
            },
          ),
        );
        final session = activeSessionForTesting!;
        adapter.drain();
        Future<void> pump() async {
          await Future<void>.delayed(Duration.zero);
          adapter.drain();
        }

        void event(NativeNavigationEvent value) {
          bindings.dispatchNativeEvent(
            nav.navigatorId,
            'navigation',
            NativeNavigationCodec.encodeEvent(value),
          );
          adapter.drain();
        }

        List<NativeNavigationCommand> commands() => bindings.batches
            .expand((batch) => batch.mutations)
            .whereType<NavigationMutation>()
            .map((mutation) => mutation.command)
            .toList();
        final roots = <int, int>{};
        void prepareContent() {
          final tx = nav.active!;
          final prepare = commands().lastWhere(
            (command) => command.action == NativeNavigationAction.prepare,
          );
          expect(prepare.identity, tx.identity);
          for (final edit in prepare.edits) {
            final presentation = edit.incoming;
            if (presentation != null) {
              roots[presentation.presentationId] = presentation.rootNodeId;
            }
          }
          for (final id in tx.incomingPresentationIds) {
            event(
              NativeNavigationEvent.metrics(
                tx.identity,
                id,
                1,
                const NativeEnvironmentSnapshot(
                  logicalWidth: 300,
                  logicalHeight: 600,
                  devicePixelRatio: 2,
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
                ),
              ),
            );
          }
          expect(commands().last.action, NativeNavigationAction.begin);
          event(NativeNavigationEvent.began(tx.identity));
        }

        NavigationTransaction settle() {
          final tx = nav.active!;
          event(
            NativeNavigationEvent.settled(
              tx.identity,
              NavigationOutcome.committed,
              nav.revision + 1,
              0,
              [
                for (final entry in tx.desired)
                  NativeNavigationPresentation(
                    lifetimeId: entry.lifetimeId,
                    presentationId: entry.presentationId,
                    rootNodeId: roots[entry.presentationId]!,
                    presenterId: 0,
                    kind: NavigationPresentation.page,
                  ),
              ],
            ),
          );
          expect(
            commands().last.action,
            NativeNavigationAction.acknowledgeSettlement,
          );
          return tx;
        }

        void release(NavigationTransaction tx) {
          event(
            NativeNavigationEvent.released(
              tx.identity,
              tx.releasePresentationIds,
            ),
          );
        }

        NavigationRouteSpec<String> route(String name) =>
            NavigationRouteSpec<String>(
              key: ValueKey(name),
              compatibility: String,
              presentation: NavigationPresentation.page,
            );
        final first = nav.push(route('home'));
        await pump();
        expect(builds, 0);
        expect(nav.committed, isEmpty);
        expect(session.engine.committedSnapshot.presentationRootIds.length, 1);
        prepareContent();
        expect(builds, 1);
        expect(nav.committed, isEmpty);
        release(settle());
        await first.committed;
        final homeRoot = roots[nav.committed.single.presentationId]!;
        final second = nav.push(route('details'));
        await pump();
        expect(nav.committed.length, 1);
        prepareContent();
        release(settle());
        await second.committed;
        expect(nav.committed.length, 2);
        expect(builds, 2);
        final popped = nav.pop('done');
        await pump();
        prepareContent();
        final removal = settle();
        expect(nav.committed.length, 1);
        expect(session.engine.committedSnapshot.presentationRootIds.length, 2);
        release(removal);
        await popped;
        expect(await second.result, 'done');
        await pump();
        expect(session.engine.committedSnapshot.presentationRootIds, [
          NativeNodeId(homeRoot),
        ]);
        expect(builds, 2);
        expect(diagnostics, isEmpty);
      },
    );

    test('native reset precedes Element disposal on session close', () {
      final bindings = _MockBindings();
      final adapter = _FakeAdapter();
      setBootstrapTestOverrides(bindings: bindings, adapter: adapter);
      runApp(const SizedBox());
      adapter.drain();
      final session = activeSessionForTesting!;
      final root = session.rootElement;
      var observedReset = false;
      bindings.onReset = () {
        observedReset = true;
        expect(bindings.dispatcherRegistered, isFalse);
        expect(root.mounted, isTrue);
        expect(session.engine.committedSnapshot.isEmpty, isFalse);
      };
      session.close();
      expect(observedReset, isTrue);
      expect(root.mounted, isFalse);
      expect(session.engine.committedSnapshot.isEmpty, isTrue);
      expect(activeSessionForTesting, isNull);
      session.close();
      expect(bindings.resetCount, 2);
      bindings.onReset = null;
    });

    test('failed native reset retains old tree until retry before new app', () {
      final bindings = _MockBindings();
      final adapter = _FakeAdapter();
      final errors = <Object>[];
      setBootstrapTestOverrides(bindings: bindings, adapter: adapter);
      setFrameworkErrorObserver((details) => errors.add(details.exception));
      runApp(
        const DecoratedBox(decoration: BoxDecoration(color: Color(0xff112233))),
      );
      adapter.drain();
      bindings.failReset = true;
      adapter.restartHook!();
      final session = activeSessionForTesting!;
      final root = session.rootElement;
      expect(errors.single, isStateError);
      expect(root.mounted, isTrue);
      expect(session.engine.committedSnapshot.isEmpty, isFalse);
      expect(bindings.dispatcherRegistered, isFalse);
      expect(activeSessionForTesting, same(session));
      final commits = bindings.applyCount;
      adapter.drain();
      expect(bindings.applyCount, commits);
      expect(
        () => runApp(const _TestWidget(title: 'Too early')),
        throwsStateError,
      );
      expect(root.mounted, isTrue);
      expect(bindings.applyCount, commits);
      bindings.failReset = false;
      runApp(
        const DecoratedBox(decoration: BoxDecoration(color: Color(0xff445566))),
      );
      expect(root.mounted, isFalse);
      expect(session.engine.committedSnapshot.isEmpty, isTrue);
      expect(activeSessionForTesting, isNot(same(session)));
    });

    for (final unavailable in [true, false]) {
      test(
        'reset requires fresh epoch before disposal (unavailable=$unavailable)',
        () {
          final bindings = _MockBindings();
          final adapter = _FakeAdapter();
          setBootstrapTestOverrides(bindings: bindings, adapter: adapter);
          runApp(const SizedBox());
          adapter.drain();
          final session = activeSessionForTesting!;
          final root = session.rootElement;
          bindings.unavailableEpoch = unavailable;
          bindings.retainEpochOnReset = !unavailable;
          expect(session.close, throwsStateError);
          expect(root.mounted, isTrue);
          expect(session.engine.committedSnapshot.isEmpty, isFalse);
          expect(activeSessionForTesting, same(session));
          bindings.unavailableEpoch = false;
          bindings.retainEpochOnReset = false;
          session.close();
          expect(root.mounted, isFalse);
          expect(activeSessionForTesting, isNull);
        },
      );
    }

    test('hot restart clears session and resets host', () {
      final mockBindings = _MockBindings();
      final fakeAdapter = _FakeAdapter();

      setBootstrapTestOverrides(bindings: mockBindings, adapter: fakeAdapter);

      runApp(const _TestWidget(title: 'First'));
      expect(activeSessionForTesting, isNotNull);
      final oldRoot = activeSessionForTesting!.rootElement;
      expect(oldRoot.navigationSessionEpoch, 41);

      // Trigger hot restart listener.
      expect(fakeAdapter.restartHook, isNotNull);
      fakeAdapter.restartHook!();

      expect(activeSessionForTesting, isNull);
      expect(mockBindings.resetCount, 2); // 1 initial + 1 on restart
      runApp(const _TestWidget(title: 'New session'));
      expect(activeSessionForTesting!.rootElement.navigationSessionEpoch, 43);
      expect(identical(activeSessionForTesting!.rootElement, oldRoot), isFalse);
    });

    test('hot restart supersedes a pending scoped Navigator release', () async {
      final bindings = _MockBindings();
      final adapter = _FakeAdapter();
      setBootstrapTestOverrides(bindings: bindings, adapter: adapter);
      final oldRoute = _DisposalRoute<void>(builder: (_) => const SizedBox());
      runApp(Navigator(onGenerateInitialRoutes: (_, _) => [oldRoute]));

      Future<void> pump() async {
        adapter.drain();
        await Future<void>.delayed(Duration.zero);
        adapter.drain();
      }

      List<NativeNavigationCommand> commands() => bindings.batches
          .expand((batch) => batch.mutations)
          .whereType<NavigationMutation>()
          .map((mutation) => mutation.command)
          .toList();

      void deliver(NativeNavigationEvent event) {
        bindings.dispatchNativeEvent(
          event.identity.navigatorId,
          'navigation',
          NativeNavigationCodec.encodeEvent(event),
        );
        adapter.drain();
      }

      await pump();
      final prepare = commands().lastWhere(
        (command) => command.action == NativeNavigationAction.prepare,
      );
      final incoming = prepare.edits.single.incoming!;
      deliver(
        NativeNavigationEvent.metrics(
          prepare.identity,
          incoming.presentationId,
          1,
          bindings.testEnvironment!,
        ),
      );
      final begin = commands().lastWhere(
        (command) => command.action == NativeNavigationAction.begin,
      );
      deliver(NativeNavigationEvent.began(begin.identity));
      deliver(
        NativeNavigationEvent.settled(
          begin.identity,
          NavigationOutcome.committed,
          1,
          0,
          [incoming],
        ),
      );
      deliver(NativeNavigationEvent.released(begin.identity, const []));
      await pump();
      expect(oldRoute.isActive, isTrue);

      final oldSession = activeSessionForTesting!;
      runApp(const SizedBox());
      await pump();
      final retirement = commands().lastWhere(
        (command) => command.action == NativeNavigationAction.retireNavigator,
      );
      expect(oldRoute.isActive, isFalse);
      expect(oldRoute.disposalCount, 0);
      expect(
        oldSession.engine.committedSnapshot[NativeNodeId(
          retirement.identity.navigatorId,
        )],
        isNotNull,
      );

      adapter.restartHook!();
      expect(bindings.dispatcherRegistered, isFalse);
      expect(oldSession.rootElement.mounted, isFalse);
      expect(oldRoute.disposalCount, 1);

      final newRoute = _DisposalRoute<void>(builder: (_) => const SizedBox());
      runApp(Navigator(onGenerateInitialRoutes: (_, _) => [newRoute]));
      await pump();
      final newSession = activeSessionForTesting!;
      final newPrepare = commands().lastWhere(
        (command) => command.action == NativeNavigationAction.prepare,
      );
      expect(newSession, isNot(same(oldSession)));
      expect(newPrepare.identity.epoch, isNot(retirement.identity.epoch));
      deliver(
        NativeNavigationEvent.navigatorReleased(retirement.identity, const []),
      );
      expect(newSession.rootElement.mounted, isTrue);
      expect(oldRoute.disposalCount, 1);
      expect(newRoute.disposalCount, 0);
      expect(
        commands().where(
          (command) =>
              command.action == NativeNavigationAction.retireNavigator &&
              command.identity.epoch == newPrepare.identity.epoch,
        ),
        isEmpty,
      );

      final newIncoming = newPrepare.edits.single.incoming!;
      deliver(
        NativeNavigationEvent.metrics(
          newPrepare.identity,
          newIncoming.presentationId,
          1,
          bindings.testEnvironment!,
        ),
      );
      final newBegin = commands().lastWhere(
        (command) => command.action == NativeNavigationAction.begin,
      );
      deliver(NativeNavigationEvent.began(newBegin.identity));
      deliver(
        NativeNavigationEvent.settled(
          newBegin.identity,
          NavigationOutcome.committed,
          1,
          0,
          [newIncoming],
        ),
      );
      deliver(NativeNavigationEvent.released(newBegin.identity, const []));
      await pump();
      expect(newRoute.isActive, isTrue);
      expect(newRoute.disposalCount, 0);
    });

    test('hot reload (reassemble) triggers framework rebuild and flush', () {
      final mockBindings = _MockBindings();
      final fakeAdapter = _FakeAdapter();

      setBootstrapTestOverrides(bindings: mockBindings, adapter: fakeAdapter);

      _dynamicTitle = 'Initial';
      runApp(const _ReloadableWidget());
      fakeAdapter.drain();
      expect(mockBindings.applyCount, 1);
      final root = activeSessionForTesting!.rootElement;
      expect(root.navigationSessionEpoch, 41);

      // Simulate code change on reload.
      _dynamicTitle = 'UpdatedAfterReload';

      // Trigger reassemble hook.
      expect(fakeAdapter.reassembleHook, isNotNull);
      fakeAdapter.reassembleHook!();

      fakeAdapter.drain();
      expect(mockBindings.applyCount, 2);
      runApp(const _TestWidget(title: 'Updated configuration'));
      activeSessionForTesting!.updateEnvironment(
        const MediaQueryData(size: Size(400, 800)),
        TextDirection.ltr,
      );
      expect(identical(activeSessionForTesting!.rootElement, root), isTrue);
      expect(root.navigationSessionEpoch, 41);
      expect(mockBindings.resetCount, 1);
    });

    test(
      'native node readiness follows successful application root mounting',
      () {
        final bindings = _MockBindings();
        final adapter = _FakeAdapter();
        setBootstrapTestOverrides(bindings: bindings, adapter: adapter);
        var ready = 0;
        runApp(
          _MountObservedControl(() {
            expect(bindings.applyCount, 1);
            expect(bindings.mountCount, 1);
            ready++;
          }),
        );
        expect(ready, 0);
        adapter.drain();
        expect(ready, 1);
      },
    );

    test('failed application mount never notifies native node readiness', () {
      final bindings = _MockBindings()..failMount = true;
      final adapter = _FakeAdapter();
      setBootstrapTestOverrides(bindings: bindings, adapter: adapter);
      final failures = <FrameworkErrorDetails>[];
      setFrameworkErrorObserver(failures.add);
      var ready = 0;
      runApp(_MountObservedControl(() => ready++));
      adapter.drain();
      expect(bindings.mountCount, 1);
      expect(ready, 0);
      expect(failures.single.operation, 'native content root attachment');
      expect(activeSessionForTesting!.isClosed, isFalse);
    });

    test(
      'unavailable native epoch fails before tree mounting or callback registration',
      () {
        final bindings = _MockBindings()..unavailableEpoch = true;
        setBootstrapTestOverrides(bindings: bindings, adapter: _FakeAdapter());
        expect(
          () => runApp(const _TestWidget(title: 'No epoch')),
          throwsStateError,
        );
        expect(bindings.resetCount, 1);
        expect(bindings.applyCount, 0);
        expect(bindings.mountCount, 0);
        expect(bindings.dispatcherRegistered, isFalse);
        expect(activeSessionForTesting, isNull);
      },
    );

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

    test(
      'rejects an older ABI v4 host without retirement capability before reset',
      () {
        final mockBindings = _MockBindings()..scopedRetirementSupported = false;
        setBootstrapTestOverrides(
          bindings: mockBindings,
          adapter: _FakeAdapter(),
        );

        expect(
          () => runApp(const _TestWidget(title: 'Fail')),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              contains('lacks scoped Navigator retirement support'),
            ),
          ),
        );
        expect(mockBindings.resetCount, 0);
        expect(mockBindings.applyCount, 0);
      },
    );

    test('rejects a host without zero-edit navigation before reset', () {
      final mockBindings = _MockBindings()..zeroEditNavigationSupported = false;
      setBootstrapTestOverrides(
        bindings: mockBindings,
        adapter: _FakeAdapter(),
      );

      expect(
        () => runApp(const _TestWidget(title: 'Fail')),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('lacks zero-edit navigation transaction support'),
          ),
        ),
      );
      expect(mockBindings.resetCount, 0);
      expect(mockBindings.applyCount, 0);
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
      'theme root v3 events, reload retention and fresh restart sampling',
      () {
        NativeEnvironmentSnapshot environment(
          int brightness, {
          bool contrast = false,
          bool motion = false,
        }) => NativeEnvironmentSnapshot(
          logicalWidth: 393,
          logicalHeight: 852,
          devicePixelRatio: 3,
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
          platformBrightness: brightness,
          highContrast: contrast,
          disableAnimations: motion,
          appearanceAvailability: 7,
          hasAppearanceObservations: true,
        );
        final bindings = _MockBindings()..testEnvironment = environment(1);
        final adapter = _FakeAdapter();
        setBootstrapTestOverrides(bindings: bindings, adapter: adapter);
        _reloadThemeColor = Colors.black;
        runApp(const _ReloadableTheme());
        adapter.drain();
        final session = activeSessionForTesting!;
        final state = _themeState;
        final root = session.rootElement;
        final initialNativeIds = bindings.batches.first.mutations
            .whereType<CreateNodeMutation>()
            .map((m) => m.id)
            .toList();
        expect(_observedThemeBrightness, Brightness.light);
        bindings.dispatchNativeEvent(
          0,
          '__natively_environment__',
          NativeEnvironmentCodec.encodeRoot(
            environment(0, contrast: true, motion: true),
          ),
        );
        adapter.drain();
        expect(_observedThemeBrightness, Brightness.dark);
        expect(_observedThemeContrast, isTrue);
        expect(_observedThemeMotion, isTrue);
        bindings.dispatchNativeEvent(
          0,
          '__natively_environment__',
          NativeEnvironmentCodec.encodeRoot(environment(1)),
        );
        adapter.drain();
        expect(_observedThemeBrightness, Brightness.light);
        final beforeReload = bindings.batches.length;
        _reloadThemeColor = Colors.blue;
        adapter.reassembleHook!();
        adapter.drain();
        expect(identical(_themeState, state), isTrue);
        expect(identical(session.rootElement, root), isTrue);
        final reload = bindings.batches
            .skip(beforeReload)
            .expand((batch) => batch.mutations)
            .toList();
        expect(reload.whereType<CreateNodeMutation>(), isEmpty);
        expect(reload.whereType<DeleteNodeMutation>(), isEmpty);
        expect(reload.whereType<SetFrameMutation>(), isEmpty);
        expect(
          reload.whereType<SetPropertyMutation>().any(
            (m) => m.name == 'backgroundColor',
          ),
          isTrue,
        );
        expect(
          bindings.batches
              .expand((batch) => batch.mutations)
              .whereType<CreateNodeMutation>()
              .map((m) => m.id),
          initialNativeIds,
        );
        bindings.testEnvironment = environment(0, motion: true);
        adapter.restartHook!();
        expect(activeSessionForTesting, isNull);
        expect(bindings.resetCount, 2);
        runApp(const _ReloadableTheme());
        adapter.drain();
        expect(identical(_themeState, state), isFalse);
        expect(identical(activeSessionForTesting, session), isFalse);
        expect(_observedThemeBrightness, Brightness.dark);
        expect(_observedThemeContrast, isFalse);
        expect(_observedThemeMotion, isTrue);
      },
    );

    test(
      'initial environment snapshot configures MediaQuery and the first frame',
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
        fakeAdapter.drain();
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
        final encoded = NativeEnvironmentCodec.encodeRoot(updatedSnapshot);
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
        fakeAdapter.drain();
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
        fakeAdapter.drain();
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
        final encoded = NativeEnvironmentCodec.encodeRoot(resizedSnapshot);
        mockBindings.dispatchNativeEvent(
          0,
          '__natively_environment__',
          encoded,
        );

        final initialRoot = session.rootElement;
        fakeAdapter.drain();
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
          NativeEnvironmentCodec.encodeRoot(landscapeSnapshot),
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

    test('malformed environment transport reports without mutating state', () {
      final mockBindings = _MockBindings();
      final fakeAdapter = _FakeAdapter();
      final reports = <FrameworkErrorDetails>[];
      setFrameworkErrorObserver(reports.add);
      addTearDown(() => setFrameworkErrorObserver(null));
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
      final badMagic = Uint8List(NativeEnvironmentCodec.rootPacketSize);
      badMagic[0] = 0xFF;
      mockBindings.dispatchNativeEvent(0, '__natively_environment__', badMagic);
      expect(session.currentMediaQueryData, initialData);
      expect(reports, hasLength(2));
      for (final report in reports) {
        expect(report.exception, isA<FormatException>());
        expect(report.stack.toString(), contains('environment_wire.dart'));
        expect(report.operation, contains('__natively_environment__'));
      }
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
