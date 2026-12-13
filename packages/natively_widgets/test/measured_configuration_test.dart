import 'package:natively_engine/natively_engine.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

import 'support/fixed_action_leaf.dart';

// Internal architecture gate, before Scaffold public parameter admission.
// The fixture uses the approved layout/Element adapters, not a second owner.
class _Measured extends MultiChildLayoutWidget {
  const _Measured({
    required this.top,
    required this.body,
    this.afterConfigure,
    this.overlap = true,
    this.nativeBars = false,
  });

  final double top;
  final Widget body;
  final bool overlap;
  final bool nativeBars;
  final void Function(Element)? afterConfigure;

  @override
  MultiChildLayoutElement createElement() => _MeasuredElement(this);

  @override
  LayoutNode createLayoutNode() =>
      throw StateError('Element installs callback');

  @override
  void updateLayoutNode(BuildContext context, LayoutNode layoutNode) {
    layoutNode.markNeedsLayout();
  }
}

class _MeasuredElement extends MultiChildLayoutElement {
  _MeasuredElement(_Measured super.widget);

  @override
  List<Widget> get childConfigurations {
    final configuration = widget as _Measured;
    return [
      _Boundary(body: configuration.body),
      SizedBox(
        height: configuration.top,
        child: configuration.nativeBars
            ? const DecoratedBox(decoration: BoxDecoration())
            : null,
      ),
      SizedBox(
        height: 48,
        child: configuration.nativeBars
            ? const DecoratedBox(decoration: BoxDecoration())
            : null,
      ),
    ];
  }

  @override
  MultiChildLayoutNode createLayoutNode() =>
      MultiChildLayoutNode.measuredSlots(configureBody: _configure);

  (bool, double) _configure(
    double top,
    double bottom,
    double height,
    double obstruction,
    double contentBottom,
  ) {
    final boundary = children.first as _BoundaryElement;
    scheduler!.runLayoutConfiguration(boundary, () {
      boundary.configure(top);
      (widget as _Measured).afterConfigure?.call(boundary);
    });
    return ((widget as _Measured).overlap, 0);
  }
}

class _Boundary extends MultiChildLayoutWidget {
  const _Boundary({required this.body});

  final Widget body;

  @override
  MultiChildLayoutElement createElement() => _BoundaryElement(this);

  @override
  LayoutNode createLayoutNode() => StackLayoutNode(fit: StackFit.expand);

  @override
  void updateLayoutNode(BuildContext context, LayoutNode layoutNode) {}
}

class _BoundaryElement extends MultiChildLayoutElement {
  _BoundaryElement(_Boundary super.widget);

  double? _top;
  Widget? _configuration;

  @override
  List<Widget> get childConfigurations => [
    _configuration ?? const SizedBox.shrink(),
  ];

  void configure(double top) {
    final body = (widget as _Boundary).body;
    if (_top != top ||
        _configuration is! MediaQuery ||
        !identical((_configuration as MediaQuery).child, body)) {
      _configuration = MediaQuery(
        data: MediaQueryData(
          size: const Size(400, 800),
          padding: EdgeInsets.only(top: top),
        ),
        child: body,
      );
      configureChild(0, _configuration!);
      _top = top;
    }
  }
}

class _Retained extends StatelessWidget {
  const _Retained({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

class _Consumer extends StatefulWidget {
  const _Consumer(this.aspect, this.log, {this.onDependency, this.onBuild});

  final String aspect;
  final Map<String, List<Object>> log;
  final void Function()? onDependency;
  final void Function()? onBuild;

  @override
  State<_Consumer> createState() => _ConsumerState();
}

class _ConsumerState extends State<_Consumer> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    widget.onDependency?.call();
  }

  @override
  Widget build(BuildContext context) {
    final Object value = switch (widget.aspect) {
      'padding' => MediaQuery.paddingOf(context).top,
      'size' => MediaQuery.sizeOf(context),
      'dpr' => MediaQuery.devicePixelRatioOf(context),
      'appearance' => MediaQuery.platformBrightnessOf(context),
      _ => MediaQuery.of(context).padding.top,
    };
    widget.log.putIfAbsent(widget.aspect, () => []).add(value);
    widget.onBuild?.call();
    return SizedBox(
      width: 400,
      height: 40,
      child: FixedActionLeaf(label: widget.aspect, onPressed: _noop),
    );
  }
}

void _noop() {}

class _FailureBox extends SingleChildLayoutWidget {
  const _FailureBox(this.node)
    : super(child: const DecoratedBox(decoration: BoxDecoration()));

