// Canonical binary wire decoder for Natively text measurement responses.
//
// Conforms to docs/FFI_ABI.md and ADR-0012.

import 'dart:convert';
import 'dart:typed_data';

import 'measurement_protocol.dart';
import 'protocol.dart';

/// Native UI-owned profile/resource identity returned by a kind-0 query.
class NativeConfiguredButtonContext {
  const NativeConfiguredButtonContext({
    required this.platform,
    required this.mappingVersion,
    required this.metricContextSerial,
    required this.density,
    required this.locale,
    required this.resourceIdentity,
    this.appBarButtonHostingVersion = 0,
    this.appBarMenuVersion = 0,
    this.staticAppBarMeasurementVersion = 0,
    this.appBarContentVersion = 0,
    this.appBarPaintVersion = 0,
    this.appBarEdgeSurfaceVersion = 0,
    this.appBarStatusIconVersion = 0,
    this.appBarSubtreeVersion = 0,
    this.circularProgressVersion = 0,
    this.nativeImageVersion = 0,
    this.decorationImageStretchVersion = 0,
    this.iosGlassVersion = 0,
    this.iosGlassMorphVersion = 0,
    this.glassFallbackVersion = 0,
    this.paragraphMetricsVersion = 0,
    this.passiveAppBarActionsVersion = 0,
    this.appBarSearchVersion = 0,
    this.appBarSearchPlacementVersion = 0,
    this.appBarSearchEntryVersion = 0,
    this.scrollKeyboardDismissalVersion = 0,
    this.scrollPagingVersion = 0,
    this.appBarSearchResultsLifecycleVersion = 0,
    this.searchResultsReleasePublication = 0,
    this.nativeButtonTypographyVersion = 0,
    this.labelButtonVariantsVersion = 0,
    this.nativeButtonIconMetricsVersion = 0,
    this.nativeThemeVersion = 0,
    this.navigationBarOptionsVersion = 0,
    this.platformSheetOptionsVersion = 0,
    this.navigationArtworkVersion = 0,
    this.iosNavigationBarBadgeAppearanceVersion = 0,
    this.iosNavigationBarAppearanceVersion = 0,
    this.iosStandalonePersistentSearchVersion = 0,
    this.detachedSearchVersion = 0,
    this.osMajorVersion,
    this.osMinorVersion,
    this.osPatchVersion,
  });

  /// Optional AppBar native-control hosting capability; zero means absent.
  final int appBarButtonHostingVersion;
  final int appBarMenuVersion;

  /// Independent static Android AppBar intrinsic capability; zero means absent.
  final int staticAppBarMeasurementVersion;

  /// Independent subtitle/alignment projection; not OS feature availability.
  final int appBarContentVersion;
  final int appBarPaintVersion;
  final int appBarEdgeSurfaceVersion;
  final int appBarStatusIconVersion;

  /// Independent native-slot subtree hosting capability (ADR-0045).
  final int appBarSubtreeVersion;

  final int circularProgressVersion;
  final int nativeImageVersion;
  final int decorationImageStretchVersion;
  final int iosGlassVersion;
  final int iosGlassMorphVersion;
  final int glassFallbackVersion;
  final int paragraphMetricsVersion;
  final int passiveAppBarActionsVersion;
  final int appBarSearchVersion;
  final int appBarSearchPlacementVersion;
  final int appBarSearchEntryVersion;

  /// Independent reversible keyboard-dismissal property capability.
  final int scrollKeyboardDismissalVersion;
  final int scrollPagingVersion;

  /// Independent results lifetime protocol; not an OS availability flag.
  final int appBarSearchResultsLifecycleVersion;

  /// Independent release-only publication admission; not OS availability.
  final int searchResultsReleasePublication;

  /// Independent Android native-default button typography capability.
  final int nativeButtonTypographyVersion;
  final int labelButtonVariantsVersion;

  /// Independent Android native-default icon metrics capability.
  final int nativeButtonIconMetricsVersion;
  final int nativeThemeVersion;
  final int navigationBarOptionsVersion;
  final int platformSheetOptionsVersion;
  final int navigationArtworkVersion;
  final int iosNavigationBarBadgeAppearanceVersion;
  final int iosNavigationBarAppearanceVersion;
  final int iosStandalonePersistentSearchVersion;
  final int detachedSearchVersion;

