import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'focus_node.dart';
import 'layout_element.dart';

/// Internal native-leaf and container contract. Identity belongs to the mounted element.
abstract class NativeControl extends Widget {
  const NativeControl({super.key, this.child});

  /// The widget below this widget in the tree, or `null` if this is a leaf control.
  final Widget? child;

  NativeViewType get viewType;
  Map<String, NativeValue> get properties;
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
}

class NativeControlElement extends NativeHostElement {
  NativeControlElement(NativeControl super.widget);
  @override
  late final NativeNodeId nativeId;
  late final NativeControlRootElement _root;
  LayoutNode? _layoutNode;
  Element? _child;
  Map<String, NativeValue>? _lastProperties;

  /// The child element of this native control element, or `null`.
  Element? get child => _child;

  @override
  LayoutNode get layoutNode {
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
    final props = control.computeProperties(this);
    _lastProperties = props;
    return props;
  }

  @override
  Map<String, Function> get callbacks => control.callbacks;

  NativeControlRootElement get root => _root;

  @override
  void performRebuild() {
    super.performRebuild();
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
    _layoutNode = control.createLayoutNode(_root);
    nativeId = _root._ids.allocate();
    _root._controls[nativeId] = this;
    _root.markNativeStructureChanged();
    attachToLayoutHost();
    if (control.child != null) {
      _child = updateChild(_child, control.child, null);
    }
    performRebuild();
  }

  @override
  void update(NativeControl newWidget) {
    final oldProps = properties;
    final oldCallbacks = control.callbacks;
    super.update(newWidget);
    newWidget.updateLayoutNode(layoutNode, _root);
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
    if (newWidget.child != null || _child != null) {
      final oldChild = _child;
      _child = updateChild(_child, newWidget.child, null);
      if (layoutNode.needsLayout || !identical(oldChild, _child)) {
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
    final parentNode = layoutNode.parent;
    if (parentNode is SingleChildLayoutNode) {
      parentNode.child = null;
    } else if (parentNode is MultiChildLayoutNode) {
      parentNode.removeChild(layoutNode);
    }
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
    this.textScaleFactor = 1.0,
  });

  /// Optional intrinsic measurement service for native text sizing.
  final IntrinsicMeasurementService? measurementService;

  /// Current platform text scale used by intrinsic native text layout.
  final double textScaleFactor;

  @override
  LayoutNode createLayoutNode() => SizedBoxLayoutNode();
  @override
  void updateLayoutNode(BuildContext context, LayoutNode layoutNode) {}
  @override
  NativeControlRootElement createElement() => NativeControlRootElement(this);
}

/// Widget-side materialisation, connected to the engine by its existing delegate.
class NativeControlRootElement extends SingleChildLayoutElement {
  NativeControlRootElement(NativeControlRoot super.widget) {
    nativeId = _ids.allocate();
  }

  /// The active measurement service configured on the root, if any.
  IntrinsicMeasurementService? get measurementService =>
      (widget as NativeControlRoot).measurementService;

  /// The active platform text scaling factor.
  double get textScaleFactor => (widget as NativeControlRoot).textScaleFactor;

  final NativeNodeIdAllocator _ids = NativeNodeIdAllocator();
  late final NativeNodeId nativeId;
  final Map<NativeNodeId, NativeHostElement> _controls = {};
  final Set<NativeNodeId> _frames = {};
  final Set<NativeNodeId> _properties = {};
  FocusClient? _focusedClient;
  final Set<NativeNodeId> _events = {};
  final List<NativeMutation> _pendingMutations = [];
  final List<NativeMutation> _stagedMutations = [];
  final Map<NativeNodeId, Map<String, NativeValue>> _observedProperties = {};
  bool _full = true;
  NativeTreeSnapshot? _lastBase;
  NativeTreeSnapshot? _lastDesired;
  NativeChangeSet _lastChanges = NativeChangeSet.full;
  int materializedNodeCount = 0;

  /// Optional hook invoked when work (such as an imperative mutation) is queued.
  void Function()? onWorkScheduled;
  int _nativeAdoptionDepth = 0;
  bool _adoptionScheduledWork = false;

  void _scheduleWork() {
    if (_nativeAdoptionDepth > 0) {
      _adoptionScheduledWork = true;
    } else {
      onWorkScheduled?.call();
    }
  }

  NativeChangeSet get changeSet => _lastChanges;
  bool get hasPendingNativeChanges =>
      _full ||
      _observedProperties.isNotEmpty ||
      _frames.isNotEmpty ||
      _properties.isNotEmpty ||
      _events.isNotEmpty ||
      _pendingMutations.isNotEmpty ||
      _stagedMutations.isNotEmpty;

  final List<void Function()> _onCommitSuccess = [];
  final List<void Function()> _onCommitFailure = [];
  final List<void Function()> _stagedCommitSuccess = [];
  final List<void Function()> _stagedCommitFailure = [];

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
    final baseline = captured.isEmpty
        ? previous
        : previous.update(
            upsertNodes: [
              for (final entry in captured.entries)
                if (previous[entry.key] case final node?)
                  node.copyWith(
                    properties: {...node.properties, ...entry.value},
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
      },
    );
  }

  /// Queues an out-of-band native mutation (e.g. programmatic scroll jump)
  /// to be committed in the next engine flush.
  void queueMutation(
    NativeMutation mutation, {
    void Function()? onSuccess,
    void Function()? onFailure,
  }) {
    _pendingMutations.add(mutation);
    if (onSuccess != null) _onCommitSuccess.add(onSuccess);
    if (onFailure != null) _onCommitFailure.add(onFailure);
    _scheduleWork();
  }