  final _FailureNode node;

  @override
  LayoutNode createLayoutNode() => node;

  @override
  void updateLayoutNode(BuildContext context, LayoutNode layoutNode) {}
}

class _FailureNode extends SingleChildLayoutNode {
  bool fail = false;
  int layouts = 0;

  @override
  void performLayout() {
    layouts++;
    if (fail) throw StateError('clean leaf changed constraints');
    child!.layout(constraints!, parentUsesSize: true);
    size = child!.size;
  }
}

class _Transport implements MutationConsumer {
  final List<MutationBatch> batches = [];

  @override
  void consume(MutationBatch batch) => batches.add(batch);
}

class _Harness {
  _Harness(Widget configuration) {
    engine = NativelyEngine(layoutOwner: owner, consumer: transport);
    root = NativeControlRoot(child: configuration).createElement()
      ..assignScheduler(engine.dirtyQueue)
      ..mount(null, null);
    engine.rootElement = root;
    engine.materializer = DelegateNativeTreeMaterializer((element) {
      materializations++;
      observe?.call();
      return root.materialise(element);
    });
    owner.rootNode = root.layoutNode;
    owner.stageRootConstraints(BoxConstraints.tight(const Size(400, 800)));
  }

  final owner = LayoutOwner();
  final transport = _Transport();
  late final NativelyEngine engine;
  late final NativeControlRootElement root;
  int materializations = 0;
  void Function()? observe;

  void update(Widget configuration) {
    root.update(NativeControlRoot(child: configuration));
  }

  Iterable<Element> get elements sync* {
    final pending = <Element>[root];
    while (pending.isNotEmpty) {
      final element = pending.removeLast();
      yield element;
      element.visitChildren(pending.add);
    }
  }

