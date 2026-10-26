// Canonical binary wire encoder for Natively text measurement requests.
//
// Conforms to docs/FFI_ABI.md and ADR-0012.

import 'dart:convert';
import 'dart:typed_data';

import 'measurement_decoder.dart';
import 'measurement_protocol.dart';

/// Tagged whole-control fitting input. No text sentinel or appearance-only fields.
class NativeConfiguredButtonRequest {
  const NativeConfiguredButtonRequest({
    required this.context,
    required this.title,
    this.family = 1,
    this.style = 1,
    this.fontFamily = '',
    this.fontSize = 14,
    this.fontWeight = 400,
    this.fontStyle = 0,
    this.direction = 1,
    this.alignment = 0,
    this.linePolicy = 0,
    this.textScale = 1,
    this.minWidth = 0,
    this.maxWidth = -1,
    this.minHeight = 0,
    this.maxHeight = -1,
    this.brightness = 1,
    this.paddingMode = 0,
    this.paddingLeft = 0,
    this.paddingTop = 0,
    this.paddingRight = 0,
    this.paddingBottom = 0,
    this.titleMode = 0,
    this.spans = const [],
    this.iconTag = 0,
    this.iconSelector = '',
    this.iconSymbol = '',
    this.iconCodePoint = 0,
    this.iconFontWeight = 0,
    this.iconSize = 0,
    this.iosControlSize = 0,
    this.iosAppearance = 0,
    this.iosCornerStyle = 0,
    this.iconGap = 0,
    this.iconPlacement = 0,
    this.iconMirror = false,
  });

  final NativeConfiguredButtonContext context;
  final String title;
  final int family;
  final int style;
  final String fontFamily;
  final double fontSize;
  final int fontWeight;
  final int fontStyle;
  final int direction;
  final int alignment;
  final int linePolicy;
  final double textScale;
  final double minWidth;
  final double maxWidth;
  final double minHeight;
  final double maxHeight;
  final int brightness;

  final int paddingMode;
  final double paddingLeft;
  final double paddingTop;
  final double paddingRight;
  final double paddingBottom;

  final int titleMode;
  final List<NativeMeasurementSpan> spans;
  final int iconTag;
  final String iconSelector;

  /// ADR-0038 tag 3 (v6): the direction-resolved SF Symbol name. It travels in
  /// the icon resource-name field, never as a font selector.
  final String iconSymbol;
  final int iconCodePoint;
  final int iconFontWeight;
  final double iconSize;

  /// 0 omitted; 1 mini, 2 small, 3 medium, 4 large. iOS IconButton only.
  final int iosControlSize;
  final int iosAppearance;
  final int iosCornerStyle;
  final double iconGap;
  final int iconPlacement;
  final bool iconMirror;
}

/// Measurement-affecting style metrics for a single span within a [NativeMeasurementRequest].
class NativeMeasurementSpan {
  /// Creates a native measurement span.
  const NativeMeasurementSpan({
    required this.start,
    required this.end,
    this.fontSize = 14.0,
    this.fontWeight = 0,
    this.fontStyle = 0,
    this.fontFamily = '',
  });

  /// UTF-16 code unit offset at which this span begins (inclusive).
  final int start;

  /// UTF-16 code unit offset at which this span ends (exclusive).
  final int end;

  /// Font size in logical points.
  final double fontSize;

  /// Numeric font weight (0 for unspecified, or 100..900).
  final int fontWeight;

  /// Numeric font style (0 for normal, 1 for italic).
  final int fontStyle;

  /// Font family name.
  final String fontFamily;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NativeMeasurementSpan &&
          other.start == start &&
          other.end == end &&
          other.fontSize == fontSize &&
          other.fontWeight == fontWeight &&
          other.fontStyle == fontStyle &&
          other.fontFamily == fontFamily);

  @override
  int get hashCode =>
      Object.hash(start, end, fontSize, fontWeight, fontStyle, fontFamily);

  @override
  String toString() =>
      'NativeMeasurementSpan(range: $start..$end, fontSize: $fontSize, '
      'fontWeight: $fontWeight, fontStyle: $fontStyle, fontFamily: $fontFamily)';
}

/// Platform-neutral native measurement request structure for wire serialization.
class NativeMeasurementRequest {
  /// Creates a measurement request structure.
  const NativeMeasurementRequest({
    required this.content,
    this.fontSize = 14.0,
    this.fontWeight = 0,
    this.fontStyle = 0,
    this.fontFamily = '',
    this.maxWidth = -1.0,
    this.maxHeight = -1.0,
    this.maxLines = -1,
    this.textScaleFactor = 1.0,
    this.spans = const [],
  });

