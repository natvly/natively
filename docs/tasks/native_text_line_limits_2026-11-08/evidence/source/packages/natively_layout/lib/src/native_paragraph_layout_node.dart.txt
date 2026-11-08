// ignore_for_file: prefer_initializing_formals

import 'dart:math' as math;

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_geometry/natively_geometry.dart';

import 'intrinsic_measurement.dart';

/// Configured native paragraph measurement through the existing intrinsic cache.
/// Ordinary text uses bounded allocation with independent native glyph paint;
/// trailing-text composition retains its separate final-line metrics contract.
class NativeParagraphLayoutNode extends IntrinsicLeafLayoutNode {
  NativeParagraphLayoutNode({
    required super.content,
    required super.measurementService,
    required ConfiguredButtonMeasurementContext? context,
    required int alignment,
    required TextDirection direction,
    super.fontSize,
    super.fontWeight,
    super.fontStyle,
    super.fontFamily,
    super.textScaleFactor,
    super.runs,
    super.maxLines,
    bool? paragraphSoftWrap,
    int paragraphOverflow = 0,
    super.onLayout,
  }) : _context = context,
       _alignment = alignment,
       _direction = direction,
       _paragraphSoftWrap = paragraphSoftWrap,
       _paragraphOverflow = paragraphOverflow;

  ConfiguredButtonMeasurementContext? _context;
  bool? _paragraphSoftWrap;
  int _paragraphOverflow;
  int _alignment;
  TextDirection _direction;
  MeasurementResult? _result;

  NativeParagraphMetrics get paragraph => _result!.paragraph!;

  @override
  double? get alphabeticBaseline => _result?.baseline;

  void configure({
    required ConfiguredButtonMeasurementContext? context,
    required int alignment,
    required TextDirection direction,
    bool? paragraphSoftWrap,
    int paragraphOverflow = 0,
  }) {
    if (_context == context &&
        _alignment == alignment &&
        _direction == direction &&
        _paragraphSoftWrap == paragraphSoftWrap &&
        _paragraphOverflow == paragraphOverflow) {
      return;
    }

    _context = context;
    _alignment = alignment;
    _direction = direction;
    _paragraphSoftWrap = paragraphSoftWrap;
    _paragraphOverflow = paragraphOverflow;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final incoming = constraints!;
    final options = _paragraphSoftWrap != null;
    if (!options && _context?.paragraphMetricsVersion != 1) {
      throw UnsupportedError(
        'TextWithTrailing requires native paragraph metrics 1.',
      );
    }

    MeasurementResult measure(double width) =>
        measurementService.measureParagraph(
          ParagraphMeasurementRequest(
            text: MeasurementRequest(
              content: content,
              fontSize: fontSize,
              fontFamily: fontFamily,
              fontWeight: fontWeight,
              fontStyle: fontStyle,
              textScaleFactor: textScaleFactor,
              maxWidth: width,
              maxLines: maxLines,
              runs: runs,
            ),
            context: _context,
            alignment: _alignment,
            direction: _direction,
            softWrap: _paragraphSoftWrap,
            overflow: _paragraphOverflow,
          ),
        );

    var measured = measure(incoming.maxWidth);
    final width = incoming.constrainWidth(measured.size.width);
    // Alignment and bidi positions must describe the actual allocated width,
    // including shrink-wrapped short text and parent-imposed expansion.
    if (!options && width != incoming.maxWidth) measured = measure(width);
    if (!options && measured.paragraph == null) {
      throw StateError('Native paragraph measurement omitted line geometry.');
    }

    _result = measured;
    size = incoming.constrain(Size(width, measured.size.height));
    onLayout?.call();
  }

  double get occupiedTrailingExtent => _direction == TextDirection.ltr
      ? paragraph.right
      : math.max(0, size.width - paragraph.left);
}