  /// Stages any pending mutations for the candidate transaction.
  List<NativeMutation> stagePendingMutations() {
    if (_pendingMutations.isEmpty && _stagedMutations.isEmpty) return const [];
    if (_pendingMutations.isNotEmpty) {
      _stagedMutations.addAll(_pendingMutations);
      _pendingMutations.clear();
      _stagedCommitSuccess.addAll(_onCommitSuccess);
      _onCommitSuccess.clear();
      _stagedCommitFailure.addAll(_onCommitFailure);
      _onCommitFailure.clear();
    }
    return List.unmodifiable(_stagedMutations);
  }

  /// Acknowledges that the active mutation batch committed successfully,
  /// clearing staged mutations and invoking commit success listeners.
  void acknowledgePendingMutations() {
    _stagedMutations.clear();
    final callbacks = List<void Function()>.of(_stagedCommitSuccess);
    _stagedCommitSuccess.clear();
    _stagedCommitFailure.clear();
    for (final cb in callbacks) {
      cb();
    }
  }

  /// Restores staged mutations to the front of the pending queue after a failed commit,
  /// invoking rollback failure listeners.
  void rollbackPendingMutations() {
    if (_stagedMutations.isNotEmpty) {
      _pendingMutations.insertAll(0, _stagedMutations);
      _stagedMutations.clear();
    }

    // A failed transaction is retryable, so its commit callbacks must be
    // retryable too. Restore both callback sets alongside the mutations before
    // invoking this attempt's failure callbacks. A later successful retry will
    // still acknowledge the original success callbacks, and another failed
    // retry will notify failure again without losing either set.
    final failureCallbacks = List<void Function()>.of(_stagedCommitFailure);
    if (_stagedCommitSuccess.isNotEmpty) {
      _onCommitSuccess.insertAll(0, _stagedCommitSuccess);
    }
    if (_stagedCommitFailure.isNotEmpty) {
      _onCommitFailure.insertAll(0, _stagedCommitFailure);
    }
    _stagedCommitSuccess.clear();
    _stagedCommitFailure.clear();

    for (final cb in failureCallbacks) {
      cb();
    }
  }

  /// Takes and stages any queued out-of-band native mutations.
  List<NativeMutation> takePendingMutations() => stagePendingMutations();

  /// Marks event registrations for [id] as dirty.
  void markEventsChanged(NativeNodeId id) {
    _events.add(id);
    _scheduleWork();
  }

  @override
  void update(covariant NativeControlRoot newWidget) {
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
      final node = control.layoutNode;
      if (node is IntrinsicLeafLayoutNode) {
        node.textScaleFactor = newWidget.textScaleFactor;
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

  /// Unregisters a native control/host element from this root.
  void unregisterControl(NativeNodeId id) {
    _controls.remove(id);
    _observedProperties.remove(id);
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
  bool claimFocus(FocusClient client, {bool autofocus = false}) {
    final previous = _focusedClient;
    if (identical(previous, client)) return true;
    if (autofocus && previous != null) return false;

    _focusedClient = client;
    previous?.resignNativeFocus();
    return true;
  }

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
  void markNativeGeometryChanged([LayoutElement? source]) {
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
    final callback =
        _controls[descriptor.nodeId]?.callbacks[descriptor.eventType];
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
        result.add(e.nativeId);
        return;
      }
      e.visitChildren(visit);
    }

    container.visitChildren(visit);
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

  NativeNode _node(NativeHostElement element) {
    final parent = _findNearestNativeAncestor(element);
    final parentId = parent?.nativeId ?? nativeId;
    final parentLayout = parent?.layoutNode ?? layoutNode;
    final children = _immediateNativeChildren(element);
    return NativeNode(
      id: element.nativeId,
      viewType: element.viewType,
      parentId: parentId,
      frame: _frame(element.layoutNode, parentLayout),
      properties: element.properties,
      eventTypes: element.callbacks.keys.toSet(),
      children: children.isEmpty ? null : children,
    );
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

  /// Full materialisation remains available as an independent diff oracle.
  NativeTreeSnapshot materialise(Element rootElement) {
    if (!identical(rootElement, this)) {
      throw StateError('Wrong materialisation root.');
    }
    return NativeTreeSnapshot(
      rootId: nativeId,
      nodes: {
        nativeId: _rootNode(children: _immediateNativeChildren(this)),
        for (final element in _controls.values)
          element.nativeId: _node(element),
      },
    );
  }

  NativeTreeSnapshot materialiseIncremental(NativeTreeSnapshot previous) {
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
      final changedFrames = <NativeNodeId, Rect>{};
      for (final id in _frames) {
        final existing = previous[id];
        if (existing == null) {
          throw StateError(
            'Incremental native materialization referenced unknown node $id.',
          );
        }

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
          final parent = _findNearestNativeAncestor(element);
          final parentLayout = parent?.layoutNode ?? layoutNode;
          frame = _frame(element.layoutNode, parentLayout);
        }

        if (frame != existing.frame) {
          changedFrames[id] = frame;
        }
      }

      final frameChangedNodeIds = changedFrames.keys.toSet();
      final ids = {...frameChangedNodeIds, ..._properties, ..._events};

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
            properties: _properties.contains(id) ? element.properties : null,
            eventTypes: _events.contains(id)
                ? element.callbacks.keys.toSet()
                : null,
          );
        }),
      );
      _lastChanges = NativeChangeSet(
        frameChangedNodeIds: frameChangedNodeIds,
        propertyChangedNodeIds: _properties,
        eventChangedNodeIds: _events,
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
bool _sameSet(Set<String> a, Set<String> b) =>
    a.length == b.length && a.containsAll(b);
