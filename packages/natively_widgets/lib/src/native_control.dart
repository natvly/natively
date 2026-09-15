import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'layout_element.dart';

/// Internal native-leaf contract. Identity belongs to the mounted element.
abstract class NativeControl extends Widget {
  const NativeControl({super.key});
  NativeViewType get viewType;
  Map<String, NativeValue> get properties;
  Map<String, void Function()> get callbacks => const {};

  /// Creates the layout node for this native leaf control.
  LayoutNode createLayoutNode(NativeControlRootElement root) =>
      NativeLeafLayoutNode(() => root.markNativeGeometryChanged());

  /// Updates the existing [node] for this native leaf control.
  void updateLayoutNode(LayoutNode node, NativeControlRootElement root) {}

  @override
  NativeControlElement createElement() => NativeControlElement(this);
}

class NativeControlElement extends LayoutElement {
  NativeControlElement(NativeControl super.widget);
  late final NativeNodeId nativeId;
  late final NativeControlRootElement _root;
  LayoutNode? _layoutNode;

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
    performRebuild();
  }

  @override
  void update(NativeControl newWidget) {
    final old = control;
    super.update(newWidget);
    newWidget.updateLayoutNode(layoutNode, _root);
    if (!_sameMap(old.properties, newWidget.properties)) {
      _root._properties.add(nativeId);
    }
    if (!_sameSet(
      old.callbacks.keys.toSet(),
      newWidget.callbacks.keys.toSet(),
    )) {
      _root._events.add(nativeId);
    }
  }

  @override
  void unmount() {
    _root._controls.remove(nativeId);
    _root.markNativeStructureChanged();
    final parentNode = layoutNode.parent;
    if (parentNode is SingleChildLayoutNode) {
      parentNode.child = null;
    } else if (parentNode is MultiChildLayoutNode) {
      parentNode.removeChild(layoutNode);
    }
    super.unmount();
    _layoutNode = null;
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
  });

  /// Optional intrinsic measurement service for native text sizing.
  final IntrinsicMeasurementService? measurementService;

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
  final NativeNodeIdAllocator _ids = NativeNodeIdAllocator();
  late final NativeNodeId nativeId;
  final Map<NativeNodeId, NativeControlElement> _controls = {};
  final Set<NativeNodeId> _frames = {};
  final Set<NativeNodeId> _properties = {};
  final Set<NativeNodeId> _events = {};
  bool _full = true;
  NativeTreeSnapshot? _lastBase;
  NativeTreeSnapshot? _lastDesired;
  NativeChangeSet _lastChanges = NativeChangeSet.full;
  int materializedNodeCount = 0;
  NativeChangeSet get changeSet => _lastChanges;
  bool get hasPendingNativeChanges =>
      _full ||
      _frames.isNotEmpty ||
      _properties.isNotEmpty ||
      _events.isNotEmpty;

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
    if (element is NativeControlElement) {
      _frames.add(element.nativeId);
    }
    element.visitChildren(_collectNativeFrameIds);
  }

  /// Resolves a stable descriptor against the latest callback configuration.
  void dispatchEvent(NativeEventDescriptor descriptor, [Object? payload]) {
    _controls[descriptor.nodeId]?.control.callbacks[descriptor.eventType]
        ?.call();
  }

  void _requireResolvedGeometry(LayoutNode node) {
    if (node.needsLayout || !node.hasSize) {
      throw StateError(
        'Cannot materialise native geometry for unresolved layout node $node. '
        'Layout must complete successfully before native materialisation.',
      );
    }
  }

  Rect _frame(LayoutNode node) {
    _requireResolvedGeometry(node);
    var offset = Offset.zero;
    LayoutNode? current = node;
    while (current != null && current != layoutNode) {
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

  NativeNode _node(NativeControlElement element) => NativeNode(
    id: element.nativeId,
    viewType: element.control.viewType,
    parentId: nativeId,
    frame: _frame(element.layoutNode),
    properties: element.control.properties,
    eventTypes: element.control.callbacks.keys.toSet(),
  );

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
        nativeId: _rootNode(
          children: _orderedControls().map((e) => e.nativeId).toList(),
        ),
        for (final element in _controls.values)
          element.nativeId: _node(element),
      },
    );
  }

  List<NativeControlElement> _orderedControls() {
    final controls = <NativeControlElement>[];
    void visit(Element element) {
      if (element is NativeControlElement) controls.add(element);
      element.visitChildren(visit);
    }

    visit(this);
    return controls;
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
          frame = _frame(element.layoutNode);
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
            properties: _properties.contains(id)
                ? element.control.properties
                : null,
            eventTypes: _events.contains(id)
                ? element.control.callbacks.keys.toSet()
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
