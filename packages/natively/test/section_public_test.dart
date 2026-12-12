import 'dart:typed_data';

import 'package:natively/natively.dart';
import 'package:natively_engine/natively_engine.dart' show NativeDiffer;
import 'package:natively_layout/natively_layout.dart' show LayoutOwner;
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart'
    show NativeControlRoot, NativeControlRootElement;
import 'package:natively_widgets/src/section_row_scope.dart';
import 'package:test/test.dart';

void main() {
  test('Section.builder indexes 1,000 rows without eager construction', () {
    final visited = <int>[];
    final list = ListView(
      itemExtent: 40,
      cacheExtent: 0,

      children: [
        const Section(children: []),

        Section.builder(
          header: const Text('header'),
          footer: const Text('footer'),
          itemCount: 1000,
          itemBuilder: (_, index) {
            visited.add(index);
            return Text('row $index');
          },
        ),
      ],
    );
    expect(list.childrenDelegate.estimatedChildCount, 1002);
    expect(visited, isEmpty);

    final (root, owner) = _mount(list, height: 120);
    final snapshot = root.materialise(root);
    expect(visited, isNotEmpty);
    expect(visited, everyElement(lessThan(10)));
    expect(_paragraph(snapshot, 'header').frame.top, 0);
    expect(_paragraph(snapshot, 'row 0').frame.top, 40);
    final scroll = snapshot.nodes.values.singleWhere(
      (node) => node.viewType == const NativeViewType('UIScrollView'),
    );
    root.acknowledgePendingMutations(snapshot: snapshot);

    visited.clear();
    final payload = ByteData(8)..setFloat64(0, 32000, Endian.little);
    root.dispatchEvent(
      NativeEventDescriptor(nodeId: scroll.id, eventType: 'scroll'),
      payload.buffer.asUint8List(),
    );
    owner.flushLayout();
    expect(visited, isNotEmpty);
    expect(visited.length, lessThan(30));
    expect(visited, everyElement(greaterThan(775)));
  });

  test('earlier growth and keyed section reorders preserve scoped row IDs', () {
    final mounts = <String, int>{};
    Widget row(String label) => _StatefulSectionRow(
      key: const ValueKey('same local key'),
      label: label,
      onMount: () =>
          mounts.update(label, (count) => count + 1, ifAbsent: () => 1),
    );
    ListView list({required bool grows, required bool reverse}) {
      final first = Section(
        key: const ValueKey('first'),

        children: [row('A'), if (grows) const Text('new first row')],
      );
      final second = Section.builder(
        key: const ValueKey('second'),
        itemCount: 1,
        itemBuilder: (_, _) => row('B'),
        findChildIndexCallback: (key) =>
            key == const ValueKey('same local key') ? 0 : null,
      );
      return ListView(
        itemExtent: 40,
        cacheExtent: 200,
        children: reverse ? [second, first] : [first, second],
      );
    }

    final (root, owner) = _mount(list(grows: false, reverse: false));
    var snapshot = root.materialise(root);
    final idA = _paragraph(snapshot, 'A').id;
    final idB = _paragraph(snapshot, 'B').id;
    expect(idA, isNot(idB));

    for (final (reverse, yA, yB) in [(false, 0, 80), (true, 40, 0)]) {
      root.acknowledgePendingMutations(snapshot: snapshot);
      root.update(
        NativeControlRoot(child: list(grows: true, reverse: reverse)),
      );
      owner.flushLayout();
      snapshot = root.materialise(root);
      expect(_paragraph(snapshot, 'A').id, idA);
      expect(_paragraph(snapshot, 'B').id, idB);
      expect(_paragraph(snapshot, 'A').frame.top, yA);
      expect(_paragraph(snapshot, 'B').frame.top, yB);
    }
    expect(mounts, {'A': 1, 'B': 1});
  });

  test('empty sections contribute only their header and footer slots', () {
    final list = ListView(
      itemExtent: 40,

      children: [
        const Section(children: []),

        Section.builder(
          header: const Text('empty header'),
          footer: const Text('empty footer'),
          itemCount: 0,
          itemBuilder: (_, _) => throw StateError('No row should be requested'),
        ),

        const Text('normal row'),
      ],
    );
    expect(list.childrenDelegate.estimatedChildCount, 3);
    final (root, _) = _mount(list);
    final snapshot = root.materialise(root);
    expect(_paragraph(snapshot, 'empty header').frame.top, 0);
    expect(_paragraph(snapshot, 'empty footer').frame.top, 40);
    expect(_paragraph(snapshot, 'normal row').frame.top, 80);
  });

  test('Section.builder resolves moved row keys in local indices', () {
    ListView list(List<String> labels) {
      return ListView(
        itemExtent: 40,

        children: [
          const Text('before section'),

          Section.builder(
            key: const ValueKey('section'),
            header: const Text('header'),
            itemCount: labels.length,
            itemBuilder: (_, index) {
              final label = labels[index];
              return Text(label, key: ValueKey(label));
            },
            findChildIndexCallback: (key) {
              final index = labels.indexOf((key as ValueKey<String>).value);
              return index < 0 ? null : index;
            },
          ),
        ],
      );
    }

    final (root, owner) = _mount(list(['A', 'B', 'C']));
    final before = root.materialise(root);
    root.acknowledgePendingMutations(snapshot: before);
    root.update(NativeControlRoot(child: list(['C', 'A', 'B'])));
    owner.flushLayout();
    final next = root.materialise(root);
    for (final (label, index) in [('C', 0), ('A', 1), ('B', 2)]) {
      expect(_paragraph(next, label).id, _paragraph(before, label).id);
      expect(_paragraph(next, label).frame.top, (index + 2) * 40);
    }
  });

  test('only direct plain Text headers get native heading metadata', () {
    for (final supportsHeading in [true, false]) {
      final (root, _) = _mount(
        ListView(
          itemExtent: 40,

          children: [
            const Section(
              header: Text('heading text', semanticsLabel: 'heading label'),
              footer: Text('footer'),

              children: [Text('ordinary row')],
            ),

            const Section(header: _CustomSectionHeader(), children: []),
          ],
        ),
        supportsSectionHeading: supportsHeading,
      );
      final snapshot = root.materialise(root);
      final heading = _paragraph(snapshot, 'heading text');
      expect(
        heading.properties['semanticsLabel'],
        const NativeValue.string('heading label'),
      );
      expect(heading.children, isEmpty);
      expect(
        heading.properties['sectionHeading'],
        supportsHeading ? const NativeValue.bool(true) : isNull,
      );
      for (final label in ['footer', 'ordinary row', 'custom heading text']) {
        expect(
          _paragraph(snapshot, label).properties,
          isNot(contains('sectionHeading')),
        );
      }
      expect(
        _paragraph(
          snapshot,
          'custom heading text',
        ).properties['semanticsLabel'],
        const NativeValue.string('custom heading label'),
      );
    }
  });

  test('clearing heading metadata retains a mounted paragraph and label', () {
    final (root, owner) = _mount(
      const SectionRowScope(
        key: ValueKey('retained slot'),
        position: null,
        heading: true,

        child: Text('retained heading', semanticsLabel: 'retained label'),
      ),
      supportsSectionHeading: true,
    );
    final previous = root.materialise(root);
    root.acknowledgePendingMutations(snapshot: previous);
    final id = _paragraph(previous, 'retained heading').id;
    root.update(
      const NativeControlRoot(
        supportsSectionHeading: true,

        child: SectionRowScope(
          key: ValueKey('retained slot'),
          position: null,
          heading: false,

          child: Text('retained heading', semanticsLabel: 'retained label'),
        ),
      ),
    );
    owner.flushLayout();
    final next = root.materialiseIncremental(previous);
    final retained = _paragraph(next, 'retained heading');
    expect(retained.id, id);
    expect(
      retained.properties['semanticsLabel'],
      const NativeValue.string('retained label'),
    );
    final diff = const NativeDiffer().diff(previous: previous, next: next);
    expect(diff.mutations, [
      SetPropertyMutation(
        id: id,
        name: 'sectionHeading',
        value: const NativeValue.nullValue(),
      ),
    ]);
  });

  test('nested sections and sections returned from ListView.builder fail', () {
    const empty = Section(children: []);
    expect(
      () => _mount(
        ListView(
          children: [
            const Section(children: [empty]),
          ],
        ),
      ),
      throwsUnsupportedError,
    );
    expect(
      () =>
          _mount(ListView.builder(itemCount: 1, itemBuilder: (_, _) => empty)),
      throwsUnsupportedError,
    );
    expect(
      () => Section.builder(
        itemCount: -1,
        itemBuilder: (_, _) => const SizedBox(),
      ),
      throwsArgumentError,
    );
  });
}

