import 'package:natively_engine/natively_engine.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

void main() {
  test('glass adds native composition without changing child geometry', () {
    var activations = 0;
    final child = _Pair(() => activations++);
    final fixture = _Fixture(child);

    final group = fixture.nodeOfType('GlassGroup');
    final surfaces = fixture.nodesOfType('GlassContainer').toList();
    final buttons = fixture.nodesOfType('UIButton').toList();
    expect(group.properties, isEmpty);
    expect(group.eventTypes, isEmpty);
    expect(group.frame.size, const Size(160, 46));
    expect(group.children, surfaces.map((view) => view.id));
    expect(surfaces.map((view) => view.frame.left), [0, 92]);
    expect(surfaces.map((view) => view.frame.size), const [
      Size(68, 46),
      Size(68, 46),
    ]);
    expect(
      surfaces.map((view) => view.children.single),
      buttons.map((b) => b.id),
    );
    expect(buttons.map((view) => view.frame.size), const [
      Size(68, 46),
      Size(68, 46),
    ]);

    fixture.root.dispatchEvent(
      NativeEventDescriptor(nodeId: buttons.first.id, eventType: 'onPressed'),
    );
    expect(activations, 1);
  });

  test('spacing changes and clears without replacing child nodes', () {
    final child = _Pair(() {});
    final fixture = _Fixture(child);
    final group = fixture.nodeOfType('GlassGroup');
    final baseline = fixture.snapshot;

    for (final spacing in [44.0, 0.0, null]) {
      fixture.update(child, spacing);
      final updated = fixture.nodeOfType('GlassGroup');
      expect(updated.id, group.id);
      expect(updated.frame, group.frame);
      expect(updated.children, group.children);
      expect(fixture.snapshot.nodes.keys, baseline.nodes.keys);
      expect(
        updated.properties['glassSpacing'],
        spacing == null ? null : NativeDoubleValue(spacing),
      );
      for (final node in baseline.nodes.values.where(
        (node) => node.id != group.id,
      )) {
        expect(fixture.snapshot[node.id], node);
      }
    }
  });

  for (final (platform, os, version) in [
    (2, 37, 1),
    (1, 18, 1),
    (1, 27, 0),
    (1, 27, 2),
  ]) {
    test('ordinary fallback for host $platform/$os/$version', () {
      var activations = 0;
      final fixture = _Fixture(
        _Pair(() => activations++),
        platform: platform,
        os: os,
        version: version,
        spacing: 52,
      );
      expect(fixture.nodesOfType('GlassGroup'), isEmpty);
      expect(fixture.nodesOfType('GlassContainer'), isEmpty);
      final buttons = fixture.nodesOfType('UIButton').toList();
      expect(buttons.map((view) => view.frame.left), [0, 92]);
      expect(buttons.map((view) => view.frame.size), const [
        Size(68, 46),
        Size(68, 46),
      ]);
      fixture.root.dispatchEvent(
        NativeEventDescriptor(nodeId: buttons.first.id, eventType: 'onPressed'),
      );
      expect(activations, 1);
    });
  }

  test('invalid spacing is rejected even on a fallback host', () {
    for (final value in [-1.0, double.nan, double.infinity]) {
      expect(
        () => _Fixture(_Pair(() {}), platform: 2, spacing: value),
        throwsArgumentError,
      );
    }
  });
}

class _Pair extends StatelessWidget {
  const _Pair(this.onPressed);

  final void Function() onPressed;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      textDirection: TextDirection.ltr,

      children: [
        GlassContainer(
          child: SizedBox(
            width: 68,
            height: 46,

            child: Button(label: 'First', onPressed: onPressed),
          ),
        ),

        const SizedBox(width: 24),

        GlassContainer(
          child: SizedBox(
            width: 68,
            height: 46,

            child: Button(label: 'Second', onPressed: onPressed),
          ),
        ),
      ],
    );
  }
}

class _Fixture {
  _Fixture(
    Widget child, {
    int platform = 1,
    int os = 27,
    int version = 1,
    double? spacing,
  }) {
    engine = NativelyEngine(layoutOwner: owner, consumer: _Consumer())
      ..materializer = DelegateNativeTreeMaterializer(
        (element) => root.materialise(element),
      );
    root =
        NativeControlRoot(
            child: GlassGroup(spacing: spacing, child: child),
          ).createElement()
          ..assignScheduler(engine.dirtyQueue)
          ..updateMeasurementContext(
            ConfiguredButtonMeasurementContext(
              platform: platform,
              mappingVersion: 1,
              metricContextSerial: 1,
              density: 2,
              locale: 'en',
              resourceIdentity: 'glass',
              iosGlassVersion: version,
              osMajorVersion: os,
              osMinorVersion: 0,
              osPatchVersion: 0,
            ),
          )
          ..mount(null, null);
    engine.rootElement = root;
    owner.rootNode = root.layoutNode;
    owner.stageRootConstraints(
      const BoxConstraints(maxWidth: 240, maxHeight: 120),
    );
    engine.flush();
  }

  final owner = LayoutOwner();
  late final NativelyEngine engine;
  late final NativeControlRootElement root;

  NativeTreeSnapshot get snapshot => engine.committedSnapshot;

  void update(Widget child, double? spacing) {
    root.update(
      NativeControlRoot(
        child: GlassGroup(spacing: spacing, child: child),
      ),
    );
    engine.flush();
  }

  NativeNode nodeOfType(String type) => nodesOfType(type).single;

  Iterable<NativeNode> nodesOfType(String type) =>
      snapshot.nodes.values.where((node) => node.viewType.value == type);
}

class _Consumer implements MutationConsumer {
  @override
  void consume(MutationBatch batch) {}
}
