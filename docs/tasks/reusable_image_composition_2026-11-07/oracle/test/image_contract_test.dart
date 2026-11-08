import 'dart:convert';
import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('record independent pinned RenderImage sizing cases', () async {
    final pixels = await createTestImage(width: 120, height: 60, cache: false);
    final records = <Map<String, Object?>>[];

    void record(
      String name,
      BoxConstraints constraints,
      Size expected, {
      bool ready = true,
      double? width,
      double? height,
      double scale = 1,
      BoxFit? fit,
    }) {
      final render = RenderImage(
        image: ready ? pixels.clone() : null,
        width: width,
        height: height,
        scale: scale,
        fit: fit,
      );

      try {
        final dry = render.getDryLayout(constraints);
        render.layout(constraints);
        expect(render.size, expected, reason: name);
        expect(dry, expected, reason: '$name dry layout');
        expect(constraints.isSatisfiedBy(render.size), isTrue, reason: name);

        records.add({
          'name': name,
          'constraints': {
            'minWidth': constraints.minWidth,
            'maxWidth': constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : null,
            'minHeight': constraints.minHeight,
            'maxHeight': constraints.maxHeight.isFinite
                ? constraints.maxHeight
                : null,
          },
          'pixelWidth': ready ? 120 : null,
          'pixelHeight': ready ? 60 : null,
          'scale': scale,
          'width': width,
          'height': height,
          'fit': fit?.name,
          'result': [render.size.width, render.size.height],
        });
      } finally {
        render.dispose();
      }
    }

    try {
      record('pending_loose', const BoxConstraints(), Size.zero, ready: false);
      record(
        'pending_minima',
        const BoxConstraints(
          minWidth: 10,
          minHeight: 5,
          maxWidth: 100,
          maxHeight: 80,
        ),
        const Size(10, 5),
        ready: false,
      );
      record(
        'pending_one_dimension',
        const BoxConstraints(),
        const Size(48, 0),
        ready: false,
        width: 48,
      );
      record(
        'pending_tight',
        const BoxConstraints.tightFor(width: 48, height: 48),
        const Size(48, 48),
        ready: false,
      );
      record(
        'intrinsic_unbounded',
        const BoxConstraints(),
        const Size(120, 60),
      );
      record(
        'intrinsic_scaled',
        const BoxConstraints(),
        const Size(60, 30),
        scale: 2,
      );
      record(
        'one_width',
        const BoxConstraints(),
        const Size(48, 24),
        width: 48,
      );
      record(
        'one_height',
        const BoxConstraints(),
        const Size(96, 48),
        height: 48,
      );
      record(
        'both_dimensions',
        const BoxConstraints(),
        const Size(48, 48),
        width: 48,
        height: 48,
      );
      record(
        'parent_maximum',
        const BoxConstraints(maxWidth: 60, maxHeight: 100),
        const Size(60, 30),
      );
      record(
        'parent_minimum',
        const BoxConstraints(minWidth: 150, maxWidth: 200, maxHeight: 200),
        const Size(150, 75),
      );
      record(
        'conflicting_aspect_constraints',
        const BoxConstraints(minHeight: 100, maxHeight: 100, maxWidth: 150),
        const Size(150, 100),
      );
      record(
        'parent_overrides_requested_width',
        const BoxConstraints(maxWidth: 50, maxHeight: 100),
        const Size(50, 25),
        width: 80,
      );
      record(
        'explicit_zero_height',
        const BoxConstraints(),
        Size.zero,
        height: 0,
      );

      for (final fit in BoxFit.values) {
        record(
          'fit_does_not_change_layout_${fit.name}',
          const BoxConstraints(maxWidth: 80, maxHeight: 80),
          const Size(80, 40),
          fit: fit,
        );
      }
    } finally {
      pixels.dispose();
    }

    final output = File('../evidence/flutter-image-sizing.json');
    output.parent.createSync(recursive: true);
    output.writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert({'flutter_version': '3.47.2', 'dart_version': '3.13.2', 'framework_revision': 'd3b14c876900e553bc736ca19295fc09e3853e8e', 'engine_revision': 'a804b261645ef8c13eb3d5c44a5c2fb0340c5539', 'fixture_schema_version': 1, 'generation_date': '2026-11-07', 'unbounded_maximum_encoding': null, 'source': 'Flutter RenderImage; not Natively implementation output', 'cases': records})}\n',
    );
  });

  test('public constructor defaults and exact/variant asset distinction', () {
    final network = Image.network('https://example.invalid/profile.png');
    expect(network.image, isA<NetworkImage>());
    expect((network.image as NetworkImage).scale, 1);
    expect(network.fit, isNull);
    expect(network.alignment, Alignment.center);
    expect(network.excludeFromSemantics, isFalse);
    expect(network.matchTextDirection, isFalse);
    expect(network.gaplessPlayback, isFalse);
    expect(network.repeat, ImageRepeat.noRepeat);
    expect(network.filterQuality, FilterQuality.medium);
    expect(network.isAntiAlias, isFalse);

    final variant = Image.asset('assets/profile.png');
    final exact = Image.asset('assets/profile.png', scale: 2);
    expect(variant.image, isA<AssetImage>());
    expect(exact.image, isA<ExactAssetImage>());
    expect((exact.image as ExactAssetImage).scale, 2);
    expect(variant.loadingBuilder, isNull);
    expect(exact.loadingBuilder, isNull);
  });

  test('fit rectangles and directional alignment are independently recorded', () {
    const input = Size(120, 60);
    const output = Size(48, 48);
    final records = <Map<String, Object?>>[];

    for (final fit in BoxFit.values) {
      final sizes = applyBoxFit(fit, input, output);
      for (final direction in TextDirection.values) {
        final alignment = AlignmentDirectional.centerStart.resolve(direction);
        final source = alignment.inscribe(sizes.source, Offset.zero & input);
        final destination = alignment.inscribe(
          sizes.destination,
          Offset.zero & output,
        );
        records.add({
          'fit': fit.name,
          'direction': direction.name,
          'alignment': [alignment.x, alignment.y],
          'source': [source.left, source.top, source.width, source.height],
          'destination': [
            destination.left,
            destination.top,
            destination.width,
            destination.height,
          ],
        });
      }
    }

    // Independent manually reasoned checks for the avatar's central cover crop.
    final cover = applyBoxFit(BoxFit.cover, input, output);
    expect(cover.source, const Size(60, 60));
    expect(cover.destination, output);
    expect(
      Alignment.center.inscribe(cover.source, Offset.zero & input),
      const Rect.fromLTWH(30, 0, 60, 60),
    );
    final contain = applyBoxFit(BoxFit.contain, input, output);
    expect(contain.source, input);
    expect(contain.destination, const Size(48, 24));

    File('../evidence/flutter-image-fit.json').writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert({
        'flutter_version': '3.47.2',
        'dart_version': '3.13.2',
        'fixture_schema_version': 1,
        'generation_date': '2026-11-07',
        'input': [120, 60],
        'output': [48, 48],
        'cases': records,
      })}\n',
    );
  });
}
