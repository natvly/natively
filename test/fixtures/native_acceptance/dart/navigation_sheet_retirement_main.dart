import 'dart:async';

import 'package:natively/natively.dart';
import 'package:natively_widgets/src/navigation/mounted_host.dart';
import 'package:natively_widgets/src/navigation/transaction.dart';

// Internal runtime fixture for Material's active sheet dismissal/retirement
// ordering. It uses the production mounted host and one application root.
void main() => runRetirementFixture(const NavigationPresentation.sheet());

void runRetirementFixture(
  NavigationPresentation presentation, {
  bool withSibling = false,
}) => runApp(
  _SheetRetirementFixture(presentation: presentation, withSibling: withSibling),
);

class _SheetRetirementFixture extends StatefulWidget {
  const _SheetRetirementFixture({
    required this.presentation,
    required this.withSibling,
  });

  final NavigationPresentation presentation;
  final bool withSibling;

  @override
  State<_SheetRetirementFixture> createState() =>
      _SheetRetirementFixtureState();
}

class _SheetRetirementFixtureState extends State<_SheetRetirementFixture> {
  bool showScope = true;
  bool homeCommitted = false;
  bool overlayCommitted = false;
  String result = 'pending';
  String siblingResult = 'pending';
  int releasedRoutes = 0;
  int retiredOwners = 0;
  int disposedHome = 0;
  int disposedSheet = 0;
  int? disposedDuringLease;
  late NavigationTransactions navigation;
  NavigationTransactions? siblingNavigation;
  Future<bool> Function(List<Future<bool>>)? retireMountedHost;
  Timer? _retirementTimer;
  bool get isModal => widget.presentation == NavigationPresentation.modal;

  void scheduleRetirement() {
    if (!showScope || _retirementTimer != null) return;
    setState(() {
      _retirementTimer = Timer(const Duration(seconds: 16), () {
        _retirementTimer = null;
        if (mounted) removeScope();
      });
    });
  }

  void removeScope() {
    if (!showScope) return;
    _retirementTimer?.cancel();
    _retirementTimer = null;
    final disposedBefore = disposedHome + disposedSheet;
    retireMountedHost?.call(const []).then((released) {
      if (mounted && released) setState(() => retiredOwners++);
    });
    setState(() => showScope = false);
    if (widget.withSibling) {
      Timer(const Duration(milliseconds: 200), () {
        if (mounted) {
          setState(() {
            disposedDuringLease = disposedHome + disposedSheet - disposedBefore;
          });
        }
      });
    }
  }

  void _routeDisposed(bool home) {
    if (home) {
      disposedHome++;
    } else {
      disposedSheet++;
    }
    Timer.run(() {
      if (mounted) setState(() {});
    });
  }

