import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import '../multi_child_layout_widget.dart';
import '../native_control.dart';
import 'activity.dart';
import 'presentation_root.dart';
import 'transaction.dart';
import 'transaction_commit.dart';

/// Internal mounted composition, not the public Navigator/Router surface.
/// Native adapters remain responsible for presentation and transition ownership.
class NavigationMountedHost extends StatefulWidget {
  const NavigationMountedHost({
    super.key,
    required this.onMounted,
    required this.content,
    required this.diagnostic,
    this.onReleased,
    this.onCommitted,
  });

  final void Function(NavigationTransactions) onMounted;
  final Widget Function(NavigationEntry) content;
  final void Function(String) diagnostic;
  final void Function(NavigationEntry)? onReleased;
  final void Function(NavigationTransaction)? onCommitted;

  @override
  State<NavigationMountedHost> createState() => _MountedNavigationState();
}

class _MountedNavigationState extends State<NavigationMountedHost> {
  NavigationTransactions? _navigation;
  _NavigationContainerElement? _container;
  NavigationTransactionCommit? _binding;
  void Function()? _cancelMount;
  final _roots = <int, int>{};
  final _content = <int, Widget>{};

  void _attached(_NavigationContainerElement container) {
    _container = container;
    final epoch = container.root.navigationSessionEpoch;
    if (epoch == null) {
      throw StateError('Mounted navigation requires a native session epoch.');
    }
    final navigation = _navigation = NavigationTransactions(
      epoch: epoch,
      navigatorId: container.nativeId.value,
      prepare: (transaction) {
        if (!mounted) return;
        _binding = NavigationTransactionCommit(
          container.root,
          _navigation!,
          transaction,
        );
        setState(() {});
      },
      acknowledge: (transaction) {
        if (!identical(_binding?.transaction, transaction)) {
          _binding = NavigationTransactionCommit(
            container.root,
            _navigation!,
            transaction,
          );
        }
        _binding!.acknowledge();
      },
      dispose: (entry) => widget.onReleased?.call(entry),
      diagnostic: (message) => widget.diagnostic(message),
    );
    widget.onMounted(navigation);
  }

  int _rootId(NavigationEntry entry) => _roots[entry.presentationId] ?? 0;

  void _childrenMounted() {
    final container = _container;
    final navigation = _navigation;
    if (container == null || navigation == null) return;
    final children = container.child! as MultiChildLayoutElement;
    _roots.clear();
    for (final element in children.children) {
      final key = element.widget.key! as ValueKey<int>;
      _roots[key.value] = (element as NativeControlElement).nativeId.value;
    }
    final binding = _binding;
    if (binding == null || !identical(binding.transaction, navigation.active)) {
      return;
    }
    _cancelMount?.call();
    _cancelMount = binding.prepareAfterMount(_rootId);
    for (final id in binding.transaction.incomingPresentationIds) {
      final generation = binding.transaction.measuredGeneration(id);
      if (generation != null) binding.contentReady(id, generation);
    }
  }

  void _event(Object? payload) {
    final navigation = _navigation;
    if (!mounted || navigation == null) return;
    if (payload is! NativeNavigationEvent) {
      navigation.fault('Malformed native navigation event: $payload');
      return;
    }
    final before = navigation.active;
    final revision = navigation.revision;
    final changed = navigation.handleNativeEvent(payload, _rootId);
    if (navigation.revision != revision && before != null) {
      widget.onCommitted?.call(before);
    }
    if (changed ||
        navigation.revision != revision ||
        !identical(before, navigation.active)) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final navigation = _navigation;
    final active = navigation?.active;
    final entries = <int, NavigationEntry>{
      for (final entry in navigation?.committed ?? <NavigationEntry>[])
        entry.presentationId: entry,
      for (final entry in active?.before ?? <NavigationEntry>[])
        entry.presentationId: entry,
      for (final entry in active?.desired ?? <NavigationEntry>[])
        entry.presentationId: entry,
    };
    _content.removeWhere((id, _) => !entries.containsKey(id));
    return _NavigationContainer(
      owner: this,
      child: _PresentationChildren(
        children: [
          for (final entry in entries.values)
            NavigationPresentationRoot(
              key: ValueKey(entry.presentationId),
              environment: navigation!.measuredEnvironment(
                entry.presentationId,
              ),
              textDirection:
                  navigation.measuredTextDirection(entry.presentationId) ??
                  TextDirection.ltr,
              content:
                  navigation.measuredEnvironment(entry.presentationId) == null
                  ? null
                  : NavigationActivity(
                      active:
                          navigation.committed.isNotEmpty &&
                          navigation.committed.last.lifetimeId ==
                              entry.lifetimeId,
                      nativeActionEligible: () {
                        final current = _navigation;
                        if (current == null ||
                            current.committed.isEmpty ||
                            current.committed.last.presentationId !=
                                entry.presentationId) {
                          return false;
                        }
                        final transaction = current.active;
                        return transaction == null ||
                            transaction.native ||
                            transaction.before.last.lifetimeId !=
                                entry.lifetimeId;
                      },
                      child: _content.putIfAbsent(
                        entry.presentationId,
                        () => widget.content(entry),
                      ),
                    ),
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _cancelMount?.call();
    _container = null;
    _content.clear();
    super.dispose();
  }
}

class _NavigationContainer extends NativeControl {
  const _NavigationContainer({required this.owner, required super.child});
  final _MountedNavigationState owner;
  @override
  NativeViewType get viewType => const NativeViewType('UIView');
  @override
  Map<String, NativeValue> get properties => const {};
  @override
  Map<String, Function> get callbacks => {'navigation': owner._event};
  @override
  NativeControlElement createElement() => _NavigationContainerElement(this);
}

class _NavigationContainerElement extends NativeControlElement {
  _NavigationContainerElement(super.widget);
  _MountedNavigationState get owner => (control as _NavigationContainer).owner;
  @override
  void mount(Element? parent, Object? slot) {
    super.mount(parent, slot);
    owner._attached(this);
    owner._childrenMounted();
  }

  @override
  void update(covariant _NavigationContainer widget) {
    super.update(widget);
    owner._childrenMounted();
  }
}

/// The Navigator occupies its application bounds; detached route roots receive
/// independent measured sizes in the same layout traversal. A sheet or rotating
/// page must not be clamped to an unrelated application's current viewport.
class _PresentationChildren extends MultiChildLayoutWidget {
  const _PresentationChildren({required super.children});
  @override
  LayoutNode createLayoutNode() => _PresentationChildrenLayout();
  @override
  void updateLayoutNode(BuildContext context, LayoutNode node) {}
}

class _PresentationChildrenLayout extends MultiChildLayoutNode {
  @override
  void performLayout() {
    final bounds = constraints!;
    if (!bounds.hasBoundedWidth || !bounds.hasBoundedHeight) {
      throw StateError('Navigator requires bounded application constraints.');
    }
    size = bounds.biggest;
    for (final child in children) {
      child.layout(const BoxConstraints());
      (child.parentData! as BoxParentData).offset = Offset.zero;
    }
  }
}
