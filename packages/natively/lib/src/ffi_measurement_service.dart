import 'package:natively_ffi/natively_ffi.dart';
import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_layout/natively_layout.dart';

/// Connects intrinsic text, button and symbol requests to host measurement.
///
/// Implements [IntrinsicMeasurementService]. Conforms to ADR-0012, docs/LAYOUT.md, and docs/MODULE_BOUNDARIES.md.
/// Delegates binary framing and ABI calls to [FfiMeasurementTransport] without directly importing `dart:ffi`.
class FfiMeasurementService extends IntrinsicMeasurementService {
  FfiMeasurementService({
    required NativelyFfiBindings bindings,
    FfiMeasurementTransport? transport,
  }) : transport = transport ?? FfiMeasurementTransport(bindings: bindings);

  /// The active FFI measurement transport.
  final FfiMeasurementTransport transport;

  /// Number of host FFI crossings made for measurement.
  int get nativeCrossingCount => transport.nativeCrossingCount;

  /// Total number of leaves measured across the host boundary.
  int get measuredLeafCount => transport.measuredLeafCount;

  /// Resets instrumentation counters.
  void resetMetrics() => transport.resetMetrics();

  @override
  List<MeasurementResult> measureSegmentedButtonBatch(
    List<SegmentedButtonMeasurementRequest> requests,
  ) {
    final fits = transport.measureSegmentedButtonBatch([
      for (final request in requests)
        (serial: request.serial, titles: request.titles),
    ]);

    return [
      for (final fit in fits)
        MeasurementResult(size: Size(fit.width, fit.height)),
    ];
  }

  @override
  List<MeasurementResult> measureLinearProgressBatch(
    List<LinearProgressMeasurementRequest> requests,
  ) {
    final fits = transport.measureLinearProgressBatch([
      for (final request in requests)
        (
          serial: request.serial,
          width: request.width,
          indeterminate: request.indeterminate,
        ),
    ]);

    return [
      for (final fit in fits)
        MeasurementResult(size: Size(fit.width, fit.height)),
    ];
  }

  @override
  List<MeasurementResult> measureSliderBatch(
    List<SliderMeasurementRequest> requests,
  ) {
    final fits = transport.measureSliderBatch([
      for (final request in requests)
        (serial: request.serial, width: request.width),
    ]);

    return [
      for (final fit in fits)
        MeasurementResult(size: Size(fit.width, fit.height)),
    ];
  }

  @override
  List<MeasurementResult> measureSwitchBatch(
    List<SwitchMeasurementRequest> requests,
  ) {
    final fits = transport.measureSwitchBatch([
      for (final request in requests) request.serial,
    ]);

    return [
      for (final fit in fits)
        MeasurementResult(size: Size(fit.width, fit.height)),
    ];
  }

  @override
  List<MeasurementResult> measureListTileBatch(
    List<ListTileMeasurementRequest> requests,
  ) {
    final fits = transport.measureListTileBatch([
      for (final request in requests)
        (
          serial: request.serial,
          width: request.width,
          maxHeight: request.maxHeight,
          configuration: request.configuration,
        ),
    ]);
    return [
      for (final fit in fits)
        MeasurementResult(size: Size(fit.width, fit.height)),
    ];
  }

  @override
  double measureNavigationBar({
    required double width,
    required double maxHeight,
    required String configuration,
  }) => transport.measureNavigationBar(
    width: width,
    maxHeight: maxHeight,
    configuration: configuration,
  );