  void dispose() {
    owner.rootNode = null;
    root.deactivate();
    root.unmount();
  }
}

void main() {
  test(
    'clean leaf failure blocks geometry publication and same-constraint retry',
    () {
      final node = _FailureNode();
      final body = _FailureBox(node);
      final harness = _Harness(_Measured(top: 80, body: body));
      addTearDown(harness.dispose);
      harness.engine.flush();
      final baseline = harness.engine.committedSnapshot;
      final initialCalls = harness.materializations;
      final initialLayouts = node.layouts;
      node.fail = true;
      harness.update(_Measured(top: 104, body: body, overlap: false));
      expect(harness.engine.flush, throwsStateError);
      expect(node.needsLayout, isTrue);
      expect(harness.engine.committedSnapshot, same(baseline));
      expect(harness.materializations, initialCalls);
      node.fail = false;
      harness.engine.flush();
      expect(node.layouts, initialLayouts + 2);
      expect(harness.materializations, initialCalls + 1);
      expect(harness.transport.batches, hasLength(2));
    },
  );
  test(
    'current initial and retained height precedes materialisation; aspects isolate',
    () {
      final log = <String, List<Object>>{};
      final body = _Retained(
        child: Column(
          children: [
            for (final aspect in [
              'padding',
              'whole',
              'size',
              'dpr',
              'appearance',
            ])
              _Consumer(aspect, log),
          ],
        ),
      );
      final harness = _Harness(_Measured(top: 80, body: body));
      addTearDown(harness.dispose);
      expect(log, isEmpty);
      harness.observe = () {
        expect(log['padding']!.last, 80.0);
      };
      harness.engine.flush();
      final states = harness.elements
          .whereType<StatefulElement>()
          .map((e) => e.state)
          .toList();
      final nativeIds = harness.engine.committedSnapshot.nodes.keys.toList();
      final frames = harness.engine.committedSnapshot.nodes.values
          .map((n) => n.frame)
          .toList();

      harness.update(_Measured(top: 104, body: body));
      harness.observe = () => expect(log['padding'], [80.0, 104.0]);
      final metrics = EngineMetrics();
      final batch = harness.engine.flush(metrics: metrics);
      expect(log['whole'], [80.0, 104.0]);
      for (final aspect in ['size', 'dpr', 'appearance']) {
        expect(log[aspect], hasLength(1));
      }
      expect(metrics.elementsRebuilt, 2);
      expect(
        harness.elements.whereType<StatefulElement>().map((e) => e.state),
        states,
      );
      expect(harness.engine.committedSnapshot.nodes.keys, nativeIds);
      expect(
        harness.engine.committedSnapshot.nodes.values.map((n) => n.frame),
        frames,
      );
      expect(batch.mutations.whereType<CreateNodeMutation>(), isEmpty);
      expect(harness.engine.dirtyQueue.hasLiveScheduledWork, isFalse);

      // Equal provider data still drains previously pending scoped work.
      final padding = harness.elements.whereType<StatefulElement>().firstWhere(
        (e) => (e.widget as _Consumer).aspect == 'padding',
      );
      harness.update(
        _Measured(
          top: 104,
          body: body,
          afterConfigure: (_) {
            padding.markNeedsBuild();
          },
        ),
      );
      harness.observe = () => expect(log['padding']!.last, 104.0);
      harness.engine.flush();
      expect(log['padding'], [80.0, 104.0, 104.0]);
    },
  );

  test(
    'dependency failure completes fan-out, publishes nothing, retry uses current media',
    () {
      final log = <String, List<Object>>{};
      var fail = false;
      final body = Column(
        children: [
          _Consumer(
            'padding',
            log,
            onDependency: () {
              if (fail) throw StateError('dependency');
            },
          ),
          _Consumer('whole', log),
        ],
      );
      final harness = _Harness(_Measured(top: 80, body: body));
      addTearDown(harness.dispose);
      harness.engine.flush();
      final baseline = harness.engine.committedSnapshot;
      final calls = harness.materializations;
      final commits = harness.transport.batches.length;
      fail = true;
      harness.update(_Measured(top: 104, body: body));
      expect(harness.engine.flush, throwsStateError);
      expect(harness.materializations, calls);
      expect(harness.transport.batches.length, commits);
      expect(harness.engine.committedSnapshot, same(baseline));
      // Both notified consumers and their failed configuration scope survive.
      expect(harness.engine.dirtyQueue.scheduledCount, 3);
      fail = false;
      harness.root.markNeedsBuild();
      harness.engine.flush();
      expect(log['padding']!.last, 104.0);
      expect(log['whole']!.last, 104.0);
      expect(harness.materializations, calls + 1);
    },
  );

  test('direct retained update failure waits for fresh input', () {
    final log = <String, List<Object>>{};
    var fail = false;
    final harness = _Harness(
      _Measured(top: 80, body: _Consumer('padding', log)),
    );
    addTearDown(harness.dispose);
    harness.engine.flush();
    final baseline = harness.engine.committedSnapshot;
    harness.update(
      _Measured(
        top: 104,
        body: _Consumer(
          'padding',
          log,
          onBuild: () {
            if (fail) throw StateError('direct update');
          },
        ),
      ),
    );
    fail = true;
    expect(harness.engine.flush, throwsStateError);
    expect(harness.engine.dirtyQueue.hasLiveScheduledWork, isTrue);
    expect(harness.engine.committedSnapshot, same(baseline));
    fail = false;
    harness.root.markNeedsBuild();
    harness.engine.flush();
    expect(log['padding']!.last, 104.0);
    expect(harness.engine.dirtyQueue.hasLiveScheduledWork, isFalse);
  });

  test(
    'escaped ancestor aborts publication and retains ordinary queued work',
    () {
      final log = <String, List<Object>>{};
      final body = _Consumer('padding', log);
      final harness = _Harness(_Measured(top: 80, body: body));
      addTearDown(harness.dispose);
      harness.engine.flush();
      final calls = harness.materializations;
      harness.update(
        _Measured(
          top: 104,
          body: body,
          afterConfigure: (_) {
            harness.root.markNeedsBuild();
          },
        ),
      );
      expect(harness.engine.flush, throwsStateError);
      expect(harness.materializations, calls);
      expect(harness.root.dirty, isTrue);
      expect(harness.engine.dirtyQueue.hasLiveScheduledWork, isTrue);
      harness.update(_Measured(top: 104, body: body));
      harness.engine.flush();
      expect(log['padding']!.last, 104.0);
      expect(harness.engine.state, EngineState.idle);
    },
  );

  test(
    'retained editor scroll action and keyed native projection across overlap',
    () {
      final controller = TextEditingController(text: 'retained');
      addTearDown(controller.dispose);
      final body = Stack(
        alignment: Alignment.topLeft,
        fit: StackFit.expand,
        children: [
          ListView(
            padding: EdgeInsets.zero,
            children: [
              SizedBox(
                height: 40,
                child: TextField(
                  key: const ValueKey('editor'),
                  controller: controller,
                ),
              ),
              const SizedBox(height: 1000),
            ],
          ),
          const Positioned(
            right: 16,
            bottom: 16,
            width: 56,
            height: 56,
            child: FixedActionLeaf(
              key: ValueKey('action'),
              label: 'Action',
              onPressed: _noop,
            ),
          ),
        ],
      );
      final harness = _Harness(
        _Measured(top: 80, body: body, nativeBars: true),
      );
      addTearDown(harness.dispose);
      harness.engine.flush();
      final elements = harness.elements.toList();
      final ids = harness.engine.committedSnapshot.nodes.keys.toList();
      final initialCommits = harness.transport.batches.length;
      harness.update(
        _Measured(top: 104, body: body, overlap: false, nativeBars: true),
      );
      final batch = harness.engine.flush();
      expect(harness.elements.toList(), elements);
      expect(harness.engine.committedSnapshot.nodes.keys, ids);
      expect(batch.mutations.whereType<CreateNodeMutation>(), isEmpty);
      expect(batch.mutations.whereType<DeleteNodeMutation>(), isEmpty);
      expect(harness.transport.batches.length, initialCommits + 1);
      expect(controller.text, 'retained');
      // The action remains after body leaves in flattened native order.
      final snapshot = harness.engine.committedSnapshot;
      final leaves = snapshot[snapshot.rootId!]!.children
          .map((id) => snapshot[id]!)
          .toList();
      expect(
        leaves[leaves.length - 3].properties['title'],
        const NativeStringValue('Action'),
      );
      expect(
        leaves[leaves.length - 2].frame,
        const Rect.fromLTWH(0, 0, 400, 104),
      );
      expect(leaves.last.frame, const Rect.fromLTWH(0, 752, 400, 48));
    },
  );

  test('nested compositions execute sequential scopes in one transaction', () {
    final log = <String, List<Object>>{};
    final body = _Consumer('padding', log);
    final harness = _Harness(
      _Measured(top: 80, body: _Measured(top: 56, body: body)),
    );
    addTearDown(harness.dispose);
    harness.engine.flush();
    harness.update(_Measured(top: 104, body: _Measured(top: 72, body: body)));
    final metrics = EngineMetrics();
    harness.engine.flush(metrics: metrics);
    expect(log['padding'], [56.0, 72.0]);
    expect(metrics.elementsRebuilt, 1);
    expect(harness.engine.dirtyQueue.hasLiveScheduledWork, isFalse);
    expect(harness.owner.hasPendingLayout, isFalse);
  });

  test(
    'lazy layout-time materialisation satisfies final pending-work boundary',
    () {
      final harness = _Harness(
        _Measured(
          top: 80,
          body: ListView.builder(
            itemCount: 100,
            itemExtent: 40,
            itemBuilder: (context, index) => SizedBox(
              height: 40,
              child: FixedActionLeaf(label: 'Item $index', onPressed: _noop),
            ),
          ),
        ),
      );
      addTearDown(harness.dispose);
      harness.engine.flush();
      expect(harness.engine.committedSnapshot.nodeCount, greaterThan(3));
      expect(harness.engine.committedSnapshot.nodeCount, lessThan(100));
      expect(harness.engine.dirtyQueue.hasLiveScheduledWork, isFalse);
      expect(harness.owner.hasPendingLayout, isFalse);
      expect(harness.transport.batches, hasLength(1));
    },
  );
}
