// Production FFI text measurement transport for Natively.
//
// Conforms to docs/FFI_ABI.md, docs/MODULE_BOUNDARIES.md, and ADR-0012.

import 'dart:convert';
import 'dart:ffi';
import 'dart:typed_data';

import '../wire/measurement_decoder.dart';
import '../wire/measurement_encoder.dart';
import '../wire/measurement_protocol.dart';
import '../wire/protocol.dart';
import 'bindings.dart';

final _malloc = DynamicLibrary.process()
    .lookupFunction<
      Pointer<Uint8> Function(IntPtr),
      Pointer<Uint8> Function(int)
    >('malloc');

final _free = DynamicLibrary.process()
    .lookupFunction<Void Function(Pointer), void Function(Pointer)>('free');

/// Production FFI transport that encodes [NativeMeasurementRequest]s into the
/// binary wire format and transmits them across the C ABI via a single
/// synchronous batch call.
class FfiMeasurementTransport {
  FfiMeasurementTransport({
    required this.bindings,
    this.encoder = const NativelyMeasurementEncoder(),
    this.decoder = const NativelyMeasurementDecoder(),
  });

  /// The active C ABI bindings.
  final NativelyFfiBindings bindings;

  /// The binary request encoder.
  final NativelyMeasurementEncoder encoder;

  /// The binary response decoder.
  final NativelyMeasurementDecoder decoder;

  int _nativeCrossingCount = 0;
  int _measuredLeafCount = 0;
  int _contextQueryCount = 0;

  /// Number of host FFI crossings made for measurement.
  int get nativeCrossingCount => _nativeCrossingCount;

  /// Total number of leaves measured across the host boundary.
  int get measuredLeafCount => _measuredLeafCount;

  int get contextQueryCount => _contextQueryCount;

  List<NativeMeasurementResult> measureSwitchBatch(List<int> serials) {
    if (serials.isEmpty) return const [];
    if (bindings.switchVersion?.call() != 1 || bindings.measureText == null) {
      throw UnsupportedError(
        'Switch requires native capability 1. Rebuild the native host.',
      );
    }
    final count = serials.length;
    final response = _exchange(
      encoder.encodeSwitch(serials),
      NativelyMeasurementProtocol.headerLength +
          NativelyMeasurementProtocol.resultRecordLength * count,
      count,
      operation: 'Switch measurement',
    );

    return decoder.decodeSwitch(response.bytes, count);
  }

  List<NativeMeasurementResult> measureSliderBatch(
    List<({int serial, double width})> requests,
  ) {
    if (requests.isEmpty) return const [];
    if (bindings.sliderVersion?.call() != 1 || bindings.measureText == null) {
      throw UnsupportedError(
        'Slider requires native capability 1. Rebuild the native host.',
      );
    }
    final count = requests.length;
    final response = _exchange(
      encoder.encodeSlider(requests),
      NativelyMeasurementProtocol.headerLength +
          NativelyMeasurementProtocol.resultRecordLength * count,
      count,
      operation: 'Slider measurement',
    );

    final fits = decoder.decodeSlider(response.bytes, count);
    for (var index = 0; index < count; index++) {
      if (fits[index].width != requests[index].width) {
        throw const FormatException(
          'Native Slider fit changed the offered width.',
        );
      }
    }
    return fits;
  }

  List<NativeMeasurementResult> measureLinearProgressBatch(
    List<({int serial, double width, bool indeterminate})> requests,
  ) {
    if (requests.isEmpty) return const [];
    if (bindings.linearProgressVersion?.call() != 1 ||
        bindings.measureText == null) {
      throw UnsupportedError(
        'LinearProgressIndicator requires native capability 1. Rebuild the native host.',
      );
    }
    final count = requests.length;
    final response = _exchange(
      encoder.encodeLinearProgress(requests),
      NativelyMeasurementProtocol.headerLength +
          NativelyMeasurementProtocol.resultRecordLength * count,
      count,
      operation: 'LinearProgressIndicator measurement',
    );

    final fits = decoder.decodeLinearProgress(response.bytes, count);
    for (var index = 0; index < count; index++) {
      if (fits[index].width != requests[index].width) {
        throw const FormatException(
          'Native linear progress fit changed the offered width.',
        );
      }
    }
    return fits;
  }

