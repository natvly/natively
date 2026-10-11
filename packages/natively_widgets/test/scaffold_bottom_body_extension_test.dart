import 'dart:convert';
import 'dart:io';

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

class _Probe extends StatelessWidget {
  const _Probe(this.observed);

  final List<MediaQueryData?> observed;

  @override
  Widget build(BuildContext context) {
    observed.add(MediaQuery.maybeOf(context));
    return const DecoratedBox(decoration: BoxDecoration());
  }
}

class _Configuration extends StatelessWidget {
  const _Configuration({
    required this.body,
    required this.action,
    this.media,
    this.extend = true,
    this.topExtend = false,
    this.resize = true,
    this.bottom = 48,
    this.safeBar = false,
    this.direction = TextDirection.ltr,
  });

  final Widget body;
  final Widget action;
  final MediaQueryData? media;
  final bool extend;
  final bool topExtend;
  final bool resize;
  static const double top = 56;
  final double? bottom;
  final bool safeBar;
  final TextDirection direction;

  @override
  Widget build(BuildContext context) {
    Widget? bar = bottom == null
        ? null
        : SizedBox(
            height: bottom,
            child: const DecoratedBox(decoration: BoxDecoration()),
          );
    if (safeBar) bar = SafeArea(top: false, child: bar!);
    Widget content = Directionality(
      textDirection: direction,
      child: Scaffold(
        extendBody: extend,
        extendBodyBehindAppBar: topExtend,
        resizeToAvoidBottomInset: resize,
        appBar: const SizedBox(
          height: top,
          child: DecoratedBox(decoration: BoxDecoration()),
        ),
        bottomNavigationBar: bar,
        body: body,
        floatingActionButton: SizedBox(width: 40, height: 40, child: action),
      ),
    );
    if (media != null) content = MediaQuery(data: media!, child: content);
    return content;
  }
}

class _Transport implements MutationConsumer {
  final batches = <MutationBatch>[];

  @override
  void consume(MutationBatch batch) => batches.add(batch);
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

  List<Rect> get frames {
    final snapshot = engine.committedSnapshot;
    return snapshot[const NativeNodeId(1)]!.children
        .map((id) => snapshot[id]!.frame)
        .toList();
  }

  void dispose() {
    owner.rootNode = null;
    root.deactivate();
    root.unmount();
  }
}

class _RetainedBody extends StatefulWidget {
  const _RetainedBody();

  static State? latest;
  static final padding = <double>[];
  static int brightnessBuilds = 0;

  @override
  State<_RetainedBody> createState() => _RetainedBodyState();
}

class _RetainedBodyState extends State<_RetainedBody> {
  @override
  Widget build(BuildContext context) {
    _RetainedBody.latest = this;
    return const Stack(
      fit: StackFit.expand,
      children: [_PaddingConsumer(), _BrightnessConsumer()],
    );
  }
}

class _PaddingConsumer extends StatelessWidget {
  const _PaddingConsumer();

  @override
  Widget build(BuildContext context) {
    _RetainedBody.padding.add(MediaQuery.paddingOf(context).bottom);
    return const DecoratedBox(decoration: BoxDecoration());
  }
}

class _BrightnessConsumer extends StatelessWidget {
  const _BrightnessConsumer();

  @override
  Widget build(BuildContext context) {
    MediaQuery.platformBrightnessOf(context);
    _RetainedBody.brightnessBuilds++;
    return const DecoratedBox(decoration: BoxDecoration());
  }
}

