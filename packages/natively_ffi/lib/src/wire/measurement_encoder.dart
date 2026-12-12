// Canonical binary wire encoder for Natively text measurement requests.
//
// Conforms to docs/FFI_ABI.md and ADR-0012.

import 'dart:convert';
import 'dart:typed_data';

import 'measurement_decoder.dart';
import 'measurement_protocol.dart';

class NativeParagraphRequest {
  const NativeParagraphRequest({
    required this.text,
    required this.alignment,
    required this.direction,
    this.softWrap,
    this.overflow = 0,
  });

  final NativeMeasurementRequest text;
  final bool? softWrap;
  final int overflow;
  final int alignment, direction;
}

class NativeProgressIndicatorRequest {
  const NativeProgressIndicatorRequest({
    required this.context,
    this.brightness = 1,
    this.direction = 1,
    this._determinate = false,
    this._strokeWidth,
    this._trackGap,
    this.androidVariant = 0,
    this.iosStyle = 0,
    this.minWidth = 0,
    this.maxWidth = -1,
    this.minHeight = 0,
    this.maxHeight = -1,
  });

  final NativeConfiguredButtonContext context;
  final int brightness, direction;
  final bool _determinate;
  final double? _strokeWidth, _trackGap;

  /// Canonical active-platform selectors: 0 absent, 1 flat/medium, 2 wavy/large.
  final int androidVariant, iosStyle;
  final double minWidth, maxWidth, minHeight, maxHeight;

  /// Effective native metrics. UIKit displays activity for numeric input and
  /// intentionally ignores Android geometry. Validate raw arguments first.
  bool get determinate => context.platform == 2 && _determinate;
  double? get strokeWidth => context.platform == 2 ? _strokeWidth : null;
  double? get trackGap => context.platform == 2 ? _trackGap : null;

  int get mappingVersion => androidVariant == 0 && iosStyle == 0 ? 1 : 2;

  void validate() {
    context.validate();
    if (![1, 2].contains(context.circularProgressVersion)) {
      throw UnsupportedError('Circular progress requires native capability 1.');
    }
    if (mappingVersion == 2 && context.circularProgressVersion != 2) {
      throw UnsupportedError(
        'Circular progress androidVariant/iosStyle requires native capability 2. Rebuild the native host or omit the active option.',
      );
    }
    if (![0, 1, 2].contains(androidVariant) ||
        ![0, 1, 2].contains(iosStyle) ||
        context.platform == 1 && androidVariant != 0 ||
        context.platform == 2 && iosStyle != 0) {
      throw ArgumentError(
        'Progress selectors must be canonical for the active platform.',
      );
    }
    bool bounds(double min, double max) =>
        min.isFinite &&
        min >= 0 &&
        (max == -1 || max.isFinite && max >= min) &&
        (context.platform != 2 ||
            (min * context.density <= 0x3fffffff &&
                (max == -1 || max * context.density <= 0x3fffffff)));
    if (![0, 1].contains(brightness) ||
        ![0, 1].contains(direction) ||
        (_strokeWidth != null &&
            (!_strokeWidth.isFinite ||
                _strokeWidth <= 0 ||
                _strokeWidth * context.density > 0x3fffffff)) ||
        (_trackGap != null &&
            (!_trackGap.isFinite ||
                _trackGap < 0 ||
                _trackGap * context.density > 0x3fffffff)) ||
        !bounds(minWidth, maxWidth) ||
        !bounds(minHeight, maxHeight)) {
      throw ArgumentError('Invalid progress measurement request.');
    }
  }

  void validateResult(NativeMeasurementResult r) {
    if (r.width < minWidth ||
        maxWidth != -1 && r.width > maxWidth ||
        r.height < minHeight ||
        maxHeight != -1 && r.height > maxHeight ||
        r.baseline != null) {
      throw StateError('Progress metrics violate requested constraints.');
    }
  }
}

/// Tagged whole-control fitting input. No text sentinel or appearance-only fields.
class NativeConfiguredButtonRequest {
  const NativeConfiguredButtonRequest({
    required this.context,
    required this.title,
    this.family = 1,
    this.style = 1,
    this.fontFamily = '',
    this.typographyVersion = 0,
    this.iconMetricsVersion = 0,
    this.iconSizeScale = 1,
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
    this.preferredContentWidth,
    this.preferredContentHeight,
    this.glyphFit,
  });

  final NativeConfiguredButtonContext context;
  final String title;
  final int family;
  final int style;
  final String fontFamily;
  final int typographyVersion;
  final int iconMetricsVersion;
  final double iconSizeScale;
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
  final double? iconSize;

  /// 0 omitted; 1 mini, 2 small, 3 medium, 4 large. iOS IconButton only.
  final int iosControlSize;
  final int iosAppearance;
  final int iosCornerStyle;
  final double? iconGap;
  final int iconPlacement;
  final bool iconMirror;
  final double? preferredContentWidth;
  final double? preferredContentHeight;
  final ({int owner, int appearanceFlags})? glyphFit;
}

/// Preferred passive content extent for the independently negotiated v19 record.
class NativeAppBarSubtreeSize {
  const NativeAppBarSubtreeSize({
    required this.role,
    required this.mode,
    this.actionIndex = 0,
    required this.width,
    required this.height,
  });

  /// 0 leading, 1 compact title, 2 action. Mode: 0 passive, 1 native button.
  final int role, mode, actionIndex;
  final double width, height;

  void validate() {
    if (role < 0 ||
        role > 2 ||
        mode < 0 ||
        mode > 1 ||
        actionIndex < 0 ||
        actionIndex > 4095 ||
        (role != 2 && actionIndex != 0) ||
        (role == 1 && mode != 0) ||
        !width.isFinite ||
        !height.isFinite ||
        width < 0 ||
        height < 0) {
      throw ArgumentError('Invalid AppBar subtree size descriptor.');
    }
  }

  @override
  bool operator ==(Object other) =>
      other is NativeAppBarSubtreeSize &&
      role == other.role &&
      mode == other.mode &&
      actionIndex == other.actionIndex &&
      width == other.width &&
      height == other.height;