  final int platform;
  final int mappingVersion;
  final int metricContextSerial;
  final double density;
  final String locale;
  final String resourceIdentity;

  /// Numeric host OS version. Absent on measurement contexts before v10.
  final int? osMajorVersion;
  final int? osMinorVersion;
  final int? osPatchVersion;

  void validate() {
    if ((platform != 1 && platform != 2) ||
        (mappingVersion < 1 || mappingVersion > 9) ||
        metricContextSerial <= 0 ||
        metricContextSerial > 0x7fffffffffffffff ||
        !density.isFinite ||
        density <= 0 ||
        locale.isEmpty ||
        resourceIdentity.isEmpty ||
        ((osMajorVersion != null ||
                osMinorVersion != null ||
                osPatchVersion != null) &&
            (osMajorVersion == null ||
                osMinorVersion == null ||
                osPatchVersion == null ||
                osMajorVersion! <= 0 ||
                osMajorVersion! > 0xffffffff ||
                osMinorVersion! < 0 ||
                osMinorVersion! > 0xffffffff ||
                osPatchVersion! < 0 ||
                osPatchVersion! > 0xffffffff))) {
      throw ArgumentError('Invalid native configured-button context.');
    }
  }
}

/// Decoded native text measurement result from the platform host.
class NativeMeasurementResult {
  /// Creates a measurement result.
  const NativeMeasurementResult({
    required this.width,
    required this.height,
    this.baseline,
    this.status = 0,
  });

  /// Measured width in logical points.
  final double width;

  /// Measured height in logical points.
  final double height;

  /// Baseline offset from top in logical points, or null if unavailable.
  final double? baseline;

  /// Native host status code (0 for success).
  final int status;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NativeMeasurementResult &&
          other.runtimeType == runtimeType &&
          other.width == width &&
          other.height == height &&
          other.baseline == baseline &&
          other.status == status);

  @override
  int get hashCode => Object.hash(width, height, baseline, status);

  @override
  String toString() =>
      'NativeMeasurementResult(width: $width, height: $height, baseline: $baseline, status: $status)';
}

class NativeParagraphResult extends NativeMeasurementResult {
  const NativeParagraphResult({
    required super.width,
    required super.height,
    required super.baseline,
    required this.left,
    required this.right,
    required this.top,
    required this.bottom,
    required this.finalBaseline,
    required this.direction,
  });

  final double left, right, top, bottom, finalBaseline;
  final int direction;

  @override
  bool operator ==(Object other) =>
      other is NativeParagraphResult &&
      super == other &&
      left == other.left &&
      right == other.right &&
      top == other.top &&
      bottom == other.bottom &&
      finalBaseline == other.finalBaseline &&
      direction == other.direction;

  @override
  int get hashCode => Object.hash(
    super.hashCode,
    left,
    right,
    top,
    bottom,
    finalBaseline,
    direction,
  );
}

/// Decodes binary measurement response buffers into [NativeMeasurementResult]s.
class NativelyMeasurementDecoder {
  const NativelyMeasurementDecoder();

  /// Version25 kind6 preserves ordinary size/baseline records in typed framing.
  List<NativeParagraphResult> decodeTextOptions(Uint8List bytes, int count) {
    if (bytes.length != 16 + count * 40) {
      throw const FormatException(
        'Invalid native text-options response length.',
      );
    }
    final data = ByteData.sublistView(bytes);
    if (data.getUint32(0, Endian.little) !=
            NativelyMeasurementProtocol.responseMagic ||
        data.getUint32(4, Endian.little) != 25 ||
        data.getUint32(8, Endian.little) != count ||
        data.getUint32(12, Endian.little) != bytes.length - 16) {
      throw const FormatException(
        'Invalid native text-options response header.',
      );
    }
    final results = <NativeParagraphResult>[];
    for (var i = 0; i < count; i++) {
      final start = 16 + i * 40;
      if (data.getUint32(start, Endian.little) != 40 ||
          data.getUint16(start + 4, Endian.little) != 6 ||
          data.getUint16(start + 6, Endian.little) != 0 ||
          data.getInt32(start + 8, Endian.little) != 0 ||
          data.getInt32(start + 36, Endian.little) != 0) {
        throw const FormatException(
          'Invalid native text-options response record.',
        );
      }
      final width = data.getFloat64(start + 12, Endian.little);
      final height = data.getFloat64(start + 20, Endian.little);
      final baseline = data.getFloat64(start + 28, Endian.little);
      if (![width, height, baseline].every((v) => v.isFinite && v >= 0)) {
        throw const FormatException('Invalid native text-options metrics.');
      }
      results.add(
        NativeParagraphResult(
          width: width,
          height: height,
          baseline: baseline,
          left: 0,
          right: 0,
          top: 0,
          bottom: 0,
          finalBaseline: 0,
          direction: 1,
        ),
      );
    }
    return results;
  }