  @override
  List<MeasurementResult> measureParagraphBatch(
    List<ParagraphMeasurementRequest> requests,
  ) {
    final native = <NativeParagraphRequest>[];
    for (final request in requests) {
      final options = request.softWrap != null;
      if (!options && request.context?.paragraphMetricsVersion != 1) {
        throw UnsupportedError('Native paragraph geometry is unavailable.');
      }
      final text = request.text;
      if (!options) _validatePhase6Request(text);
      if (!options && text.runs.isNotEmpty) {
        throw UnsupportedError(
          'Native trailing paragraphs admit plain text only.',
        );
      }
      native.add(
        NativeParagraphRequest(
          text: NativeMeasurementRequest(
            content: text.content,
            fontSize: text.fontSize,
            fontFamily: text.fontFamily ?? '',
            fontWeight: text.fontWeight?.value ?? 0,
            fontStyle: text.fontStyle == FontStyle.italic ? 1 : 0,
            textScaleFactor: text.textScaleFactor,
            maxWidth: text.maxWidth.isFinite ? text.maxWidth : -1,
            maxHeight: -1,
            maxLines: text.maxLines ?? -1,
            spans: [
              for (final run in text.runs)
                NativeMeasurementSpan(
                  start: run.start,
                  end: run.end,
                  fontSize: run.fontSize,
                  fontWeight: run.fontWeight?.value ?? 0,
                  fontStyle: run.fontStyle == FontStyle.italic ? 1 : 0,
                  fontFamily: run.fontFamily ?? '',
                ),
            ],
          ),
          alignment: request.alignment,
          direction: request.direction == TextDirection.rtl ? 0 : 1,
          softWrap: request.softWrap,
          overflow: request.overflow,
        ),
      );
    }
    final results = transport.measureParagraphBatch(native);
    return [
      for (var i = 0; i < results.length; i++)
        MeasurementResult(
          size: Size(results[i].width, results[i].height),
          baseline: results[i].baseline,
          paragraph: requests[i].softWrap != null
              ? null
              : NativeParagraphMetrics(
                  left: results[i].left,
                  right: results[i].right,
                  top: results[i].top,
                  bottom: results[i].bottom,
                  baseline: results[i].finalBaseline,
                  direction: results[i].direction < 0
                      ? TextDirection.rtl
                      : TextDirection.ltr,
                ),
        ),
    ];
  }

  @override
  ConfiguredButtonMeasurementContext queryButtonContext() {
    final context = transport.queryButtonContext();
    return ConfiguredButtonMeasurementContext(
      appBarButtonHostingVersion: context.appBarButtonHostingVersion,
      appBarMenuVersion: context.appBarMenuVersion,
      staticAppBarMeasurementVersion: context.staticAppBarMeasurementVersion,
      appBarContentVersion: context.appBarContentVersion,
      appBarPaintVersion: context.appBarPaintVersion,
      appBarEdgeSurfaceVersion: context.appBarEdgeSurfaceVersion,
      appBarStatusIconVersion: context.appBarStatusIconVersion,
      appBarSubtreeVersion: context.appBarSubtreeVersion,
      circularProgressVersion: context.circularProgressVersion,
      nativeImageVersion: context.nativeImageVersion,
      decorationImageStretchVersion: context.decorationImageStretchVersion,
      iosGlassVersion: context.iosGlassVersion,
      iosGlassMorphVersion: context.iosGlassMorphVersion,
      glassFallbackVersion: context.glassFallbackVersion,
      paragraphMetricsVersion: context.paragraphMetricsVersion,
      passiveAppBarActionsVersion: context.passiveAppBarActionsVersion,
      appBarSearchVersion: context.appBarSearchVersion,
      appBarSearchPlacementVersion: context.appBarSearchPlacementVersion,
      appBarSearchEntryVersion: context.appBarSearchEntryVersion,
      scrollKeyboardDismissalVersion: context.scrollKeyboardDismissalVersion,
      scrollPagingVersion: context.scrollPagingVersion,
      appBarSearchResultsLifecycleVersion:
          context.appBarSearchResultsLifecycleVersion,
      searchResultsReleasePublication: context.searchResultsReleasePublication,
      nativeButtonTypographyVersion: context.nativeButtonTypographyVersion,
      labelButtonVariantsVersion: context.labelButtonVariantsVersion,
      nativeButtonIconMetricsVersion: context.nativeButtonIconMetricsVersion,
      nativeThemeVersion: context.nativeThemeVersion,
      navigationBarOptionsVersion: context.navigationBarOptionsVersion,
      navigationArtworkVersion: context.navigationArtworkVersion,
      platformSheetOptionsVersion: context.platformSheetOptionsVersion,
      iosNavigationBarBadgeAppearanceVersion:
          context.iosNavigationBarBadgeAppearanceVersion,
      iosStandalonePersistentSearchVersion:
          context.iosStandalonePersistentSearchVersion,
      iosNavigationBarAppearanceVersion:
          context.iosNavigationBarAppearanceVersion,
      detachedSearchVersion: context.detachedSearchVersion,
      platform: context.platform,
      mappingVersion: context.mappingVersion,
      metricContextSerial: context.metricContextSerial,
      density: context.density,
      locale: context.locale,
      resourceIdentity: context.resourceIdentity,
      osMajorVersion: context.osMajorVersion,
      osMinorVersion: context.osMinorVersion,
      osPatchVersion: context.osPatchVersion,
    );
  }

