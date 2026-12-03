import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:natively/natively.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart'
    show NativeControlRoot, NativeControlRootElement;
import 'package:test/test.dart';

void main() {
  test(
    'UIKit reorders section-scoped IDs and routes genuine action payloads',
    () {
      final hits = <String>[];
      final measure = _Measure();
      final (root, layout) = _mount(
        _Groups(hits: hits, empty: true),
        measure,
        platform: 1,
        capability: 3,
      );
      final empty = _node(root, 'UIScrollView');
      _replace(root, layout, _Groups(hits: hits), measure, 3);
      final first = _node(root, 'NativeGroupedList');
      expect(first.id, isNot(empty.id));
      final before = _sections(first);
      expect(first.frame, const Rect.fromLTWH(0, 0, 300, 400));
      expect(before.map((group) => group[1]), ['One', 'Two']);
      expect(measure.requests, isEmpty);
      final firstRow = _firstRowID(before.first);
      final secondRow = _firstRowID(before.last);
      expect(firstRow, isNot(secondRow));

      void activate(int id, int action) {
        final payload = ByteData(5)
          ..setUint8(0, action)
          ..setUint32(1, id, Endian.little);
        root.dispatchEvent(
          NativeEventDescriptor(
            nodeId: first.id,
            eventType: 'groupedListAction',
          ),
          payload.buffer.asUint8List(),
        );
      }

      activate(firstRow, 0);
      activate(secondRow, 1);
      _replace(root, layout, _Groups(hits: hits, reordered: true), measure, 3);
      final moved = _node(root, 'NativeGroupedList');
      final after = _sections(moved);
      expect(moved.id, first.id);
      expect(after.map((group) => group[0]), [before.last[0], before.first[0]]);
      expect(after.map(_firstRowID), [secondRow, firstRow]);
      activate(firstRow, 0);
      activate(firstRow, 1);
      activate(firstRow, 2);
      expect(hits, ['One', 'Two accessory', 'One accessory']);

      _replace(root, layout, _Groups(hits: hits, empty: true), measure, 3);
      expect(_node(root, 'NativeGroupedList').id, first.id);
      expect(_sections(_node(root, 'NativeGroupedList')), isEmpty);
      activate(firstRow, 1);
      expect(hits, hasLength(3));

      _replace(root, layout, const _OrdinaryList(), measure, 3);
      expect(_node(root, 'UIScrollView').id, isNot(empty.id));
    },
  );

  test(
    'unsupported binaries and invalid direct declarations fail before fitting',
    () {
      final older = _Measure();
      expect(
        () => _mount(
          ListView(
            children: const [
              Section(children: [ListTile(title: Text("Row"))]),
            ],
          ),
          older,
          platform: 1,
          capability: 2,
        ),
        throwsUnsupportedError,
      );
      expect(older.requests, isEmpty);

      var built = 0;
      final builder = Section.builder(
        itemCount: 3,
        itemBuilder: (context, index) {
          built++;
          return const ListTile(title: Text('Row'));
        },
      );
      for (final sections in [
        [
          builder,
          const Section(children: [ListTile(title: Text("Row"))]),
        ],
        const [
          Text("Mixed"),
          Section(children: [ListTile(title: Text("Row"))]),
        ],
        const [
          Section(
            header: Text('Header', semanticsLabel: 'Other'),
            children: [ListTile(title: Text("Row"))],
          ),
        ],
        const [
          Section(
            children: [
              Text('Arbitrary widget'),
              ListTile(title: Text("Row")),
            ],
          ),
        ],
        const [
          Section(children: [ListTile(title: Text('Styled', maxLines: 1))]),
        ],
      ]) {
        expect(
          () => _mount(
            ListView(children: sections),
            _Measure(),
            platform: 1,
            capability: 3,
          ),
          throwsUnsupportedError,
        );
      }
      expect(built, 0);
    },
  );

  test(
    'Material grouping uses native fitting and leaves ordinary lists generic',
    () {
      final measure = _Measure();
      final (root, layout) = _mount(
        const _Groups(hits: []),
        measure,
        platform: 2,
        capability: 2,
      );
      final scroll = _node(root, 'UIScrollView');
      expect(
        scroll.properties['groupedSectionList'],
        const NativeValue.bool(true),
      );
      expect(measure.requests, isNotEmpty);
      expect(
        root
            .materialise(root)
            .nodes
            .values
            .where((node) => node.viewType.value == 'NativeListTile'),
        hasLength(4),
      );

      _replace(root, layout, const _OrdinaryList(), measure, 2);
      final normal = _node(root, 'UIScrollView');
      expect(normal.properties, isNot(contains('groupedSectionList')));
      expect(
        root
            .materialise(root)
            .nodes
            .values
            .any((node) => node.viewType.value == 'NativeListTile'),
        isFalse,
      );
    },
  );

  test('Android retains its controller and offset while grouping changes', () {
    final controller = ScrollController(initialScrollOffset: 144);
    final measure = _Measure();
    final (root, layout) = _mount(
      _ControlledList(controller: controller, grouped: false),
      measure,
      platform: 2,
      capability: 2,
    );
    final ordinary = _node(root, 'UIScrollView').id;
    final position = controller.position;
    expect(controller.offset, 144);

    for (final grouped in [true, false]) {
      _replace(
        root,
        layout,
        _ControlledList(controller: controller, grouped: grouped),
        measure,
        2,
      );
      expect(_node(root, 'UIScrollView').id, ordinary);
      expect(controller.position, same(position));
      expect(controller.offset, 144);
      expect(
        _node(root, 'UIScrollView').properties['groupedSectionList'],
        grouped ? const NativeValue.bool(true) : null,
      );
    }
  });

  test('iOS invalid grouped options leave an ordinary controller attached', () {
    final controller = ScrollController(initialScrollOffset: 144);
    final measure = _Measure();
    final (root, layout) = _mount(
      _ControlledList(controller: controller, grouped: false),
      measure,
      platform: 1,
      capability: 3,
    );
    final position = controller.position;
    expect(
      () => _replace(
        root,
        layout,
        _ControlledList(controller: controller, grouped: true),
        measure,
        3,
      ),
      throwsUnsupportedError,
    );
    expect(controller.position, same(position));
    expect(controller.offset, 144);
  });

  test(
    'iOS table waits for metrics, retains emptiness and retires old events',
    () async {
      final controller = ScrollController(initialScrollOffset: 144);
      final measure = _Measure();
      final (root, layout) = _mount(
        _ControllerFixture(controller: controller, mode: _ListMode.ordinary),
        measure,
        platform: 1,
        capability: 3,
      );
      final ordinary = controller.position;
      _replace(
        root,
        layout,
        _ControllerFixture(controller: controller, mode: _ListMode.grouped),
        measure,
        3,
      );
      final table = _node(root, 'NativeGroupedList');
      final position = controller.position;
      expect(position, isNot(same(ordinary)));
      expect(controller.offset, 0);
      expect(position.maxScrollExtent, 0);

      List<ScrollToMutation> stage() =>
          root.stagePendingMutations().whereType<ScrollToMutation>().toList();
      void accept() =>
          root.acknowledgePendingMutations(snapshot: root.materialise(root));

      void metrics(double offset, double maximum) =>
          _dispatch(root, table.id, 'groupedListScroll', [offset, maximum]);

      expect(stage().where((mutation) => mutation.id == table.id), isEmpty);
      accept();
      metrics(0, 500);
      expect(stage().single.offset, 144);
      accept();
      metrics(144, 500);
      expect(controller.offset, 144);

      controller.jumpTo(300);
      expect(stage().single.offset, 300);
      expect(controller.offset, 300);
      root.rollbackPendingMutations();
      expect(controller.offset, 144);
      expect(stage().single.offset, 300);
      accept();
      metrics(300, 480);
      expect(controller.offset, 300);
      expect(position.maxScrollExtent, 480);

      _replace(
        root,
        layout,
        _ControllerFixture(controller: controller, mode: _ListMode.empty),
        measure,
        3,
      );
      expect(_node(root, 'NativeGroupedList').id, table.id);
      expect(controller.position, same(position));
      metrics(0, 0);
      expect(controller.offset, 0);
      expect(stage(), isEmpty);
      accept();

      _replace(
        root,
        layout,
        _ControllerFixture(controller: controller, mode: _ListMode.grouped),
        measure,
        3,
      );
      expect(controller.position, same(position));
      metrics(0, 480);
      final retired = controller.animateTo(
        400,
        duration: const Duration(seconds: 3),
        curve: Curves.linear,
      );
      expect(stage().single.animated, isTrue);
      accept();
      _replace(
        root,
        layout,
        _ControllerFixture(controller: controller, mode: _ListMode.ordinary),
        measure,
        3,
      );
      await retired;
      expect(controller.position, isNot(same(position)));
      expect(controller.offset, 144);
      _dispatch(root, table.id, 'groupedListScroll', [390, 480]);
      _dispatch(root, table.id, 'scrollAnimationEnd', [390]);
      expect(controller.offset, 144);
    },
  );

  test(
    'iOS table animations preserve curve and duration until native completion',
    () async {
      final controller = ScrollController();
      final measure = _Measure();
      final (root, _) = _mount(
        _ControllerFixture(controller: controller, mode: _ListMode.grouped),
        measure,
        platform: 1,
        capability: 3,
      );
      final table = _node(root, 'NativeGroupedList');
      const duration = Duration(milliseconds: 420);
      const curves = [
        Curves.linear,
        Curves.ease,
        Curves.easeIn,
        Curves.easeOut,
        Curves.easeInOut,
      ];

      root.acknowledgePendingMutations(snapshot: root.materialise(root));
      _dispatch(root, table.id, 'groupedListScroll', [0, 560]);
      root.stagePendingMutations();
      root.acknowledgePendingMutations(snapshot: root.materialise(root));
      for (final (index, curve) in curves.indexed) {
        var completed = false;
        final next = controller.animateTo(
          450,
          duration: duration,
          curve: curve,
        );
        unawaited(
          next.then<void>((_) {
            completed = true;
          }),
        );
        final mutation =
            root.stagePendingMutations().single as ScrollToMutation;
        expect(
          (mutation.duration, mutation.curveId, mutation.offset),
          (duration, index, 450.0),
        );

        _dispatch(root, table.id, 'scrollAnimationEnd', [100]);
        await Future<void>.delayed(Duration.zero);
        expect(completed, isFalse, reason: 'old completion before commit');
        root.acknowledgePendingMutations(snapshot: root.materialise(root));
        _dispatch(root, table.id, 'groupedListScroll', [280, 560]);
        _dispatch(root, table.id, 'scrollAnimationEnd', [280]);
        await next;
        expect(controller.offset, 280);
      }
    },
  );
}

