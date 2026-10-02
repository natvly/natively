import 'dart:developer' as developer;

import 'package:natively/natively.dart';
import 'package:natively_widgets/src/navigation/mounted_host.dart';
import 'package:natively_widgets/src/navigation/transaction.dart';

// Internal production-adapter acceptance through the ordinary application
// runtime. Application-facing usage lives in navigation_public_main.dart.
void main() => runNavigationRuntime();

void runNavigationRuntime({
  bool suffixRemoval = false,
  NavigationPresentation detailPresentation = .page,
}) {
  late NavigationTransactions navigation;
  late Future<void> homeReady;
  late Future<void> detailsReady;
  late Future<void> thirdReady;

  NavigationRouteSpec<String> route(String name) => NavigationRouteSpec<String>(
    key: ValueKey(name),
    compatibility: String,
    presentation: name == 'home' ? .page : detailPresentation,
  );

  runApp(
    NavigationMountedHost(
      diagnostic: (message) =>
          developer.log('NAVIGATION_RUNTIME failure: $message'),
      onMounted: (owner) {
        navigation = owner;
        homeReady = owner.push(route('home')).committed;
        homeReady.then((_) {
          developer.log('NAVIGATION_RUNTIME first route committed');
        });
      },
      content: (entry) => SafeArea(
        child: Center(
          child: SizedBox(
            width: 240,
            height: 60,
            child: entry.spec.key == const ValueKey('home')
                ? _Home(
                    ready: homeReady,
                    push: () async {
                      final operation = navigation.push(route('details'));
                      detailsReady = operation.committed;
                      await operation.committed;
                      developer.log('NAVIGATION_RUNTIME details committed');
                      return operation.result;
                    },
                  )
                : _Details(
                    ready: entry.spec.key == const ValueKey('third')
                        ? thirdReady
                        : detailsReady,
                    title: !suffixRemoval
                        ? 'Pop details'
                        : entry.spec.key == const ValueKey('third')
                        ? 'Return home'
                        : 'Push third',
                    pop: () async {
                      if (!suffixRemoval) {
                        await navigation.pop('done');
                      } else if (entry.spec.key == const ValueKey('third')) {
                        await navigation.reconcile([route('home')]);
                      } else {
                        final operation = navigation.push(route('third'));
                        thirdReady = operation.committed;
                        await operation.committed;
                        await operation.result;
                      }
                    },
                  ),
          ),
        ),
      ),
    ),
  );
}

class _Home extends StatefulWidget {
  const _Home({required this.ready, required this.push});
  final Future<void> ready;
  final Future<String?> Function() push;
  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  String? result;
  bool ready = false;
  @override
  void initState() {
    super.initState();
    widget.ready.then((_) {
      if (mounted) setState(() => ready = true);
    });
  }

  @override
  Widget build(BuildContext context) => !ready
      ? const Text('Preparing route')
      : Button(
          title: result == null ? 'Push details' : 'Push again ($result)',
          onPressed: () async {
            final value = await widget.push();
            if (!mounted) return;
            setState(() => result = value);
            developer.log('NAVIGATION_RUNTIME pop result=$value');
          },
        );
}

class _Details extends StatefulWidget {
  const _Details({required this.ready, required this.pop, required this.title});
  final String title;
  final Future<void> ready;
  final Future<void> Function() pop;
  @override
  State<_Details> createState() => _DetailsState();
}

class _DetailsState extends State<_Details> {
  bool ready = false;
  @override
  void initState() {
    super.initState();
    widget.ready.then((_) {
      if (mounted) setState(() => ready = true);
    });
  }

  @override
  Widget build(BuildContext context) => !ready
      ? const Text('Preparing route')
      : Button(title: widget.title, onPressed: widget.pop);
}
