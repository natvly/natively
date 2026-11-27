import 'package:natively/natively.dart';

void main() {
  final router = Router(
    defaultLocation: '/',
    routes: [
      NativeRoute<void>(
        path: '/',
        builder: (context, state) => const HomePage(),
      ),
      NativeRoute<void>(
        path: '/notes/:id',
        builder: (context, state) => NotePage(id: state.pathParameters['id']!),
      ),
    ],
  );

  runApp(NativeApp.router(router: router));
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppBar(title: Text('Notes')),

      body: Center(
        child: TextButton(
          onPressed: () async {
            await Navigator.pushPath<void>(context, '/notes/42');
          },

          child: const Text('Open note 42'),
        ),
      ),
    );
  }
}

class NotePage extends StatelessWidget {
  const NotePage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppBar(title: Text('Note')),

      body: Center(child: Text('Note $id')),
    );
  }
}
