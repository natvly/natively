// ignore_for_file: prefer_initializing_formals

import 'dart:math' as math;

import 'package:natively_geometry/natively_geometry.dart';

import 'box_constraints.dart';
import 'flex_enums.dart';
import 'layout_node.dart';
import 'multi_child_layout_node.dart';
import 'native_paragraph_layout_node.dart';
import 'parent_data.dart';

/// Positions passive metadata using the final line of a native paragraph.
class TrailingTextLayoutNode extends MultiChildLayoutNode {
  TrailingTextLayoutNode({
    double gap = 0,
    TextDirection direction = TextDirection.ltr,
  }) : _gap = gap,
       _direction = direction {
    if (!gap.isFinite || gap < 0) throw ArgumentError.value(gap, 'gap');
  }

  double _gap;
  TextDirection _direction;

  set gap(double value) {
    if (!value.isFinite || value < 0) throw ArgumentError.value(value, 'gap');
    if (_gap == value) return;
    _gap = value;
    markNeedsLayout();
  }

  set direction(TextDirection value) {
    if (_direction == value) return;
    _direction = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(LayoutNode child) {
    if (child.parentData is! BoxParentData) child.parentData = BoxParentData();
  }

  @override
  void performLayout() {
    final incoming = constraints!;
    if (!incoming.hasBoundedWidth || childCount != 2) {
      throw StateError(
        'TextWithTrailing requires bounded width and two children.',
      );
    }
    final body = children[0];
    if (body is! NativeParagraphLayoutNode) {
      throw StateError('TextWithTrailing requires its native paragraph owner.');
    }
    final trailing = children[1];
    final loose = BoxConstraints(maxWidth: incoming.maxWidth);
    body.layout(loose, parentUsesSize: true);
    trailing.layout(loose, parentUsesSize: true);

    final naturalWidth = math.max(body.size.width, trailing.size.width);
    final inlineWidth = math.max(
      naturalWidth,
      body.occupiedTrailingExtent + _gap + trailing.size.width,
    );
    final width = incoming.constrainWidth(inlineWidth);
    body.layout(BoxConstraints.tightFor(width: width), parentUsesSize: true);

    final line = body.paragraph;
    final x = _direction == TextDirection.ltr
        ? width - trailing.size.width
        : 0.0;
    final fits = _direction == TextDirection.ltr
        ? line.right + _gap <= x
        : trailing.size.width + _gap <= line.left;
    final trailingBaseline = trailing.alphabeticBaseline;
    final inlineY = trailingBaseline == null
        ? line.bottom - trailing.size.height
        : line.baseline - trailingBaseline;

    double y;
    if (fits && inlineY >= 0) {
      y = inlineY;
    } else {
      // Retain the same body/footer nodes when the metadata needs another line.
      final wrappedWidth = incoming.constrainWidth(naturalWidth);
      body.layout(
        BoxConstraints.tightFor(width: wrappedWidth),
        parentUsesSize: true,
      );
      y = body.size.height + _gap;
    }

    final actualWidth = body.size.width;
    (body.parentData as BoxParentData).offset = Offset.zero;
    (trailing.parentData as BoxParentData).offset = Offset(
      _direction == TextDirection.ltr ? actualWidth - trailing.size.width : 0,
      y,
    );
    size = incoming.constrain(
      Size(actualWidth, math.max(body.size.height, y + trailing.size.height)),
    );
  }
}