  @override
  int get hashCode => Object.hash(role, mode, actionIndex, width, height);
}

/// Independent v12 AppBar record; nested buttons retain their v5 contract.
class NativeStaticAppBarRequest {
  const NativeStaticAppBarRequest({
    required this.context,
    required this.width,
    required this.presentation,
    required this.title,
    this.startPadding,
    this.endPadding,
    this.titleSpacing,
    this.actionsPadding,
    this.direction = 1,
    this.brightness = 1,
    this.textScale = 1,
    this.fontFamily = '',
    this.fontSize = 0,
    this.fontWeight = 0,
    this.fontStyle = 255,
    this.compactAlignment = 0,
    this.expandedAlignment = 0,
    this.subtitlePresent = false,
    this.subtitle = '',
    this.subtitleDirection = 0,
    this.subtitleFontFamily = '',
    this.subtitleFontSize = 0,
    this.subtitleFontWeight = 0,
    this.subtitleFontStyle = 255,
    this.searchPresent = false,
    this.searchPlacement = 0,
    this.searchEntry = 0,
    this.searchHint = '',
    this.searchColor,
    this.searchFamily,
    this.searchSize,
    this.searchWeight,
    this.searchStyle,
    this.automaticLeading = false,
    this.leading,
    this.leadingPresentation = 1,
    this.actionPresentations = const [],
    this.actions = const [],
    this.subtrees = const [],
  });

  final NativeConfiguredButtonContext context;
  final double width, textScale, fontSize;
  final double? startPadding, endPadding;
  final double? titleSpacing;
  final ({double start, double top, double end, double bottom})? actionsPadding;

  bool get requiresCompactSpacing =>
      titleSpacing != null || actionsPadding != null;
  final int presentation, direction, brightness, fontWeight, fontStyle;
  final String title, fontFamily;
  final int compactAlignment;
  final int expandedAlignment;
  final bool subtitlePresent;
  final String subtitle;
  final int subtitleDirection;
  final String subtitleFontFamily;
  final double subtitleFontSize;
  final int subtitleFontWeight;
  final int subtitleFontStyle;

  bool get requiresContentExtension =>
      subtitlePresent || compactAlignment != 0 || expandedAlignment != 0;

  final bool searchPresent;
  final int searchPlacement;
  final int searchEntry;
  final String searchHint;
  final int? searchColor, searchWeight, searchStyle;
  final String? searchFamily;
  final double? searchSize;

  final bool automaticLeading;
  final NativeConfiguredButtonRequest? leading;
  final List<NativeConfiguredButtonRequest?> actions;
  final int leadingPresentation;
  final List<int> actionPresentations;
  final List<NativeAppBarSubtreeSize> subtrees;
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

  Uint8List encodeSwitch(List<int> serials) {
    if (serials.isEmpty || serials.length > 4096) {
      throw ArgumentError('Switch batch count must be 1...4096.');
    }
    const length = NativelyMeasurementProtocol.switchRequestLength;
    const endian = Endian.little;
    const header = NativelyMeasurementProtocol.headerLength;
    final payload = length * serials.length;
    final data = ByteData(header + payload)
      ..setUint32(0, NativelyMeasurementProtocol.requestMagic, endian)
      ..setUint32(4, NativelyMeasurementProtocol.switchVersion, endian)
      ..setUint32(8, serials.length, endian)
      ..setUint32(12, payload, endian);

    var offset = header;
    for (final serial in serials) {
      if (serial <= 0) {
        throw ArgumentError.value(serial, 'serial', 'must be positive');
      }
      data
        ..setUint32(offset, length, endian)
        ..setUint16(
          offset + 4,
          NativelyMeasurementProtocol.switchRecordKind,
          endian,
        )
        ..setUint64(offset + 8, serial, endian);
      offset += length;
    }
    return data.buffer.asUint8List();
  }

  Uint8List encodeSlider(List<({int serial, double width})> requests) {
    if (requests.isEmpty || requests.length > 4096) {
      throw ArgumentError('Slider batch count must be 1...4096.');
    }
    const length = NativelyMeasurementProtocol.sliderRequestLength;
    const endian = Endian.little;
    const header = NativelyMeasurementProtocol.headerLength;
    final payload = length * requests.length;
    final data = ByteData(header + payload)
      ..setUint32(0, NativelyMeasurementProtocol.requestMagic, endian)
      ..setUint32(4, NativelyMeasurementProtocol.sliderVersion, endian)
      ..setUint32(8, requests.length, endian)
      ..setUint32(12, payload, endian);

    var offset = header;
    for (final request in requests) {
      if (request.serial <= 0 ||
          !request.width.isFinite ||
          request.width <= 0) {
        throw ArgumentError.value(
          request,
          'request',
          'invalid Slider fitting offer',
        );
      }
      data
        ..setUint32(offset, length, endian)
        ..setUint16(
          offset + 4,
          NativelyMeasurementProtocol.sliderRecordKind,
          endian,
        )
        ..setUint64(offset + 8, request.serial, endian)
        ..setFloat64(offset + 16, request.width, endian);
      offset += length;
    }
    return data.buffer.asUint8List();
  }

  Uint8List encodeLinearProgress(
    List<({int serial, double width, bool indeterminate})> requests,
  ) {
    if (requests.isEmpty || requests.length > 4096) {
      throw ArgumentError('Linear progress batch count must be 1...4096.');
    }
    const length = NativelyMeasurementProtocol.linearProgressRequestLength;
    const endian = Endian.little;
    const header = NativelyMeasurementProtocol.headerLength;
    final payload = length * requests.length;
    final data = ByteData(header + payload)
      ..setUint32(0, NativelyMeasurementProtocol.requestMagic, endian)
      ..setUint32(4, NativelyMeasurementProtocol.linearProgressVersion, endian)
      ..setUint32(8, requests.length, endian)
      ..setUint32(12, payload, endian);

    var offset = header;
    for (final request in requests) {
      if (request.serial <= 0 ||
          !request.width.isFinite ||
          request.width <= 0) {
        throw ArgumentError.value(
          request,
          'request',
          'invalid linear progress offer',
        );
      }
      data
        ..setUint32(offset, length, endian)
        ..setUint16(
          offset + 4,
          NativelyMeasurementProtocol.linearProgressRecordKind,
          endian,
        )
        ..setUint64(offset + 8, request.serial, endian)
        ..setFloat64(offset + 16, request.width, endian)
        ..setUint8(offset + 24, request.indeterminate ? 1 : 0);
      offset += length;
    }
    return data.buffer.asUint8List();
  }