  /// Text content to measure.
  final String content;

  /// Font size in logical points.
  final double fontSize;

  /// Numeric font weight (0 for unspecified, or 100..900).
  final int fontWeight;

  /// Numeric font style (0 for normal, 1 for italic).
  final int fontStyle;

  /// Font family name.
  final String fontFamily;

  /// Maximum width constraint (-1.0 if unconstrained).
  final double maxWidth;

  /// Maximum height constraint (-1.0 if unconstrained).
  final double maxHeight;

  /// Maximum line count (-1 if unconstrained).
  final int maxLines;

  /// Text scale factor for accessibility.
  final double textScaleFactor;

  /// Styled runs for rich text measurement.
  final List<NativeMeasurementSpan> spans;
}

/// v6 standalone system-symbol intrinsic query (ADR-0038 record kind 2).
class NativeSystemSymbolRequest {
  const NativeSystemSymbolRequest({
    required this.context,
    required this.name,
    required this.pointSize,
    required this.weight,
  });

  final NativeConfiguredButtonContext context;
  final String name;
  final double pointSize;
  final int weight;
}

/// Encodes batches of [NativeMeasurementRequest]s into the contiguous,
/// Little-Endian binary format defined in ADR-0012.
class NativelyMeasurementEncoder {
  const NativelyMeasurementEncoder();

  Uint8List encodeButtonContext({int version = 3}) {
    final data = _buttonHeader(1, 12, version);
    data.setUint32(16, 12, Endian.little);
    data.setUint16(24, 1, Endian.little);
    data.setUint16(26, 1, Endian.little);
    return data.buffer.asUint8List();
  }

  Uint8List encodeSymbols(List<NativeSystemSymbolRequest> requests) {
    final wireVersion = requests.isEmpty
        ? 6
        : requests.first.context.mappingVersion + 2;
    final strings = <List<List<int>>>[];
    var payload = 0;
    for (final request in requests) {
      request.context.validate();
      if (request.context.platform != 1 ||
          request.context.mappingVersion < 4 ||
          request.context.mappingVersion + 2 != wireVersion ||
          request.name.isEmpty ||
          !request.pointSize.isFinite ||
          request.pointSize <= 0 ||
          request.pointSize > 4096 ||
          request.weight < 100 ||
          request.weight > 900 ||
          request.weight % 100 != 0) {
        throw ArgumentError('Invalid system-symbol measurement request.');
      }
      final values = [
        request.context.resourceIdentity,
        request.context.locale,
        request.name,
      ].map(utf8.encode).toList();
      if (values.any((value) => value.length > 65535)) {
        throw ArgumentError('System-symbol string exceeds u16.');
      }
      strings.add(values);
      payload += 46 + values.fold<int>(0, (sum, value) => sum + value.length);
      if (payload > 16 * 1024 * 1024 - 16) {
        throw ArgumentError('System-symbol batch exceeds 16 MiB.');
      }
    }

    final data = _buttonHeader(requests.length, payload, wireVersion);
    final bytes = data.buffer.asUint8List();
    var offset = 16;
    for (var i = 0; i < requests.length; i++) {
      final request = requests[i];
      final values = strings[i];
      final length =
          46 + values.fold<int>(0, (sum, value) => sum + value.length);
      data.setUint32(offset, length, Endian.little);
      data.setUint16(offset + 4, 2, Endian.little);
      data.setUint32(offset + 8, request.context.mappingVersion, Endian.little);
      data.setUint64(
        offset + 12,
        request.context.metricContextSerial,
        Endian.little,
      );
      var cursor = offset + 20;
      void string(List<int> value) {
        data.setUint16(cursor, value.length, Endian.little);
        cursor += 2;
        bytes.setRange(cursor, cursor + value.length, value);
        cursor += value.length;
      }

      string(values[0]);
      string(values[1]);
      data.setFloat64(cursor, request.context.density, Endian.little);
      cursor += 8;
      string(values[2]);
      data.setFloat64(cursor, request.pointSize, Endian.little);
      data.setUint16(cursor + 8, request.weight, Endian.little);
      offset += length;
    }
    return bytes;
  }