// Independent Section 5 fixtures: ambient bottom P/V/I, local H/top P,
// body Y/end, body bottom P/V/I and action bottom; no expected layout algorithm.
const _cases = [
  ('default', 20.0, 20.0, 0.0, 800.0, 24.0, 80.0, 752.0, 0.0, 0.0, 0.0, 736.0),
  ('hidden', 20.0, 20.0, 0.0, 800.0, 24.0, 80.0, 800.0, 48.0, 0.0, 0.0, 736.0),
  ('both', 20.0, 20.0, 0.0, 800.0, 24.0, 0.0, 800.0, 48.0, 0.0, 0.0, 736.0),
  ('small', 10.0, 20.0, 10.0, 800.0, 24.0, 80.0, 800.0, 48.0, 0.0, 0.0, 736.0),
  (
    'viewPadding equal',
    0.0,
    20.0,
    20.0,
    800.0,
    24.0,
    80.0,
    800.0,
    48.0,
    0.0,
    0.0,
    736.0,
  ),
  (
    'bar equal',
    0.0,
    20.0,
    48.0,
    800.0,
    24.0,
    80.0,
    800.0,
    48.0,
    0.0,
    0.0,
    736.0,
  ),
  ('tall', 0.0, 20.0, 300.0, 800.0, 24.0, 80.0, 500.0, 0.0, 0.0, 0.0, 484.0),
  (
    'both tall',
    0.0,
    20.0,
    300.0,
    800.0,
    24.0,
    0.0,
    500.0,
    0.0,
    0.0,
    0.0,
    484.0,
  ),
  (
    'resize false',
    0.0,
    20.0,
    300.0,
    800.0,
    24.0,
    80.0,
    800.0,
    48.0,
    20.0,
    300.0,
    736.0,
  ),
  (
    'safe consumed',
    0.0,
    0.0,
    0.0,
    756.0,
    0.0,
    56.0,
    756.0,
    48.0,
    0.0,
    0.0,
    692.0,
  ),
  (
    'keyboard consumed',
    0.0,
    0.0,
    0.0,
    500.0,
    24.0,
    80.0,
    500.0,
    48.0,
    0.0,
    0.0,
    436.0,
  ),
  (
    'override P',
    70.0,
    20.0,
    10.0,
    800.0,
    24.0,
    80.0,
    800.0,
    48.0,
    0.0,
    0.0,
    736.0,
  ),
  (
    'override V',
    7.0,
    40.0,
    10.0,
    800.0,
    24.0,
    80.0,
    800.0,
    48.0,
    23.0,
    0.0,
    736.0,
  ),
  (
    'null bar',
    20.0,
    20.0,
    0.0,
    800.0,
    24.0,
    80.0,
    800.0,
    20.0,
    20.0,
    0.0,
    764.0,
  ),
  ('zero bar', 20.0, 20.0, 0.0, 800.0, 24.0, 80.0, 800.0, 0.0, 0.0, 0.0, 784.0),
  (
    'zero residual V',
    0.0,
    20.0,
    0.0,
    800.0,
    24.0,
    80.0,
    800.0,
    0.0,
    20.0,
    0.0,
    784.0,
  ),
  (
    'safe bar',
    20.0,
    20.0,
    0.0,
    800.0,
    24.0,
    80.0,
    800.0,
    68.0,
    0.0,
    0.0,
    716.0,
  ),
  (
    'safe bar resize false',
    0.0,
    20.0,
    300.0,
    800.0,
    24.0,
    80.0,
    800.0,
    68.0,
    20.0,
    300.0,
    716.0,
  ),
  ('no media', 0.0, 0.0, 0.0, 800.0, 0.0, 56.0, 800.0, 0.0, 0.0, 0.0, 736.0),
  ('sheet', 12.0, 12.0, 0.0, 420.0, 0.0, 56.0, 420.0, 48.0, 0.0, 0.0, 356.0),
  (
    'sheet both',
    12.0,
    12.0,
    0.0,
    420.0,
    0.0,
    0.0,
    420.0,
    48.0,
    0.0,
    0.0,
    356.0,
  ),
  (
    'sheet tall',
    0.0,
    12.0,
    180.0,
    420.0,
    0.0,
    56.0,
    240.0,
    0.0,
    0.0,
    0.0,
    224.0,
  ),
  (
    'sheet both tall',
    0.0,
    12.0,
    180.0,
    420.0,
    0.0,
    0.0,
    240.0,
    0.0,
    0.0,
    0.0,
    224.0,
  ),
  (
    'sheet resize false',
    0.0,
    12.0,
    180.0,
    420.0,
    0.0,
    56.0,
    420.0,
    48.0,
    12.0,
    180.0,
    356.0,
  ),
];

