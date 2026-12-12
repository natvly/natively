import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

void main() {
  for (final lazy in [false, true]) {
    for (final behavior in ScrollViewKeyboardDismissBehavior.values) {
      test(
        '${lazy ? "lazy" : "ordinary"} scroll maps $behavior without replacing identity',
        () {
          final root = NativeControlRoot(
            child: _ScrollContent(lazy: lazy, behavior: behavior),
          ).createElement();
          root.updateMeasurementContext(_context(1));
          root.mount(null, null);
          final owner = LayoutOwner()..rootNode = root.layoutNode;
          owner.stageRootConstraints(
            BoxConstraints.tight(const Size(300, 600)),
          );
          owner.flushLayout();
          final first = root.materialiseIncremental(
            const NativeTreeSnapshot.empty(),
          );
          final scroll = first.nodes.values.singleWhere(
            (node) => node.viewType == const NativeViewType('UIScrollView'),
          );
          // These are the independently specified wire values, not enum indexes.
          final expected = switch (behavior) {
            ScrollViewKeyboardDismissBehavior.manual => 0,
            ScrollViewKeyboardDismissBehavior.onDrag => 1,
            ScrollViewKeyboardDismissBehavior.interactive => 2,
          };
          expect(
            scroll.properties['keyboardDismissBehavior'],
            NativeValue.int(expected),
          );
          root.update(
            NativeControlRoot(
              child: _ScrollContent(
                lazy: lazy,
                behavior: ScrollViewKeyboardDismissBehavior.manual,
              ),
            ),
          );
          owner.flushLayout();
          final next = root.materialiseIncremental(first);
          final retained = next.nodes.values.singleWhere(
            (node) => node.viewType == const NativeViewType('UIScrollView'),
          );
          expect(retained.id, scroll.id);
          expect(
            retained.properties['keyboardDismissBehavior'],
            const NativeValue.int(0),
          );
          root.deactivate();
          root.unmount();
        },
      );
    }
    for (final behavior in [
      ScrollViewKeyboardDismissBehavior.manual,
      ScrollViewKeyboardDismissBehavior.onDrag,
    ]) {
      test(
        '${lazy ? "lazy" : "ordinary"} $behavior does not require interactive capability',
        () {
          final root = NativeControlRoot(
            child: _ScrollContent(lazy: lazy, behavior: behavior),
          ).createElement();
          root.updateMeasurementContext(_context(0));
          root.mount(null, null);
          root.layoutNode.layout(BoxConstraints.tight(const Size(300, 600)));
          final snapshot = root.materialiseIncremental(
            const NativeTreeSnapshot.empty(),
          );
          final scroll = snapshot.nodes.values.singleWhere(
            (node) => node.viewType == const NativeViewType('UIScrollView'),
          );
          expect(
            scroll.properties['keyboardDismissBehavior'],
            NativeValue.int(
              behavior == ScrollViewKeyboardDismissBehavior.manual ? 0 : 1,
            ),
          );
          root.deactivate();
          root.unmount();
        },
      );
    }

    for (final capability in [0, 2]) {
      test(
        '${lazy ? "lazy" : "ordinary"} interactive rejects absent/unknown capability $capability',
        () {
          final root = NativeControlRoot(
            child: _ScrollContent(
              lazy: lazy,
              behavior: ScrollViewKeyboardDismissBehavior.interactive,
            ),
          ).createElement();
          root.updateMeasurementContext(_context(capability));
          root.mount(null, null);
          expect(() {
            root.layoutNode.layout(BoxConstraints.tight(const Size(300, 600)));
            root.materialiseIncremental(const NativeTreeSnapshot.empty());
          }, throwsUnsupportedError);
          root.deactivate();
          root.unmount();
        },
      );
    }
  }
}

ConfiguredButtonMeasurementContext _context(int capability) =>
    ConfiguredButtonMeasurementContext(
      platform: 1,
      mappingVersion: 1,
      metricContextSerial: 1,
      density: 1,
      locale: 'en',
      resourceIdentity: 'test',
      scrollKeyboardDismissalVersion: capability,
    );

class _ScrollContent extends StatelessWidget {
  const _ScrollContent({required this.lazy, required this.behavior});

  final bool lazy;
  final ScrollViewKeyboardDismissBehavior behavior;

  @override
  Widget build(BuildContext context) => lazy
      ? ListView(
          keyboardDismissBehavior: behavior,
          children: const [SizedBox(height: 1200)],
        )
      : SingleChildScrollView(
          keyboardDismissBehavior: behavior,
          child: const SizedBox(height: 1200),
        );
}
