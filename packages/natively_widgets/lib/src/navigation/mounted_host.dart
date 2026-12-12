import 'dart:async';

import 'package:natively_foundation/natively_foundation.dart'
    show TextDirection, reportFrameworkError;
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_native_model/natively_native_model.dart';

import '../media_query.dart';
import '../multi_child_layout_widget.dart';
import '../native_control.dart';
import '../scaffold.dart';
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
    this.initialBranch,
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
  final NavigationBranchActivity? initialBranch;

  @override
  State<NavigationMountedHost> createState() => _MountedNavigationState();
}

class _MountedNavigationState extends State<NavigationMountedHost> {
  NavigationTransactions? _navigation;
  _NavigationContainerElement? _container;
  NavigationTransactionCommit? _binding;
  void Function()? _cancelMount;
  void Function()? _cancelInitialTabAdmission;
  final _roots = <int, int>{};
  final _content = <int, Widget>{};
  final _contentConfiguration = <int, Object?>{};
  Element? _retainedBranch;
  Completer<bool>? _retirementCompletion;
  Timer? _retirementRecovery;

  static NavigationPresentation _projectPresentation(
    NativeControlRootElement root,
    NavigationPresentation value,
  ) {
    final context = root.measurementContext;
    if (!value.isSheet ||
        context == null ||
        context.platformSheetOptionsVersion >= 1) {
      return value;
    }

    if (context.platform == 1 && value.android?.stops != null) {
      return NavigationPresentation.sheet(ios: value.ios);
    }
    if (context.platform == 2 &&
        (value.ios?.detents?.contains(IOSSheetDetent.content) ?? false)) {
      return NavigationPresentation.sheet(android: value.android);
    }
    return value;
  }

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
      projectPresentation: (value) =>
          _projectPresentation(container.root, value),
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
    if (widget.initialBranch != null &&
        navigation.hasPendingTransactions &&
        context
                .getInheritedWidgetOfExactType<NavigationActivity>()
                ?.preparesInitialTabForAppearance ==
            true) {
      _cancelInitialTabAdmission = container.root.whenNativeNodeMounted(
        container.nativeId,
        navigation.admitResolvedInitialTabPage,
      );
    }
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
      if (before.before.isEmpty && navigation.committed.isNotEmpty) {
        widget.initialBranch?.onReady();
      }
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
    final platform = container?.root.measurementContext?.platform;
    if (container == null || (platform != 1 && platform != 2)) {
      return;
    }