  Uint8List encodeSegmentedButton(
    List<({int serial, String titles})> requests,
  ) {
    if (requests.isEmpty || requests.length > 4096) {
      throw ArgumentError('SegmentedButton batch count must be 1...4096.');
    }
    const prefix =
        NativelyMeasurementProtocol.segmentedButtonRecordHeaderLength;
    final titles = <List<int>>[];
    var payload = 0;
    for (final request in requests) {
      final bytes = utf8.encode(request.titles);
      if (request.serial <= 0 ||
          bytes.isEmpty ||
          bytes.length >
              NativelyMeasurementProtocol.segmentedButtonMaxTitleBytes) {
        throw ArgumentError('Invalid SegmentedButton fitting request.');
      }
      titles.add(bytes);
      payload += prefix + bytes.length;
      if (payload >
          16 * 1024 * 1024 - NativelyMeasurementProtocol.headerLength) {
        throw ArgumentError(
          'SegmentedButton measurement batch exceeds 16 MiB.',
        );
      }
    }

    const header = NativelyMeasurementProtocol.headerLength;
    const endian = Endian.little;
    final data = ByteData(header + payload)
      ..setUint32(0, NativelyMeasurementProtocol.requestMagic, endian)
      ..setUint32(4, NativelyMeasurementProtocol.segmentedButtonVersion, endian)
      ..setUint32(8, requests.length, endian)
      ..setUint32(12, payload, endian);
    final buffer = data.buffer.asUint8List();
    var offset = header;
    for (var index = 0; index < requests.length; index++) {
      final bytes = titles[index];
      final length = prefix + bytes.length;
      data
        ..setUint32(offset, length, endian)
        ..setUint16(
          offset + 4,
          NativelyMeasurementProtocol.segmentedButtonRecordKind,
          endian,
        )
        ..setUint64(offset + 8, requests[index].serial, endian);
      buffer.setRange(offset + prefix, offset + length, bytes);
      offset += length;
    }
    return buffer;
  }

  Uint8List encodeProgress(List<NativeProgressIndicatorRequest> requests) {
    if (requests.isEmpty || requests.length > 4096) {
      throw ArgumentError('Progress batch count must be 1...4096.');
    }
    final version = requests.first.mappingVersion == 2 ? 22 : 20;
    if (requests.any(
      (r) => r.mappingVersion != requests.first.mappingVersion,
    )) {
      throw ArgumentError(
        'Progress records must have one measurement version per batch.',
      );
    }
    final suffix = version == 22 ? 4 : 0;
    final strings = <List<List<int>>>[];
    var payload = 0;
    for (final r in requests) {
      r.validate();
      final values = [
        utf8.encode(r.context.resourceIdentity),
        utf8.encode(r.context.locale),
      ];
      if (values.any((s) => s.isEmpty || s.length > 65535)) {
        throw ArgumentError('Progress context string exceeds u16.');
      }
      strings.add(values);
      payload += 88 + suffix + values[0].length + values[1].length;
    }
    if (payload > 16 * 1024 * 1024 - 16) {
      throw ArgumentError('Progress batch exceeds 16 MiB.');
    }
    final data = _buttonHeader(requests.length, payload, version);
    final bytes = data.buffer.asUint8List();
    var start = 16;
    for (var i = 0; i < requests.length; i++) {
      final r = requests[i];
      final values = strings[i];
      final length = 88 + suffix + values[0].length + values[1].length;
      data.setUint32(start, length, Endian.little);
      data.setUint16(start + 4, 4, Endian.little);
      data.setUint32(start + 8, r.mappingVersion, Endian.little);
      data.setUint64(start + 12, r.context.metricContextSerial, Endian.little);
      var cursor = start + 20;
      for (final s in values) {
        data.setUint16(cursor, s.length, Endian.little);
        cursor += 2;
        bytes.setRange(cursor, cursor + s.length, s);
        cursor += s.length;
      }
      data.setFloat64(cursor, r.context.density, Endian.little);
      bytes[cursor + 8] = r.brightness;
      bytes[cursor + 9] = r.direction;
      bytes[cursor + 10] = r.determinate ? 1 : 0;
      data.setUint32(
        cursor + 12,
        (r.strokeWidth == null ? 0 : 1) | (r.trackGap == null ? 0 : 2),
        Endian.little,
      );
      final fields = [
        r.strokeWidth ?? 0,
        r.trackGap ?? 0,
        r.minWidth,
        r.maxWidth,
        r.minHeight,
        r.maxHeight,
      ];
      for (var j = 0; j < fields.length; j++) {
        data.setFloat64(cursor + 16 + 8 * j, fields[j], Endian.little);
      }
      if (version == 22) {
        bytes[start + length - 4] = r.androidVariant;
        bytes[start + length - 3] = r.iosStyle;
      }
      start += length;
    }
    return bytes;
  }

