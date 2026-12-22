import 'package:natively_foundation/natively_foundation.dart'
    show
        Color,
        ColorDescription,
        ColorSnapshotService,
        ColorSpace,
        objectRuntimeType;
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'focus_node.dart';
import 'indexed_stack.dart';
import 'layout_element.dart';
import 'lazy_viewport.dart';
import 'navigation/activity.dart';
import 'navigation/navigation_shell.dart' show TabMountRecovery;
import 'navigation/navigator.dart';
import 'presentation_root.dart';
import 'primary_scroll.dart';
import 'scroll_visibility.dart';

typedef _QueuedMutation = ({
  NativeMutation mutation,
  bool Function()? isCurrent,
  void Function()? onSuccess,
  void Function()? onFailure,
  bool acknowledgesFailedDestination,
});

typedef _RefillFailureEvidence = ({
  NativePublicationIdentity? identity,
  int revision,
  List<Element> branches,
  String nativeRoots,
  String condition,
  Object? observed,
});

class _PublicationAdmission {
  _PublicationAdmission({
    required this.boundaryId,
    required this.oldRootId,
    required this.candidateRootId,
    required this.candidateBranch,
    this.removedSlotOwner,
    this.removedSlot,
    this.removalBaseline,
    this.removedWidgetAncestry,
  });

  final NativeNodeId boundaryId;
  final NativeNodeId oldRootId;
  NativeNodeId candidateRootId;
  Element? candidateBranch;

  // Provenance captured before ordinary reconciliation detaches the old child.
  // It authorizes only an unopened refill of that same live slot.
  final Element? removedSlotOwner;
  final Object? removedSlot;
  final NativeTreeSnapshot? removalBaseline;
  final String? removedWidgetAncestry;
  _RefillFailureEvidence? reportedRefillFailure;

  final Map<NativeNodeId, NativeNode> coupledBaselines = {};
  final Map<NativeNodeId, NativeNode> coupledTargets = {};

  // ADR-0026: unstaged ordinary entries revealed by a no-slot removal.
  // Roots attach to an admitted retained scroll owner; values cover subtrees.
  List<NativeNodeId> entryRoots = const [];
  Map<NativeNodeId, NativeNode> entryNodes = const {};

  // ABI 8 binds logical exits to OPEN before native input can reach them.
  List<NativeNodeId> exitRoots = const [];
  Map<NativeNodeId, NativeNode> exitNodes = const {};

  _PublicationAdmission? unpublishedAncestor;
  PublicationOpenMutation? open;
  NativeTreeSnapshot? stagedSnapshot;
  int stageRevision = 0;
  final Map<(int, int), NativeNavigationPresentation> incoming = {};
  final Map<(int, int), int> metricsGenerations = {};
  List<PublicationRequiredPresentation> required = const [];
  int? drawableRevision;
  ({int revision, bool canRestage})? drawableRejection;
  int? publishingRevision;
  int? terminalPhase;
  bool supersessionPending = false;
  bool statusQueryPending = false;
  void Function()? releaseAbandonedRoute;

  void releaseAbandonedRouteWithNativeProof() {
    final release = releaseAbandonedRoute;
    releaseAbandonedRoute = null;
    release?.call();
  }
}

/// Internal native-leaf and container contract. Identity belongs to the mounted element.
abstract class NativeControl extends Widget {
  const NativeControl({super.key, this.child});

  /// The widget below this widget in the tree, or `null` if this is a leaf control.
  final Widget? child;

  /// Framework-integration descriptor used to select the native host component.
  /// Applications configure the widget rather than constructing native views.
  NativeViewType get viewType;

  /// Framework-integration desired properties for context-free controls.
  /// Context-dependent controls may reject direct access; the mounted pipeline
  /// uses [computeProperties]. This map is not an application mutation API.
  Map<String, NativeValue> get properties;

  /// Framework-integration event registrations; an empty map registers none.
  /// Applications use the widget's typed callback parameters. Native event
  /// delivery and callback replacement belong to the mounted pipeline.
  Map<String, Function> get callbacks => const {};

  /// Computes the properties for this native control in the given [context].
  ///
  /// Subclasses that depend on inherited widgets (such as [Directionality])
  /// override this method. Defaults to returning [properties].
  Map<String, NativeValue> computeProperties(BuildContext? context) =>
      properties;

  /// Creates the layout node for this native control.
  LayoutNode createLayoutNode(NativeControlRootElement root) => child == null
      ? NativeLeafLayoutNode(() => root.markNativeGeometryChanged())
      : ProxyLayoutNode();

  /// Updates the existing [node] for this native control.
  void updateLayoutNode(LayoutNode node, NativeControlRootElement root) {}

  /// Resolves inherited measurement inputs before the existing layout phase.
  /// Controls with local media dependencies override the root-scale default.
  void updateLayoutContext(
    BuildContext context,
    LayoutNode node,
    NativeControlRootElement root,
  ) {
    if (node is IntrinsicLeafLayoutNode) {
      node.textScaleFactor = root.textScaleFactor;
    }
  }

  @override
  NativeControlElement createElement() => NativeControlElement(this);
}

/// Base class for elements that represent a native platform view / node.
abstract class NativeHostElement extends LayoutElement {
  NativeHostElement(super.widget);

  /// The unique identifier of this native node.
  NativeNodeId get nativeId;

  /// The platform native view type.
  NativeViewType get viewType;

  /// The properties to pass to the native view.
  Map<String, NativeValue> get properties;

  /// The callbacks registered on the native view.
  Map<String, Function> get callbacks => const {};

  /// Whether this element is currently an active native container.
  bool get isNativeContainer => true;

  /// Native bar items have identity and events, but no Dart layout node.
  @override
  bool get hasNativeOwnedGeometry => false;

  /// Whether navigation owns this view's native parent edge (ADR-0023).
  ///
  /// This role is fixed for the element lifetime. The element stays in the
  /// single application tree/registry; ordinary child mutations never attach
  /// it to an ancestor view. Descendants still use ordinary local geometry.
  bool get isPresentationRoot => false;
}

class NativeControlElement extends NativeHostElement {
  NativeControlElement(NativeControl super.widget);

  /// Detached passive paint sources do not open a platform presentation.
  bool get hasIndependentPresentation => isPresentationRoot;

  /// Captures eligibility for an ordinary editor focus effect (ADR-0022).
  /// Other controls and publication staging retain their existing ordering.
  /// A null result leaves the mutation in the ordinary configuration batch.
  bool Function()? captureFocusIntent(NativeValue value) => null;

  /// Native-slot roots reserve identity before their first actual allocation.
  /// Logical descendants can measure preferred content while their native nodes
  /// remain absent from the canonical snapshot until final geometry exists.
  bool get publishesNativeChildren => true;

  /// Configured controls reject unresolved input before either materialiser.
  void ensureNativeConfigurationReady() {}

  /// Receives context from the existing application root, never during layout.
  void updateMeasurementContext(ConfiguredButtonMeasurementContext? context) {}
  @override
  late final NativeNodeId nativeId;
  late final NativeControlRootElement _root;
  LayoutNode? _layoutNode;
  Element? _child;
  Map<String, NativeValue>? _lastProperties;
  Set<String>? _lastEventTypes;

  /// Opt-in ordering for controls whose logical child supplies configuration.
  bool get reconcileChildBeforeProperties => false;

  void completeChildConfiguration() {}

  /// A retained component may still have work in the canonical dirty queue.
  bool get childConfigurationPending => false;

  /// The child element of this native control element, or `null`.
  Element? get child => _child;

  @override
  LayoutNode get layoutNode {
    if (hasNativeOwnedGeometry) {
      throw StateError('Native item $nativeId has no Dart layout node.');
    }
    assert(
      _layoutNode != null,
      'NativeControlElement.layoutNode accessed before mount',
    );
    return _layoutNode!;
  }

  NativeControl get control => widget as NativeControl;

  @override
  NativeViewType get viewType => control.viewType;

  @override
  Map<String, NativeValue> get properties {
    if (reconcileChildBeforeProperties) {
      ensureNativeConfigurationReady();
      return _lastProperties!;
    }
    final props = control.computeProperties(this);
    if (props['keyboardDismissBehavior'] == const NativeValue.int(2) &&
        root.measurementContext?.scrollKeyboardDismissalVersion != 1) {
      throw UnsupportedError(
        'Interactive keyboard dismissal requires scrollKeyboardDismissal capability 1. Update the native host.',
      );
    }
    if (props.containsKey('scrollPageSnapping') &&
        root.measurementContext?.scrollPagingVersion != 1) {
      throw UnsupportedError(
        'PageView requires scroll paging capability 1. Update the native host.',
      );
    }
    _lastProperties = props;
    return props;
  }

  @override
  Map<String, Function> get callbacks => control.callbacks;

  NativeControlRootElement get root => _root;

  @override
  void performRebuild() {
    if (reconcileChildBeforeProperties) {
      if (childConfigurationPending) {
        super.performRebuild();
        return;
      }
      completeChildConfiguration();
      if (!hasNativeOwnedGeometry) {
        control.updateLayoutNode(layoutNode, _root);
      }
      final next = control.computeProperties(this);
      final events = callbacks.keys.toSet();
      if (_lastProperties != null && !_sameMap(_lastProperties!, next)) {
        _root.markPropertyChanged(nativeId);
      }
      if (_lastEventTypes != null && !_sameSet(_lastEventTypes!, events)) {
        _root.markEventsChanged(nativeId);
      }
      _lastProperties = Map.unmodifiable(next);
      _lastEventTypes = Set.unmodifiable(events);
      super.performRebuild();
      return;
    }
    if (!hasNativeOwnedGeometry) {
      control.updateLayoutContext(this, layoutNode, _root);
    }
    super.performRebuild();
    if (!hasNativeOwnedGeometry && layoutNode.needsLayout) {
      markNativeGeometryChanged();
    }
    if (_lastProperties != null) {
      final newProps = control.computeProperties(this);
      if (!_sameMap(_lastProperties!, newProps)) {
        _lastProperties = newProps;
        _root.markPropertyChanged(nativeId);
      }
    }
  }

  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    Element? ancestor = parent;
    while (ancestor != null && ancestor is! NativeControlRootElement) {
      ancestor = ancestor.parent;
    }
    if (ancestor is! NativeControlRootElement) {
      throw StateError('Native controls require a NativeControlRoot.');
    }
    _root = ancestor;
    if (!hasNativeOwnedGeometry) {
      _layoutNode = control.createLayoutNode(_root);
    }
    nativeId = _root._ids.allocate();
    _root._controls[nativeId] = this;
    _root.markNativeStructureChanged();
    if (hasIndependentPresentation &&
        isInsideIndexedStack(this) &&
        !(parent is NativeControlElement &&
            parent.ownsIndexedStackPresentationChild(this, newSlot))) {
      throw UnsupportedError(
        'Native presentations cannot be hosted inside an IndexedStack branch.',
      );
    }
    if (!hasNativeOwnedGeometry) attachToLayoutHost();
    reconcileControlChild();
    performRebuild();
  }

  /// Admits a detached child only when this element owns its presentation.
  bool ownsIndexedStackPresentationChild(
    NativeControlElement child,
    Object? slot,
  ) => false;

  @override
  void update(NativeControl newWidget) {
    if (reconcileChildBeforeProperties) {
      super.update(newWidget);
      try {
        reconcileControlChild();
        performRebuild();
      } catch (_) {
        if (_child?.isActive == false) _child = null;
        markNeedsBuild();
        scheduleDirtyDescendantsForRetry();
        rethrow;
      }
      return;
    }
    // Inherited inputs may already have changed. Compare with the last resolved
    // configuration instead of recomputing both sides in the new context.
    final oldProps = _lastProperties ?? properties;
    final oldCallbacks = control.callbacks;
    super.update(newWidget);
    if (!hasNativeOwnedGeometry) {
      newWidget.updateLayoutNode(layoutNode, _root);
      newWidget.updateLayoutContext(this, layoutNode, _root);
      if (layoutNode.needsLayout) markNativeGeometryChanged();
    }
    final newProps = properties;
    if (!_sameMap(oldProps, newProps)) {
      _root.markPropertyChanged(nativeId);
    }
    if (!_sameSet(
      oldCallbacks.keys.toSet(),
      newWidget.callbacks.keys.toSet(),
    )) {
      _root.markEventsChanged(nativeId);
    }
    reconcileControlChild();
  }

  /// Updates the layout attachment when a retained native owner changes role.
  void synchronizeNativeGeometryOwnership() {
    final ownsGeometry = hasNativeOwnedGeometry;
    if ((_layoutNode == null) == ownsGeometry) return;

    if (ownsGeometry) {
      _detachLayoutNode();
      _layoutNode = null;
    } else {
      _layoutNode = control.createLayoutNode(root);
      attachToLayoutHost();
    }

    root.markNativeStructureChanged();
  }

  void _detachLayoutNode() {
    final parentNode = _layoutNode?.parent;
    if (parentNode is SingleChildLayoutNode) {
      parentNode.child = null;
    } else if (parentNode is MultiChildLayoutNode) {
      parentNode.removeChild(_layoutNode!);
    }
  }

  Widget? get controlChild => control.child;

  void reconcileControlChild() {
    final configuration = controlChild;
    if (configuration != null || _child != null) {
      final oldChild = _child;
      _child = updateChild(_child, configuration, null);
      if (!hasNativeOwnedGeometry &&
          (layoutNode.needsLayout || !identical(oldChild, _child))) {
        markNativeGeometryChanged();
      }
    }
  }

  @override
  void attachLayoutChild(LayoutElement child, Element branch) {
    final node = layoutNode;
    if (node is SingleChildLayoutNode) {
      node.child = child.layoutNode;
    } else {
      super.attachLayoutChild(child, branch);
    }
  }

  @override
  void unmount() {
    _root.unregisterControl(nativeId);
    _detachLayoutNode();
    super.unmount();
    _layoutNode = null;
  }

  @override
  void visitChildren(ElementVisitor visitor) {
    if (_child != null) {
      visitor(_child!);
    }
  }
}

class NativeLeafLayoutNode extends LayoutNode {
  NativeLeafLayoutNode(this.onLayout);
  final void Function() onLayout;

  @override
  LayoutNode? copyIsolatedLeaf() =>
      runtimeType == NativeLeafLayoutNode ? NativeLeafLayoutNode(() {}) : null;

  @override
  void performLayout() {
    final c = constraints!;
    if (!c.isTight || !c.maxWidth.isFinite || !c.maxHeight.isFinite) {
      throw StateError(
        'Native controls without an IntrinsicMeasurementService require finite tight constraints; intrinsic measurement is unsupported.',
      );
    }
    size = Size(c.maxWidth, c.maxHeight);
    onLayout();
  }

  @override
  void visitChildren(void Function(LayoutNode) visitor) {}
}

/// Application composition boundary for the experimental native leaf adapter.
/// Layout wrappers remain virtual; this explicit content container is native.
class NativeControlRoot extends SingleChildLayoutWidget {
  const NativeControlRoot({
    super.key,
    required Widget super.child,
    this.measurementService,
    this.navigationSessionEpoch,
    this.supportsDetachedOrdinaryRemoval = false,
    this.textScaleFactor = 1.0,
    this.supportsSectionHeading = false,
    this.listTileVersion = 0,
    this.supportsGroupedListAppBar = false,
    this.supportsSearchScrollPolicy = false,
    this.supportsOrdinaryScrollIndicatorInset = false,
    this.supportsIOSContentInsetAdjustmentBehavior = false,
    this.supportsGroupedListScrollIndicator = false,
    this.switchVersion = 0,
    this.sliderVersion = 0,
    this.linearProgressVersion = 0,
    this.segmentedButtonVersion = 0,
    this.refreshIndicatorVersion = 0,
    this.timePickerVersion = 0,
    this.datePickerVersion = 0,
    this.floatingDialogVersion = 0,
    this.stockDialogVersion = 0,
    this.colorSnapshotService,
  });

  /// Native process session identity, retained for this application root lifetime.
  final int? navigationSessionEpoch;

  final bool supportsDetachedOrdinaryRemoval;

  /// Optional intrinsic measurement service for native text sizing.
  final IntrinsicMeasurementService? measurementService;

  /// Current platform text scale used by intrinsic native text layout.
  final double textScaleFactor;

  final bool supportsSectionHeading;
  final int listTileVersion;
  final bool supportsGroupedListAppBar;
  final bool supportsSearchScrollPolicy;
  final bool supportsOrdinaryScrollIndicatorInset;
  final bool supportsIOSContentInsetAdjustmentBehavior;
  final bool supportsGroupedListScrollIndicator;
  final int switchVersion;
  final int sliderVersion;
  final int linearProgressVersion;
  final int segmentedButtonVersion;
  final int refreshIndicatorVersion;
  final int timePickerVersion;
  final int datePickerVersion;
  final int floatingDialogVersion;
  final int stockDialogVersion;
  final ColorSnapshotService? colorSnapshotService;

  @override
  LayoutNode createLayoutNode() => _NativeRootLayout();
  @override
  void updateLayoutNode(BuildContext context, LayoutNode layoutNode) {}
  @override
  NativeControlRootElement createElement() => NativeControlRootElement(this);
}

// Detached presentation roots participate in the existing layout traversal,
// using their measured container bounds rather than the application viewport.
class _NativeRootLayout extends SizedBoxLayoutNode {
  final Map<NativeNodeId, LayoutNode> presentations = {};

  void addPresentation(NativeNodeId id, LayoutNode node) {
    if (identical(presentations[id], node)) return;
    removePresentation(id);
    presentations[id] = node;
    adoptChild(node);
  }

  void removePresentation(NativeNodeId id) {
    final node = presentations.remove(id);
    if (node != null) dropChild(node);
  }

  @override
  void visitChildren(void Function(LayoutNode) visitor) {
    super.visitChildren(visitor);
    for (final node in presentations.values) {
      visitor(node);
    }
  }

