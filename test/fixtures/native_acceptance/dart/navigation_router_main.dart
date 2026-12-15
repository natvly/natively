import 'package:natively/natively.dart';

final router = Router(
  defaultLocation: '/',
  routes: [
    NativeRoute(
      path: '/',
      name: 'home',
      builder: (context, state) => const _HomePage(),

      routes: [
        NativeRoute<String>(
          path: 'modal',
          presentation: .modal,
          builder: (context, state) => const _OverlayPage('Native modal'),
        ),

        NativeRoute<String>(
          path: 'sheet',
          presentation: const .sheet(),
          builder: (context, state) => const _OverlayPage('Native sheet'),
        ),
      ],
    ),

    NativeRoute(
      path: '/store/:storeId',
      name: 'store',

      builder: (context, state) {
        return _StorePage(
          storeId: state.pathParameters['storeId']!,
          tag: state.queryParameters['tag']?.singleOrNull,
        );
      },

      routes: [
        NativeRoute<String>(
          path: 'product/:productId',
          name: 'product',
          builder: (context, state) {
            return _ProductPage(productId: state.pathParameters['productId']!);
          },
        ),
      ],
    ),

    NativeRoute(
      path: '/editor',
      builder: (context, state) =>
          _LinkEditorPage(tag: state.queryParameters['tag']?.singleOrNull),
    ),
  ],
);

void main() {
  runApp(NativeApp.router(router: router));
}

class _HomePage extends StatefulWidget {
  const _HomePage();

  @override
  State<_HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<_HomePage> {
  String? result;

  Future<void> _open(BuildContext context, String path) async {
    final value = await Navigator.of(context).pushPath<String>(path);
    if (mounted) setState(() => result = value);
  }

  @override
  Widget build(BuildContext context) => Container(
    color: Colors.white,
    alignment: Alignment.center,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 240,
          height: 60,
          child: TextButton(
            child: const Text('Push store 42'),
            onPressed: () => Navigator.of(context).pushPath('/store/42'),
          ),
        ),
        SizedBox(
          width: 240,
          height: 60,
          child: TextButton(
            child: const Text('Go to store 42'),
            onPressed: () => Navigator.of(context).goPath('/store/42'),
          ),
        ),
        SizedBox(
          width: 240,
          height: 60,
          child: TextButton(
            child: const Text('Go to product 100'),
            onPressed: () =>
                Navigator.of(context).goPath('/store/42/product/100'),
          ),
        ),
        SizedBox(
          width: 240,
          height: 60,
          child: TextButton(
            child: const Text('Present modal'),
            onPressed: () => _open(context, '/modal'),
          ),
        ),
        SizedBox(
          width: 240,
          height: 60,
          child: TextButton(
            child: const Text('Present sheet'),
            onPressed: () => _open(context, '/sheet'),
          ),
        ),
        Text('Overlay result: ${result ?? 'none'}'),
      ],
    ),
  );
}

class _OverlayPage extends StatelessWidget {
  const _OverlayPage(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Container(
    color: title == 'Native modal' ? Colors.white : null,
    alignment: Alignment.center,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title),
        SizedBox(
          width: 240,
          height: 60,
          child: TextButton(
            child: const Text('Dismiss with result'),
            onPressed: () => Navigator.of(context).pop('done'),
          ),
        ),
      ],
    ),
  );
}

class _StorePage extends StatefulWidget {
  const _StorePage({required this.storeId, required this.tag});

  final String storeId;
  final String? tag;

  @override
  State<_StorePage> createState() => _StorePageState();
}

class _StorePageState extends State<_StorePage> {
  String? result;

  @override
  Widget build(BuildContext context) => Container(
    color: Colors.white,
    alignment: Alignment.center,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Store ${widget.storeId}'),
        Text('Tag: ${widget.tag ?? 'none'}'),
        SizedBox(
          width: 240,
          height: 60,
          child: TextButton(
            child: const Text('Push product 100'),
            onPressed: () async {
              final value = await Navigator.of(context).pushNamed<String>(
                'product',
                pathParameters: {'storeId': widget.storeId, 'productId': '100'},
              );
              if (mounted) setState(() => result = value);
            },
          ),
        ),
        Text('Product result: ${result ?? 'none'}'),
        SizedBox(
          width: 240,
          height: 60,
          child: TextButton(
            child: const Text('Go home'),
            onPressed: () => Navigator.of(context).goNamed('home'),
          ),
        ),
        SizedBox(
          width: 240,
          height: 60,
          child: TextButton(
            child: const Text('Replace with store 99'),
            onPressed: () => Navigator.of(context).replacePath('/store/99'),
          ),
        ),
      ],
    ),
  );
}

class _ProductPage extends StatelessWidget {
  const _ProductPage({required this.productId});

  final String productId;

  @override
  Widget build(BuildContext context) => Container(
    color: Colors.white,
    alignment: Alignment.center,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Product $productId'),
        SizedBox(
          width: 240,
          height: 60,
          child: TextButton(
            child: const Text('Pop with result'),
            onPressed: () => Navigator.of(context).pop('done'),
          ),
        ),
        SizedBox(
          width: 240,
          height: 60,
          child: TextButton(
            child: const Text('Go to product 101'),
            onPressed: () =>
                Navigator.of(context).goPath('/store/42/product/101'),
          ),
        ),
        SizedBox(
          width: 240,
          height: 60,
          child: TextButton(
            child: const Text('Go to store 99'),
            onPressed: () => Navigator.of(context).goPath('/store/99'),
          ),
        ),
      ],
    ),
  );
}

class _LinkEditorPage extends StatefulWidget {
  const _LinkEditorPage({required this.tag});

  final String? tag;

  @override
  State<_LinkEditorPage> createState() => _LinkEditorPageState();
}

class _LinkEditorPageState extends State<_LinkEditorPage> {
  final controller = TextEditingController(text: 'Link editor');
  final focus = FocusNode();

  @override
  void dispose() {
    controller.dispose();
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
    color: Colors.white,
    alignment: Alignment.center,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Editor tag: ${widget.tag ?? 'none'}'),
        SizedBox(
          width: 300,
          height: 60,
          child: TextField(controller: controller, focusNode: focus),
        ),
        SizedBox(
          width: 300,
          height: 60,
          child: TextButton(
            child: const Text('Focus link editor'),
            onPressed: focus.requestFocus,
          ),
        ),
      ],
    ),
  );
}