  Uint8List encodeAppBars(List<NativeStaticAppBarRequest> requests) {
    if (requests.isEmpty || requests.length > 4096) {
      throw ArgumentError('AppBar batch count must be 1...4096.');
    }
    final version = requests.any((r) => r.requiresCompactSpacing)
        ? 29
        : requests.any((r) => r.startPadding != null || r.endPadding != null)
        ? 28
        : requests.any((r) => r.actionPresentations.contains(3))
        ? 21
        : requests.any((r) => r.subtrees.isNotEmpty)
        ? 19
        : requests.any((r) => r.searchEntry != 0)
        ? 18
        : requests.any((r) => r.searchPlacement == 1)
        ? 17
        : requests.any((r) => r.searchPresent)
        ? 16
        : requests.any((r) => r.requiresContentExtension)
        ? 15
        : requests.any(
            (r) =>
                r.leading?.iconMetricsVersion == 1 ||
                r.actions.any((b) => b?.iconMetricsVersion == 1),
          )
        ? 14
        : requests.any(
            (r) =>
                r.leading?.typographyVersion == 1 ||
                r.actions.any((b) => b?.typographyVersion == 1),
          )
        ? 13
        : 12;
    final records = BytesBuilder(copy: false);
    for (final request in requests) {
      final context = request.context;
      context.validate();
      if (context.platform != 2 ||
          context.mappingVersion != 3 ||
          context.staticAppBarMeasurementVersion < 1 ||
          context.staticAppBarMeasurementVersion > 7 ||
          ((request.presentation == 0 || request.presentation == 3) &&
              context.staticAppBarMeasurementVersion < 2) ||
          !request.width.isFinite ||
          request.width <= 0 ||
          request.width * context.density > 0x3fffffff ||
          ![0, 1, 2, 3].contains(request.presentation) ||
          ![0, 1].contains(request.direction) ||
          ![0, 1].contains(request.brightness) ||
          !request.textScale.isFinite ||
          request.textScale <= 0 ||
          !request.fontSize.isFinite ||
          request.fontSize < 0 ||
          request.fontSize > 4096 ||
          request.textScale *
                  context.density *
                  (request.fontSize == 0 ? 4096 : request.fontSize) >
              0x3fffffff ||
          (request.fontWeight != 0 &&
              (request.fontWeight < 100 ||
                  request.fontWeight > 900 ||
                  request.fontWeight % 100 != 0)) ||
          ![0, 1, 255].contains(request.fontStyle) ||
          (request.automaticLeading && request.leading != null) ||
          request.actions.length > 4096 ||
          ![0, 1, 2].contains(request.leadingPresentation) ||
          request.actionPresentations.length != request.actions.length ||
          request.actionPresentations.any((v) => ![0, 1, 2, 3].contains(v))) {
        throw ArgumentError('Invalid static AppBar measurement request.');
      }
      if (version >= 15 && context.staticAppBarMeasurementVersion < 3) {
        throw UnsupportedError('v15 requires AppBar intrinsic capability 3.');
      }
      if (![0, 1, 2].contains(request.compactAlignment) ||
          ![0, 1, 2].contains(request.expandedAlignment) ||
          ![0, 1, 2].contains(request.subtitleDirection) ||
          !request.subtitleFontSize.isFinite ||
          request.subtitleFontSize < 0 ||
          request.subtitleFontSize > 4096 ||
          request.textScale *
                  context.density *
                  (request.subtitleFontSize == 0
                      ? 4096
                      : request.subtitleFontSize) >
              0x3fffffff ||
          (request.subtitleFontWeight != 0 &&
              (request.subtitleFontWeight < 100 ||
                  request.subtitleFontWeight > 900 ||
                  request.subtitleFontWeight % 100 != 0)) ||
          ![0, 1, 255].contains(request.subtitleFontStyle) ||
          (!request.subtitlePresent &&
              (request.subtitle.isNotEmpty ||
                  request.subtitleDirection != 0 ||
                  request.subtitleFontFamily.isNotEmpty ||
                  request.subtitleFontSize != 0 ||
                  request.subtitleFontWeight != 0 ||
                  request.subtitleFontStyle != 255))) {
        throw ArgumentError('Invalid AppBar subtitle/alignment metrics.');
      }
      if (request.searchPresent && context.appBarSearchVersion != 1) {
        throw UnsupportedError('v16 requires AppBar search capability 1.');
      }
      if (!request.searchPresent &&
          (request.searchHint.isNotEmpty ||
              request.searchColor != null ||
              request.searchFamily != null ||
              request.searchSize != null ||
              request.searchWeight != null ||
              request.searchStyle != null)) {
        throw ArgumentError('Absent search cannot carry search metrics.');
      }
      if (request.searchPresent &&
          ((request.searchSize != null &&
                  (!request.searchSize!.isFinite ||
                      request.searchSize! <= 0 ||
                      request.searchSize! > 4096)) ||
              (request.searchWeight != null &&
                  (request.searchWeight! < 100 ||
                      request.searchWeight! > 900 ||
                      request.searchWeight! % 100 != 0)) ||
              (request.searchStyle != null &&
                  ![0, 1].contains(request.searchStyle)))) {
        throw ArgumentError('Invalid search metrics.');
      }
      if (request.searchEntry < 0 ||
          request.searchEntry > 3 ||
          !request.searchPresent && request.searchEntry != 0) {
        throw ArgumentError('Invalid search entry.');
      }
      if ((version == 18 || version >= 28 && request.searchEntry != 0) &&
          context.appBarSearchEntryVersion != 1) {
        throw UnsupportedError(
          'v18 requires AppBar search entry capability 1.',
        );
      }
      if (![0, 1].contains(request.searchPlacement) ||
          !request.searchPresent && request.searchPlacement != 0) {
        throw ArgumentError('Invalid search placement.');
      }
      if (request.searchPlacement != 0 &&
          context.appBarSearchPlacementVersion != 1) {
        throw UnsupportedError(
          'v17 requires AppBar search placement capability 1.',
        );
      }
      if (request.searchPlacement == 1 &&
          request.searchEntry != 1 &&
          request.searchEntry != 3 &&
          [1, 2].contains(request.presentation) &&
          request.subtitle.isNotEmpty &&
          request.title.isEmpty) {
        throw UnsupportedError(
          'Integrated medium/large subtitle-only search is not admitted.',
        );
      }
      if ((version == 19 || version == 21 || request.subtrees.isNotEmpty) &&
          (!const [1, 2, 3].contains(context.appBarSubtreeVersion) ||
              context.staticAppBarMeasurementVersion < 4)) {
        throw UnsupportedError(
          'v19 requires subtree hosting 1 and intrinsic capability 4.',
        );
      }
      if ((version == 21 || request.actionPresentations.contains(3)) &&
          (context.passiveAppBarActionsVersion != 1 ||
              context.staticAppBarMeasurementVersion < 5)) {
        throw UnsupportedError(
          'v21 requires passive AppBar capability 1 and intrinsic capability 5.',
        );
      }
      for (var i = 0; i < request.actions.length; i++) {
        final descriptors = request.subtrees.where(
          (s) => s.role == 2 && s.actionIndex == i && s.mode == 0,
        );
        if ((request.actions[i] == null) !=
                (request.actionPresentations[i] == 3) ||
            (request.actionPresentations[i] == 3
                ? descriptors.length != 1
                : descriptors.isNotEmpty)) {
          throw ArgumentError(
            'Passive action requires exactly one passive subtree and no nested button.',
          );
        }
      }
      if (request.subtrees.length > 4098) {
        throw ArgumentError('Too many subtree descriptors.');
      }
      var previous = -1;
      for (final subtree in request.subtrees) {
        subtree.validate();
        final key = subtree.role * 4096 + subtree.actionIndex;
        if (key <= previous ||
            subtree.width * context.density > 0x3fffffff ||
            subtree.height * context.density > 0x3fffffff ||
            (subtree.role == 2 &&
                subtree.actionIndex >= request.actions.length) ||
            (subtree.role == 0 &&
                (request.automaticLeading ||
                    (subtree.mode == 1 && request.leading == null))) ||
            (subtree.role == 1 &&
                (request.title.isNotEmpty ||
                    request.subtitlePresent ||
                    request.presentation != 0))) {
          throw ArgumentError(
            'Inconsistent or unordered AppBar subtree descriptors.',
          );
        }
        previous = key;
      }
      final body = BytesBuilder(copy: false);
      void number(int length, void Function(ByteData) write) {
        final data = ByteData(length);
        write(data);
        body.add(data.buffer.asUint8List());
      }

      void u16(int v) => number(2, (d) => d.setUint16(0, v, Endian.little));
      void u32(int v) => number(4, (d) => d.setUint32(0, v, Endian.little));
      void f64(double v) => number(8, (d) => d.setFloat64(0, v, Endian.little));
      List<int> string(String value) {
        final bytes = utf8.encode(value);
        if (bytes.length > 65535) {
          throw ArgumentError('AppBar UTF-8 field exceeds 65535 bytes.');
        }
        return bytes;
      }

      Uint8List nested(NativeConfiguredButtonRequest button) {
        final c = button.context;
        if (c.platform != context.platform ||
            c.mappingVersion != 3 ||
            c.nativeButtonTypographyVersion !=
                context.nativeButtonTypographyVersion ||
            c.nativeButtonIconMetricsVersion !=
                context.nativeButtonIconMetricsVersion ||
            c.metricContextSerial != context.metricContextSerial ||
            c.density != context.density ||
            c.locale != context.locale ||
            c.resourceIdentity != context.resourceIdentity ||
            button.iosControlSize != 0 ||
            button.iosAppearance != 0 ||
            button.iosCornerStyle != 0) {
          throw ArgumentError('Nested AppBar button context differs.');
        }
        if (version >= 15 &&
            (context.nativeButtonTypographyVersion != 1 ||
                context.nativeButtonIconMetricsVersion != 1)) {
          throw UnsupportedError(
            'v15 nested buttons require typography and icon metrics capability 1.',
          );
        }
        return encodeButtons(
          [button],
          version: version >= 15
              ? 14
              : version >= 13
              ? version
              : 5,
        ).sublist(16);
      }

      u16(3);
      u16(0);
      number(
        8,
        (d) => d.setUint64(0, context.metricContextSerial, Endian.little),
      );
      f64(context.density);
      final resource = string(context.resourceIdentity),
          locale = string(context.locale);
      u16(resource.length);
      u16(locale.length);
      body.add(resource);
      body.add(locale);
      f64(request.width);
      body.add([
        request.presentation,
        request.direction,
        request.brightness,
        request.leading != null
            ? 2 + request.leadingPresentation
            : request.automaticLeading
            ? 1
            : 0,
      ]);
      f64(request.textScale);
      final title = string(request.title), family = string(request.fontFamily);
      u16(title.length);
      u16(family.length);
      body.add(title);
      body.add(family);
      f64(request.fontSize);
      u16(request.fontWeight);
      body.add([request.fontStyle, 0]);
      final leading = request.leading == null ? null : nested(request.leading!);
      u32(leading?.length ?? 0);
      if (leading != null) body.add(leading);
      u32(request.actions.length);
      for (var i = 0; i < request.actions.length; i++) {
        body.add([request.actionPresentations[i], 0, 0, 0]);
        if (request.actions[i] == null) {
          u32(0);
        } else {
          body.add(nested(request.actions[i]!));
        }
      }
      if (version >= 15) {
        final subtitle = string(request.subtitle),
            family = string(request.subtitleFontFamily);
        u32(20 + subtitle.length + family.length);
        body.add([
          request.compactAlignment,
          request.expandedAlignment,
          request.subtitlePresent ? 1 : 0,
          request.subtitleDirection,
        ]);
        u16(subtitle.length);
        u16(family.length);
        body.add(subtitle);
        body.add(family);
        f64(request.subtitleFontSize);
        u16(request.subtitleFontWeight);
        body.add([request.subtitleFontStyle, 0]);
      }
      if (version >= 16) {
        if ((request.searchPresent && context.appBarSearchVersion != 1) ||
            context.staticAppBarMeasurementVersion < 3) {
          throw UnsupportedError(
            'Search measurement capability 1 is unavailable.',
          );
        }
        if (!request.searchPresent) {
          u32(0);
        } else {
          final search = BytesBuilder(copy: false);
          void n(int length, void Function(ByteData) write) {
            final data = ByteData(length);
            write(data);
            search.add(data.buffer.asUint8List());
          }

          void text(String value) {
            final bytes = utf8.encode(value);
            if (bytes.length > 65535) {
              throw ArgumentError('Search UTF-8 field exceeds 65535 bytes.');
            }
            n(4, (d) => d.setUint32(0, bytes.length, Endian.little));
            search.add(bytes);
          }

          n(2, (d) => d.setUint16(0, 1, Endian.little));
          text(request.searchHint);
          final mask =
              (request.searchColor == null ? 0 : 1) |
              (request.searchFamily == null ? 0 : 2) |
              (request.searchSize == null ? 0 : 4) |
              (request.searchWeight == null ? 0 : 8) |
              (request.searchStyle == null ? 0 : 16);
          search.add([mask]);
          if (request.searchColor != null) {
            n(4, (d) => d.setUint32(0, request.searchColor!, Endian.little));
          }
          if (request.searchFamily != null) text(request.searchFamily!);
          if (request.searchSize != null) {
            if (!request.searchSize!.isFinite ||
                request.searchSize! <= 0 ||
                request.searchSize! > 4096) {
              throw ArgumentError('Invalid search size.');
            }
            n(8, (d) => d.setFloat64(0, request.searchSize!, Endian.little));
          }
          if (request.searchWeight != null) {
            if (request.searchWeight! < 100 ||
                request.searchWeight! > 900 ||
                request.searchWeight! % 100 != 0) {
              throw ArgumentError('Invalid search weight.');
            }
            n(2, (d) => d.setUint16(0, request.searchWeight!, Endian.little));
          }
          if (request.searchStyle != null) {
            if (![0, 1].contains(request.searchStyle)) {
              throw ArgumentError('Invalid search style.');
            }
            search.add([request.searchStyle!]);
          }
          u32(search.length);
          body.add(search.takeBytes());
        }
      }
      if (version >= 17) body.add([request.searchPlacement]);
      if (version >= 18) body.add([request.searchEntry]);
      if (version >= 19) {
        u32(4 + 20 * request.subtrees.length);
        u16(version == 21 || version >= 28 ? 2 : 1);
        u16(request.subtrees.length);
        for (final subtree in request.subtrees) {
          body.add([subtree.role, subtree.mode]);
          u16(subtree.actionIndex);
          f64(subtree.width);
          f64(subtree.height);
        }
      }
      if (version >= 28) {
        if (context.staticAppBarMeasurementVersion < 6) {
          throw UnsupportedError('Host requires AppBar padding capability 6.');
        }
        if (version == 29 &&
            (context.staticAppBarMeasurementVersion != 7 ||
                request.requiresCompactSpacing && request.presentation != 0)) {
          throw UnsupportedError(
            'AppBar compact spacing requires standard intrinsic capability 7.',
          );
        }
        final padding = request.actionsPadding;
        for (final value in [
          request.startPadding,
          request.endPadding,
          if (version == 29) ...[
            request.titleSpacing,
            padding?.start,
            padding?.top,
            padding?.end,
            padding?.bottom,
          ],
        ]) {
          if (value != null &&
              (!value.isFinite ||
                  value < 0 ||
                  value * context.density > 0x1fffffff)) {
            throw ArgumentError('Invalid AppBar measurement padding.');
          }
          f64(value ?? -1);
        }
      }
      final length = body.length + 4;
      if (length > 1024 * 1024) {
        throw ArgumentError('AppBar record exceeds 1 MiB.');
      }
      final prefix = ByteData(4)..setUint32(0, length, Endian.little);
      records.add(prefix.buffer.asUint8List());
      records.add(body.takeBytes());
    }
    if (records.length + 16 > 16 * 1024 * 1024) {
      throw ArgumentError('AppBar batch exceeds 16 MiB.');
    }
    final header = ByteData(16)
      ..setUint32(0, NativelyMeasurementProtocol.requestMagic, Endian.little)
      ..setUint32(4, version, Endian.little)
      ..setUint32(8, requests.length, Endian.little)
      ..setUint32(12, records.length, Endian.little);
    return (BytesBuilder(copy: false)
          ..add(header.buffer.asUint8List())
          ..add(records.takeBytes()))
        .takeBytes();
  }

