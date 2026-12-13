import 'dart:convert';
import 'dart:io';

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_framework/src/scheduler.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

import 'support/fixed_action_leaf.dart';

class _Probe extends StatelessWidget {
  const _Probe(this.name, this.observed, {this.width, this.height});

  final String name;
  final Map<String, MediaQueryData> observed;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    observed[name] = MediaQuery.of(context);
    return SizedBox(
      width: width,
      height: height,
      child: const DecoratedBox(decoration: BoxDecoration()),
    );
  }
}

class _RetainedBody extends StatefulWidget {
  const _RetainedBody();

  static State? latest;

  @override
  State<_RetainedBody> createState() => _BodyState();
}

class _BodyState extends State<_RetainedBody> {
  @override
  Widget build(BuildContext context) {
    _RetainedBody.latest = this;
    return const FixedActionLeaf(label: 'Body', onPressed: _noop);
  }
}

class _ThemedAction extends StatelessWidget {
  const _ThemedAction();

  @override
  Widget build(BuildContext context) =>
      Text('Action', style: Theme.textStyleOf(context));
}

void _noop() {}

void main() {
  // Independent, manually calculated Section 4 fixtures. Media size is
  // deliberately unrelated to constraints: local measured space owns sizing.
  final cases =
      <
        ({
          String name,
          double height,
          double padding,
          double persistent,
          double inset,
          bool bars,
          bool resize,
          Rect body,
          double actionY,
          double bodyP,
          double bodyV,
          double bodyI,
          double actionV,
        })
      >[
        (
          name: 'body only',
          height: 800,
          padding: 20,
          persistent: 20,
          inset: 0,
          bars: false,
          resize: true,
          body: const Rect.fromLTWH(0, 0, 400, 800),
          actionY: 716,
          bodyP: 20,
          bodyV: 20,
          bodyI: 0,
          actionV: 0,
        ),
        (
          name: 'small keyboard',
          height: 800,
          padding: 10,
          persistent: 20,
          inset: 10,
          bars: false,
          resize: true,
          body: const Rect.fromLTWH(0, 0, 400, 790),
          actionY: 716,
          bodyP: 10,
          bodyV: 10,
          bodyI: 0,
          actionV: 0,
        ),
        (
          name: 'equal keyboard',
          height: 800,
          padding: 0,
          persistent: 20,
          inset: 20,
          bars: false,
          resize: true,
          body: const Rect.fromLTWH(0, 0, 400, 780),
          actionY: 716,
          bodyP: 0,
          bodyV: 0,
          bodyI: 0,
          actionV: 0,
        ),
        (
          name: 'bars',
          height: 800,
          padding: 20,
          persistent: 20,
          inset: 0,
          bars: true,
          resize: true,
          body: const Rect.fromLTWH(0, 80, 400, 672),
          actionY: 688,
          bodyP: 0,
          bodyV: 0,
          bodyI: 0,
          actionV: 0,
        ),
        (
          name: 'large keyboard',
          height: 800,
          padding: 0,
          persistent: 20,
          inset: 300,
          bars: true,
          resize: true,
          body: const Rect.fromLTWH(0, 80, 400, 420),
          actionY: 436,
          bodyP: 0,
          bodyV: 0,
          bodyI: 0,
          actionV: 0,
        ),
        (
          name: 'resize disabled',
          height: 800,
          padding: 0,
          persistent: 20,
          inset: 300,
          bars: true,
          resize: false,
          body: const Rect.fromLTWH(0, 80, 400, 672),
          actionY: 688,
          bodyP: 0,
          bodyV: 20,
          bodyI: 300,
          actionV: 20,
        ),
        (
          name: 'ancestor consumed safe area',
          height: 780,
          padding: 0,
          persistent: 0,
          inset: 0,
          bars: false,
          resize: true,
          body: const Rect.fromLTWH(0, 0, 400, 780),
          actionY: 716,
          bodyP: 0,
          bodyV: 0,
          bodyI: 0,
          actionV: 0,
        ),
        (
          name: 'ancestor consumed keyboard',
          height: 500,
          padding: 0,
          persistent: 0,
          inset: 0,
          bars: false,
          resize: true,
          body: const Rect.fromLTWH(0, 0, 400, 500),
          actionY: 436,
          bodyP: 0,
          bodyV: 0,
          bodyI: 0,
          actionV: 0,
        ),
        (
          name: 'independent local override',
          height: 800,
          padding: 7,
          persistent: 20,
          inset: 0,
          bars: false,
          resize: true,
          body: const Rect.fromLTWH(0, 0, 400, 800),
          actionY: 729,
          bodyP: 7,
          bodyV: 20,
          bodyI: 0,
          actionV: 13,
        ),
      ];

  for (final c in cases) {
    test('${c.name}: body unchanged, action position and residual media', () {
      final observed = <String, MediaQueryData>{};
      final root =
          NativeControlRoot(
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: MediaQuery(
                  data: MediaQueryData(
                    size: const Size(999, 999),
                    padding: EdgeInsets.only(top: 24, bottom: c.padding),
                    viewPadding: EdgeInsets.only(top: 24, bottom: c.persistent),
                    viewInsets: EdgeInsets.only(bottom: c.inset),
                    platformBrightness: Brightness.dark,
                    textScaleFactor: 1.25,
                    highContrast: true,
                    disableAnimations: true,
                  ),
                  child: Scaffold(
                    resizeToAvoidBottomInset: c.resize,
                    appBar: c.bars ? _Probe('top', observed, height: 56) : null,
                    body: _Probe('body', observed),
                    bottomNavigationBar: c.bars
                        ? _Probe('bottom', observed, height: 48)
                        : null,
                    floatingActionButton: _Probe(
                      'action',
                      observed,
                      width: 56,
                      height: 48,
                    ),
                  ),
                ),
              ),
            ).createElement()
            ..assignScheduler(DeterministicScheduler())
            ..mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(Size(400, c.height)));
      final boxes = root
          .materialise(root)
          .nodes
          .values
          .where((n) => n.id.value > 1)
          .toList();
      expect(boxes[c.bars ? 2 : 0].frame, c.body);
      expect(
        boxes[c.bars ? 3 : 1].frame,
        Rect.fromLTWH(328, c.actionY, 56, 48),
      );
      expect(boxes.length, c.bars ? 4 : 2); // No native floating hit surface.
      final body = observed['body']!;
      final action = observed['action']!;
      expect(body.padding.bottom, c.bodyP);
      expect(body.viewPadding.bottom, c.bodyV);
      expect(body.viewInsets.bottom, c.bodyI);
      expect(action.padding, EdgeInsets.zero);
      expect(action.viewPadding.bottom, c.actionV);
      expect(action.viewInsets.bottom, c.bodyI);
      for (final media in [body, action]) {
        expect(media.size, const Size(999, 999));
        expect(media.platformBrightness, Brightness.dark);
        expect(media.textScaleFactor, 1.25);
        expect(media.highContrast, isTrue);
        expect(media.disableAnimations, isTrue);
      }
      root.deactivate();
      root.unmount();
    });
  }

  for (final direction in TextDirection.values) {
    test('$direction: asymmetric residual padding and trailing margin', () {
      final root =
          NativeControlRoot(
              child: Directionality(
                textDirection: direction,
                child: const MediaQuery(
                  data: MediaQueryData(
                    padding: EdgeInsets.only(left: 30, right: 10),
                  ),
                  child: Scaffold(
                    floatingActionButton: SizedBox(
                      width: 56,
                      height: 48,
                      child: DecoratedBox(decoration: BoxDecoration()),
                    ),
                  ),
                ),
              ),
            ).createElement()
            ..assignScheduler(DeterministicScheduler())
            ..mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
      final action = root.materialise(root).nodes.values.last;
      expect(
        action.frame,
        Rect.fromLTWH(direction == TextDirection.ltr ? 318 : 46, 736, 56, 48),
      );
      root.deactivate();
      root.unmount();
    });
  }

  test('smaller route viewport uses local constraints and local media', () {
    final root =
        const NativeControlRoot(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: MediaQuery(
                data: MediaQueryData(
                  size: Size(999, 999),
                  viewInsets: EdgeInsets.only(bottom: 120),
                ),
                child: Scaffold(
                  appBar: SizedBox(height: 40),
                  bottomNavigationBar: SizedBox(height: 30),
                  floatingActionButton: SizedBox(
                    width: 56,
                    height: 48,
                    child: DecoratedBox(decoration: BoxDecoration()),
                  ),
                ),
              ),
            ),
          ).createElement()
          ..assignScheduler(DeterministicScheduler())
          ..mount(null, null);
    root.layoutNode.layout(BoxConstraints.tight(const Size(360, 500)));
    expect(
      root.materialise(root).nodes.values.last.frame,
      const Rect.fromLTWH(288, 316, 56, 48),
    );
    root.deactivate();
    root.unmount();
  });

  test('null slot retains Scaffold without MediaQuery or Directionality', () {
    final root =
        const NativeControlRoot(
            child: Scaffold(body: DecoratedBox(decoration: BoxDecoration())),
          ).createElement()
          ..assignScheduler(DeterministicScheduler())
          ..mount(null, null);
    root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
    expect(
      root.materialise(root).nodes.values.last.frame,
      const Rect.fromLTWH(0, 0, 400, 800),
    );
    root.deactivate();
    root.unmount();
  });

  test(
    'stable body and action identities through composition and reassembly',
    () {
      final scheduler = DeterministicScheduler();
      final owner = LayoutOwner();
      final root =
          const NativeControlRoot(
              child: _IdentityFixture(action: false),
            ).createElement()
            ..assignScheduler(scheduler)
            ..mount(null, null);
      root.layoutNode.attach(owner);
      root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
      var snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final buttons = snapshot.nodes.values
          .where((n) => n.viewType == const NativeViewType('UIButton'))
          .toList();
      final bodyId = buttons[0].id;
      final state = _RetainedBody.latest;
      root.update(const NativeControlRoot(child: _IdentityFixture()));
      scheduler.flush();
      owner.flushLayout();
      snapshot = root.materialiseIncremental(snapshot);
      final actionId = snapshot.nodes.values.last.id;
      expect(_RetainedBody.latest, same(state));
      for (final next in [
        const NativeControlRoot(child: _IdentityFixture(bars: true)),
        const NativeControlRoot(
          child: _IdentityFixture(bars: true, inset: 300),
        ),
        const NativeControlRoot(child: _IdentityFixture(color: Colors.black)),
      ]) {
        root.update(next);
        scheduler.flush();
        owner.flushLayout();
        snapshot = root.materialiseIncremental(snapshot);
        expect(_RetainedBody.latest, same(state));
        expect(snapshot.nodes.containsKey(bodyId), isTrue);
        expect(snapshot.nodes.containsKey(actionId), isTrue);
      }
      root.update(
        const NativeControlRoot(child: _IdentityFixture(action: false)),
      );
      scheduler.flush();
      owner.flushLayout();
      snapshot = root.materialiseIncremental(snapshot);
      expect(snapshot.nodes.containsKey(bodyId), isTrue);
      expect(snapshot.nodes.containsKey(actionId), isFalse);
      void reassemble(Element element) {
        element.markNeedsBuild();
        element.visitChildren(reassemble);
      }

      reassemble(root);
      scheduler.flush();
      owner.flushLayout();
      snapshot = root.materialiseIncremental(snapshot);
      expect(snapshot.nodes.containsKey(bodyId), isTrue);
      root.deactivate();
      root.unmount();
    },
  );

  test('pinned Flutter basic no-keyboard endFloat oracle', () {
    const relative =
        'tool/flutter_scaffold_oracle/fixtures/floating_action.json';
    final file = [
      File(relative),
      File('../../$relative'),
    ].firstWhere((candidate) => candidate.existsSync());
    final fixture = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    final oracle = fixture['oracle'] as Map<String, Object?>;
    expect(oracle['flutter_version'], '3.47.2');
    expect(oracle['dart_version'], '3.13.2');
    for (final c
        in (fixture['cases'] as List<Object?>).cast<Map<String, Object?>>()) {
      final bars = c['bars'] as bool;
      final observed = <String, MediaQueryData>{};
      final root =
          NativeControlRoot(
              child: Directionality(
                textDirection: c['direction'] == 'ltr'
                    ? TextDirection.ltr
                    : TextDirection.rtl,
                child: MediaQuery(
                  data: const MediaQueryData(
                    padding: EdgeInsets.only(top: 24, bottom: 20),
                    viewPadding: EdgeInsets.only(top: 24, bottom: 20),
                  ),
                  child: Scaffold(
                    appBar: bars ? const SizedBox(height: 56) : null,
                    bottomNavigationBar: bars
                        ? const SafeArea(
                            top: false,
                            child: SizedBox(height: 48),
                          )
                        : null,
                    body: _Probe('body', observed),
                    floatingActionButton: _Probe(
                      'action',
                      observed,
                      width: 56,
                      height: 48,
                    ),
                  ),
                ),
              ),
            ).createElement()
            ..assignScheduler(DeterministicScheduler())
            ..mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
      final boxes = root
          .materialise(root)
          .nodes
          .values
          .where((n) => n.id.value > 1)
          .toList();
      for (final pair in [
        (boxes[0].frame, c['body']),
        (boxes[1].frame, c['action']),
      ]) {
        final actual = [
          pair.$1.left,
          pair.$1.top,
          pair.$1.width,
          pair.$1.height,
        ];
        final expected = pair.$2 as List<dynamic>;
        for (var i = 0; i < 4; i++) {
          expect(actual[i], closeTo(expected[i] as num, 1e-9));
        }
      }
      root.deactivate();
      root.unmount();
    }
  });

  test(
    'floating typography remeasures and repositions; colour only does not',
    () {
      final scheduler = DeterministicScheduler();
      final owner = LayoutOwner();
      final requests = <MeasurementRequest>[];
      final service = CachedIntrinsicMeasurementService(
        delegate: FakeIntrinsicMeasurementService()
          ..setHandler((request) {
            requests.add(request);
            return MeasurementResult(
              size: Size(60, request.fontSize * request.textScaleFactor * 2),
            );
          }),
        cache: MeasurementCache(),
      );
      final root =
          NativeControlRoot(
              measurementService: service,
              textScaleFactor: 1,
              child: const _TypographyFixture(16, 1, Colors.black),
            ).createElement()
            ..assignScheduler(scheduler)
            ..mount(null, null);
      root.layoutNode.attach(owner);
      root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
      var snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final textId = snapshot.nodes.values
          .singleWhere(
            (n) => n.viewType == const NativeViewType('NativeParagraph'),
          )
          .id;
      final state = _RetainedBody.latest;
      expect(
        snapshot.nodes[textId]!.frame,
        const Rect.fromLTWH(324, 752, 60, 32),
      );
      final measured = requests.length;
      root.update(
        NativeControlRoot(
          measurementService: service,
          textScaleFactor: 1,
          child: const _TypographyFixture(16, 1, Colors.white),
        ),
      );
      scheduler.flush();
      expect(owner.pendingLayoutCount, 0);
      snapshot = root.materialiseIncremental(snapshot);
      expect(requests.length, measured);
      expect(root.changeSet.frameChangedNodeIds, isEmpty);
      expect(root.changeSet.propertyChangedNodeIds, isNotEmpty);
      for (final c in [(24.0, 1.0, 736.0, 48.0), (24.0, 1.25, 724.0, 60.0)]) {
        root.update(
          NativeControlRoot(
            measurementService: service,
            textScaleFactor: c.$2,
            child: _TypographyFixture(c.$1, c.$2, Colors.white),
          ),
        );
        scheduler.flush();
        owner.flushLayout();
        snapshot = root.materialiseIncremental(snapshot);
        expect(
          snapshot.nodes[textId]!.frame,
          Rect.fromLTWH(324, c.$3, 60, c.$4),
        );
        expect(_RetainedBody.latest, same(state));
      }
      expect(requests.length, measured + 2);
      root.deactivate();
      root.unmount();
    },
  );

  test(
    'exhausted safe-area pocket constrains action to valid finite geometry',
    () {
      final observed = <String, MediaQueryData>{};
      final root =
          NativeControlRoot(
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: MediaQuery(
                  data: const MediaQueryData(padding: EdgeInsets.all(20)),
                  child: Scaffold(
                    body: _Probe('body', observed),
                    floatingActionButton: _Probe(
                      'action',
                      observed,
                      width: 56,
                      height: 48,
                    ),
                  ),
                ),
              ),
            ).createElement()
            ..assignScheduler(DeterministicScheduler())
            ..mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(40, 40)));
      final boxes = root
          .materialise(root)
          .nodes
          .values
          .where((n) => n.id.value > 1)
          .toList();
      expect(boxes[0].frame, const Rect.fromLTWH(0, 0, 40, 40));
      expect(boxes[1].frame.size, Size.zero);
      root.deactivate();
      root.unmount();
    },
  );
}