  @override
  void performLayout() {
    super.performLayout();
    for (final node in presentations.values) {
      node.layout(const BoxConstraints());
    }
  }
}

/// Widget-side materialisation, connected to the engine by its existing delegate.
class NativeControlRootElement extends SingleChildLayoutElement {
  NativeControlRootElement(NativeControlRoot widget)
    : supportsSectionHeading = widget.supportsSectionHeading,
      supportsDetachedOrdinaryRemoval = widget.supportsDetachedOrdinaryRemoval,
      listTileVersion = widget.listTileVersion,
      supportsGroupedListAppBar = widget.supportsGroupedListAppBar,
      supportsSearchScrollPolicy = widget.supportsSearchScrollPolicy,
      supportsOrdinaryScrollIndicatorInset =
          widget.supportsOrdinaryScrollIndicatorInset,
      supportsIOSContentInsetAdjustmentBehavior =
          widget.supportsIOSContentInsetAdjustmentBehavior,
      supportsGroupedListScrollIndicator =
          widget.supportsGroupedListScrollIndicator,
      switchVersion = widget.switchVersion,
      sliderVersion = widget.sliderVersion,
      linearProgressVersion = widget.linearProgressVersion,
      segmentedButtonVersion = widget.segmentedButtonVersion,
      refreshIndicatorVersion = widget.refreshIndicatorVersion,
      timePickerVersion = widget.timePickerVersion,
      datePickerVersion = widget.datePickerVersion,
      floatingDialogVersion = widget.floatingDialogVersion,
      stockDialogVersion = widget.stockDialogVersion,
      colorSnapshotService = widget.colorSnapshotService,
      super(widget) {
    navigationSessionEpoch = widget.navigationSessionEpoch;
    if (navigationSessionEpoch != null && navigationSessionEpoch! <= 0) {
      throw ArgumentError.value(
        navigationSessionEpoch,
        'navigationSessionEpoch',
      );
    }
    nativeId = _ids.allocate();
  }

  final bool supportsDetachedOrdinaryRemoval;

  late final int? navigationSessionEpoch;
  final bool supportsSectionHeading;
  final int listTileVersion;
  final bool supportsGroupedListAppBar;
  final bool supportsSearchScrollPolicy;
  final bool supportsOrdinaryScrollIndicatorInset;
  final bool supportsIOSContentInsetAdjustmentBehavior;
  final bool supportsGroupedListScrollIndicator;
  bool get supportsMaterialGroupedList =>
      listTileVersion == 2 && measurementContext?.platform == 2 ||
      _hasAndroidListTileVersion(4);

  bool get supportsUIKitGroupedList => _hasUIKitListTileVersion(3);

  final int switchVersion;
  final int sliderVersion;
  final int linearProgressVersion;
  final int segmentedButtonVersion;
  final int refreshIndicatorVersion;
  final int timePickerVersion;
  final int datePickerVersion;
  final int floatingDialogVersion;
  final int stockDialogVersion;
  final ColorSnapshotService? colorSnapshotService;
  bool get supportsStandaloneListTile =>
      listTileVersion == 4 && measurementContext?.platform == 1 ||
      supportsUIKitPlainList ||
      _hasAndroidListTileVersion(4);

  bool get supportsUIKitPlainList => _hasUIKitListTileVersion(5);

  bool get supportsUIKitGroupedContent => _hasUIKitListTileVersion(6);

  bool get supportsUIKitGroupedAutomaticInsets =>
      _hasUIKitListTileVersion(9) &&
      (measurementContext?.osMajorVersion ?? 0) >= 26;

  bool get supportsUIKitGroupedCanvasColor => _hasUIKitListTileVersion(10);

  bool get supportsListTileStyles =>
      _hasUIKitListTileVersion(7) || _hasAndroidListTileVersion(5);

  bool get supportsMaterialGroupedListTileLeading =>
      _hasAndroidListTileVersion(6);

  bool get supportsListTileChildSlots =>
      _hasUIKitListTileVersion(8) || _hasAndroidListTileVersion(7);

  bool get supportsListTileIconColor =>
      _hasUIKitListTileVersion(11) || _hasAndroidListTileVersion(8);

  bool _hasUIKitListTileVersion(int first) =>
      measurementContext?.platform == 1 &&
      listTileVersion >= first &&
      listTileVersion <= 11;

  bool _hasAndroidListTileVersion(int first) =>
      measurementContext?.platform == 2 &&
      listTileVersion >= first &&
      listTileVersion <= 8;

  /// The active measurement service configured on the root, if any.
  IntrinsicMeasurementService? get measurementService =>
      (widget as NativeControlRoot).measurementService;

  /// The active platform text scaling factor.
  double get textScaleFactor => (widget as NativeControlRoot).textScaleFactor;

  final NativeNodeIdAllocator _ids = NativeNodeIdAllocator();
  late final NativeNodeId nativeId;
  final Map<NativeNodeId, NativeHostElement> _controls = {};
  ConfiguredButtonMeasurementContext? _measurementContext;
  ({
    StateError error,
    _PublicationAdmission admission,
    _RefillFailureEvidence evidence,
  })?
  _refillFailure;

  final Set<NativeNodeId> _frames = {};
  final Set<NativeNodeId> _properties = {};
  FocusClient? _focusedClient;
  final Set<NativeNodeId> _events = {};
  final List<_QueuedMutation> _pendingMutations = [];
  final List<_QueuedMutation> _stagedMutations = [];
  final Map<NativeNodeId, Map<String, NativeValue>> _observedProperties = {};
  final _observedAccessoryFrames = <NativeNodeId, Map<NativeNodeId, Rect>>{};
  final Map<NativeNodeId, _PublicationAdmission> _pendingPublications = {};
  final Map<NativeNodeId, _PublicationAdmission> _openPublications = {};
  final Map<NativeNodeId, _PublicationAdmission> _successorPublications = {};
  final Map<NativeNodeId, int> _lastPublicationIds = {};
  final Map<NativeNodeId, int> _publishedGenerations = {};
  final Map<NativeNodeId, Set<void Function()>> _publicationWaiters = {};
  bool _full = true;
  NativeTreeSnapshot? _lastBase;
  NativeTreeSnapshot? _lastDesired;
  NativeChangeSet _lastChanges = NativeChangeSet.full;
  int materializedNodeCount = 0;

  /// Optional hook invoked when work (such as an imperative mutation) is queued.
  void Function()? onWorkScheduled;
  int _nativeAdoptionDepth = 0;
  bool _adoptionScheduledWork = false;

  ConfiguredButtonMeasurementContext? get measurementContext =>
      _measurementContext;

  /// Bootstrap/environment own the query; configured leaves receive a snapshot.
  void updateMeasurementContext(ConfiguredButtonMeasurementContext? context) {
    context?.validate();
    if (_measurementContext == context) return;
    final platformChanged = _measurementContext?.platform != context?.platform;
    _measurementContext = context;
    if (platformChanged) {
      invalidateNativelyPrimaryScrolls(this, allRoutes: true);
    }
    final leasedIds = _leasedNativeIds();
    for (final element in _controls.values) {
      if (element is NativeControlElement &&
          element.isActive &&
          !leasedIds.contains(element.nativeId)) {
        element.updateMeasurementContext(context);
      }
    }
  }

  void _requireReadyControls() {
    final leasedIds = _leasedNativeIds();
    for (final element in _controls.values) {
      if (element is NativeControlElement &&
          element.isActive &&
          !leasedIds.contains(element.nativeId)) {
        element.ensureNativeConfigurationReady();
      }
    }
  }

  void _scheduleWork() {
    if (_nativeAdoptionDepth > 0) {
      _adoptionScheduledWork = true;
    } else {
      onWorkScheduled?.call();
    }
  }

  NativeHostElement? nativeControl(NativeNodeId id) => _controls[id];

  bool get hasRangeBlockingPublication =>
      _pendingMutations.isNotEmpty ||
      _stagedMutations.isNotEmpty ||
      _pendingPublications.isNotEmpty ||
      _openPublications.isNotEmpty;

  bool rangeWorkIsConfinedTo(Element scope) {
    if (_full || hasRangeBlockingPublication) return false;
    return {
      ..._observedProperties.keys,
      for (final frames in _observedAccessoryFrames.values) ...frames.keys,
      ..._frames,
      ..._properties,
      ..._events,
    }.every((id) => _controls[id]?.isActiveDescendantOf(scope) == true);
  }

  NativeChangeSet get changeSet => _lastChanges;
  bool get hasPendingNativeChanges =>
      _full ||
      _observedProperties.isNotEmpty ||
      _observedAccessoryFrames.isNotEmpty ||
      _frames.isNotEmpty ||
      _properties.isNotEmpty ||
      _events.isNotEmpty ||
      _pendingMutations.isNotEmpty ||
      _stagedMutations.isNotEmpty ||
      _pendingPublications.isNotEmpty ||
      _openPublications.values.any(
        (admission) =>
            admission.stagedSnapshot == null ||
            (admission.drawableRevision != null &&
                admission.publishingRevision == null),
      );

  @override
  void Function(Element? replacement)? prepareIncompatibleChildReplacement(
    Element? oldChild,
    Widget? newWidget,
  ) {
    final recovery = newWidget is TabMountRecovery ? newWidget : null;
    if (navigationSessionEpoch == null ||
        _committedNativeTree == null ||
        (newWidget != null && newWidget is! Navigator && recovery == null)) {
      return null;
    }
    // Removing a Navigator presentation is owned by its route-retirement
    // protocol. Its route root is not an ordinary child of this native slot.
    if (newWidget == null &&
        oldChild is NativeHostElement &&
        oldChild.isPresentationRoot) {
      return null;
    }

    final oldRoots = oldChild == null
        ? const <NativeNodeId>[]
        : _immediateNativeRoots(oldChild);
    if (oldRoots.length > 1) {
      return null;
    }
    final oldRootId = oldRoots.isEmpty
        ? const NativeNodeId(0)
        : oldRoots.single;
    if (oldRootId.value == 0 && newWidget == null) return null;
    final oldNode = _committedNativeTree?[oldRootId];
    // Native-owned items have no view rectangle or local drawable boundary.
    // Their parent projects removal through the canonical ordered item batch;
    // view publication must not acquire an item as its old view root.
    if (oldNode?.hasNativeOwnedGeometry ?? false) return null;
    if (oldRootId.value != 0 && oldNode != null && oldNode.parentId == null) {
      return null;
    }
    // The application root is not a local publication boundary. Navigator
    // retirement owns removal of a presentation attached directly to it.
    if (newWidget == null && oldNode?.parentId?.value == 0) {
      return null;
    }
    final superseded = _openPublications.values.where(
      (admission) => admission.candidateRootId == oldRootId,
    );
    final supersededAdmission = superseded.isEmpty ? null : superseded.single;

    // A change inside an unpublished candidate is absorbed by its owner. It
    // must not acquire independent publication authority before that owner.
    if (oldRootId.value != 0 &&
        oldNode == null &&
        supersededAdmission == null) {
      return null;
    }

    final removedSlotOwner = newWidget == null ? oldChild?.parent : null;
    final removedSlot = oldChild?.slot;
    final removalBaseline = _committedNativeTree;
    final removedWidgetAncestry = removedSlotOwner == null
        ? null
        : _describeWidgetAncestry(_controls[oldRootId] ?? oldChild);

    if (supersededAdmission != null && oldChild != null) {
      if (newWidget is Navigator) {
        _abandonFailedStagedInitialPage(
          supersededAdmission,
          oldChild,
          replacementKey: newWidget.key,
        );
      } else if (recovery != null &&
          recovery.failedNavigatorKey == oldChild.widget.key) {
        _abandonFailedStagedInitialPage(
          supersededAdmission,
          oldChild,
          replacementKey: recovery.key,
          recoveringTab: true,
        );
      }
    }
    if (recovery != null &&
        supersededAdmission?.releaseAbandonedRoute == null) {
      throw StateError('The failed tab has no releasable staged Navigator.');
    }

    return (replacement) {
      final newRoots = replacement == null
          ? const <NativeNodeId>[]
          : _immediateNativeRoots(replacement);
      if (newRoots.length != (replacement == null ? 0 : 1)) {
        throw StateError(
          'Publication admission requires one native candidate root or no slot.',
        );
      }
      final candidateRootId = newRoots.isEmpty
          ? const NativeNodeId(0)
          : newRoots.single;
      final boundaryId =
          supersededAdmission?.boundaryId ??
          oldNode?.parentId ??
          (candidateRootId.value == 0
              ? null
              : _findNearestNativeAncestor(
                      _controls[candidateRootId]!,
                    )?.nativeId ??
                    nativeId);
      // Presentation roots attach to the application owner rather than a
      // stable local native slot. Route retirement/reconciliation owns them.
      if (boundaryId?.value == 0) return;
      if (boundaryId == null || boundaryId.value == 0) {
        throw StateError('Publication has no stable native boundary.');
      }

      final active = _openPublications[boundaryId];
      final supersedesCandidate =
          active != null && identical(active, supersededAdmission);
      final admission = _PublicationAdmission(
        boundaryId: boundaryId,
        oldRootId: supersedesCandidate ? active.oldRootId : oldRootId,
        candidateRootId: candidateRootId,
        candidateBranch: replacement,
        removedSlotOwner: removedSlotOwner,
        removedSlot: removedSlot,
        removalBaseline: removalBaseline,
        removedWidgetAncestry: removedWidgetAncestry,
      );

      if (supersedesCandidate) {
        if (active.supersessionPending ||
            _successorPublications.containsKey(boundaryId)) {
          throw StateError('Publication successor is already pending.');
        }
        if (active.terminalPhase != null) {
          admission.releaseAbandonedRoute = active.releaseAbandonedRoute;
          _openPublications.remove(boundaryId);
          _pendingPublications[boundaryId] = admission;
        } else {
          _successorPublications[boundaryId] = admission;
          active.supersessionPending = true;
          _invalidateUnpublishedDescendants(active);
          if (active.publishingRevision == null) {
            queueMutation(
              PublicationAbortMutation(
                identity: active.open!.identity,
                reason: 1,
              ),
              isCurrent: () =>
                  identical(_openPublications[boundaryId], active) &&
                  active.terminalPhase == null,
            );
          } else {
            requestPublicationStatus(active.open!.identity);
          }
        }
      } else {
        if (_pendingPublications.containsKey(boundaryId) || active != null) {
          throw StateError('Publication boundary already has an admission.');
        }
        final published = _committedNativeTree;
        if (published != null) {
          for (final other in <_PublicationAdmission>{
            ..._pendingPublications.values,
            ..._openPublications.values,
          }) {
            final unpublishedAncestor = _candidateNativeIds(
              other.candidateBranch,
            ).contains(boundaryId);
            final unpublishedDescendant = _candidateNativeIds(
              replacement,
            ).contains(other.boundaryId);
            if (unpublishedAncestor || unpublishedDescendant) continue;
            if (_isInsidePublishedRoot(
                  published,
                  boundaryId,
                  other.oldRootId,
                ) ||
                _isInsidePublishedRoot(
                  published,
                  other.boundaryId,
                  oldRootId,
                )) {
              throw StateError(
                'Publication boundaries overlap in the published native tree.',
              );
            }
          }
        }
        _pendingPublications[boundaryId] = admission;
      }
      _refreshUnpublishedAncestry();
      if (recovery != null) {
        _publicationWaiters
            .putIfAbsent(candidateRootId, () => {})
            .add(recovery.onPublished);
      }
      markNativeStructureChanged();
    };
  }

  void _abandonFailedStagedInitialPage(
    _PublicationAdmission admission,
    Element oldChild, {
    required Key? replacementKey,
    bool recoveringTab = false,
  }) {
    final staged = admission.stagedSnapshot;
    final oldWidget = oldChild.widget;
    if (measurementContext?.platform != 1 ||
        !identical(oldChild, admission.candidateBranch) ||
        oldWidget is! Navigator ||
        (oldWidget.router != null && !recoveringTab) ||
        oldWidget.key == null ||
        replacementKey == null ||
        oldWidget.key == replacementKey ||
        admission.unpublishedAncestor != null ||
        admission.terminalPhase != null ||
        admission.supersessionPending ||
        admission.publishingRevision != null ||
        admission.incoming.length != 1 ||
        staged == null ||
        !staged.contains(admission.candidateRootId)) {
      return;
    }

    final incoming = admission.incoming.entries.single;
    final (navigatorId, presentationId) = incoming.key;
    final routeRoot = NativeNodeId(incoming.value.rootNodeId);
    if (navigatorId != admission.candidateRootId.value ||
        !staged.contains(routeRoot) ||
        _attachedPresentationRoots.contains(routeRoot) ||
        [
          ..._pendingPublications.values,
          ..._openPublications.values,
          ..._successorPublications.values,
        ].any((child) => identical(child.unpublishedAncestor, admission))) {
      return;
    }

    admission.releaseAbandonedRoute = abandonFailedStagedNavigator(
      oldChild,
      navigatorId: navigatorId,
      presentationId: presentationId,
    );
  }

  void _refreshUnpublishedAncestry() {
    final admissions = <_PublicationAdmission>{
      ..._pendingPublications.values,
      ..._openPublications.values,
      ..._successorPublications.values,
    };
    for (final child in admissions) {
      if (child.unpublishedAncestor != null) continue;
      for (final ancestor in admissions) {
        if (identical(child, ancestor)) continue;
        if (_candidateNativeIds(
          ancestor.candidateBranch,
        ).contains(child.boundaryId)) {
          child.unpublishedAncestor = ancestor;
          break;
        }
      }
    }
  }

  void _invalidateUnpublishedDescendants(_PublicationAdmission ancestor) {
    final descendants = <_PublicationAdmission>{ancestor};
    var changed = true;
    while (changed) {
      changed = false;
      for (final admission in <_PublicationAdmission>{
        ..._pendingPublications.values,
        ..._openPublications.values,
        ..._successorPublications.values,
      }) {
        if (!descendants.contains(admission.unpublishedAncestor) ||
            !descendants.add(admission)) {
          continue;
        }
        changed = true;
        _pendingPublications.remove(admission.boundaryId);
        _openPublications.remove(admission.boundaryId);
        _successorPublications.remove(admission.boundaryId);
        for (final id in _candidateNativeIds(admission.candidateBranch)) {
          _publicationWaiters.remove(id);
        }
      }
    }
  }