  Uint8List encodeButtons(
    List<NativeConfiguredButtonRequest> requests, {
    int? version,
  }) {
    final wireVersion =
        version ??
        (requests.isEmpty ? 3 : requests.first.context.mappingVersion + 2);
    final fixedLength = wireVersion >= 4 ? 136 : 100;
    final extensions = <Uint8List>[];
    final strings = <List<List<int>>>[];
    var payload = 0;
    for (final request in requests) {
      request.context.validate();
      bool bounds(double min, double max) =>
          min.isFinite &&
          min >= 0 &&
          (max == -1 || (max.isFinite && max >= min));
      if (request.iosAppearance < 0 ||
          request.iosAppearance > 12 ||
          request.iosCornerStyle < 0 ||
          request.iosCornerStyle > 6 ||
          (request.iosAppearance != 0 || request.iosCornerStyle != 0) &&
              (request.context.platform != 1 ||
                  !(request.family == 2 && wireVersion >= 9 ||
                      request.family == 1 && wireVersion >= 11)) ||
          request.iosControlSize < 0 ||
          request.iosControlSize > 4 ||
          request.iosControlSize != 0 &&
              (request.context.platform != 1 ||
                  !(request.family == 2 && wireVersion >= 8 ||
                      request.family == 1 && wireVersion >= 11)) ||
          request.context.mappingVersion != wireVersion - 2 ||
          (request.paddingMode != 0 && request.paddingMode != 1) ||
          (wireVersion == 3 && request.paddingMode != 0) ||
          ![
            request.paddingLeft,
            request.paddingTop,
            request.paddingRight,
            request.paddingBottom,
          ].every(
            (v) => v.isFinite && v >= 0 && (request.paddingMode == 1 || v == 0),
          ) ||
          !((request.family == 1 && request.style == 1) ||
              (wireVersion >= 5 &&
                  request.family == 2 &&
                  request.style >= 1 &&
                  request.style <= 4 &&
                  request.title.isEmpty)) ||
          request.linePolicy != 0 ||
          request.fontWeight < 100 ||
          request.fontWeight > 900 ||
          request.fontWeight % 100 != 0 ||
          request.fontStyle < 0 ||
          request.fontStyle > 1 ||
          request.direction < 0 ||
          request.direction > 1 ||
          request.alignment < 0 ||
          request.alignment > 3 ||
          request.brightness < 0 ||
          request.brightness > 1 ||
          request.title.contains('\n') ||
          request.title.contains('\r') ||
          !request.fontSize.isFinite ||
          request.fontSize <= 0 ||
          !request.textScale.isFinite ||
          request.textScale <= 0 ||
          !(request.fontSize * request.textScale).isFinite ||
          !bounds(request.minWidth, request.maxWidth) ||
          !bounds(request.minHeight, request.maxHeight)) {
        throw ArgumentError('Invalid configured-button fitting input.');
      }
      final encoded = [
        request.context.resourceIdentity,
        request.context.locale,
        request.title,
        request.fontFamily,
      ].map(utf8.encode).toList(growable: false);
      for (final value in encoded) {
        if (value.length > 65535) {
          throw ArgumentError('Button string exceeds u16 UTF-8 length.');
        }
      }
      final extension = _buttonContent(request, wireVersion);
      extensions.add(extension);
      strings.add(encoded);
      final recordLength =
          fixedLength +
          encoded.fold<int>(0, (sum, bytes) => sum + bytes.length) +
          extension.length;
      if (wireVersion >= 5 && recordLength > 1024 * 1024) {
        throw ArgumentError('Button record exceeds 1 MiB.');
      }
      payload +=
          extension.length +
          fixedLength +
          encoded.fold<int>(0, (sum, bytes) => sum + bytes.length);
      if (payload > (wireVersion >= 5 ? 16 * 1024 * 1024 : 0xffffffff)) {
        throw ArgumentError('Button batch payload exceeds u32.');
      }
    }
    final data = _buttonHeader(requests.length, payload, wireVersion);
    final bytes = data.buffer.asUint8List();
    var offset = 16;
    for (var i = 0; i < requests.length; i++) {
      final request = requests[i];
      final values = strings[i];
      final length =
          fixedLength +
          values.fold<int>(0, (sum, bytes) => sum + bytes.length) +
          extensions[i].length;
      data.setUint32(offset, length, Endian.little);
      data.setUint16(offset + 4, 1, Endian.little);
      data.setUint16(offset + 8, request.family, Endian.little);
      data.setUint16(offset + 10, request.style, Endian.little);
      data.setUint32(
        offset + 12,
        request.context.mappingVersion,
        Endian.little,
      );
      data.setUint64(
        offset + 16,
        request.context.metricContextSerial,
        Endian.little,
      );
      var cursor = offset + 24;
      void string(List<int> value) {
        data.setUint16(cursor, value.length, Endian.little);
        cursor += 2;
        bytes.setRange(cursor, cursor + value.length, value);
        cursor += value.length;
      }

      void number(double value) {
        data.setFloat64(cursor, value, Endian.little);
        cursor += 8;
      }

      string(values[0]);
      string(values[1]);
      number(request.context.density);
      string(values[2]);
      string(values[3]);
      number(request.fontSize);
      data.setUint16(cursor, request.fontWeight, Endian.little);
      data.setUint8(cursor + 2, request.fontStyle);
      data.setUint8(cursor + 3, request.direction);
      data.setUint8(cursor + 4, request.alignment);
      data.setUint8(cursor + 5, request.linePolicy);
      cursor += 8;
      number(request.textScale);
      number(request.minWidth);
      number(request.maxWidth);
      number(request.minHeight);
      number(request.maxHeight);
      data.setUint8(cursor, request.brightness);
      data.setUint8(cursor + 1, request.iosControlSize);
      data.setUint8(cursor + 2, request.iosAppearance);
      data.setUint8(cursor + 3, request.iosCornerStyle);
      cursor += 4;
      if (wireVersion >= 4) {
        data.setUint8(cursor, request.paddingMode);
        cursor += 4;
        number(request.paddingLeft);
        number(request.paddingTop);
        number(request.paddingRight);
        number(request.paddingBottom);
      }
      bytes.setRange(cursor, cursor + extensions[i].length, extensions[i]);
      offset += length;
    }
    return bytes;
  }

