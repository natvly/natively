import 'package:natively_engine/natively_engine.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

class _Measurement extends IntrinsicMeasurementService {
  @override
  MeasurementResult measure(MeasurementRequest request) =>
      const MeasurementResult(size: Size(44, 44));

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) =>
      requests.map(measure).toList();

  @override
  MeasurementResult measureButton(ConfiguredButtonMeasurementRequest request) =>
      const MeasurementResult(size: Size(44, 44));
}

class _Transport implements MutationConsumer {
  @override
  void consume(MutationBatch batch) {}
}

class _Page extends StatelessWidget {
  const _Page();

  // Simulates a changed build method, rebuilding the existing Element.
  static bool centered = false;

  @override
  Widget build(BuildContext context) {
    final button = IconButton(
      onPressed: () {},
      icon: const Icon.adaptive(
        material: Icons.save,
        sfSymbol: SFSymbols.squareAndArrowDown,
      ),
    );
    return Scaffold(
      body: centered ? Center(child: button) : button,
      floatingActionButton: const SizedBox(
        width: 20,
        height: 20,
        child: DecoratedBox(decoration: BoxDecoration()),
      ),
    );
  }
}

void main() {
  for (final platform in [1, 2]) {
    test('Scaffold body wraps and unwraps on reassembly: $platform', () {
      _Page.centered = false;
      final owner = LayoutOwner();
      final engine = NativelyEngine(layoutOwner: owner, consumer: _Transport());
      final root =
          NativeControlRoot(
              navigationSessionEpoch: 33,
              measurementService: _Measurement(),
              child: const Directionality(
                textDirection: TextDirection.ltr,
                child: _Page(),
              ),
            ).createElement()
            ..assignScheduler(engine.dirtyQueue)
            ..updateMeasurementContext(
              ConfiguredButtonMeasurementContext(
                nativeButtonTypographyVersion: 1,
                nativeButtonIconMetricsVersion: 1,
                platform: platform,
                mappingVersion: platform == 1 ? 6 : 3,
                metricContextSerial: 1,
                density: 1,
                locale: 'en',
                resourceIdentity: 'fixture',
              ),
            )
            ..mount(null, null);
      engine.rootElement = root;
      engine.materializer = DelegateNativeTreeMaterializer(
        root.materialise,
        materialiseIncrementalCallback: (_, previous) {
          final desired = root.materialiseIncremental(previous);
          expect(root.resolvePublicationBoundaries(previous, desired), isNull);
          return NativeMaterializationResult(
            snapshot: desired,
            changeSet: root.changeSet,
          );
        },
      );
      owner.rootNode = root.layoutNode;
      owner.stageRootConstraints(
        const BoxConstraints.tightFor(width: 400, height: 800),
      );
      engine.flush();
      var previous = engine.committedSnapshot;
      root.acknowledgePendingMutations(snapshot: previous);
      addTearDown(() {
        root.deactivate();
        root.unmount();
        _Page.centered = false;
      });
      final sibling = previous.nodes.values.last;
      for (final centered in [true, true, false, false, true]) {
        final replaced = centered != _Page.centered;
        _Page.centered = centered;
        void reassemble(Element element) {
          element.markNeedsBuild();
          element.visitChildren(reassemble);
        }

        reassemble(root);
        engine.flush();
        final desired = engine.committedSnapshot;
        expect(desired[sibling.id], sibling);
        final diff = const NativeDiffer().diff(
          previous: previous,
          next: desired,
        );
        expect(
          diff.mutations.whereType<CreateNodeMutation>(),
          hasLength(replaced ? 1 : 0),
        );
        expect(
          diff.mutations.whereType<DeleteNodeMutation>(),
          hasLength(replaced ? 1 : 0),
        );
        if (!replaced) {
          expect(desired.nodes.keys.toSet(), previous.nodes.keys.toSet());
          root.acknowledgePendingMutations(snapshot: desired);
          previous = desired;
          continue;
        }
        final created = diff.mutations.whereType<CreateNodeMutation>().single;
        final button = desired[created.id]!;
        if (centered) {
          expect(button.frame.left + button.frame.width / 2, 200);
          expect(button.frame.top + button.frame.height / 2, 400);
        }
        root.acknowledgePendingMutations(snapshot: desired);
        previous = desired;
      }
    });
  }
}
