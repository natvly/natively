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
    final fixturesDir = Directory('tool/conformance/fixtures');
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
        final constraints = BoxConstraints(
          minWidth: (incomingConstraintsJson['min_width'] as num).toDouble(),
          maxWidth: (incomingConstraintsJson['max_width'] as num).toDouble(),
          minHeight: (incomingConstraintsJson['min_height'] as num).toDouble(),
          maxHeight: (incomingConstraintsJson['max_height'] as num).toDouble(),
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

          default:
            throw UnsupportedError(
              'Unsupported conformance primitive: $primitive',
            );
        }
      });
    }
  });
}
