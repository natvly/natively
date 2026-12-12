import 'dart:convert';
import 'dart:io';

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

class _Body extends StatefulWidget {
  const _Body(this.observed);

  final List<MediaQueryData> observed;

  @override
  State<_Body> createState() => _BodyState();
}

class _BodyState extends State<_Body> {
  @override
  Widget build(BuildContext context) {
    widget.observed.add(MediaQuery.of(context));
    return const DecoratedBox(decoration: BoxDecoration());
  }
}

class _Configuration extends StatelessWidget {
  const _Configuration({
    required this.height,
    required this.extended,
    required this.body,
  });

  final double height;
  final bool extended;
  final Widget body;

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: const MediaQueryData(padding: EdgeInsets.only(top: 24)),
    child: Scaffold(
      extendBodyBehindAppBar: extended,
      appBar: SizedBox(
        height: height,
        child: const DecoratedBox(decoration: BoxDecoration()),
      ),
      body: body,
    ),
  );
}

class _Transport implements MutationConsumer {
  final List<MutationBatch> batches = [];

  @override
  void consume(MutationBatch batch) => batches.add(batch);
}

class _KeyboardConfiguration extends StatelessWidget {
  const _KeyboardConfiguration({required this.inset, this.resize = true});

  final double inset;
  final bool resize;

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: MediaQueryData(viewInsets: EdgeInsets.only(bottom: inset)),
    child: Scaffold(
      resizeToAvoidBottomInset: resize,
      appBar: const SizedBox(height: 80),
      bottomNavigationBar: const SizedBox(height: 48),
      body: const _RetainedMediaBody(),
    ),
  );
}

class _RetainedMediaBody extends StatefulWidget {
  const _RetainedMediaBody();

  static final media = <MediaQueryData>[];
  static State? latest;

  @override
  State<_RetainedMediaBody> createState() => _RetainedMediaBodyState();
}

class _RetainedMediaBodyState extends State<_RetainedMediaBody> {
  @override
  Widget build(BuildContext context) {
    _RetainedMediaBody.latest = this;
    _RetainedMediaBody.media.add(MediaQuery.of(context));
    return const DecoratedBox(decoration: BoxDecoration());
  }
}

class _Harness {
  _Harness(Widget configuration, Size size) {
    engine = NativelyEngine(layoutOwner: owner, consumer: transport);
    root = NativeControlRoot(child: configuration).createElement()
      ..assignScheduler(engine.dirtyQueue)
      ..mount(null, null);
    engine.rootElement = root;
    engine.materializer = DelegateNativeTreeMaterializer((element) {
      observe?.call();
      return root.materialise(element);
    });
    owner.rootNode = root.layoutNode;
    owner.stageRootConstraints(BoxConstraints.tight(size));
  }

  final owner = LayoutOwner();
  final transport = _Transport();
  late final NativelyEngine engine;
  late final NativeControlRootElement root;
  void Function()? observe;

  void update(Widget configuration) =>
      root.update(NativeControlRoot(child: configuration));

  void dispose() {
    owner.rootNode = null;
    root.deactivate();
    root.unmount();
  }
}

