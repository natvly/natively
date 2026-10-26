import 'package:natively/natively.dart';

final _router = Router(defaultLocation: '/', routes: [
  NativeRoute(path: '/', builder: (_, _) => const _ImageScrollProbe()),
]);

void main() => runApp(NativeApp.router(router: _router));

class _ImageScrollProbe extends StatefulWidget {
  const _ImageScrollProbe();

  @override
  State<_ImageScrollProbe> createState() => _ImageScrollProbeState();
}

class _ImageScrollProbeState extends State<_ImageScrollProbe> {
  bool images = false;

  void jumpDeep() {
    void visit(Element element) {
      if (element is ScrollPosition) {
        (element as ScrollPosition).jumpTo(500000);
        return;
      }
      element.visitChildren(visit);
    }
    (context as Element).visitChildren(visit);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(images ? 'Images' : 'Empty boxes'),
      titleSize: .large,
      leading: IconButton.filled(
        tooltip: 'Toggle images',
        onPressed: () {
          print('IMAGE_MODE ${!images}');
          setState(() => images = !images);
        },
        icon: const Icon.adaptive(material: Icons.home, sfSymbol: SFSymbols.house),
      ),
      actions: [IconButton(
        tooltip: 'Jump deep',
        onPressed: jumpDeep,
        icon: const Icon.adaptive(material: Icons.add, sfSymbol: SFSymbols.plus),
      )],
    ),
    body: Scrollbar(child: SafeArea(
      top: false,
      bottom: false,
      child: ListView.builder(
        itemCount: 100000,
        itemBuilder: (_, index) => _ProbeRow(index: index, images: images),
      ),
    )),
  );
}

class _ProbeRow extends StatelessWidget {
  const _ProbeRow({required this.index, required this.images});

  final int index;
  final bool images;

  @override
  Widget build(BuildContext context) => Container(
    key: ValueKey('row-$index'),
    height: 180,
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
    color: index.isEven ? const Color(0xFFCC3D3D) : const Color(0xFF3D76CC),
    child: Row(spacing: 20, children: [
      Container(width: 100, height: 100, decoration: BoxDecoration(
        color: const Color(0xFFDDDDDD),
        borderRadius: const BorderRadius.all(Radius.circular(20)),
        image: images ? const DecorationImage(
          image: AssetImage('assets/running 5.jpg'), fit: BoxFit.cover,
        ) : null,
      )),
      Text('Item $index', style: const TextStyle(fontSize: 30)),
    ]),
  );
}
