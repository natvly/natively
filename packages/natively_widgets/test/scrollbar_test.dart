import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

NativeNode _scrollNode(NativeTreeSnapshot snapshot) {
  return snapshot.nodes.values.singleWhere(
    (node) => node.viewType == const NativeViewType('UIScrollView'),
  );
}

void main() {
  group('Scrollbar', () {
    test('SingleChildScrollView hides native indicator by default', () {
      final root = NativeControlRoot(
        child: const SingleChildScrollView(
          child: SizedBox(width: 100, height: 600),
        ),
      ).createElement();
      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(100, 200)));

      final node = _scrollNode(
        root.materialiseIncremental(const NativeTreeSnapshot.empty()),
      );
      expect(
        node.properties['scrollbarVisible'],
        equals(const NativeValue.bool(false)),
      );
    });

    test('Scrollbar opts SingleChildScrollView into native indicator', () {
      final root = NativeControlRoot(
        child: const Scrollbar(
          child: SingleChildScrollView(
            child: SizedBox(width: 100, height: 600),
          ),
        ),
      ).createElement();
      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(100, 200)));

      final node = _scrollNode(
        root.materialiseIncremental(const NativeTreeSnapshot.empty()),
      );
      expect(
        node.properties['scrollbarVisible'],
        equals(const NativeValue.bool(true)),
      );
    });

    test('ListView and GridView also inherit the scrollbar opt-in', () {
      for (final scrollable in <Widget>[
        ListView.builder(
          itemCount: 20,
          itemExtent: 40,
          itemBuilder: (_, index) => Text('Item $index'),
        ),
        GridView.builder(
          itemCount: 20,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
          ),
          itemBuilder: (_, index) => Text('Tile $index'),
        ),
      ]) {
        final root = NativeControlRoot(
          child: Scrollbar(child: scrollable),
        ).createElement();
        root.mount(null, null);
        root.layoutNode.layout(BoxConstraints.tight(const Size(320, 400)));

        final node = _scrollNode(
          root.materialiseIncremental(const NativeTreeSnapshot.empty()),
        );
        expect(
          node.properties['scrollbarVisible'],
          equals(const NativeValue.bool(true)),
        );
      }
    });

    test(
      'Scrollbar controller must match descendant scrollable controller',
      () {
        final scrollbarController = ScrollController();
        final scrollViewController = ScrollController();
        final root = NativeControlRoot(
          child: Scrollbar(
            controller: scrollbarController,
            child: SingleChildScrollView(
              controller: scrollViewController,
              child: const SizedBox(width: 100, height: 600),
            ),
          ),
        ).createElement();
        root.mount(null, null);
        root.layoutNode.layout(BoxConstraints.tight(const Size(100, 200)));

        expect(
          () => root.materialiseIncremental(const NativeTreeSnapshot.empty()),
          throwsStateError,
        );
      },
    );

    test('unsupported painted scrollbar options fail loudly', () {
      final root = NativeControlRoot(
        child: const Scrollbar(
          thickness: 8.0,
          child: SingleChildScrollView(
            child: SizedBox(width: 100, height: 600),
          ),
        ),
      ).createElement();

      expect(() => root.mount(null, null), throwsA(isA<UnsupportedError>()));
    });
  });
}