  List<NativeMeasurementResult> measureSegmentedButtonBatch(
    List<({int serial, String titles})> requests,
  ) {
    if (requests.isEmpty) return const [];
    if (bindings.segmentedButtonVersion?.call() != 1 ||
        bindings.measureText == null) {
      throw UnsupportedError(
        'SegmentedButton requires native capability 1. Rebuild the native host.',
      );
    }
    final count = requests.length;
    final response = _exchange(
      encoder.encodeSegmentedButton(requests),
      NativelyMeasurementProtocol.headerLength +
          NativelyMeasurementProtocol.resultRecordLength * count,
      count,
      operation: 'SegmentedButton measurement',
    );
    return decoder.decodeSegmentedButton(response.bytes, count);
  }

  List<NativeMeasurementResult> measureListTileBatch(
    List<({int serial, double width, double maxHeight, String configuration})>
    requests,
  ) {
    if (requests.isEmpty) return const [];
    final capability = bindings.listTileVersion?.call();
    if ((capability != 1 &&
            capability != 2 &&
            capability != 4 &&
            capability != 5 &&
            capability != 6 &&
            capability != 7 &&
            capability != 8 &&
            capability != 9 &&
            capability != 10 &&
            capability != 11) ||
        bindings.measureText == null) {
      throw UnsupportedError(
        'This native host does not support ListTile fitting.',
      );
    }
    if (requests.length > 4096) {
      throw ArgumentError('Too many ListTile fit records.');
    }

    const version = 30;
    const maxDimension = 65535.0;
    final encoded = <List<int>>[];
    var payloadLength = 0;
    for (var i = 0; i < requests.length; i++) {
      final request = requests[i];
      final descriptor = utf8.encode(request.configuration);
      final length = descriptor.length;
      if (request.serial <= 0 ||
          !request.width.isFinite ||
          request.width < 0 ||
          request.width > maxDimension ||
          !(request.maxHeight == double.infinity ||
              request.maxHeight >= 0 && request.maxHeight <= maxDimension) ||
          length == 0 ||
          length > 32768) {
        throw ArgumentError('Invalid ListTile fit record ${i + 1}.');
      }
      if (capability == 1) {
        final fields = jsonDecode(request.configuration);
        if (fields is! List || fields.isEmpty || fields.first != 1) {
          throw UnsupportedError(
            'Native section labels require ListTile capability 2.',
          );
        }
      }
      payloadLength += 32 + length;
      if (payloadLength > 16 * 1024 * 1024 - 16) {
        throw ArgumentError('ListTile fit batch exceeds the wire limit.');
      }
      encoded.add(descriptor);
    }

    const endian = Endian.little;
    final request = ByteData(16 + payloadLength)
      ..setUint32(0, 0x4d54414e, endian)
      ..setUint32(4, version, endian)
      ..setUint32(8, requests.length, endian)
      ..setUint32(12, payloadLength, endian);
    final bytes = request.buffer.asUint8List();
    var offset = 16;
    for (var i = 0; i < requests.length; i++) {
      final fit = requests[i];
      final configuration = encoded[i];
      final length = 32 + configuration.length;
      request
        ..setUint32(offset, length, endian)
        ..setUint32(offset + 4, i + 1, endian)
        ..setUint64(offset + 8, fit.serial, endian)
        ..setFloat64(offset + 16, fit.width, endian)
        ..setFloat64(
          offset + 24,
          fit.maxHeight.isFinite ? fit.maxHeight : -1,
          endian,
        );
      bytes.setAll(offset + 32, configuration);
      offset += length;
    }

    final resultLength = 16 + 32 * requests.length;
    final response = _exchange(
      bytes,
      resultLength,
      requests.length,
      operation: 'ListTile measurement',
    ).bytes;
    final result = ByteData.sublistView(response);
    if (response.length != resultLength ||
        result.getUint32(0, endian) != 0x5254414e ||
        result.getUint32(4, endian) != version ||
        result.getUint32(8, endian) != requests.length ||
        result.getUint32(12, endian) != resultLength - 16) {
      throw const FormatException('Invalid ListTile fit response framing.');
    }

    final fits = <NativeMeasurementResult>[];
    for (var i = 0; i < requests.length; i++) {
      final fit = requests[i];
      final offset = 16 + 32 * i;
      final width = result.getFloat64(offset + 16, endian);
      final height = result.getFloat64(offset + 24, endian);
      if (result.getUint32(offset, endian) != i + 1 ||
          result.getInt32(offset + 4, endian) != 0 ||
          result.getUint64(offset + 8, endian) != fit.serial ||
          width != fit.width ||
          !height.isFinite ||
          height < 0 ||
          height > fit.maxHeight) {
        throw FormatException('Invalid ListTile fit result ${i + 1}.');
      }
      fits.add(NativeMeasurementResult(width: width, height: height));
    }
    return fits;
  }

