import 'package:natively/natively.dart';
import 'package:natively_layout/natively_layout.dart'
    show
        CachedIntrinsicMeasurementService,
        ConfiguredButtonMeasurementContext,
        FakeIntrinsicMeasurementService,
        LayoutOwner,
        LinearProgressMeasurementRequest,
        MeasurementResult;
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart' show NativeControlRoot;
import 'package:test/test.dart';

void main() {
  test(
    'retains the native view, fits the mode and clears the numeric property',
    () {
      final measure = _Measurement();
      final cache = CachedIntrinsicMeasurementService(delegate: measure);
      final owner = LayoutOwner();

      NativeControlRoot configuration(double? value) {
        return NativeControlRoot(
          measurementService: cache,
          linearProgressVersion: 1,

          child: Center(
            child: LinearProgressIndicator(
              value: value,
              semanticsLabel: 'Import progress',
            ),
          ),
        );
      }

      final root = configuration(.4).createElement()
        ..updateMeasurementContext(
          const ConfiguredButtonMeasurementContext(
            platform: 1,
            mappingVersion: 9,
            metricContextSerial: 42,
            density: 2,
            locale: 'en',
            resourceIdentity: 'stock progress',
          ),
        )
        ..mount(null, null);
      addTearDown(() {
        root.deactivate();
        root.unmount();
      });
      owner.rootNode = root.layoutNode;
      owner.stageRootConstraints(
        const BoxConstraints.tightFor(width: 250, height: 100),
      );
      owner.flushLayout();

      NativeNode indicator() => root
          .materialise(root)
          .nodes
          .values
          .singleWhere(
            (node) =>
                node.viewType == const NativeViewType('NativeLinearProgress'),
          );

      final id = indicator().id;
      expect(indicator().frame, const Rect.fromLTWH(0, 48, 250, 4));
      expect(
        indicator().properties['linearProgressValue'],
        const NativeValue.double(.4),
      );
      root.update(configuration(null));
      owner.flushLayout();
      expect(indicator().id, id);
      expect(indicator().frame, const Rect.fromLTWH(0, 40, 250, 20));
      expect(
        indicator().properties.containsKey('linearProgressValue'),
        isFalse,
      );

      root.update(configuration(1.2));
      owner.flushLayout();
      expect(indicator().id, id);
      expect(indicator().frame.height, 4);
      expect(
        indicator().properties['linearProgressValue'],
        const NativeValue.double(1),
      );
      expect(
        indicator().properties['semanticsLabel'],
        const NativeValue.string('Import progress'),
      );
      expect(indicator().eventTypes, isEmpty);
      expect(measure.requests, [
        const LinearProgressMeasurementRequest(42, 250, false),
        const LinearProgressMeasurementRequest(42, 250, true),
      ]);
    },
  );
}

class _Measurement extends FakeIntrinsicMeasurementService {
  final requests = <LinearProgressMeasurementRequest>[];

  @override
  List<MeasurementResult> measureLinearProgressBatch(
    List<LinearProgressMeasurementRequest> requests,
  ) {
    this.requests.addAll(requests);
    return [
      for (final request in requests)
        MeasurementResult(
          size: Size(request.width, request.indeterminate ? 20 : 4),
        ),
    ];
  }
}
