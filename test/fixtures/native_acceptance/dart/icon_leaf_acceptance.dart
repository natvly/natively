import 'package:natively/natively.dart';

// Standalone symbols exercise native intrinsic measurement, not button fitting.
void main() => runApp(const NativeApp(home: _IconLeafPage()));

class _IconLeafPage extends StatelessWidget {
  const _IconLeafPage();

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: SafeArea(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _SymbolLeaf(size: 16),
            _SymbolLeaf(size: 24),
            _SymbolLeaf(size: 48),
          ],
        ),
      ),
    ),
  );
}

class _SymbolLeaf extends StatelessWidget {
  const _SymbolLeaf({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => Icon.adaptive(
    material: Icons.save,
    sfSymbol: SFSymbols.squareAndArrowDown,
    size: size,
    semanticLabel: 'Natural symbol ${size.toInt()}',
    color: const Color(0xff007aff),
  );
}