  double measureNavigationBar({
    required double width,
    required double maxHeight,
    required String configuration,
  }) {
    if (!width.isFinite || width <= 0 || maxHeight.isNaN || maxHeight < 0) {
      throw ArgumentError('Invalid NavigationBar measurement constraints.');
    }
    final config = utf8.encode(configuration);
    if (config.length > 16 * 1024 * 1024 - 32) {
      throw ArgumentError(
        'NavigationBar configuration exceeds the wire limit.',
      );
    }
    const version = 27;
    final packet = ByteData(32 + config.length)
      ..setUint32(0, 0x4d54414e, Endian.little)
      ..setUint32(4, version, Endian.little)
      ..setUint32(8, 1, Endian.little)
      ..setUint32(12, 16 + config.length, Endian.little)
      ..setFloat64(16, width, Endian.little)
      ..setFloat64(24, maxHeight.isFinite ? maxHeight : -1, Endian.little);
    final bytes = packet.buffer.asUint8List()..setAll(32, config);
    final response = _exchange(
      bytes,
      24,
      1,
      operation: 'NavigationBar measurement',
    ).bytes;
    if (response.length != 24) {
      throw const FormatException('Invalid NavigationBar measurement length.');
    }
    final result = ByteData.sublistView(response);
    final height = result.getFloat64(16, Endian.little);
    if (result.getUint32(0, Endian.little) != 0x5254414e ||
        result.getUint32(4, Endian.little) != version ||
        result.getUint32(8, Endian.little) != 1 ||
        result.getUint32(12, Endian.little) != 8 ||
        !height.isFinite ||
        height < 0) {
      throw const FormatException('Invalid NavigationBar measurement result.');
    }
    return height;
  }

  List<NativeParagraphResult> measureParagraphBatch(
    List<NativeParagraphRequest> requests,
  ) {
    if (requests.isEmpty) return const [];
    final options = requests.first.softWrap != null;
    final capability = options
        ? bindings.textParagraphOptionsVersion?.call()
        : bindings.paragraphMetricsVersion?.call();
    final requiredVersion = options && requests.any((r) => r.overflow != 0)
        ? 2
        : 1;
    if (capability == null ||
        capability < requiredVersion ||
        bindings.measureText == null) {
      throw UnsupportedError(
        'Native paragraph capability $requiredVersion is unavailable.',
      );
    }
    final response = _exchange(
      encoder.encodeParagraphs(requests),
      16 + requests.length * (options ? 40 : 84),
      requests.length,
      operation: options ? 'Text options measurement' : 'Paragraph measurement',
      describeRequest: (index) => _describeText(requests[index].text),
    );
    return options
        ? decoder.decodeTextOptions(response.bytes, requests.length)
        : decoder.decodeParagraphs(response.bytes, [
            for (final request in requests) request.text.maxWidth,
          ]);
  }

  /// Resets instrumentation counters.
  void resetMetrics() {
    _nativeCrossingCount = 0;
    _measuredLeafCount = 0;
    _contextQueryCount = 0;
  }