  List<NativeParagraphResult> decodeParagraphs(
    Uint8List bytes,
    List<double> widths,
  ) {
    void fail() =>
        throw const FormatException('Malformed native paragraph response.');
    final count = widths.length;
    if (bytes.length < 16) fail();
    final data = ByteData.sublistView(bytes);
    int u32(int offset) => data.getUint32(offset, Endian.little);
    if (u32(0) != NativelyMeasurementProtocol.responseMagic ||
        u32(4) != 24 ||
        u32(8) != count ||
        u32(12) != bytes.length - 16) {
      fail();
    }
    final results = <NativeParagraphResult>[];
    var next = 16;
    for (var i = 0; i < count; i++) {
      final start = next;
      if (start + 12 > bytes.length) fail();
      final length = u32(start);
      final status = data.getInt32(start + 8, Endian.little);
      if (data.getUint16(start + 4, Endian.little) != 5 ||
          data.getUint16(start + 6, Endian.little) != 0) {
        fail();
      }
      if (length == 12 && status < 0) {
        throw StateError('Native paragraph measurement failed: $status');
      }
      if (start + 84 > bytes.length) fail();
      next += 84;
      if (u32(start) != 84 ||
          data.getUint16(start + 4, Endian.little) != 5 ||
          data.getUint16(start + 6, Endian.little) != 0 ||
          data.getInt32(start + 8, Endian.little) != 0 ||
          u32(start + 80) != 0) {
        fail();
      }
      final values = List.generate(
        8,
        (index) => data.getFloat64(start + 12 + index * 8, Endian.little),
      );
      final direction = data.getInt32(start + 76, Endian.little);
      if (values.any((v) => !v.isFinite || v < 0) ||
          values[3] > values[4] ||
          values[0] > widths[i] ||
          values[5] > values[6] ||
          values[6] > values[1] ||
          values[2] > values[1] ||
          values[7] < values[5] ||
          values[7] > values[6] ||
          (direction != -1 && direction != 1)) {
        fail();
      }
      results.add(
        NativeParagraphResult(
          width: values[0],
          height: values[1],
          baseline: values[2],
          left: values[3],
          right: values[4],
          top: values[5],
          bottom: values[6],
          finalBaseline: values[7],
          direction: direction,
        ),
      );
    }
    if (next != bytes.length) fail();
    return results;
  }