  @override
  List<MeasurementResult> measureProgressBatch(
    List<ProgressIndicatorMeasurementRequest> requests,
  ) {
    for (final r in requests) {
      r.validate();
    }
    return transport
        .measureProgressBatch(
          requests
              .map(
                (r) => NativeProgressIndicatorRequest(
                  context: NativeConfiguredButtonContext(
                    platform: r.context.platform,
                    mappingVersion: r.context.mappingVersion,
                    metricContextSerial: r.context.metricContextSerial,
                    density: r.context.density,
                    resourceIdentity: r.context.resourceIdentity,
                    locale: r.context.locale,
                    circularProgressVersion: r.context.circularProgressVersion,
                    nativeImageVersion: r.context.nativeImageVersion,
                  ),
                  brightness: r.brightness,
                  direction: r.direction,
                  determinate: r.determinate,
                  strokeWidth: r.strokeWidth,
                  trackGap: r.trackGap,
                  androidVariant: r.androidVariant,
                  iosStyle: r.iosStyle,
                  minWidth: r.minWidth,
                  maxWidth: r.maxWidth.isFinite ? r.maxWidth : -1,
                  minHeight: r.minHeight,
                  maxHeight: r.maxHeight.isFinite ? r.maxHeight : -1,
                ),
              )
              .toList(),
        )
        .map((r) => MeasurementResult(size: Size(r.width, r.height)))
        .toList();
  }

  @override
  List<MeasurementResult> measureSymbolBatch(
    List<SystemSymbolMeasurementRequest> requests,
  ) {
    for (final request in requests) {
      request.validate();
    }
    final native = requests
        .map(
          (request) => NativeSystemSymbolRequest(
            context: NativeConfiguredButtonContext(
              nativeButtonTypographyVersion:
                  request.context.nativeButtonTypographyVersion,
              nativeButtonIconMetricsVersion:
                  request.context.nativeButtonIconMetricsVersion,
              nativeThemeVersion: request.context.nativeThemeVersion,
              platform: request.context.platform,
              mappingVersion: request.context.mappingVersion,
              metricContextSerial: request.context.metricContextSerial,
              density: request.context.density,
              locale: request.context.locale,
              resourceIdentity: request.context.resourceIdentity,
              osMajorVersion: request.context.osMajorVersion,
              osMinorVersion: request.context.osMinorVersion,
              osPatchVersion: request.context.osPatchVersion,
            ),
            name: request.name,
            pointSize: request.pointSize,
            weight: request.weight.value,
          ),
        )
        .toList();
    return transport
        .measureSymbolBatch(native)
        .map(
          (result) =>
              MeasurementResult(size: Size(result.width, result.height)),
        )
        .toList();
  }

  @override
  List<MeasurementResult> measureButtonBatch(
    List<ConfiguredButtonMeasurementRequest> requests,
  ) {
    for (final request in requests) {
      request.validate();
    }
    final native = requests.map(_nativeButton).toList(growable: false);
    return transport
        .measureButtonBatch(native)
        .map(
          (result) =>
              MeasurementResult(size: Size(result.width, result.height)),
        )
        .toList(growable: false);
  }