void _dispatch(
  NativeControlRootElement root,
  NativeNodeId id,
  String event,
  List<double> values,
) {
  final data = ByteData(8 * values.length);
  for (final (i, value) in values.indexed) {
    data.setFloat64(i * 8, value, Endian.little);
  }
  root.dispatchEvent(
    NativeEventDescriptor(nodeId: id, eventType: event),
    data.buffer.asUint8List(),
  );
}

class _Groups extends StatelessWidget {
  const _Groups({
    required this.hits,
    this.reordered = false,
    this.empty = false,
  });

  final List<String> hits;
  final bool reordered;
  final bool empty;

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        for (final title
            in empty
                ? const <String>[]
                : reordered
                ? ['Two', 'One']
                : ['One', 'Two'])
          Section(
            key: ValueKey(title),

            header: Text(title),

            children: [
              ListTile(
                key: const ValueKey('local'),
                enabled: !reordered,
                onTap: () => hits.add(title),

                title: Text('$title row'),

                trailing: IconButton(
                  onPressed: () => hits.add('$title accessory'),

                  icon: const Icon.adaptive(
                    material: Icons.info_outline,
                    sfSymbol: SFSymbols.infoCircle,
                    semanticLabel: 'Details',
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _OrdinaryList extends StatelessWidget {
  const _OrdinaryList();

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: const [
        Section(
          header: Text('Plain heading'),

          children: [Text('Ordinary content')],
        ),
      ],
    );
  }
}

class _ControlledList extends StatelessWidget {
  const _ControlledList({required this.controller, required this.grouped});

  final ScrollController controller;
  final bool grouped;

  @override
  Widget build(BuildContext context) {
    return ListView(
      controller: controller,
      itemExtent: 48,

      children: [
        if (grouped)
          Section(
            children: [
              for (var i = 0; i < 20; i++) ListTile(title: Text('Item $i')),
            ],
          )
        else ...[
          const SizedBox(key: ValueKey('ordinary')),

          Section.builder(
            itemCount: 19,
            itemBuilder: (context, index) => const SizedBox(),
          ),
        ],
      ],
    );
  }
}

enum _ListMode { ordinary, grouped, empty }

class _ControllerFixture extends StatelessWidget {
  const _ControllerFixture({required this.controller, required this.mode});

  final ScrollController controller;
  final _ListMode mode;

  @override
  Widget build(BuildContext context) {
    return ListView(
      controller: controller,
      itemExtent: mode == _ListMode.ordinary ? 48 : null,

      children: [
        if (mode == _ListMode.ordinary)
          for (var i = 0; i < 20; i++) const SizedBox(height: 48)
        else if (mode == _ListMode.grouped)
          Section(
            children: [
              for (var i = 0; i < 20; i++) ListTile(title: Text('Item $i')),
            ],
          ),
      ],
    );
  }
}

class _Measure extends FakeIntrinsicMeasurementService {
  final requests = <ListTileMeasurementRequest>[];

  @override
  MeasurementResult measure(MeasurementRequest request) =>
      const MeasurementResult(size: Size(100, 24), baseline: 18);

  @override
  List<MeasurementResult> measureListTileBatch(
    List<ListTileMeasurementRequest> batch,
  ) {
    requests.addAll(batch);
    return [
      for (final request in batch)
        MeasurementResult(size: Size(request.width, 48)),
    ];
  }
}

(NativeControlRootElement, LayoutOwner) _mount(
  Widget child,
  _Measure service, {
  required int platform,
  required int capability,
}) {
  final root = _config(child, service, capability).createElement();
  root.updateMeasurementContext(
    ConfiguredButtonMeasurementContext(
      platform: platform,
      mappingVersion: 9,
      metricContextSerial: 13,
      density: 3,
      locale: 'en',
      resourceIdentity: 'Native fixture',
    ),
  );
  root.mount(null, null);
  addTearDown(() {
    root.deactivate();
    root.unmount();
  });
  final layout = LayoutOwner()..rootNode = root.layoutNode;
  layout.stageRootConstraints(
    const BoxConstraints.tightFor(width: 300, height: 400),
  );
  layout.flushLayout();
  return (root, layout);
}

NativeControlRoot _config(Widget child, _Measure service, int version) {
  return NativeControlRoot(
    measurementService: service,
    listTileVersion: version,

    child: child,
  );
}

void _replace(
  NativeControlRootElement root,
  LayoutOwner layout,
  Widget child,
  _Measure service,
  int version,
) {
  root.update(_config(child, service, version));
  layout.flushLayout();
}

NativeNode _node(NativeControlRootElement root, String type) => root
    .materialise(root)
    .nodes
    .values
    .singleWhere((node) => node.viewType.value == type);

Iterable<List<Object?>> _sections(NativeNode node) {
  final descriptor = node.properties['groupedList'] as NativeStringValue;
  final envelope = jsonDecode(descriptor.value) as List<Object?>;
  return (envelope[2] as List<Object?>).cast<List<Object?>>();
}

int _firstRowID(List<Object?> section) =>
    ((section[3] as List<Object?>).first as List<Object?>).first as int;
