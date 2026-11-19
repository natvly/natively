import 'dart:async';

import 'package:natively_foundation/natively_foundation.dart'
    show reportFrameworkError;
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
    this.routeName,
    this.onRetirementReady,
    this.onReleased,
    this.onSessionReset,
    this.onCommitted,
  });

  final void Function(NavigationTransactions) onMounted;
  final Widget Function(NavigationEntry) content;
  final void Function(String) diagnostic;
  final String? Function(NavigationEntry)? routeName;
  final void Function(Future<bool> Function(List<Future<bool>>))?
  onRetirementReady;
  final void Function(NavigationEntry)? onReleased;
  final void Function()? onSessionReset;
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
  final _contentConfiguration = <int, Object?>{};
  Element? _retainedBranch;
  Completer<bool>? _retirementCompletion;
  Timer? _retirementRecovery;

  void _attached(_NavigationContainerElement container) {
    _container = container;
    final epoch = container.root.navigationSessionEpoch;
    if (epoch == null) {
      throw StateError('Mounted navigation requires a native session epoch.');
    }
    final errorZone = Zone.current;
    void diagnostic(String message, [Object? error, StackTrace? stack]) {
      if (_navigation?.isFaulted == true) {
        _retirementRecovery?.cancel();
        _retirementRecovery = null;
        final completion = _retirementCompletion;
        if (completion != null && !completion.isCompleted) {
          completion.complete(false);
        }
      }

      if (error != null && stack != null) {
        reportFrameworkError(
          'navigation operation',
          error,
          stack,
          zone: errorZone,
          context: message,
        );
      } else {
        widget.diagnostic(message);
      }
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
      retireNavigator: (identity) {
        container.root.queueMutation(
          NavigationMutation(NativeNavigationCommand.retireNavigator(identity)),
          isCurrent: () =>
              _navigation?.retirementRequest == identity &&
              !_navigation!.isFaulted,
        );
        // One explicit recovery query if terminal delivery is lost. A live
        // native retirement answers with its phase; a finished one replays the
        // cached release proof. This timer never drives the native lifecycle.
        _retirementRecovery?.cancel();
        _retirementRecovery = Timer(const Duration(seconds: 10), () {
          _navigation?.recoverRetirement();
        });
      },
      queryRetirementStatus: (identity) {
        container.root.queueMutation(
          NavigationMutation(NativeNavigationCommand.query(identity)),
          isCurrent: () =>
              _navigation?.retirementRequest == identity &&
              !_navigation!.isFaulted,
        );
      },
      retired: () {
        _binding?.cancelPublicationWait();
        _retirementRecovery?.cancel();
        _retirementRecovery = null;
        final branch = _retainedBranch;
        if (branch != null) {
          container.root.releaseNativeBranch(branch);
          _retainedBranch = null;
        }
        final completion = _retirementCompletion;
        if (completion != null && !completion.isCompleted) {
          completion.complete(true);
        }
      },
      dispose: (entry) => widget.onReleased?.call(entry),
      diagnostic: diagnostic,
      reportException: diagnostic,
      reportRollback: errorZone.print,
    );
    widget.onRetirementReady?.call(_beginRetirement);
    widget.onMounted(navigation);
  }

  Future<bool> _beginRetirement(List<Future<bool>> descendants) {
    final navigation = _navigation;
    final container = _container;
    if (navigation == null ||
        container == null ||
        container.root.isTearingDown) {
      return Future.value(false);
    }
    if (navigation.isRetiring) {
      return _retirementCompletion?.future ?? Future.value(false);
    }
    final completion = _retirementCompletion = Completer<bool>();
    if (!container.root.hasCommittedNativeNode(container.nativeId)) {
      navigation.beginRetirement(
        waitForDescendants: descendants.isNotEmpty,
        withoutNativeOwner: true,
      );
      if (descendants.isNotEmpty) {
        Future.wait(descendants).then(
          (released) {
            if (released.every((value) => value)) {
              navigation.descendantsReleased();
            } else {
              navigation.fault(
                'Descendant Navigator retirement was not proven',
              );
            }
          },
          onError: (Object error, StackTrace stack) {
            navigation.fault(
              'Descendant Navigator retirement failed',
              error,
              stack,
            );
          },
        );
      }
      return completion.future;
    }
    final branch = context as Element;
    container.root.retainNativeBranch(
      branch,
      navigatorId: container.nativeId,
      hasUnreleasedTransaction: () =>
          navigation.active != null || navigation.releasing.isNotEmpty,
    );
    _retainedBranch = branch;
    navigation.beginRetirement(waitForDescendants: descendants.isNotEmpty);
    if (descendants.isNotEmpty) {
      Future.wait(descendants).then(
        (released) {
          if (released.every((value) => value)) {
            navigation.descendantsReleased();
          } else {
            navigation.fault('Descendant Navigator retirement was not proven');
          }
        },
        onError: (Object error, StackTrace stack) {
          navigation.fault(
            'Descendant Navigator retirement failed',
            error,
            stack,
          );
        },
      );
    }
    return completion.future;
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

  void _recordContentFailure(
    int presentationId,
    Object exception,
    StackTrace stack,
  ) {
    final container = _container;
    if (container == null || container.root.measurementContext?.platform != 1) {
      return;
    }

    _navigation?.recordContentFailure(
      presentationId,
      stagedFailure: container.root.isStagedNativeNode(container.nativeId)
          ? (exception: exception, stack: stack)
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final navigation = _navigation;
    final active = navigation?.active;
    final entries = <int, NavigationEntry>{
      // Settled transactions keep their exits mounted until release proof.
      for (final tx in navigation?.releasing ?? <NavigationTransaction>[])
        for (final entry in [...tx.desired, ...tx.before])
          entry.presentationId: entry,
      for (final entry in active?.desired ?? <NavigationEntry>[])
        entry.presentationId: entry,
      for (final entry in active?.before ?? <NavigationEntry>[])
        entry.presentationId: entry,
      for (final entry in navigation?.committed ?? <NavigationEntry>[])
        entry.presentationId: entry,
    };
    _content.removeWhere((id, _) => !entries.containsKey(id));
    _contentConfiguration.removeWhere((id, _) => !entries.containsKey(id));
    for (final entry in entries.values) {
      final configuration = entry.spec.routeConfiguration;
      if (_contentConfiguration.containsKey(entry.presentationId) &&
          _contentConfiguration[entry.presentationId] != configuration) {
        _content.remove(entry.presentationId);
      }
      _contentConfiguration[entry.presentationId] = configuration;
    }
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
                      onContentFailure: (exception, stack) =>
                          _recordContentFailure(
                            entry.presentationId,
                            exception,
                            stack,
                          ),
                      blocksFailedLayoutRetry: () => navigation
                          .blocksFailedLayoutRetry(entry.presentationId),
                      describeContentFailure: () {
                        final name = widget.routeName?.call(entry);
                        final route = name == null
                            ? entry.spec.presentation.name
                            : '${entry.spec.presentation.name} "$name"';
                        final origin = navigation.presentationOrigin(
                          entry.presentationId,
                        );
                        final transaction = origin == null
                            ? ''
                            : ', transaction ${origin.transactionId}';
                        return '$route (navigator ${navigation.navigatorId}'
                            '$transaction, presentation ${entry.presentationId})';
                      },

                      isSheet:
                          entry.spec.presentation ==
                          NavigationPresentation.sheet,
                      pageCanPop:
                          entry.spec.presentation ==
                              NavigationPresentation.page &&
                          (active?.desired.contains(entry) == true
                              ? active!.desired.indexOf(entry) > 0
                              : navigation.committed.indexOf(entry) > 0),
                      active:
                          !navigation.isRetiring &&
                          navigation.committed.isNotEmpty &&
                          navigation.committed.last.lifetimeId ==
                              entry.lifetimeId,
                      nativeActionEligible: () {
                        final current = _navigation;
                        if (current == null ||
                            current.isRetiring ||
                            current.committed.isEmpty) {
                          return false;
                        }

                        final transaction = current.active;

                        // The platform routes input during its own
                        // transition, including to the page it reveals
                        // before settlement (ADR-0023, 2026-11-17).
                        if (transaction != null &&
                            transaction.native &&
                            transaction.desired.isNotEmpty &&
                            transaction.desired.last.lifetimeId ==
                                entry.lifetimeId) {
                          return true;
                        }

                        if (current.committed.last.presentationId !=
                            entry.presentationId) {
                          return false;
                        }

                        return transaction == null ||
                            transaction.native ||
                            transaction.before.isEmpty ||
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
    // The whole host was already reset before root teardown. Scoped release
    // proof will not arrive for any native branch still leased at this point.
    if (_container?.root.isTearingDown == true) {
      widget.onSessionReset?.call();
    }
    _retirementRecovery?.cancel();
    _binding?.cancelPublicationWait();
    _cancelMount?.call();
    _container = null;
    _content.clear();
    _contentConfiguration.clear();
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
