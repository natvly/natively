// Layout conformance runner for Natively Phase 2.
//
// Evaluates externally recorded Flutter 3.47.2 / Dart 3.13.2 fixtures against Natively layout.

import 'dart:convert';
import 'dart:io';

import 'package:natively_conformance/conformance.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:test/test.dart';

void main() {
  group('Flutter Conformance Harness (Phase 2 Layout)', () {
    final fixturesDir = Directory('tool/conformance/fixtures').existsSync()
        ? Directory('tool/conformance/fixtures')
        : Directory('fixtures');
    assert(fixturesDir.existsSync(), 'Fixtures directory must exist');

    final fixtureFiles =
        fixturesDir
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.json'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));

    for (final file in fixtureFiles) {
      final jsonMap =
          jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      final fixture = ConformanceFixture.fromJson(jsonMap);

      test('Fixture ${fixture.id}: ${fixture.description}', () {
        // Assert oracle baseline compliance
        expect(
          fixture.oracle.matchesPinnedBaseline,
          isTrue,
          reason:
              'Oracle must match pinned Flutter 3.47.2 / Dart 3.13.2 baseline',
        );

        final incomingConstraintsJson =
            fixture.input['incoming_constraints'] as Map<String, dynamic>;
        final maxW = incomingConstraintsJson['max_width'];
        final maxH = incomingConstraintsJson['max_height'];
        final constraints = BoxConstraints(
          minWidth: (incomingConstraintsJson['min_width'] as num).toDouble(),
          maxWidth: maxW == 'infinity' || maxW == null
              ? double.infinity
              : (maxW as num).toDouble(),
          minHeight: (incomingConstraintsJson['min_height'] as num).toDouble(),
          maxHeight: maxH == 'infinity' || maxH == null
              ? double.infinity
              : (maxH as num).toDouble(),
        );

        final primitive = fixture.input['primitive'] as String;
        final params =
            fixture.input['parameters'] as Map<String, dynamic>? ?? {};

        switch (primitive) {
          case 'SizedBox':
            final node = SizedBoxLayoutNode(
              width: (params['width'] as num?)?.toDouble(),
              height: (params['height'] as num?)?.toDouble(),
            );
            final owner = LayoutOwner();
            node.attach(owner);
            node.layout(constraints);

            expect(node.size.width, fixture.expectedResult.width);
            expect(node.size.height, fixture.expectedResult.height);

          case 'Padding':
            final left = (params['padding_left'] as num).toDouble();
            final top = (params['padding_top'] as num).toDouble();
            final right = (params['padding_right'] as num).toDouble();
            final bottom = (params['padding_bottom'] as num).toDouble();
            final childW = (params['child_width'] as num).toDouble();
            final childH = (params['child_height'] as num).toDouble();

            final node = PaddingLayoutNode(
              padding: EdgeInsets.fromLTRB(left, top, right, bottom),
            );
            final child = SizedBoxLayoutNode(width: childW, height: childH);
            node.child = child;

            final owner = LayoutOwner();
            node.attach(owner);
            node.layout(constraints);

            expect(node.size.width, fixture.expectedResult.width);
            expect(node.size.height, fixture.expectedResult.height);
            final childOffset = (child.parentData! as BoxParentData).offset;
            expect(childOffset.dx, fixture.expectedResult.offsetX);
            expect(childOffset.dy, fixture.expectedResult.offsetY);

          case 'Align':
            final alignX = (params['alignment_x'] as num).toDouble();
            final alignY = (params['alignment_y'] as num).toDouble();
            final childW = (params['child_width'] as num).toDouble();
            final childH = (params['child_height'] as num).toDouble();

            final node = AlignLayoutNode(alignment: Alignment(alignX, alignY));
            final child = SizedBoxLayoutNode(width: childW, height: childH);
            node.child = child;

            final owner = LayoutOwner();
            node.attach(owner);
            node.layout(constraints);

            expect(node.size.width, fixture.expectedResult.width);
            expect(node.size.height, fixture.expectedResult.height);
            final childOffset = (child.parentData! as BoxParentData).offset;
            expect(childOffset.dx, fixture.expectedResult.offsetX);
            expect(childOffset.dy, fixture.expectedResult.offsetY);

          case 'NestedAcceptance':
            final outerW = (params['outer_width'] as num).toDouble();
            final outerH = (params['outer_height'] as num).toDouble();
            final p = (params['padding'] as num).toDouble();
            final innerW = (params['inner_width'] as num).toDouble();
            final innerH = (params['inner_height'] as num).toDouble();

            final outer = SizedBoxLayoutNode(width: outerW, height: outerH);
            final padding = PaddingLayoutNode(padding: EdgeInsets.all(p));
            final center = CenterLayoutNode();
            final inner = SizedBoxLayoutNode(width: innerW, height: innerH);

            outer.child = padding;
            padding.child = center;
            center.child = inner;

            final owner = LayoutOwner();
            outer.attach(owner);
            outer.layout(constraints);

            expect(outer.size.width, fixture.expectedResult.width);
            expect(outer.size.height, fixture.expectedResult.height);

            final paddingOffset = (padding.parentData! as BoxParentData).offset;
            final centerOffset = (center.parentData! as BoxParentData).offset;
            final innerOffset = (inner.parentData! as BoxParentData).offset;
            final accumulated = paddingOffset + centerOffset + innerOffset;

            expect(accumulated.dx, fixture.expectedResult.offsetX);
            expect(accumulated.dy, fixture.expectedResult.offsetY);

          case 'Flex':
          case 'Row':
          case 'Column':
            _runAndVerifyFlex(
              primitive,
              params,
              constraints,
              fixture,
              jsonMap['expected_result'] as Map<String, dynamic>,
            );

          default:
            throw UnsupportedError(
              'Unsupported conformance primitive: $primitive',
            );
        }
      });
    }
  });
}