  Uint8List encodeButtons(
    List<NativeConfiguredButtonRequest> requests, {
    int? version,
  }) {
    final wireVersion =
        version ??
        (requests.any((r) => r.glyphFit != null)
            ? 26
            : requests.any((r) => r.preferredContentWidth != null)
            ? 23
            : requests.any((r) => r.iconMetricsVersion == 1)
            ? 14
            : requests.any((r) => r.typographyVersion == 1)
            ? 13
            : requests.isEmpty
            ? 3
            : requests.first.context.mappingVersion + 2);
    final fixedLength = wireVersion >= 4 ? 136 : 100;
    final extensions = <Uint8List>[];
    final strings = <List<List<int>>>[];
    var payload = 0;
    for (final request in requests) {
      request.context.validate();
      final fit = request.glyphFit;
      final ios = request.context.platform == 1;
      if (wireVersion == 26
          ? fit == null ||
                request.context.appBarSubtreeVersion != 3 ||
                request.family != 2 ||
                request.iconTag != (ios ? 4 : 1) ||
                request.iconSize != (ios ? 0 : null) ||
                fit.owner < 0 ||
                fit.appearanceFlags < 0 ||
                fit.appearanceFlags > 7 ||
                (!ios && (fit.owner != 0 || fit.appearanceFlags != 0))
          : fit != null) {
        throw ArgumentError('Invalid composed button glyph fitting input.');
      }
      final contentVersion = wireVersion == 26 ? (ios ? 11 : 14) : wireVersion;
      final optional = contentVersion == 13 || contentVersion == 14;
      if (contentVersion == 14 &&
              request.context.nativeButtonIconMetricsVersion != 1 ||
          request.iconMetricsVersion != 0 &&
              (request.iconMetricsVersion != 1 || contentVersion != 14)) {
        throw ArgumentError('Native icon metrics capability/version mismatch.');
      }
      if (optional &&
              (request.context.platform != 2 ||
                  request.context.nativeButtonTypographyVersion != 1) ||
          (!optional && request.typographyVersion != 0) ||
          optional &&
              request.typographyVersion != 0 &&
              request.typographyVersion != 1) {
        throw ArgumentError(
          "Native button typography capability/version mismatch.",
        );
      }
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
          request.context.mappingVersion !=
              (wireVersion == 23
                  ? (request.context.platform == 1 ? 9 : 3)
                  : optional
                  ? 3
                  : contentVersion - 2) ||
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
          !((request.family == 1 &&
                  (request.style == 1 ||
                      request.style >= 2 &&
                          request.style <= 5 &&
                          request.context.labelButtonVariantsVersion == 1 &&
                          wireVersion >= (ios ? 11 : 5))) ||
              (wireVersion >= 5 &&
                  request.family == 2 &&
                  request.style >= 1 &&
                  request.style <= 4 &&
                  request.title.isEmpty)) ||
          request.linePolicy != 0 ||
          (request.fontWeight < 100 &&
              !(optional && request.fontWeight == 0)) ||
          request.fontWeight > 900 ||
          request.fontWeight % 100 != 0 ||
          request.fontStyle < 0 ||
          (request.fontStyle > 1 && !(optional && request.fontStyle == 255)) ||
          request.direction < 0 ||
          request.direction > 1 ||
          request.alignment < 0 ||
          request.alignment > 3 ||
          request.brightness < 0 ||
          request.brightness > 1 ||
          request.title.contains('\n') ||
          request.title.contains('\r') ||
          !request.fontSize.isFinite ||
          (optional
              ? request.fontSize < 0 || request.fontSize > 4096
              : request.fontSize <= 0) ||
          !request.textScale.isFinite ||
          request.textScale <= 0 ||
          !(request.fontSize * request.textScale).isFinite ||
          optional &&
              (request.fontSize == 0 ? 4096 : request.fontSize) *
                      request.textScale *
                      request.context.density >
                  0x3fffffff ||
          !bounds(request.minWidth, request.maxWidth) ||
          !bounds(request.minHeight, request.maxHeight)) {
        throw ArgumentError('Invalid configured-button fitting input.');
      }
      if (wireVersion == 23) {
        final w = request.preferredContentWidth;
        final h = request.preferredContentHeight;
        if (w == null ||
            h == null ||
            !w.isFinite ||
            !h.isFinite ||
            w < 0 ||
            h < 0 ||
            w * request.context.density > 0x3fffffff ||
            h * request.context.density > 0x3fffffff ||
            request.family != 2 ||
            request.title.isNotEmpty ||
            request.titleMode != 0 ||
            request.spans.isNotEmpty ||
            request.iconTag != 0) {
          throw ArgumentError('Invalid body-subtree preferred extent.');
        }
      } else if (request.preferredContentWidth != null ||
          request.preferredContentHeight != null) {
        throw ArgumentError('Body-subtree fitting requires NATM 23.');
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
      final content = _buttonContent(request, contentVersion);
      final extension = wireVersion == 23
          ? (BytesBuilder(copy: false)
                  ..add(content)
                  ..add(
                    (ByteData(16)
                          ..setFloat64(
                            0,
                            request.preferredContentWidth!,
                            Endian.little,
                          )
                          ..setFloat64(
                            8,
                            request.preferredContentHeight!,
                            Endian.little,
                          ))
                        .buffer
                        .asUint8List(),
                  ))
                .takeBytes()
          : fit != null
          ? (BytesBuilder(copy: false)
                  ..add(content)
                  ..add(
                    (ByteData(12)
                          ..setUint64(0, fit.owner, Endian.little)
                          ..setUint32(8, fit.appearanceFlags, Endian.little))
                        .buffer
                        .asUint8List(),
                  ))
                .takeBytes()
          : content;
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
      if (payload >
          (wireVersion >= 13
              ? 16 * 1024 * 1024 - 16
              : wireVersion >= 5
              ? 16 * 1024 * 1024
              : 0xffffffff)) {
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
    final optional = version == 13 || version == 14;
    final contentVersion = optional ? 5 : version;
    if ((request.iconSize == null || request.iconGap == null) &&
        (request.iconMetricsVersion != 1 || request.iconTag == 0)) {
      throw ArgumentError(
        "Absent icon metrics require capability 1 and icon content.",
      );
    }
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
            (contentVersion >= 7
                ? 4
                : contentVersion >= 6
                ? 3
                : 2) ||
        request.iconPlacement < 0 ||
        request.iconPlacement > 1 ||
        (request.iconSize == null
            ? version != 14
            : !request.iconSize!.isFinite ||
                  request.iconSize! < 0 ||
                  request.iconSize! > 4096) ||
        (request.iconGap == null
            ? version != 14
            : !request.iconGap!.isFinite ||
                  request.iconGap! < 0 ||
                  request.iconGap! > 4096) ||
        !request.iconSizeScale.isFinite ||
        request.iconSizeScale <= 0 ||
        request.iconSize != null && request.iconSizeScale != 1 ||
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
          (optional
              ? run.fontSize < 0 || run.fontSize > 4096
              : run.fontSize <= 0) ||
          (run.fontWeight < 100 && !(optional && run.fontWeight == 0)) ||
          run.fontWeight > 900 ||
          run.fontWeight % 100 != 0 ||
          run.fontStyle < 0 ||
          (run.fontStyle > 1 && !(optional && run.fontStyle == 255)) ||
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
    final data =
        ByteData(
            40 + selector.length + metricBytes.length + (version == 14 ? 8 : 0),
          )
          ..setUint8(0, request.titleMode)
          ..setUint8(1, request.iconTag)
          ..setUint8(2, request.iconPlacement)
          ..setUint8(3, request.iconMirror ? 1 : 0)
          ..setUint16(4, request.spans.length, Endian.little)
          ..setUint32(8, request.iconCodePoint, Endian.little)
          ..setFloat64(12, request.iconSize ?? -1, Endian.little)
          ..setFloat64(20, request.iconGap ?? -1, Endian.little)
          ..setUint32(28, selector.length, Endian.little)
          ..setUint16(32, request.iconFontWeight, Endian.little)
          ..setUint32(36, metricBytes.length, Endian.little);
    final bytes = data.buffer.asUint8List();
    bytes.setRange(40, 40 + selector.length, selector);
    bytes.setRange(
      40 + selector.length,
      40 + selector.length + metricBytes.length,
      metricBytes,
    );
    if (version == 14) {
      data.setFloat64(bytes.length - 8, request.iconSizeScale, Endian.little);
    }
    return bytes;
  }

  ByteData _buttonHeader(int count, int payload, int version) {
    if (version < 3 ||
        version > 11 &&
            version != 13 &&
            version != 14 &&
            version != 20 &&
            version != 22 &&
            version != 23 &&
            version != 26) {
      throw ArgumentError("Unsupported button measurement version.");
    }
    if (count < (version >= 13 ? 1 : 0) ||
        count > (version >= 13 ? 4096 : 0xffffffff) ||
        version >= 13 && payload + 16 > 16 * 1024 * 1024) {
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

  /// Versions 24/25 embed the canonical v2 record, preserving its decoder owner.
  Uint8List encodeParagraphs(List<NativeParagraphRequest> requests) {
    if (requests.isEmpty || requests.length > 4096) {
      throw ArgumentError('Paragraph count must be between 1 and 4096.');
    }
    final options = requests.first.softWrap != null;
    if (requests.any((r) => (r.softWrap != null) != options)) {
      throw ArgumentError("Paragraph wire batches must share a record kind.");
    }
    final payload = BytesBuilder(copy: false);
    for (final request in requests) {
      final text = request.text;
      if (request.alignment < -1 ||
          request.alignment > 2 ||
          request.direction < 0 ||
          request.direction > 1 ||
          !text.fontSize.isFinite ||
          text.fontSize < (options ? 0 : double.minPositive) ||
          !text.textScaleFactor.isFinite ||
          text.textScaleFactor <= 0 ||
          !(text.maxWidth == -1 && options ||
              text.maxWidth.isFinite && text.maxWidth >= 0) ||
          text.maxHeight != -1 ||
          (!options && (text.maxLines != -1 || text.spans.isNotEmpty)) ||
          (options &&
              (request.overflow < 0 ||
                  request.overflow > 3 ||
                  text.maxLines != -1 &&
                      (text.maxLines <= 0 || text.maxLines > 0x7fffffff))) ||
          text.fontStyle < 0 ||
          text.fontStyle > 1 ||
          (text.fontWeight != 0 &&
              (text.fontWeight < 100 ||
                  text.fontWeight > 900 ||
                  text.fontWeight % 100 != 0))) {
        throw ArgumentError('Invalid plain native paragraph request.');
      }
      if (options) _validateParagraphRuns(text);
      final embedded = BytesBuilder(copy: false);
      _encodeRequest(embedded, text);
      final bytes = embedded.takeBytes();
      final length = (options ? 28 : 20) + bytes.length;
      final record = ByteData(length)
        ..setUint32(0, length, Endian.little)
        ..setUint16(4, options ? 6 : 5, Endian.little)
        ..setUint16(6, 0, Endian.little)
        ..setUint32(8, bytes.length, Endian.little)
        ..setInt32(12 + bytes.length, request.alignment, Endian.little)
        ..setInt32(16 + bytes.length, request.direction, Endian.little);
      record.buffer.asUint8List().setRange(12, 12 + bytes.length, bytes);
      if (options) {
        record
          ..setUint32(
            20 + bytes.length,
            request.softWrap! ? 1 : 0,
            Endian.little,
          )
          ..setUint32(24 + bytes.length, request.overflow, Endian.little);
      }
      payload.add(record.buffer.asUint8List());
    }
    final bytes = payload.takeBytes();
    if (bytes.length + 16 > 16 * 1024 * 1024) {
      throw ArgumentError('Paragraph batch exceeds 16 MiB.');
    }
    final header = ByteData(16)
      ..setUint32(0, NativelyMeasurementProtocol.requestMagic, Endian.little)
      ..setUint32(4, options ? 25 : 24, Endian.little)
      ..setUint32(8, requests.length, Endian.little)
      ..setUint32(12, bytes.length, Endian.little);
    return (BytesBuilder(copy: false)
          ..add(header.buffer.asUint8List())
          ..add(bytes))
        .takeBytes();
  }

  void _validateParagraphRuns(NativeMeasurementRequest request) {
    if (request.spans.length > 65535) {
      throw ArgumentError('Too many native paragraph runs.');
    }

    var end = 0;
    for (final run in request.spans) {
      final boundary = run.end;
      final splitsSurrogate =
          boundary > 0 &&
          boundary < request.content.length &&
          request.content.codeUnitAt(boundary - 1) >= 0xd800 &&
          request.content.codeUnitAt(boundary - 1) <= 0xdbff &&
          request.content.codeUnitAt(boundary) >= 0xdc00 &&
          request.content.codeUnitAt(boundary) <= 0xdfff;

      if (run.start != end ||
          boundary <= run.start ||
          boundary > request.content.length ||
          splitsSurrogate ||
          !run.fontSize.isFinite ||
          run.fontSize < 0 ||
          (run.fontWeight != 0 &&
              (run.fontWeight < 100 ||
                  run.fontWeight > 900 ||
                  run.fontWeight % 100 != 0)) ||
          run.fontStyle < 0 ||
          run.fontStyle > 1) {
        throw ArgumentError('Invalid native paragraph metric runs.');
      }
      end = boundary;
    }
    if (request.spans.isNotEmpty && end != request.content.length) {
      throw ArgumentError('Native paragraph runs must cover the full text.');
    }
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