void main() {
  test(
    'const body keeps State/media/native identity across keyboard and resize',
    () {
      _RetainedMediaBody.media.clear();
      final harness = _Harness(
        const _KeyboardConfiguration(inset: 0),
        const Size(400, 800),
      );
      addTearDown(harness.dispose);
      harness.engine.flush();
      final ids = harness.engine.committedSnapshot.nodes.keys.toList();
      final state = _RetainedMediaBody.latest;
      // Independent endpoints for hidden, keyboard, resize-false and restoration.
      for (final c in [
        (const _KeyboardConfiguration(inset: 300), 420.0, 0.0),
        (const _KeyboardConfiguration(inset: 300, resize: false), 672.0, 300.0),
        (const _KeyboardConfiguration(inset: 0), 672.0, 0.0),
        (const _KeyboardConfiguration(inset: 900), 0.0, 0.0),
      ]) {
        final before = harness.transport.batches.length;
        harness.update(c.$1);
        harness.observe = () =>
            expect(_RetainedMediaBody.media.last.viewInsets.bottom, c.$3);
        final batch = harness.engine.flush();
        expect(
          harness.engine.committedSnapshot.nodes.values.last.frame.height,
          c.$2,
        );
        expect(_RetainedMediaBody.latest, same(state));
        expect(harness.engine.committedSnapshot.nodes.keys, ids);
        expect(batch.mutations.whereType<CreateNodeMutation>(), isEmpty);
        expect(batch.mutations.whereType<DeleteNodeMutation>(), isEmpty);
        // Returning from resize-false keeps the same native rectangle: inherited
        // media still completes before materialisation, without an empty commit.
        expect(
          harness.transport.batches,
          hasLength(before + (c.$1.inset == 0 ? 0 : 1)),
        );
      }
    },
  );

  // Independent revised keyboard-policy values: H, Ptop, Pbottom, Vtop,
  // Vbottom, Ibottom, resize, full slot height, T, D, extended body height,
  // residual Vtop/Vbottom/Ibottom.
  final cases = [
    (
      'none',
      800.0,
      24.0,
      20.0,
      24.0,
      20.0,
      0.0,
      true,
      800.0,
      80.0,
      48.0,
      752.0,
      0.0,
      0.0,
      0.0,
    ),
    (
      'small IME',
      800.0,
      24.0,
      10.0,
      24.0,
      20.0,
      10.0,
      true,
      800.0,
      80.0,
      48.0,
      752.0,
      0.0,
      0.0,
      0.0,
    ),
    (
      'equal IME',
      800.0,
      24.0,
      0.0,
      24.0,
      20.0,
      20.0,
      true,
      800.0,
      80.0,
      48.0,
      752.0,
      0.0,
      0.0,
      0.0,
    ),
    (
      'large IME',
      800.0,
      24.0,
      0.0,
      24.0,
      20.0,
      300.0,
      true,
      800.0,
      80.0,
      48.0,
      500.0,
      0.0,
      0.0,
      0.0,
    ),
    (
      'independent override',
      800.0,
      10.0,
      20.0,
      40.0,
      20.0,
      0.0,
      true,
      800.0,
      66.0,
      48.0,
      752.0,
      30.0,
      0.0,
      0.0,
    ),
    (
      'safe consumed',
      756.0,
      0.0,
      0.0,
      0.0,
      0.0,
      0.0,
      true,
      756.0,
      56.0,
      48.0,
      708.0,
      0.0,
      0.0,
      0.0,
    ),
    (
      'IME consumed',
      500.0,
      24.0,
      0.0,
      24.0,
      0.0,
      0.0,
      true,
      500.0,
      80.0,
      48.0,
      452.0,
      0.0,
      0.0,
      0.0,
    ),
    (
      'smaller route',
      420.0,
      0.0,
      12.0,
      0.0,
      12.0,
      90.0,
      true,
      420.0,
      56.0,
      48.0,
      330.0,
      0.0,
      0.0,
      0.0,
    ),
    (
      'resize off',
      800.0,
      24.0,
      0.0,
      24.0,
      20.0,
      300.0,
      false,
      800.0,
      80.0,
      48.0,
      752.0,
      0.0,
      20.0,
      300.0,
    ),
  ];

  for (final c in cases) {
    test('extended rectangles and residual media: ${c.$1}', () {
      final observed = <MediaQueryData>[];
      final width = c.$1 == 'smaller route' ? 320.0 : 400.0;
      final harness = _Harness(
        MediaQuery(
          data: MediaQueryData(
            size: const Size(999, 999),
            padding: EdgeInsets.fromLTRB(3, c.$3, 4, c.$4),
            viewPadding: EdgeInsets.fromLTRB(3, c.$5, 4, c.$6),
            viewInsets: EdgeInsets.only(bottom: c.$7),
            platformBrightness: Brightness.dark,
            highContrast: true,
            disableAnimations: true,
          ),
          child: Scaffold(
            extendBodyBehindAppBar: true,
            resizeToAvoidBottomInset: c.$8,
            appBar: const SizedBox(
              height: 56,
              child: DecoratedBox(decoration: BoxDecoration()),
            ),
            bottomNavigationBar: const SizedBox(
              height: 48,
              child: DecoratedBox(decoration: BoxDecoration()),
            ),
            body: _Body(observed),
          ),
        ),
        Size(width, c.$2),
      );
      addTearDown(harness.dispose);
      harness.observe = () => expect(observed.last.padding.top, c.$10);
      harness.engine.flush();
      final snapshot = harness.engine.committedSnapshot;
      final boxes = snapshot[const NativeNodeId(1)]!.children
          .map((id) => snapshot[id]!)
          .toList();
      expect(boxes[0].frame, Rect.fromLTWH(0, 0, width, c.$12));
      expect(boxes[1].frame, Rect.fromLTWH(3, c.$3, width - 7, 56));
      expect(boxes[2].frame, Rect.fromLTWH(0, c.$9 - c.$11, width, 48));
      final media = observed.single;
      expect(media.padding, EdgeInsets.fromLTRB(3, c.$10, 4, 0));
      expect(media.viewPadding, EdgeInsets.fromLTRB(3, c.$13, 4, c.$14));
      expect(media.viewInsets.bottom, c.$15);
      expect(media.size, const Size(999, 999));
      expect(media.platformBrightness, Brightness.dark);
      expect(media.highContrast, isTrue);
      expect(media.disableAnimations, isTrue);
      expect(harness.transport.batches, hasLength(1));
    });
  }

  test('retained identical body receives current height before one commit', () {
    final observed = <MediaQueryData>[];
    final body = _Body(observed);
    final harness = _Harness(
      _Configuration(height: 56, extended: true, body: body),
      const Size(400, 800),
    );
    addTearDown(harness.dispose);
    harness.engine.flush();
    final ids = harness.engine.committedSnapshot.nodes.keys.toList();
    harness.update(_Configuration(height: 80, extended: true, body: body));
    harness.observe = () => expect(observed.last.padding.top, 104);
    final batch = harness.engine.flush();
    expect(observed.map((m) => m.padding.top), [80, 104]);
    expect(harness.engine.committedSnapshot.nodes.keys, ids);
    expect(batch.mutations.whereType<CreateNodeMutation>(), isEmpty);
    expect(batch.mutations.whereType<DeleteNodeMutation>(), isEmpty);
    expect(harness.transport.batches, hasLength(2));
    harness.update(_Configuration(height: 80, extended: false, body: body));
    harness.observe = () => expect(observed.last.padding.top, 0);
    harness.engine.flush();
    expect(
      harness.engine.committedSnapshot[ids.last]!.frame,
      const Rect.fromLTWH(0, 104, 400, 696),
    );
  });
  test('pinned Flutter false/true top extension oracle', () {
    const relative =
        'tool/flutter_scaffold_oracle/fixtures/body_extension.json';
    final file = [
      File(relative),
      File('../../$relative'),
    ].firstWhere((f) => f.existsSync());
    final fixture = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    final oracle = fixture['oracle']! as Map<String, Object?>;
    expect(oracle['flutter_version'], '3.47.2');
    expect(oracle['dart_version'], '3.13.2');
    for (final item in fixture['cases']! as List<Object?>) {
      final c = item! as Map<String, Object?>;
      final observed = <MediaQueryData>[];
      final harness = _Harness(
        MediaQuery(
          data: const MediaQueryData(
            padding: EdgeInsets.only(top: 24),
            viewPadding: EdgeInsets.only(top: 24),
          ),
          child: Scaffold(
            extendBodyBehindAppBar: c['extended'] as bool,
            appBar: c['bar'] as bool ? const SizedBox(height: 56) : null,
            body: _Body(observed),
          ),
        ),
        const Size(400, 800),
      );
      try {
        harness.engine.flush();
        final r = harness.engine.committedSnapshot.nodes.values.last.frame;
        expect([r.left, r.top, r.width, r.height], c['body']);
        expect(observed.single.padding.top, c['paddingTop']);
      } finally {
        harness.dispose();
      }
    }
  });

  for (final extended in [false, true]) {
    test('no media uses geometry only / extended=$extended', () {
      final harness = _Harness(
        Scaffold(
          extendBodyBehindAppBar: extended,
          appBar: const SizedBox(height: 56),
          body: const DecoratedBox(decoration: BoxDecoration()),
        ),
        const Size(400, 800),
      );
      addTearDown(harness.dispose);
      harness.engine.flush();
      expect(
        harness.engine.committedSnapshot.nodes.values.last.frame,
        extended
            ? const Rect.fromLTWH(0, 0, 400, 800)
            : const Rect.fromLTWH(0, 56, 400, 744),
      );
    });
  }

  test('null body preserves measured bars and one publication', () {
    final harness = _Harness(
      const Scaffold(
        extendBodyBehindAppBar: true,
        appBar: SizedBox(
          height: 56,
          child: DecoratedBox(decoration: BoxDecoration()),
        ),
      ),
      const Size(400, 800),
    );
    addTearDown(harness.dispose);
    harness.engine.flush();
    expect(
      harness.engine.committedSnapshot.nodes.values.last.frame,
      const Rect.fromLTWH(0, 0, 400, 56),
    );
    expect(harness.transport.batches, hasLength(1));
  });

  test('explicit body SafeArea avoids measured overlay once', () {
    final harness = _Harness(
      const MediaQuery(
        data: MediaQueryData(padding: EdgeInsets.only(top: 24, bottom: 20)),
        child: Scaffold(
          extendBodyBehindAppBar: true,
          appBar: SizedBox(height: 56),
          bottomNavigationBar: SizedBox(height: 48),
          body: SafeArea(child: DecoratedBox(decoration: BoxDecoration())),
        ),
      ),
      const Size(400, 800),
    );
    addTearDown(harness.dispose);
    harness.engine.flush();
    expect(
      harness.engine.committedSnapshot.nodes.values.last.frame,
      const Rect.fromLTWH(0, 80, 400, 672),
    );
  });

  for (final explicit in [false, true]) {
    test('extended ListView automatic/explicit padding: $explicit', () {
      final controller = ScrollController();
      final harness = _Harness(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(padding: EdgeInsets.only(top: 24)),
            child: Scaffold(
              extendBodyBehindAppBar: true,
              appBar: const SizedBox(height: 56),
              body: ListView(
                controller: controller,
                itemExtent: 100,
                padding: explicit ? const EdgeInsets.all(8) : null,
                children: const [
                  SizedBox(height: 100),
                  SizedBox(height: 100),
                  SizedBox(height: 100),
                  SizedBox(height: 100),
                  SizedBox(height: 100),
                  SizedBox(height: 100),
                  SizedBox(height: 100),
                  SizedBox(height: 100),
                  SizedBox(height: 100),
                  SizedBox(height: 100),
                ],
              ),
            ),
          ),
        ),
        const Size(400, 800),
      );
      addTearDown(() {
        harness.dispose();
        controller.dispose();
      });
      harness.engine.flush();
      // Ten fixed items plus independent padding, minus full extended viewport.
      expect(controller.position.maxScrollExtent, explicit ? 216 : 280);
    });
  }
}