  /// Measures a batch of text requests across the C ABI boundary.
  List<NativeMeasurementResult> measureBatch(
    List<NativeMeasurementRequest> requests,
  ) {
    if (requests.isEmpty) return const [];

    final measureFn = bindings.measureText;
    if (measureFn == null) {
      throw UnsupportedError(
        'Native text measurement is not supported or exported by the current host.',
      );
    }

    final respCap =
        NativelyMeasurementProtocol.headerLength +
        requests.length * NativelyMeasurementProtocol.resultRecordLength +
        64;
    final response = _exchange(
      encoder.encode(requests),
      respCap,
      requests.length,
      operation: 'Text measurement',
      describeRequest: (index) => _describeText(requests[index]),
    );
    final results = decoder.decode(response.bytes);
    if (results.length != requests.length) {
      throw StateError('Native text measurement result count mismatch.');
    }
    for (var index = 0; index < results.length; index++) {
      final result = results[index];
      if (result.status != 0) {
        final diagnostic = response.diagnostic;
        throw NativelyMeasurementProtocol.hostFailure(
          result.status,
          'Text measurement (record ${index + 1} of ${results.length}). '
          '${_describeText(requests[index])}',
          nativeReason:
              diagnostic != null &&
                  diagnostic.status == result.status &&
                  diagnostic.index == index &&
                  diagnostic.kind == null
              ? diagnostic.reason
              : null,
        );
      }
    }
    return results;
  }

  void _requireButtons({int version = 3}) {
    final content = bindings.contentButtonMeasurementAbiVersion?.call();
    if (bindings.measurementAbiVersion?.call() != 3 ||
        // Newer content hosts retain previous records; explicit iOS control sizing needs v8.
        (version >= 5 && (content == null || content.clamp(0, 11) < version)) ||
        (version == 4 &&
            bindings.styledButtonMeasurementAbiVersion?.call() != 4) ||
        bindings.measureText == null) {
      throw UnsupportedError(
        'Host does not support configured-button measurement ABI $version.',
      );
    }
  }

  NativeConfiguredButtonContext queryButtonContext() {
    final content = bindings.contentButtonMeasurementAbiVersion?.call();
    final version = content != null && content >= 5
        ? content.clamp(5, 11)
        : bindings.styledButtonMeasurementAbiVersion?.call() == 4
        ? 4
        : 3;
    _requireButtons(version: version);
    _contextQueryCount++;
    final response = _exchange(
      encoder.encodeButtonContext(version: version),
      NativelyMeasurementProtocol.buttonContextResponseCapacity,
      0,
      operation: 'Configured-button context query',
    );
    return decoder.decodeButtonContext(
      response.bytes,
      version: version,
      diagnostic: response.diagnostic,
      appBarContentVersion: bindings.appBarContentAbiVersion?.call() ?? 0,
      appBarPaintVersion: bindings.appBarPaintVersion?.call() ?? 0,
      appBarEdgeSurfaceVersion: bindings.appBarEdgeSurfaceVersion?.call() ?? 0,
      appBarStatusIconVersion: bindings.appBarStatusIconVersion?.call() ?? 0,
      circularProgressVersion: bindings.circularProgressAbiVersion?.call() ?? 0,
      nativeImageVersion: bindings.nativeImageAbiVersion?.call() ?? 0,
      paragraphMetricsVersion: bindings.paragraphMetricsVersion?.call() ?? 0,
      decorationImageStretchVersion:
          bindings.decorationImageStretchVersion?.call() ?? 0,
      iosGlassVersion: bindings.iosGlassVersion?.call() ?? 0,
      iosGlassMorphVersion: bindings.iosGlassMorphVersion?.call() ?? 0,
      glassFallbackVersion: bindings.glassFallbackVersion?.call() ?? 0,
      passiveAppBarActionsVersion:
          bindings.passiveAppBarActionsAbiVersion?.call() ?? 0,
      appBarMenuVersion: bindings.appBarMenuAbiVersion?.call() ?? 0,
      appBarSubtreeVersion: bindings.appBarSubtreeAbiVersion?.call() ?? 0,
      appBarSearchVersion: bindings.appBarSearchAbiVersion?.call() ?? 0,
      appBarSearchPlacementVersion:
          bindings.appBarSearchPlacementVersion?.call() ?? 0,
      appBarSearchEntryVersion: bindings.appBarSearchEntryVersion?.call() ?? 0,
      scrollKeyboardDismissalVersion:
          bindings.scrollKeyboardDismissalVersion?.call() ?? 0,
      scrollPagingVersion: bindings.scrollPagingVersion?.call() ?? 0,
      appBarSearchResultsLifecycleVersion:
          bindings.appBarSearchResultsLifecycleVersion?.call() ?? 0,
      searchResultsReleasePublication:
          bindings.searchResultsReleasePublication?.call() ?? 0,
      staticAppBarMeasurementVersion:
          bindings.staticAppBarMeasurementAbiVersion?.call() ?? 0,
      nativeButtonTypographyVersion:
          bindings.nativeButtonTypographyAbiVersion?.call() ?? 0,
      labelButtonVariantsVersion:
          bindings.labelButtonVariantsAbiVersion?.call() ?? 0,
      nativeThemeVersion: bindings.nativeThemeAbiVersion?.call() ?? 0,
      navigationBarOptionsVersion:
          bindings.navigationBarOptionsVersion?.call() ?? 0,
      navigationArtworkVersion: bindings.navigationArtworkVersion?.call() ?? 0,
      platformSheetOptionsVersion:
          bindings.platformSheetOptionsVersion?.call() ?? 0,
      iosNavigationBarBadgeAppearanceVersion:
          bindings.iosNavigationBarBadgeAppearanceVersion?.call() ?? 0,
      iosStandalonePersistentSearchVersion:
          bindings.iosStandalonePersistentSearchVersion?.call() ?? 0,
      iosNavigationBarAppearanceVersion:
          bindings.iosNavigationBarAppearanceVersion?.call() ?? 0,
      detachedSearchVersion: bindings.detachedSearchVersion?.call() ?? 0,
      nativeButtonIconMetricsVersion:
          bindings.nativeButtonIconMetricsAbiVersion?.call() ?? 0,
      appBarButtonHostingVersion:
          bindings.appBarButtonHostingAbiVersion?.call() ?? 0,
    );
  }

