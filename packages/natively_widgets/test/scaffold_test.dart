import 'dart:convert';
import 'dart:io';

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_framework/src/scheduler.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/src/navigation/activity.dart';
import 'package:test/test.dart';

class _Probe extends StatelessWidget {
  const _Probe(this.name, this.media, {this.height});

  final String name;
  final Map<String, MediaQueryData> media;
  final double? height;

  @override
  Widget build(BuildContext context) {
    media[name] = MediaQuery.of(context);
    return SizedBox(
      height: height,
      child: const DecoratedBox(decoration: BoxDecoration()),
    );
  }
}

void main() {
  for (final (description, fitted, expandBody, expectedHeight) in [
    ('fit content and consume the safe areas once', true, false, 189.0),
    ('a body can still expand to the finite offer', true, true, 700.0),
    ('ordinary Scaffold still fills the offer', false, false, 700.0),
  ]) {
    test(description, () {
      final root =
          NativeControlRoot(
              child: NavigationActivity(
                active: true,
                isSheet: true,
                fitsScaffoldContent: fitted,

                child: MediaQuery(
                  data: const MediaQueryData(
                    size: Size(400, 700),
                    padding: EdgeInsets.only(top: 17, bottom: 24),
                    viewPadding: EdgeInsets.only(top: 17, bottom: 24),
                  ),

                  child: Scaffold(
                    backgroundColor: const Color(0xff104080),

                    appBar: const SizedBox(height: 48),

                    body: SafeArea(
                      child: expandBody
                          ? const SizedBox.expand()
                          : const SizedBox(height: 100),
                    ),
                  ),
                ),
              ),
            ).createElement()
            ..assignScheduler(DeterministicScheduler())
            ..mount(null, null);
      addTearDown(() {
        root.deactivate();
        root.unmount();
      });

      root.layoutNode.layout(
        const BoxConstraints(minWidth: 400, maxWidth: 400, maxHeight: 700),
      );
      final snapshot = root.materialise(root);
      final surface = snapshot.nodes.values.singleWhere(
        (node) =>
            node.properties['backgroundColor'] ==
            const NativeColorValue(0xff104080),
      );
      expect(surface.frame, Rect.fromLTWH(0, 0, 400, expectedHeight));
    });
  }

  // Expected rectangles and fields come from the approved, manually calculated
  // keyboard-policy examples, independently of the implementation.
  final cases =
      <
        (
          String,
          double,
          double,
          double,
          double,
          bool,
          double,
          double,
          double,
          double,
          double,
          double,
        )
      >[
        ('no keyboard', 24, 20, 20, 0, true, 800, 80, 48, 672, 0, 0),
        ('small', 24, 10, 20, 10, true, 790, 80, 48, 672, 0, 0),
        ('equal safe inset', 24, 0, 20, 20, true, 780, 80, 48, 672, 0, 0),
        ('equal bar height', 24, 0, 20, 48, true, 752, 80, 48, 672, 0, 0),
        ('large', 24, 0, 20, 300, true, 500, 80, 48, 420, 0, 0),
        ('no resize', 24, 0, 20, 300, false, 800, 80, 48, 672, 20, 300),
      ];

  for (final c in cases) {
    final (
      name,
      top,
      bottom,
      persistent,
      inset,
      resize,
      columnHeight,
      topHeight,
      bottomHeight,
      bodyHeight,
      residualV,
      residualI,
    ) = c;
    for (final bars in [false, true]) {
      test('$name / bars=$bars: rectangles and separate descendant media', () {
        final observed = <String, MediaQueryData>{};
        final root =
            NativeControlRoot(
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: MediaQuery(
                    data: MediaQueryData(
                      size: const Size(
                        999,
                        999,
                      ), // Constraints, never media size.
                      padding: EdgeInsets.only(top: top, bottom: bottom),
                      viewPadding: EdgeInsets.only(
                        top: top,
                        bottom: persistent,
                      ),
                      viewInsets: EdgeInsets.only(bottom: inset),
                      platformBrightness: Brightness.dark,
                      highContrast: true,
                      disableAnimations: true,
                      textScaleFactor: 1.25,
                    ),
                    child: Scaffold(
                      resizeToAvoidBottomInset: resize,
                      appBar: bars ? _Probe('top', observed, height: 56) : null,
                      body: _Probe('body', observed),
                      bottomNavigationBar: bars
                          ? _Probe('bottom', observed, height: 48)
                          : null,
                    ),
                  ),
                ),
              ).createElement()
              ..assignScheduler(DeterministicScheduler())
              ..mount(null, null);
        root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
        final snapshot = root.materialise(root);
        final boxes = snapshot.nodes.values
            .where((n) => n.id.value > 1)
            .toList();
        final body = bars ? boxes.last : boxes.single;
        expect(
          body.frame,
          Rect.fromLTWH(
            0,
            bars ? topHeight : 0,
            400,
            bars ? bodyHeight : columnHeight,
          ),
        );
        if (bars) {
          expect(boxes.first.frame, Rect.fromLTWH(0, top, 400, 56));
          expect(boxes[1].frame, Rect.fromLTWH(0, 800 - bottomHeight, 400, 48));
          expect(observed['top']!.padding, EdgeInsets.only(bottom: bottom));
          expect(
            observed['bottom']!.padding,
            EdgeInsets.only(
              bottom: !resize && inset != 0 ? persistent : bottom,
            ),
          );
          expect(observed['top']!.viewPadding.bottom, persistent);
          expect(observed['top']!.viewInsets.bottom, inset);
          expect(observed['bottom']!.viewInsets.bottom, inset);
        }
        final media = observed['body']!;
        expect(
          media.padding,
          bars ? EdgeInsets.zero : EdgeInsets.only(top: top, bottom: bottom),
        );
        expect(
          media.viewPadding.bottom,
          bars
              ? residualV
              : (resize
                    ? (persistent - inset).clamp(0, double.infinity)
                    : persistent),
        );
        expect(media.viewInsets.bottom, residualI);
        expect(media.size, const Size(999, 999));
        expect(media.platformBrightness, Brightness.dark);
        expect(media.highContrast, isTrue);
        expect(media.disableAnimations, isTrue);
        expect(media.textScaleFactor, 1.25);
        root.deactivate();
        root.unmount();
      });
    }
  }

  // Remaining independent Section 5 cases include explicitly transformed media.
  final additional =
      <
        ({
          String name,
          Size size,
          MediaQueryData media,
          double top,
          double bottom,
          Rect body,
          Rect topContent,
          Rect bottomContent,
          EdgeInsets residualPadding,
          EdgeInsets residualViewPadding,
        })
      >[
        (
          name: 'safe-consumed ancestor',
          size: const Size(400, 756),
          media: const MediaQueryData(),
          top: 56,
          bottom: 48,
          body: const Rect.fromLTWH(0, 56, 400, 652),
          topContent: const Rect.fromLTWH(0, 0, 400, 56),
          bottomContent: const Rect.fromLTWH(0, 708, 400, 48),
          residualPadding: EdgeInsets.zero,
          residualViewPadding: EdgeInsets.zero,
        ),
        (
          name: 'keyboard-consumed ancestor',
          size: const Size(400, 500),
          media: const MediaQueryData(
            padding: EdgeInsets.only(top: 24),
            viewPadding: EdgeInsets.only(top: 24),
          ),
          top: 56,
          bottom: 48,
          body: const Rect.fromLTWH(0, 80, 400, 372),
          topContent: const Rect.fromLTWH(0, 24, 400, 56),
          bottomContent: const Rect.fromLTWH(0, 452, 400, 48),
          residualPadding: EdgeInsets.zero,
          residualViewPadding: EdgeInsets.zero,
        ),
        (
          name: 'smaller route viewport',
          size: const Size(400, 500),
          media: const MediaQueryData(
            viewPadding: EdgeInsets.only(bottom: 10),
            viewInsets: EdgeInsets.only(bottom: 120),
          ),
          top: 40,
          bottom: 30,
          body: const Rect.fromLTWH(0, 40, 400, 340),
          topContent: const Rect.fromLTWH(0, 0, 400, 40),
          bottomContent: const Rect.fromLTWH(0, 470, 400, 30),
          residualPadding: EdgeInsets.zero,
          residualViewPadding: EdgeInsets.zero,
        ),
        (
          name: 'independent overrides',
          size: const Size(400, 800),
          media: const MediaQueryData(
            padding: EdgeInsets.only(top: 8, bottom: 7),
            viewPadding: EdgeInsets.only(top: 30, bottom: 40),
            viewInsets: EdgeInsets.only(bottom: 10),
          ),
          top: 56,
          bottom: 48,
          body: const Rect.fromLTWH(0, 64, 400, 688),
          topContent: const Rect.fromLTWH(0, 8, 400, 56),
          bottomContent: const Rect.fromLTWH(0, 752, 400, 48),
          residualPadding: EdgeInsets.zero,
          residualViewPadding: const EdgeInsets.only(top: 22, bottom: 23),
        ),
        (
          name: 'side insets',
          size: const Size(700, 420),
          media: const MediaQueryData(
            padding: EdgeInsets.fromLTRB(30, 0, 10, 12),
            viewPadding: EdgeInsets.fromLTRB(30, 0, 10, 12),
          ),
          top: 56,
          bottom: 48,
          body: const Rect.fromLTWH(0, 56, 700, 316),
          topContent: const Rect.fromLTWH(30, 0, 660, 56),
          bottomContent: const Rect.fromLTWH(0, 372, 700, 48),
          residualPadding: const EdgeInsets.only(left: 30, right: 10),
          residualViewPadding: const EdgeInsets.only(left: 30, right: 10),
        ),
      ];
  for (final c in additional) {
    for (final direction in [TextDirection.ltr, TextDirection.rtl]) {
      test('${c.name} / $direction', () {
        final observed = <String, MediaQueryData>{};
        final root =
            NativeControlRoot(
                child: Directionality(
                  textDirection: direction,
                  child: MediaQuery(
                    data: c.media,
                    child: Scaffold(
                      appBar: _Probe('top', observed, height: c.top),
                      body: _Probe('body', observed),
                      bottomNavigationBar: _Probe(
                        'bottom',
                        observed,
                        height: c.bottom,
                      ),
                    ),
                  ),
                ),
              ).createElement()
              ..assignScheduler(DeterministicScheduler())
              ..mount(null, null);
        root.layoutNode.layout(BoxConstraints.tight(c.size));
        final boxes = root
            .materialise(root)
            .nodes
            .values
            .where((n) => n.id.value > 1)
            .toList();
        expect(boxes.map((n) => n.frame).toList(), [
          c.topContent,
          c.bottomContent,
          c.body,
        ]);
        expect(observed['body']!.padding, c.residualPadding);
        expect(observed['body']!.viewPadding, c.residualViewPadding);
        expect(observed['body']!.viewInsets, EdgeInsets.zero);
        if (c.name == 'independent overrides') {
          expect(
            observed['top']!.viewPadding,
            const EdgeInsets.only(top: 22, bottom: 40),
          );
          expect(
            observed['bottom']!.viewPadding,
            const EdgeInsets.only(top: 22, bottom: 40),
          );
        }
        root.deactivate();
        root.unmount();
      });
    }
  }

  for (final bars in [(true, false), (false, true)]) {
    test('one slot $bars retains only the unconsumed edge', () {
      final observed = <String, MediaQueryData>{};
      final root =
          NativeControlRoot(
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: MediaQuery(
                  data: const MediaQueryData(
                    padding: EdgeInsets.only(top: 24, bottom: 20),
                    viewPadding: EdgeInsets.only(top: 24, bottom: 20),
                  ),
                  child: Scaffold(
                    appBar: bars.$1 ? const SizedBox(height: 56) : null,
                    bottomNavigationBar: bars.$2
                        ? const SizedBox(height: 48)
                        : null,
                    body: _Probe('body', observed),
                  ),
                ),
              ),
            ).createElement()
            ..assignScheduler(DeterministicScheduler())
            ..mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
      final box = root.materialise(root).nodes.values.last;
      expect(
        box.frame,
        bars.$1
            ? const Rect.fromLTWH(0, 80, 400, 720)
            : const Rect.fromLTWH(0, 0, 400, 752),
      );
      final residual = bars.$1
          ? const EdgeInsets.only(bottom: 20)
          : const EdgeInsets.only(top: 24);
      expect(observed['body']!.padding, residual);
      expect(observed['body']!.viewPadding, residual);
      root.deactivate();
      root.unmount();
    });
  }

  test('overflow follows existing flex positions, with zero body', () {
    final observed = <String, MediaQueryData>{};
    final root =
        NativeControlRoot(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: MediaQuery(
                data: const MediaQueryData(),
                child: Scaffold(
                  appBar: _Probe('top', observed, height: 60),
                  body: _Probe('body', observed),
                  bottomNavigationBar: _Probe('bottom', observed, height: 50),
                ),
              ),
            ),
          ).createElement()
          ..assignScheduler(DeterministicScheduler())
          ..mount(null, null);
    root.layoutNode.layout(BoxConstraints.tight(const Size(400, 100)));
    expect(
      root
          .materialise(root)
          .nodes
          .values
          .where((n) => n.id.value > 1)
          .map((n) => n.frame)
          .toList(),
      const [
        Rect.fromLTWH(0, 0, 400, 60),
        Rect.fromLTWH(0, 60, 400, 50),
        Rect.fromLTWH(0, 60, 400, 0),
      ],
    );
    root.deactivate();
    root.unmount();
  });

  test('unbounded height fails through existing Expanded contract', () {
    final root =
        const NativeControlRoot(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Scaffold(),
            ),
          ).createElement()
          ..assignScheduler(DeterministicScheduler())
          ..mount(null, null);
    expect(
      () => root.layoutNode.layout(const BoxConstraints(maxWidth: 400)),
      throwsStateError,
    );
    root.deactivate();
    root.unmount();
  });

  for (final bars in [false, true]) {
    for (final safe in [false, true]) {
      for (final explicit in [false, true]) {
        test(
          'nested safe / null or explicit list padding: $bars $safe $explicit',
          () {
            final controller = ScrollController();
            final media = <String, MediaQueryData>{};
            final root =
                NativeControlRoot(
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: MediaQuery(
                        data: const MediaQueryData(
                          padding: EdgeInsets.only(top: 24, bottom: 20),
                          viewPadding: EdgeInsets.only(top: 24, bottom: 20),
                        ),
                        child: Scaffold(
                          appBar: bars ? const SizedBox(height: 56) : null,
                          bottomNavigationBar: bars
                              ? const SizedBox(height: 48)
                              : null,
                          body: SafeArea(
                            left: safe,
                            top: safe,
                            right: safe,
                            bottom: safe,
                            child: ListView(
                              controller: controller,
                              itemExtent: 100,
                              padding: explicit
                                  ? const EdgeInsets.symmetric(vertical: 8)
                                  : null,
                              children: [
                                for (var i = 0; i < 10; i++)
                                  _Probe('item', media, height: 100),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ).createElement()
                  ..assignScheduler(DeterministicScheduler())
                  ..mount(null, null);
            root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
            // Content is 1000. Bars occupy 128; otherwise SafeArea occupies 44.
            final viewport = bars
                ? 672.0
                : safe
                ? 756.0
                : 800.0;
            final contentPadding = explicit
                ? 16.0
                : (!bars && !safe ? 44.0 : 0.0);
            expect(
              controller.position.maxScrollExtent,
              1000 + contentPadding - viewport,
            );
            expect(
              media['item']!.padding,
              !bars && !safe && explicit
                  ? const EdgeInsets.only(top: 24, bottom: 20)
                  : EdgeInsets.zero,
            );
            root.deactivate();
            root.unmount();
            controller.dispose();
          },
        );
      }
    }
  }

  test('actual ancestor SafeArea consumes its geometry and media once', () {
    final media = <String, MediaQueryData>{};
    final root =
        NativeControlRoot(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: MediaQuery(
                data: const MediaQueryData(
                  padding: EdgeInsets.only(top: 24, bottom: 20),
                  viewPadding: EdgeInsets.only(top: 24, bottom: 20),
                ),
                child: SafeArea(
                  child: Scaffold(
                    appBar: const SizedBox(height: 56),
                    bottomNavigationBar: const SizedBox(height: 48),
                    body: _Probe('body', media),
                  ),
                ),
              ),
            ),
          ).createElement()
          ..assignScheduler(DeterministicScheduler())
          ..mount(null, null);
    root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
    expect(
      root.materialise(root).nodes.values.last.frame,
      const Rect.fromLTWH(0, 56, 400, 652),
    );
    expect(
      root.materialise(root).nodes.values.elementAt(1).frame,
      const Rect.fromLTWH(0, 24, 400, 756),
    );
    expect(media['body']!.padding, EdgeInsets.zero);
    expect(media['body']!.viewPadding, EdgeInsets.zero);
    root.deactivate();
    root.unmount();
  });

  test('compatible body, decoration and State survive slot/theme changes', () {
    final scheduler = DeterministicScheduler();
    NativeControlRoot build(bool bars, double height, Color? color) =>
        NativeControlRoot(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Scaffold(
              backgroundColor: color,
              appBar: bars ? SizedBox(height: height) : null,
              bottomNavigationBar: bars ? const SizedBox(height: 48) : null,
              body: const _RetainedBody(),
            ),
          ),
        );
    final root = build(false, 56, null).createElement()
      ..assignScheduler(scheduler)
      ..mount(null, null);
    final owner = LayoutOwner();
    root.layoutNode.attach(owner);
    root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
    var snapshot = root.materialiseIncremental(
      const NativeTreeSnapshot.empty(),
    );
    final ids = snapshot.nodes.keys.toSet();
    final state = _RetainedBody.latest;
    for (final configuration in [(true, 56.0), (true, 80.0), (false, 80.0)]) {
      root.update(build(configuration.$1, configuration.$2, null));
      scheduler.flush();
      owner.flushLayout();
      snapshot = root.materialiseIncremental(snapshot);
      expect(snapshot.nodes.keys.toSet(), ids);
      expect(_RetainedBody.latest, same(state));
    }
    root.update(build(false, 80, const Color(0xff123456)));
    scheduler.flush();
    expect(root.layoutNode.needsLayout, isFalse);
    snapshot = root.materialiseIncremental(snapshot);
    expect(root.changeSet.frameChangedNodeIds, isEmpty);
    expect(snapshot.nodes.keys.toSet(), ids);
    void reassemble(Element e) {
      e.markNeedsBuild();
      e.visitChildren(reassemble);
    }

    reassemble(root);
    scheduler.flush();
    expect(_RetainedBody.latest, same(state));
    root.deactivate();
    root.unmount();
  });

  test('bare Text and explicit SafeArea match pinned child-height oracle', () {
    const path = 'tool/flutter_scaffold_oracle/fixtures/bottom_spacing.json';
    final file = File(path).existsSync() ? File(path) : File('../../$path');
    final fixture = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    final oracle = fixture['oracle']! as Map<String, Object?>;
    expect(oracle['flutter_version'], '3.47.2');
    expect(oracle['dart_version'], '3.13.2');

    for (final value in fixture['cases']! as List<Object?>) {
      final c = value! as Map<String, Object?>;
      final name = c['name'] as String;
      final safe = c['safe'] as bool;
      final p = name == 'hidden' ? 20.0 : (name == 'partial' ? 10.0 : 0.0);
      final i = name == 'hidden' ? 0.0 : (name == 'partial' ? 10.0 : 300.0);
      final h = ((c['text']! as List<Object?>)[3]! as num).toDouble();
      final contentBottom = ((c['body']! as List<Object?>)[3]! as num)
          .toDouble();
      // An independently generated Ahem oracle injects intrinsic information;
      // UIKit/Android independently verify their own font metrics, not Ahem.
      final measurement = FakeIntrinsicMeasurementService()
        ..setHandler((_) => MeasurementResult(size: Size(280, h)));
      final observed = <String, MediaQueryData>{};
      for (final extended in [false, true]) {
        final root =
            NativeControlRoot(
                measurementService: measurement,
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: MediaQuery(
                    data: MediaQueryData(
                      padding: EdgeInsets.fromLTRB(3, 24, 4, p),
                      viewPadding: const EdgeInsets.fromLTRB(3, 24, 4, 20),
                      viewInsets: EdgeInsets.only(bottom: i),
                    ),
                    child: Scaffold(
                      extendBodyBehindAppBar: extended,
                      appBar: const SizedBox(height: 56),
                      bottomNavigationBar: _BottomText(
                        safe: safe,
                        observed: observed,
                      ),
                      body: _Probe('body', observed),
                      floatingActionButton: const SizedBox(
                        width: 40,
                        height: 40,
                        child: DecoratedBox(decoration: BoxDecoration()),
                      ),
                    ),
                  ),
                ),
              ).createElement()
              ..assignScheduler(DeterministicScheduler())
              ..mount(null, null);
        root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
        final nodes = root.materialise(root).nodes.values.toList();
        final text = nodes.firstWhere(
          (n) => n.viewType == const NativeViewType('NativeParagraph'),
        );
        final d = h + (safe ? p : 0);
        expect(d, (c['bottom']! as List<Object?>)[3]);
        expect(
          text.frame,
          Rect.fromLTWH(safe ? 3 : 0, 800 - d, safe ? 393 : 400, h),
        );
        expect(observed['bottom']!.padding, EdgeInsets.fromLTRB(3, 0, 4, p));
        expect(
          observed['bottom']!.viewPadding,
          const EdgeInsets.fromLTRB(3, 0, 4, 20),
        );
        expect(observed['bottom']!.viewInsets.bottom, i);
        expect(
          observed['body']!.padding,
          EdgeInsets.fromLTRB(3, extended ? 80 : 0, 4, 0),
        );
        final boxes = nodes
            .where((n) => n.id.value > 1 && n.id != text.id)
            .toList();
        expect(
          boxes[0].frame,
          Rect.fromLTWH(
            0,
            extended ? 0 : 80,
            400,
            contentBottom - (extended ? 0 : 80),
          ),
        );
        expect(boxes[1].frame, Rect.fromLTWH(340, contentBottom - 56, 40, 40));
        root.deactivate();
        root.unmount();
      }
    }
  });

  const policyPath =
      'docs/tasks/phase_15_scaffold_keyboard_policy_evidence/pinned_flutter/bottom-keyboard-policy.json';
  final policyFile = File(policyPath).existsSync()
      ? File(policyPath)
      : File('../../$policyPath');
  final policyCases =
      jsonDecode(policyFile.readAsStringSync()) as List<Object?>;
  // Literal inputs from the retained independent 16-case Flutter run. Bottom
  // extension cases remain evidence for Phase 15E, without admitting that API.
  const inputs = <String, (double, double, double, bool, bool)>{
    'hidden': (20, 20, 0, true, false),
    'short': (10, 20, 10, true, false),
    'equal': (0, 20, 48, true, false),
    'tall': (0, 20, 300, true, false),
    'resizeFalse': (0, 20, 300, false, false),
    'safeShort': (10, 20, 10, true, true),
    'safeResizeFalse': (0, 20, 300, false, true),
    'overrideSafe': (7, 40, 10, true, true),
    'nullShort': (10, 20, 10, true, false),
    'zeroHidden': (20, 20, 0, true, false),
    'bothTall': (0, 20, 300, true, false),
    'smaller': (0, 20, 180, true, false),
  };
  for (final value in policyCases) {
    final c = value! as Map<String, Object?>;
    final name = c['name']! as String;
    final input = inputs[name];
    if (input == null) continue;

    test('corrected keyboard policy / pinned oracle: $name', () {
      final observed = <String, MediaQueryData>{};
      final (p, v, i, resize, safe) = input;
      final smaller = name == 'smaller';
      final bar = name == 'nullShort'
          ? null
          : _Probe('bottom', observed, height: name == 'zeroHidden' ? 0 : 48);
      final root =
          NativeControlRoot(
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: MediaQuery(
                  data: MediaQueryData(
                    size: const Size(400, 800),
                    padding: EdgeInsets.only(bottom: p),
                    viewPadding: EdgeInsets.only(bottom: v),
                    viewInsets: EdgeInsets.only(bottom: i),
                  ),
                  child: Scaffold(
                    resizeToAvoidBottomInset: resize,
                    extendBodyBehindAppBar: name == 'bothTall',
                    appBar: SizedBox(height: smaller ? 56 : 80),
                    bottomNavigationBar: safe
                        ? SafeArea(top: false, child: bar!)
                        : bar,
                    body: _Probe('body', observed),
                    floatingActionButton: const SizedBox(
                      width: 40,
                      height: 40,
                      child: DecoratedBox(decoration: BoxDecoration()),
                    ),
                  ),
                ),
              ),
            ).createElement()
            ..assignScheduler(DeterministicScheduler())
            ..mount(null, null);
      addTearDown(() {
        root.deactivate();
        root.unmount();
      });
      root.layoutNode.layout(
        BoxConstraints.tight(Size(400, smaller ? 420 : 800)),
      );
      final snapshot = root.materialise(root);
      final leaves = snapshot[const NativeNodeId(1)]!.children
          .map((id) => snapshot[id]!)
          .toList();
      final body = leaves[0].frame;
      expect([body.left, body.top, body.width, body.height], c['body']);
      final action = leaves[1].frame;
      final expectedAction = switch (name) {
        // Preserve Natively's admitted residual-SafeArea generic action pocket.
        // Material endFloat handles absent/zero bars differently.
        'nullShort' => [344.0, 724.0, 40.0, 40.0],
        'zeroHidden' => [344.0, 744.0, 40.0, 40.0],
        _ => c['action'],
      };
      expect([
        action.left,
        action.top,
        action.width,
        action.height,
      ], expectedAction);
      final bodyMedia = observed['body']!;
      expect([
        bodyMedia.padding.top,
        bodyMedia.padding.bottom,
        bodyMedia.viewPadding.bottom,
        bodyMedia.viewInsets.bottom,
      ], c['bodyMedia']);
      if (bar != null) {
        final expectedBar = c['bar']! as List<Object?>;
        final bottom = leaves.last.frame;
        expect(bottom.top, expectedBar[1]);
        expect(bottom.height, name == 'zeroHidden' ? 0 : 48);
        final bottomMedia = observed['bottom']!;
        // Explicit SafeArea removes its padding before the child reads media.
        expect(
          bottomMedia.padding.bottom,
          safe ? 0 : (c['barMedia']! as List)[0],
        );
        expect(bottomMedia.viewPadding.bottom, safe ? v - (resize ? p : v) : v);
        expect(bottomMedia.viewInsets.bottom, i);
      }
    });
  }

  for (final bottom in [null, const SizedBox.shrink()]) {
    test(
      'absent/zero bottom: presence consumes media, not implicit height: $bottom',
      () {
        final observed = <String, MediaQueryData>{};
        final root =
            NativeControlRoot(
                child: MediaQuery(
                  data: const MediaQueryData(
                    padding: EdgeInsets.only(bottom: 20),
                    viewPadding: EdgeInsets.only(bottom: 30),
                  ),
                  child: Scaffold(
                    bottomNavigationBar: bottom,
                    body: _Probe('body', observed),
                  ),
                ),
              ).createElement()
              ..assignScheduler(DeterministicScheduler())
              ..mount(null, null);
        root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
        expect(
          root.materialise(root).nodes.values.last.frame,
          const Rect.fromLTWH(0, 0, 400, 800),
        );
        expect(observed['body']!.padding.bottom, bottom == null ? 20 : 0);
        expect(observed['body']!.viewPadding.bottom, bottom == null ? 30 : 10);
        root.deactivate();
        root.unmount();
      },
    );
  }

  test('Scaffold color updates do not measure text or emit frame changes', () {
    final scheduler = DeterministicScheduler();
    final measurement = _ScaffoldTextMeasurement();
    NativeControlRoot build(Color color) => NativeControlRoot(
      measurementService: measurement,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Scaffold(
          backgroundColor: color,
          body: const Column(children: [Text('Retained measured content')]),
        ),
      ),
    );

    final root = build(const Color(0xff123456)).createElement()
      ..assignScheduler(scheduler)
      ..mount(null, null);
    final owner = LayoutOwner();
    root.layoutNode.attach(owner);
    root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
    final before = root.materialiseIncremental(
      const NativeTreeSnapshot.empty(),
    );
    root.acknowledgePendingMutations(snapshot: before);
    expect(measurement.calls, 1);

    root.update(build(const Color(0xff654321)));
    scheduler.flush();
    owner.flushLayout();
    final after = root.materialiseIncremental(before);
    expect(measurement.calls, 1);
    expect(root.changeSet.frameChangedNodeIds, isEmpty);
    expect(after.nodes.keys.toSet(), before.nodes.keys.toSet());
    expect(root.changeSet.propertyChangedNodeIds, isNotEmpty);
    root.deactivate();
    root.unmount();
  });
}

class _ScaffoldTextMeasurement extends IntrinsicMeasurementService {
  @override
  MeasurementResult measureParagraph(ParagraphMeasurementRequest request) =>
      measure(request.text);

  int calls = 0;

  @override
  MeasurementResult measure(MeasurementRequest request) {
    calls++;
    return const MeasurementResult(size: Size(180, 24), baseline: 18);
  }

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) =>
      requests.map(measure).toList();
}

class _RetainedBody extends StatefulWidget {
  const _RetainedBody();
  static State? latest;

  @override
  State createState() => _RetainedBodyState();
}

class _RetainedBodyState extends State<_RetainedBody> {
  @override
  Widget build(BuildContext context) {
    _RetainedBody.latest = this;
    return const DecoratedBox(decoration: BoxDecoration());
  }
}

class _BottomText extends StatelessWidget {
  const _BottomText({required this.safe, required this.observed});

  final bool safe;
  final Map<String, MediaQueryData> observed;

  @override
  Widget build(BuildContext context) {
    observed['bottom'] = MediaQuery.of(context);
    const text = Text('Generic bottom slot', style: TextStyle(fontSize: 16));
    return safe ? const SafeArea(top: false, child: text) : text;
  }
}