  // Layout-only hosts (an unclipped Stack) have no native node; both
  // traversals look through them, as materialisation does.
  List<NativeNodeId> _immediateNativeRoots(
    Element branch, {
    bool includePresentationRoots = false,
  }) {
    final roots = <NativeNodeId>[];
    void visit(Element element) {
      if (element is NativeHostElement &&
          element.isNativeContainer &&
          (includePresentationRoots || !element.isPresentationRoot)) {
        roots.add(element.nativeId);
        return;
      }
      element.visitChildren(visit);
    }

    visit(branch);
    return roots;
  }

  Set<NativeNodeId> _candidateNativeIds(Element? branch) {
    if (branch == null) return const {};
    final ids = <NativeNodeId>{};
    void visit(Element element) {
      if (!element.mounted) return;
      // A hosted slot reserves its root while waiting for a native allocation.
      // Its mounted descendants are not yet part of the publishable projection.
      if (element is NativeHostElement &&
          element.isNativeContainer &&
          _isNativePublished(element)) {
        ids.add(element.nativeId);
      }
      element.visitChildren(visit);
    }

    visit(branch);
    return ids;
  }

  bool _isInsidePublishedRoot(
    NativeTreeSnapshot published,
    NativeNodeId boundaryId,
    NativeNodeId rootId,
  ) {
    if (rootId.value == 0) return false;
    var current = boundaryId;
    while (true) {
      if (current == rootId) return true;
      final node = published[current];
      if (node == null || node.parentId == null) return false;
      current = node.parentId!;
    }
  }

  /// Computes the OPEN identity and held projection for one boundary. Kept as
  /// a convenience for focused single-boundary tests.
  ({
    PublicationOpenMutation? open,
    NativeTreeSnapshot published,
    Set<NativeNodeId> candidateIds,
    Set<NativeNodeId> excludedIds,
  })?
  resolvePublicationOpen(
    NativeTreeSnapshot previous,
    NativeTreeSnapshot desired,
  ) {
    _refillFailure = null;
    final boundaries = {
      ..._pendingPublications.keys,
      ..._openPublications.keys,
    };
    if (boundaries.isEmpty) return null;
    if (boundaries.length != 1) {
      throw StateError('Use scoped publication resolution for siblings.');
    }
    final boundaryId = boundaries.single;
    final resolved = _resolvePublicationBoundary(
      _pendingPublications[boundaryId] ?? _openPublications[boundaryId]!,
      previous,
      desired,
    );
    return resolved.open == null
        ? resolved
        : (
            open: resolved.open,
            published: previous,
            candidateIds: resolved.candidateIds,
            excludedIds: resolved.excludedIds,
          );
  }

  /// Produces one held canonical projection while preserving independent
  /// sibling admissions. The host still receives each exact OPEN separately.
  ({
    List<PublicationOpenMutation> opens,
    NativeTreeSnapshot published,
    Set<NativeNodeId> excludedIds,
    List<({NativePublicationIdentity identity, Set<NativeNodeId> candidateIds})>
    candidates,
    NativeNodeId? detachedRemovalRoot,
  })?
  resolvePublicationBoundaries(
    NativeTreeSnapshot previous,
    NativeTreeSnapshot desired,
  ) {
    _refillFailure = null;
    final boundaries = {
      ..._pendingPublications.keys,
      ..._openPublications.keys,
    };
    if (boundaries.isEmpty) return null;

    if (supportsDetachedOrdinaryRemoval &&
        _pendingPublications.length == 1 &&
        _openPublications.isEmpty) {
      final admission = _pendingPublications.values.single;
      final oldRoot = previous[admission.oldRootId];
      final activity = admission.removedSlotOwner
          ?.getInheritedWidgetOfExactType<NavigationActivity>();
      if (admission.candidateRootId.value == 0 &&
          admission.unpublishedAncestor == null &&
          oldRoot != null &&
          activity?.canRequestDetachedOrdinaryRemoval?.call() == true &&
          _canCommitOrdinaryRemoval(admission, previous, desired, oldRoot)) {
        return (
          opens: const [],
          published: desired,
          excludedIds: const {},
          candidates: const [],
          detachedRemovalRoot: oldRoot.id,
        );
      }
    }

    final opens = <PublicationOpenMutation>[];
    final excluded = <NativeNodeId>{};
    final candidates =
        <
          ({NativePublicationIdentity identity, Set<NativeNodeId> candidateIds})
        >[];
    var projection = desired;

    final admissions = [
      for (final boundaryId in boundaries)
        _pendingPublications[boundaryId] ?? _openPublications[boundaryId]!,
    ];
    for (final admission in admissions) {
      if (admission.unpublishedAncestor != null) continue;
      for (final other in admissions) {
        if (identical(admission, other) || other.unpublishedAncestor != null) {
          continue;
        }
        if (_isInsidePublishedRoot(
          previous,
          admission.boundaryId,
          other.oldRootId,
        )) {
          throw StateError(
            'Publication boundaries overlap in the published native tree.',
          );
        }
      }
    }

    for (final boundaryId in boundaries) {
      final admission =
          _pendingPublications[boundaryId] ?? _openPublications[boundaryId]!;
      // The ancestor owns staged ancestry until it becomes published.
      if (admission.unpublishedAncestor != null) continue;
      if (admission.oldRootId.value == 0 &&
          admission.open == null &&
          previous[boundaryId]?.dartFrame != desired[boundaryId]?.dartFrame) {
        // An insertion that changes its own parent geometry has no stable
        // local publication slot. It follows the ordinary initial mount path.
        _pendingPublications.remove(boundaryId);
        continue;
      }
      final resolved = _resolvePublicationBoundary(
        admission,
        previous,
        projection,
      );
      if (resolved.open != null) opens.add(resolved.open!);
      projection = resolved.published;
      excluded.addAll(resolved.excludedIds);
      final identity = admission.open?.identity;
      if (identity != null && _openPublications[boundaryId] == admission) {
        candidates.add((
          identity: identity,
          candidateIds: resolved.candidateIds,
        ));
      }
    }

    return (
      opens: opens,
      published: opens.isEmpty ? projection : previous,
      excludedIds: excluded,
      candidates: candidates,
      detachedRemovalRoot: null,
    );
  }

  void confirmDetachedOrdinaryRemoval(NativeNodeId oldRoot) {
    _pendingPublications.removeWhere(
      (_, admission) => admission.oldRootId == oldRoot,
    );
  }

  String _describeWidgetAncestry(Element? element) {
    final names = <String>[];
    for (var current = element; current != null; current = current.parent) {
      if (current.mounted) {
        names.add(objectRuntimeType(current.widget, 'Widget'));
      }
    }
    return names.join(' ← ');
  }

  /// Returns context only for the exact error issued by this publication owner.
  ({bool repeated, String context})? takeRefillFailureDiagnostic(
    Object error, {
    String? Function(Widget)? describeCreation,
  }) {
    final failure = _refillFailure;
    if (failure == null || !identical(failure.error, error)) return null;
    _refillFailure = null;

    final admission = failure.admission;
    final evidence = failure.evidence;
    final reported = admission.reportedRefillFailure;
    if (reported != null &&
        reported.identity == evidence.identity &&
        reported.revision == evidence.revision &&
        reported.condition == evidence.condition &&
        reported.observed == evidence.observed &&
        reported.nativeRoots == evidence.nativeRoots &&
        reported.branches.length == evidence.branches.length) {
      var sameBranches = true;
      for (var i = 0; i < evidence.branches.length; i++) {
        if (!identical(reported.branches[i], evidence.branches[i])) {
          sameBranches = false;
          break;
        }
      }
      if (sameBranches) return (repeated: true, context: '');
    }

    admission.reportedRefillFailure = evidence;
    final removedAncestry = admission.removedWidgetAncestry;
    final candidate = evidence.branches.singleOrNull;
    String? creation;
    if (candidate != null && candidate.mounted) {
      try {
        creation = describeCreation?.call(candidate.widget);
      } catch (_) {
        // Optional creation metadata cannot replace the original failure.
      }
    }
    final context = [
      'Publication condition: ${evidence.condition}',
      'Native boundary ${admission.boundaryId.value}, '
          'published child ${admission.oldRootId.value}'
          '${evidence.identity == null ? '' : ', publication ${evidence.identity!.publicationId}, stage ${evidence.revision}'}',
      if (creation != null) 'Refill widget creation: $creation',
      if (removedAncestry != null && removedAncestry.isNotEmpty)
        'Published child ancestry: $removedAncestry',
      if (candidate != null)
        'Refill widget ancestry: ${_describeWidgetAncestry(candidate)}',
      if (candidate == null)
        'Slot owner ancestry: ${_describeWidgetAncestry(admission.removedSlotOwner)}',
    ];
    return (repeated: false, context: context.join('\n'));
  }

  Set<NativeNodeId> _normalizeUnopenedSameSlotReplacement(
    _PublicationAdmission admission,
    NativeTreeSnapshot previous,
    NativeTreeSnapshot desired,
  ) {
    final owner = admission.removedSlotOwner;
    if (admission.candidateRootId.value != 0 ||
        owner == null ||
        !owner.isActive) {
      admission.reportedRefillFailure = null;
      return const {};
    }
    final children = <Element>[];
    owner.visitChildren((child) {
      if (child.slot == admission.removedSlot) children.add(child);
    });
    if (children.isEmpty) {
      admission.reportedRefillFailure = null;
      return const {}; // An ordinary removal still has no candidate.
    }

    // Removing a child shifts retained suffix Elements into earlier list slots.
    // A reused numeric slot is not a fresh same-slot replacement. Leave these
    // branches to coupled-removal validation, which proves retained parent/order,
    // eligible entries/exits and geometry against the published baseline.
    final branch = children.singleOrNull;
    final roots = branch == null
        ? const <NativeNodeId>[]
        : _immediateNativeRoots(branch);
    if (roots.isNotEmpty && roots.every(previous.contains)) {
      admission.reportedRefillFailure = null;
      return const {};
    }

    // A reopened search lifetime is not a replacement candidate for an already
    // opened release. Keep it outside that transaction's projection; exact
    // PUBLISHED will expose it to the ordinary subsequent reconciliation pass.
    final searchOwners = previous.nodes.values
        .where(
          (node) =>
              node.viewType.value == 'AppBarSearch' &&
              node.properties['resultsRoot'] ==
                  NativeValue.int(admission.boundaryId.value),
        )
        .toList();
    final openedSearchCleanup =
        admission.open != null &&
        _openPublications[admission.boundaryId] == admission &&
        measurementContext?.searchResultsReleasePublication == 1 &&
        previous.presentationRootIds.contains(admission.boundaryId) &&
        searchOwners.length == 1 &&
        desired[searchOwners.single.id] == searchOwners.single;

    Never reject(String condition, [Object? observed]) {
      final error = StateError(
        'Unopened replacement must refill the original ordinary slot only.',
      );
      _refillFailure = (
        error: error,
        admission: admission,
        evidence: (
          identity: admission.open?.identity,
          revision: admission.stageRevision,
          branches: children,
          nativeRoots: roots.map((id) => id.value).join(','),
          condition: condition,
          observed: observed,
        ),
      );
      throw error;
    }

    if (branch == null) {
      reject(
        'Expected one refill branch in the original slot; '
        'found ${children.length}.',
      );
    }

    if (!identical(branch.parent, owner) || !branch.isActive) {
      reject(
        'The refill branch must be active under the original slot owner.',
        (branch.parent, branch.isActive),
      );
    }
    if (roots.isEmpty &&
        _immediateNativeRoots(branch, includePresentationRoots: true).isEmpty) {
      // A layout-only branch occupies no native slot. Keep the no-slot
      // admission so coupled removal still validates the completed reflow.
      admission.reportedRefillFailure = null;
      return const {};
    }
    if (!openedSearchCleanup) {
      if (admission.open != null) {
        reject(
          'The removal already accepted OPEN. '
          'An ordinary refill must be admitted before OPEN.',
        );
      }
      if (admission.stagedSnapshot != null) {
        reject(
          'An ordinary refill cannot replace an existing staged snapshot.',
        );
      }
      if (_pendingPublications[admission.boundaryId] != admission) {
        reject(
          'The original removal is no longer the pending admission.',
          _pendingPublications[admission.boundaryId],
        );
      }
    }
    if (admission.unpublishedAncestor != null) {
      reject(
        'An unpublished ancestor owns this refill.',
        admission.unpublishedAncestor,
      );
    }
    if (admission.supersessionPending || admission.terminalPhase != null) {
      reject(
        'The removal is being superseded or already reached a terminal phase.',
        (admission.supersessionPending, admission.terminalPhase),
      );
    }
    if (!openedSearchCleanup &&
        (admission.publishingRevision != null ||
            admission.drawableRevision != null)) {
      reject('The removal already has drawable or publishing evidence.', (
        admission.drawableRevision,
        admission.publishingRevision,
      ));
    }
    if (admission.entryNodes.isNotEmpty ||
        admission.exitNodes.isNotEmpty ||
        admission.coupledBaselines.isNotEmpty) {
      reject(
        'The removal includes separate entries, exits, or coupled geometry.',
        (
          admission.entryNodes.length,
          admission.exitNodes.length,
          admission.coupledBaselines.length,
        ),
      );
    }
    if (!openedSearchCleanup &&
        _openPublications.containsKey(admission.boundaryId)) {
      reject(
        'Another publication already owns the native boundary.',
        _openPublications[admission.boundaryId],
      );
    }
    if (_successorPublications.containsKey(admission.boundaryId)) {
      reject(
        'A successor already owns the next admission for this boundary.',
        _successorPublications[admission.boundaryId],
      );
    }
    if (!openedSearchCleanup &&
        !identical(admission.removalBaseline, _committedNativeTree)) {
      reject(
        'The current published baseline differs from the removal baseline.',
        _committedNativeTree,
      );
    }

    final old = previous[admission.oldRootId];
    final boundary = previous[admission.boundaryId];
    if (roots.length != 1) {
      reject(
        'Expected one native root in the refill branch; found ${roots.length}.',
        roots.map((id) => id.value).join(','),
      );
    }
    if (old == null || boundary == null) {
      reject('The original published child or native boundary is missing.', (
        old?.id,
        boundary?.id,
      ));
    }
    final candidate = desired[roots.single];
    final nextBoundary = desired[admission.boundaryId];
    if (old.viewType.value != 'UIView') {
      reject(
        'The published child is ${old.viewType.value}. '
        'An ordinary refill requires a published UIView child.',
      );
    }
    if (boundary.viewType.value != 'UIView') {
      reject(
        'The published boundary is ${boundary.viewType.value}. '
        'An ordinary refill requires a UIView boundary.',
      );
    }
    if (candidate == null || candidate.viewType.value != 'UIView') {
      reject(
        'The refill requires a new UIView root; '
        'found ${candidate?.viewType.value ?? 'no native node'}.',
        roots.single,
      );
    }
    if (candidate.parentId != boundary.id) {
      reject('The refill root must attach to the original native boundary.', (
        candidate.id,
        candidate.parentId,
      ));
    }
    if (nextBoundary == null ||
        boundary.copyWith(children: nextBoundary.children) != nextBoundary) {
      reject('Refilling changed or removed the retained native boundary.', (
        boundary,
        nextBoundary,
      ));
    }
    final oldIndex = boundary.children.indexOf(old.id);
    final candidateIndex = nextBoundary.children.indexOf(candidate.id);
    if (oldIndex < 0 || oldIndex != candidateIndex) {
      reject('The refill must preserve the original native child index.', (
        candidate.id,
        oldIndex,
        candidateIndex,
      ));
    }

    final candidateIds = _candidateNativeIds(branch);
    final oldIds = <NativeNodeId>{};
    void collect(NativeNodeId id) {
      if (!oldIds.add(id)) return;
      for (final child in previous[id]!.children) {
        collect(child);
      }
    }

    collect(old.id);
    final leased = _leasedNativeIds();
    if (!candidateIds.contains(candidate.id)) {
      reject('The refill root is outside the candidate branch.', candidate.id);
    }
    for (final id in candidateIds) {
      if (previous.contains(id) || leased.contains(id)) {
        reject('Candidate node ${id.value} is already published or leased.', (
          id,
          previous.contains(id),
          leased.contains(id),
        ));
      }
    }
    for (final id in oldIds) {
      if (leased.contains(id)) {
        reject('Published node ${id.value} still has a native lease.', id);
      }
    }
    for (final id in candidateIds) {
      var node = desired[id];
      while (node != null &&
          node.id != candidate.id &&
          candidateIds.contains(node.id)) {
        node = node.parentId == null ? null : desired[node.parentId!];
      }
      if (node?.id != candidate.id) {
        reject('Candidate node ${id.value} is outside the refill root.', (
          id,
          node?.id,
          candidate.id,
        ));
      }
    }
    for (final other in <_PublicationAdmission>{
      ..._pendingPublications.values,
      ..._openPublications.values,
      ..._successorPublications.values,
    }) {
      if (identical(other, admission)) continue;
      if (_candidateNativeIds(
            other.candidateBranch,
          ).any(candidateIds.contains) ||
          _isInsidePublishedRoot(previous, other.boundaryId, old.id) ||
          candidateIds.contains(other.boundaryId)) {
        reject(
          'Another publication overlaps the refill or its old subtree.',
          other,
        );
      }
    }

    // No extra exit, entry or coupled reflow may be hidden in this replacement.
    // The ordinary resolver below also proves the exact parent/index and order.
    for (final node in previous.nodes.values) {
      if (oldIds.contains(node.id) || node.id == boundary.id) continue;
      if (desired[node.id] != node) {
        reject('Retained node ${node.id.value} changed outside the refill.', (
          node,
          desired[node.id],
        ));
      }
    }
    for (final node in desired.nodes.values) {
      if (!previous.contains(node.id) && !candidateIds.contains(node.id)) {
        reject(
          'Unexpected new node ${node.id.value} outside the refill.',
          node,
        );
      }
      if (oldIds.contains(node.id)) {
        reject(
          'Published node ${node.id.value} is still in the desired tree.',
          node,
        );
      }
    }

    admission.reportedRefillFailure = null;
    if (openedSearchCleanup) return candidateIds;

    admission.candidateRootId = candidate.id;
    admission.candidateBranch = branch;
    return const {};
  }