  Widget _siblingContent(NavigationEntry entry) {
    final isHome = entry.spec.key == const ValueKey('sibling-home');
    return Container(
      color: Colors.white,
      child: Center(
        child: SizedBox(
          width: 250,
          height: 56,
          child: TextButton(
            child: Text(isHome ? 'Push B detail' : 'Pop B detail'),
            onPressed: () {
              final sibling = siblingNavigation!;
              if (!isHome) {
                sibling.pop('done');
                return;
              }
              sibling
                  .push<String>(
                    const NavigationRouteSpec<String>(
                      key: ValueKey('sibling-detail'),
                      compatibility: String,
                      presentation: NavigationPresentation.page,
                    ),
                  )
                  .result
                  .then((value) {
                    if (mounted) {
                      setState(() => siblingResult = '$value');
                    }
                  });
            },
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _retirementTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
    color: Colors.white,
    child: Column(
      children: [
        SafeArea(
          bottom: false,
          child: SizedBox(
            width: 300,
            height: 56,
            child: TextButton(
              child: Text(
                showScope
                    ? 'Remove ${isModal ? 'modal' : 'sheet'} scope'
                    : 'Recreate ${isModal ? 'modal' : 'sheet'} scope',
              ),
              onPressed: () {
                if (showScope) {
                  removeScope();
                } else {
                  setState(() => showScope = true);
                }
              },
            ),
          ),
        ),

        Text('${isModal ? 'Modal' : 'Sheet'} result: $result'),

        Text(homeCommitted ? 'Home committed' : 'Home pending'),

        Text(overlayCommitted ? 'Overlay committed' : 'Overlay pending'),

        if (widget.withSibling) ...[
          Text('Sheet releases: $retiredOwners routes=$releasedRoutes'),
          Text(
            'Sheet disposed: home=$disposedHome detail=$disposedSheet '
            'during lease=$disposedDuringLease',
          ),
          Text('B result: $siblingResult'),
        ],

        if (!isModal)
          SizedBox(
            width: 300,
            height: 56,
            child: TextButton(
              child: Text(
                _retirementTimer == null
                    ? 'Remove sheet scope in 16 seconds'
                    : 'Sheet retirement scheduled',
              ),
              onPressed: scheduleRetirement,
            ),
          ),

        Expanded(
          child: showScope
              ? _ComponentOwnedScope(
                  child: NavigationMountedHost(
                    onRetirementReady: (retire) => retireMountedHost = retire,
                    onReleased: (_) {
                      releasedRoutes++;
                      Timer.run(() {
                        if (mounted) setState(() {});
                      });
                    },
                    onMounted: (owner) {
                      navigation = owner;
                      owner
                          .push(
                            const NavigationRouteSpec<String>(
                              key: ValueKey('home'),
                              compatibility: String,
                              presentation: NavigationPresentation.page,
                            ),
                          )
                          .committed
                          .then((_) {
                            if (mounted) setState(() => homeCommitted = true);
                          });
                    },
                    diagnostic: (message) => throw StateError(message),
                    content: (entry) => _CountedSheetContent(
                      key: ValueKey(entry.lifetimeId),
                      home: entry.spec.key == const ValueKey('home'),
                      onDisposed: _routeDisposed,
                      child: Container(
                        color: entry.spec.key != const ValueKey('home')
                            ? Colors.blue
                            : Colors.white,
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 250,
                                height: 56,
                                child: TextButton(
                                  child: Text(
                                    entry.spec.key == const ValueKey('home')
                                        ? 'Open ${isModal ? 'modal' : 'sheet'}'
                                        : isModal
                                        ? 'Pop modal'
                                        : 'Sheet content',
                                  ),
                                  onPressed: () {
                                    if (entry.spec.key !=
                                        const ValueKey('home')) {
                                      if (isModal) navigation.pop('done');
                                      return;
                                    }
                                    setState(() => overlayCommitted = false);
                                    final operation = navigation.push<String>(
                                      NavigationRouteSpec<String>(
                                        key: ValueKey(
                                          isModal ? 'modal' : 'sheet',
                                        ),
                                        compatibility: String,
                                        presentation: widget.presentation,
                                      ),
                                    );
                                    operation.committed.then((_) {
                                      if (mounted) {
                                        setState(() => overlayCommitted = true);
                                      }
                                    });
                                    operation.result.then(
                                      (value) {
                                        if (mounted) {
                                          setState(() => result = '$value');
                                        }
                                      },
                                      onError: (Object error) =>
                                          Zone.current.handleUncaughtError(
                                            error,
                                            StackTrace.current,
                                          ),
                                    );
                                  },
                                ),
                              ),
                              if (widget.withSibling &&
                                  entry.spec.key != const ValueKey('home') &&
                                  !isModal)
                                SizedBox(
                                  width: 250,
                                  height: 56,
                                  child: TextButton(
                                    child: const Text('Pop sheet'),
                                    onPressed: () => navigation.pop('done'),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              : Text('${isModal ? 'Modal' : 'Sheet'} scope retired'),
        ),

        if (widget.withSibling && homeCommitted)
          SizedBox(
            height: 112,
            child: NavigationMountedHost(
              onMounted: (owner) {
                siblingNavigation = owner;
                owner.push(
                  const NavigationRouteSpec<String>(
                    key: ValueKey('sibling-home'),
                    compatibility: String,
                    presentation: NavigationPresentation.page,
                  ),
                );
              },
              diagnostic: (message) => throw StateError(message),
              content: _siblingContent,
            ),
          ),
      ],
    ),
  );
}

class _CountedSheetContent extends StatefulWidget {
  const _CountedSheetContent({
    super.key,
    required this.home,
    required this.onDisposed,
    required this.child,
  });

  final bool home;
  final void Function(bool home) onDisposed;
  final Widget child;

  @override
  State<_CountedSheetContent> createState() => _CountedSheetContentState();
}

class _CountedSheetContentState extends State<_CountedSheetContent> {
  @override
  void dispose() {
    widget.onDisposed(widget.home);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _ComponentOwnedScope extends StatelessWidget {
  const _ComponentOwnedScope({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}
