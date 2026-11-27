import 'environment.dart';
import 'sheet_options.dart';

abstract class _NavigationValue {
  const _NavigationValue();
  List<Object?> get _fields;
  @override
  bool operator ==(Object other) {
    if (other.runtimeType != runtimeType || other is! _NavigationValue) {
      return false;
    }
    final a = _fields, b = other._fields;
    return a.length == b.length &&
        List.generate(a.length, (i) => a[i] == b[i]).every((equal) => equal);
  }

  @override
  int get hashCode => Object.hashAll([runtimeType, ..._fields]);
}

/// Shared identity for logical transactions and their native projection.
final class NavigationTransactionIdentity extends _NavigationValue {
  const NavigationTransactionIdentity(
    this.epoch,
    this.navigatorId,
    this.transactionId,
    this.baseRevision,
  );
  final int epoch, navigatorId, transactionId, baseRevision;
  @override
  List<Object?> get _fields => [
    epoch,
    navigatorId,
    transactionId,
    baseRevision,
  ];
}

/// Stable platform presentation category; independent of creation options.
enum NavigationPresentationKind {
  /// A page in the native navigation stack.
  page,

  /// A native full-screen modal over a page presenter.
  modal,

  /// A native modal sheet over a page presenter.
  sheet,
}

/// Immutable native presentation configuration.
final class NavigationPresentation extends _NavigationValue {
  const NavigationPresentation._(this.kind)
    : ios = null,
      android = null,
      stops = null,
      initialStop = null;

  /// Creates a native modal sheet with optional resting positions.
  ///
  /// Omit [stops] for the existing platform configuration and native defaults.
  /// With a list, [initialStop] chooses a position at opening. UIKit and
  /// Material own subsequent selection and dismissal.
  ///
  /// An explicit [IOSSheetOptions.detents] list or
  /// [AndroidSheetOptions.useSharedStops] set to false selects the
  /// corresponding platform's advanced geometry. Other native options such as
  /// dismissal can accompany the shared list.
  ///
  /// Each route snapshots this configuration. To change it, open a new
  /// route. iOS 15 maps custom stops to native large. Check host support
  /// with `Navigator.sheetStopSupportOf(context)`. See
  /// `docs/NATIVE_SHEETS.md` for the platform limits and examples.
  const NavigationPresentation.sheet({
    this.ios,
    this.android,
    this.stops,
    this.initialStop,
  }) : kind = NavigationPresentationKind.sheet;

  /// Native page presentation; the default for all route entry points.
  static const page = NavigationPresentation._(NavigationPresentationKind.page);

  /// Native full-screen modal presentation. Requires a page presenter.
  static const modal = NavigationPresentation._(
    NavigationPresentationKind.modal,
  );

  /// Presentation category, independent of platform creation options.
  final NavigationPresentationKind kind;

  /// Initial UIKit options; null preserves all native defaults.
  final IOSSheetOptions? ios;

  /// Initial Material Views options; null preserves all native defaults.
  final AndroidSheetOptions? android;

  /// The authored resting positions. The route snapshots the list on admission.
  /// Null leaves the existing native or platform-specific choices in control.
  final List<SheetStop>? stops;

  /// The opening position. It must occur in [stops].
  /// The native sheet controls subsequent selection.
  final SheetStop? initialStop;

  /// Whether this is a sheet, including configured sheets.
  bool get isSheet => kind == NavigationPresentationKind.sheet;

  /// Whether the sheet has shared stops or an explicit platform option.
  bool get hasOptions =>
      stops != null || !(ios?.isEmpty ?? true) || !(android?.isEmpty ?? true);

  @override
  List<Object?> get _fields => [
    kind,
    ios?.isEmpty == true ? null : ios,
    android?.isEmpty == true ? null : android,
    stops != null,
    initialStop,
    ...?stops,
  ];
}

