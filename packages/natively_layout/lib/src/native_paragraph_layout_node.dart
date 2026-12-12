// ignore_for_file: prefer_initializing_formals

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_geometry/natively_geometry.dart';

import 'intrinsic_measurement.dart';
import 'layout_node.dart';

/// Configured native paragraph measurement through the existing intrinsic cache.
/// Ordinary text uses bounded allocation with independent native glyph paint;
/// passive read-only text can also supply the native final-line geometry.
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
    bool measureFinalLine = true,
    super.onLayout,
  }) : _context = context,
       _alignment = alignment,
       _direction = direction,
       _paragraphSoftWrap = paragraphSoftWrap,
       _paragraphOverflow = paragraphOverflow,
       _measureFinalLine = measureFinalLine;

  ConfiguredButtonMeasurementContext? _context;
  bool? _paragraphSoftWrap;
  int _paragraphOverflow;
  bool _measureFinalLine;
  int _alignment;
  TextDirection _direction;
  MeasurementResult? _result;

  NativeParagraphMetrics get paragraph =>
      _result?.paragraph ??
      (throw StateError('Layout did not provide native final-line geometry.'));

  @override
  double? get alphabeticBaseline {
    final result = _result;
    return result == null ? super.alphabeticBaseline : result.baseline;
  }

  @override
  LayoutNode? copyIsolatedLeaf() {
    if (runtimeType != NativeParagraphLayoutNode ||
        _context?.platform != 1 ||
        _paragraphSoftWrap == null) {
      return null;
    }
    return NativeParagraphLayoutNode(
      content: content,
      measurementService: measurementService,
      context: _context,
      alignment: _alignment,
      direction: _direction,
      fontSize: fontSize,
      fontWeight: fontWeight,
      fontStyle: fontStyle,
      fontFamily: fontFamily,
      textScaleFactor: textScaleFactor,
      runs: runs,
      maxLines: maxLines,
      paragraphSoftWrap: _paragraphSoftWrap,
      paragraphOverflow: _paragraphOverflow,
      measureFinalLine: _measureFinalLine,
    );
  }

  void configure({
    required ConfiguredButtonMeasurementContext? context,
    required int alignment,
    required TextDirection direction,
    bool? paragraphSoftWrap,
    int paragraphOverflow = 0,
    bool measureFinalLine = true,
  }) {
    if (_context == context &&
        _alignment == alignment &&
        _direction == direction &&
        _paragraphSoftWrap == paragraphSoftWrap &&
        _paragraphOverflow == paragraphOverflow &&
        _measureFinalLine == measureFinalLine) {
      return;
    }

    _context = context;
    _alignment = alignment;
    _direction = direction;
    _paragraphSoftWrap = paragraphSoftWrap;
    _paragraphOverflow = paragraphOverflow;
    _measureFinalLine = measureFinalLine;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final options = _paragraphSoftWrap != null;
    if (!options && !_measureFinalLine) {
      _result = null;
      super.performLayout();
      return;
    }

    final incoming = constraints!;
    if (!options && _context?.paragraphMetricsVersion != 1) {
      throw UnsupportedError(
        'Native final-line geometry requires paragraph metrics capability 1.',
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
}
