import 'dart:async';

import 'package:natively/natively.dart';

void main() {
  final router = Router(
    defaultLocation: '/',
    routes: [
      NativeRoute<void>(
        path: '/',
        builder: (context, state) => const DriverHome(),
        routes: [
          NativeRoute<void>(
            path: 'note/:id',
            name: 'note',
            builder: (context, state) =>
                DriverDetail(id: state.pathParameters['id']!),
          ),
        ],
      ),
    ],
  );

  runApp(NativeApp.router(router: LoggingRouterDriver(router)));
}

class LoggingRouterDriver implements RouterDriver {
  LoggingRouterDriver(this.delegate);

  final RouterDriver delegate;

  @override
  Uri get defaultLocation => delegate.defaultLocation;

  @override
  FutureOr<RouterConfiguration> resolve(
    RouterIntent intent,
    RouterSnapshot snapshot,
  ) {
    return delegate.resolve(intent, snapshot);
  }

  @override
  Uri locationForName(
    String name, {
    Map<String, String> pathParameters = const {},
    Map<String, List<String>> queryParameters = const {},
  }) {
    return delegate.locationForName(
      name,
      pathParameters: pathParameters,
      queryParameters: queryParameters,
    );
  }

  @override
  void didCommit(RouterSnapshot snapshot) {
    delegate.didCommit(snapshot);
    print(
      'Committed revision ${snapshot.revision}: ${snapshot.committedLocation}',
    );
  }
}

class DriverHome extends StatelessWidget {
  const DriverHome({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppBar(title: Text('Notes')),

      body: Center(
        child: TextButton(
          onPressed: () async {
            await Navigator.pushNamed<void>(
              context,
              'note',
              pathParameters: const {'id': '42'},
            );
          },

          child: const Text('Open note 42'),
        ),
      ),
    );
  }
}

class DriverDetail extends StatelessWidget {
  const DriverDetail({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppBar(title: Text('Note')),

      body: Center(child: Text('Note $id')),
    );
  }
}