  NativeConfiguredButtonContext decodeButtonContext(
    Uint8List bytes, {
    int version = 3,
    int appBarButtonHostingVersion = 0,
    int appBarMenuVersion = 0,
    int staticAppBarMeasurementVersion = 0,
    int appBarContentVersion = 0,
    int appBarPaintVersion = 0,
    int appBarEdgeSurfaceVersion = 0,
    int appBarStatusIconVersion = 0,
    int appBarSubtreeVersion = 0,
    int circularProgressVersion = 0,
    int nativeImageVersion = 0,
    int decorationImageStretchVersion = 0,
    int iosGlassVersion = 0,
    int iosGlassMorphVersion = 0,
    int glassFallbackVersion = 0,
    int paragraphMetricsVersion = 0,
    int passiveAppBarActionsVersion = 0,
    int appBarSearchVersion = 0,
    int appBarSearchPlacementVersion = 0,
    int appBarSearchEntryVersion = 0,
    int scrollKeyboardDismissalVersion = 0,
    int scrollPagingVersion = 0,
    int appBarSearchResultsLifecycleVersion = 0,
    int searchResultsReleasePublication = 0,
    int nativeButtonTypographyVersion = 0,
    int labelButtonVariantsVersion = 0,
    int nativeButtonIconMetricsVersion = 0,
    int nativeThemeVersion = 0,
    int navigationBarOptionsVersion = 0,
    int platformSheetOptionsVersion = 0,
    int navigationArtworkVersion = 0,
    int iosNavigationBarBadgeAppearanceVersion = 0,
    int iosNavigationBarAppearanceVersion = 0,
    int iosStandalonePersistentSearchVersion = 0,
    int detachedSearchVersion = 0,
    NativeMeasurementDiagnostic? diagnostic,
  }) {
    _buttonEnvelope(bytes, 1, version);
    final record = _ButtonResponseReader(bytes, 16, bytes.length);
    final end = _buttonRecord(
      record,
      0,
      version: version,
      diagnostic: diagnostic,
    );
    if (end != bytes.length) record.fail('Trailing button context bytes.');
    final result = NativeConfiguredButtonContext(
      appBarButtonHostingVersion: appBarButtonHostingVersion,
      appBarMenuVersion: appBarMenuVersion,
      staticAppBarMeasurementVersion: staticAppBarMeasurementVersion,
      appBarContentVersion: appBarContentVersion,
      appBarPaintVersion: appBarPaintVersion,
      appBarEdgeSurfaceVersion: appBarEdgeSurfaceVersion,
      appBarStatusIconVersion: appBarStatusIconVersion,
      appBarSubtreeVersion: appBarSubtreeVersion,
      circularProgressVersion: circularProgressVersion,
      nativeImageVersion: nativeImageVersion,
      decorationImageStretchVersion: decorationImageStretchVersion,
      iosGlassVersion: iosGlassVersion,
      iosGlassMorphVersion: iosGlassMorphVersion,
      glassFallbackVersion: glassFallbackVersion,
      paragraphMetricsVersion: paragraphMetricsVersion,
      passiveAppBarActionsVersion: passiveAppBarActionsVersion,
      appBarSearchVersion: appBarSearchVersion,
      appBarSearchPlacementVersion: appBarSearchPlacementVersion,
      appBarSearchEntryVersion: appBarSearchEntryVersion,
      scrollKeyboardDismissalVersion: scrollKeyboardDismissalVersion,
      scrollPagingVersion: scrollPagingVersion,
      appBarSearchResultsLifecycleVersion: appBarSearchResultsLifecycleVersion,
      searchResultsReleasePublication: searchResultsReleasePublication,
      nativeButtonTypographyVersion: nativeButtonTypographyVersion,
      labelButtonVariantsVersion: labelButtonVariantsVersion,
      nativeButtonIconMetricsVersion: nativeButtonIconMetricsVersion,
      nativeThemeVersion: nativeThemeVersion,
      navigationBarOptionsVersion: navigationBarOptionsVersion,
      platformSheetOptionsVersion: platformSheetOptionsVersion,
      navigationArtworkVersion: navigationArtworkVersion,
      iosNavigationBarBadgeAppearanceVersion:
          iosNavigationBarBadgeAppearanceVersion,
      iosNavigationBarAppearanceVersion: iosNavigationBarAppearanceVersion,
      iosStandalonePersistentSearchVersion:
          iosStandalonePersistentSearchVersion,
      detachedSearchVersion: detachedSearchVersion,
      platform: record.u32(),
      mappingVersion: record.u32(),
      metricContextSerial: record.u64(),
      density: record.f64(),
      locale: record.string(),
      resourceIdentity: record.string(),
      osMajorVersion: version >= 10 ? record.u32() : null,
      osMinorVersion: version >= 10 ? record.u32() : null,
      osPatchVersion: version >= 10 ? record.u32() : null,
    );
    if (record.offset != end) {
      record.fail('Noncanonical button context record.');
    }
    try {
      result.validate();
      if (result.mappingVersion != version - 2) {
        throw ArgumentError('Wrong mapping version.');
      }
    } on ArgumentError {
      record.fail('Invalid button context.');
    }
    return result;
  }

  List<NativeMeasurementResult> decodeButtons(
    Uint8List bytes,
    List<int> serials, {
    int version = 3,
    String Function(int index)? describeRequest,
    NativeMeasurementDiagnostic? diagnostic,
  }) {
    return _decodeIntrinsicResults(
      bytes,
      serials,
      version: version,
      kind: 1,
      describeRequest: describeRequest,
      diagnostic: diagnostic,
    );
  }