    final navigation = _navigation;
    if (navigation == null) return;
    final staged = container.root.isStagedNativeNode(container.nativeId);
    final command = navigation.recordContentFailure(
      presentationId,
      requestPageRollback: platform == 2,
      stagedFailure: staged ? (exception: exception, stack: stack) : null,
    );
    if (command != null) {
      container.root.queueMutation(
        NavigationMutation(command),
        isCurrent: () =>
            _navigation?.active?.identity == command.identity &&
            _navigation!.active!.isPreparing,
      );
    }
    final branch = widget.initialBranch;
    if (platform == 1 &&
        staged &&
        branch != null &&
        navigation.hasFailedStagedInitialPage(presentationId) &&
        !branch.onFailure()) {
      navigation.fault(
        'No committed tab can resume after initial page failure.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final navigation = _navigation;
    final active = navigation?.active;
    final host = _container?.root.measurementContext;
    final presenting = navigation?.committed.lastOrNull?.presentationId;
    final iosContentDetent =
        host != null &&
        host.platform == 1 &&
        host.platformSheetOptionsVersion >= 2;
    final legacyClearance = widget.initialBranch?.legacyAccessoryClearance;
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
      child: DetachedPresentationChildren(
        children: [
          for (final entry in entries.values)
            NavigationPresentationRoot(
              key: ValueKey(entry.presentationId),
              looseDialogWidth:
                  host?.platform == 1 &&
                  entry.spec.presentation.androidFloatingDialogDismissible !=
                      null,
              ownsMaterialSheetScroll:
                  entry.spec.presentation.android?.stops != null,
              layoutOffer: navigation!.measuredLayoutOffer(
                entry.presentationId,
              ),
              environment: navigation.measuredEnvironment(entry.presentationId),
              preparationEnvironment:
                  entry.spec.selectsPresentationFromRoot &&
                      navigation.measuredEnvironment(entry.presentationId) ==
                          null
                  ? (presenting == null
                            ? null
                            : navigation.measuredEnvironment(presenting)) ??
                        MediaQuery.of(context)
                  : null,
              textDirection:
                  navigation.measuredTextDirection(entry.presentationId) ??
                  (entry.spec.selectsPresentationFromRoot && presenting != null
                      ? navigation.measuredTextDirection(presenting)
                      : null) ??
                  TextDirection.ltr,
              content:
                  !entry.spec.selectsPresentationFromRoot &&
                      navigation.measuredEnvironment(entry.presentationId) ==
                          null
                  ? null
                  : NavigationActivity(
                      hasMeasuredViewport:
                          navigation.measuredEnvironment(
                            entry.presentationId,
                          ) !=
                          null,
                      onContentFailure: (exception, stack) =>
                          _recordContentFailure(
                            entry.presentationId,
                            exception,
                            stack,
                          ),
                      blocksFailedLayoutRetry: () =>
                          navigation.blocksFailedLayoutRetry(
                            entry.presentationId,
                          ) ||
                          (widget.initialBranch != null &&
                              navigation.hasFailedStagedInitialPage(
                                entry.presentationId,
                              )),
                      describeContentFailure: () {
                        final name = widget.routeName?.call(entry);
                        final route = name == null
                            ? entry.spec.presentation.kind.name
                            : '${entry.spec.presentation.kind.name} "$name"';
                        final origin = navigation.presentationOrigin(
                          entry.presentationId,
                        );
                        final transaction = origin == null
                            ? ''
                            : ', transaction ${origin.transactionId}';
                        return '$route (navigator ${navigation.navigatorId}'
                            '$transaction, presentation ${entry.presentationId})';
                      },

                      isSheet: entry.spec.presentation.isSheet,
                      belowBarPrimaryScroll: navigation
                          .measuredBelowBarPrimaryScroll(entry.presentationId),
                      fitsScaffoldContent: switch (entry.spec.presentation) {
                        NavigationPresentation(:final android)
                            when host?.platform == 2 =>
                          android?.stops?.singleOrNull ==
                              AndroidSheetStop.content,
                        NavigationPresentation(:final ios)
                            when iosContentDetent =>
                          ios?.detents?.singleOrNull == IOSSheetDetent.content,
                        _ => false,
                      },
                      isTabPage:
                          widget.initialBranch != null &&
                          entry.spec.presentation ==
                              NavigationPresentation.page,
                      preparesInitialTabForAppearance:
                          host?.platform == 1 &&
                          active != null &&
                          active.isPreparing &&
                          active.before.isNotEmpty &&
                          active.before.last.spec.presentation ==
                              NavigationPresentation.page &&
                          active.desired.lastOrNull?.presentationId ==
                              entry.presentationId &&
                          entry.spec.presentation ==
                              NavigationPresentation.page,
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
                      canRequestDetachedOrdinaryRemoval: () {
                        if (navigation.isFaulted ||
                            navigation.isRetiring ||
                            navigation.hasPendingTransactions ||
                            entry.spec.presentation.kind !=
                                NavigationPresentation.page.kind) {
                          return false;
                        }

                        final pages = navigation.committed;
                        return pages.length > 1 &&
                            pages.last.spec.presentation.kind ==
                                NavigationPresentation.page.kind &&
                            pages.last.presentationId != entry.presentationId &&
                            pages.contains(entry);
                      },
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

                      child:
                          legacyClearance != null &&
                              entry.spec.presentation ==
                                  NavigationPresentation.page
                          ? PairedLegacyAccessoryBody(
                              clearance: legacyClearance,

                              child: _retainedContent(entry),
                            )
                          : _retainedContent(entry),
                    ),
            ),
        ],
      ),
    );
  }

  Widget _retainedContent(NavigationEntry entry) =>
      _content.putIfAbsent(entry.presentationId, () => widget.content(entry));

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
    _cancelInitialTabAdmission?.call();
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