  List<NativeMeasurementResult> measureButtonBatch(
    List<NativeConfiguredButtonRequest> requests,
  ) {
    if (requests.isEmpty) return const [];
    // NATM envelopes have one version; mixed requests retain their original order.
    final glyph = requests.first.glyphFit != null;
    final preferred = requests.first.preferredContentWidth != null;
    if (requests.any(
      (r) =>
          (r.glyphFit != null) != glyph ||
          (r.preferredContentWidth != null) != preferred,
    )) {
      return [
        for (final request in requests) ...measureButtonBatch([request]),
      ];
    }
    final version = glyph
        ? 26
        : preferred
        ? 23
        : requests.any((r) => r.iconMetricsVersion == 1)
        ? 14
        : requests.any((r) => r.typographyVersion == 1)
        ? 13
        : requests.first.context.mappingVersion + 2;
    _requireButtons(
      version: version == 23 || version == 26
          ? (requests.first.context.platform == 1 ? 11 : 5)
          : version >= 13
          ? 5
          : version,
    );
    final subtreeVersion = bindings.appBarSubtreeAbiVersion?.call();
    if (glyph && subtreeVersion != 3) {
      throw UnsupportedError(
        'Composed icon fitting requires native subtree capability 3.',
      );
    }
    if (preferred && subtreeVersion != 2 && subtreeVersion != 3) {
      throw UnsupportedError(
        'Body-subtree fitting requires native subtree capability 2.',
      );
    }
    if (version == 14 &&
        bindings.nativeButtonIconMetricsAbiVersion?.call() != 1) {
      throw UnsupportedError(
        'Host does not support native button icon metrics capability 1.',
      );
    }
    if ((version == 13 || version == 14) &&
        bindings.nativeButtonTypographyAbiVersion?.call() != 1) {
      throw UnsupportedError(
        'Host does not support native button typography capability 1.',
      );
    }
    if (requests.any((request) => request.family == 1 && request.style > 1) &&
        bindings.labelButtonVariantsAbiVersion?.call() != 1) {
      throw UnsupportedError(
        'Host does not support label-button variants capability 1.',
      );
    }
    final bytes = encoder.encodeButtons(requests, version: version);

    String describeRequest(int index) =>
        _describeButton(requests[index], subtreeVersion);
    final response = _exchange(
      bytes,
      16 + 52 * requests.length,
      requests.length,
      operation: 'Configured-button fitting',
      describeRequest: describeRequest,
    );
    return decoder.decodeButtons(
      response.bytes,
      requests
          .map((request) => request.context.metricContextSerial)
          .toList(growable: false),
      version: version,
      describeRequest: describeRequest,
      diagnostic: response.diagnostic,
    );
  }