  Uint8List _buttonContent(NativeConfiguredButtonRequest request, int version) {
    final hasContent =
        request.titleMode != 0 ||
        request.spans.isNotEmpty ||
        request.iconTag != 0 ||
        request.iconSelector.isNotEmpty ||
        request.iconSymbol.isNotEmpty ||
        request.iconCodePoint != 0 ||
        request.iconFontWeight != 0 ||
        request.iconSize != 0 ||
        request.iconGap != 0 ||
        request.iconPlacement != 0 ||
        request.iconMirror;
    if (version < 5) {
      if (hasContent) {
        throw ArgumentError('H4 content requires measurement v5.');
      }
      return Uint8List(0);
    }

    // The resource-name field: a font selector (1) or a symbol name (3/4).
    final selector = utf8.encode(
      request.iconTag >= 3 ? request.iconSymbol : request.iconSelector,
    );
    if (request.titleMode < 0 ||
        request.titleMode > 1 ||
        request.iconTag < 0 ||
        request.iconTag == 4 &&
            (request.context.platform != 1 || request.iconSize != 0) ||
        request.iconTag >
            (version >= 7
                ? 4
                : version >= 6
                ? 3
                : 2) ||
        request.iconPlacement < 0 ||
        request.iconPlacement > 1 ||
        !request.iconSize.isFinite ||
        request.iconSize < 0 ||
        !request.iconGap.isFinite ||
        request.iconGap < 0 ||
        selector.length > 65535 ||
        request.spans.length > 65535) {
      throw ArgumentError('Invalid native title/icon descriptor.');
    }
    if (request.iconTag == 0 &&
        (request.iconSize != 0 ||
            request.iconGap != 0 ||
            request.iconPlacement != 0)) {
      throw ArgumentError('Absent icon has nonzero geometry.');
    }
    if (request.iconTag >= 3) {
      if (request.iconSymbol.isEmpty ||
          request.iconSelector.isNotEmpty ||
          request.iconCodePoint != 0 ||
          request.iconMirror ||
          request.iconFontWeight < 100 ||
          request.iconFontWeight > 900 ||
          request.iconFontWeight % 100 != 0) {
        throw ArgumentError('Invalid system symbol icon.');
      }
    } else if (request.iconSymbol.isNotEmpty ||
        request.iconTag != 1 &&
            (selector.isNotEmpty ||
                request.iconCodePoint != 0 ||
                request.iconFontWeight != 0 ||
                request.iconMirror)) {
      throw ArgumentError('Non-glyph icon has a glyph descriptor.');
    }
    if (request.iconTag == 1) {
      final face = jsonDecode(request.iconSelector);
      if (face is! List ||
          face.length != 4 ||
          !(face[0] == null || face[0] is String) ||
          face[1] is! String ||
          (face[1] as String).isEmpty ||
          face[2] != request.iconFontWeight ||
          face[3] is! String ||
          !const ['normal', 'italic'].contains(face[3]) ||
          jsonEncode(face) != request.iconSelector ||
          request.iconFontWeight < 100 ||
          request.iconFontWeight > 900 ||
          request.iconFontWeight % 100 != 0 ||
          request.iconCodePoint < 0 ||
          request.iconCodePoint > 0x10ffff ||
          (request.iconCodePoint >= 0xd800 &&
              request.iconCodePoint <= 0xdfff)) {
        throw ArgumentError('Invalid canonical glyph face/scalar.');
      }
    }

    final runs = BytesBuilder(copy: false);
    var end = 0;
    for (final run in request.spans) {
      final family = utf8.encode(run.fontFamily);
      bool splitsSurrogate(int index) =>
          index > 0 &&
          index < request.title.length &&
          request.title.codeUnitAt(index - 1) >= 0xd800 &&
          request.title.codeUnitAt(index - 1) <= 0xdbff &&
          request.title.codeUnitAt(index) >= 0xdc00 &&
          request.title.codeUnitAt(index) <= 0xdfff;
      if (run.start != end ||
          run.end <= run.start ||
          run.end > request.title.length ||
          splitsSurrogate(run.end) ||
          !run.fontSize.isFinite ||
          run.fontSize <= 0 ||
          run.fontWeight < 100 ||
          run.fontWeight > 900 ||
          run.fontWeight % 100 != 0 ||
          run.fontStyle < 0 ||
          run.fontStyle > 1 ||
          family.length > 65535) {
        throw ArgumentError('Invalid native title metric runs.');
      }
      final data = ByteData(21 + family.length)
        ..setUint32(0, run.start, Endian.little)
        ..setUint32(4, run.end, Endian.little)
        ..setFloat64(8, run.fontSize, Endian.little)
        ..setUint16(16, run.fontWeight, Endian.little)
        ..setUint8(18, run.fontStyle)
        ..setUint16(19, family.length, Endian.little);
      data.buffer.asUint8List().setRange(21, 21 + family.length, family);
      runs.add(data.buffer.asUint8List());
      end = run.end;
    }
    if ((request.titleMode == 0 && request.spans.isNotEmpty) ||
        (request.titleMode == 1 && end != request.title.length)) {
      throw ArgumentError('Native title runs do not match the title mode.');
    }
    final metricBytes = runs.takeBytes();
    final data = ByteData(40 + selector.length + metricBytes.length)
      ..setUint8(0, request.titleMode)
      ..setUint8(1, request.iconTag)
      ..setUint8(2, request.iconPlacement)
      ..setUint8(3, request.iconMirror ? 1 : 0)
      ..setUint16(4, request.spans.length, Endian.little)
      ..setUint32(8, request.iconCodePoint, Endian.little)
      ..setFloat64(12, request.iconSize, Endian.little)
      ..setFloat64(20, request.iconGap, Endian.little)
      ..setUint32(28, selector.length, Endian.little)
      ..setUint16(32, request.iconFontWeight, Endian.little)
      ..setUint32(36, metricBytes.length, Endian.little);
    final bytes = data.buffer.asUint8List();
    bytes.setRange(40, 40 + selector.length, selector);
    bytes.setRange(40 + selector.length, bytes.length, metricBytes);
    return bytes;
  }