  ({
    PublicationOpenMutation? open,
    NativeTreeSnapshot published,
    Set<NativeNodeId> candidateIds,
    Set<NativeNodeId> excludedIds,
  })
  _resolvePublicationBoundary(
    _PublicationAdmission admission,
    NativeTreeSnapshot previous,
    NativeTreeSnapshot desired,
  ) {
    final withheldIds = _normalizeUnopenedSameSlotReplacement(
      admission,
      previous,
      desired,
    );
    if (withheldIds.isNotEmpty) {
      final boundary = desired[admission.boundaryId]!;
      desired = desired.update(
        removeNodeIds: withheldIds,
        upsertNodes: [
          boundary.copyWith(
            children: boundary.children
                .where((id) => !withheldIds.contains(id))
                .toList(),
          ),
        ],
      );
    }

    final successor = _successorPublications[admission.boundaryId];
    if (successor != null && admission.supersessionPending) {
      final candidateIds = _candidateNativeIds(successor.candidateBranch);
      final candidate = successor.candidateRootId.value == 0
          ? null
          : desired[successor.candidateRootId];
      final old = admission.oldRootId.value == 0
          ? null
          : previous[admission.oldRootId];
      if ((successor.candidateRootId.value != 0 && candidate == null) ||
          (admission.oldRootId.value != 0 && old == null) ||
          (candidate != null && candidate.parentId != admission.boundaryId) ||
          (candidate != null && !candidateIds.contains(candidate.id))) {
        throw StateError('Publication successor changed the held boundary.');
      }
      final heldIds = <NativeNodeId>{};
      void collectHeld(NativeNodeId id) {
        if (!heldIds.add(id)) return;
        for (final child in previous[id]?.children ?? const <NativeNodeId>[]) {
          collectHeld(child);
        }
      }

      if (old != null) collectHeld(old.id);
      for (final root in admission.exitRoots) {
        collectHeld(root);
      }

      return (
        open: null,
        published: previous,
        candidateIds: candidateIds,
        excludedIds: {
          ...withheldIds,
          ...candidateIds,
          ..._candidateNativeIds(admission.candidateBranch),
          ...heldIds,
        },
      );
    }

    final oldRoot = admission.oldRootId.value == 0
        ? null
        : previous[admission.oldRootId];
    final candidateRoot = admission.candidateRootId.value == 0
        ? null
        : desired[admission.candidateRootId];
    final boundaryId = admission.boundaryId;
    if ((admission.oldRootId.value != 0 && oldRoot == null) ||
        (admission.candidateRootId.value != 0 && candidateRoot == null) ||
        boundaryId.value == 0 ||
        (oldRoot != null && oldRoot.parentId != boundaryId) ||
        (candidateRoot != null && candidateRoot.parentId != boundaryId)) {
      throw StateError(
        'Publication has no stable scoped native boundary '
        '(boundary=$boundaryId old=${oldRoot?.parentId} '
        'candidate=${candidateRoot?.parentId} '
        'oldPresent=${oldRoot != null} candidatePresent=${candidateRoot != null}).',
      );
    }
    final oldBoundary = previous[boundaryId];
    final candidateBoundary = desired[boundaryId];
    final coupledRemoval = oldRoot != null && candidateRoot == null;
    if (oldBoundary == null || candidateBoundary == null) {
      throw StateError('Publication boundary disappeared before OPEN.');
    }
    if (coupledRemoval) {
      final crossesBoundary = _removalCrossesPhysicalBoundary(
        boundaryId,
        previous,
        desired,
      );
      final boundaryChanged =
          !_sameSet(oldBoundary.eventTypes, candidateBoundary.eventTypes) ||
          !_sameNonLayoutProperties(oldBoundary, candidateBoundary);
      if (crossesBoundary || boundaryChanged) {
        if (withheldIds.isEmpty &&
            _canCommitOrdinaryRemoval(admission, previous, desired, oldRoot)) {
          // No native hold was established. The ordinary commit owns both the
          // deletion and the retained updates in the same batch.
          _pendingPublications.remove(boundaryId);
          return (
            open: null,
            published: desired,
            candidateIds: const {},
            excludedIds: const {},
          );
        }
        if (crossesBoundary) {
          throw StateError(
            'Coupled removal exceeds its physical publication boundary.',
          );
        }
        throw StateError(
          'Publication boundary properties changed outside layout.',
        );
      }
      _captureCoupledRemovalGeometry(admission, previous, desired);
    } else if (oldBoundary.copyWith(children: candidateBoundary.children) !=
        candidateBoundary) {
      throw StateError(
        'Publication boundary geometry or properties changed before OPEN.',
      );
    }
    final oldIndex = oldRoot == null
        ? -1
        : oldBoundary.children.indexOf(oldRoot.id);
    final candidateIndex = candidateRoot == null
        ? -1
        : candidateBoundary.children.indexOf(candidateRoot.id);
    final replacedChildren = <NativeNodeId>[
      for (final id in candidateBoundary.children)
        if (id != admission.candidateRootId &&
            !admission.entryNodes.containsKey(id))
          id,
    ];
    if (oldRoot != null &&
        oldIndex >= 0 &&
        !replacedChildren.contains(oldRoot.id)) {
      replacedChildren.insert(oldIndex, oldRoot.id);
    }
    if ((oldRoot != null && oldIndex < 0) ||
        (candidateRoot != null && candidateIndex < 0) ||
        (oldRoot != null &&
            candidateRoot != null &&
            oldIndex != candidateIndex) ||
        !_sameNativeIds(oldBoundary.children, replacedChildren)) {
      throw StateError(
        'Publication replacement changed published sibling order.',
      );
    }
    for (final siblingId in oldBoundary.children) {
      if (siblingId == oldRoot?.id) continue;
      final oldSibling = previous[siblingId];
      final nextSibling = desired[siblingId];
      if (oldSibling == null ||
          nextSibling == null ||
          oldSibling.parentId != nextSibling.parentId ||
          oldSibling.viewType != nextSibling.viewType ||
          (!coupledRemoval &&
              oldSibling.dartFrame != nextSibling.dartFrame &&
              _sameMap(oldSibling.properties, nextSibling.properties))) {
        throw StateError(
          'Publication changed sibling structure or coupled geometry '
          'outside its coherent boundary.',
        );
      }
    }
    final candidateIds = _candidateNativeIds(admission.candidateBranch);
    if (candidateRoot != null && !candidateIds.contains(candidateRoot.id)) {
      throw StateError('Candidate native root was lost before OPEN.');
    }
    final oldIds = <NativeNodeId>{};
    void collectOld(NativeNodeId id) {
      if (!oldIds.add(id)) return;
      for (final child in previous[id]!.children) {
        collectOld(child);
      }
    }

    if (oldRoot != null) collectOld(oldRoot.id);
    for (final root in admission.exitRoots) {
      collectOld(root);
    }
    // A native retirement lease can keep the frozen old branch materialized
    // while the new logical Navigator is already mounted. It remains the
    // published baseline, never part of the candidate lifetime.
    if (oldIds.any(
          (id) => desired[id] != null && desired[id] != previous[id],
        ) ||
        candidateIds.any(previous.contains) ||
        oldIds.any(candidateIds.contains)) {
      throw StateError('Old and candidate publication lifetimes overlap.');
    }

    final published = NativeTreeSnapshot(
      rootId: previous.rootId,
      presentationRootIds: {
        ...desired.presentationRootIds.difference(candidateIds),
        ...previous.presentationRootIds.intersection(oldIds),
      },
      nodes: {
        for (final entry in desired.nodes.entries)
          if (!candidateIds.contains(entry.key) &&
              !admission.entryNodes.containsKey(entry.key))
            entry.key: _holdCoupledGeometry(admission, entry.value).copyWith(
              children: entry.key == boundaryId ? replacedChildren : null,
            ),
        for (final id in oldIds) id: previous[id]!,
      },
    );

    if (_pendingPublications[boundaryId] == admission) {
      final epoch = navigationSessionEpoch!;
      final open = admission.open ??= PublicationOpenMutation(
        identity: NativePublicationIdentity(
          sessionEpoch: epoch,
          boundaryNodeId: boundaryId,
          publicationId: (_lastPublicationIds[boundaryId] ?? 0) + 1,
          expectedPublishedGeneration: _publishedGenerations[boundaryId] ?? 0,
          candidateRootId: admission.candidateRootId,
        ),
        oldRootId: admission.oldRootId,
        scopeKind: 0,
        additionalExitRootIds: admission.exitRoots,
      );
      return (
        open: open,
        published: published,
        candidateIds: candidateIds,
        excludedIds: {
          ...withheldIds,
          ...candidateIds,
          ...oldIds,
          ...admission.coupledTargets.keys,
          ...admission.entryNodes.keys,
        },
      );
    }

    return (
      open: null,
      published: published,
      candidateIds: candidateIds,
      excludedIds: {
        ...withheldIds,
        ...candidateIds,
        ...oldIds,
        ...admission.coupledTargets.keys,
        ...admission.entryNodes.keys,
      },
    );
  }

  static const _publicationLayoutProperties = {
    'contentWidth',
    'contentHeight',
    'preparedScrollMin',
    'preparedScrollMax',
    // Presentation-root preferred extents are produced by structural layout,
    // including when removing a title status line changes intrinsic size.
    'hostedPreferredWidth',
    'hostedPreferredHeight',
  };

  bool _sameNonLayoutProperties(NativeNode before, NativeNode after) {
    for (final entry in before.properties.entries) {
      if (!_publicationLayoutProperties.contains(entry.key) &&
          after.properties[entry.key] != entry.value) {
        return false;
      }
    }
    return after.properties.keys.every(
      (name) =>
          _publicationLayoutProperties.contains(name) ||
          before.properties.containsKey(name),
    );
  }

  bool _removalCrossesPhysicalBoundary(
    NativeNodeId boundaryId,
    NativeTreeSnapshot previous,
    NativeTreeSnapshot desired,
  ) {
    // The direct physical parent is the existing v5 slot boundary. If layout
    // propagates beyond it, this request cannot silently acquire that owner.
    var ancestor = previous[boundaryId]?.parentId;
    while (ancestor != null) {
      final before = previous[ancestor];
      final after = desired[ancestor];
      if (before == null ||
          after == null ||
          before.dartFrame != after.dartFrame ||
          _publicationLayoutProperties.any(
            (name) => before.properties[name] != after.properties[name],
          )) {
        return true;
      }
      ancestor = before.parentId;
    }
    return false;
  }

  bool _canCommitOrdinaryRemoval(
    _PublicationAdmission admission,
    NativeTreeSnapshot previous,
    NativeTreeSnapshot desired,
    NativeNode oldRoot,
  ) {
    final boundaryId = admission.boundaryId;
    if (admission.open != null ||
        admission.releaseAbandonedRoute != null ||
        admission.removedSlotOwner?.isActive != true ||
        !identical(admission.removalBaseline, previous) ||
        !identical(desired, _lastDesired) ||
        _pendingPublications.length != 1 ||
        _pendingPublications[boundaryId] != admission ||
        _openPublications.isNotEmpty ||
        _successorPublications.isNotEmpty ||
        _nativeLeases.isNotEmpty ||
        previous.rootId != desired.rootId ||
        !_sameSet(previous.presentationRootIds, desired.presentationRootIds)) {
      return false;
    }

    bool isProtected(NativeNode node) =>
        node.hasNativeOwnedGeometry ||
        node.eventTypes.contains('navigation') ||
        node.viewType == const NativeViewType('AppBarSearch') ||
        previous.presentationRootIds.contains(node.id);

    // Prove a single ordinary subtree was deleted. A retained row may move
    // with the reflow, but lazy entries/exits or other structural edits need
    // their own admission proof.
    final removedIds = <NativeNodeId>{};
    bool collectRemoved(NativeNode node) {
      if (desired.contains(node.id) || isProtected(node)) return false;
      removedIds.add(node.id);
      return node.children.every((id) => collectRemoved(previous[id]!));
    }

    if (!collectRemoved(oldRoot) ||
        desired.nodeCount != previous.nodeCount - removedIds.length) {
      return false;
    }

    for (final before in previous.nodes.values) {
      if (removedIds.contains(before.id)) continue;
      final after = desired[before.id];
      if (before == after) continue;
      final children = before.id == boundaryId
          ? before.children.where((id) => id != oldRoot.id).toList()
          : before.children;
      if (after == null ||
          isProtected(before) ||
          isProtected(after) ||
          before.parentId != after.parentId ||
          before.viewType != after.viewType ||
          !_sameNativeIds(children, after.children)) {
        return false;
      }
    }
    return true;
  }

  void _captureCoupledRemovalGeometry(
    _PublicationAdmission admission,
    NativeTreeSnapshot previous,
    NativeTreeSnapshot desired,
  ) {
    final leasedIds = _leasedNativeIds();
    final exitRoots = _captureRetainedExits(
      admission,
      previous,
      desired,
      leasedIds,
    );
    final entryRoots = _captureLazyEntries(
      admission,
      previous,
      desired,
      leasedIds,
    );

    void visit(NativeNodeId id) {
      if (id == admission.oldRootId || exitRoots.contains(id)) return;
      final before = previous[id];
      final after = desired[id];
      if (before == null ||
          after == null ||
          before.parentId != after.parentId ||
          before.viewType != after.viewType ||
          !_sameNativeIds(
            before.children
                .where(
                  (child) =>
                      child != admission.oldRootId &&
                      !exitRoots.contains(child),
                )
                .toList(),
            after.children
                .where((child) => !entryRoots.contains(child))
                .toList(),
          )) {
        throw StateError('Coupled removal changed retained native structure.');
      }
      final boundary = id == admission.boundaryId;
      final scrollOwner =
          before.viewType == const NativeViewType('UIScrollView');
      final entriesChanged = after.children.any(entryRoots.contains);
      final exitsChanged = before.children.any(exitRoots.contains);
      final layoutPropertiesChanged =
          (boundary || scrollOwner) &&
          _publicationLayoutProperties.any(
            (name) => before.properties[name] != after.properties[name],
          );
      if (before.dartFrame != after.dartFrame ||
          layoutPropertiesChanged ||
          entriesChanged ||
          exitsChanged ||
          admission.coupledBaselines.containsKey(id)) {
        if (before.eventTypes.contains('navigation') ||
            (id != admission.boundaryId &&
                previous.presentationRootIds.contains(id))) {
          throw StateError(
            'Coupled removal crosses a native presentation owner.',
          );
        }
        final measured = _lastDesired?[id];
        if (measured == null ||
            measured.dartFrame != after.dartFrame ||
            ((boundary || scrollOwner) &&
                _publicationLayoutProperties.any(
                  (name) => measured.properties[name] != after.properties[name],
                )) ||
            !_controls.containsKey(id) ||
            leasedIds.contains(id)) {
          throw StateError(
            'Publication geometry is not current materialized layout.',
          );
        }
        final baseline = admission.coupledBaselines.putIfAbsent(
          id,
          () => before,
        );
        if (baseline.dartFrame != before.dartFrame ||
            !_sameNativeIds(baseline.children, before.children)) {
          throw StateError(
            'Coupled publication baseline changed before PUBLISHED.',
          );
        }
        if (admission.publishingRevision == null) {
          final properties = Map<String, NativeValue>.of(baseline.properties);
          if (boundary || scrollOwner) {
            for (final name in _publicationLayoutProperties) {
              if (after.properties.containsKey(name)) {
                properties[name] = after.properties[name]!;
              } else {
                properties.remove(name);
              }
            }
          }
          admission.coupledTargets[id] = baseline.copyWith(
            frame: after.dartFrame,
            properties: properties,
            children: entriesChanged || exitsChanged
                ? after.children
                : baseline.children,
          );
        }
      }
      if (before.eventTypes.contains('navigation')) return;
      for (final child in before.children) {
        visit(child);
      }
    }

    visit(admission.boundaryId);
  }

  /// Records only complete ordinary subtrees leaving a retained nested scroll.
  /// Surviving sequence/parent checks remain in the coupled-geometry proof.
  Set<NativeNodeId> _captureRetainedExits(
    _PublicationAdmission admission,
    NativeTreeSnapshot previous,
    NativeTreeSnapshot desired,
    Set<NativeNodeId> leasedIds,
  ) {
    final roots = <NativeNodeId>[];
    final nodes = <NativeNodeId, NativeNode>{};
    final otherOwned = <NativeNodeId>{
      ...leasedIds,
      for (final other in {
        ..._pendingPublications.values,
        ..._openPublications.values,
      })
        if (!identical(other, admission)) ...{
          other.boundaryId,
          other.oldRootId,
          other.candidateRootId,
          ..._candidateNativeIds(other.candidateBranch),
          ...other.entryNodes.keys,
          ...other.exitNodes.keys,
        },
    };

    void collectExit(NativeNodeId id) {
      final node = previous[id];
      if (node == null ||
          desired.contains(id) ||
          nodes.containsKey(id) ||
          otherOwned.contains(id) ||
          previous.presentationRootIds.contains(id) ||
          node.eventTypes.contains('navigation') ||
          node.eventTypes.contains('publication') ||
          node.viewType == const NativeViewType('UIScrollView') ||
          node.viewType.value.startsWith('AppBar')) {
        throw StateError(
          'Publication exit is not an unowned ordinary subtree.',
        );
      }
      nodes[id] = node;
      node.children.forEach(collectExit);
    }

    void visit(NativeNodeId id) {
      if (id == admission.oldRootId) return;
      final before = previous[id];
      final after = desired[id];
      if (before == null || after == null) return;
      if (otherOwned.contains(id)) {
        throw StateError('Publication exit overlaps another native owner.');
      }
      for (final child in before.children) {
        if (child == admission.oldRootId) continue;
        if (!desired.contains(child)) {
          if (id == admission.boundaryId ||
              before.viewType != const NativeViewType('UIScrollView')) {
            throw StateError(
              'Coupled removal changed retained native structure.',
            );
          }
          roots.add(child);
          collectExit(child);
        } else {
          visit(child);
        }
      }
    }

    visit(admission.boundaryId);
    roots.sort((a, b) => a.value.compareTo(b.value));
    if (admission.open != null &&
        !_sameNativeIds(admission.open!.additionalExitRootIds, roots)) {
      throw StateError('Publication exit manifest changed after OPEN.');
    }
    if (admission.publishingRevision == null) {
      admission.exitRoots = List.unmodifiable(roots);
      admission.exitNodes = Map.unmodifiable(nodes);
    }
    return roots.toSet();
  }

