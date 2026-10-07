import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _DisposalRoute<T> extends PageRouteBuilder<T> {
  _DisposalRoute({required super.pageBuilder, super.settings});

  bool get observedHasActiveRouteBelow => hasActiveRouteBelow;

  final nextChanges = <Route<dynamic>?>[];
  final poppedNext = <Route<dynamic>>[];
  @override
  void didChangeNext(Route<dynamic>? route) {
    nextChanges.add(route);
    super.didChangeNext(route);
  }

  @override
  void didPopNext(Route<dynamic> route) {
    poppedNext.add(route);
    super.didPopNext(route);
  }

  int disposalCount = 0;
  NavigatorState? ownerAtDisposal;
  @override
  void dispose() {
    disposalCount++;
    ownerAtDisposal = navigator;
    super.dispose();
  }
}

void main() {
  testWidgets(
    'explicit initial factory, scope, committed route queries and typed result',
    (tester) async {
      late NavigatorState navigator;
      late BuildContext homeContext;
      final home = _DisposalRoute<void>(
        settings: const RouteSettings(name: 'home', arguments: 17),
        pageBuilder: (context, _, _) {
          homeContext = context;
          return const SizedBox();
        },
      );
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Navigator(
            onGenerateInitialRoutes: (state, name) {
              navigator = state;
              expect(name, '/');
              expect(Navigator.of(state.context), same(state));
              return [home];
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(Navigator.of(homeContext), same(navigator));
      expect(Navigator.of(homeContext, rootNavigator: true), same(navigator));
      expect(home.settings.arguments, 17);
      expect(home.isCurrent, isTrue);
      expect(home.isFirst, isTrue);
      expect(navigator.canPop(), isFalse);
      final detail = _DisposalRoute<String>(
        pageBuilder: (_, _, _) => const SizedBox(),
      );
      final result = Navigator.push<String>(homeContext, detail);
      expect(result, same(detail.popped));
      await tester.pumpAndSettle();
      expect(detail.isCurrent, isTrue);
      expect(detail.observedHasActiveRouteBelow, isTrue);
      expect(home.isCurrent, isFalse);
      expect(home.nextChanges, [null, detail]);
      expect(detail.nextChanges, [null]);
      expect(Navigator.canPop(homeContext), isTrue);
      expect(detail.disposalCount, 0);
      Navigator.pop<String>(homeContext, 'done');
      expect(detail.disposalCount, 0);
      await tester.pumpAndSettle();
      expect(await result, 'done');
      expect(home.poppedNext, [detail]);
      expect(home.nextChanges, [null, detail]);
      expect(detail.disposalCount, 1);
      expect(detail.ownerAtDisposal, same(navigator));
      expect(detail.navigator, isNull);
      expect(detail.isActive, isFalse);
      expect(home.isCurrent, isTrue);
      expect(navigator.canPop(), isFalse);
    },
  );

  testWidgets('nearest root and missing scopes', (tester) async {
    late NavigatorState outer;
    late NavigatorState inner;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Builder(
          builder: (context) {
            expect(Navigator.maybeOf(context), isNull);
            expect(Navigator.canPop(context), isFalse);
            expect(() => Navigator.of(context), throwsFlutterError);
            return Navigator(
              onGenerateInitialRoutes: (state, _) {
                outer = state;
                return [
                  PageRouteBuilder<void>(
                    pageBuilder: (_, _, _) => Navigator(
                      onGenerateInitialRoutes: (state, _) {
                        inner = state;
                        expect(Navigator.of(state.context), same(inner));
                        expect(
                          Navigator.of(state.context, rootNavigator: true),
                          same(outer),
                        );
                        return [
                          PageRouteBuilder<void>(
                            pageBuilder: (context, _, _) {
                              expect(Navigator.of(context), same(inner));
                              expect(
                                Navigator.of(context, rootNavigator: true),
                                same(outer),
                              );
                              return const SizedBox();
                            },
                          ),
                        ];
                      },
                    ),
                  ),
                ];
              },
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(inner, isNot(same(outer)));
  });
}