  ByteData _buttonHeader(int count, int payload, int version) {
    if (version < 3 || version > 11) {
      throw ArgumentError("Unsupported button measurement version.");
    }
    if (count < 0 || count > 0xffffffff) {
      throw ArgumentError('Button count exceeds u32.');
    }
    return ByteData(16 + payload)
      ..setUint32(0, NativelyMeasurementProtocol.requestMagic, Endian.little)
      ..setUint32(4, version, Endian.little)
      ..setUint32(8, count, Endian.little)
      ..setUint32(12, payload, Endian.little);
  }

  /// Encodes [requests] into a contiguous [Uint8List] wire buffer.
  Uint8List encode(List<NativeMeasurementRequest> requests) {
    final payloadBuilder = BytesBuilder(copy: false);

    for (final request in requests) {
      _encodeRequest(payloadBuilder, request);
    }

    final payloadBytes = payloadBuilder.takeBytes();
    final totalLength =
        NativelyMeasurementProtocol.headerLength + payloadBytes.length;

    final headerData = ByteData(NativelyMeasurementProtocol.headerLength);
    headerData.setUint32(
      0,
      NativelyMeasurementProtocol.requestMagic,
      Endian.little,
    );
    headerData.setUint32(4, NativelyMeasurementProtocol.version, Endian.little);
    headerData.setUint32(8, requests.length, Endian.little);
    headerData.setUint32(12, payloadBytes.length, Endian.little);

    final completeBuffer = Uint8List(totalLength);
    completeBuffer.setRange(
      0,
      NativelyMeasurementProtocol.headerLength,
      headerData.buffer.asUint8List(),
    );
    completeBuffer.setRange(
      NativelyMeasurementProtocol.headerLength,
      totalLength,
      payloadBytes,
    );

    return completeBuffer;
  }

