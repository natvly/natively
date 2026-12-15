import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'decoration.dart';
import 'directionality.dart';
import 'multi_child_layout_widget.dart';
import 'native_control.dart';
import 'primary_scroll.dart';

/// An experimental stack that retains every child and displays only [index].
///
/// All children participate in Stack layout. Changing the index leaves their
/// State mounted, but only the selected child accepts input and is exposed to
/// accessibility services. An ordinary Scaffold AppBar follows the selected
/// branch. Native route presentations cannot be hosted inside a branch.
class IndexedStack extends MultiChildLayoutWidget {
  /// Starts with the first child selected and loose child constraints by
  /// default. Use a null [index] to hide every child while retaining state.
  /// A non-null index must identify a child, except that index zero is
  /// allowed when the stack is empty.
  const IndexedStack({
    super.key,
    this.alignment = AlignmentDirectional.topStart,
    this.textDirection,
    this.clipBehavior = Clip.hardEdge,
    this.sizing = StackFit.loose,
    this.index = 0,
    super.children,
  });

  /// Positions children on axes where they have no explicit position.
  final AlignmentGeometry alignment;

  /// Resolves directional alignment. Defaults to the ambient Directionality.
  final TextDirection? textDirection;

  /// Clips the stack when a positioned child extends past its bounds.
  final Clip clipBehavior;

  /// Determines the constraints given to non-positioned children.
  final StackFit sizing;

  /// The selected child, or null to hide every child.
  final int? index;

  void _validateIndex() {
    final index = this.index;
    if (index != null &&
        !(index == 0 && children.isEmpty) &&
        (index < 0 || index >= children.length)) {
      throw RangeError.index(index, children, 'index');
    }
  }

  @override
  LayoutNode createLayoutNode() => StackLayoutNode();

  @override
  void updateLayoutNode(BuildContext context, covariant StackLayoutNode node) {
    node.alignment = alignment.resolve(
      textDirection ?? Directionality.maybeOf(context),
    );
    node.fit = sizing;
  }

  @override
  MultiChildLayoutElement createElement() => _IndexedStackElement(this);
}

/// Whether [element] enters an inactive IndexedStack branch at its parent.
bool isActiveIndexedStackChild(Element element) {
  final parent = element.parent;
  return parent is! _IndexedStackElement ||
      (parent.widget as IndexedStack).index == element.slot;
}

/// Native view ancestry already carries outer visibility when only the local
/// projection is queried. Logical eligibility considers all IndexedStacks.
bool isIndexedStackBranchVisible(
  Element element, {
  bool localProjection = false,
}) {
  for (Element? branch = element; branch != null; branch = branch.parent) {
    if (!isActiveIndexedStackChild(branch)) return false;
    final parent = branch.parent;
    if (localProjection &&
        parent is NativeHostElement &&
        parent.isNativeContainer) {
      break;
    }
  }
  return true;
}

bool isInsideIndexedStack(Element element) {
  for (var parent = element.parent; parent != null; parent = parent.parent) {
    if (parent is _IndexedStackElement) return true;
  }
  return false;
}

class _IndexedStackElement extends MultiChildLayoutElement
    implements NativeHostElement {
  _IndexedStackElement(IndexedStack super.widget);

  NativeControlRootElement? _root;
  NativeNodeId? _nativeId;

  IndexedStack get _configuration => widget as IndexedStack;

  Element? get _selected {
    final index = _configuration.index;
    return index != null && index < children.length ? children[index] : null;
  }

  @override
  NativeNodeId get nativeId => _nativeId!;

  @override
  NativeViewType get viewType => const NativeViewType('IndexedStack');

  @override
  Map<String, NativeValue> get properties => {
    'clipBehavior': NativeIntValue(
      (layoutNode as StackLayoutNode).hasVisualOverflow
          ? nativeClipBehaviorValue(_configuration.clipBehavior)
          : 0,
    ),
  };

  @override
  Map<String, Function> get callbacks => const {};

  @override
  bool get isNativeContainer => true;

  @override
  bool get isPresentationRoot => false;

  @override
  MultiChildLayoutNode createLayoutNode() =>
      _IndexedStackLayoutNode(_invalidateClip);

  void _invalidateClip() {
    if (_configuration.clipBehavior != Clip.none && _nativeId != null) {
      _root!.markPropertyChanged(nativeId);
    }
  }

  @override
  void mount(Element? parent, Object? newSlot) {
    _configuration._validateIndex();
    nativeClipBehaviorValue(_configuration.clipBehavior);
    super.mount(parent, newSlot);

    Element? ancestor = parent;
    while (ancestor != null && ancestor is! NativeControlRootElement) {
      ancestor = ancestor.parent;
    }
    if (ancestor is NativeControlRootElement) {
      _root = ancestor;
      _nativeId = ancestor.allocateId();
      ancestor.registerControl(nativeId, this);
    }
  }

  @override
  void update(covariant IndexedStack newWidget) {
    newWidget._validateIndex();
    nativeClipBehaviorValue(newWidget.clipBehavior);
    final previous = _selected;
    final previousClip = _configuration.clipBehavior;

    super.update(newWidget);

    final root = _root;
    if (root != null && previousClip != newWidget.clipBehavior) {
      root.markPropertyChanged(nativeId);
    }
    final selected = _selected;
    if (root == null || identical(previous, selected)) return;

    final focused = root.focusedClient;
    if (focused is Element &&
        !isIndexedStackBranchVisible(focused as Element)) {
      focused!.resignNativeFocus();
    }
    _invalidateBranch(previous);
    _invalidateBranch(selected);
    invalidateNativelyPrimaryScrolls(this, indexedBranchChanged: true);
  }

  void _invalidateBranch(Element? branch) {
    if (branch == null || !branch.isActive) return;
    if (branch is NativeHostElement && branch.isNativeContainer) {
      _root!.markPropertyChanged(branch.nativeId);
    } else {
      branch.visitChildren(_invalidateBranch);
    }
  }

  @override
  void unmount() {
    if (_nativeId != null) _root!.unregisterControl(nativeId);
    super.unmount();
  }
}

class _IndexedStackLayoutNode extends StackLayoutNode {
  _IndexedStackLayoutNode(this.onOverflowChanged);

  final void Function() onOverflowChanged;

  @override
  void performLayout() {
    final previouslyOverflowed = hasVisualOverflow;

    super.performLayout();

    if (previouslyOverflowed != hasVisualOverflow) onOverflowChanged();
  }
}