void main() {
  test(
    'public default remains false',
    () => expect(const Scaffold().extendBody, isFalse),
  );

  for (final c in _cases) {
    test('independent geometry and media: ${c.$1}', () {
      final bodyMedia = <MediaQueryData?>[];
      final actionMedia = <MediaQueryData?>[];
      final both = c.$1.startsWith('both') || c.$1.contains('sheet both');
      final resize = !c.$1.contains('resize false');
      final safeBar = c.$1.startsWith('safe bar');
      final width = c.$1.startsWith('sheet') ? 320.0 : 400.0;
      final harness = _Harness(
        _Configuration(
          body: _Probe(bodyMedia),
          action: _Probe(actionMedia),
          extend: c.$1 != 'default',
          topExtend: both,
          resize: resize,
          bottom: c.$1 == 'null bar'
              ? null
              : c.$1.startsWith('zero')
              ? 0
              : 48,
          safeBar: safeBar,
          media: c.$1 == 'no media'
              ? null
              : MediaQueryData(
                  size: const Size(999, 999),
                  padding: EdgeInsets.fromLTRB(4, c.$6, 8, c.$2),
                  viewPadding: EdgeInsets.fromLTRB(4, c.$6, 8, c.$3),
                  viewInsets: EdgeInsets.only(bottom: c.$4),
                  platformBrightness: Brightness.dark,
                  highContrast: true,
                  disableAnimations: true,
                ),
        ),
        Size(width, c.$5),
      );
      addTearDown(harness.dispose);
      harness.observe = () {
        if (c.$1 != 'no media') expect(bodyMedia.last!.padding.bottom, c.$9);
      };
      harness.engine.flush();
      final frames = harness.frames;
      expect(frames[0], Rect.fromLTWH(0, c.$7, width, c.$8 - c.$7));
      expect(frames[1].bottom, c.$12);
      expect(frames[1].width, 40);
      expect(frames[1].height, 40);
      if (c.$1 != 'null bar') {
        final barSafeInset = safeBar ? 20.0 : 0.0;
        expect(
          frames.last,
          Rect.fromLTWH(
            safeBar ? 4 : 0,
            c.$5 - (c.$1.startsWith('zero') ? 0 : 48) - barSafeInset,
            width - (safeBar ? 12 : 0),
            c.$1.startsWith('zero') ? 0 : 48,
          ),
        );
      }
      final media = bodyMedia.single;
      if (media == null) {
        expect(actionMedia.single, isNull);
      } else {
        expect(
          media.padding,
          EdgeInsets.fromLTRB(4, both ? c.$6 + 56 : 0, 8, c.$9),
        );
        expect(media.viewPadding.bottom, c.$10);
        expect(media.viewInsets.bottom, c.$11);
        expect(media.size, const Size(999, 999));
        expect(media.platformBrightness, Brightness.dark);
        expect(media.highContrast, isTrue);
        expect(media.disableAnimations, isTrue);
        // SafeArea in the action consumes F; synthetic D must never reach it.
        expect(actionMedia.single!.padding, EdgeInsets.zero);
        expect(actionMedia.single!.viewInsets.bottom, c.$11);
      }
      expect(harness.transport.batches, hasLength(1));
    });
  }

  for (final maintained in [false, true]) {
    test(
      'explicit SafeArea uses ${maintained ? 'residual V' : 'synthetic D'} once',
      () {
        final bodyMedia = <MediaQueryData?>[];
        final harness = _Harness(
          _Configuration(
            media: const MediaQueryData(
              padding: EdgeInsets.only(top: 24, bottom: 7),
              viewPadding: EdgeInsets.only(top: 24, bottom: 40),
              viewInsets: EdgeInsets.only(bottom: 10),
            ),
            body: SafeArea(
              maintainBottomViewPadding: maintained,
              child: _Probe(bodyMedia),
            ),
            action: const SizedBox.shrink(),
          ),
          const Size(400, 800),
        );
        addTearDown(harness.dispose);
        harness.engine.flush();
        expect(
          harness.frames.first,
          Rect.fromLTWH(0, 80, 400, maintained ? 697 : 672),
        );
        expect(bodyMedia.single!.padding, EdgeInsets.zero);
      },
    );
  }

  test('finite shortage offsets pocket by 20 rather than measured D=48', () {
    final harness = _Harness(
      const _Configuration(
        media: MediaQueryData(padding: EdgeInsets.only(top: 24)),
        body: DecoratedBox(decoration: BoxDecoration()),
        action: DecoratedBox(decoration: BoxDecoration()),
      ),
      const Size(400, 100),
    );
    addTearDown(harness.dispose);
    harness.engine.flush();
    expect(harness.frames.first, const Rect.fromLTWH(0, 80, 400, 20));
    expect(harness.frames.last, const Rect.fromLTWH(0, 80, 400, 48));
    // A zero-height pocket constrains the action to zero, never a negative size.
    expect(harness.frames[1].height, 0);
  });

  test('RTL remains trailing in a local smaller viewport', () {
    final harness = _Harness(
      const _Configuration(
        direction: TextDirection.rtl,
        media: MediaQueryData(
          padding: EdgeInsets.fromLTRB(4, 0, 8, 12),
          viewPadding: EdgeInsets.fromLTRB(4, 0, 8, 12),
        ),
        body: DecoratedBox(decoration: BoxDecoration()),
        action: DecoratedBox(decoration: BoxDecoration()),
      ),
      const Size(320, 420),
    );
    addTearDown(harness.dispose);
    harness.engine.flush();
    expect(harness.frames[1], const Rect.fromLTWH(20, 316, 40, 40));
  });

  for (final safe in [false, true]) {
    for (final explicit in [false, true]) {
      test('ListView padding / safe=$safe explicit=$explicit', () {
        final controller = ScrollController();
        Widget body = ListView(
          controller: controller,
          itemExtent: 100,
          padding: explicit ? EdgeInsets.zero : null,
          children: List.generate(10, (_) => const SizedBox(height: 100)),
        );
        if (safe) body = SafeArea(child: body);
        final harness = _Harness(
          _Configuration(
            media: const MediaQueryData(
              padding: EdgeInsets.only(top: 24, bottom: 20),
              viewPadding: EdgeInsets.only(top: 24, bottom: 20),
            ),
            body: body,
            action: const SizedBox.shrink(),
          ),
          const Size(400, 800),
        );
        addTearDown(() {
          harness.dispose();
          controller.dispose();
        });
        harness.engine.flush();
        // 1000 content; raw viewport720 and optional48 automatic padding,
        // or explicit SafeArea viewport672 with the padding already consumed.
        expect(
          controller.position.maxScrollExtent,
          safe
              ? 328
              : explicit
              ? 280
              : 328,
        );
      });
    }
  }
  test(
    'retained const descendants complete before materialisation without unrelated rebuilds',
    () {
      _RetainedBody.padding.clear();
      _RetainedBody.brightnessBuilds = 0;
      const initial = _Configuration(
        media: MediaQueryData(padding: EdgeInsets.only(top: 24, bottom: 20)),
        body: _RetainedBody(),
        action: DecoratedBox(decoration: BoxDecoration()),
      );
      final harness = _Harness(initial, const Size(400, 800));
      addTearDown(harness.dispose);
      harness.engine.flush();
      final state = _RetainedBody.latest;
      final ids = harness.engine.committedSnapshot.nodes.keys.toList();
      final brightnessBuilds = _RetainedBody.brightnessBuilds;
      final actionFrame = harness.frames[2];
      harness.update(
        const _Configuration(
          media: MediaQueryData(padding: EdgeInsets.only(top: 24, bottom: 20)),
          bottom: 72,
          body: _RetainedBody(),
          action: DecoratedBox(decoration: BoxDecoration()),
        ),
      );
      harness.observe = () => expect(_RetainedBody.padding.last, 72);
      final batch = harness.engine.flush();
      expect(_RetainedBody.padding, [48, 72]);
      expect(_RetainedBody.latest, same(state));
      expect(_RetainedBody.brightnessBuilds, brightnessBuilds);
      expect(harness.engine.committedSnapshot.nodes.keys, ids);
      expect(batch.mutations.whereType<CreateNodeMutation>(), isEmpty);
      expect(batch.mutations.whereType<DeleteNodeMutation>(), isEmpty);
      expect(harness.transport.batches, hasLength(2));
      expect(harness.frames[2].bottom, 712);
      harness.update(
        const _Configuration(
          extend: false,
          media: MediaQueryData(padding: EdgeInsets.only(top: 24, bottom: 20)),
          bottom: 72,
          body: _RetainedBody(),
          action: DecoratedBox(decoration: BoxDecoration()),
        ),
      );
      harness.observe = () => expect(_RetainedBody.padding.last, 0);
      harness.engine.flush();
      expect(harness.frames[2].bottom, 712);
      expect(actionFrame.bottom, 736);
      expect(_RetainedBody.latest, same(state));
      expect(harness.engine.committedSnapshot.nodes.keys, ids);
      expect(_RetainedBody.brightnessBuilds, brightnessBuilds);
    },
  );

  for (final explicit in [false, true]) {
    test('GridView automatic/explicit bottom padding: $explicit', () {
      final controller = ScrollController();
      final harness = _Harness(
        _Configuration(
          media: const MediaQueryData(
            padding: EdgeInsets.only(top: 24, bottom: 20),
          ),
          body: GridView.count(
            controller: controller,
            crossAxisCount: 1,
            mainAxisExtent: 100,
            padding: explicit ? EdgeInsets.zero : null,
            children: List.generate(10, (_) => const SizedBox(height: 100)),
          ),
          action: const SizedBox.shrink(),
        ),
        const Size(400, 800),
      );
      addTearDown(() {
        harness.dispose();
        controller.dispose();
      });
      harness.engine.flush();
      expect(controller.position.maxScrollExtent, explicit ? 280 : 328);
    });
  }

  test(
    'horizontal automatic scroll padding retains synthetic bottom media',
    () {
      final media = <MediaQueryData?>[];
      final harness = _Harness(
        _Configuration(
          media: const MediaQueryData(
            padding: EdgeInsets.fromLTRB(4, 24, 8, 20),
          ),
          body: ListView(
            scrollDirection: Axis.horizontal,
            itemExtent: 100,
            children: [_Probe(media)],
          ),
          action: const SizedBox.shrink(),
        ),
        const Size(400, 800),
      );
      addTearDown(harness.dispose);
      harness.engine.flush();
      expect(media.single!.padding, const EdgeInsets.only(bottom: 48));
    },
  );

  test('finite constraints remain mandatory and null action stays virtual', () {
    final harness = _Harness(
      const Scaffold(
        extendBody: true,
        bottomNavigationBar: SizedBox(height: 48),
      ),
      const Size(400, 800),
    );
    addTearDown(harness.dispose);
    harness.engine.flush();
    // Only the established native root and Scaffold background remain.
    expect(harness.engine.committedSnapshot.nodes, hasLength(2));
    expect(
      harness.engine.committedSnapshot[const NativeNodeId(1)]!.children,
      isEmpty,
    );
    expect(
      () => harness.owner.stageRootConstraints(
        const BoxConstraints(maxWidth: 400),
      ),
      throwsArgumentError,
    );
    expect(harness.transport.batches, hasLength(1));
  });
  test(
    'pinned Flutter missing fixtures and reused keyboard extension captures',
    () {
      const freshPath =
          'tool/flutter_scaffold_oracle/fixtures/bottom_body_extension.json';
      final freshFile = [
        File(freshPath),
        File('../../$freshPath'),
      ].firstWhere((f) => f.existsSync());
      final fresh =
          jsonDecode(freshFile.readAsStringSync()) as Map<String, Object?>;
      final oracle = fresh['oracle']! as Map<String, Object?>;
      expect(oracle['flutter_version'], '3.47.2');
      expect(oracle['dart_version'], '3.13.2');
      for (final entry in fresh['cases']! as List<Object?>) {
        final c = entry! as Map<String, Object?>;
        final media = <MediaQueryData?>[];
        final small = c['height'] == 420;
        final harness = _Harness(
          _Configuration(
            media: MediaQueryData(
              padding: EdgeInsets.only(
                top: small ? 0 : 24,
                bottom: small ? 12 : 20,
              ),
              viewPadding: EdgeInsets.only(
                top: small ? 0 : 24,
                bottom: small ? 12 : 20,
              ),
            ),
            topExtend: c['topExtend'] as bool,
            bottom: c['bottomHeight'] as double?,
            body: _Probe(media),
            action: const SizedBox.shrink(),
          ),
          Size(c['width'] as double, c['height'] as double),
        );
        try {
          harness.engine.flush();
          final r = harness.frames.first;
          expect([r.left, r.top, r.width, r.height], c['body']);
          final m = media.single!;
          expect([
            m.padding.left,
            m.padding.top,
            m.padding.right,
            m.padding.bottom,
          ], c['padding']);
          expect([
            m.viewPadding.left,
            m.viewPadding.top,
            m.viewPadding.right,
            m.viewPadding.bottom,
          ], c['viewPadding']);
          expect([
            m.viewInsets.left,
            m.viewInsets.top,
            m.viewInsets.right,
            m.viewInsets.bottom,
          ], c['viewInsets']);
        } finally {
          harness.dispose();
        }
      }
      const oldPath =
          'docs/tasks/phase_15_scaffold_keyboard_policy_evidence/pinned_flutter/bottom-keyboard-policy.json';
      final oldFile = [
        File(oldPath),
        File('../../$oldPath'),
      ].firstWhere((f) => f.existsSync());
      final old = jsonDecode(oldFile.readAsStringSync()) as List<Object?>;
      for (final input in [
        ('extendShort', 10.0, 10.0, true, false),
        ('extendEqual', 0.0, 48.0, true, false),
        ('extendTall', 0.0, 300.0, true, false),
        ('extendResizeFalse', 0.0, 300.0, false, false),
        ('bothTall', 0.0, 300.0, true, true),
      ]) {
        final c =
            old.firstWhere(
                  (entry) =>
                      (entry! as Map<String, Object?>)['name'] == input.$1,
                )!
                as Map<String, Object?>;
        final media = <MediaQueryData?>[];
        final harness = _Harness(
          _Configuration(
            media: MediaQueryData(
              padding: EdgeInsets.only(top: 24, bottom: input.$2),
              viewPadding: const EdgeInsets.only(top: 24, bottom: 20),
              viewInsets: EdgeInsets.only(bottom: input.$3),
            ),
            resize: input.$4,
            topExtend: input.$5,
            body: _Probe(media),
            action: const SizedBox.shrink(),
          ),
          const Size(400, 800),
        );
        try {
          harness.engine.flush();
          final r = harness.frames.first;
          expect([r.left, r.top, r.width, r.height], c['body']);
          final m = media.single!;
          expect([
            m.padding.top,
            m.padding.bottom,
            m.viewPadding.bottom,
            m.viewInsets.bottom,
          ], c['bodyMedia']);
        } finally {
          harness.dispose();
        }
      }
    },
  );
}