  List<NativeMeasurementResult> measureAppBarBatch(
    List<NativeStaticAppBarRequest> requests,
  ) {
    if (requests.isEmpty) return const [];
    final capability = bindings.staticAppBarMeasurementAbiVersion?.call() ?? 0;
    if (capability < 1 ||
        capability > 7 ||
        requests.any(
          (request) =>
              request.context.staticAppBarMeasurementVersion != capability ||
              (request.requiresContentExtension && capability < 3) ||
              ((request.presentation == 0 || request.presentation == 3) &&
                  capability < 2),
        ) ||
        bindings.measureText == null) {
      throw UnsupportedError(
        'Host does not support the requested AppBar intrinsic measurement capability.',
      );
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
    if (requests.any((r) => r.searchPresent) &&
        bindings.appBarSearchAbiVersion?.call() != 1) {
      throw UnsupportedError(
        'Host does not support AppBar search capability 1.',
      );
    }
    if (requests.any((r) => r.searchPlacement != 0) &&
        bindings.appBarSearchPlacementVersion?.call() != 1) {
      throw UnsupportedError(
        'Host does not support AppBar search placement capability 1.',
      );
    }
    if ((version == 18 ||
            version >= 28 && requests.any((r) => r.searchEntry != 0)) &&
        bindings.appBarSearchEntryVersion?.call() != 1) {
      throw UnsupportedError(
        'Host does not support AppBar search entry capability 1.',
      );
    }
    if ((version == 19 ||
            version == 21 ||
            requests.any((r) => r.subtrees.isNotEmpty)) &&
        (capability < 4 ||
            !const [
              1,
              2,
              3,
            ].contains(bindings.appBarSubtreeAbiVersion?.call()))) {
      throw UnsupportedError(
        'Host does not support AppBar subtree sizing capability 1.',
      );
    }
    if ((version == 21 ||
            requests.any((r) => r.actionPresentations.contains(3))) &&
        (capability < 5 ||
            bindings.passiveAppBarActionsAbiVersion?.call() != 1)) {
      throw UnsupportedError(
        'Host does not support passive AppBar actions capability 1.',
      );
    }
    final hasButtons = requests.any(
      (r) => r.leading != null || r.actions.any((b) => b != null),
    );
    if ((version == 14 || (version >= 15 && hasButtons)) &&
        bindings.nativeButtonIconMetricsAbiVersion?.call() != 1) {
      throw UnsupportedError(
        'Host does not support native button icon metrics capability 1.',
      );
    }
    if ((version == 13 || version == 14 || (version >= 15 && hasButtons)) &&
        bindings.nativeButtonTypographyAbiVersion?.call() != 1) {
      throw UnsupportedError(
        "Host does not support native button typography capability 1.",
      );
    }
    String describeRequest(int index) {
      final request = requests[index];
      return '${_describeContext(request.context)}, width=${request.width}, '
          'presentation=${request.presentation}, actions=${request.actions.length}, '
          'subtrees=${request.subtrees.length}, AppBar capability=$capability.';
    }

    final response = _exchange(
      encoder.encodeAppBars(requests),
      16 + 52 * requests.length,
      requests.length,
      operation: 'AppBar intrinsic measurement',
      describeRequest: describeRequest,
    );
    return decoder.decodeAppBars(
      response.bytes,
      requests.map((r) => r.context.metricContextSerial).toList(),
      requests.map((r) => r.width).toList(),
      requests.map((r) => r.context.density).toList(),
      version: version,
      describeRequest: describeRequest,
      diagnostic: response.diagnostic,
    );
  }

  List<NativeMeasurementResult> measureProgressBatch(
    List<NativeProgressIndicatorRequest> requests,
  ) {
    if (requests.isEmpty) return const [];
    final capability = bindings.circularProgressAbiVersion?.call() ?? 0;
    if (![1, 2].contains(capability) ||
        bindings.measureText == null ||
        requests.any((r) => r.mappingVersion == 2 && capability != 2)) {
      throw UnsupportedError(
        'Circular progress requires a compatible native host. Rebuild the host or omit androidVariant/iosStyle.',
      );
    }
    for (final request in requests) {
      request.validate();
    }
    final results = List<NativeMeasurementResult?>.filled(
      requests.length,
      null,
    );
    // Default records remain v20. Split mixed requests through the same exchange;
    // nothing is returned to the cache until every group is validated.
    for (final mapping in [1, 2]) {
      final indices = [
        for (var i = 0; i < requests.length; i++)
          if (requests[i].mappingVersion == mapping) i,
      ];
      if (indices.isEmpty) continue;
      final group = [for (final i in indices) requests[i]];
      String describeRequest(int index) {
        final request = group[index];
        return '${_describeContext(request.context)}, '
            '${_describeBounds(request.minWidth, request.maxWidth, request.minHeight, request.maxHeight)}, '
            'progress capability=$capability.';
      }

      final response = _exchange(
        encoder.encodeProgress(group),
        16 + 52 * group.length,
        group.length,
        operation: 'Progress indicator measurement',
        describeRequest: describeRequest,
      );
      final decoded = decoder.decodeProgress(
        response.bytes,
        group.map((r) => r.context.metricContextSerial).toList(),
        version: mapping == 2 ? 22 : 20,
        describeRequest: describeRequest,
        diagnostic: response.diagnostic,
      );
      for (var i = 0; i < indices.length; i++) {
        results[indices[i]] = decoded[i];
      }
    }
    for (var i = 0; i < results.length; i++) {
      requests[i].validateResult(results[i]!);
    }
    return results.cast<NativeMeasurementResult>();
  }

  List<NativeMeasurementResult> measureSymbolBatch(
    List<NativeSystemSymbolRequest> requests,
  ) {
    if (requests.isEmpty) return const [];
    final version = requests.first.context.mappingVersion + 2;
    _requireButtons(version: version);
    String describeRequest(int index) {
      final request = requests[index];
      return '${_describeContext(request.context)}, '
          'symbol=${_describeSymbol(request.name)}, size=${request.pointSize}, '
          'weight=${request.weight}.';
    }

    final response = _exchange(
      encoder.encodeSymbols(requests),
      16 + 52 * requests.length,
      requests.length,
      operation: 'System symbol measurement',
      describeRequest: describeRequest,
    );
    return decoder.decodeSymbols(
      response.bytes,
      requests.map((request) => request.context.metricContextSerial).toList(),
      version: version,
      describeRequest: describeRequest,
      diagnostic: response.diagnostic,
    );
  }

  ({Uint8List bytes, NativeMeasurementDiagnostic? diagnostic}) _exchange(
    Uint8List reqBytes,
    int respCap,
    int leaves, {
    required String operation,
    String Function(int index)? describeRequest,
  }) {
    final measureFn = bindings.measureText;
    if (measureFn == null) {
      throw UnsupportedError('Native measurement is unavailable.');
    }
    final diagnosticFn = bindings.measureTextWithDiagnostics;

    final reqPtr = _malloc(reqBytes.length);
    if (reqPtr == nullptr) {
      throw const NativelyHostException(
        -1,
        'Failed to allocate measurement request.',
      );
    }
    final respPtr = _malloc(respCap);
    if (respPtr == nullptr) {
      _free(reqPtr);
      throw NativelyHostException(
        NativeHostErrorCode.errorNullPointer.code,
        'Failed to allocate memory for native measurement response buffer',
      );
    }

    final outLenPtr = _malloc(8).cast<Uint64>();
    if (outLenPtr == nullptr) {
      _free(reqPtr);
      _free(respPtr);
      throw NativelyHostException(
        NativeHostErrorCode.errorNullPointer.code,
        'Failed to allocate memory for native measurement length output',
      );
    }

    const capacity = NativelyMeasurementProtocol.diagnosticCapacity;
    final diagnosticPtr = diagnosticFn == null
        ? nullptr.cast<Uint8>()
        : _malloc(capacity + sizeOf<Uint64>());
    try {
      reqPtr.asTypedList(reqBytes.length).setAll(0, reqBytes);
      outLenPtr.value = 0;
      _nativeCrossingCount++;
      _measuredLeafCount += leaves;

      final int status;
      NativeMeasurementDiagnostic? diagnostic;
      if (diagnosticFn != null && diagnosticPtr != nullptr) {
        final diagnosticLength = (diagnosticPtr + capacity).cast<Uint64>();
        diagnosticLength.value = 0;
        status = diagnosticFn(
          reqPtr,
          reqBytes.length,
          respPtr,
          respCap,
          outLenPtr,
          diagnosticPtr,
          capacity,
          diagnosticLength,
        );
        final length = diagnosticLength.value;
        if (length > 0 && length <= capacity) {
          diagnostic = NativelyMeasurementProtocol.decodeDiagnostic(
            diagnosticPtr.asTypedList(length),
          );
        }
      } else {
        status = measureFn(
          reqPtr,
          reqBytes.length,
          respPtr,
          respCap,
          outLenPtr,
        );
      }

      if (status != 0) {
        final header = ByteData.sublistView(reqBytes);
        final version = header.getUint32(4, Endian.little);
        final count = header.getUint32(8, Endian.little);
        final records = count == 1 ? 'request record' : 'request records';
        final kind = version >= 3 && reqBytes.length >= 22
            ? header.getUint16(20, Endian.little)
            : null;
        final diagnosticIndex = diagnostic?.index;
        if (diagnostic?.status != status ||
            (diagnostic?.kind != null && diagnostic?.kind != kind) ||
            (diagnosticIndex != null && diagnosticIndex >= count)) {
          diagnostic = null;
        }
        final index = diagnostic?.index ?? (count == 1 ? 0 : null);
        final request = index == null ? null : describeRequest?.call(index);
        final record = diagnostic?.index == null
            ? ''
            : ', record ${index! + 1}';
        throw NativelyMeasurementProtocol.hostFailure(
          status,
          '$operation exchange (NATM v$version, $count $records$record).'
          '${request == null ? '' : ' $request'}',
          nativeReason: diagnostic?.reason,
        );
      }

      final bytesWritten = outLenPtr.value;
      if (bytesWritten < 16 || bytesWritten > respCap) {
        throw const NativelyWireFormatException(
          'Native measurement out-length exceeds allocated capacity.',
          0,
        );
      }
      return (
        bytes: Uint8List.fromList(respPtr.asTypedList(bytesWritten)),
        diagnostic: diagnostic,
      );
    } finally {
      _free(reqPtr);
      _free(respPtr);
      _free(outLenPtr);
      if (diagnosticPtr != nullptr) _free(diagnosticPtr);
    }
  }
}

String _describeContext(NativeConfiguredButtonContext context) {
  final platform = context.platform == 1 ? 'iOS' : 'Android';
  final os = context.osMajorVersion == null
      ? ''
      : ' ${context.osMajorVersion}.${context.osMinorVersion}.${context.osPatchVersion}';
  return '$platform$os, mapping=${context.mappingVersion}, '
      'context=${context.metricContextSerial}, density=${context.density}';
}

String _describeBounds(
  double minWidth,
  double maxWidth,
  double minHeight,
  double maxHeight,
) {
  String limit(double value) => value == -1 ? 'unbounded' : '$value';
  return 'width=$minWidth..${limit(maxWidth)}, height=$minHeight..${limit(maxHeight)}';
}

String _describeText(NativeMeasurementRequest request) =>
    'fontSize=${request.fontSize}, textScale=${request.textScaleFactor}, '
    '${_describeBounds(0, request.maxWidth, 0, request.maxHeight)}.';

final _systemSymbolName = RegExp(r'^[a-zA-Z0-9._-]{1,80}$');

String _describeSymbol(String name) =>
    _systemSymbolName.hasMatch(name) ? name : '<name omitted>';

String _describeButton(
  NativeConfiguredButtonRequest request,
  int? subtreeVersion,
) {
  final glyph = request.glyphFit;
  final symbol = request.iconTag == 3 || glyph != null
      ? ', symbol=${_describeSymbol(request.iconSymbol)}'
      : '';
  final hosted = glyph == null
      ? ''
      : ', glyph owner=${glyph.owner}, appearance flags=${glyph.appearanceFlags}, '
            'subtree capability=${subtreeVersion ?? 0}';
  return '${_describeContext(request.context)}, '
      '${_describeBounds(request.minWidth, request.maxWidth, request.minHeight, request.maxHeight)}, '
      'family=${request.family}, style=${request.style}, icon mode=${request.iconTag}'
      '$symbol, icon size=${request.iconSize ?? 'default'}$hosted.';
}