  /// Admits the existing boundary suffix and nested retained-scroll entries
  /// under ADR-0026. Retained edges must remain in their published order.
  Set<NativeNodeId> _captureLazyEntries(
    _PublicationAdmission admission,
    NativeTreeSnapshot previous,
    NativeTreeSnapshot desired,
    Set<NativeNodeId> leasedIds,
  ) {
    final boundaryId = admission.boundaryId;
    final roots = <NativeNodeId>[];

    void visitRetained(NativeNodeId id) {
      if (id == admission.oldRootId) return;
      final before = previous[id];
      final after = desired[id];
      if (before == null || after == null) return;
      final fresh = after.children.where((child) => !previous.contains(child));
      if (fresh.isNotEmpty) {
        if (id == boundaryId) {
          // The October 18 direct-boundary exception remains suffix-only.
          final first = after.children.indexOf(fresh.first);
          if (_controls[id]?.widget is! LazyScrollView ||
              after.children.skip(first).any(previous.contains)) {
            throw StateError(
              'Coupled removal changed retained native structure.',
            );
          }
        } else if (before.viewType != const NativeViewType('UIScrollView')) {
          throw StateError(
            'Coupled removal changed retained native structure.',
          );
        }
        if (before.eventTypes.contains('navigation') ||
            leasedIds.contains(id) ||
            (id != boundaryId && previous.presentationRootIds.contains(id))) {
          throw StateError(
            'Coupled removal crosses a native presentation owner.',
          );
        }
        roots.addAll(fresh);
      }
      if (before.eventTypes.contains('navigation')) return;
      for (final child in before.children) {
        visitRetained(child);
      }
    }

    visitRetained(boundaryId);
    if (roots.isNotEmpty) {
      final otherOwned = <NativeNodeId>{
        ...leasedIds,
        for (final other in {
          ..._pendingPublications.values,
          ..._openPublications.values,
        })
          if (!identical(other, admission)) ...{
            other.boundaryId,
            other.oldRootId,
            other.candidateRootId,
            ..._candidateNativeIds(other.candidateBranch),
            ...other.entryNodes.keys,
            ...other.exitNodes.keys,
          },
      };

      final nodes = <NativeNodeId, NativeNode>{};
      void collect(NativeNodeId id) {
        final node = desired[id];
        final measured = _lastDesired?[id];
        final element = _controls[id];
        // Rules 1, 3 and 4: fresh, ordinary, current-layout content only.
        if (node == null ||
            nodes.containsKey(id) ||
            previous.contains(id) ||
            otherOwned.contains(id) ||
            element == null ||
            element.hasNativeOwnedGeometry ||
            node.eventTypes.contains('navigation') ||
            desired.presentationRootIds.contains(id) ||
            measured == null ||
            measured.dartFrame != node.dartFrame) {
          throw StateError(
            'Coupled removal entry is not ordinary current lazy content.',
          );
        }
        nodes[id] = node;
        node.children.forEach(collect);
      }

      for (final root in roots) {
        final parent = desired[root]?.parentId;
        if (parent == null || !previous.contains(parent)) {
          throw StateError(
            'Publication entry lost its retained scroll parent.',
          );
        }
        var ancestor = parent;
        while (true) {
          if (otherOwned.contains(ancestor)) {
            throw StateError('Publication entry overlaps another publication.');
          }
          if (ancestor == boundaryId) break;
          final next = previous[ancestor]?.parentId;
          if (next == null) {
            throw StateError(
              'Publication entry escaped its physical boundary.',
            );
          }
          ancestor = next;
        }
        collect(root);
      }
      if (admission.publishingRevision == null) {
        admission.entryRoots = List.unmodifiable(roots);
        admission.entryNodes = Map.unmodifiable(nodes);
      }
    } else if (admission.publishingRevision == null) {
      admission.entryRoots = const [];
      admission.entryNodes = const {};
    }

    return roots.toSet();
  }

  NativeNode _holdCoupledGeometry(
    _PublicationAdmission admission,
    NativeNode node,
  ) {
    final baseline = admission.coupledBaselines[node.id];
    if (baseline == null) return node;
    return _mergeCoupledGeometry(
      node,
      admission.coupledTargets[node.id]!,
      baseline,
    );
  }

  NativeNode _mergeCoupledGeometry(
    NativeNode node,
    NativeNode before,
    NativeNode after,
  ) {
    final properties = Map<String, NativeValue>.of(node.properties);
    for (final name in _publicationLayoutProperties) {
      if (before.properties[name] == after.properties[name]) continue;
      if (after.properties.containsKey(name)) {
        properties[name] = after.properties[name]!;
      } else {
        properties.remove(name);
      }
    }
    return node.copyWith(
      frame: before.dartFrame == after.dartFrame ? null : after.dartFrame,
      properties: properties,
      children: _sameNativeIds(before.children, after.children)
          ? null
          : after.children,
    );
  }

  Map<NativeNodeId, NativeNode> publicationCoupledNodes(
    NativePublicationIdentity identity,
  ) => Map.unmodifiable(_admissionFor(identity)!.coupledTargets);

  /// Lazy entries admitted into this no-slot PUBLISH (ADR-0026 2026-10-18).
  ({List<NativeNodeId> roots, Map<NativeNodeId, NativeNode> nodes})
  publicationEntryNodes(NativePublicationIdentity identity) {
    final admission = _admissionFor(identity)!;
    return (roots: admission.entryRoots, nodes: admission.entryNodes);
  }

  void confirmPublicationOpen(PublicationOpenMutation open) {
    final boundaryId = open.identity.boundaryNodeId;
    final pending = _pendingPublications[boundaryId];
    if (pending == null ||
        pending.open != open ||
        pending.unpublishedAncestor != null) {
      throw StateError(
        'Publication OPEN acknowledgement mismatched admission.',
      );
    }
    _lastPublicationIds[open.identity.boundaryNodeId] =
        open.identity.publicationId;
    _openPublications[boundaryId] = pending;
    _pendingPublications.remove(boundaryId);
    // The host rejects OPEN while the prior stage still owns native resources.
    pending.releaseAbandonedRouteWithNativeProof();
    markNativeStructureChanged();
    _scheduleWork();
  }

  /// Splices only the accepted boundary into the one canonical published tree.
  /// [target] supplies the candidate nodes; all nodes outside this boundary
  /// come from [current], including siblings published while this request waited.
  NativeTreeSnapshot publicationScopedSnapshot(
    NativePublicationIdentity identity,
    NativeTreeSnapshot current,
    NativeTreeSnapshot target,
  ) => publicationScopedSnapshotFromProjection(
    identity,
    current,
    targetBoundary: target[identity.boundaryNodeId]!,
    candidateNodes: {
      for (final id in _candidateNativeIds(
        _admissionFor(identity)?.candidateBranch,
      ))
        id: target[id]!,
    },
    candidatePresentationRoots: target.presentationRootIds,
    coupledNodes: publicationCoupledNodes(identity),
    entries: publicationEntryNodes(identity),
  );

  /// Promotes only the accepted local projection after exact PUBLISHED proof.
  /// The pending proof does not retain an application-wide desired snapshot.
  NativeTreeSnapshot publicationScopedSnapshotFromProjection(
    NativePublicationIdentity identity,
    NativeTreeSnapshot current, {
    required NativeNode targetBoundary,
    required Map<NativeNodeId, NativeNode> candidateNodes,
    required Set<NativeNodeId> candidatePresentationRoots,
    Map<NativeNodeId, NativeNode> coupledNodes = const {},
    ({List<NativeNodeId> roots, Map<NativeNodeId, NativeNode> nodes}) entries =
        (roots: const [], nodes: const {}),
  }) {
    final admission = _admissionFor(identity);
    if (admission == null) {
      throw StateError('Publication projection requires an active request.');
    }

    final boundaryId = admission.boundaryId;
    final currentBoundary = current[boundaryId];
    if (currentBoundary == null ||
        targetBoundary.id != boundaryId ||
        (currentBoundary.dartFrame != targetBoundary.dartFrame &&
            !coupledNodes.containsKey(boundaryId))) {
      throw StateError('Publication boundary changed during staging.');
    }

    final oldRootId = admission.oldRootId;
    final candidateRootId = admission.candidateRootId;
    final oldRoot = oldRootId.value == 0 ? null : current[oldRootId];
    final candidateRoot = candidateRootId.value == 0
        ? null
        : candidateNodes[candidateRootId];
    if ((oldRootId.value != 0 && oldRoot?.parentId != boundaryId) ||
        (candidateRootId.value != 0 && candidateRoot?.parentId != boundaryId)) {
      throw StateError('Publication root left its admitted boundary.');
    }

    final candidateIds = _candidateNativeIds(admission.candidateBranch);
    if (candidateRoot == null && candidateIds.isNotEmpty) {
      throw StateError('No-slot publication contains candidate nodes.');
    }
    if (candidateIds.length != candidateNodes.length ||
        candidateIds.any(
          (id) => candidateNodes[id] == null || current[id] != null,
        )) {
      throw StateError(
        'Candidate publication identities overlap published nodes.',
      );
    }

    final currentChildren = currentBoundary.children;
    final oldIndex = oldRoot == null ? -1 : currentChildren.indexOf(oldRoot.id);
    final desiredIndex = candidateRoot == null
        ? -1
        : targetBoundary.children.indexOf(candidateRoot.id);
    if ((oldRoot != null && oldIndex < 0) ||
        (candidateRoot != null && desiredIndex < 0)) {
      throw StateError('Publication slot moved outside its boundary.');
    }

    final children = [...currentChildren];
    if (oldIndex >= 0) children.removeAt(oldIndex);
    if (candidateRoot != null) {
      final insertionIndex = oldIndex >= 0 ? oldIndex : desiredIndex;
      if (insertionIndex > children.length) {
        throw StateError('Insertion changed published sibling ordering.');
      }
      children.insert(insertionIndex, candidateRoot.id);
    }

    if (entries.roots.isNotEmpty) {
      if (candidateRoot != null ||
          !_sameNativeIds(entries.roots, admission.entryRoots) ||
          entries.nodes.length != admission.entryNodes.length ||
          entries.nodes.entries.any(
            (entry) =>
                current.contains(entry.key) ||
                admission.entryNodes[entry.key] != entry.value,
          ) ||
          entries.roots.any((id) {
            final parent = entries.nodes[id]?.parentId;
            if (parent == boundaryId) return false;
            return parent == null ||
                current[parent]?.viewType !=
                    const NativeViewType('UIScrollView') ||
                !_isInsidePublishedRoot(current, parent, boundaryId) ||
                !coupledNodes.containsKey(parent);
          })) {
        throw StateError('Publication entries left their admitted boundary.');
      }
      children.addAll(
        entries.roots.where((id) => entries.nodes[id]?.parentId == boundaryId),
      );
    }

    final oldIds = <NativeNodeId>{};
    void collectOld(NativeNodeId id) {
      if (!oldIds.add(id)) return;
      for (final child in current[id]?.children ?? const <NativeNodeId>[]) {
        collectOld(child);
      }
    }

    if (oldRoot != null) collectOld(oldRoot.id);
    for (final root in admission.exitRoots) {
      collectOld(root);
    }

    final retained = <NativeNode>[];
    for (final entry in coupledNodes.entries) {
      final baseline = admission.coupledBaselines[entry.key];
      final node = current[entry.key];
      if (baseline == null ||
          node == null ||
          admission.coupledTargets[entry.key] != entry.value ||
          node.dartFrame != baseline.dartFrame ||
          !_sameNativeIds(node.children, baseline.children) ||
          node.parentId != baseline.parentId ||
          node.viewType != baseline.viewType ||
          oldIds.contains(entry.key) ||
          (entry.key != boundaryId &&
              !_isInsidePublishedRoot(current, entry.key, boundaryId))) {
        throw StateError(
          'Coupled publication projection left its committed scope.',
        );
      }
      retained.add(_mergeCoupledGeometry(node, baseline, entry.value));
    }

    return current.update(
      removeNodeIds: oldIds,
      upsertNodes: [
        currentBoundary.copyWith(children: children),
        for (final node in retained)
          node.id == boundaryId ? node.copyWith(children: children) : node,
        for (final id in candidateIds) candidateNodes[id]!,
        ...entries.nodes.values,
      ],
      presentationRootIds: {
        ...current.presentationRootIds.difference(oldIds),
        ...candidatePresentationRoots.intersection(candidateIds),
      },
    );
  }

  _PublicationAdmission? _admissionFor(NativePublicationIdentity identity) {
    final admission = _openPublications[identity.boundaryNodeId];
    return admission?.open?.identity == identity ? admission : null;
  }

  _PublicationAdmission? get _singleOpenPublication =>
      _openPublications.length == 1 ? _openPublications.values.single : null;

  _PublicationAdmission? _admissionForNode(NativeNodeId id) {
    for (final admission in _openPublications.values) {
      if (admission.stagedSnapshot?.contains(id) ?? false) return admission;
    }
    return null;
  }

  /// The candidate is a second, unpublished diff base inside the OPEN slot.
  /// It never replaces the engine's committed application snapshot.
  NativeTreeSnapshot publicationCandidateSnapshot(
    NativeTreeSnapshot desired,
    Set<NativeNodeId> candidateIds, {
    NativePublicationIdentity? identity,
  }) {
    final admission = identity == null
        ? _singleOpenPublication
        : _admissionFor(identity);
    if (admission == null) {
      throw StateError('Candidate staging requires an acknowledged OPEN.');
    }
    if (admission.candidateRootId.value == 0) {
      if (candidateIds.isNotEmpty) {
        throw StateError('No-slot publication has candidate nodes.');
      }
      return const NativeTreeSnapshot.empty();
    }
    final root = desired[admission.candidateRootId];
    if (root == null || !candidateIds.contains(root.id)) {
      throw StateError('Staged candidate root is missing.');
    }

    return NativeTreeSnapshot(
      rootId: root.id,
      presentationRootIds: desired.presentationRootIds.intersection(
        candidateIds,
      ),
      nodes: {
        for (final id in candidateIds)
          id: id == root.id
              ? desired[id]!.copyWith(clearParent: true)
              : desired[id]!,
      },
    );
  }

  NativeTreeSnapshot get stagedPublicationSnapshot =>
      _singleOpenPublication?.stagedSnapshot ??
      const NativeTreeSnapshot.empty();

  NativeTreeSnapshot stagedPublicationSnapshotFor(
    NativePublicationIdentity identity,
  ) =>
      _admissionFor(identity)?.stagedSnapshot ??
      const NativeTreeSnapshot.empty();

  bool hasPublicationStageFor(NativePublicationIdentity identity) =>
      _admissionFor(identity)?.stagedSnapshot != null;

  bool needsPublicationRestage(NativePublicationIdentity identity) {
    final admission = _admissionFor(identity);
    final rejection = admission?.drawableRejection;
    return admission != null &&
        rejection != null &&
        rejection.canRestage &&
        rejection.revision == admission.stageRevision;
  }

  NativePublicationIdentity? get openPublicationIdentity =>
      _singleOpenPublication?.open?.identity;

  int get nextPublicationStageRevision =>
      (_singleOpenPublication?.stageRevision ?? 0) + 1;

  int nextPublicationStageRevisionFor(NativePublicationIdentity identity) =>
      (_admissionFor(identity)?.stageRevision ?? 0) + 1;

  List<PublicationRequiredPresentation> get publicationRequirements =>
      _singleOpenPublication?.required ?? const [];

  List<PublicationRequiredPresentation> publicationRequirementsFor(
    NativePublicationIdentity identity,
  ) => _admissionFor(identity)?.required ?? const [];

  bool get hasStagedNavigator {
    return _openPublications.values.any(
      (admission) => admission.stagedSnapshot != null,
    );
  }

  bool isStagedNativeNode(NativeNodeId id) => _admissionForNode(id) != null;

  /// Records an accepted candidate revision only after the host consumed it.
  void confirmPublicationStage(
    PublicationStageMutation stage,
    NativeTreeSnapshot snapshot,
  ) {
    final admission = _admissionFor(stage.identity);
    if (admission == null ||
        admission.terminalPhase != null ||
        admission.open?.identity != stage.identity ||
        stage.stageRevision != admission.stageRevision + 1) {
      throw StateError('Publication STAGE acknowledgement mismatched OPEN.');
    }
    admission.stagedSnapshot = snapshot;
    admission.stageRevision = stage.stageRevision;
    admission.required = List.unmodifiable(stage.requiredPresentations);
    admission.drawableRevision = null;
    admission.publishingRevision = null;

    for (final mutation in stage.mutations.whereType<NavigationMutation>()) {
      final command = mutation.command;
      if (command.action == NativeNavigationAction.prepare) {
        for (final edit in command.edits) {
          final incoming = edit.incoming;
          if (incoming != null) {
            admission.incoming[(
                  command.identity.navigatorId,
                  incoming.presentationId,
                )] =
                incoming;
          }
        }
      }
    }
    _notifyNativeMounts();
    _scheduleWork();
  }

