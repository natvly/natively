import 'package:natively/natively.dart';

final _router = Router(
  defaultLocation: '/',
  routes: [
    NativeRoute(path: '/', builder: (_, _) => const _Home()),
    NativeRoute(path: '/detail', builder: (_, _) => const _Detail()),
  ],
);

void main() => runApp(NativeApp.router(router: _router));

class _Home extends StatelessWidget {
  const _Home();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const AppBar(title: Text('Leading home')),
    body: Center(
      child: TextButton(
        onPressed: () => Navigator.pushPath(context, '/detail'),
        child: const Text('Open leading detail'),
      ),
    ),
  );
}

class _Detail extends StatefulWidget {
  const _Detail();

  @override
  State<_Detail> createState() => _DetailState();
}

class _DetailState extends State<_Detail> {
  bool _custom = false;
  bool _imply = true;
  int _taps = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Leading detail'),
      automaticallyImplyLeading: _imply,
      leading: _custom
          ? IconButton(
              tooltip: 'Custom leading',
              onPressed: () => setState(() => _taps++),
              icon: const Icon.adaptive(
                material: Icons.add,
                sfSymbol: SFSymbols.plus,
              ),
            )
          : null,
      actions: [
        IconButton(
          tooltip: 'Trailing action',
          onPressed: () {},
          icon: const Icon.adaptive(
            material: Icons.save,
            sfSymbol: SFSymbols.squareAndArrowDown,
          ),
        ),
      ],
    ),
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Custom taps: $_taps'),
          TextButton(
            onPressed: () => setState(() => _custom = !_custom),
            child: const Text('Toggle custom leading'),
          ),
          TextButton(
            onPressed: () => setState(() => _imply = !_imply),
            child: const Text('Toggle implied leading'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Explicit pop'),
          ),
        ],
      ),
    ),
  );
}
