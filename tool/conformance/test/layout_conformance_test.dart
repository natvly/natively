// Layout conformance runner for Natively Phase 2.
//
// Evaluates pinned Flutter oracle fixtures against Natively layout.
// Most fixtures use the repository 3.47.2 / 3.13.2 baseline; Phase 8 Stack
// fixtures use their separately pinned 3.44.8 / 3.12.2 oracle profile.

import 'dart:convert';
import 'dart:io';

import 'package:natively_conformance/conformance.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_widgets/natively_widgets.dart';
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
        // Assert the explicit oracle profile for this fixture category.
        expect(
          fixture.matchesExpectedOracleBaseline,
          isTrue,
          reason:
              'Oracle must match ${fixture.expectedOracleBaselineDescription}',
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

          case 'Stack':
            _runAndVerifyStack(
              params,
              constraints,
              fixture,
              jsonMap['expected_result'] as Map<String, dynamic>,
            );

          case 'Container':
            _runAndVerifyContainer(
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
    } else if (childType == 'nested_stack') {
      childNode = _buildStackNode(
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
      _verifyNodeGeometry(
        node.children[i],
        children[i] as Map<String, dynamic>,
      );
    }
  }
}

void _verifyNodeGeometry(
  LayoutNode node,
  Map<String, dynamic> expected, {
  bool root = false,
}) {
  if (node is FlexLayoutNode) {
    _verifyFlexGeometry(node, expected, root: root);
  } else if (node is StackLayoutNode) {
    _verifyStackGeometry(node, expected, root: root);
  } else {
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
      expect(
        offset.dx,
        closeTo((expected['offset_x'] as num).toDouble(), 0.001),
      );
      expect(
        offset.dy,
        closeTo((expected['offset_y'] as num).toDouble(), 0.001),
      );
    }
  }
}

StackLayoutNode _buildStackNode(Map<String, dynamic> params) {
  final alignmentStr = params['alignment'] as String? ?? 'topLeft';
  final alignment = switch (alignmentStr) {
    'topLeft' => Alignment.topLeft,
    'topCenter' => Alignment.topCenter,
    'topRight' => Alignment.topRight,
    'centerLeft' => Alignment.centerLeft,
    'center' => Alignment.center,
    'centerRight' => Alignment.centerRight,
    'bottomLeft' => Alignment.bottomLeft,
    'bottomCenter' => Alignment.bottomCenter,
    'bottomRight' => Alignment.bottomRight,
    _ => Alignment.topLeft,
  };

  final fitStr = params['fit'] as String? ?? 'loose';
  final fit = switch (fitStr) {
    'loose' => StackFit.loose,
    'expand' => StackFit.expand,
    'passthrough' => StackFit.passthrough,
    _ => StackFit.loose,
  };

  final node = StackLayoutNode(alignment: alignment, fit: fit);

  final rawChildren = params['children'] as List<dynamic>? ?? [];
  for (final rawChild in rawChildren) {
    if (rawChild is! Map<String, dynamic>) continue;
    final childType = rawChild['type'] as String? ?? 'fixed';
    final LayoutNode childNode;
    if (childType == 'nested_stack') {
      childNode = _buildStackNode(
        rawChild['parameters'] as Map<String, dynamic>? ?? {},
      );
    } else if (childType == 'nested_row' ||
        childType == 'nested_column' ||
        childType == 'nested_flex') {
      final prim = childType == 'nested_row'
          ? 'Row'
          : (childType == 'nested_column'
                ? 'Column'
                : (rawChild['primitive'] as String? ?? 'Flex'));
      childNode = _buildFlexNode(
        prim,
        rawChild['parameters'] as Map<String, dynamic>? ?? {},
      );
    } else {
      final childW =
          (rawChild['child_width'] as num?)?.toDouble() ??
          (rawChild['positioned'] != true
              ? (rawChild['width'] as num?)?.toDouble()
              : null);
      final childH =
          (rawChild['child_height'] as num?)?.toDouble() ??
          (rawChild['positioned'] != true
              ? (rawChild['height'] as num?)?.toDouble()
              : null);
      childNode = SizedBoxLayoutNode(width: childW, height: childH);
    }

    final isPositioned = rawChild['positioned'] as bool? ?? false;
    final parentData = StackParentData();
    if (isPositioned) {
      parentData.left = (rawChild['left'] as num?)?.toDouble();
      parentData.top = (rawChild['top'] as num?)?.toDouble();
      parentData.right = (rawChild['right'] as num?)?.toDouble();
      parentData.bottom = (rawChild['bottom'] as num?)?.toDouble();
      if (rawChild.containsKey('width')) {
        parentData.width = (rawChild['width'] as num?)?.toDouble();
      }
      if (rawChild.containsKey('height')) {
        parentData.height = (rawChild['height'] as num?)?.toDouble();
      }
    }
    childNode.parentData = parentData;
    node.add(childNode);
  }

  return node;
}