/// Validates and snapshots the const-capable authored value at route admission.
NavigationPresentation snapshotNavigationPresentation(
  NavigationPresentation presentation,
) {
  final stops = presentation.stops;
  final initial = presentation.initialStop;
  final ios = presentation.ios;
  final android = presentation.android;

  if (stops == null) {
    if (initial != null || android?.useSharedStops == false) {
      throw ArgumentError('A shared opening stop or override requires stops.');
    }
    return presentation;
  }

  if (stops.isEmpty ||
      stops.length > 32 ||
      stops.toSet().length != stops.length) {
    throw ArgumentError('Provide 1–32 distinct sheet stops.');
  }
  if (initial != null && !stops.contains(initial)) {
    throw ArgumentError('initialStop must occur in stops.');
  }
  if (stops.contains(SheetStop.full) && stops.last != SheetStop.full) {
    throw ArgumentError('Put the full sheet stop last.');
  }
  if (stops.contains(SheetStop.content) &&
      (stops.first != SheetStop.content ||
          stops.any(
            (stop) => stop != SheetStop.content && stop != SheetStop.full,
          ))) {
    throw ArgumentError('Use content on its own or followed by full.');
  }
  for (final kind in [2, 3]) {
    double previous = 0;
    for (final stop in stops.where((stop) => stop.kind == kind)) {
      if (stop.value! <= previous) {
        throw ArgumentError('Stops of the same numeric kind must ascend.');
      }
      previous = stop.value!;
    }
  }
  if (ios?.initialDetent != null && ios?.detents == null) {
    throw ArgumentError(
      'An iOS initialDetent override requires an explicit detent list.',
    );
  }
  if (android != null &&
      android.useSharedStops &&
      (android.initialState != null ||
          android.fitToContents != null ||
          android.peekHeight != null ||
          android.halfExpandedRatio != null ||
          android.expandedOffset != null ||
          android.maxHeight != null ||
          android.skipCollapsed != null)) {
    throw ArgumentError(
      'Android native geometry and initialState require useSharedStops: false '
      'when shared stops are supplied.',
    );
  }
  return NavigationPresentation.sheet(
    ios: ios,
    android: android,
    stops: List.unmodifiable(stops),
    initialStop: initial,
  );
}

enum NavigationOutcome { committed, cancelled, rolledBack }

enum NativeNavigationAction {
  prepare,
  contentReady,
  begin,
  acknowledgeSettlement,
  queryStatus,
  retireNavigator,
  failPreparation,
}

enum NativeNavigationEditKind { remove, insert, replacePresentation }

enum NativeNavigationEventKind {
  interactionStart,
  metrics,
  began,
  settled,
  released,
  fault,
  status,
  navigatorReleased,
}

enum NativeNavigationPhase {
  preparing,
  begun,
  settled,
  released,
  unknown,
  retiring,
}

/// Registry ownership proof, independent of widget configuration and route keys.
final class NativeNavigationPresentation extends _NavigationValue {
  const NativeNavigationPresentation({
    required this.lifetimeId,
    required this.presentationId,
    required this.rootNodeId,
    required this.presenterId,
    required this.kind,
  });
  final int lifetimeId, presentationId, rootNodeId, presenterId;
  final NavigationPresentation kind;
  @override
  List<Object?> get _fields => [
    lifetimeId,
    presentationId,
    rootNodeId,
    presenterId,
    kind,
  ];
}

/// Indexed delta. Removal identifies the old lifetime/presentation; insertion
/// carries a descriptor; presentation replacement also identifies its old owner.
final class NativeNavigationEdit extends _NavigationValue {
  const NativeNavigationEdit.remove({
    required this.index,
    required this.lifetimeId,
    required this.presentationId,
  }) : kind = NativeNavigationEditKind.remove,
       incoming = null;
  const NativeNavigationEdit.insert({
    required this.index,
    required NativeNavigationPresentation presentation,
  }) : kind = NativeNavigationEditKind.insert,
       incoming = presentation,
       lifetimeId = 0,
       presentationId = 0;
  const NativeNavigationEdit.replacePresentation({
    required this.index,
    required this.presentationId,
    required NativeNavigationPresentation presentation,
  }) : kind = NativeNavigationEditKind.replacePresentation,
       incoming = presentation,
       lifetimeId = 0;
  final NativeNavigationEditKind kind;
  final int index, lifetimeId, presentationId;
  final NativeNavigationPresentation? incoming;
  @override
  List<Object?> get _fields => [
    kind,
    index,
    lifetimeId,
    presentationId,
    incoming,
  ];
}

/// Immutable canonical navigation command. Named factories constrain payload shape.
final class NativeNavigationCommand extends _NavigationValue {
  NativeNavigationCommand._(
    this.identity,
    this.action, {
    Iterable<NativeNavigationEdit> edits = const [],
    this.presentationId = 0,
    this.generation = 0,
    this.outcome,
    this.actualRevision = 0,
  }) : edits = List.unmodifiable(edits);
  factory NativeNavigationCommand.prepare(
    NavigationTransactionIdentity identity,
    Iterable<NativeNavigationEdit> edits,
  ) => NativeNavigationCommand._(
    identity,
    NativeNavigationAction.prepare,
    edits: edits,
  );
  factory NativeNavigationCommand.contentReady(
    NavigationTransactionIdentity identity,
    int presentationId,
    int generation,
  ) => NativeNavigationCommand._(
    identity,
    NativeNavigationAction.contentReady,
    presentationId: presentationId,
    generation: generation,
  );
  factory NativeNavigationCommand.failPreparation(
    NavigationTransactionIdentity identity,
    int presentationId,
    int generation,
  ) => NativeNavigationCommand._(
    identity,
    NativeNavigationAction.failPreparation,
    presentationId: presentationId,
    generation: generation,
  );
  factory NativeNavigationCommand.begin(
    NavigationTransactionIdentity identity,
  ) => NativeNavigationCommand._(identity, NativeNavigationAction.begin);
  factory NativeNavigationCommand.acknowledge(
    NavigationTransactionIdentity identity,
    NavigationOutcome outcome,
    int actualRevision,
  ) => NativeNavigationCommand._(
    identity,
    NativeNavigationAction.acknowledgeSettlement,
    outcome: outcome,
    actualRevision: actualRevision,
  );
  factory NativeNavigationCommand.query(
    NavigationTransactionIdentity identity,
  ) => NativeNavigationCommand._(identity, NativeNavigationAction.queryStatus);
  factory NativeNavigationCommand.retireNavigator(
    NavigationTransactionIdentity identity,
  ) => NativeNavigationCommand._(
    identity,
    NativeNavigationAction.retireNavigator,
  );
  final NavigationTransactionIdentity identity;
  final NativeNavigationAction action;
  final List<NativeNavigationEdit> edits;
  final int presentationId, generation, actualRevision;
  final NavigationOutcome? outcome;
  @override
  List<Object?> get _fields => [
    identity,
    action,
    ...edits,
    presentationId,
    generation,
    outcome,
    actualRevision,
  ];
}