  NativeConfiguredButtonRequest _nativeButton(
    ConfiguredButtonMeasurementRequest request,
  ) => NativeConfiguredButtonRequest(
    context: NativeConfiguredButtonContext(
      appBarSubtreeVersion: request.context.appBarSubtreeVersion,
      labelButtonVariantsVersion: request.context.labelButtonVariantsVersion,
      nativeButtonTypographyVersion:
          request.context.nativeButtonTypographyVersion,
      nativeButtonIconMetricsVersion:
          request.context.nativeButtonIconMetricsVersion,
      nativeThemeVersion: request.context.nativeThemeVersion,
      platform: request.context.platform,
      mappingVersion: request.context.mappingVersion,
      metricContextSerial: request.context.metricContextSerial,
      density: request.context.density,
      locale: request.context.locale,
      resourceIdentity: request.context.resourceIdentity,
      osMajorVersion: request.context.osMajorVersion,
      osMinorVersion: request.context.osMinorVersion,
      osPatchVersion: request.context.osPatchVersion,
    ),
    glyphFit: request.glyphFit,
    preferredContentWidth: request.preferredContentWidth,
    preferredContentHeight: request.preferredContentHeight,
    typographyVersion: request.typographyVersion,
    iconMetricsVersion: request.iconMetricsVersion,
    iconSizeScale: request.iconSizeScale,
    title: request.title,
    family: request.family,
    style: request.style,
    fontFamily: request.fontFamily ?? '',
    fontSize: request.fontSize,
    fontWeight: request.fontWeight?.value ?? 0,
    fontStyle: request.fontStyle?.index ?? 255,
    textScale: request.textScaleFactor,
    direction: request.direction,
    alignment: request.alignment,
    linePolicy: request.linePolicy,
    minWidth: request.minWidth,
    maxWidth: request.maxWidth.isFinite ? request.maxWidth : -1,
    minHeight: request.minHeight,
    maxHeight: request.maxHeight.isFinite ? request.maxHeight : -1,
    brightness: request.brightness,
    paddingMode: request.paddingMode,
    paddingLeft: request.padding.left,
    paddingTop: request.padding.top,
    paddingRight: request.padding.right,
    paddingBottom: request.padding.bottom,
    titleMode: request.titleMode,
    spans: request.spans
        .map(
          (r) => NativeMeasurementSpan(
            start: r.start,
            end: r.end,
            fontSize: r.fontSize,
            fontWeight: r.fontWeight?.value ?? 0,
            fontStyle: r.fontStyle?.index ?? 255,
            fontFamily: r.fontFamily ?? '',
          ),
        )
        .toList(growable: false),
    iconTag: request.iconTag,
    iconSelector: request.iconSelector,
    iconSymbol: request.iconSymbol,
    iosControlSize: request.iosControlSize,
    iosAppearance: request.iosAppearance,
    iosCornerStyle: request.iosCornerStyle,
    iconCodePoint: request.iconCodePoint,
    iconFontWeight: request.iconFontWeight,
    iconSize: request.iconSize,
    iconGap: request.iconGap,
    iconPlacement: request.iconPlacement,
    iconMirror: request.iconMirror,
  );

  @override
  List<MeasurementResult> measureAppBarBatch(
    List<StaticAppBarMeasurementRequest> requests,
  ) {
    for (final request in requests) {
      request.validate();
    }
    final native = requests
        .map(
          (r) => NativeStaticAppBarRequest(
            context: NativeConfiguredButtonContext(
              nativeButtonTypographyVersion:
                  r.context.nativeButtonTypographyVersion,
              nativeButtonIconMetricsVersion:
                  r.context.nativeButtonIconMetricsVersion,
              nativeThemeVersion: r.context.nativeThemeVersion,
              platform: r.context.platform,
              mappingVersion: r.context.mappingVersion,
              metricContextSerial: r.context.metricContextSerial,
              density: r.context.density,
              locale: r.context.locale,
              resourceIdentity: r.context.resourceIdentity,
              staticAppBarMeasurementVersion:
                  r.context.staticAppBarMeasurementVersion,
              appBarContentVersion: r.context.appBarContentVersion,
              appBarPaintVersion: r.context.appBarPaintVersion,
              appBarEdgeSurfaceVersion: r.context.appBarEdgeSurfaceVersion,
              appBarStatusIconVersion: r.context.appBarStatusIconVersion,
              appBarSubtreeVersion: r.context.appBarSubtreeVersion,
              appBarMenuVersion: r.context.appBarMenuVersion,
              passiveAppBarActionsVersion:
                  r.context.passiveAppBarActionsVersion,
              circularProgressVersion: r.context.circularProgressVersion,
              nativeImageVersion: r.context.nativeImageVersion,
              appBarSearchVersion: r.context.appBarSearchVersion,
              appBarSearchPlacementVersion:
                  r.context.appBarSearchPlacementVersion,
              appBarSearchEntryVersion: r.context.appBarSearchEntryVersion,
              scrollKeyboardDismissalVersion:
                  r.context.scrollKeyboardDismissalVersion,
              scrollPagingVersion: r.context.scrollPagingVersion,
              appBarSearchResultsLifecycleVersion:
                  r.context.appBarSearchResultsLifecycleVersion,
              searchResultsReleasePublication:
                  r.context.searchResultsReleasePublication,
            ),
            subtrees: r.subtrees
                .map(
                  (s) => NativeAppBarSubtreeSize(
                    role: s.role,
                    mode: s.mode,
                    actionIndex: s.actionIndex,
                    width: s.width,
                    height: s.height,
                  ),
                )
                .toList(growable: false),
            width: r.width,
            presentation: r.presentation,
            title: r.title,
            startPadding: r.startPadding,
            endPadding: r.endPadding,
            titleSpacing: r.titleSpacing,
            actionsPadding: r.actionsPadding,
            direction: r.direction,
            brightness: r.brightness,
            textScale: r.textScale,
            fontFamily: r.fontFamily,
            fontSize: r.fontSize,
            fontWeight: r.fontWeight,
            fontStyle: r.fontStyle,
            compactAlignment: r.compactAlignment,
            expandedAlignment: r.expandedAlignment,
            searchPresent: r.searchPresent,
            searchPlacement: r.searchPlacement,
            searchEntry: r.searchEntry,
            searchHint: r.searchHint,
            searchColor: r.searchColor,
            searchFamily: r.searchFamily,
            searchSize: r.searchSize,
            searchWeight: r.searchWeight,
            searchStyle: r.searchStyle,
            subtitlePresent: r.subtitlePresent,
            subtitle: r.subtitle,
            subtitleDirection: r.subtitleDirection,
            subtitleFontFamily: r.subtitleFontFamily,
            subtitleFontSize: r.subtitleFontSize,
            subtitleFontWeight: r.subtitleFontWeight,
            subtitleFontStyle: r.subtitleFontStyle,
            automaticLeading: r.automaticLeading,
            leadingPresentation: r.leadingPresentation,
            actionPresentations: r.actionPresentations,
            leading: r.leading == null ? null : _nativeButton(r.leading!),
            actions: r.actions
                .map((b) => b == null ? null : _nativeButton(b))
                .toList(growable: false),
          ),
        )
        .toList(growable: false);
    final results = transport
        .measureAppBarBatch(native)
        .map((r) => MeasurementResult(size: Size(r.width, r.height)))
        .toList(growable: false);
    for (var i = 0; i < results.length; i++) {
      requests[i].validateResult(results[i]);
    }
    return results;
  }