  /// Route metrics remain a native observation; they do not publish A.
  void observeStagedRouteMetrics(NativeNavigationEvent event) {
    final admission = _admissionForNode(
      NativeNodeId(event.identity.navigatorId),
    );
    if (admission == null ||
        event.kind != NativeNavigationEventKind.metrics ||
        !isStagedNativeNode(NativeNodeId(event.identity.navigatorId)) ||
        !admission.incoming.containsKey((
          event.identity.navigatorId,
          event.presentationId,
        ))) {
      return;
    }
    admission.metricsGenerations[(
          event.identity.navigatorId,
          event.presentationId,
        )] =
        event.generation;
    markNativeStructureChanged();
    _scheduleWork();
  }

  List<PublicationRequiredPresentation> currentPublicationRequirements({
    NativePublicationIdentity? identity,
  }) {
    final admission = identity == null
        ? _singleOpenPublication
        : _admissionFor(identity);
    if (admission == null) return const [];
    final requirements = <PublicationRequiredPresentation>[];
    for (final entry in admission.incoming.entries) {
      final incoming = entry.value;
      final generation = admission.metricsGenerations[entry.key];
      // A partial manifest must never authorize a candidate whose other
      // staged presentation is still waiting for native metrics.
      if (generation == null || generation <= 0) return const [];
      requirements.add(
        PublicationRequiredPresentation(
          navigatorNodeId: NativeNodeId(entry.key.$1),
          presentationId: incoming.presentationId,
          contentRootId: NativeNodeId(incoming.rootNodeId),
          metricsGeneration: generation,
        ),
      );
    }
    requirements.sort((a, b) {
      final owner = a.navigatorNodeId.value.compareTo(b.navigatorNodeId.value);
      return owner != 0 ? owner : a.presentationId.compareTo(b.presentationId);
    });
    return requirements;
  }

  void observePublicationDrawable(
    NativePublicationIdentity identity,
    int revision,
  ) {
    final admission = _admissionFor(identity);
    if (admission?.open?.identity == identity &&
        admission?.terminalPhase == null &&
        admission!.stageRevision == revision &&
        admission.drawableRejection?.revision != revision &&
        (admission.required.isNotEmpty || admission.incoming.isEmpty)) {
      admission.drawableRevision = revision;
      _scheduleWork();
    }
  }

  bool get isPublicationCandidateDrawable {
    final admission = _singleOpenPublication;
    return admission != null &&
        admission.drawableRevision == admission.stageRevision;
  }

  bool isPublicationCandidateDrawableFor(NativePublicationIdentity identity) {
    final admission = _admissionFor(identity);
    return admission != null &&
        admission.drawableRevision == admission.stageRevision;
  }

  bool get isPublicationPublishPending =>
      _singleOpenPublication?.publishingRevision != null;

  bool isPublicationPublishPendingFor(NativePublicationIdentity identity) =>
      _admissionFor(identity)?.publishingRevision != null;

  /// An aborted or faulted candidate has no publication authority. The old
  /// native projection remains held until a successor or reset resolves it.
  bool get hasPublicationRecoveryObligation => _openPublications.values.any(
    (admission) => admission.terminalPhase != null,
  );

  bool get isPublicationCandidateTerminal =>
      _singleOpenPublication?.terminalPhase != null ||
      (_singleOpenPublication?.supersessionPending ?? false);

  bool isPublicationCandidateTerminalFor(NativePublicationIdentity identity) {
    final admission = _admissionFor(identity);
    return admission?.terminalPhase != null ||
        (admission?.supersessionPending ?? false);
  }

  /// A one-shot explicit recovery query; callers invoke this only when an
  /// expected native outcome is missing or transport continuity was lost.
  void requestPublicationStatus([
    NativePublicationIdentity? requestedIdentity,
  ]) {
    final admission = requestedIdentity == null
        ? _singleOpenPublication
        : _admissionFor(requestedIdentity);
    final identity = admission?.open?.identity;
    if (identity == null || admission!.statusQueryPending) return;

    admission.statusQueryPending = true;
    queueMutation(
      PublicationQueryStatusMutation(identity: identity),
      isCurrent: () =>
          identical(_openPublications[identity.boundaryNodeId], admission),
      onFailure: () => admission.statusQueryPending = false,
    );
  }

  void observePublicationStatus(NativePublicationIdentity identity, int phase) {
    final admission = _admissionFor(identity);
    if (admission?.open?.identity != identity) return;
    admission!.statusQueryPending = false;
    // STATUS is evidence only. The exact terminal event owns promotion or
    // recovery; a status phase alone changes neither tree nor route state.
  }

  bool observePublicationTerminal(
    NativePublicationIdentity identity,
    int revision,
    int phase,
  ) {
    final admission = _admissionFor(identity);
    if (admission?.open?.identity != identity ||
        admission!.terminalPhase != null ||
        revision != admission.stageRevision ||
        (phase != 5 && phase != 6 && phase != 7)) {
      return false;
    }

    admission.terminalPhase = phase;
    _invalidateUnpublishedDescendants(admission);
    admission.drawableRevision = null;
    admission.publishingRevision = null;
    admission.statusQueryPending = false;
    for (final id in admission.stagedSnapshot?.nodes.keys ?? <NativeNodeId>[]) {
      _publicationWaiters.remove(id);
    }
    markNativeStructureChanged();
    final boundaryId = identity.boundaryNodeId;
    if (admission.supersessionPending &&
        _successorPublications[boundaryId] != null) {
      final successor = _successorPublications.remove(boundaryId)!;
      _openPublications.remove(boundaryId);
      _pendingPublications[boundaryId] = _PublicationAdmission(
        boundaryId: boundaryId,
        oldRootId: admission.oldRootId,
        candidateRootId: successor.candidateRootId,
        candidateBranch: successor.candidateBranch,
      )..releaseAbandonedRoute = admission.releaseAbandonedRoute;
    }
    _scheduleWork();
    return true;
  }

  void confirmPublicationPublishSubmitted(
    NativePublicationIdentity identity,
    int revision,
  ) {
    final admission = _admissionFor(identity);
    if (admission?.open?.identity != identity ||
        admission?.terminalPhase != null ||
        admission?.drawableRevision != revision ||
        admission?.stageRevision != revision) {
      throw StateError('Publication PUBLISH submission mismatched DRAWABLE.');
    }
    admission!.publishingRevision = revision;
    // Another independent boundary may already be drawable. Continue its
    // publication after this commit without waiting for an unrelated event.
    _scheduleWork();
  }

  void rejectPublicationPublishSubmission(
    NativePublicationIdentity identity,
    int revision,
  ) {
    final admission = _admissionFor(identity);
    if (admission?.open?.identity == identity &&
        admission?.publishingRevision == revision) {
      admission!.publishingRevision = null;
      final successor = _successorPublications[identity.boundaryNodeId];
      if (admission.supersessionPending && successor != null) {
        _successorPublications[identity.boundaryNodeId] = _PublicationAdmission(
          boundaryId: identity.boundaryNodeId,
          oldRootId: admission.oldRootId,
          candidateRootId: successor.candidateRootId,
          candidateBranch: successor.candidateBranch,
        );
        queueMutation(
          PublicationAbortMutation(identity: identity, reason: 1),
          isCurrent: () =>
              identical(
                _openPublications[identity.boundaryNodeId],
                admission,
              ) &&
              admission.terminalPhase == null,
        );
      }
    }
  }

  /// The first paired iOS route can lose its drawability while UIKit settles
  /// the pane's safe area. Admit one fresh proof for the same staged objects.
  bool handleRejectedTabPublication(
    NativePublicationIdentity identity,
    int revision,
  ) {
    final admission = _admissionFor(identity);
    final branch = admission?.candidateBranch;
    if (measurementContext?.platform != 1 ||
        admission == null ||
        admission.unpublishedAncestor != null ||
        admission.terminalPhase != null ||
        admission.supersessionPending ||
        admission.publishingRevision != null ||
        admission.oldRootId.value != 0 ||
        admission.stageRevision != revision ||
        admission.drawableRevision != revision ||
        branch == null ||
        !branch.isActive) {
      return false;
    }
    final activity = branch
        .getInheritedWidgetOfExactType<NavigationBranchActivity>();
    if (activity == null ||
        branch.widget is! Navigator ||
        branch.widget.key != activity.navigatorKey) {
      return false;
    }

    final canRestage = admission.drawableRejection == null;
    admission.drawableRevision = null;
    admission.drawableRejection = (revision: revision, canRestage: canRestage);
    if (canRestage) _scheduleWork();
    return canRestage;
  }

  bool confirmPublicationPublished(
    NativePublicationIdentity identity,
    int revision,
    NativeTreeSnapshot snapshot,
  ) {
    if (!matchesPublicationPublished(identity, revision)) return false;
    final admission = _admissionFor(identity)!;
    final publishedNodes = admission.stagedSnapshot;
    for (final dependent in <_PublicationAdmission>{
      ..._pendingPublications.values,
      ..._openPublications.values,
    }) {
      if (!identical(dependent.unpublishedAncestor, admission)) continue;
      dependent.unpublishedAncestor = null;
      if (dependent.candidateRootId.value != 0 &&
          snapshot.contains(dependent.candidateRootId)) {
        // The ancestor's canonical handoff already published this native
        // branch; opening it again would give the same node two lifetimes.
        _pendingPublications.remove(dependent.boundaryId);
      }
    }
    _publishedGenerations[identity.boundaryNodeId] = identity.publicationId;
    _openPublications.remove(identity.boundaryNodeId);
    final successor = _successorPublications.remove(identity.boundaryNodeId);
    if (successor != null) {
      _pendingPublications[identity.boundaryNodeId] = successor;
    }
    acknowledgePendingMutations(snapshot: snapshot);
    markNativeStructureChanged();
    for (final id in _publicationWaiters.keys.toList()) {
      if (publishedNodes?.contains(id) != true) continue;
      final callbacks = _publicationWaiters.remove(id)?.toList() ?? const [];
      for (final callback in callbacks) {
        callback();
      }
    }
    _scheduleWork();
    return true;
  }

  /// Reconsiders a staged Navigator's ordinary transition only after the
  /// exact native PUBLISHED proof has removed its publication hold.
  void Function() whenStagedNativeNodePublished(
    NativeNodeId id,
    void Function() published,
  ) {
    if (!isStagedNativeNode(id)) {
      throw StateError('Publication wait requires a staged native node.');
    }
    _publicationWaiters.putIfAbsent(id, () => {}).add(published);
    return () {
      _publicationWaiters[id]?.remove(published);
      if (_publicationWaiters[id]?.isEmpty ?? false) {
        _publicationWaiters.remove(id);
      }
    };
  }

  bool matchesPublicationPublished(
    NativePublicationIdentity identity,
    int revision,
  ) {
    final admission = _admissionFor(identity);
    return admission?.open?.identity == identity &&
        admission?.terminalPhase == null &&
        admission?.stageRevision == revision &&
        admission?.publishingRevision == revision &&
        admission?.drawableRevision == revision;
  }

  /// Records authoritative properties and adopts the matching controller value
  /// before notifying the native-work scheduler. The engine event guard also
  /// prevents synchronous flushing from controller/application callbacks.
  /// Later observations coalesce before a flush; desired properties remain
  /// independently owned by the element/controller (ADR-0022).
  void adoptNativeProperties(
    NativeNodeId id,
    Map<String, NativeValue> properties,
    void Function() adopt,
  ) {
    if (!_controls.containsKey(id)) return;
    _observedProperties[id] = Map.unmodifiable({
      ...?_observedProperties[id],
      ...properties,
    });
    _nativeAdoptionDepth++;
    try {
      adopt();
    } finally {
      markPropertyChanged(id);
      _nativeAdoptionDepth--;
      if (_nativeAdoptionDepth == 0 && _adoptionScheduledWork) {
        _adoptionScheduledWork = false;
        _scheduleWork();
      }
    }
  }

  /// Captures an immutable observation generation for one reconciliation.
  /// Success acknowledges only this capture; newer observations remain pending.
  /// Failure must not invoke the returned acknowledgment callback.
  ({NativeTreeSnapshot snapshot, void Function() acknowledge})
  captureNativeObservations(NativeTreeSnapshot previous) {
    final captured = Map<NativeNodeId, Map<String, NativeValue>>.unmodifiable(
      _observedProperties,
    );
    final accessoryFrames = Map.of(_observedAccessoryFrames);
    final frames = {
      for (final observation in accessoryFrames.values) ...observation,
    };
    final baseline = captured.isEmpty && frames.isEmpty
        ? previous
        : previous.update(
            upsertNodes: [
              for (final id in {...captured.keys, ...frames.keys})
                if (previous[id] case final node?)
                  node.copyWith(
                    frame: frames[id],
                    properties: captured[id] == null
                        ? null
                        : {...node.properties, ...captured[id]!},
                  ),
            ],
          );
    return (
      snapshot: baseline,
      acknowledge: () {
        for (final entry in captured.entries) {
          if (identical(_observedProperties[entry.key], entry.value)) {
            _observedProperties.remove(entry.key);
          }
        }
        for (final entry in accessoryFrames.entries) {
          if (identical(_observedAccessoryFrames[entry.key], entry.value)) {
            _observedAccessoryFrames.remove(entry.key);
          }
        }
      },
    );
  }

  /// Prepares a complete local frame projection from the currently committed
  /// presentation. The observed map is published only on native success.
  ({List<NativeMutation> frames, void Function() acknowledge})?
  prepareStandaloneAccessoryFrames(
    NativeControlElement presentation,
    Size offered,
  ) {
    final committed = _committedNativeTree;
    final id = presentation.nativeId;
    final scope = presentation.layoutNode;
    if (_full ||
        hasRangeBlockingPublication ||
        _tearingDown ||
        !_attachedPresentationRoots.contains(id) ||
        committed == null ||
        !committed.presentationRootIds.contains(id) ||
        scope is! SingleChildLayoutNode ||
        !identical(_controls[id], presentation)) {
      return null;
    }

    final copies = layoutIsolatedBoxChildren(
      scope,
      BoxConstraints.tight(offered),
    );
    if (copies == null) return null;
    final frames = <NativeNodeId, Rect>{};

    bool project(NativeNode node, LayoutNode host) {
      for (final childId in node.children) {
        final child = committed[childId];
        final element = _controls[childId];
        if (child == null ||
            child.hasNativeOwnedGeometry ||
            element == null ||
            !element.isActive ||
            !element.isActiveDescendantOf(presentation) ||
            _properties.contains(childId) ||
            _events.contains(childId) ||
            _frames.contains(childId)) {
          return false;
        }
        final projected = copies[element.layoutNode];
        if (projected == null) return false;
        final frame = _frame(projected, host);
        if (!frame.isFinite || frame.width < 0 || frame.height < 0) {
          return false;
        }
        frames[childId] = frame;
        if (!project(child, projected)) return false;
      }
      return true;
    }

    if (!project(committed[id]!, copies[scope]!) || frames.isEmpty) return null;
    return (
      frames: [
        for (final entry in frames.entries)
          SetFrameMutation(id: entry.key, frame: entry.value),
      ],
      acknowledge: () => _observedAccessoryFrames[id] = frames,
    );
  }

  NativeTreeSnapshot? _committedNativeTree;
  final Map<
    Element,
    ({
      NativeTreeSnapshot snapshot,
      NativeNodeId navigatorId,
      bool Function() hasUnreleasedTransaction,
    })
  >
  _nativeLeases = {};
  bool _tearingDown = false;
  bool get isTearingDown => _tearingDown;

  /// Whether this node belongs to a successfully committed native batch.
  /// A never-committed Navigator has no native owner to retire.
  bool hasCommittedNativeNode(NativeNodeId id) =>
      _committedNativeTree?[id] != null;
  bool _contentRootMounted = false;
  final Set<NativeNodeId> _attachedPresentationRoots = {};
  final _mountWaiters = <NativeNodeId, Map<void Function(), bool Function()>>{};

  /// Waits for a committed node beneath the application root or a committed
  /// presentation root. The presentation root itself still requires its own
  /// native preparation handshake.
  /// The returned function cancels this one-shot registration.
  void Function() whenNativeNodeMounted(
    NativeNodeId id,
    void Function() ready, {
    bool Function(NativeNode)? committedGeometry,
  }) {
    if (!mounted || (id != nativeId && !_controls.containsKey(id))) {
      throw StateError('Mount readiness requires a live node in this root.');
    }
    var pending = true;
    void invoke() {
      if (!pending) return;
      pending = false;
      ready();
    }

    _mountWaiters.putIfAbsent(id, () => {})[invoke] = () {
      if (committedGeometry == null) return _hasMountedNativePath(id);
      final node = _committedNativeTree?[id];
      return _contentRootMounted &&
          _attachedPresentationRoots.contains(id) &&
          node != null &&
          committedGeometry(node);
    };
    _notifyNativeMounts();
    return () {
      pending = false;
      _mountWaiters[id]?.remove(invoke);
      if (_mountWaiters[id]?.isEmpty ?? false) _mountWaiters.remove(id);
    };
  }

  /// Bootstrap calls this only after mount_content_root succeeds.
  void didMountNativeContentRoot() {
    if (!mounted || _committedNativeTree?.rootId != nativeId) {
      throw StateError('Native content mounting requires a committed root.');
    }
    _contentRootMounted = true;
    _notifyNativeMounts();
  }

  /// A route contentReady commit or a selected pane's native viewport proves
  /// attachment. A registry commit alone cannot admit a nested Navigator.
  void didAttachNativePresentationRoot(NativeNodeId id) {
    if (!mounted || !_controls.containsKey(id)) return;
    _attachedPresentationRoots.add(id);
    _notifyNativeMounts();
  }

