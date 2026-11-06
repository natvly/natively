// Runnable in a generated Natively application on iOS 17+ or Android.
// ignore_for_file: depend_on_referenced_packages
import 'package:natively/natively.dart';

void main() => runApp(const NativeApp(home: _SymbolsPage()));

class _SymbolsPage extends StatefulWidget {
  const _SymbolsPage();

  @override
  State<_SymbolsPage> createState() => _SymbolsPageState();
}

class _SymbolsPageState extends State<_SymbolsPage> {
  bool _rtl = false;
  bool _explicitVariant = false;

  @override
  Widget build(BuildContext context) {
    // The base is available in iOS 15; the explicit RTL form requires iOS 17.
    final symbol = _explicitVariant
        ? SFSymbols.checkmarkBubbleRtl
        : SFSymbols.checkmarkBubble;

    return Directionality(
      textDirection: _rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('SF Symbols'),
          actions: [
            IconButton(
              tooltip: 'Confirmed message',
              onPressed: () {},
              icon: Icon.adaptive(material: Icons.check, sfSymbol: symbol),
            ),
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${symbol.name} — iOS ${symbol.introducedIn}+'),
              const Text(
                'Standalone attachment / native button / AppBar action',
              ),
              _SymbolSample(symbol: symbol),
              TextButton(
                onPressed: () => setState(() => _rtl = !_rtl),
                child: Text('Dart direction: ${_rtl ? "RTL" : "LTR"}'),
              ),
              TextButton(
                onPressed: () =>
                    setState(() => _explicitVariant = !_explicitVariant),
                child: Text('Explicit RTL resource: $_explicitVariant'),
              ),
              const Text(
                'Dart direction preserves this resource name. Native app/window '
                'traits and the displaying container own automatic adaptation. '
                'The explicit .rtl resource keeps its native meaning.',
              ),
              const Icon.adaptive(
                material: Icons.check,
                sfSymbol: SFSymbols.checkmarkBubbleFill,
                semanticLabel: 'Confirmed message, filled',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SymbolSample extends StatelessWidget {
  const _SymbolSample({required this.symbol});

  final SFSymbol symbol;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon.adaptive(
        material: Icons.check,
        sfSymbol: symbol,
        semanticLabel: 'Confirmed message',
      ),
      IconButton(
        tooltip: 'Confirmed message',
        onPressed: () {},
        icon: Icon.adaptive(material: Icons.check, sfSymbol: symbol),
      ),
    ],
  );
}
