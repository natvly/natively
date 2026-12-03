import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:natively/natively.dart';
import 'package:natively_framework/src/scheduler.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart'
    show NativeControlRoot, NativeControlRootElement;
import 'package:test/test.dart';

void main() {
  for (final (platform, version, supportsTint, supportsSlots) in [
    (1, 11, true, true),
    (2, 8, true, true),
    (1, 10, false, true),
    (2, 7, false, true),
    (1, 7, false, false),
    (2, 6, false, false),
  ]) {
    for (final grouped in [false, true]) {
      test(
        'tile icon theme retains row identity on host $platform/$version (grouped: $grouped)',
        () {
          const first = Color(0xff107430);
          const changed = Color(0xffd13b52);
          final measure = _Measure();
          final (root, layout) = _mount(
            _TileIconThemeFixture(grouped: grouped, foreground: first),
            measure,
            platform: platform,
            capability: version,
          );
          final hasGroupedOwner = grouped && platform == 1;

          (Object, List<Object?>, NativeNode) row() {
            if (hasGroupedOwner) {
              final list = _node(root, 'NativeGroupedList');
              final section = _sections(list).single;
              final record =
                  (section[3] as List<Object?>).single as List<Object?>;
              return (record[0]!, record[1] as List<Object?>, list);
            }
            final tile = _node(root, 'NativeListTile');
            return (tile.id, _tileDescriptor(tile), tile);
          }

          final (rowID, initial, _) = row();
          final originalIcon = (initial[7] as List<Object?>)
              .take(platform == 1 ? 2 : 4)
              .toList();
          final originalAction = initial[8] as List<Object?>;
          expect(originalAction, hasLength(platform == 1 ? 2 : 4));
          expect(initial[7], [...originalIcon, if (supportsTint) first.value]);
          expect(initial[9], 'Info');

          for (final (foreground, themed, explicit) in [
            (changed, true, null),
            (changed, false, const Color(0xff0a54bc)),
            (null, false, null),
          ]) {
            _replace(
              root,
              layout,
              _TileIconThemeFixture(
                grouped: grouped,
                foreground: foreground,
                themed: themed,
                explicit: supportsSlots ? explicit : null,
              ),
              measure,
              version,
            );
            final (retained, fields, native) = row();
            final liveLeading = explicit != null && supportsSlots;
            final liveTrailing = themed && supportsSlots;
            expect(retained, rowID);
            expect(
              fields[7],
              liveLeading
                  ? null
                  : [
                      ...originalIcon,
                      if (supportsTint && foreground != null) foreground.value,
                    ],
            );
            expect(fields[8], liveTrailing ? null : originalAction);
            expect(fields[9], liveTrailing ? null : 'Info');
            if (liveLeading || liveTrailing) {
              expect(fields.first, 5);
              expect(fields[13] != null, liveLeading);
              expect(fields[14] != null, liveTrailing);
            }
            if (!hasGroupedOwner) {
              expect(
                native.eventTypes.contains('onTrailingTap'),
                isNot(liveTrailing),
              );
              if (liveLeading) {
                expect(
                  root
                      .materialise(root)
                      .nodes
                      .values
                      .any(
                        (node) =>
                            node.viewType.value == 'UILabel' &&
                            node.properties['textColor'] ==
                                NativeValue.color(explicit.value),
                      ),
                  isTrue,
                );
              }
            }
          }
        },
      );
    }
  }

  test('grouped canvas resolves and clears inherited colors on both hosts', () {
    const component = Color(0x80667788);
    const scaffold = Color(0xff334455);
    const background = Color(0xff223344);
    const surface = Color(0xff112233);
    final scheme = ColorScheme.fromSeed(seedColor: surface, surface: surface);
    const app = ThemeData(
      brightness: Brightness.light,
      groupedListTheme: GroupedListThemeData(backgroundColor: component),
    );
    final local = ThemeData(
      brightness: Brightness.light,
      colorScheme: scheme,
      backgroundColor: background,
    );
    final clear = local.copyWith(
      groupedListTheme: const GroupedListThemeData(),
    );
    expect(clear, isNot(local));
    expect(
      app.copyWith(brightness: Brightness.dark).groupedListTheme,
      app.groupedListTheme,
    );

    for (final (platform, version) in [(1, 10), (2, 7)]) {
      final measure = _Measure();
      final (root, layout) = _mount(
        _CanvasFixture(app: app, local: local, scaffold: scaffold),
        measure,
        platform: platform,
        capability: version,
      );
      final viewport = _node(
        root,
        platform == 1 ? 'NativeGroupedList' : 'UIScrollView',
      );
      NativeNode canvas() => platform == 1
          ? root
                .materialise(root)
                .nodes
                .values
                .singleWhere(
                  (node) =>
                      node.viewType.value == 'UIView' &&
                      node.properties.containsKey('groupedListCanvas'),
                )
          : _node(root, 'UIScrollView');

      final canvasID = canvas().id;
      final colorProperty = platform == 1
          ? 'groupedListCanvas'
          : 'backgroundColor';
      expect(
        canvas().properties[colorProperty],
        const NativeValue.color(0x80667788),
      );
      if (platform == 1) {
        expect(
          viewport.properties['groupedListCanvas'],
          const NativeValue.bool(false),
        );
      }

      for (final (localPalette, page, expected) in [
        (clear, scaffold, const NativeValue.color(0xff334455)),
        (clear, const Color(0x80334455), const NativeValue.color(0)),
        (clear, null, const NativeValue.color(0xff223344)),
        (
          ThemeData(
            brightness: Brightness.light,
            groupedListTheme: const GroupedListThemeData(),
            colorScheme: scheme,
          ),
          null,
          const NativeValue.color(0xff112233),
        ),
        (
          const ThemeData(
            brightness: Brightness.light,
            groupedListTheme: GroupedListThemeData(),
          ),
          null,
          platform == 1 ? const NativeValue.bool(true) : null,
        ),
      ]) {
        _replace(
          root,
          layout,
          _CanvasFixture(app: app, local: localPalette, scaffold: page),
          measure,
          version,
        );
        expect(canvas().id, canvasID);
        expect(_node(root, viewport.viewType.value).id, viewport.id);
        expect(canvas().properties[colorProperty], expected);
      }
      if (platform == 1) {
        expect(
          _node(root, 'NativeGroupedList').properties,
          isNot(contains('groupedListCanvas')),
        );
      }
    }
  });

  test('older UIKit hosts keep their grouped defaults with a themed app', () {
    final (root, _) = _mount(
      const _CanvasFixture(
        app: ThemeData(
          brightness: Brightness.light,
          backgroundColor: Color(0xff112233),
        ),
        local: ThemeData(brightness: Brightness.light),
        scaffold: Color(0xff445566),
      ),
      _Measure(),
      platform: 1,
      capability: 9,
    );
    final canvas = root
        .materialise(root)
        .nodes
        .values
        .singleWhere(
          (node) => node.properties.containsKey('groupedListCanvas'),
        );
    expect(canvas.viewType.value, 'UIView');
    expect(
      canvas.properties['groupedListCanvas'],
      const NativeValue.bool(true),
    );
  });

  for (final (version, os, edgeInsets) in [
    (10, 27, true),
    (9, 27, true),
    (8, 27, false),
    (9, 18, false),
    (10, 18, false),
  ]) {
    test('grouped viewport follows standalone chrome on iOS $os v$version', () {
      final measure = _Measure();
      final (root, layout) = _mount(
        const _GroupedScaffoldFixture(),
        measure,
        platform: 1,
        capability: version,
        osMajorVersion: os,
      );
      final initial = _node(root, 'NativeGroupedList');
      final frame = edgeInsets
          ? const Rect.fromLTWH(0, 0, 300, 400)
          : Rect.fromLTWH(0, 0, 284, os >= 26 ? 326 : 302);
      expect(initial.frame, frame);
      expect(
        initial.properties['groupedListAutomaticInsets'],
        edgeInsets ? const NativeValue.bool(true) : null,
      );
      expect(
        initial.properties['contentPaddingTop'],
        const NativeValue.double(5),
      );
      expect(
        initial.properties['contentPaddingBottom'],
        NativeValue.double(edgeInsets ? 20 + 56 - 24 : 20),
      );

      _replace(
        root,
        layout,
        const _GroupedScaffoldFixture(primary: false),
        measure,
        version,
      );
      final cleared = _node(root, 'NativeGroupedList');
      expect(cleared.id, initial.id);
      expect(cleared.frame, Rect.fromLTWH(0, 0, 284, os >= 26 ? 326 : 302));
      expect(cleared.properties['groupedListAutomaticInsets'], isNull);
      expect(
        cleared.properties['contentPaddingBottom'],
        const NativeValue.double(20),
      );

      _replace(root, layout, const _GroupedScaffoldFixture(), measure, version);
      final restored = _node(root, 'NativeGroupedList');
      expect(restored.id, initial.id);
      expect(restored.frame, frame);
      expect(restored.properties, initial.properties);
    });
  }

  for (final (platform, capability) in [(1, 8), (2, 7)]) {
    test(
      'host $platform measures and mounts two independently keyed slots',
      () {
        final measure = _Measure();
        final (root, layout) = _mount(
          const _TwoTileSlots(leading: true),
          measure,
          platform: platform,
          capability: capability,
        );
        final initial = _node(root, 'NativeListTile');
        final [leading, trailing] = initial.children;
        final projected = root.materialise(root).nodes;
        expect(
          projected[leading]!.properties['listTileChildSlot'],
          const NativeValue.int(0),
        );
        expect(
          projected[trailing]!.properties['listTileChildSlot'],
          const NativeValue.int(1),
        );
        final both = _tileDescriptor(initial);
        expect(both[0], 5);
        expect(both.skip(13), [
          [25, 32],
          [45, 30],
          null,
        ]);
        expect(jsonDecode(measure.requests.last.configuration), both);

        _replace(
          root,
          layout,
          const _TwoTileSlots(leading: false),
          measure,
          capability,
        );
        final updated = _node(root, 'NativeListTile');
        expect(updated.children, [trailing]);
        expect(_tileDescriptor(updated).skip(13), [
          null,
          [45, 30],
          null,
        ]);
      },
    );
  }

  test('row style and list policy share the fitted descriptor', () {
    for (final (platform, capability) in [(1, 7), (2, 5)]) {
      final measure = _Measure();
      final controller = ScrollController();

      ListView fixture(bool styled) => ListView(
        controller: controller,
        ios: IOSListViewStyle(showsSeparators: !styled),

        children: [
          ListTile(
            key: const ValueKey('retained'),
            minTileHeight: styled ? 70 : null,
            minVerticalPadding: styled ? 7 : null,
            ios: styled
                ? const IOSListTileStyle(
                    titleTextRole: IOSTextStyle.headline,
                    subtitleSpacing: 0,
                  )
                : null,

            title: Text(
              'Contact',
              style: styled
                  ? const TextStyle(
                      color: Color(0xff102030),
                      fontWeight: FontWeight.w500,
                    )
                  : null,
            ),

            subtitle: const Text('Phone'),

            leading: const SizedBox(width: 56, height: 56),
          ),
        ],
      );

      final (root, layout) = _mount(
        fixture(true),
        measure,
        platform: platform,
        capability: capability,
      );
      final tile = _node(root, 'NativeListTile');
      final fields = _tileDescriptor(tile);
      expect(fields[0], 4);
      expect(fields[13], [56, 56]);
      expect(fields[14], [
        [0xff102030, null, 500, null, null],
        null,
        7,
        70,
        platform == 1,
        platform == 1,
        platform == 1 ? 0 : null,
      ]);
      expect(jsonDecode(measure.requests.last.configuration), fields);

      _replace(root, layout, fixture(false), measure, capability);
      final retained = _node(root, 'NativeListTile');
      expect(retained.id, tile.id);
      expect(_tileDescriptor(retained)[0], 3);
      expect(controller.hasClients, isTrue);
    }
  });

  test('older binaries keep default rows and reject explicit style', () {
    final measure = _Measure();
    expect(
      () => _mount(
        const ListTile(minTileHeight: 70, title: Text('Contact')),
        measure,
        platform: 1,
        capability: 6,
      ),
      throwsUnsupportedError,
    );
    expect(measure.requests, isEmpty);
  });

  test('grouped separator policy also reaches ordinary bands', () {
    final (root, _) = _mount(
      ListView(
        ios: const IOSListViewStyle(showsSeparators: false),

        children: const [
          ListTile(title: Text('Ordinary row')),

          Section(children: [ListTile(title: Text('Grouped row'))]),
        ],
      ),
      _Measure(),
      platform: 1,
      capability: 7,
    );
    final group = _node(root, 'NativeGroupedList');
    final descriptor = group.properties['groupedList'] as NativeStringValue;
    final envelope = jsonDecode(descriptor.value) as List<Object?>;
    expect(envelope.first, 2);
    expect(envelope.last, isTrue);
    final ordinary = _tileDescriptor(_node(root, 'NativeListTile'));
    expect(ordinary[14], [null, null, null, null, false, true, null]);
  });

  test('mixed iOS sections compose ordinary anchors with additive padding', () {
    final measure = _Measure();
    final controller = ScrollController();

    Widget fixture(double height) => ListView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(10, 20, 30, 40),

      children: [
        Container(
          key: const ValueKey('ordinary before'),
          height: height,
          color: const Color(0xff444444),
        ),

        const SizedBox(height: 20),

        const Section(
          key: ValueKey('profile'),

          children: [ListTile(title: Text('Title goes here'))],
        ),

        Container(
          key: const ValueKey('ordinary after'),
          height: 45,
          color: const Color(0xff333333),
        ),
      ],
    );

    final (root, layout) = _mount(
      fixture(42),
      measure,
      platform: 1,
      capability: 6,
    );
    final owner = _node(root, 'NativeGroupedList');
    final before = root.materialise(root);
    expect(owner.frame, const Rect.fromLTWH(10, 0, 260, 400));
    expect(owner.properties['contentPaddingTop'], const NativeValue.double(20));
    expect(
      owner.properties['contentPaddingBottom'],
      const NativeValue.double(40),
    );
    final [header, spacer, footer] = [
      for (final id in owner.children) before.nodes[id]!,
    ];
    expect(
      header.properties['groupedListContentSlot'],
      const NativeValue.int(0),
    );
    expect(
      footer.properties['groupedListContentSlot'],
      const NativeValue.int(1),
    );
    expect(header.frame, const Rect.fromLTWH(0, 0, 260, 42));
    expect(spacer.frame, const Rect.fromLTWH(0, 42, 260, 20));
    expect(footer.frame.top, 62);
    expect(footer.frame.height, 45);
    expect(controller.hasClients, isTrue);

    _replace(root, layout, fixture(58), measure, 6);
    final retained = _node(root, 'NativeGroupedList');
    final after = root.materialise(root);
    expect(retained.id, owner.id);
    expect(retained.children, owner.children);
    expect(after.nodes[header.id]!.frame.height, 58);
    expect(after.nodes[spacer.id]!.frame.top, 58);
    expect(after.nodes[footer.id]!.frame.top, 78);
    expect(after.nodes[header.id]!.children, header.children);
    expect(controller.hasClients, isTrue);
  });

  test('ordinary anchor and group identities survive moves between bands', () {
    final measure = _Measure();
    final (root, layout) = _mount(
      const _MovingGroupBand(0),
      measure,
      platform: 1,
      capability: 6,
    );
    final owner = _node(root, 'NativeGroupedList');
    final groups = _sections(owner).toList();
    final ordinary = root.materialise(root).nodes[owner.children.single]!;
    expect(
      ordinary.properties['groupedListContentSlot'],
      const NativeValue.int(0),
    );
    expect(groups.map((group) => group[1]), ['First', 'Empty', 'Last']);
    expect(groups[1][3], isEmpty);

    _replace(root, layout, const _MovingGroupBand(1), measure, 6);
    final middle = _node(root, 'NativeGroupedList');
    final sections = _sections(middle).toList();
    final synthetic = sections[1][0] as int;
    expect(synthetic, greaterThanOrEqualTo(0x80000000));
    expect(sections[1].skip(1), [null, null, const <Object>[]]);
    expect([sections[0], ...sections.skip(2)], groups);
    expect(middle.children.single, ordinary.id);
    expect(
      root
          .materialise(root)
          .nodes[ordinary.id]!
          .properties['groupedListContentSlot'],
      NativeValue.int(synthetic + 1),
    );

    _replace(root, layout, const _MovingGroupBand(2), measure, 6);
    final suffix = _node(root, 'NativeGroupedList');
    expect(suffix.id, owner.id);
    expect(_sections(suffix), groups);
    expect(suffix.children.single, ordinary.id);
    final retained = root.materialise(root).nodes[ordinary.id]!;
    expect(retained.children, ordinary.children);
    expect(
      retained.properties['groupedListContentSlot'],
      const NativeValue.int(1),
    );
  });

  test(
    'mixed Android declaration keeps its existing native group delegate',
    () {
      final measure = _Measure();
      final (root, _) = _mount(
        const _PaddedProfile(),
        measure,
        platform: 2,
        capability: 4,
      );
      final viewport = _node(root, 'UIScrollView');
      final grouped = _node(root, 'NativeListTile');
      expect(
        viewport.properties['groupedSectionList'],
        const NativeValue.bool(true),
      );
      expect(_tileDescriptor(grouped)[2], 1);
      expect(grouped.frame.left, 20);
      expect(grouped.frame.width, 260);
    },
  );

  test('Material grouped tile retains and refits its passive leading', () {
    final measure = _Measure();
    var hits = 0;

    final (root, layout) = _mount(
      _GroupedLeadingTile(extent: 56, onTap: () => hits++),
      measure,
      platform: 2,
      capability: 6,
    );
    final tile = _node(root, 'NativeListTile');
    final slot = tile.children.single;
    final descriptor = _tileDescriptor(tile);
    expect(descriptor.take(3), [3, 1, 1]);
    expect(descriptor.skip(13), [56, 56]);
    expect(jsonDecode(measure.requests.last.configuration), descriptor);
    _dispatch(root, tile.id, 'onTap', []);

    _replace(
      root,
      layout,
      _GroupedLeadingTile(extent: 42, onTap: () => hits += 2),
      measure,
      6,
    );
    final updated = _node(root, 'NativeListTile');
    final styled = _tileDescriptor(updated);
    expect(updated.id, tile.id);
    expect(updated.children, [slot]);
    expect(styled.take(3), [4, 1, 1]);
    expect(styled[13], [42, 42]);
    expect(jsonDecode(measure.requests.last.configuration), styled);
    expect(
      root.materialise(root).nodes[slot]!.frame,
      const Rect.fromLTWH(0, 0, 42, 42),
    );
    _dispatch(root, updated.id, 'onTap', []);
    expect(hits, 3);
  });

  test('old Material host gates composition before fitting a grouped row', () {
    final (root, _) = _mount(
      const _GroupedLeadingTile(),
      _Measure(),
      platform: 2,
      capability: 5,
    );
    expect(_tileDescriptor(_node(root, 'NativeListTile')).take(3), [1, 1, 1]);

    final unsupported = _Measure();
    expect(
      () => _mount(
        const _GroupedLeadingTile(extent: 56),
        unsupported,
        platform: 2,
        capability: 5,
      ),
      throwsUnsupportedError,
    );
    expect(unsupported.requests, isEmpty);
  });

  test(
    'shared UIKit demand retains disjoint old and cold destination rows',
    () {
      final measure = _Measure();
      final controller = ScrollController();
      final built = <int>[];

      Widget fixture(int count) => ListView.builder(
        controller: controller,
        itemCount: count,
        findChildIndexCallback: (key) => (key as ValueKey<int>).value,

        itemBuilder: (context, index) {
          built.add(index);
          return SizedBox(
            key: ValueKey(index),
            height: index.isEven ? 64 : 40,

            child: _WrappedTile(index),
          );
        },
      );

      final (root, layout) = _mount(
        fixture(1000),
        measure,
        platform: 1,
        capability: 5,
      );
      final native = _node(root, 'NativePlainList');
      final initial = _plainAnchors(root, native);
      expect(native.properties['plainListCount'], const NativeValue.int(1000));
      expect(initial.length, lessThan(20));
      expect(initial.keys.first, 0);

      _dispatch(root, native.id, 'groupedListScroll', [0, 50000]);
      controller.jumpTo(32000);
      expect(controller.offset, 32000);
      expect(
        (root.stagePendingMutations().single as ScrollToMutation).offset,
        32000,
      );
      root.acknowledgePendingMutations(snapshot: root.materialise(root));

      _indexedDemand(root, native.id, 0, [(0, 9)]);
      _indexedDemand(root, native.id, 1, [(600, 608)]);
      layout.flushLayout();
      final pending = _plainAnchors(root, _node(root, 'NativePlainList'));
      expect(pending.keys, [
        ...Iterable<int>.generate(9),
        for (var i = 600; i < 608; i++) i,
      ]);
      expect(pending[0], initial[0]);
      expect(built.where((index) => index > 20 && index < 600), isEmpty);
      expect(controller.offset, 32000);

      _indexedDemand(root, native.id, 0, [(600, 608)]);
      _indexedDemand(root, native.id, 1, []);
      _dispatch(root, native.id, 'groupedListScroll', [32000, 50100]);
      layout.flushLayout();
      final moved = _plainAnchors(root, _node(root, 'NativePlainList'));
      expect(moved[600], pending[600]);
      expect(moved[0], isNull);
      expect(controller.position.maxScrollExtent, 50100);

      _replace(root, layout, fixture(0), measure, 5);
      final empty = _node(root, 'NativePlainList');
      expect(empty.id, native.id);
      expect(empty.children, isEmpty);
      expect(controller.hasClients, isTrue);
    },
  );

  test('shared UIKit reorders retained anchors using the application keys', () {
    final measure = _Measure();
    final controller = ScrollController();

    Widget fixture(List<int> order) => ListView.builder(
      controller: controller,
      itemCount: order.length,
      findChildIndexCallback: (key) =>
          order.indexOf((key as ValueKey<int>).value),

      itemBuilder: (context, index) {
        return Container(
          key: ValueKey<int>(order[index]),
          height: 48 + order[index].toDouble(),
          color: const Color(0xff009688),
        );
      },
    );

    final (root, layout) = _mount(
      fixture(List<int>.generate(20, (index) => index)),
      measure,
      platform: 1,
      capability: 5,
    );
    final owner = _node(root, 'NativePlainList');
    _indexedDemand(root, owner.id, 0, [(0, 8)]);
    _dispatch(root, owner.id, 'groupedListScroll', [0, 800]);
    _dispatch(root, owner.id, 'groupedListScroll', [64, 800]);
    layout.flushLayout();
    final before = _plainAnchors(root, _node(root, 'NativePlainList'));

    final order = List<int>.generate(20, (index) => index);
    order.insert(1, order.removeAt(2));
    _replace(root, layout, fixture(order), measure, 5);

    final after = _plainAnchors(root, _node(root, 'NativePlainList'));
    expect(after[1], before[2]);
    expect(after[2], before[1]);
    expect(controller.offset, 64);
    expect(root.stagePendingMutations(), isEmpty);
  });

  test(
    'shared UIKit capability preserves alternate ordinary viewport options',
    () {
      for (final (capability, axis, extent, expected) in [
        (4, Axis.vertical, null, 'UIScrollView'),
        (5, Axis.horizontal, null, 'UIScrollView'),
        (5, Axis.vertical, 72.0, 'UIScrollView'),
        (5, Axis.vertical, null, 'NativePlainList'),
      ]) {
        final (root, _) = _mount(
          ListView(
            scrollDirection: axis,
            itemExtent: extent,

            children: [
              Container(width: 300, height: 72, color: const Color(0xff008080)),
            ],
          ),
          _Measure(),
          platform: 1,
          capability: capability,
        );
        expect(_node(root, expected).children, isNotEmpty);
      }
    },
  );

  for (final platform in [1, 2]) {
    test(
      'host $platform keeps an ordinary row and sizes its passive leading',
      () {
        final measure = _Measure();
        final (root, layout) = _mount(
          const ListTile(title: Text('Member')),
          measure,
          platform: platform,
          capability: 4,
        );
        final before = _node(root, 'NativeListTile');
        expect(_tileDescriptor(before), [
          1,
          1,
          0,
          'Member',
          null,
          null,
          null,
          null,
          null,
          null,
          false,
          true,
          false,
        ]);

        _replace(
          root,
          layout,
          const ListTile(title: Text('Member'), leading: _FixtureAvatar(60)),
          measure,
          4,
        );
        final composed = _node(root, 'NativeListTile');
        expect(composed.id, before.id);
        expect(_tileDescriptor(composed).first, 3);
        expect(_tileDescriptor(composed).sublist(13), [60, 60]);
        expect(
          measure.requests.last.configuration,
          (composed.properties['listTile'] as NativeStringValue).value,
        );
        final slot = root.materialise(root).nodes[composed.children.single]!;
        expect(slot.frame, const Rect.fromLTWH(0, 0, 60, 60));

        _replace(
          root,
          layout,
          const ListTile(title: Text('New name'), leading: _FixtureAvatar(42)),
          measure,
          4,
        );
        final resized = _node(root, 'NativeListTile');
        expect(resized.id, before.id);
        expect(resized.children, [slot.id]);
        expect(_tileDescriptor(resized).sublist(13), [42, 42]);

        _replace(
          root,
          layout,
          const ListTile(title: Text('Member')),
          measure,
          4,
        );
        final cleared = _node(root, 'NativeListTile');
        expect(cleared.id, before.id);
        expect(cleared.children, isEmpty);
        expect(_tileDescriptor(cleared).first, 1);
      },
    );

    test(
      'host $platform builds wrapped tile rows lazily in the ordinary list',
      () {
        var built = 0;
        final measure = _Measure();
        final (root, _) = _mount(
          MediaQuery(
            data: const MediaQueryData(),

            child: ListView.builder(
              itemCount: 100,

              itemBuilder: (context, index) {
                expect(ListTile.isStandaloneSupported(context), isTrue);
                built++;
                return SafeArea(
                  top: false,
                  bottom: false,

                  child: _WrappedTile(index),
                );
              },
            ),
          ),
          measure,
          platform: platform,
          capability: 4,
        );
        final nodes = root.materialise(root).nodes.values;
        final tiles = nodes.where(
          (node) => node.viewType.value == 'NativeListTile',
        );
        expect(built, inExclusiveRange(0, 100));
        expect(_tileDescriptor(tiles.first).sublist(13), [60, 60]);
        expect(
          nodes.where((node) => node.viewType.value == 'UIScrollView'),
          hasLength(1),
        );
        expect(
          nodes.where((node) => node.viewType.value == 'NativeGroupedList'),
          isEmpty,
        );
      },
    );
  }

  test('older native hosts reject ordinary ListTile before fitting', () {
    for (final (platform, capability) in [(1, 3), (2, 2)]) {
      final measure = _Measure();
      expect(
        () => _mount(
          const ListTile(title: Text('Ordinary')),
          measure,
          platform: platform,
          capability: capability,
        ),
        throwsUnsupportedError,
      );
      expect(measure.requests, isEmpty);
    }
  });

  test(
    'passive leading admission preserves existing interaction ownership',
    () {
      final measure = _Measure();
      expect(
        () => _mount(
          ListTile(
            title: const Text('Member'),

            leading: TextButton(
              onPressed: () {},

              child: const Text('Other action'),
            ),
          ),
          measure,
          platform: 1,
          capability: 4,
        ),
        throwsUnsupportedError,
      );
      expect(measure.requests, isEmpty);
    },
  );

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