class _IdentityFixture extends StatelessWidget {
  const _IdentityFixture({
    this.action = true,
    this.bars = false,
    this.inset = 0,
    this.color = Colors.white,
  });

  final bool action;
  final bool bars;
  final double inset;
  final Color color;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: MediaQuery(
      data: MediaQueryData(viewInsets: EdgeInsets.only(bottom: inset)),
      child: Scaffold(
        backgroundColor: color,
        appBar: bars ? const SizedBox(height: 56) : null,
        bottomNavigationBar: bars ? const SizedBox(height: 48) : null,
        body: const _RetainedBody(),
        floatingActionButton: action
            ? const SizedBox(
                width: 56,
                height: 48,
                child: FixedActionLeaf(
                  key: ValueKey('action'),
                  label: 'Action',
                  onPressed: _noop,
                ),
              )
            : null,
      ),
    ),
  );
}

class _TypographyFixture extends StatelessWidget {
  const _TypographyFixture(this.size, this.scale, this.color);

  final double size;
  final double scale;
  final Color color;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: MediaQuery(
      data: MediaQueryData(textScaleFactor: scale),
      child: Theme(
        data: ThemeData(
          brightness: Brightness.light,
          textStyle: TextStyle(fontSize: size, color: color),
        ),
        child: const Scaffold(
          body: _RetainedBody(),
          floatingActionButton: _ThemedAction(),
        ),
      ),
    ),
  );
}