  bool _hasMountedNativePath(NativeNodeId id) {
    if (!_contentRootMounted || !mounted) return false;
    if (id != nativeId && !_controls.containsKey(id)) return false;
    final tree = _committedNativeTree;
    if (tree == null) return false;
    final staged = _admissionForNode(id)?.stagedSnapshot;
    if (staged != null && staged[id] != null) {
      NativeNodeId? current = id;
      while (current != null) {
        if (current == staged.rootId) return true;
        if (current != id && staged.presentationRootIds.contains(current)) {
          return _attachedPresentationRoots.contains(current);
        }
        current = staged[current]?.parentId;
      }
      return false;
    }
    if (tree[id] == null) return false;
    NativeNodeId? current = id;
    while (current != null) {
      if (current == nativeId) return true;
      if (current != id && tree.presentationRootIds.contains(current)) {
        return _attachedPresentationRoots.contains(current);
      }
      current = tree[current]?.parentId;
    }
    return false;
  }

  void _notifyNativeMounts() {
    for (final id in _mountWaiters.keys.toList()) {
      final callbacks = _mountWaiters[id]?.keys.toList() ?? const [];
      for (final callback in callbacks) {
        // A previous callback may cancel another waiter or remove its node.
        if (_mountWaiters[id]?[callback]?.call() != true) continue;
        _mountWaiters[id]?.remove(callback);
        callback();
      }
      if (_mountWaiters[id]?.isEmpty ?? false) _mountWaiters.remove(id);
    }
  }

  /// Queues an out-of-band mutation for the next ordinary engine commit.
  ///
  /// [isCurrent] is an optional side-effect-free eligibility check evaluated
  /// when pending work is staged, including after rollback. Obsolete commands
  /// and their callbacks are discarded together. A batch already in flight is
  /// immutable; observations arriving later cannot rewrite its outcome.
  void queueMutation(
    NativeMutation mutation, {
    bool Function()? isCurrent,
    void Function()? onSuccess,
    void Function()? onFailure,
    bool acknowledgesFailedDestination = false,
  }) {
    _pendingMutations.add((
      mutation: mutation,
      isCurrent: isCurrent,
      onSuccess: onSuccess,
      onFailure: onFailure,
      acknowledgesFailedDestination: acknowledgesFailedDestination,
    ));
    _scheduleWork();
  }

  /// Stages pending commands after ordinary materialization has completed.
  List<NativeMutation> stagePendingMutations({
    Set<NativeNodeId> excludedNodeIds = const {},
  }) {
    if (_stagedMutations.isEmpty && _pendingMutations.isNotEmpty) {
      // Finish validation before mutating either queue. If a predicate throws,
      // commands and callbacks remain available for diagnosis/retry.
      final eligible = <_QueuedMutation>[];
      final withheld = <_QueuedMutation>[];
      for (final entry in _pendingMutations) {
        if (!(entry.isCurrent?.call() ?? true)) continue;
        final target = _mutationTarget(entry.mutation);
        if (excludedNodeIds.isNotEmpty &&
            (target == null || excludedNodeIds.contains(target))) {
          withheld.add(entry);
        } else {
          eligible.add(entry);
        }
      }
      _stagedMutations.addAll(eligible);
      _pendingMutations
        ..clear()
        ..addAll(withheld);
    }
    return List.unmodifiable(_stagedMutations.map((entry) => entry.mutation));
  }

  /// ABORT and QUERY_STATUS each have a single-record native envelope.
  NativeMutation? stagePublicationTerminalControl() {
    if (_stagedMutations.isNotEmpty) {
      throw StateError('A native batch is already staged.');
    }
    final remaining = <_QueuedMutation>[];
    _QueuedMutation? control;
    for (final entry in _pendingMutations) {
      final mutation = entry.mutation;
      if (mutation is PublicationAbortMutation ||
          mutation is PublicationQueryStatusMutation) {
        if (!(entry.isCurrent?.call() ?? true)) continue;
        if (control == null) {
          control = entry;
          continue;
        }
      }
      remaining.add(entry);
    }
    _pendingMutations
      ..clear()
      ..addAll(remaining);
    if (control == null) return null;
    _stagedMutations.add(control);
    return control.mutation;
  }

  /// Lets a leased Navigator acknowledge a native terminal outcome before a
  /// replacement publication can remove its still-owned native branch.
  List<NativeMutation> stageRetiredNavigationAcknowledgements() {
    final leasedNavigators = _nativeLeases.values
        .map((lease) => lease.navigatorId)
        .toSet();
    return _stageNavigationControls(
      (_, command) =>
          command.action == NativeNavigationAction.acknowledgeSettlement &&
          leasedNavigators.contains(NativeNodeId(command.identity.navigatorId)),
    );
  }

  /// The sole ADR-0035 exception to the failed projection barrier.
  List<NativeMutation> stageFailedDestinationControls(
    NativeTreeSnapshot committed,
  ) {
    if (_stagedMutations.isNotEmpty || _pendingMutations.isEmpty) {
      return const [];
    }

    return _stageNavigationControls(
      (entry, command) =>
          committed[NativeNodeId(command.identity.navigatorId)] != null &&
          (command.action == NativeNavigationAction.failPreparation ||
              (entry.acknowledgesFailedDestination &&
                  command.action ==
                      NativeNavigationAction.acknowledgeSettlement &&
                  command.outcome == NavigationOutcome.rolledBack)),
    );
  }

  List<NativeMutation> _stageNavigationControls(
    bool Function(_QueuedMutation, NativeNavigationCommand) admit,
  ) {
    if (_stagedMutations.isNotEmpty) {
      throw StateError('A native batch is already staged.');
    }

    final eligible = <_QueuedMutation>[];
    final remaining = <_QueuedMutation>[];
    for (final entry in _pendingMutations) {
      final mutation = entry.mutation;
      if (mutation is NavigationMutation && admit(entry, mutation.command)) {
        if (entry.isCurrent?.call() ?? true) eligible.add(entry);
      } else {
        remaining.add(entry);
      }
    }

    _pendingMutations
      ..clear()
      ..addAll(remaining);
    _stagedMutations.addAll(eligible);
    return List.unmodifiable(eligible.map((entry) => entry.mutation));
  }

  bool publicationWaitsForRetainedNavigation(
    NativePublicationIdentity identity,
  ) {
    final admission = _admissionFor(identity);
    if (admission == null) return false;

    for (final lease in _nativeLeases.values) {
      if (lease.navigatorId == admission.oldRootId &&
          lease.hasUnreleasedTransaction()) {
        return true;
      }
    }
    return false;
  }

  /// Selects candidate navigation preparation without taking B's pending work.
  List<NativeMutation> stagePublicationMutations(
    Set<NativeNodeId> candidateIds, {
    bool deferContentReady = false,
  }) {
    if (_stagedMutations.isNotEmpty) {
      throw StateError('A native batch is already staged.');
    }
    final eligible = <_QueuedMutation>[];
    final remaining = <_QueuedMutation>[];
    for (final entry in _pendingMutations) {
      if (!(entry.isCurrent?.call() ?? true)) continue;
      final mutation = entry.mutation;
      // STAGE accepts route preparation controls. Scroll and other ordinary
      // effects wait for the candidate to become part of the published tree.
      if (mutation is NavigationMutation &&
          (mutation.command.action == NativeNavigationAction.prepare ||
              mutation.command.action == NativeNavigationAction.contentReady) &&
          candidateIds.contains(
            NativeNodeId(mutation.command.identity.navigatorId),
          )) {
        eligible.add(entry);
      } else {
        remaining.add(entry);
      }
    }
    bool isContentReady(_QueuedMutation entry) =>
        entry.mutation is NavigationMutation &&
        (entry.mutation as NavigationMutation).command.action ==
            NativeNavigationAction.contentReady;

    final hasOtherMutation = eligible.any((entry) => !isContentReady(entry));
    final candidate = <_QueuedMutation>[];
    for (final entry in eligible) {
      if (isContentReady(entry) &&
          (deferContentReady || hasOtherMutation || candidate.isNotEmpty)) {
        remaining.add(entry);
      } else {
        candidate.add(entry);
      }
    }
    _pendingMutations
      ..clear()
      ..addAll(remaining);
    _stagedMutations.addAll(candidate);
    return List.unmodifiable(candidate.map((entry) => entry.mutation));
  }

  /// Acknowledges this captured batch before callbacks can enqueue more work.
  void acknowledgePendingMutations({NativeTreeSnapshot? snapshot}) {
    if (snapshot != null) _committedNativeTree = snapshot;
    final completed = List<_QueuedMutation>.of(_stagedMutations);
    _stagedMutations.clear();
    for (final entry in completed) {
      entry.onSuccess?.call();
    }
    _notifyNativeMounts();
  }

  /// Restores commands and their callbacks before notifying failed attempts.
  /// Retry staging revalidates eligibility against the latest logical state.
  void rollbackPendingMutations() {
    final failed = List<_QueuedMutation>.of(_stagedMutations);
    _pendingMutations.insertAll(0, failed);
    _stagedMutations.clear();
    for (final entry in failed) {
      entry.onFailure?.call();
    }
  }

  /// Takes and stages any queued out-of-band native mutations.
  List<NativeMutation> takePendingMutations() => stagePendingMutations();

  NativeNodeId? _mutationTarget(NativeMutation mutation) => switch (mutation) {
    NavigationMutation(:final command) => NativeNodeId(
      command.identity.navigatorId,
    ),
    PublicationQueryStatusMutation(:final identity) => identity.boundaryNodeId,
    PublicationAbortMutation(:final identity) => identity.boundaryNodeId,
    ScrollToMutation(:final id) => id,
    CorrectScrollOffsetMutation(:final id) => id,
    SearchActiveMutation(:final id) => id,
    MenuActiveMutation(:final id) => id,
    EnsureVisibleMutation(:final id) => id,
    SetPropertyMutation(:final id) => id,
    _ => null,
  };

  /// Marks event registrations for [id] as dirty.
  void markEventsChanged(NativeNodeId id) {
    _events.add(id);
    _scheduleWork();
  }

  @override
  void update(covariant NativeControlRoot newWidget) {
    if (newWidget.navigationSessionEpoch != navigationSessionEpoch) {
      throw StateError(
        'A navigation session epoch requires a new application root.',
      );
    }
    final oldScale = textScaleFactor;
    super.update(newWidget);
    if (oldScale == newWidget.textScaleFactor) {
      return;
    }

    // Text scale is an environment input to intrinsic geometry. Existing text
    // nodes must be invalidated even when their Text widget configuration did
    // not change. MeasurementRequest already includes this value in cache
    // identity, so the next layout naturally bypasses stale cache entries.
    for (final control in _controls.values) {
      if (control.hasNativeOwnedGeometry) continue;
      final node = control.layoutNode;
      if (node is IntrinsicLeafLayoutNode) {
        if (control is NativeControlElement) {
          control.control.updateLayoutContext(control, node, this);
        } else {
          node.textScaleFactor = newWidget.textScaleFactor;
        }
      }
    }
  }

  /// Allocates a new unique native node identifier.
  NativeNodeId allocateId() => _ids.allocate();

  /// Registers a native control/host element with this root.
  void registerControl(NativeNodeId id, NativeHostElement element) {
    _controls[id] = element;
    markNativeStructureChanged();
  }

  /// Adds a non-route native presentation to the existing layout owner.
  void attachPresentationLayout(NativeHostElement element) {
    if (!element.isPresentationRoot) {
      throw StateError('Detached layout requires a presentation root.');
    }
    (layoutNode as _NativeRootLayout).addPresentation(
      element.nativeId,
      element.layoutNode,
    );
  }

  /// Identifies the nearest presentation on the failing node's layout path.
  NavigationActivity? navigationActivityForLayoutFailure(LayoutNode node) {
    final ancestors = Set<LayoutNode>.identity();
    for (
      LayoutNode? current = node;
      current != null;
      current = current.parent
    ) {
      ancestors.add(current);
    }

    NativePresentationRoot? presentation;
    var depth = -1;
    for (final control in _controls.values.whereType<NativeControlElement>()) {
      if (control.widget case final NativePresentationRoot candidate) {
        final layout = control._layoutNode;
        if (layout != null &&
            layout.depth > depth &&
            ancestors.contains(layout)) {
          presentation = candidate;
          depth = layout.depth;
        }
      }
    }
    final content = presentation?.content;
    return content is NavigationActivity ? content : null;
  }

  /// Unregisters a native control/host element from this root.
  void unregisterControl(NativeNodeId id) {
    (layoutNode as _NativeRootLayout).removePresentation(id);
    _controls.remove(id);
    _attachedPresentationRoots.remove(id);
    _mountWaiters.remove(id);
    _observedProperties.remove(id);
    _observedAccessoryFrames.remove(id);
    _pendingMutations.removeWhere(
      (entry) => switch (entry.mutation) {
        ScrollToMutation(id: final target) ||
        CorrectScrollOffsetMutation(id: final target) ||
        EnsureVisibleMutation(id: final target) => target == id,
        _ => false,
      },
    );
    markNativeStructureChanged();
  }

  /// Marks a property on a native node as changed.
  void markPropertyChanged(NativeNodeId id) {
    _properties.add(id);
    _scheduleWork();
  }

  /// Claims the root's single logical focus slot for [client].
  ///
  /// Native editor focus is exclusive on both supported platforms. Mirroring
  /// that invariant here prevents multiple `autofocus` controls from becoming
  /// logically focused before the native hierarchy has finished mounting.
  /// Explicit requests transfer the slot; later autofocus requests do not
  /// displace the first autofocus winner.
  ///
  /// Autofocus also does not apply on a page (route) where any control has
  /// already held focus, matching Flutter's FocusScopeNode.autofocus, which
  /// applies only while the scope has no focused child. A lazily rebuilt
  /// `autofocus` editor must not take focus back after the user moved on or
  /// dismissed the keyboard.
  bool claimFocus(FocusClient client, {bool autofocus = false}) {
    if (client is Element && !isIndexedStackBranchVisible(client as Element)) {
      return false;
    }
    final previous = _focusedClient;
    if (identical(previous, client)) return true;

    final scope = _focusScopeOf(client);
    if (autofocus && (previous != null || _focusedScopes[scope] == true)) {
      return false;
    }

    _focusedClient = client;
    _focusedScopes[scope] = true;
    previous?.resignNativeFocus();
    return true;
  }

  /// Pages on which a control has held focus. Weak, so popped routes are
  /// released with their elements.
  final Expando<bool> _focusedScopes = Expando<bool>('focusedScopes');

  /// The page a client belongs to: its route's activity element, or this root
  /// when it is not inside a navigator route.
  Object _focusScopeOf(FocusClient client) {
    if (client is! Element) return this;
    return (client as Element)
            .getElementForInheritedWidgetOfExactType<NavigationActivity>() ??
        this;
  }

  /// The client that currently owns the logical focus slot, if any.
  FocusClient? get focusedClient => _focusedClient;

  /// Releases the logical focus slot when it is still owned by [client].
  void releaseFocus(FocusClient client) {
    if (identical(_focusedClient, client)) {
      _focusedClient = null;
    }
  }

  @override
  void mount(Element? parent, Object? newSlot) {
    if (parent != null) {
      throw StateError(
        'NativeControlRoot is an application bootstrap root, not a nested widget.',
      );
    }
    super.mount(parent, newSlot);
  }

  @override
  void deactivate() {
    _tearingDown = true;
    super.deactivate();
  }

  @override
  void unmount() {
    // Runtime teardown has already reset the native host at this point.
    _refillFailure = null;
    for (final admission in [
      ..._openPublications.values,
      ..._pendingPublications.values,
      ..._successorPublications.values,
    ]) {
      admission.releaseAbandonedRouteWithNativeProof();
    }
    for (final branch in _nativeLeases.keys.toList()) {
      deactivateChild(branch);
    }
    _nativeLeases.clear();
    _mountWaiters.clear();
    _publicationWaiters.clear();
    _attachedPresentationRoots.clear();
    _contentRootMounted = false;
    _committedNativeTree = null;
    super.unmount();
  }

  /// Retains one native-owned branch after its logical Navigator ancestry has
  /// been removed. The ordinary snapshot/differ keeps its existing native IDs
  /// until the matching adapter proves that it released the entire scope.
  void retainNativeBranch(
    Element branch, {
    required NativeNodeId navigatorId,
    required bool Function() hasUnreleasedTransaction,
  }) {
    final parent = branch.parent;
    if (parent is! ComponentElement) {
      throw StateError('Native retirement requires a component-owned branch.');
    }
    final snapshot = _lastDesired ?? _committedNativeTree;
    if (snapshot == null) {
      throw StateError('Native retirement requires a materialized snapshot.');
    }
    parent.detachChildForNativeLease(branch);
    branch.attachToNativeLease(this);
    _nativeLeases[branch] = (
      snapshot: snapshot,
      navigatorId: navigatorId,
      hasUnreleasedTransaction: hasUnreleasedTransaction,
    );
    markNativeStructureChanged();
    _scheduleWork();
  }

  /// Drops the lease only after the scoped native terminal release proof.
  void releaseNativeBranch(Element branch) {
    if (_nativeLeases.remove(branch) == null) return;
    deactivateChild(branch);
    markNativeStructureChanged();
    _scheduleWork();
  }

  @override
  void markNativeGeometryChanged([LayoutElement? source]) {
    final focused = _focusedClient;
    if (focused is FocusedVisibilityClient) {
      (focused as FocusedVisibilityClient).scheduleVisibilityCheck();
    }
    if (_full) return;

    // Direct native-leaf measurement callbacks do not currently carry their
    // owning Element. Conservatively mark all existing native frames in that
    // case, while still avoiding full logical-tree materialization.
    if (source == null) {
      _frames.add(nativeId);
      _frames.addAll(_controls.keys);
      return;
    }

    if (identical(source, this)) {
      _frames.add(nativeId);
    }
    _collectNativeFrameIds(source);
  }

