import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:natively_layout/natively_layout.dart';
import 'package:test/test.dart';

void main() {
  final cases = (_fixture('box-sizing-input.json') as List)
      .cast<Map<String, dynamic>>();
  final oracle = _fixture('box-sizing-oracle.json') as Map<String, dynamic>;

  for (final specification in cases) {
    final id = specification['id'] as String;
    test('Flutter 3.47.2 $id', () {
      final bounds = (specification['bounds'] as List).cast<num?>();
      final dimensions = (specification['child'] as List?)?.cast<num>();
      final factors = (specification['factors'] as List?)?.cast<num?>();
      final alignment = switch (specification['alignment']) {
        'bottomRight' => Alignment.bottomRight,
        'topStart' when specification['rtl'] == true => Alignment.topRight,
        'topStart' => Alignment.topLeft,
        _ => Alignment.center,
      };
      final node = specification['kind'] == 'ratio'
          ? AspectRatioLayoutNode(
              aspectRatio: (specification['ratio'] as num).toDouble(),
            )
          : FractionallySizedBoxLayoutNode(
              alignment: alignment,
              widthFactor: factors![0]?.toDouble(),
              heightFactor: factors[1]?.toDouble(),
            );
      final child = dimensions == null
          ? null
          : SizedBoxLayoutNode(
              width: dimensions[0].toDouble(),
              height: dimensions[1].toDouble(),
            );
      node.child = child;
      node.layout(
        BoxConstraints(
          minWidth: bounds[0]!.toDouble(),
          maxWidth: bounds[1]?.toDouble() ?? double.infinity,
          minHeight: bounds[2]!.toDouble(),
          maxHeight: bounds[3]?.toDouble() ?? double.infinity,
        ),
      );

      final output = [node.size.width, node.size.height];
      if (child != null) {
        final offset = (child.parentData! as BoxParentData).offset;
        output.addAll([
          child.size.width,
          child.size.height,
          offset.dx,
          offset.dy,
        ]);
      }
      final expected = (oracle[id] as List).cast<num>();
      expect(output, hasLength(expected.length));
      for (var i = 0; i < expected.length; i++) {
        expect(output[i], closeTo(expected[i], 0.000001));
      }
    });
  }

  test('rejects invalid ratios, factors and infinitely scaled axes', () {
    for (final ratio in <double>[0, -1, double.nan, double.infinity]) {
      expect(
        () => AspectRatioLayoutNode(aspectRatio: ratio),
        throwsArgumentError,
      );
    }
    for (final factor in <double>[-1, double.nan, double.infinity]) {
      expect(
        () => FractionallySizedBoxLayoutNode(widthFactor: factor),
        throwsArgumentError,
      );
    }
    expect(
      () =>
          AspectRatioLayoutNode(aspectRatio: 2).layout(const BoxConstraints()),
      throwsStateError,
    );
    for (final factor in <double>[0, 1]) {
      expect(
        () => FractionallySizedBoxLayoutNode(
          widthFactor: factor,
        ).layout(const BoxConstraints(maxHeight: 80)),
        throwsStateError,
      );
    }
  });

  test(
    'ratio layout stays within bounds and preserves every feasible ratio',
    () {
      final random = Random(37);
      for (var i = 0; i < 500; i++) {
        final ratio = 0.125 + random.nextDouble() * 12;
        final minWidth = random.nextDouble() * 200;
        final minHeight = random.nextDouble() * 200;
        final maxWidth = minWidth + random.nextDouble() * 250;
        final maxHeight = minHeight + random.nextDouble() * 250;
        final bounds = BoxConstraints(
          minWidth: minWidth,
          maxWidth: maxWidth,
          minHeight: minHeight,
          maxHeight: maxHeight,
        );
        final node = AspectRatioLayoutNode(aspectRatio: ratio)..layout(bounds);
        expect(node.size.width, inInclusiveRange(minWidth, maxWidth));
        expect(node.size.height, inInclusiveRange(minHeight, maxHeight));
        if (minWidth / ratio <= maxHeight && minHeight * ratio <= maxWidth) {
          expect(node.size.width, closeTo(node.size.height * ratio, 0.000001));
        }
      }
    },
  );

  final wrapCases = (_fixture('wrap-input.json') as List)
      .cast<Map<String, dynamic>>();
  final wrapResults = _fixture('wrap-oracle.json') as Map<String, dynamic>;
  for (final specification in wrapCases) {
    final id = specification['id'] as String;
    test('Flutter 3.47.2 Wrap $id', () {
      final node = WrapLayoutNode()
        ..configure(
          direction: specification['vertical'] == true
              ? Axis.vertical
              : Axis.horizontal,
          alignment: WrapAlignment.values.byName(
            specification['alignment'] as String? ?? 'start',
          ),
          spacing: (specification['spacing'] as num?)?.toDouble() ?? 0,
          runAlignment: WrapAlignment.values.byName(
            specification['runAlignment'] as String? ?? 'start',
          ),
          runSpacing: (specification['runSpacing'] as num?)?.toDouble() ?? 0,
          crossAxisAlignment: WrapCrossAlignment.values.byName(
            specification['cross'] as String? ?? 'start',
          ),
          textDirection: specification['rtl'] == true
              ? TextDirection.rtl
              : TextDirection.ltr,
          verticalDirection: specification['up'] == true
              ? VerticalDirection.up
              : VerticalDirection.down,
        );
      for (final dimensions
          in (specification['children'] as List).cast<List<dynamic>>()) {
        node.addChild(
          SizedBoxLayoutNode(
            width: (dimensions[0] as num).toDouble(),
            height: (dimensions[1] as num).toDouble(),
          ),
        );
      }
      final bounds = (specification['bounds'] as List).cast<num?>();
      node.layout(
        BoxConstraints(
          minWidth: bounds[0]!.toDouble(),
          maxWidth: bounds[1]?.toDouble() ?? double.infinity,
          minHeight: bounds[2]!.toDouble(),
          maxHeight: bounds[3]?.toDouble() ?? double.infinity,
        ),
      );

      final expected = wrapResults[id] as Map<String, dynamic>;
      final size = (expected['size'] as List).cast<num>();
      expect(node.size.width, closeTo(size[0], 0.000001));
      expect(node.size.height, closeTo(size[1], 0.000001));
      expect(
        node.hasOverflow && specification['clip'] == true,
        expected['clip'],
      );
      for (final (index, frame) in (expected['children'] as List).indexed) {
        final child = node.children[index];
        final offset = (child.parentData! as BoxParentData).offset;
        final measured = [
          offset.dx,
          offset.dy,
          child.size.width,
          child.size.height,
        ];
        for (var i = 0; i < measured.length; i++) {
          expect(measured[i], closeTo((frame as List)[i] as num, 0.000001));
        }
      }
    });
  }

  test('Wrap fails clearly when a required horizontal direction is absent', () {
    expect(
      () => WrapLayoutNode().layout(const BoxConstraints(maxWidth: 80)),
      throwsStateError,
    );
  });
}

Object _fixture(String name) {
  const folder = 'docs/tasks/remaining_public_apis_2026-12-02';
  final rootPath = File('$folder/$name');
  final file = rootPath.existsSync() ? rootPath : File('../../$folder/$name');
  return jsonDecode(file.readAsStringSync()) as Object;
}