void _runAndVerifyStack(
  Map<String, dynamic> params,
  BoxConstraints constraints,
  ConformanceFixture fixture,
  Map<String, dynamic> expected,
) {
  if (fixture.expectedResult.isError) {
    expect(
      () {
        final node = _buildStackNode(params);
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

  final node = _buildStackNode(params);
  final owner = LayoutOwner();
  node.attach(owner);
  node.layout(constraints);

  _verifyStackGeometry(node, expected, root: true);
}

void _verifyStackGeometry(
  StackLayoutNode node,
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
  final children = expected['children'] as List<dynamic>? ?? const <dynamic>[];
  expect(node.childCount, children.length);
  for (var i = 0; i < children.length; i++) {
    _verifyNodeGeometry(node.children[i], children[i] as Map<String, dynamic>);
  }
}

Widget _buildContainerWidget(Map<String, dynamic> params) {
  final width = (params['width'] as num?)?.toDouble();
  final height = (params['height'] as num?)?.toDouble();

  final alignmentStr = params['alignment'] as String?;
  final alignment = alignmentStr == null
      ? null
      : switch (alignmentStr) {
          'center' => Alignment.center,
          'topLeft' => Alignment.topLeft,
          'topRight' => Alignment.topRight,
          'bottomLeft' => Alignment.bottomLeft,
          'bottomRight' => Alignment.bottomRight,
          'topCenter' => Alignment.topCenter,
          'bottomCenter' => Alignment.bottomCenter,
          'centerLeft' => Alignment.centerLeft,
          'centerRight' => Alignment.centerRight,
          _ => Alignment.center,
        };

  EdgeInsets? padding;
  if (params.containsKey('padding')) {
    final p = params['padding'];
    if (p is num) {
      padding = EdgeInsets.all(p.toDouble());
    } else if (p is Map<String, dynamic>) {
      padding = EdgeInsets.fromLTRB(
        (p['left'] as num?)?.toDouble() ?? 0.0,
        (p['top'] as num?)?.toDouble() ?? 0.0,
        (p['right'] as num?)?.toDouble() ?? 0.0,
        (p['bottom'] as num?)?.toDouble() ?? 0.0,
      );
    }
  }

  EdgeInsets? margin;
  if (params.containsKey('margin')) {
    final m = params['margin'];
    if (m is num) {
      margin = EdgeInsets.all(m.toDouble());
    } else if (m is Map<String, dynamic>) {
      margin = EdgeInsets.fromLTRB(
        (m['left'] as num?)?.toDouble() ?? 0.0,
        (m['top'] as num?)?.toDouble() ?? 0.0,
        (m['right'] as num?)?.toDouble() ?? 0.0,
        (m['bottom'] as num?)?.toDouble() ?? 0.0,
      );
    }
  }

  BoxDecoration? decoration;
  if (params.containsKey('decoration')) {
    final d = params['decoration'] as Map<String, dynamic>;
    Border? border;
    if (d.containsKey('border_width')) {
      border = Border.all(width: (d['border_width'] as num).toDouble());
    }
    BorderRadius? borderRadius;
    if (d.containsKey('border_radius')) {
      borderRadius = BorderRadius.circular(
        (d['border_radius'] as num).toDouble(),
      );
    }
    decoration = BoxDecoration(border: border, borderRadius: borderRadius);
  }

  BoxConstraints? boxConstraints;
  if (params.containsKey('constraints')) {
    final c = params['constraints'] as Map<String, dynamic>;
    boxConstraints = BoxConstraints(
      minWidth: (c['min_width'] as num?)?.toDouble() ?? 0.0,
      maxWidth: c['max_width'] == 'infinity' || c['max_width'] == null
          ? double.infinity
          : (c['max_width'] as num).toDouble(),
      minHeight: (c['min_height'] as num?)?.toDouble() ?? 0.0,
      maxHeight: c['max_height'] == 'infinity' || c['max_height'] == null
          ? double.infinity
          : (c['max_height'] as num).toDouble(),
    );
  }

  Widget? child;
  if (params.containsKey('child')) {
    final rawChild = params['child'] as Map<String, dynamic>;
    final childType = rawChild['type'] as String? ?? 'fixed';
    if (childType == 'nested_container') {
      child = _buildContainerWidget(
        rawChild['parameters'] as Map<String, dynamic>? ?? {},
      );
    } else {
      final childW = (rawChild['width'] as num?)?.toDouble();
      final childH = (rawChild['height'] as num?)?.toDouble();
      child = SizedBox(width: childW, height: childH);
    }
  }

  return Container(
    width: width,
    height: height,
    alignment: alignment,
    padding: padding,
    margin: margin,
    decoration: decoration,
    constraints: boxConstraints,
    child: child,
  );
}

void _runAndVerifyContainer(
  Map<String, dynamic> params,
  BoxConstraints constraints,
  ConformanceFixture fixture,
  Map<String, dynamic> expected,
) {
  final widget = _buildContainerWidget(params);
  final root = NativeControlRoot(child: widget).createElement();
  final owner = LayoutOwner();
  root.mount(null, null);
  root.layoutNode.attach(owner);
  root.layoutNode.layout(constraints);

  final resolvedSize = root.layoutNode.size;
  expect(
    resolvedSize.width,
    closeTo((expected['width'] as num).toDouble(), 0.001),
  );
  expect(
    resolvedSize.height,
    closeTo((expected['height'] as num).toDouble(), 0.001),
  );
}