  @override
  void markNativeStructureChanged() {
    _full = true;
  }

  void _collectNativeFrameIds(Element element) {
    if (element is NativeHostElement && element.isNativeContainer) {
      _frames.add(element.nativeId);
    }
    element.visitChildren(_collectNativeFrameIds);
  }

  /// Resolves a stable descriptor against the latest callback configuration.
  void dispatchEvent(NativeEventDescriptor descriptor, [Object? payload]) {
    final control = _controls[descriptor.nodeId];
    if (control == null) return;
    // Native lifecycle events still reach covered and hidden controls so they
    // can release focus and editing state. User actions require current route
    // and branch eligibility.
    if ((descriptor.eventType == 'onPressed' ||
            descriptor.eventType == 'onTap' ||
            descriptor.eventType == 'onTrailingTap' ||
            descriptor.eventType == 'groupedListAction' ||
            descriptor.eventType == 'onLongPress' ||
            descriptor.eventType == 'tabIntent' ||
            descriptor.eventType == 'nativeMenuSelect') &&
        (!isIndexedStackBranchVisible(control) ||
            !NavigationActivity.acceptsNativeAction(control))) {
      return;
    }
    final callback = control.callbacks[descriptor.eventType];
    if (callback == null) return;
    if (callback is void Function([Object?])) {
      callback(payload);
    } else if (callback is void Function(Object?)) {
      callback(payload);
    } else if (callback is void Function()) {
      callback();
    } else {
      try {
        Function.apply(callback, payload != null ? [payload] : const []);
      } catch (_) {
        Function.apply(callback, const []);
      }
    }
  }

  /// Moves focus to the next eligible client in logical tree order.
  ///
  /// The traversal wraps at the edge, matching Flutter's default closed-loop
  /// focus-scope behavior. Clients that are no longer in the mounted tree are
  /// absent from this walk; mounted clients decide whether their current
  /// enabled/focusable state admits them as a destination.
  bool traverseFocus(FocusClient current, {required bool forward}) {
    final clients = <FocusClient>[];

    void collect(Element element) {
      if (element is FocusClient) {
        clients.add(element as FocusClient);
      }
      element.visitChildren(collect);
    }

    visitChildren(collect);
    final currentIndex = clients.indexWhere(
      (client) => identical(client, current),
    );
    if (currentIndex < 0 || clients.length < 2) return false;

    for (var distance = 1; distance < clients.length; distance += 1) {
      final offset = forward ? distance : -distance;
      final candidateIndex = (currentIndex + offset) % clients.length;
      final candidate = clients[candidateIndex];
      if (!candidate.isEligibleForFocusTraversal) continue;

      // Keep logical focus notifications in the conventional
      // old-false/new-true order.
      current.resignNativeFocus();
      candidate.requestNativeFocus(restoreSelection: true);
      final currentHost = current is NativeHostElement
          ? current as NativeHostElement
          : null;
      final candidateHost = candidate is NativeHostElement
          ? candidate as NativeHostElement
          : null;
      if (currentHost != null && candidateHost != null) {
        // Composition may already have dirtied the old editor before traversal.
        // Reorder the retained-node changes explicitly so the host focuses the
        // destination before applying the old editor's stale false value. That
        // direct responder transfer keeps the active IME open.
        _properties
          ..remove(candidateHost.nativeId)
          ..remove(currentHost.nativeId)
          ..add(candidateHost.nativeId)
          ..add(currentHost.nativeId);
      }
      return true;
    }
    return false;
  }

  void _requireResolvedGeometry(LayoutNode node) {
    if (node.needsLayout || !node.hasSize) {
      throw StateError(
        'Cannot materialise native geometry for unresolved layout node $node. '
        'Layout must complete successfully before native materialisation.',
      );
    }
  }

  bool _isNativePublished(NativeHostElement element) {
    for (
      Element? ancestor = element.parent;
      ancestor != null;
      ancestor = ancestor.parent
    ) {
      if (ancestor is NativeControlElement &&
          !ancestor.publishesNativeChildren) {
        return false;
      }
    }
    return true;
  }

  NativeHostElement? _findNearestNativeAncestor(Element element) {
    Element? current = element.parent;
    while (current != null && current != this) {
      if (current is NativeHostElement && current.isNativeContainer) {
        return current;
      }
      current = current.parent;
    }
    return null;
  }

  List<NativeNodeId> _immediateNativeChildren(Element container) {
    final result = <NativeNodeId>[];
    void visit(Element e) {
      if (e is NativeHostElement && e.isNativeContainer) {
        if (!e.isPresentationRoot) result.add(e.nativeId);
        return;
      }
      e.visitChildren(visit);
    }

    if (container is! NativeControlElement ||
        container.publishesNativeChildren) {
      container.visitChildren(visit);
    }
    return result;
  }

  Rect _frame(LayoutNode node, [LayoutNode? ancestorLayoutNode]) {
    _requireResolvedGeometry(node);
    final targetAncestor = ancestorLayoutNode ?? layoutNode;
    var offset = Offset.zero;
    LayoutNode? current = node;
    while (current != null && current != targetAncestor) {
      final data = current.parentData;
      if (data is BoxParentData) offset += data.offset;
      current = current.parent;
    }
    if (current == null) {
      throw StateError('Native leaf is detached from content layout.');
    }
    return Rect.fromLTWH(
      offset.dx,
      offset.dy,
      node.size.width,
      node.size.height,
    );
  }

  /// Paint projection only: preserve original Dart values while adapting an old
  /// host's integer-only boundary. No native read or measurement is performed.
  Color colorForHost(Color color) {
    final android = measurementContext?.platform == 2;
    color = color.forColorPlatform(android: android);
    if (color.requiresAndroidColorHost &&
        (colorSnapshotService?.version ?? 0) < 2) {
      throw UnsupportedError(
        'Android native colors require color host capability 2. Rebuild the native host.',
      );
    }
    if ((colorSnapshotService?.version ?? 0) >= 1) return color;
    if (color.isAdaptiveColor && measurementContext?.platform != 2) {
      throw UnsupportedError(
        'Adaptive iOS colors require color host capability 1. Rebuild the native host.',
      );
    }
    final numeric = color.isAdaptiveColor
        ? color.resolveAndroidFallback()
        : color;
    return Color(numeric.withValues(colorSpace: ColorSpace.sRGB).toARGB32());
  }

  NativeValue _projectColorValue(NativeValue value) {
    if (value is NativeColorDescriptionValue) {
      return NativeValue.fromColor(colorForHost(value.value));
    }
    if (value is NativeAttributedTextValue &&
        value.value.runs.any((run) => run.colorValue != null)) {
      return NativeValue.attributedText(
        NativeAttributedText(
          text: value.value.text,
          runs: [
            for (final run in value.value.runs)
              NativeTextRun(
                start: run.start,
                end: run.end,
                fontSize: run.fontSize,
                fontWeight: run.fontWeight,
                fontStyle: run.fontStyle,
                fontFamily: run.fontFamily,
                color: run.colorValue == null
                    ? run.color
                    : ((colorSnapshotService?.version ?? 0) < 1
                          ? colorForHost(run.colorValue!).toARGB32()
                          : null),
                colorValue:
                    run.colorValue == null ||
                        (colorSnapshotService?.version ?? 0) < 1
                    ? null
                    : colorForHost(run.colorValue!),
              ),
          ],
        ),
      );
    }
    return value;
  }

  Map<String, NativeValue> _projectedProperties(NativeHostElement element) {
    if (measurementContext?.platform != 2 &&
        ['UIButton', 'AppBarIconButton'].contains(element.viewType.value)) {
      for (final name in [
        'textColor',
        'buttonIconColor',
        if (element.viewType.value == 'AppBarIconButton') 'buttonBackground',
      ]) {
        final value = element.properties[name];
        if (value is NativeColorDescriptionValue &&
            !value.value.forColorPlatform(android: false).canBeIOSViewTint) {
          throw UnsupportedError(
            'A transformed IOSSystemColor.tintColor cannot define a button tint that it resolves from. Resolve an explicit numeric snapshot or use an alpha-only withValues change.',
          );
        }
      }
    }
    final properties = {
      for (final entry in element.properties.entries)
        entry.key: _projectColorValue(entry.value),
    };
    if (isIndexedStackBranchVisible(element, localProjection: true)) {
      return properties;
    }
    return {...properties, 'hidden': const NativeBoolValue(true)};
  }

  NativeNode _node(NativeHostElement element) {
    final parent = _findNearestNativeAncestor(element);
    final parentId = element.isPresentationRoot
        ? null
        : parent?.nativeId ?? nativeId;
    final children = _immediateNativeChildren(element);
    if (element.hasNativeOwnedGeometry) {
      if ((children.isNotEmpty && element.viewType.value != 'AppBar') ||
          parentId == null) {
        throw StateError(
          'Native items require a parent; only AppBar can contain items.',
        );
      }
      return NativeNode.nativeItem(
        id: element.nativeId,
        viewType: element.viewType,
        children: children,
        parentId: parentId,
        properties: _projectedProperties(element),
        eventTypes: element.callbacks.keys.toSet(),
      );
    }
    return NativeNode(
      id: element.nativeId,
      viewType: element.viewType,
      parentId: parentId,
      frame: _elementFrame(element),
      properties: _projectedProperties(element),
      eventTypes: element.callbacks.keys.toSet(),
      children: children.isEmpty ? null : children,
    );
  }

  Rect _elementFrame(NativeHostElement element) {
    if (element.isPresentationRoot) {
      _requireResolvedGeometry(element.layoutNode);
      final size = element.layoutNode.size;
      return Rect.fromLTWH(0, 0, size.width, size.height);
    }
    final parent = _findNearestNativeAncestor(element);
    return _frame(element.layoutNode, parent?.layoutNode ?? layoutNode);
  }

  NativeNode _rootNode({List<NativeNodeId>? children}) {
    _requireResolvedGeometry(layoutNode);
    return NativeNode(
      id: nativeId,
      viewType: const NativeViewType('UIView'),
      frame: Rect.fromLTWH(0, 0, layoutNode.size.width, layoutNode.size.height),
      children: children,
    );
  }

  Set<NativeNodeId> _leasedNativeIds() {
    final ids = <NativeNodeId>{};
    for (final branch in _nativeLeases.keys) {
      void collect(Element element) {
        if (element is NativeHostElement && element.isNativeContainer) {
          ids.add(element.nativeId);
        }
        element.visitChildren(collect);
      }

      collect(branch);
    }
    return ids;
  }

  /// Full materialisation remains available as an independent diff oracle.
  NativeTreeSnapshot materialise(Element rootElement) {
    if (!identical(rootElement, this)) {
      throw StateError('Wrong materialisation root.');
    }
    _requireReadyControls();
    final leasedIds = _leasedNativeIds();
    final live = <NativeNodeId, NativeNode>{
      nativeId: _rootNode(children: _immediateNativeChildren(this)),
      for (final element in _controls.values)
        if (!leasedIds.contains(element.nativeId) &&
            _isNativePublished(element))
          element.nativeId: _node(element),
    };
    final restoredParents = <NativeNodeId>{};
    for (final lease in _nativeLeases.values) {
      final snapshot = lease.snapshot;
      for (final id in leasedIds) {
        final old = snapshot[id];
        if (old == null || live.containsKey(id) || !_controls.containsKey(id)) {
          continue;
        }
        live[id] = old;
        if (old.parentId != null) restoredParents.add(old.parentId!);
        var parentId = old.parentId;
        while (parentId != null && parentId != nativeId) {
          if (live.containsKey(parentId)) break;
          final ancestor = snapshot[parentId];
          if (ancestor == null) {
            throw StateError('Retained native node has no snapshot ancestor.');
          }
          live[parentId] = ancestor;
          if (ancestor.parentId != null) {
            restoredParents.add(ancestor.parentId!);
          }
          parentId = ancestor.parentId;
        }
      }
    }
    // Keep the live Element order, then restore leased children at their old
    // positions. Iterating the node registry would move unaffected siblings
    // when a retiring branch is appended to the retained snapshot.
    final children = <NativeNodeId, List<NativeNodeId>>{
      for (final entry in live.entries)
        entry.key: [
          for (final id in entry.value.children)
            if (live[id]?.parentId == entry.key) id,
        ],
    };
    for (final lease in _nativeLeases.values) {
      final snapshot = lease.snapshot;
      for (final parentId in restoredParents) {
        if (!live.containsKey(parentId)) continue;
        final previous = snapshot[parentId]?.children;
        if (previous == null) continue;
        final ordered = children[parentId]!;
        for (var index = 0; index < previous.length; index++) {
          final id = previous[index];
          if (live[id]?.parentId != parentId || ordered.contains(id)) {
            continue;
          }
          final successor = previous
              .skip(index + 1)
              .where(ordered.contains)
              .firstOrNull;
          if (successor != null) {
            ordered.insert(ordered.indexOf(successor), id);
            continue;
          }
          final predecessor = previous
              .take(index)
              .toList()
              .reversed
              .where(ordered.contains)
              .firstOrNull;
          if (predecessor != null) {
            ordered.insert(ordered.indexOf(predecessor) + 1, id);
          } else {
            ordered.add(id);
          }
        }
      }
    }
    for (final node in live.values) {
      final parentId = node.parentId;
      if (parentId != null && live.containsKey(parentId)) {
        final ordered = children[parentId]!;
        if (!ordered.contains(node.id)) ordered.add(node.id);
      }
    }
    return NativeTreeSnapshot(
      rootId: nativeId,
      presentationRootIds: {
        for (final entry in live.entries)
          if (entry.key != nativeId && entry.value.parentId == null) entry.key,
      },
      nodes: {
        for (final entry in live.entries)
          entry.key: entry.value.copyWith(
            children: children[entry.key] ?? const [],
          ),
      },
    );
  }

  NativeTreeSnapshot materialiseIncremental(NativeTreeSnapshot previous) {
    _requireReadyControls();
    // Failed commits retry against the same committed base, including any new
    // dirtiness accumulated since failure. Never acknowledge work on speculation.
    if (identical(previous, _lastBase) && !identical(previous, _lastDesired)) {
      _full = true;
    }
    final NativeTreeSnapshot next;
    if (_full || previous.isEmpty || !identical(previous, _lastDesired)) {
      next = materialise(this);
      _lastChanges = NativeChangeSet.full;
      materializedNodeCount = next.nodeCount;
    } else {
      // Geometry invalidation is intentionally conservative: a relayout boundary
      // may include native descendants whose frames ultimately remain unchanged.
      // Resolve the candidate frames against the committed snapshot before
      // publishing NativeChangeSet metadata so incremental diffing only inspects
      // nodes whose frame actually changed.
      final leasedIds = _leasedNativeIds();
      final changedFrames = <NativeNodeId, Rect>{};
      for (final id in _frames) {
        // A leased branch is a frozen native snapshot until exact terminal
        // release; its layout nodes no longer belong to the live content tree.
        if (leasedIds.contains(id)) continue;
        final registered = _controls[id];
        if (registered != null && !_isNativePublished(registered)) continue;
        final existing = previous[id];
        if (existing == null) {
          throw StateError(
            'Incremental native materialization referenced unknown node $id.',
          );
        }

        if (existing.hasNativeOwnedGeometry) continue;

        final Rect frame;
        if (id == nativeId) {
          frame = _rootNode().frame;
        } else {
          final element = _controls[id];
          if (element == null) {
            throw StateError(
              'Incremental native materialization referenced detached node $id.',
            );
          }
          frame = _elementFrame(element);
        }

        if (frame != existing.dartFrame) {
          changedFrames[id] = frame;
        }
      }

      final frameChangedNodeIds = changedFrames.keys.toSet();
      final propertyChangedNodeIds = _properties
          .difference(leasedIds)
          .where(
            (id) => _controls[id] == null || _isNativePublished(_controls[id]!),
          )
          .toSet();
      final eventChangedNodeIds = _events
          .difference(leasedIds)
          .where(
            (id) => _controls[id] == null || _isNativePublished(_controls[id]!),
          )
          .toSet();
      final ids = {
        ...frameChangedNodeIds,
        ...propertyChangedNodeIds,
        ...eventChangedNodeIds,
      };

      next = previous.update(
        upsertNodes: ids.map((id) {
          final existing = previous[id];
          if (existing == null) {
            throw StateError(
              'Incremental native materialization referenced unknown node $id.',
            );
          }

          if (id == nativeId) {
            return existing.copyWith(frame: changedFrames[id]);
          }

          final element = _controls[id];
          if (element == null) {
            throw StateError(
              'Incremental native materialization referenced detached node $id.',
            );
          }

          return existing.copyWith(
            frame: changedFrames[id],
            properties: propertyChangedNodeIds.contains(id)
                ? _projectedProperties(element)
                : null,
            eventTypes: eventChangedNodeIds.contains(id)
                ? element.callbacks.keys.toSet()
                : null,
          );
        }),
      );
      _lastChanges = NativeChangeSet(
        frameChangedNodeIds: {
          ...frameChangedNodeIds,
          for (final frames in _observedAccessoryFrames.values) ...frames.keys,
        },
        propertyChangedNodeIds: propertyChangedNodeIds,
        eventChangedNodeIds: eventChangedNodeIds,
      );
      materializedNodeCount = ids.length;
    }
    _lastBase = previous;
    _lastDesired = next;
    _full = false;
    _frames.clear();
    _properties.clear();
    _events.clear();
    return next;
  }
}

bool _sameMap(Map<String, NativeValue> a, Map<String, NativeValue> b) =>
    a.length == b.length && a.entries.every((e) => b[e.key] == e.value);
bool _sameSet<T>(Set<T> a, Set<T> b) =>
    a.length == b.length && a.containsAll(b);
bool _sameNativeIds(List<NativeNodeId> a, List<NativeNodeId> b) =>
    a.length == b.length &&
    List.generate(
      a.length,
      (index) => a[index] == b[index],
    ).every((same) => same);
