import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/src/navigation/presentation_root.dart';
import 'package:test/test.dart';

class _Content extends StatelessWidget {
  const _Content(this.observe);
  final void Function(BuildContext) observe;
  @override
  Widget build(BuildContext context) {
    observe(context);
    return Button(label: 'Ready', onPressed: () {});
  }
}

void main() {
  test(
    'empty reservation becomes measured content without replacing its root',
    () {
      MediaQueryData? observed;
      TextDirection? direction;
      NativeControlRoot configuration(MediaQueryData? environment) =>
          NativeControlRoot(
            child: Stack(
              alignment: Alignment.topLeft,
              children: [
                NavigationPresentationRoot(
                  key: const ValueKey('route'),
                  environment: environment,
                  textDirection: TextDirection.rtl,
                  content: environment == null
                      ? null
                      : _Content((context) {
                          observed = MediaQuery.of(context);
                          direction = Directionality.of(context);
                        }),
                ),
              ],
            ),
          );
      final root = configuration(null).createElement();
      root.mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
      final reserved = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final id = reserved.presentationRootIds.single;
      expect(reserved.nodeCount, 2);
      expect(reserved[id]!.children, isEmpty);
      expect(reserved[id]!.frame, Rect.zero);
      expect(observed, isNull);

      const metrics = MediaQueryData(
        size: Size(280, 320),
        viewInsets: EdgeInsets.only(bottom: 90),
      );
      root.update(configuration(metrics));
      owner.flushLayout();
      final measured = root.materialiseIncremental(reserved);
      expect(measured.presentationRootIds, {id});
      expect(measured[id]!.frame, const Rect.fromLTWH(0, 0, 280, 320));
      expect(measured[id]!.children.length, 1);
      expect(
        measured[measured[id]!.children.single]!.frame,
        const Rect.fromLTWH(0, 0, 280, 320),
      );
      expect(observed, metrics);
      expect(direction, TextDirection.rtl);
      expect(measured.rootNode!.children, isEmpty);
      const resized = MediaQueryData(
        size: Size(300, 400),
        viewInsets: EdgeInsets.only(bottom: 120),
      );
      root.update(configuration(resized));
      owner.flushLayout();
      final after = root.materialiseIncremental(measured);
      expect(after.nodes.keys, measured.nodes.keys);
      expect(after[id]!.children, measured[id]!.children);
      expect(after[id]!.frame, const Rect.fromLTWH(0, 0, 300, 400));
      expect(observed, resized);
      expect(after, root.materialise(root));
    },
  );

  test('content cannot be constructed without measured bounds', () {
    expect(
      () => NavigationPresentationRoot(
        key: const ValueKey('route'),
        environment: null,
        textDirection: TextDirection.ltr,
        content: const SizedBox(),
      ),
      throwsArgumentError,
    );
    expect(
      () => NavigationPresentationRoot(
        key: const ValueKey('route'),
        environment: const MediaQueryData(),
        textDirection: TextDirection.ltr,
        content: const SizedBox(),
      ),
      throwsArgumentError,
    );
  });

  test('parent constraints cannot replace authoritative route bounds', () {
    final root = NativeControlRoot(
      child: NavigationPresentationRoot(
        key: const ValueKey('route'),
        environment: const MediaQueryData(size: Size(280, 320)),
        textDirection: TextDirection.ltr,
        content: const SizedBox(),
      ),
    ).createElement();
    root.mount(null, null);
    expect(
      () => root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800))),
      throwsStateError,
    );
    expect(() => root.materialise(root), throwsStateError);
  });

  test('measured environment without content fails explicitly', () {
    expect(
      () => NavigationPresentationRoot(
        key: const ValueKey('route'),
        environment: const MediaQueryData(size: Size(280, 320)),
        textDirection: TextDirection.ltr,
        content: null,
      ),
      throwsArgumentError,
    );
  });
}
