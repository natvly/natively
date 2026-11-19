import 'package:natively_engine/natively_engine.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

class _Measurement extends IntrinsicMeasurementService {
  @override
  MeasurementResult measureParagraph(ParagraphMeasurementRequest request) =>
      measure(request.text);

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

/// Stands in for an application build rejected by a framework check, such as
/// an availability or capability error raised while building a route body.
class _Body extends StatelessWidget {
  const _Body();

  static bool rejects = true;

  @override
  Widget build(BuildContext context) {
    if (rejects) throw StateError('first actionable cause');
    return const Text('Recovered body');
  }
}

void reassemble(Element element) {
  element.markNeedsBuild();
  element.visitChildren(reassemble);
}

void main() {
  for (final platform in [1, 2]) {
    test(
      'a rejected Scaffold body build keeps reporting its cause and recovers: $platform',
      () {
        _Body.rejects = true;
        addTearDown(() => _Body.rejects = true);
        final owner = LayoutOwner();
        final engine = NativelyEngine(
          layoutOwner: owner,
          consumer: _Transport(),
        );
        final root =
            NativeControlRoot(
                measurementService: _Measurement(),
                child: const Directionality(
                  textDirection: TextDirection.ltr,
                  child: Scaffold(body: _Body()),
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
          materialiseIncrementalCallback: (_, previous) =>
              NativeMaterializationResult(
                snapshot: root.materialiseIncremental(previous),
                changeSet: root.changeSet,
              ),
        );
        owner.rootNode = root.layoutNode;
        owner.stageRootConstraints(
          const BoxConstraints.tightFor(width: 400, height: 800),
        );

        final cause = isA<StateError>().having(
          (error) => error.message,
          'message',
          'first actionable cause',
        );
        // Each retry of the rejected configuration must report the
        // application's own error, never a secondary framework failure from
        // the replacement it interrupted.
        for (var attempt = 0; attempt < 3; attempt++) {
          expect(engine.flush, throwsA(cause), reason: 'attempt $attempt');
          // Fresh build input (as from hot reload or a route rebuild) is what
          // releases a retained build failure for another attempt.
          reassemble(root);
        }

        _Body.rejects = false;
        reassemble(root);
        engine.flush();
        expect(
          engine.committedSnapshot.nodes.values.where(
            (node) => node.properties.values.any(
              (value) => value.toString().contains('Recovered body'),
            ),
          ),
          hasLength(1),
          reason: 'the recovered body is published',
        );
        root.deactivate();
        root.unmount();
      },
    );
  }
}