(NativeControlRootElement, LayoutOwner) _mount(
  Widget child, {
  double height = 240,
  bool supportsSectionHeading = false,
}) {
  final root = NativeControlRoot(
    supportsSectionHeading: supportsSectionHeading,

    child: child,
  ).createElement()..mount(null, null);
  addTearDown(() {
    root.deactivate();
    root.unmount();
  });
  final owner = LayoutOwner()..rootNode = root.layoutNode;
  owner.stageRootConstraints(
    BoxConstraints.tightFor(width: 220, height: height),
  );
  owner.flushLayout();
  return (root, owner);
}

NativeNode _paragraph(NativeTreeSnapshot snapshot, String text) => snapshot
    .nodes
    .values
    .singleWhere((node) => node.properties['text'] == NativeValue.string(text));

class _CustomSectionHeader extends StatelessWidget {
  const _CustomSectionHeader();

  @override
  Widget build(BuildContext context) {
    return const Text(
      'custom heading text',
      semanticsLabel: 'custom heading label',
    );
  }
}

class _StatefulSectionRow extends StatefulWidget {
  const _StatefulSectionRow({
    super.key,
    required this.label,
    required this.onMount,
  });

  final String label;
  final void Function() onMount;

  @override
  State<_StatefulSectionRow> createState() => _StatefulSectionRowState();
}

class _StatefulSectionRowState extends State<_StatefulSectionRow> {
  @override
  void initState() {
    super.initState();
    widget.onMount();
  }

  @override
  Widget build(BuildContext context) => Text(widget.label);
}