  List<NativeMeasurementResult> decodeSymbols(
    Uint8List bytes,
    List<int> serials, {
    int version = 6,
    String Function(int index)? describeRequest,
    NativeMeasurementDiagnostic? diagnostic,
  }) => _decodeIntrinsicResults(
    bytes,
    serials,
    version: version,
    kind: 2,
    describeRequest: describeRequest,
    diagnostic: diagnostic,
  );

  List<NativeMeasurementResult> decodeProgress(
    Uint8List bytes,
    List<int> serials, {
    int version = 20,
    String Function(int index)? describeRequest,
    NativeMeasurementDiagnostic? diagnostic,
  }) => _decodeIntrinsicResults(
    bytes,
    serials,
    version: version,
    kind: 4,
    describeRequest: describeRequest,
    diagnostic: diagnostic,
  );

  List<NativeMeasurementResult> decodeAppBars(
    Uint8List bytes,
    List<int> serials,
    List<double> widths,
    List<double> densities, {
    int version = 12,
    String Function(int index)? describeRequest,
    NativeMeasurementDiagnostic? diagnostic,
  }) {
    if (widths.length != serials.length ||
        densities.length != serials.length ||
        widths.any((v) => !v.isFinite || v <= 0) ||
        densities.any((v) => !v.isFinite || v <= 0)) {
      throw ArgumentError('Invalid AppBar expected geometry.');
    }
    final results = _decodeIntrinsicResults(
      bytes,
      serials,
      version: version,
      kind: 3,
      describeRequest: describeRequest,
      diagnostic: diagnostic,
    );
    for (var i = 0; i < results.length; i++) {
      final result = results[i];
      if (result.width <= 0 ||
          result.height <= 0 ||
          (result.width - widths[i]).abs() > 1 / densities[i]) {
        throw NativelyWireFormatException(
          'Invalid AppBar dimensions.',
          16 + i * 52,
        );
      }
    }
    return results;
  }

  List<NativeMeasurementResult> _decodeIntrinsicResults(
    Uint8List bytes,
    List<int> serials, {
    required int version,
    required int kind,
    String Function(int index)? describeRequest,
    NativeMeasurementDiagnostic? diagnostic,
  }) {
    _buttonEnvelope(bytes, serials.length, version, appBar: kind == 3);
    final results = <NativeMeasurementResult>[];
    var offset = 16;
    for (var index = 0; index < serials.length; index++) {
      final serial = serials[index];
      final record = _ButtonResponseReader(bytes, offset, bytes.length);
      final end = _buttonRecord(
        record,
        kind,
        version: version,
        index: index,
        count: serials.length,
        describeRequest: describeRequest,
        diagnostic: diagnostic,
      );
      if (end - offset != 52) record.fail('Noncanonical button fit record.');
      final width = record.f64();
      final height = record.f64();
      if (record.u64() != 0 || record.f64() != 0) {
        record.fail('Button baseline/reserved fields must be zero.');
      }
      if (record.u64() != serial || serial <= 0) {
        record.fail('Stale button context serial.');
      }
      if (!width.isFinite || width < 0 || !height.isFinite || height < 0) {
        record.fail('Invalid native button dimensions.');
      }
      results.add(NativeMeasurementResult(width: width, height: height));
      offset = end;
    }
    if (offset != bytes.length) {
      throw NativelyWireFormatException('Trailing button fit bytes.', offset);
    }
    return results;
  }

  void _buttonEnvelope(
    Uint8List bytes,
    int count,
    int version, {
    bool appBar = false,
  }) {
    final record = _ButtonResponseReader(bytes, 0, bytes.length);
    if (record.u32() != NativelyMeasurementProtocol.responseMagic ||
        record.u32() != version ||
        (appBar
            ? version != 12 &&
                  version != 13 &&
                  version != 14 &&
                  version != 15 &&
                  version != 16 &&
                  version != 17 &&
                  version != 18 &&
                  version != 19 &&
                  version != 21 &&
                  version != 28 &&
                  version != 29
            : (version < 3 ||
                  version > 11 &&
                      version != 13 &&
                      version != 14 &&
                      version != 20 &&
                      version != 22 &&
                      version != 23 &&
                      version != 26))) {
      record.fail('Invalid button response magic/version.');
    }
    if (record.u32() != count ||
        record.u32() != bytes.length - 16 ||
        count > (bytes.length - 16) ~/ 12) {
      record.fail('Invalid button response count/payload.');
    }
  }