FlexLayoutNode _buildFlexNode(String primitive, Map<String, dynamic> params) {
  Axis direction;
  if (primitive == 'Row') {
    direction = Axis.horizontal;
  } else if (primitive == 'Column') {
    direction = Axis.vertical;
  } else {
    final dirStr = params['direction'] as String? ?? 'horizontal';
    direction = dirStr == 'vertical' ? Axis.vertical : Axis.horizontal;
  }

  MainAxisAlignment mainAxisAlignment = MainAxisAlignment.start;
  switch (params['main_axis_alignment'] as String?) {
    case 'start':
      mainAxisAlignment = MainAxisAlignment.start;
    case 'end':
      mainAxisAlignment = MainAxisAlignment.end;
    case 'center':
      mainAxisAlignment = MainAxisAlignment.center;
    case 'spaceBetween':
      mainAxisAlignment = MainAxisAlignment.spaceBetween;
    case 'spaceAround':
      mainAxisAlignment = MainAxisAlignment.spaceAround;
    case 'spaceEvenly':
      mainAxisAlignment = MainAxisAlignment.spaceEvenly;
  }

  CrossAxisAlignment crossAxisAlignment = CrossAxisAlignment.center;
  switch (params['cross_axis_alignment'] as String?) {
    case 'start':
      crossAxisAlignment = CrossAxisAlignment.start;
    case 'end':
      crossAxisAlignment = CrossAxisAlignment.end;
    case 'center':
      crossAxisAlignment = CrossAxisAlignment.center;
    case 'stretch':
      crossAxisAlignment = CrossAxisAlignment.stretch;
    case 'baseline':
      crossAxisAlignment = CrossAxisAlignment.baseline;
  }

  MainAxisSize mainAxisSize = MainAxisSize.max;
  switch (params['main_axis_size'] as String?) {
    case 'min':
      mainAxisSize = MainAxisSize.min;
    case 'max':
      mainAxisSize = MainAxisSize.max;
  }

  final spacing = (params['spacing'] as num?)?.toDouble() ?? 0.0;
  final textDirection = switch (params['text_direction']) {
    'rtl' => TextDirection.rtl,
    'ltr' => TextDirection.ltr,
    _ => null,
  };
  final verticalDirection = params['vertical_direction'] == 'up'
      ? VerticalDirection.up
      : VerticalDirection.down;

  final node = FlexLayoutNode(
    direction: direction,
    mainAxisAlignment: mainAxisAlignment,
    crossAxisAlignment: crossAxisAlignment,
    mainAxisSize: mainAxisSize,
    spacing: spacing,
    textDirection: textDirection,
    verticalDirection: verticalDirection,
  );

  final rawChildren = params['children'] as List<dynamic>? ?? [];
  for (final rawChild in rawChildren) {
    if (rawChild is! Map<String, dynamic>) continue;
    final childType = rawChild['type'] as String? ?? 'fixed';
    final LayoutNode childNode;
    if (childType == 'nested_flex') {
      childNode = _buildFlexNode(
        rawChild['primitive'] as String? ?? 'Flex',
        rawChild['parameters'] as Map<String, dynamic>? ?? {},
      );
    } else {
      final w = (rawChild['width'] as num?)?.toDouble();
      final h = (rawChild['height'] as num?)?.toDouble();
      childNode = SizedBoxLayoutNode(width: w, height: h);
    }

    final flex =
        (rawChild['flex'] as num?)?.toInt() ??
        (childType == 'expanded' ? 1 : 0);
    final fitStr = rawChild['fit'] as String?;
    final fit = fitStr == 'tight'
        ? FlexFit.tight
        : (fitStr == 'loose'
              ? FlexFit.loose
              : (childType == 'expanded' ? FlexFit.tight : FlexFit.loose));

    final parentData = FlexParentData()
      ..flex = flex
      ..fit = fit;
    childNode.parentData = parentData;
    node.add(childNode);
  }

  return node;
}

