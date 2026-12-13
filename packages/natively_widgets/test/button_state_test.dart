import 'package:natively_engine/natively_engine.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/src/navigation/activity.dart';
import 'package:test/test.dart';

import 'support/fixed_action_leaf.dart';

class _RetainedButton extends StatefulWidget {
  const _RetainedButton({
    super.key,
    required this.label,
    required this.callback,
  });

  final String label;
  final void Function()? callback;

  @override
  State<_RetainedButton> createState() => _RetainedButtonState();
}

class _RetainedButtonState extends State<_RetainedButton> {
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 56,
    child: FixedActionLeaf(
      key: const ValueKey('button'),
      label: widget.label,
      onPressed: widget.callback,
    ),
  );
}

class _Transport implements MutationConsumer {
  final List<MutationBatch> batches = [];

  @override
  void consume(MutationBatch batch) => batches.add(batch);
}

class _ButtonUpdateDemo extends StatefulWidget {
  const _ButtonUpdateDemo();

  @override
  State<_ButtonUpdateDemo> createState() => _ButtonUpdateDemoState();
}

class _ButtonUpdateDemoState extends State<_ButtonUpdateDemo> {
  String label = 'Save';
  int siblingRevision = 0;
  int oldCalls = 0;
  int currentCalls = 0;
  bool enabled = true;
  bool currentCallback = false;

  void update(void Function() change) => setState(change);

  void _oldPressed() => oldCalls++;

  void _currentPressed() => currentCalls++;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(
        height: 56,
        child: FixedActionLeaf(
          key: const ValueKey('retained-button'),
          label: label,
          onPressed: enabled
              ? (currentCallback ? _currentPressed : _oldPressed)
              : null,
        ),
      ),
      SizedBox(
        height: 56,
        child: FixedActionLeaf(
          key: const ValueKey('sibling'),
          label: 'Sibling: $siblingRevision',
          onPressed: null,
        ),
      ),
    ],
  );
}