  int _buttonRecord(
    _ButtonResponseReader reader,
    int kind, {
    required int version,
    int index = 0,
    int count = 1,
    String Function(int index)? describeRequest,
    NativeMeasurementDiagnostic? diagnostic,
  }) {
    final start = reader.offset;
    final length = reader.u32();
    if (length < 12 || length > reader.limit - start) {
      reader.fail('Truncated button response record.');
    }
    reader.limit = start + length;
    if (reader.u16() != kind || reader.u16() != 0) {
      reader.fail('Unexpected button kind/flags.');
    }
    final status = reader.i32();
    if (status != 0) {
      if (length != 12 || status < -106 || status > -101) {
        reader.fail('Invalid button error record.');
      }
      final operation = switch (kind) {
        0 => 'Configured-button context query',
        1 => 'Configured-button fitting',
        2 => 'System symbol measurement',
        3 => 'AppBar intrinsic measurement',
        4 => 'Progress indicator measurement',
        _ => 'Intrinsic measurement kind $kind',
      };
      final request = describeRequest?.call(index);
      final nativeReason =
          diagnostic != null &&
              diagnostic.status == status &&
              diagnostic.index == index &&
              diagnostic.kind == kind
          ? diagnostic.reason
          : null;
      throw NativelyMeasurementProtocol.hostFailure(
        status,
        '$operation (NATR v$version, record ${index + 1} of $count).'
        '${request == null ? '' : ' $request'}',
        nativeReason: nativeReason,
      );
    }
    return start + length;
  }

  /// Decodes the exact Switch result framing and rejects incomplete batches.
  List<NativeMeasurementResult> decodeSwitch(Uint8List bytes, int count) =>
      _decodeStockSize(
        bytes,
        count,
        NativelyMeasurementProtocol.switchVersion,
        'Switch',
      );

  /// Decodes the exact Slider result framing and rejects incomplete batches.
  List<NativeMeasurementResult> decodeSlider(Uint8List bytes, int count) =>
      _decodeStockSize(
        bytes,
        count,
        NativelyMeasurementProtocol.sliderVersion,
        'Slider',
      );

  List<NativeMeasurementResult> decodeLinearProgress(
    Uint8List bytes,
    int count,
  ) => _decodeStockSize(
    bytes,
    count,
    NativelyMeasurementProtocol.linearProgressVersion,
    'LinearProgressIndicator',
  );

  List<NativeMeasurementResult> decodeSegmentedButton(
    Uint8List bytes,
    int count,
  ) => _decodeStockSize(
    bytes,
    count,
    NativelyMeasurementProtocol.segmentedButtonVersion,
    'SegmentedButton',
  );

  List<NativeMeasurementResult> _decodeStockSize(
    Uint8List bytes,
    int count,
    int version,
    String control,
  ) {
    const headerLength = NativelyMeasurementProtocol.headerLength;
    const resultLength = NativelyMeasurementProtocol.resultRecordLength;
    const endian = Endian.little;
    final payload = count * resultLength;
    if (count < 1 || count > 4096 || bytes.length != headerLength + payload) {
      throw FormatException('Invalid $control measurement result length.');
    }
    final data = ByteData.sublistView(bytes);
    if (data.getUint32(0, endian) !=
            NativelyMeasurementProtocol.responseMagic ||
        data.getUint32(4, endian) != version ||
        data.getUint32(8, endian) != count ||
        data.getUint32(12, endian) != payload) {
      throw FormatException('Invalid $control measurement result header.');
    }

    final results = <NativeMeasurementResult>[];
    for (
      var offset = headerLength;
      offset < bytes.length;
      offset += resultLength
    ) {
      final width = data.getFloat64(offset, endian);
      final height = data.getFloat64(offset + 8, endian);
      if (!width.isFinite ||
          width <= 0 ||
          !height.isFinite ||
          height <= 0 ||
          data.getFloat64(offset + 16, endian) != -1 ||
          data.getInt32(offset + 24, endian) != 0) {
        throw FormatException('Invalid native $control fitting result.');
      }
      results.add(NativeMeasurementResult(width: width, height: height));
    }
    return results;
  }

