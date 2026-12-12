import 'dart:convert';
import 'dart:typed_data';

import 'package:natively/natively.dart';
import 'package:natively_engine/natively_engine.dart' show NativeDiffer;
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart'
    show NativeControlRoot, NativeControlRootElement;
import 'package:test/test.dart';

const _daily = ButtonSegment(value: 'daily', label: Text('Daily'));
const _weekly = ButtonSegment(value: 'weekly', label: Text('Weekly'));
const _monthly = ButtonSegment(
  value: 'monthly',
  label: Text('Monthly'),
  enabled: false,
);

void main() {
  test(
    'rejection reconciles without rebuilding and acceptance needs no echo',
    () {
      final proposals = <Set<String>>[];
      final harness = _Harness(
        SegmentedButton(
          segments: const [_daily, _weekly, _monthly],
          selected: const {'daily'},
          onSelectionChanged: proposals.add,
        ),
      );

      harness.activate(1);
      expect(proposals, isEmpty);
      for (var attempt = 0; attempt < 2; attempt++) {
        harness.activate(2);
        expect(harness.compensatingSelections(), [1]);
        harness.commit();
      }

      harness.activate(2);
      harness.update(
        SegmentedButton(
          segments: const [_daily, _weekly, _monthly],
          selected: const {'weekly'},
          onSelectionChanged: proposals.add,
        ),
      );
      expect(harness.compensatingSelections(), isEmpty);
      expect(proposals, [
        {'weekly'},
        {'weekly'},
        {'weekly'},
      ]);
    },
  );

  test(
    'retained reorder keeps tokens, and removed tokens never select new rows',
    () {
      final proposals = <Set<String>>[];
      final harness = _Harness(
        SegmentedButton(
          segments: const [_daily, _weekly, _monthly],
          selected: const {'daily'},
          onSelectionChanged: proposals.add,
        ),
      );
      final original = harness.native;
      expect(original.frame, const Rect.fromLTWH(52, 34, 196, 32));
      expect(
        harness.measure.requests.single.titles,
        '["Daily","Weekly","Monthly"]',
      );

      harness.update(
        SegmentedButton(
          segments: const [_monthly, _weekly, _daily],
          selected: const {'daily'},
          onSelectionChanged: proposals.add,
        ),
      );
      expect(harness.native.id, original.id);
      expect(harness.tokens, [3, 2, 1]);
      harness.activate(3);
      harness.activate(2);
      expect(proposals, [
        {'weekly'},
      ]);

      harness.update(
        SegmentedButton(
          segments: const [_monthly, _daily],
          selected: const {'daily'},
          onSelectionChanged: proposals.add,
        ),
      );
      harness.update(
        SegmentedButton(
          segments: const [_daily, _weekly, _monthly],
          selected: const {'daily'},
          onSelectionChanged: proposals.add,
        ),
      );
      expect(harness.tokens, [1, 4, 3]);
      harness.activate(2);
      expect(proposals, hasLength(1));
      harness.activate(4);
      expect(proposals, [
        {'weekly'},
        {'weekly'},
      ]);
      expect(() => harness.activate(0), throwsFormatException);

      harness.update(
        const SegmentedButton(
          segments: [_monthly, _daily],
          selected: {'monthly'},
        ),
      );
      harness.activate(1);
      expect(proposals, hasLength(2));
      expect(
        harness.native.properties['enabled'],
        const NativeValue.bool(false),
      );
      expect(
        harness.native.properties['segmentSelection'],
        const NativeValue.int(3),
      );
    },
  );

  test(
    'reports unsupported labels, invalid selection, and undersized constraints',
    () {
      for (final label in [
        null,
        const SizedBox(),
        const Text(''),
        const Text('A\nB'),
        const Text('A', style: TextStyle(fontSize: 18)),
      ]) {
        expect(
          () => _Harness(
            SegmentedButton(
              segments: [ButtonSegment(value: 1, label: label)],
              selected: const {1},
            ),
          ),
          throwsUnsupportedError,
        );
      }
      for (final selection in [
        <String>{},
        {'daily', 'weekly'},
        {'unknown'},
      ]) {
        expect(
          () => _Harness(
            SegmentedButton(
              segments: const [_daily, _weekly],
              selected: selection,
            ),
          ),
          throwsArgumentError,
        );
      }
      expect(
        () => _Harness(
          const SegmentedButton(
            segments: [_daily, _daily],
            selected: {'daily'},
          ),
        ),
        throwsArgumentError,
      );
      expect(
        () => _Harness(
          const SegmentedButton(segments: [_daily], selected: {'daily'}),
          version: 0,
        ),
        throwsUnsupportedError,
      );
      expect(
        () => _Harness(
          const SizedBox(
            width: 100,

            child: SegmentedButton(
              segments: [_daily, _weekly],
              selected: {'daily'},
            ),
          ),
        ),
        throwsStateError,
      );
    },
  );
}

class _Measurement extends FakeIntrinsicMeasurementService {
  final requests = <SegmentedButtonMeasurementRequest>[];

  @override
  List<MeasurementResult> measureSegmentedButtonBatch(
    List<SegmentedButtonMeasurementRequest> requests,
  ) {
    this.requests.addAll(requests);
    return [
      for (final _ in requests) const MeasurementResult(size: Size(196, 32)),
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
          resourceIdentity: 'segmented fixture',
        ),
      )
      ..mount(null, null);
    addTearDown(() {
      root.deactivate();
      root.unmount();
    });
    owner.rootNode = root.layoutNode;
    owner.stageRootConstraints(
      const BoxConstraints.tightFor(width: 300, height: 100),
    );
    owner.flushLayout();
    committed = snapshot;
  }

  final int version;
  final measure = _Measurement();
  final owner = LayoutOwner();
  late final NativeControlRootElement root;
  late NativeTreeSnapshot committed;

  NativeTreeSnapshot get snapshot => root.materialise(root);

  NativeNode get native => snapshot.nodes.values.singleWhere(
    (node) => node.viewType == const NativeViewType('NativeSegmentedButton'),
  );

  List<int> get tokens {
    final descriptor =
        (native.properties['segmentDescriptor']! as NativeStringValue).value;
    final rows = (jsonDecode(descriptor) as List<Object?>)[1] as List<Object?>;
    return [for (final row in rows) (row as List<Object?>).first! as int];
  }

  NativeControlRoot _configuration(Widget child) {
    return NativeControlRoot(
      measurementService: measure,
      segmentedButtonVersion: version,

      child: Center(child: child),
    );
  }

  void update(Widget child) {
    root.update(_configuration(child));
    owner.flushLayout();
  }

  void activate(int token) {
    final data = ByteData(4)..setUint32(0, token, Endian.little);
    root.dispatchEvent(
      NativeEventDescriptor(nodeId: native.id, eventType: 'segmentChanged'),
      data.buffer.asUint8List(),
    );
  }

  List<int> compensatingSelections() {
    final observation = root.captureNativeObservations(committed);
    return [
      for (final mutation
          in const NativeDiffer()
              .diff(previous: observation.snapshot, next: snapshot)
              .mutations)
        if (mutation case SetPropertyMutation(
          name: 'segmentSelection',
          value: NativeIntValue(:final value),
        ))
          value,
    ];
  }

  void commit() {
    root.captureNativeObservations(committed).acknowledge();
    committed = snapshot;
  }
}
