import 'dart:typed_data';

import 'package:natively/natively.dart';
import 'package:natively_engine/natively_engine.dart' show NativeDiffer;
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart'
    show NativeControlRoot, NativeControlRootElement;
// ignore: implementation_imports
import 'package:natively_widgets/src/switch.dart';
import 'package:test/test.dart';

const _metricContext = ConfiguredButtonMeasurementContext(
  platform: 1,
  mappingVersion: 9,
  metricContextSerial: 42,
  density: 3,
  locale: 'en',
  resourceIdentity: 'UIKit switch fixture',
);

void main() {
  test('rejection without a rebuild restores the configured value', () {
    final proposed = <bool>[];
    final harness = _Harness(Switch(value: false, onChanged: proposed.add));

    for (var i = 0; i < 2; i++) {
      harness.change(true);
      final observation = harness.root.captureNativeObservations(
        harness.committed,
      );
      final correction = harness.materialise();

      expect(_checked(observation.snapshot, harness.id), true);
      expect(_checked(correction, harness.id), false);
      expect(harness.checkedWrites(observation.snapshot, correction), [false]);

      // The failed attempt does not acknowledge the native observation.
      final retry = harness.root.captureNativeObservations(harness.committed);
      expect(_checked(retry.snapshot, harness.id), true);
      retry.acknowledge();
      harness.committed = correction;
    }
    expect(proposed, [true, true]);
  });

  test('acceptance writes no echo and uses the latest callback', () {
    final proposed = <bool>[];
    final harness = _Harness(
      Switch(value: false, onChanged: (_) => fail('old callback')),
    );

    harness.update(Switch(value: false, onChanged: proposed.add));
    harness.change(true);
    harness.update(Switch(value: true, onChanged: proposed.add));
    final observation = harness.root.captureNativeObservations(
      harness.committed,
    );
    expect(
      harness.checkedWrites(observation.snapshot, harness.materialise()),
      <bool>[],
    );
    expect(proposed, [true]);
    observation.acknowledge();
    harness.committed = harness.materialise();

    harness.update(Switch(value: false, onChanged: proposed.add));
    expect(harness.checkedWrites(harness.committed, harness.materialise()), [
      false,
    ]);
    expect(proposed, [true]);

    harness.update(const Switch(value: false, onChanged: null));
    harness.change(true);
    expect(proposed, [true]);
    expect(
      _switchNode(harness.materialise()).properties['enabled'],
      const NativeValue.bool(false),
    );
  });

  test('padding and checked changes retain identity and measured bounds', () {
    final harness = _Harness(
      const Switch(value: false, onChanged: null, semanticsLabel: 'Alerts'),
    );
    final original = _switchNode(harness.committed);
    expect(original.frame, const Rect.fromLTWH(118.5, 36, 63, 28));
    expect(harness.measure.serials, [42]);

    harness.update(
      const Switch(
        value: true,
        onChanged: null,
        padding: EdgeInsets.only(left: 8),
      ),
    );

    final retained = _switchNode(harness.materialise());
    expect(retained.id, original.id);
    expect(retained.frame, const Rect.fromLTWH(122.5, 36, 63, 28));
    expect(retained.properties.containsKey('semanticsLabel'), isFalse);
  });

  test(
    'a terminal value already requested during tracking is not proposed',
    () {
      final proposed = <bool>[];
      final harness = _Harness(Switch(value: true, onChanged: proposed.add));

      harness.update(Switch(value: false, onChanged: proposed.add));
      harness.change(false);
      expect(proposed, isEmpty);
      final observed = harness.root.captureNativeObservations(
        harness.committed,
      );
      expect(
        harness.checkedWrites(observed.snapshot, harness.materialise()),
        isEmpty,
      );
    },
  );

  test('a restrictive layout reports the stock fitting limitation', () {
    expect(
      () => _Harness(
        const SizedBox(
          width: 30,
          height: 20,

          child: Switch(value: false, onChanged: null),
        ),
      ),
      throwsStateError,
    );
  });

  test('rejects missing or unknown host before measuring', () {
    for (final version in [0, 2]) {
      final measure = _SwitchMeasurement();
      expect(
        () => _Harness(
          const Switch(value: false, onChanged: null),
          version: version,
          measure: measure,
        ),
        throwsUnsupportedError,
      );
      expect(measure.serials, isEmpty);
    }
  });

  test(
    'malformed reports and removed native lifetimes cannot trigger callbacks',
    () {
      final proposed = <bool>[];
      final harness = _Harness(Switch(value: false, onChanged: proposed.add));
      expect(() => harness.deliver([2]), throwsFormatException);
      expect(() => harness.deliver([0, 0]), throwsFormatException);

      harness.update(const SizedBox.shrink());
      harness.change(true);
      expect(proposed, isEmpty);
    },
  );
}

NativeNode _switchNode(NativeTreeSnapshot snapshot) =>
    snapshot.nodes.values.singleWhere(
      (node) => node.viewType == const NativeViewType('NativeSwitch'),
    );

bool _checked(NativeTreeSnapshot snapshot, NativeNodeId id) =>
    (snapshot[id]!.properties['checked'] as NativeBoolValue).value;

class _SwitchMeasurement extends FakeIntrinsicMeasurementService {
  final serials = <int>[];

  @override
  List<MeasurementResult> measureSwitchBatch(
    List<SwitchMeasurementRequest> requests,
  ) {
    serials.addAll(requests.map((r) => r.serial));
    return [
      for (final _ in requests) const MeasurementResult(size: Size(63, 28)),
    ];
  }
}

class _Harness {
  _Harness(Widget child, {this.version = 1, _SwitchMeasurement? measure})
    : measure = measure ?? _SwitchMeasurement() {
    root = _root(child).createElement();
    root.updateMeasurementContext(_metricContext);
    root.mount(null, null);
    addTearDown(() {
      root.deactivate();
      root.unmount();
    });
    owner.rootNode = root.layoutNode;
    owner.stageRootConstraints(
      const BoxConstraints.tightFor(width: 300, height: 100),
    );
    owner.flushLayout();
    committed = materialise();
    id = _switchNode(committed).id;
  }

  final int version;
  final _SwitchMeasurement measure;
  final owner = LayoutOwner();
  late final NativeControlRootElement root;
  late final NativeNodeId id;
  late NativeTreeSnapshot committed;

  NativeControlRoot _root(Widget child) {
    return NativeControlRoot(
      measurementService: measure,
      switchVersion: version,

      child: Center(child: child),
    );
  }

  void update(Widget child) {
    root.update(_root(child));
    owner.flushLayout();
  }

  NativeTreeSnapshot materialise() => root.materialise(root);

  void change(bool value) => deliver([value ? 1 : 0]);

  void deliver(List<int> bytes) {
    root.dispatchEvent(
      NativeEventDescriptor(nodeId: id, eventType: 'switchChanged'),
      Uint8List.fromList(bytes),
    );
  }

  List<bool> checkedWrites(NativeTreeSnapshot base, NativeTreeSnapshot next) =>
      [
        for (final change
            in const NativeDiffer().diff(previous: base, next: next).mutations)
          if (change case SetPropertyMutation(
            :final id,
            name: 'checked',
            value: NativeBoolValue(:final value),
          ) when id == this.id)
            value,
      ];
}