  /// Decodes [bytes] into a list of [NativeMeasurementResult]s.
  List<NativeMeasurementResult> decode(Uint8List bytes) {
    if (bytes.length < NativelyMeasurementProtocol.headerLength) {
      throw NativelyWireFormatException(
        'Response buffer length (${bytes.length}) smaller than header length (${NativelyMeasurementProtocol.headerLength})',
        0,
      );
    }

    final byteData = ByteData.sublistView(bytes);

    final magic = byteData.getUint32(0, Endian.little);
    if (magic != NativelyMeasurementProtocol.responseMagic) {
      throw NativelyWireFormatException(
        'Invalid response magic 0x${magic.toRadixString(16)} (expected 0x${NativelyMeasurementProtocol.responseMagic.toRadixString(16)})',
        0,
      );
    }

    final version = byteData.getUint32(4, Endian.little);
    if (version != 1 && version != 2) {
      throw NativelyWireFormatException(
        'Unsupported response version $version (expected 1 or 2)',
        4,
      );
    }

    final count = byteData.getUint32(8, Endian.little);
    final payloadLength = byteData.getUint32(12, Endian.little);

    final expectedPayloadLength =
        count * NativelyMeasurementProtocol.resultRecordLength;
    if (payloadLength != expectedPayloadLength) {
      throw NativelyWireFormatException(
        'Header payload length mismatch: header specifies $payloadLength bytes, expected $expectedPayloadLength for $count records',
        12,
      );
    }

    final totalExpected =
        NativelyMeasurementProtocol.headerLength + payloadLength;
    if (bytes.length < totalExpected) {
      throw NativelyWireFormatException(
        'Buffer truncated: buffer has ${bytes.length} bytes, expected $totalExpected',
        bytes.length,
      );
    }

    final results = <NativeMeasurementResult>[];
    var offset = NativelyMeasurementProtocol.headerLength;

    for (var i = 0; i < count; i++) {
      final width = byteData.getFloat64(offset, Endian.little);
      final height = byteData.getFloat64(offset + 8, Endian.little);
      final baselineVal = byteData.getFloat64(offset + 16, Endian.little);
      final status = byteData.getInt32(offset + 24, Endian.little);

      if (!width.isFinite || width < 0.0 || !height.isFinite || height < 0.0) {
        throw NativelyWireFormatException(
          'Invalid non-finite or negative geometry in measurement result #$i (width: $width, height: $height)',
          offset,
        );
      }

      results.add(
        NativeMeasurementResult(
          width: width,
          height: height,
          baseline: (baselineVal.isFinite && baselineVal >= 0.0)
              ? baselineVal
              : null,
          status: status,
        ),
      );

      offset += NativelyMeasurementProtocol.resultRecordLength;
    }

    return results;
  }
}

// Bounds are checked before every unaligned read and strict UTF-8 conversion.
class _ButtonResponseReader {
  _ButtonResponseReader(this.bytes, this.offset, this.limit)
    : data = ByteData.sublistView(bytes);

  final Uint8List bytes;
  final ByteData data;
  int offset;
  int limit;

  Never fail(String message) =>
      throw NativelyWireFormatException(message, offset);

  void require(int length) {
    if (length > limit - offset) fail('Truncated button response.');
  }

  int u16() {
    require(2);
    final value = data.getUint16(offset, Endian.little);
    offset += 2;
    return value;
  }

  int u32() {
    require(4);
    final value = data.getUint32(offset, Endian.little);
    offset += 4;
    return value;
  }

  int i32() {
    require(4);
    final value = data.getInt32(offset, Endian.little);
    offset += 4;
    return value;
  }

  int u64() {
    require(8);
    final value = data.getUint64(offset, Endian.little);
    offset += 8;
    return value;
  }

  double f64() {
    require(8);
    final value = data.getFloat64(offset, Endian.little);
    offset += 8;
    return value;
  }

  String string() {
    final length = u16();
    require(length);
    try {
      final value = utf8.decode(
        bytes.sublist(offset, offset + length),
        allowMalformed: false,
      );
      offset += length;
      return value;
    } on FormatException {
      fail('Invalid button UTF-8.');
    }
  }
}