class _MovingGroupBand extends StatelessWidget {
  const _MovingGroupBand(this.placement);

  final int placement;

  @override
  Widget build(BuildContext context) {
    const ordinary = Text('Retained control', key: ValueKey('control'));

    return ListView(
      children: [
        if (placement == 0) ordinary,

        const Section(
          key: ValueKey('first'),

          header: Text('First'),

          children: [ListTile(title: Text('First row'))],
        ),

        if (placement == 1) ordinary,

        const Section(
          key: ValueKey('empty'),

          header: Text('Empty'),

          children: [],
        ),

        const Section(
          key: ValueKey('last'),

          header: Text('Last'),

          children: [ListTile(title: Text('Last row'))],
        ),

        if (placement == 2) ordinary,
      ],
    );
  }
}

Map<int, NativeNodeId> _plainAnchors(
  NativeControlRootElement root,
  NativeNode viewport,
) {
  final snapshot = root.materialise(root);
  return {
    for (final id in viewport.children)
      (snapshot.nodes[id]!.properties['plainListIndex'] as NativeIntValue)
              .value:
          id,
  };
}

void _indexedDemand(
  NativeControlRootElement root,
  NativeNodeId id,
  int reason,
  List<(int, int)> ranges,
) {
  final data = ByteData(4 + ranges.length * 8);
  data.setUint8(0, 1);
  data.setUint8(1, reason);
  data.setUint16(2, ranges.length, Endian.little);
  for (final (index, (start, end)) in ranges.indexed) {
    data.setUint32(4 + 8 * index, start, Endian.little);
    data.setUint32(8 + 8 * index, end, Endian.little);
  }
  root.dispatchEvent(
    NativeEventDescriptor(nodeId: id, eventType: 'plainListDemand'),
    data.buffer.asUint8List(),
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
  MeasurementResult measureSymbol(SystemSymbolMeasurementRequest request) =>
      const MeasurementResult(size: Size(24, 24));

  @override
  MeasurementResult measureButton(ConfiguredButtonMeasurementRequest request) =>
      const MeasurementResult(size: Size(44, 44));

  @override
  double measureNavigationBar({
    required double width,
    required double maxHeight,
    required String configuration,
  }) => 56;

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
  int? osMajorVersion,
}) {
  final root = _config(child, service, capability).createElement()
    ..assignScheduler(DeterministicScheduler());
  root.updateMeasurementContext(
    ConfiguredButtonMeasurementContext(
      platform: platform,
      osMajorVersion: osMajorVersion,
      osMinorVersion: osMajorVersion == null ? null : 0,
      osPatchVersion: osMajorVersion == null ? null : 0,
      mappingVersion: platform == 2 ? 3 : 9,
      nativeThemeVersion: 1,
      nativeButtonTypographyVersion: 1,
      nativeButtonIconMetricsVersion: 1,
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

class _GroupedScaffoldFixture extends StatelessWidget {
  const _GroupedScaffoldFixture({this.primary});

  final bool? primary;

  @override
  Widget build(BuildContext context) {
    const insets = EdgeInsets.fromLTRB(7, 18, 9, 24);
    return MediaQuery(
      data: const MediaQueryData(
        size: Size(300, 400),
        viewPadding: insets,
        padding: insets,
      ),

      child: Scaffold(
        body: Scaffold(
          body: ListView(
            primary: primary,
            padding: const EdgeInsets.only(top: 5, bottom: 20),

            children: const [
              SizedBox(height: 40),

              Section(children: [ListTile(title: Text('Profile'))]),
            ],
          ),
        ),

        bottomNavigationBar: NavigationBar(
          destinations: const [
            NavigationDestination(
              icon: Icon.adaptive(
                material: Icons.home,
                sfSymbol: SFSymbols.house,
              ),
              label: 'Home',
            ),

            NavigationDestination(
              icon: Icon.adaptive(
                material: Icons.star,
                sfSymbol: SFSymbols.star,
              ),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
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

List<Object?> _tileDescriptor(NativeNode node) =>
    jsonDecode((node.properties['listTile'] as NativeStringValue).value)
        as List<Object?>;

class _FixtureAvatar extends StatelessWidget {
  const _FixtureAvatar(this.extent);

  final double extent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: extent,
      height: extent,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: Color(0xFF009688),
      ),
    );
  }
}

class _CanvasFixture extends StatelessWidget {
  const _CanvasFixture({
    required this.app,
    required this.local,
    required this.scaffold,
  });

  final ThemeData app;
  final ThemeData local;
  final Color? scaffold;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: app,

      child: Scaffold(
        backgroundColor: scaffold,

        body: Theme(
          data: local,

          child: ListView(
            children: const [
              Section(children: [ListTile(title: Text('Member'))]),
            ],
          ),
        ),
      ),
    );
  }
}

class _TwoTileSlots extends StatelessWidget {
  const _TwoTileSlots({required this.leading});

  final bool leading;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: const Text('Contact'),

      leading: leading ? const SizedBox(width: 25, height: 32) : null,

      trailing: const SizedBox(width: 45, height: 30),
    );
  }
}

class _GroupedLeadingTile extends StatelessWidget {
  const _GroupedLeadingTile({this.extent, this.onTap});

  final double? extent;
  final void Function()? onTap;

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        Section(
          children: [
            ListTile(
              key: const ValueKey('retained tile'),
              onTap: onTap,
              minTileHeight: extent == 42 ? 70 : null,

              title: const Text('Member'),

              leading: extent == null ? null : _FixtureAvatar(extent!),
            ),
          ],
        ),
      ],
    );
  }
}