void main() {
  test(
    'setState label toggles and sibling rebuilds retain FixedActionLeaf identity',
    () {
      final owner = LayoutOwner();
      final transport = _Transport();
      final engine = NativelyEngine(layoutOwner: owner, consumer: transport);
      final root =
          const NativeControlRoot(child: _ButtonUpdateDemo()).createElement()
            ..assignScheduler(engine.dirtyQueue)
            ..mount(null, null);
      engine.rootElement = root;
      engine.materializer = DelegateNativeTreeMaterializer(root.materialise);
      owner.rootNode = root.layoutNode;
      owner.stageRootConstraints(BoxConstraints.tight(const Size(240, 112)));
      addTearDown(() {
        owner.rootNode = null;
        root.deactivate();
        root.unmount();
      });
      engine.flush();

      final elements = <Element>[];
      void visit(Element element) {
        elements.add(element);
        element.visitChildren(visit);
      }

      visit(root);
      final stateElement = elements.whereType<StatefulElement>().single;
      final state = stateElement.state as _ButtonUpdateDemoState;
      final target =
          elements.singleWhere(
                (element) =>
                    element.widget.key == const ValueKey('retained-button'),
              )
              as NativeControlElement;
      final id = target.nativeId;
      final originalIds = engine.committedSnapshot.nodes.keys.toSet();
      final originalFrame = engine.committedSnapshot[id]!.frame;

      MutationBatch update(void Function() change) {
        state.update(change);
        final batch = engine.flush();
        final next = engine.committedSnapshot;
        expect(next.nodes.keys.toSet(), originalIds);
        expect(target.nativeId, id);
        expect(target.mounted, isTrue);
        expect(stateElement.state, same(state));
        expect(next[id]!.frame, originalFrame);
        expect(batch.mutations.whereType<CreateNodeMutation>(), isEmpty);
        expect(batch.mutations.whereType<DeleteNodeMutation>(), isEmpty);
        return batch;
      }

      for (var iteration = 0; iteration < 8; iteration++) {
        final label = iteration.isEven ? 'Saved' : 'Save';
        update(() {
          state.label = label;
          state.siblingRevision++;
        });
        expect(
          engine.committedSnapshot[id]!.properties['title'],
          NativeStringValue(label),
        );
      }
      expect(update(() {}).isEmpty, isTrue);
      expect(update(() => state.currentCallback = true).isEmpty, isTrue);
      void press() => root.dispatchEvent(
        NativeEventDescriptor(nodeId: id, eventType: 'onPressed'),
      );
      press();
      expect(state.currentCalls, 1);
      expect(state.oldCalls, 0);
      update(() => state.enabled = false);
      press();
      expect(state.currentCalls, 1);
      update(() => state.enabled = true);
      press();
      expect(state.currentCalls, 2);
      expect(state.oldCalls, 0);
    },
  );

  test(
    'enabled transitions retain identity and use one canonical property/event commit',
    () {
      var oldCalls = 0;
      var latestCalls = 0;
      final owner = LayoutOwner();
      final transport = _Transport();
      final engine = NativelyEngine(layoutOwner: owner, consumer: transport);
      final root =
          NativeControlRoot(
              child: NavigationActivity(
                active: true,
                child: _RetainedButton(
                  key: const ValueKey('state'),
                  label: 'Save',
                  callback: () => oldCalls++,
                ),
              ),
            ).createElement()
            ..assignScheduler(engine.dirtyQueue)
            ..mount(null, null);
      engine.rootElement = root;
      engine.materializer = DelegateNativeTreeMaterializer(
        root.materialise,
        materialiseIncrementalCallback: (_, previous) {
          final snapshot = root.materialiseIncremental(previous);
          return NativeMaterializationResult(
            snapshot: snapshot,
            changeSet: root.changeSet,
          );
        },
      );
      owner.rootNode = root.layoutNode;
      owner.stageRootConstraints(BoxConstraints.tight(const Size(240, 56)));
      addTearDown(() {
        owner.rootNode = null;
        root.deactivate();
        root.unmount();
      });
      engine.flush();

      final elements = <Element>[];
      void visit(Element element) {
        elements.add(element);
        element.visitChildren(visit);
      }

      visit(root);
      final state = elements.whereType<StatefulElement>().single.state;
      final buttonElement = elements.singleWhere(
        (element) => element.widget is FixedActionLeaf,
      );
      final id = engine.committedSnapshot.nodes.values
          .singleWhere((node) => node.viewType.value == 'UIButton')
          .id;
      final frame = engine.committedSnapshot[id]!.frame;
      void press() => root.dispatchEvent(
        NativeEventDescriptor(nodeId: id, eventType: 'onPressed'),
      );
      MutationBatch update(
        String label,
        void Function()? callback, {
        bool active = true,
      }) {
        final previous = engine.committedSnapshot;
        final count = transport.batches.length;
        root.update(
          NativeControlRoot(
            child: NavigationActivity(
              active: active,
              child: _RetainedButton(
                key: const ValueKey('state'),
                label: label,
                callback: callback,
              ),
            ),
          ),
        );
        final batch = engine.flush();
        final next = engine.committedSnapshot;
        expect(
          batch.mutations,
          const NativeDiffer().diff(previous: previous, next: next).mutations,
        );
        expect(transport.batches.length, count + (batch.isEmpty ? 0 : 1));
        expect(batch.mutations.whereType<CreateNodeMutation>(), isEmpty);
        expect(batch.mutations.whereType<DeleteNodeMutation>(), isEmpty);
        expect(next[id]!.frame, frame);
        return batch;
      }

      expect(
        engine.committedSnapshot[id]!.properties['enabled'],
        const NativeBoolValue(true),
      );
      press();
      expect(oldCalls, 1);
      final disabled = update('Save', null);
      expect(
        disabled.mutations.whereType<UnregisterEventMutation>(),
        hasLength(1),
      );
      expect(engine.committedSnapshot[id]!.eventTypes, isEmpty);
      expect(
        engine.committedSnapshot[id]!.properties['enabled'],
        const NativeBoolValue(false),
      );
      press();
      expect(oldCalls, 1);

      final enabled = update('Save', () => latestCalls++);
      expect(
        enabled.mutations.whereType<RegisterEventMutation>(),
        hasLength(1),
      );
      press();
      expect(latestCalls, 1);
      expect(oldCalls, 1);
      final label = update('Saved', () => latestCalls++);
      expect(
        label.mutations.whereType<SetPropertyMutation>().map(
          (mutation) => mutation.name,
        ),
        ['title'],
      );
      expect(update('Saved', () => latestCalls += 10).isEmpty, isTrue);
      press();
      expect(latestCalls, 11);
      update('Saved', () => latestCalls++, active: false);
      press();
      expect(latestCalls, 11);
      expect(buttonElement.mounted, isTrue);
      final afterElements = <Element>[];
      void afterVisit(Element element) {
        afterElements.add(element);
        element.visitChildren(afterVisit);
      }

      afterVisit(root);
      expect(
        afterElements.whereType<StatefulElement>().single.state,
        same(state),
      );
      expect(
        afterElements.singleWhere(
          (element) => element.widget is FixedActionLeaf,
        ),
        same(buttonElement),
      );
    },
  );

  test('FixedActionLeaf still requires finite tight constraints', () {
    for (final constraints in [
      const BoxConstraints(),
      const BoxConstraints(maxWidth: 240, maxHeight: 56),
    ]) {
      final root = const NativeControlRoot(
        child: FixedActionLeaf(label: 'Save', onPressed: null),
      ).createElement()..mount(null, null);
      addTearDown(() {
        root.deactivate();
        root.unmount();
      });
      expect(() => root.layoutNode.layout(constraints), throwsStateError);
    }
  });
}
