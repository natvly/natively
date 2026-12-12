import 'package:natively/natively.dart';

final _router = Router(
  defaultLocation: '/',
  routes: [
    NativeRoute(path: '/', builder: (context, state) => const _HomePage()),
    NativeRoute(
      path: '/sheet',
      presentation: .sheet(),
      builder: (context, state) => const _SheetPage(),
    ),
  ],
);

void main() => runApp(NativeApp.router(router: _router));

class _HomePage extends StatelessWidget {
  const _HomePage();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const AppBar(title: Text('Home actions')),
    body: Center(
      child: IconButton(
        tooltip: 'Add',
        onPressed: () => Navigator.pushPath(context, '/sheet'),
        icon: const Icon.adaptive(
          material: Icons.add,
          sfSymbol: SFSymbols.plus,
        ),
      ),
    ),
  );
}

class _SheetPage extends StatelessWidget {
  const _SheetPage();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Sheet actions'),
      actions: [
        IconButton(
          tooltip: 'Close sheet',
          onPressed: () => Navigator.pop(context),
          icon: const Icon.adaptive(
            material: Icons.close,
            sfSymbol: SFSymbols.xmark,
          ),
        ),
      ],
    ),
    body: const SafeArea(child: Text('Sheet body')),
  );
}
