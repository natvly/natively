import 'dart:async';

import 'package:natively/natively.dart';
import 'package:natively_widgets/src/navigation/mounted_host.dart';
import 'package:natively_widgets/src/navigation/transaction.dart';

// Internal runtime fixture for Material's active sheet dismissal/retirement
// ordering. It uses the production mounted host and one application root.
void main() => runRetirementFixture(NavigationPresentation.sheet);

void runRetirementFixture(NavigationPresentation presentation) =>
    runApp(_SheetRetirementFixture(presentation: presentation));

class _SheetRetirementFixture extends StatefulWidget {
  const _SheetRetirementFixture({required this.presentation});

  final NavigationPresentation presentation;

  @override
  State<_SheetRetirementFixture> createState() =>
      _SheetRetirementFixtureState();
}

class _SheetRetirementFixtureState extends State<_SheetRetirementFixture> {
  bool showScope = true;
  bool homeCommitted = false;
  String result = 'pending';
  late NavigationTransactions navigation;
  Future<bool> Function(List<Future<bool>>)? retireMountedHost;
  bool get isModal => widget.presentation == NavigationPresentation.modal;

  void removeScope() {
    if (!showScope) return;
    retireMountedHost?.call(const []);
    setState(() => showScope = false);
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
            child: Button(
              title: showScope
                  ? 'Remove ${isModal ? 'modal' : 'sheet'} scope'
                  : 'Recreate ${isModal ? 'modal' : 'sheet'} scope',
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

        Expanded(
          child: showScope
              ? _ComponentOwnedScope(
                  child: NavigationMountedHost(
                    onRetirementReady: (retire) => retireMountedHost = retire,
                    onMounted: (owner) {
                      navigation = owner;
                      owner
                          .push(
                            const NavigationRouteSpec<String>(
                              key: const ValueKey('home'),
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
                    content: (entry) => Container(
                      color: entry.spec.key != const ValueKey('home')
                          ? Colors.blue
                          : Colors.white,
                      child: Center(
                        child: SizedBox(
                          width: 250,
                          height: 56,
                          child: Button(
                            title: entry.spec.key == const ValueKey('home')
                                ? 'Open ${isModal ? 'modal' : 'sheet'}'
                                : isModal
                                ? 'Pop modal'
                                : 'Sheet content',
                            onPressed: () {
                              if (entry.spec.key != const ValueKey('home')) {
                                if (isModal) navigation.pop('done');
                                return;
                              }
                              final operation = navigation.push<String>(
                                NavigationRouteSpec<String>(
                                  key: ValueKey(isModal ? 'modal' : 'sheet'),
                                  compatibility: String,
                                  presentation: widget.presentation,
                                ),
                              );
                              operation.result.then(
                                (value) {
                                  if (mounted)
                                    setState(() => result = '$value');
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
                      ),
                    ),
                  ),
                )
              : Text('${isModal ? 'Modal' : 'Sheet'} scope retired'),
        ),
      ],
    ),
  );
}

class _ComponentOwnedScope extends StatelessWidget {
  const _ComponentOwnedScope({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}