void _runAndVerifyFlex(
  String primitive,
  Map<String, dynamic> params,
  BoxConstraints constraints,
  ConformanceFixture fixture,
  Map<String, dynamic> expected,
) {
  if (fixture.expectedResult.isError) {
    expect(
      () {
        final node = _buildFlexNode(primitive, params);
        final owner = LayoutOwner();
        node.attach(owner);
        node.layout(constraints);
      },
      throwsA(
        predicate((e) {
          if (fixture.expectedResult.errorMessageContains != null) {
            return e.toString().contains(
              fixture.expectedResult.errorMessageContains!,
            );
          }
          return true;
        }),
      ),
    );
    return;
  }

  final node = _buildFlexNode(primitive, params);
  final owner = LayoutOwner();
  node.attach(owner);
  node.layout(constraints);

  _verifyFlexGeometry(node, expected, root: true);
}

void _verifyFlexGeometry(
  LayoutNode node,
  Map<String, dynamic> expected, {
  bool root = false,
}) {
  expect(
    node.size.width,
    closeTo((expected['width'] as num).toDouble(), 0.001),
  );
  expect(
    node.size.height,
    closeTo((expected['height'] as num).toDouble(), 0.001),
  );
  final input = expected['incoming_constraints'] as Map<String, dynamic>?;
  if (input != null) {
    final c = node.constraints!;
    Object number(double value) => value.isInfinite ? 'infinity' : value;
    expect({
      'min_width': number(c.minWidth),
      'max_width': number(c.maxWidth),
      'min_height': number(c.minHeight),
      'max_height': number(c.maxHeight),
    }, input);
  }
  if (!root) {
    final offset = (node.parentData! as BoxParentData).offset;
    expect(offset.dx, closeTo((expected['offset_x'] as num).toDouble(), 0.001));
    expect(offset.dy, closeTo((expected['offset_y'] as num).toDouble(), 0.001));
  }
  if (node is FlexLayoutNode) {
    final children = expected['children'] as List<dynamic>;
    expect(node.childCount, children.length);
    for (var i = 0; i < children.length; i++) {
      _verifyFlexGeometry(
        node.children[i],
        children[i] as Map<String, dynamic>,
      );
    }
  }
}