class _WrappedTile extends StatelessWidget {
  const _WrappedTile(this.index);

  final int index;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text('Member $index'),

      leading: const _FixtureAvatar(60),
    );
  }
}

class _PaddedProfile extends StatelessWidget {
  const _PaddedProfile();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),

      children: [
        const SizedBox(height: 48),

        const SizedBox(height: 20),

        const Section(children: [ListTile(title: Text('Title goes here'))]),
      ],
    );
  }
}

class _TileIconThemeFixture extends StatelessWidget {
  const _TileIconThemeFixture({
    required this.grouped,
    this.foreground,
    this.themed = false,
    this.explicit,
  });

  final bool grouped;
  final Color? foreground;
  final bool themed;
  final Color? explicit;

  @override
  Widget build(BuildContext context) {
    final foreground = this.foreground;
    final tile = ListTile(
      key: const ValueKey('member'),

      title: const Text('Member'),

      leading: Icon.adaptive(
        material: Icons.notifications,
        sfSymbol: SFSymbols.bell,
        color: explicit,
      ),

      trailing: IconButton(
        onPressed: () {},

        icon: const Icon.adaptive(
          material: Icons.info,
          sfSymbol: SFSymbols.infoCircle,
          semanticLabel: 'Info',
        ),
      ),
    );
    return Theme(
      data: ThemeData(
        brightness: Brightness.light,
        colorScheme: foreground == null
            ? null
            : ColorScheme.fromSeed(
                seedColor: foreground,
                onSurface: foreground,
              ),
      ),

      child: IconButtonTheme(
        data: IconButtonThemeData(
          style: themed
              ? const ButtonStyle(
                  foregroundColor: WidgetStatePropertyAll(Color(0xffa02ad0)),
                )
              : null,
        ),

        child: grouped
            ? ListView(
                children: [
                  Section(children: [tile]),
                ],
              )
            : tile,
      ),
    );
  }
}