  @override
  MeasurementResult measure(MeasurementRequest request) {
    return measureBatch([request]).first;
  }

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) {
    if (requests.isEmpty) return const [];

    for (final request in requests) {
      _validatePhase6Request(request);
    }

    final nativeRequests = requests.map((req) {
      return NativeMeasurementRequest(
        content: req.content,
        fontSize: req.fontSize,
        fontWeight: req.fontWeight?.value ?? 0,
        fontStyle: req.fontStyle == FontStyle.italic ? 1 : 0,
        fontFamily: req.fontFamily ?? '',
        maxWidth: req.maxWidth.isFinite ? req.maxWidth : -1.0,
        // Phase 6 intrinsic measurement is width-driven. Height constraints are
        // applied by Dart after the intrinsic result returns, so both hosts see
        // an unconstrained measurement height and cannot diverge here.
        maxHeight: -1.0,
        maxLines: req.maxLines ?? -1,
        textScaleFactor: req.textScaleFactor,
        spans: req.runs
            .map(
              (r) => NativeMeasurementSpan(
                start: r.start,
                end: r.end,
                fontSize: r.fontSize,
                fontWeight: r.fontWeight?.value ?? 0,
                fontStyle: r.fontStyle == FontStyle.italic ? 1 : 0,
                fontFamily: r.fontFamily ?? '',
              ),
            )
            .toList(growable: false),
      );
    }).toList();

    final results = transport.measureBatch(nativeRequests);

    return results.map((r) {
      return MeasurementResult(
        size: Size(r.width, r.height),
        baseline: r.baseline,
      );
    }).toList();
  }
}

void _validatePhase6Request(MeasurementRequest request) {
  if (request.runs.any(
    (r) => r.fontSize <= 0 || r.fontWeight == null || r.fontStyle == null,
  )) {
    throw ArgumentError('Ordinary Text requires concrete run typography.');
  }
  if (request.lineHeight != null) {
    throw UnsupportedError(
      'Phase 6 production text measurement does not support lineHeight yet.',
    );
  }
  if (request.maxLines != null && request.maxLines! <= 0) {
    throw ArgumentError.value(
      request.maxLines,
      'request.maxLines',
      'must be null or greater than zero',
    );
  }
  if (request.wrappingMode != null &&
      request.wrappingMode != 'wrap' &&
      request.wrappingMode != 'noWrap') {
    throw UnsupportedError(
      'Production text measurement supports only wrap and noWrap.',
    );
  }
  if (request.wrappingMode == 'noWrap' && request.maxWidth.isFinite) {
    throw UnsupportedError(
      'A noWrap production measurement must use an unconstrained width so '
      'the native measurer cannot introduce line breaks.',
    );
  }
  if (request.locale != null) {
    throw UnsupportedError(
      'Locale-aware production text measurement is owned by a later environment/typography phase.',
    );
  }
  if (request.properties.isNotEmpty) {
    throw UnsupportedError(
      'Phase 6 production text measurement does not accept arbitrary measurement properties.',
    );
  }
}