/// Native observation, carried by the existing event dispatcher. No progress
/// payload exists: the platform retains interactive visual ownership.
final class NativeNavigationEvent extends _NavigationValue {
  NativeNavigationEvent._(
    this.identity,
    this.kind, {
    this.lifetimeId = 0,
    this.presentationId = 0,
    this.generation = 0,
    this.metrics,
    this.layoutOffer,
    this.outcome,
    this.actualRevision = 0,
    this.error = 0,
    Iterable<NativeNavigationPresentation> projection = const [],
    Iterable<int> released = const [],
    this.phase,
  }) : projection = List.unmodifiable(projection),
       released = List.unmodifiable(released);
  factory NativeNavigationEvent.start(
    NavigationTransactionIdentity id,
    int lifetime,
    int presentation,
  ) => NativeNavigationEvent._(
    id,
    NativeNavigationEventKind.interactionStart,
    lifetimeId: lifetime,
    presentationId: presentation,
  );
  factory NativeNavigationEvent.metrics(
    NavigationTransactionIdentity id,
    int presentation,
    int generation,
    NativeEnvironmentSnapshot metrics, {
    ({double width, double height})? layoutOffer,
  }) => NativeNavigationEvent._(
    id,
    NativeNavigationEventKind.metrics,
    presentationId: presentation,
    generation: generation,
    metrics: metrics,
    layoutOffer: layoutOffer,
  );
  factory NativeNavigationEvent.began(NavigationTransactionIdentity id) =>
      NativeNavigationEvent._(id, NativeNavigationEventKind.began);
  factory NativeNavigationEvent.settled(
    NavigationTransactionIdentity id,
    NavigationOutcome outcome,
    int revision,
    int error,
    Iterable<NativeNavigationPresentation> projection,
  ) => NativeNavigationEvent._(
    id,
    NativeNavigationEventKind.settled,
    outcome: outcome,
    actualRevision: revision,
    error: error,
    projection: projection,
  );
  factory NativeNavigationEvent.released(
    NavigationTransactionIdentity id,
    Iterable<int> presentations,
  ) => NativeNavigationEvent._(
    id,
    NativeNavigationEventKind.released,
    released: presentations,
  );
  factory NativeNavigationEvent.navigatorReleased(
    NavigationTransactionIdentity id,
    Iterable<int> presentations,
  ) => NativeNavigationEvent._(
    id,
    NativeNavigationEventKind.navigatorReleased,
    released: presentations,
  );
  factory NativeNavigationEvent.fault(
    NavigationTransactionIdentity id,
    int error,
  ) => NativeNavigationEvent._(
    id,
    NativeNavigationEventKind.fault,
    error: error,
  );
  factory NativeNavigationEvent.status(
    NavigationTransactionIdentity id,
    NativeNavigationPhase phase,
  ) => NativeNavigationEvent._(
    id,
    NativeNavigationEventKind.status,
    phase: phase,
  );
  final NavigationTransactionIdentity identity;
  final NativeNavigationEventKind kind;
  final int lifetimeId, presentationId, generation, actualRevision, error;
  final NativeEnvironmentSnapshot? metrics;
  final ({double width, double height})? layoutOffer;
  final NavigationOutcome? outcome;
  final List<NativeNavigationPresentation> projection;
  final List<int> released;
  final NativeNavigationPhase? phase;
  @override
  List<Object?> get _fields => [
    identity,
    kind,
    lifetimeId,
    presentationId,
    generation,
    actualRevision,
    error,
    metrics,
    layoutOffer,
    outcome,
    ...projection,
    ...released,
    phase,
  ];
}
