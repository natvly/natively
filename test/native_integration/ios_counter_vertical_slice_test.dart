import 'package:natively_engine/natively_engine.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/testing.dart';
import 'package:test/test.dart';

import '../../packages/natively_widgets/test/support/fixed_action_leaf.dart';

void main() {
  test(
    'real Counter produces one local property update and retains controls',
    () {
      final consumer = _RecordingConsumer();
      final engine = NativelyEngine(
        consumer: consumer,
        layoutOwner: LayoutOwner(),
      );
      final root = const NativeControlRoot(child: _Counter()).createElement();
      engine.rootElement = root;
      root.mount(null, null);
      root.layoutNode.attach(engine.layoutOwner!);
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 120)));
      engine.materializer = DelegateNativeTreeMaterializer(
        root.materialise,
        hasPendingNativeChanges: () => root.hasPendingNativeChanges,
        materialiseIncrementalCallback: (_, previous) {
          final snapshot = root.materialiseIncremental(previous);
          return NativeMaterializationResult(
            snapshot: snapshot,
            changeSet: root.changeSet,
            materializedNodeCount: root.materializedNodeCount,
          );
        },
      );
      const event = NativeEventDescriptor(
        nodeId: NativeNodeId(2),
        eventType: 'onPressed',
      );
      engine.registerEventCallback(
        event,
        (payload) => root.dispatchEvent(event, payload),
      );
      final initial = engine.flush();
      final originalTextElement = _findText(root);
      expect(initial.mutations, const [
        CreateNodeMutation(
          id: NativeNodeId(0),
          viewType: NativeViewType('UIView'),
        ),
        CreateNodeMutation(
          id: NativeNodeId(1),
          viewType: NativeViewType('NativeParagraph'),
        ),
        CreateNodeMutation(
          id: NativeNodeId(2),
          viewType: NativeViewType('UIButton'),
        ),
        SetFrameMutation(
          id: NativeNodeId(0),
          frame: Rect.fromLTWH(0, 0, 200, 120),
        ),
        SetFrameMutation(
          id: NativeNodeId(1),
          frame: Rect.fromLTWH(0, 0, 200, 50),
        ),
        SetFrameMutation(
          id: NativeNodeId(2),
          frame: Rect.fromLTWH(0, 70, 200, 50),
        ),
        SetPropertyMutation(
          id: NativeNodeId(1),
          name: 'fontSize',
          value: NativeDoubleValue(14.0),
        ),
        SetPropertyMutation(
          id: NativeNodeId(1),
          name: 'fontStyle',
          value: NativeIntValue(0),
        ),
        SetPropertyMutation(
          id: NativeNodeId(1),
          name: 'fontWeight',
          value: NativeIntValue(400),
        ),
        SetPropertyMutation(
          id: NativeNodeId(1),
          name: 'text',
          value: NativeStringValue('Count: 0'),
        ),
        SetPropertyMutation(
          id: NativeNodeId(1),
          name: 'textDirection',
          value: NativeIntValue(1),
        ),
        SetPropertyMutation(
          id: NativeNodeId(1),
          name: 'textOverflow',
          value: NativeIntValue(0),
        ),
        SetPropertyMutation(
          id: NativeNodeId(1),
          name: 'textSoftWrap',
          value: NativeBoolValue(true),
        ),
        SetPropertyMutation(
          id: NativeNodeId(2),
          name: 'enabled',
          value: NativeBoolValue(true),
        ),
        SetPropertyMutation(
          id: NativeNodeId(2),
          name: 'title',
          value: NativeStringValue('Increment'),
        ),
        RegisterEventMutation(id: NativeNodeId(2), eventType: 'onPressed'),
        InsertChildMutation(
          parentId: NativeNodeId(0),
          childId: NativeNodeId(1),
          index: 0,
        ),
        InsertChildMutation(
          parentId: NativeNodeId(0),
          childId: NativeNodeId(2),
          index: 1,
        ),
      ]);
      final before = engine.committedSnapshot;
      expect(before.nodeCount, 3);
      expect(before[const NativeNodeId(0)]!.viewType.value, 'UIView');
      expect(before[const NativeNodeId(1)]!.viewType.value, 'NativeParagraph');
      expect(before[const NativeNodeId(2)]!.viewType.value, 'UIButton');
      expect(before[const NativeNodeId(1)]!.properties, {
        'text': const NativeStringValue('Count: 0'),
        'fontSize': const NativeDoubleValue(14.0),
        'fontStyle': const NativeIntValue(0),
        'fontWeight': const NativeIntValue(400),
        'textDirection': const NativeIntValue(1),
        'textOverflow': const NativeIntValue(0),
        'textSoftWrap': const NativeBoolValue(true),
      });
      expect(before[const NativeNodeId(2)]!.properties, {
        'enabled': const NativeBoolValue(true),
        'title': const NativeStringValue('Increment'),
      });
      expect(before[const NativeNodeId(2)]!.eventTypes, {'onPressed'});
      expect(
        before[const NativeNodeId(1)]!.frame,
        const Rect.fromLTWH(0, 0, 200, 50),
      );
      expect(
        before[const NativeNodeId(2)]!.frame,
        const Rect.fromLTWH(0, 70, 200, 50),
      );
      engine.dispatchEvent(event);
      expect(
        consumer.batches.length,
        1,
        reason: 'event must not commit reentrantly',
      );
      final metrics = EngineMetrics();
      final update = engine.flush(metrics: metrics);
      expect(identical(originalTextElement, _findText(root)), isTrue);
      expect(update.mutations, [
        const SetPropertyMutation(
          id: NativeNodeId(1),
          name: 'text',
          value: NativeStringValue('Count: 1'),
        ),
      ]);
      expect(
        root.changeSet,
        NativeChangeSet(propertyChangedNodeIds: {const NativeNodeId(1)}),
      );
      expect(metrics.nativeNodesMaterialised, 1);
      expect(engine.committedSnapshot.nodes.keys, before.nodes.keys);
      expect(
        identical(
          before[const NativeNodeId(2)],
          engine.committedSnapshot[const NativeNodeId(2)],
        ),
        isTrue,
      );
      expect(
        const NativeDiffer()
            .diff(previous: before, next: root.materialise(root))
            .mutations,
        update.mutations,
      );
      expect(engine.flush().isEmpty, isTrue);
      print('Initial Counter batch: ${initial.mutations}');
      print('Post-event Counter batch: ${update.mutations}');
    },
  );
}

class _RecordingConsumer implements MutationConsumer {
  final List<MutationBatch> batches = [];
  @override
  void consume(MutationBatch batch) {
    batches.add(batch);
  }
}

Element _findText(Element root) {
  Element? result;
  void visit(Element element) {
    if (element.widget is Text) result = element;
    element.visitChildren(visit);
  }

  visit(root);
  return result!;
}

class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int count = 0;

  @override
  Widget build(BuildContext context) => Phase4VerticalFixture(
    first: Text('Count: $count'),
    second: FixedActionLeaf(
      label: 'Increment',
      onPressed: () {
        setState(() {
          count++;
        });
      },
    ),
  );
}