  void _encodeRequest(BytesBuilder builder, NativeMeasurementRequest request) {
    final contentBytes = utf8.encode(request.content);
    if (contentBytes.length > 0xFFFF) {
      throw ArgumentError(
        'Measurement content exceeds max byte length 65535: ${contentBytes.length}',
      );
    }

    final familyBytes = utf8.encode(request.fontFamily);
    if (familyBytes.length > 0xFFFF) {
      throw ArgumentError(
        'Measurement fontFamily exceeds max byte length 65535: ${familyBytes.length}',
      );
    }

    // Record layout:
    // contentLen: uint16 (2)
    // content: bytes (N)
    // fontSize: float64 (8)
    // fontWeight: uint16 (2)
    // fontStyle: uint8 (1)
    // familyLen: uint16 (2)
    // family: bytes (M)
    // maxWidth: float64 (8)
    // maxHeight: float64 (8)
    // maxLines: int32 (4)
    // textScaleFactor: float64 (8)

    // Part 1: content string
    final contentHeader = ByteData(2);
    contentHeader.setUint16(0, contentBytes.length, Endian.little);
    builder.add(contentHeader.buffer.asUint8List());
    builder.add(contentBytes);

    // Part 2: numeric fields before family
    final midData = ByteData(8 + 2 + 1 + 2);
    midData.setFloat64(0, request.fontSize, Endian.little);
    midData.setUint16(8, request.fontWeight, Endian.little);
    midData.setUint8(10, request.fontStyle);
    midData.setUint16(11, familyBytes.length, Endian.little);
    builder.add(midData.buffer.asUint8List());
    builder.add(familyBytes);

    // Part 3: numeric constraints
    final endData = ByteData(8 + 8 + 4 + 8);
    endData.setFloat64(
      0,
      request.maxWidth.isFinite && request.maxWidth >= 0.0
          ? request.maxWidth
          : -1.0,
      Endian.little,
    );
    endData.setFloat64(
      8,
      request.maxHeight.isFinite && request.maxHeight >= 0.0
          ? request.maxHeight
          : -1.0,
      Endian.little,
    );
    endData.setInt32(16, request.maxLines, Endian.little);
    endData.setFloat64(20, request.textScaleFactor, Endian.little);
    builder.add(endData.buffer.asUint8List());

    // Part 4: spans (ABI v2)
    final spanCountHeader = ByteData(2);
    spanCountHeader.setUint16(0, request.spans.length, Endian.little);
    builder.add(spanCountHeader.buffer.asUint8List());

    for (final span in request.spans) {
      final spanFamilyBytes = utf8.encode(span.fontFamily);
      if (spanFamilyBytes.length > 0xFFFF) {
        throw ArgumentError(
          'Measurement span fontFamily exceeds max byte length 65535: ${span.fontFamily}',
        );
      }
      final spanData = ByteData(4 + 4 + 8 + 2 + 1 + 2);
      spanData.setUint32(0, span.start, Endian.little);
      spanData.setUint32(4, span.end, Endian.little);
      spanData.setFloat64(8, span.fontSize, Endian.little);
      spanData.setUint16(16, span.fontWeight, Endian.little);
      spanData.setUint8(18, span.fontStyle);
      spanData.setUint16(19, spanFamilyBytes.length, Endian.little);
      builder.add(spanData.buffer.asUint8List());
      if (spanFamilyBytes.isNotEmpty) {
        builder.add(spanFamilyBytes);
      }
    }
  }
}
