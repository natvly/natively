import 'dart:typed_data';

import 'package:natively/natively.dart';
import 'package:natively_engine/natively_engine.dart' show NativeDiffer;
import 'package:natively_layout/natively_layout.dart'
    show
        ConfiguredButtonMeasurementContext,
        FakeIntrinsicMeasurementService,
        LayoutOwner,
        MeasurementResult,
        SliderMeasurementRequest;
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart'
    show NativeControlRoot, NativeControlRootElement;
import 'package:test/test.dart';

void main() {
  test(
    'proposes live samples and restores a rejected value at the endpoint',
    () {
      final proposals = <double>[];
      final slider = _Harness(Slider(value: 0.25, onChanged: proposals.add));

      slider.event(0, 0.5);
      slider.event(0, 0.5);
      slider.event(0, 0.75);
      expect(proposals, [0.5, 0.75]);
      expect(slider.writes, isEmpty);

      slider.event(1, 0.75);
      expect(proposals, [0.5, 0.75]);
      expect(slider.writes, [0.25]);
      expect(slider.writes, [
        0.25,
      ], reason: 'an unacknowledged observation survives retry');
    },
  );

  test(
    'cancellation exposes no rollback proposal and reconciles accepted input',
    () {
      final proposals = <double>[];
      final slider = _Harness(Slider(value: 0.25, onChanged: proposals.add));
      slider.event(0, 0.75);
      slider.update(Slider(value: 0.75, onChanged: proposals.add));
      slider.event(1, 0.25);
      expect(proposals, [0.75]);
      expect(slider.writes, [0.75]);

      slider.event(0, 0.5);
      slider.update(Slider(value: 0.125, onChanged: proposals.add));
      slider.event(1, 0.5);
      expect(proposals, [0.75, 0.5]);
      expect(slider.writes, [0.125]);
    },
  );

  test('a direct native adjustment is one proposal with exact endpoints', () {
    final proposals = <double>[];
    final slider = _Harness(
      Slider(
        value: 0,
        min: -double.maxFinite,
        max: double.maxFinite,
        onChanged: proposals.add,
      ),
    );
    expect(
      slider.node.properties['sliderPosition'],
      const NativeValue.double(0.5),
    );
    slider.event(2, 1);
    slider.event(2, 0);
    expect(proposals, [double.maxFinite, -double.maxFinite]);
    expect(slider.writes, [0.5]);

    slider.event(2, 1);
    slider.update(
      Slider(
        value: double.maxFinite,
        min: -double.maxFinite,
        max: double.maxFinite,
        onChanged: proposals.add,
      ),
    );
    expect(slider.writes, isEmpty);
  });

  test(
    'fitting keeps identity, updates the offer, and disables a fixed range',
    () {
      final slider = _Harness(const Slider(value: 0, onChanged: null));
      final original = slider.node;
      expect(original.frame, const Rect.fromLTWH(0, 26, 300, 48));

      slider.update(
        Slider(
          value: 10,
          min: 10,
          max: 10,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          onChanged: (_) => fail('a fixed range is disabled'),
        ),
      );
      slider.event(2, 1);
      expect(slider.node.id, original.id);
      expect(slider.node.properties['enabled'], const NativeValue.bool(false));
      expect(slider.node.frame, const Rect.fromLTWH(10, 26, 280, 48));
      expect(slider.measure.widths, [300, 280]);
    },
  );

  test('validates supporting host and reported position', () {
    expect(
      () => _Harness(const Slider(value: 0, onChanged: null), version: 0),
      throwsUnsupportedError,
    );
    final slider = _Harness(
      Slider(value: 0, onChanged: (_) => fail('invalid event')),
    );
    expect(() => slider.event(3, 0.5), throwsFormatException);
    expect(() => slider.event(0, double.nan), throwsFormatException);
    expect(() => slider.event(2, 1.25), throwsFormatException);
  });
}

class _Measurement extends FakeIntrinsicMeasurementService {
  final widths = <double>[];

  @override
  List<MeasurementResult> measureSliderBatch(
    List<SliderMeasurementRequest> requests,
  ) {
    widths.addAll(requests.map((request) => request.width));
    return [
      for (final request in requests)
        MeasurementResult(size: Size(request.width, 48)),
    ];
  }
}

class _Harness {
  _Harness(Widget child, {this.version = 1}) {
    root = _configuration(child).createElement()
      ..updateMeasurementContext(
        const ConfiguredButtonMeasurementContext(
          platform: 1,
          mappingVersion: 9,
          metricContextSerial: 42,
          density: 2,
          locale: 'en',
          resourceIdentity: 'stock',
        ),
      )
      ..mount(null, null);
    addTearDown(() {
      root.deactivate();
      root.unmount();
    });
    _owner.rootNode = root.layoutNode;
    _owner.stageRootConstraints(
      const BoxConstraints.tightFor(width: 300, height: 100),
    );
    _owner.flushLayout();
    _committed = root.materialise(root);
  }

  final int version;
  final _owner = LayoutOwner();
  final measure = _Measurement();
  late final NativeControlRootElement root;
  late final NativeTreeSnapshot _committed;

  NativeNode get node => root
      .materialise(root)
      .nodes
      .values
      .singleWhere(
        (node) => node.viewType == const NativeViewType('NativeSlider'),
      );

  List<double> get writes {
    final base = root.captureNativeObservations(_committed).snapshot;
    final diff = const NativeDiffer().diff(
      previous: base,
      next: root.materialise(root),
    );
    return [
      for (final mutation in diff.mutations)
        if (mutation case SetPropertyMutation(
          name: 'sliderPosition',
          value: NativeDoubleValue(:final value),
        ))
          value,
    ];
  }

  NativeControlRoot _configuration(Widget child) {
    return NativeControlRoot(
      measurementService: measure,
      sliderVersion: version,

      child: Center(child: child),
    );
  }

  void update(Widget child) {
    root.update(_configuration(child));
    _owner.flushLayout();
  }

  void event(int phase, double position) {
    final bytes = ByteData(5)
      ..setUint8(0, phase)
      ..setFloat32(1, position, Endian.little);
    root.dispatchEvent(
      NativeEventDescriptor(nodeId: node.id, eventType: 'sliderChanged'),
      bytes.buffer.asUint8List(),
    );
  }
}
