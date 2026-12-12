// ignore_for_file: prefer_initializing_formals

// Intrinsic measurement contracts for Natively layout.
//
// Conforms to docs/LAYOUT.md and ADR-0012. Establishes the architectural boundary for
// leaf measurement without native/platform dependencies.

import 'dart:math' as math;

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_geometry/natively_geometry.dart';

import 'layout_node.dart';

/// The disjoint metric keys accepted by the existing intrinsic-measurement LRU.
sealed class MeasurementKey {
  const MeasurementKey();
}

/// Preferred stock segmented control size in the active native metric context.
final class SegmentedButtonMeasurementRequest extends MeasurementKey {
  const SegmentedButtonMeasurementRequest(this.serial, this.titles);

  final int serial;

  /// Ordered titles encoded as a JSON string array for retained cache identity.
  final String titles;

  @override
  bool operator ==(Object other) =>
      other is SegmentedButtonMeasurementRequest &&
      other.serial == serial &&
      other.titles == titles;

  @override
  int get hashCode =>
      Object.hash(SegmentedButtonMeasurementRequest, serial, titles);
}

/// Fitted linear progress size for the active native mode and available width.
final class LinearProgressMeasurementRequest extends MeasurementKey {
  const LinearProgressMeasurementRequest(
    this.serial,
    this.width,
    this.indeterminate,
  );

  final int serial;
  final double width;
  final bool indeterminate;

  @override
  bool operator ==(Object other) =>
      other is LinearProgressMeasurementRequest &&
      other.serial == serial &&
      other.width == width &&
      other.indeterminate == indeterminate;

  @override
  int get hashCode => Object.hash(
    LinearProgressMeasurementRequest,
    serial,
    width,
    indeterminate,
  );
}

/// Fitted slider size for a positive finite width and native metric context.
final class SliderMeasurementRequest extends MeasurementKey {
  const SliderMeasurementRequest(this.serial, this.width);

  final int serial;
  final double width;

  @override
  bool operator ==(Object other) =>
      other is SliderMeasurementRequest &&
      other.serial == serial &&
      other.width == width;

  @override
  int get hashCode => Object.hash(SliderMeasurementRequest, serial, width);
}

/// Natural switch size in the active native fitting context.
final class SwitchMeasurementRequest extends MeasurementKey {
  const SwitchMeasurementRequest(this.serial);

  final int serial;

  @override
  bool operator ==(Object other) =>
      other is SwitchMeasurementRequest && other.serial == serial;

  @override
  int get hashCode => Object.hash(SwitchMeasurementRequest, serial);
}

/// Intrinsic fit for a native row at the width allocated by Dart layout.
final class ListTileMeasurementRequest extends MeasurementKey {
  const ListTileMeasurementRequest({
    required this.serial,
    required this.width,
    required this.maxHeight,
    required this.configuration,
  });

  final int serial;
  final double width;
  final double maxHeight;
  final String configuration;

  @override
  bool operator ==(Object other) =>
      other is ListTileMeasurementRequest &&
      serial == other.serial &&
      width == other.width &&
      maxHeight == other.maxHeight &&
      configuration == other.configuration;

  @override
  int get hashCode => Object.hash(serial, width, maxHeight, configuration);
}

/// Geometry of the final line painted by the same native paragraph owner.
class NativeParagraphMetrics {
  const NativeParagraphMetrics({
    required this.left,
    required this.right,
    required this.top,
    required this.bottom,
    required this.baseline,
    required this.direction,
  });

  final double left, right, top, bottom, baseline;
  final TextDirection direction;

  @override
  bool operator ==(Object other) =>
      other is NativeParagraphMetrics &&
      left == other.left &&
      right == other.right &&
      top == other.top &&
      bottom == other.bottom &&
      baseline == other.baseline &&
      direction == other.direction;

  @override
  int get hashCode =>
      Object.hash(left, right, top, bottom, baseline, direction);
}

/// Native paragraph measurement. A nonnull softWrap selects resolved Text options.
class ParagraphMeasurementRequest extends MeasurementKey {
  const ParagraphMeasurementRequest({
    required this.text,
    required this.context,
    required this.alignment,
    required this.direction,
    this.softWrap,
    this.overflow = 0,
  });

  final MeasurementRequest text;
  final ConfiguredButtonMeasurementContext? context;
  final bool? softWrap;
  final int overflow;
  final int alignment;
  final TextDirection direction;

  @override
  bool operator ==(Object other) =>
      other is ParagraphMeasurementRequest &&
      text == other.text &&
      context == other.context &&
      softWrap == other.softWrap &&
      overflow == other.overflow &&
      alignment == other.alignment &&
      direction == other.direction;

  @override
  int get hashCode =>
      Object.hash(text, context, alignment, direction, softWrap, overflow);
}

/// Native circular-control metrics; appearance and status do not change fitting.
class ProgressIndicatorMeasurementRequest extends MeasurementKey {
  const ProgressIndicatorMeasurementRequest({
    required this.context,
    this.brightness = 1,
    this.direction = 1,
    bool determinate = false,
    double? strokeWidth,
    double? trackGap,
    this.androidVariant = 0,
    this.iosStyle = 0,
    this.minWidth = 0,
    this.maxWidth = double.infinity,
    this.minHeight = 0,
    this.maxHeight = double.infinity,
  }) : _determinate = determinate,
       _strokeWidth = strokeWidth,
       _trackGap = trackGap;

  final ConfiguredButtonMeasurementContext context;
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
      throw UnsupportedError(
        'CircularProgressIndicator requires native circular progress capability 1. Rebuild the native host.',
      );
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
        !max.isNaN &&
        max >= min &&
        (context.platform != 2 ||
            (min * context.density <= 0x3fffffff &&
                (!max.isFinite || max * context.density <= 0x3fffffff)));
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
      throw ArgumentError('Invalid circular progress metrics or constraints.');
    }
  }

  void validateResult(MeasurementResult result) {
    final s = result.size;
    if (!s.width.isFinite ||
        !s.height.isFinite ||
        s.width < minWidth ||
        s.width > maxWidth ||
        s.height < minHeight ||
        s.height > maxHeight ||
        result.baseline != null) {
      throw StateError(
        'Native circular progress returned invalid constrained metrics.',
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      other is ProgressIndicatorMeasurementRequest &&
      context == other.context &&
      brightness == other.brightness &&
      direction == other.direction &&
      determinate == other.determinate &&
      strokeWidth == other.strokeWidth &&
      trackGap == other.trackGap &&
      androidVariant == other.androidVariant &&
      iosStyle == other.iosStyle &&
      minWidth == other.minWidth &&
      maxWidth == other.maxWidth &&
      minHeight == other.minHeight &&
      maxHeight == other.maxHeight;

  @override
  int get hashCode => Object.hash(
    context,
    brightness,
    direction,
    determinate,
    strokeWidth,
    trackGap,
    androidVariant,
    iosStyle,
    minWidth,
    maxWidth,
    minHeight,
    maxHeight,
  );
}

/// UI-owned resource identity negotiated once at framework ingress, not by leaves.
class ConfiguredButtonMeasurementContext {
  const ConfiguredButtonMeasurementContext({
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

  /// Independent application menu projection/event capability (ADR-0047).
  final int appBarMenuVersion;

  /// Independent static Android AppBar intrinsic capability; zero means absent.
  final int staticAppBarMeasurementVersion;

  /// Independent subtitle/alignment projection; not OS feature availability.
  final int appBarContentVersion;
  final int appBarPaintVersion;

  /// Optional compact Android Scaffold surface that includes safe insets.
  final int appBarEdgeSurfaceVersion;

  /// Route status icon contrast supported by the application root.
  final int appBarStatusIconVersion;

  /// Independent native-slot subtree hosting capability (ADR-0045).
  final int appBarSubtreeVersion;

  final int circularProgressVersion;
  final int nativeImageVersion;

  /// Independent native nine-grid decoration capability; zero means absent.
  final int decorationImageStretchVersion;
  final int iosGlassVersion;
  final int iosGlassMorphVersion;
  final int glassFallbackVersion;
  final int paragraphMetricsVersion;
  final int passiveAppBarActionsVersion;

  /// Independent adaptive search capability; zero means absent.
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

  /// Optional native profiles for filled, tonal, outlined and elevated label buttons.
  final int labelButtonVariantsVersion;

  /// Independent Android native-default icon metrics capability.
  final int nativeButtonIconMetricsVersion;

  /// Semantic native palette property and selected destination image contract.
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

  /// Managed subtitle availability, independently of host protocol compatibility.
  bool get supportsAppBarSubtitle =>
      const [1, 2, 3, 4, 5].contains(appBarContentVersion) &&
      (platform == 2 || (platform == 1 && (osMajorVersion ?? 0) >= 26));

  /// The iOS host can designate a multiline editor as route content scroll.
  bool get supportsAppBarContentEditor =>
      platform == 1 && appBarContentVersion >= 5;

  bool get supportsDeterminateCircularProgress =>
      [1, 2].contains(circularProgressVersion) && platform == 2;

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
      throw ArgumentError('Invalid configured-button measurement context.');
    }
  }

  @override
  bool operator ==(Object other) =>
      other is ConfiguredButtonMeasurementContext &&
      appBarButtonHostingVersion == other.appBarButtonHostingVersion &&
      appBarMenuVersion == other.appBarMenuVersion &&
      staticAppBarMeasurementVersion == other.staticAppBarMeasurementVersion &&
      appBarContentVersion == other.appBarContentVersion &&
      appBarPaintVersion == other.appBarPaintVersion &&
      appBarEdgeSurfaceVersion == other.appBarEdgeSurfaceVersion &&
      appBarStatusIconVersion == other.appBarStatusIconVersion &&
      appBarSubtreeVersion == other.appBarSubtreeVersion &&
      circularProgressVersion == other.circularProgressVersion &&
      nativeImageVersion == other.nativeImageVersion &&
      decorationImageStretchVersion == other.decorationImageStretchVersion &&
      iosGlassVersion == other.iosGlassVersion &&
      iosGlassMorphVersion == other.iosGlassMorphVersion &&
      glassFallbackVersion == other.glassFallbackVersion &&
      paragraphMetricsVersion == other.paragraphMetricsVersion &&
      passiveAppBarActionsVersion == other.passiveAppBarActionsVersion &&
      appBarSearchVersion == other.appBarSearchVersion &&
      appBarSearchPlacementVersion == other.appBarSearchPlacementVersion &&
      appBarSearchEntryVersion == other.appBarSearchEntryVersion &&
      scrollKeyboardDismissalVersion == other.scrollKeyboardDismissalVersion &&
      scrollPagingVersion == other.scrollPagingVersion &&
      appBarSearchResultsLifecycleVersion ==
          other.appBarSearchResultsLifecycleVersion &&
      searchResultsReleasePublication ==
          other.searchResultsReleasePublication &&
      nativeButtonTypographyVersion == other.nativeButtonTypographyVersion &&
      labelButtonVariantsVersion == other.labelButtonVariantsVersion &&
      nativeButtonIconMetricsVersion == other.nativeButtonIconMetricsVersion &&
      nativeThemeVersion == other.nativeThemeVersion &&
      navigationBarOptionsVersion == other.navigationBarOptionsVersion &&
      platformSheetOptionsVersion == other.platformSheetOptionsVersion &&
      navigationArtworkVersion == other.navigationArtworkVersion &&
      iosNavigationBarBadgeAppearanceVersion ==
          other.iosNavigationBarBadgeAppearanceVersion &&
      iosNavigationBarAppearanceVersion ==
          other.iosNavigationBarAppearanceVersion &&
      iosStandalonePersistentSearchVersion ==
          other.iosStandalonePersistentSearchVersion &&
      detachedSearchVersion == other.detachedSearchVersion &&
      platform == other.platform &&
      mappingVersion == other.mappingVersion &&
      metricContextSerial == other.metricContextSerial &&
      density == other.density &&
      locale == other.locale &&
      resourceIdentity == other.resourceIdentity &&
      osMajorVersion == other.osMajorVersion &&
      osMinorVersion == other.osMinorVersion &&
      osPatchVersion == other.osPatchVersion;

  @override
  int get hashCode => Object.hashAll([
    appBarButtonHostingVersion,
    appBarMenuVersion,
    staticAppBarMeasurementVersion,
    appBarContentVersion,
    appBarPaintVersion,
    appBarEdgeSurfaceVersion,
    appBarStatusIconVersion,
    appBarSubtreeVersion,
    circularProgressVersion,
    nativeImageVersion,
    decorationImageStretchVersion,
    iosGlassVersion,
    iosGlassMorphVersion,
    glassFallbackVersion,
    paragraphMetricsVersion,
    passiveAppBarActionsVersion,
    appBarSearchVersion,
    appBarSearchPlacementVersion,
    appBarSearchEntryVersion,
    scrollKeyboardDismissalVersion,
    scrollPagingVersion,
    appBarSearchResultsLifecycleVersion,
    searchResultsReleasePublication,
    nativeButtonTypographyVersion,
    labelButtonVariantsVersion,
    nativeButtonIconMetricsVersion,
    nativeThemeVersion,
    (
      navigationBarOptionsVersion,
      detachedSearchVersion,
      platformSheetOptionsVersion,
    ),
    navigationArtworkVersion,
    iosNavigationBarBadgeAppearanceVersion,
    iosNavigationBarAppearanceVersion,
    iosStandalonePersistentSearchVersion,
    platform,
    mappingVersion,
    metricContextSerial,
    density,
    locale,
    resourceIdentity,
    osMajorVersion,
    osMinorVersion,
    osPatchVersion,
  ]);
}

/// Preferred passive content extent for the independently negotiated v19 record.
class AppBarSubtreeSize {
  const AppBarSubtreeSize({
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
      other is AppBarSubtreeSize &&
      role == other.role &&
      mode == other.mode &&
      actionIndex == other.actionIndex &&
      width == other.width &&
      height == other.height;

  @override
  int get hashCode => Object.hash(role, mode, actionIndex, width, height);
}

/// Content-only native AppBar fitting at a Dart-allocated width (ADR-0042).
class StaticAppBarMeasurementRequest extends MeasurementKey {
  StaticAppBarMeasurementRequest({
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
    List<int>? actionPresentations,
    List<ConfiguredButtonMeasurementRequest?> actions = const [],
    List<AppBarSubtreeSize> subtrees = const [],
  }) : subtrees = List.unmodifiable(subtrees),
       actions = List.unmodifiable(actions),
       actionPresentations = List.unmodifiable(
         actionPresentations ?? List.filled(actions.length, 1),
       );

  final ConfiguredButtonMeasurementContext context;
  final double width;
  final double? startPadding, endPadding;
  final double? titleSpacing;
  final ({double start, double top, double end, double bottom})? actionsPadding;
  final int presentation, direction, brightness;
  final String title, fontFamily;
  final double textScale, fontSize;
  final int fontWeight, fontStyle;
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
  final ConfiguredButtonMeasurementRequest? leading;
  final List<ConfiguredButtonMeasurementRequest?> actions;
  final int leadingPresentation;
  final List<int> actionPresentations;
  final List<AppBarSubtreeSize> subtrees;

  void validate() {
    context.validate();
    if (context.platform != 2 ||
        context.mappingVersion != 3 ||
        context.staticAppBarMeasurementVersion < 1 ||
        context.staticAppBarMeasurementVersion > 7 ||
        ((presentation == 0 || presentation == 3) &&
            context.staticAppBarMeasurementVersion < 2)) {
      throw UnsupportedError(
        'Host does not support AppBar intrinsic measurement for this presentation (standard/pinned row require capability v2).',
      );
    }
    if (startPadding != null || endPadding != null) {
      if (context.staticAppBarMeasurementVersion < 6) {
        throw UnsupportedError('Host requires AppBar padding capability 6.');
      }
      if ([startPadding, endPadding].any(
        (value) =>
            value != null &&
            (!value.isFinite ||
                value < 0 ||
                value * context.density > 0x1fffffff),
      )) {
        throw ArgumentError('Invalid AppBar measurement padding.');
      }
    }
    if (titleSpacing != null || actionsPadding != null) {
      if (context.staticAppBarMeasurementVersion != 7 || presentation != 0) {
        throw UnsupportedError(
          'AppBar compact spacing requires standard intrinsic capability 7.',
        );
      }
      final padding = actionsPadding;
      if ([
        titleSpacing,
        if (padding != null) ...[
          padding.start,
          padding.top,
          padding.end,
          padding.bottom,
        ],
      ].nonNulls.any(
        (value) =>
            !value.isFinite ||
            value < 0 ||
            value * context.density > 0x1fffffff,
      )) {
        throw ArgumentError('Invalid AppBar compact spacing.');
      }
    }
    if (subtrees.isNotEmpty) {
      if (!const [1, 2, 3].contains(context.appBarSubtreeVersion) ||
          context.staticAppBarMeasurementVersion < 4) {
        throw UnsupportedError(
          'AppBar subtree sizing requires hosting 1 and intrinsic capability 4.',
        );
      }
      if (subtrees.length > 4098) {
        throw ArgumentError('Too many AppBar subtree descriptors.');
      }
      var previous = -1;
      for (final subtree in subtrees) {
        subtree.validate();
        final key = subtree.role * 4096 + subtree.actionIndex;
        if (key <= previous ||
            subtree.width * context.density > 0x3fffffff ||
            subtree.height * context.density > 0x3fffffff ||
            (subtree.role == 2 && subtree.actionIndex >= actions.length) ||
            (subtree.role == 0 &&
                (automaticLeading || (subtree.mode == 1 && leading == null))) ||
            (subtree.role == 1 &&
                (title.isNotEmpty || subtitlePresent || presentation != 0))) {
          throw ArgumentError(
            'Inconsistent or unordered AppBar subtree descriptors.',
          );
        }
        previous = key;
      }
    }
    if (!width.isFinite ||
        width <= 0 ||
        width * context.density > 0x3fffffff ||
        !textScale.isFinite ||
        textScale <= 0 ||
        !fontSize.isFinite ||
        fontSize < 0 ||
        fontSize > 4096 ||
        textScale * context.density * (fontSize == 0 ? 4096 : fontSize) >
            0x3fffffff ||
        (fontWeight != 0 &&
            (fontWeight < 100 || fontWeight > 900 || fontWeight % 100 != 0)) ||
        ![0, 1, 255].contains(fontStyle) ||
        ![0, 1, 2, 3].contains(presentation) ||
        ![0, 1].contains(direction) ||
        ![0, 1].contains(brightness) ||
        (automaticLeading && leading != null) ||
        actions.length > 4096 ||
        ![0, 1, 2].contains(leadingPresentation) ||
        actionPresentations.length != actions.length ||
        actionPresentations.any((v) => ![0, 1, 2, 3].contains(v))) {
      throw ArgumentError('Invalid static AppBar measurement request.');
    }
    final passive = actionPresentations.contains(3);
    if (passive &&
        (context.passiveAppBarActionsVersion != 1 ||
            context.staticAppBarMeasurementVersion < 5 ||
            !const [1, 2, 3].contains(context.appBarSubtreeVersion))) {
      throw UnsupportedError(
        'Passive AppBar actions require passive capability 1, subtree 1 and intrinsic capability 5. Rebuild the native host.',
      );
    }
    for (var i = 0; i < actions.length; i++) {
      final descriptors = subtrees.where(
        (s) => s.role == 2 && s.actionIndex == i && s.mode == 0,
      );
      if ((actions[i] == null) != (actionPresentations[i] == 3) ||
          (actionPresentations[i] == 3
              ? descriptors.length != 1
              : descriptors.isNotEmpty)) {
        throw ArgumentError(
          'Passive AppBar actions require exactly one passive subtree and no button metrics.',
        );
      }
    }
    if (requiresContentExtension &&
        context.staticAppBarMeasurementVersion < 3) {
      throw UnsupportedError(
        'Host requires AppBar intrinsic capability 3 for subtitle/alignment.',
      );
    }
    if (![0, 1, 2].contains(compactAlignment) ||
        ![0, 1, 2].contains(expandedAlignment) ||
        ![0, 1, 2].contains(subtitleDirection) ||
        !subtitleFontSize.isFinite ||
        subtitleFontSize < 0 ||
        subtitleFontSize > 4096 ||
        textScale *
                context.density *
                (subtitleFontSize == 0 ? 4096 : subtitleFontSize) >
            0x3fffffff ||
        (subtitleFontWeight != 0 &&
            (subtitleFontWeight < 100 ||
                subtitleFontWeight > 900 ||
                subtitleFontWeight % 100 != 0)) ||
        ![0, 1, 255].contains(subtitleFontStyle) ||
        (!subtitlePresent &&
            (subtitle.isNotEmpty ||
                subtitleDirection != 0 ||
                subtitleFontFamily.isNotEmpty ||
                subtitleFontSize != 0 ||
                subtitleFontWeight != 0 ||
                subtitleFontStyle != 255))) {
      throw ArgumentError('Invalid AppBar subtitle/alignment metrics.');
    }
    if (requiresContentExtension &&
        (leading != null || actions.any((b) => b != null)) &&
        (context.nativeButtonTypographyVersion != 1 ||
            context.nativeButtonIconMetricsVersion != 1)) {
      throw UnsupportedError(
        'v15 nested buttons require typography and icon metrics capability 1.',
      );
    }
    if (searchEntry < 0 ||
        searchEntry > 3 ||
        !searchPresent && searchEntry != 0) {
      throw ArgumentError('Invalid search entry.');
    }
    if (searchEntry != 0 && context.appBarSearchEntryVersion != 1) {
      throw UnsupportedError('Host requires AppBar search entry capability 1.');
    }
    if (searchPlacement != 0 && searchPlacement != 1 ||
        !searchPresent && searchPlacement != 0) {
      throw ArgumentError('Invalid search placement.');
    }
    if (searchPlacement == 1 && context.appBarSearchPlacementVersion != 1) {
      throw UnsupportedError(
        'Host requires AppBar search placement capability 1.',
      );
    }
    if (searchPlacement == 1 &&
        searchEntry != 1 &&
        searchEntry != 3 &&
        (presentation == 1 || presentation == 2) &&
        subtitle.isNotEmpty &&
        title.isEmpty) {
      throw UnsupportedError(
        'Android integrated medium/large search requires a title when a subtitle is supplied. Use automatic placement.',
      );
    }
    if (searchPresent &&
        (context.appBarSearchVersion != 1 ||
            context.staticAppBarMeasurementVersion < 3)) {
      throw UnsupportedError(
        'Search fitting requires search capability 1 and AppBar capability 3.',
      );
    }
    if ((requiresContentExtension || searchPresent) &&
        (leading != null || actions.any((b) => b != null)) &&
        (context.nativeButtonTypographyVersion != 1 ||
            context.nativeButtonIconMetricsVersion != 1)) {
      throw UnsupportedError(
        'Search fitting nested buttons require typography/icon metrics capability 1.',
      );
    }
    if (searchSize != null &&
            (!searchSize!.isFinite || searchSize! <= 0 || searchSize! > 4096) ||
        searchWeight != null &&
            (searchWeight! < 100 ||
                searchWeight! > 900 ||
                searchWeight! % 100 != 0) ||
        searchStyle != null && ![0, 1].contains(searchStyle) ||
        !searchPresent &&
            (searchHint.isNotEmpty ||
                searchColor != null ||
                searchFamily != null ||
                searchSize != null ||
                searchWeight != null ||
                searchStyle != null)) {
      throw ArgumentError('Invalid search fitting intent.');
    }
    for (final button in [
      ?leading,
      ...actions.whereType<ConfiguredButtonMeasurementRequest>(),
    ]) {
      button.validate();
      if (button.context != context ||
          button.iosControlSize != 0 ||
          button.iosAppearance != 0 ||
          button.iosCornerStyle != 0) {
        throw ArgumentError('Noncanonical nested AppBar button measurement.');
      }
    }
  }

  void validateResult(MeasurementResult result) {
    if (!result.size.width.isFinite ||
        !result.size.height.isFinite ||
        result.size.width <= 0 ||
        result.size.height <= 0 ||
        result.baseline != null ||
        (result.size.width - width).abs() > 1 / context.density) {
      throw StateError('Invalid static AppBar intrinsic result.');
    }
  }

  @override
  bool operator ==(Object other) =>
      other is StaticAppBarMeasurementRequest &&
      context == other.context &&
      width == other.width &&
      startPadding == other.startPadding &&
      endPadding == other.endPadding &&
      titleSpacing == other.titleSpacing &&
      actionsPadding == other.actionsPadding &&
      presentation == other.presentation &&
      title == other.title &&
      direction == other.direction &&
      brightness == other.brightness &&
      textScale == other.textScale &&
      fontFamily == other.fontFamily &&
      fontSize == other.fontSize &&
      fontWeight == other.fontWeight &&
      fontStyle == other.fontStyle &&
      compactAlignment == other.compactAlignment &&
      expandedAlignment == other.expandedAlignment &&
      subtitlePresent == other.subtitlePresent &&
      subtitle == other.subtitle &&
      subtitleDirection == other.subtitleDirection &&
      subtitleFontFamily == other.subtitleFontFamily &&
      subtitleFontSize == other.subtitleFontSize &&
      subtitleFontWeight == other.subtitleFontWeight &&
      subtitleFontStyle == other.subtitleFontStyle &&
      searchPresent == other.searchPresent &&
      searchPlacement == other.searchPlacement &&
      searchEntry == other.searchEntry &&
      searchHint == other.searchHint &&
      searchColor == other.searchColor &&
      searchFamily == other.searchFamily &&
      searchSize == other.searchSize &&
      searchWeight == other.searchWeight &&
      searchStyle == other.searchStyle &&
      _listEquals(subtrees, other.subtrees) &&
      automaticLeading == other.automaticLeading &&
      leading == other.leading &&
      leadingPresentation == other.leadingPresentation &&
      actionPresentations.length == other.actionPresentations.length &&
      List.generate(
        actionPresentations.length,
        (i) => actionPresentations[i] == other.actionPresentations[i],
      ).every((v) => v) &&
      actions.length == other.actions.length &&
      List.generate(
        actions.length,
        (i) => actions[i] == other.actions[i],
      ).every((v) => v);

  @override
  int get hashCode => Object.hashAll([
    context,
    width,
    startPadding,
    endPadding,
    titleSpacing,
    actionsPadding,
    presentation,
    title,
    direction,
    brightness,
    textScale,
    fontFamily,
    fontSize,
    fontWeight,
    fontStyle,
    compactAlignment,
    expandedAlignment,
    subtitlePresent,
    subtitle,
    subtitleDirection,
    subtitleFontFamily,
    subtitleFontSize,
    subtitleFontWeight,
    subtitleFontStyle,
    searchPresent,
    searchPlacement,
    searchEntry,
    searchHint,
    searchColor,
    searchFamily,
    searchSize,
    searchWeight,
    searchStyle,
    Object.hashAll(subtrees),
    automaticLeading,
    leading,
    Object.hashAll(actions),
    leadingPresentation,
    Object.hashAll(actionPresentations),
  ]);
}

/// Natural bounds of a configured system symbol, before parent constraints.
/// Uses the existing UI resource context; tint is deliberately not a metric.
class SystemSymbolMeasurementRequest extends MeasurementKey {
  const SystemSymbolMeasurementRequest({
    required this.context,
    required this.name,
    required this.pointSize,
    this.weight = FontWeight.normal,
  });

  final ConfiguredButtonMeasurementContext context;
  final String name;
  final double pointSize;
  final FontWeight weight;

  void validate() {
    context.validate();
    if (context.platform != 1 ||
        context.mappingVersion < 4 ||
        name.isEmpty ||
        !pointSize.isFinite ||
        pointSize <= 0 ||
        pointSize > 4096) {
      throw ArgumentError('Invalid system-symbol measurement request.');
    }
  }

  @override
  bool operator ==(Object other) =>
      other is SystemSymbolMeasurementRequest &&
      context == other.context &&
      name == other.name &&
      pointSize == other.pointSize &&
      weight == other.weight;

  @override
  int get hashCode => Object.hash(context, name, pointSize, weight);
}

/// Whole native control fitting; all four outer bounds participate in identity.
class ConfiguredButtonMeasurementRequest extends MeasurementKey {
  const ConfiguredButtonMeasurementRequest({
    required this.context,
    required this.title,
    this.family = 1,
    this.style = 1,
    this.fontFamily,
    this.typographyVersion = 0,
    this.iconMetricsVersion = 0,
    this.iconSizeScale = 1,
    this.fontSize = 14,
    this.fontWeight = FontWeight.normal,
    this.fontStyle = FontStyle.normal,
    this.textScaleFactor = 1,
    this.direction = 1,
    this.alignment = 0,
    this.linePolicy = 0,
    this.minWidth = 0,
    this.maxWidth = double.infinity,
    this.minHeight = 0,
    this.maxHeight = double.infinity,
    this.brightness = 1,
    this.paddingMode = 0,
    this.padding = EdgeInsets.zero,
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

  final ConfiguredButtonMeasurementContext context;
  final String title;
  final int family;
  final int style;
  final String? fontFamily;
  final int typographyVersion;
  final int iconMetricsVersion;
  final double iconSizeScale;
  final double fontSize;
  final FontWeight? fontWeight;
  final FontStyle? fontStyle;
  final double textScaleFactor;
  final int direction;
  final int alignment;
  final int linePolicy;
  final double minWidth;
  final double maxWidth;
  final double minHeight;
  final double maxHeight;

  /// Native typography includes brightness in metric identity because it can
  /// select themed font resources. Legacy concrete typography excludes it.
  final int brightness;

  final int paddingMode;
  final EdgeInsets padding;

  final int titleMode;
  final List<TextRunMetrics> spans;
  final int iconTag;
  final String iconSelector;

  /// ADR-0038 tags 3/4: a direction-resolved SF Symbol, sized explicitly or natively.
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

  /// Preferred live-subtree extent, separate from its native allocation (NATM 23).
  final double? preferredContentWidth;
  final double? preferredContentHeight;

  /// The glyph allocation instead of the outer button (NATM 26).
  /// A nonzero owner identifies the mounted toolbar control for UIKit traits.
  final ({int owner, int appearanceFlags})? glyphFit;

  void validate() {
    final fit = glyphFit;
    if (fit != null &&
        (context.appBarSubtreeVersion != 3 ||
            family != 2 ||
            iconTag != (context.platform == 1 ? 4 : 1) ||
            iconSize != (context.platform == 1 ? 0 : null) ||
            fit.owner < 0 ||
            fit.appearanceFlags < 0 ||
            fit.appearanceFlags > 7 ||
            (context.platform == 2 &&
                (fit.owner != 0 || fit.appearanceFlags != 0)) ||
            preferredContentWidth != null ||
            preferredContentHeight != null)) {
      throw ArgumentError('Invalid composed button glyph fitting request.');
    }
    final hasPreferred =
        preferredContentWidth != null || preferredContentHeight != null;
    if (hasPreferred &&
        (preferredContentWidth == null ||
            preferredContentHeight == null ||
            !preferredContentWidth!.isFinite ||
            preferredContentWidth! < 0 ||
            !preferredContentHeight!.isFinite ||
            preferredContentHeight! < 0 ||
            preferredContentWidth! * context.density > 0x3fffffff ||
            preferredContentHeight! * context.density > 0x3fffffff ||
            !(context.appBarSubtreeVersion == 2 ||
                context.appBarSubtreeVersion == 3) ||
            family != 2 ||
            typographyVersion != 0 ||
            iconMetricsVersion != 0 ||
            title.isNotEmpty ||
            titleMode != 0 ||
            spans.isNotEmpty ||
            iconTag != 0)) {
      throw ArgumentError('Invalid body-subtree fitting input or capability.');
    }
    context.validate();
    final optionalTypography = typographyVersion == 1;
    final optionalIcons = iconMetricsVersion == 1;
    if (iconMetricsVersion != 0 && !optionalIcons ||
        optionalIcons &&
            (!optionalTypography ||
                context.platform != 2 ||
                context.nativeButtonIconMetricsVersion != 1) ||
        !iconSizeScale.isFinite ||
        iconSizeScale <= 0 ||
        iconSize != null && iconSizeScale != 1) {
      throw UnsupportedError(
        'Android native button icon metrics require capability 1 and typography capability 1.',
      );
    }
    if (typographyVersion != 0 && !optionalTypography ||
        optionalTypography &&
            (context.platform != 2 ||
                context.mappingVersion != 3 ||
                context.nativeButtonTypographyVersion != 1)) {
      throw UnsupportedError(
        'Android native button typography requires capability 1.',
      );
    }
    if (iosAppearance < 0 ||
        iosAppearance > 12 ||
        iosCornerStyle < 0 ||
        iosCornerStyle > 6 ||
        (iosAppearance != 0 || iosCornerStyle != 0) &&
            (context.platform != 1 ||
                !(family == 2 && context.mappingVersion >= 7 ||
                    family == 1 && context.mappingVersion >= 9))) {
      throw ArgumentError('Invalid or unsupported iOS native style.');
    }
    if (iosControlSize < 0 ||
        iosControlSize > 4 ||
        iosControlSize != 0 &&
            (context.platform != 1 ||
                !(family == 2 && context.mappingVersion >= 6 ||
                    family == 1 && context.mappingVersion >= 9))) {
      throw ArgumentError(
        'Invalid iOS control size or unsupported measurement capability.',
      );
    }
    if (context.mappingVersion < 3 && (titleMode != 0 || iconTag != 0) ||
        titleMode < 0 ||
        titleMode > 1 ||
        iconTag < 0 ||
        iconTag == 4 && (context.platform != 1 || iconSize != 0) ||
        iconTag >
            (context.mappingVersion >= 5
                ? 4
                : context.mappingVersion >= 4
                ? 3
                : 2) ||
        iconPlacement < 0 ||
        iconPlacement > 1 ||
        (iconSize == null
            ? !optionalIcons
            : !iconSize!.isFinite || iconSize! < 0 || iconSize! > 4096) ||
        (iconGap == null
            ? !optionalIcons
            : !iconGap!.isFinite || iconGap! < 0 || iconGap! > 4096) ||
        titleMode == 0 && spans.isNotEmpty ||
        iconTag == 0 && (iconSize != 0 || iconGap != 0 || iconPlacement != 0) ||
        iconTag >= 3 &&
            (iconSymbol.isEmpty ||
                iconSelector.isNotEmpty ||
                iconCodePoint != 0 ||
                iconMirror ||
                iconFontWeight < 100 ||
                iconFontWeight > 900 ||
                iconFontWeight % 100 != 0) ||
        iconTag < 3 && iconSymbol.isNotEmpty ||
        iconTag != 1 &&
            iconTag < 3 &&
            (iconSelector.isNotEmpty ||
                iconCodePoint != 0 ||
                iconFontWeight != 0 ||
                iconMirror)) {
      throw ArgumentError('Invalid native title/icon fitting input.');
    }
    var offset = 0;
    for (final run in spans) {
      if (run.start != offset ||
          run.end <= run.start ||
          run.end > title.length ||
          !run.fontSize.isFinite ||
          (optionalTypography
              ? run.fontSize < 0 || run.fontSize > 4096
              : run.fontSize <= 0) ||
          !optionalTypography &&
              (run.fontWeight == null || run.fontStyle == null) ||
          run.start > 0 &&
              title.codeUnitAt(run.start) >= 0xdc00 &&
              title.codeUnitAt(run.start) <= 0xdfff) {
        throw ArgumentError('Invalid button title metric run.');
      }
      offset = run.end;
    }
    if (titleMode == 1 && offset != title.length ||
        iconTag == 1 &&
            (iconSelector.isEmpty ||
                iconCodePoint < 0 ||
                iconCodePoint > 0x10ffff ||
                iconCodePoint >= 0xd800 && iconCodePoint <= 0xdfff ||
                iconFontWeight < 100 ||
                iconFontWeight > 900)) {
      throw ArgumentError('Incomplete native title/icon fitting input.');
    }
    if ((paddingMode != 0 && paddingMode != 1) ||
        (paddingMode == 1 && context.mappingVersion < 2) ||
        (paddingMode == 0 && padding != EdgeInsets.zero) ||
        !padding.isNonNegative ||
        ![
          padding.left,
          padding.top,
          padding.right,
          padding.bottom,
        ].every((v) => v.isFinite) ||
        !((family == 1 &&
                (style == 1 ||
                    style >= 2 &&
                        style <= 5 &&
                        context.labelButtonVariantsVersion == 1 &&
                        context.mappingVersion >=
                            (context.platform == 1 ? 9 : 3))) ||
            (family == 2 &&
                style >= 1 &&
                style <= 4 &&
                context.mappingVersion >= 3)) ||
        linePolicy != 0 ||
        (direction != 0 && direction != 1) ||
        alignment < 0 ||
        alignment > 3 ||
        (brightness != 0 && brightness != 1) ||
        title.contains('\n') ||
        title.contains('\r') ||
        !fontSize.isFinite ||
        (optionalTypography
            ? fontSize < 0 || fontSize > 4096
            : fontSize <= 0) ||
        !optionalTypography && (fontWeight == null || fontStyle == null) ||
        !textScaleFactor.isFinite ||
        textScaleFactor <= 0 ||
        !(fontSize * textScaleFactor).isFinite ||
        !_validBounds(minWidth, maxWidth) ||
        !_validBounds(minHeight, maxHeight)) {
      throw ArgumentError('Invalid configured-button fitting input.');
    }
  }

  static bool _validBounds(double min, double max) =>
      min.isFinite &&
      min >= 0 &&
      ((max.isFinite && max >= min) || max == double.infinity);

  static bool _sameRuns(List<TextRunMetrics> a, List<TextRunMetrics> b) =>
      a.length == b.length &&
      Iterable<int>.generate(a.length).every((i) => a[i] == b[i]);

  @override
  bool operator ==(Object other) =>
      other is ConfiguredButtonMeasurementRequest &&
      context == other.context &&
      typographyVersion == other.typographyVersion &&
      iconMetricsVersion == other.iconMetricsVersion &&
      iconSizeScale == other.iconSizeScale &&
      (typographyVersion == 0 || brightness == other.brightness) &&
      title == other.title &&
      family == other.family &&
      style == other.style &&
      fontFamily == other.fontFamily &&
      fontSize == other.fontSize &&
      fontWeight == other.fontWeight &&
      fontStyle == other.fontStyle &&
      textScaleFactor == other.textScaleFactor &&
      direction == other.direction &&
      alignment == other.alignment &&
      linePolicy == other.linePolicy &&
      minWidth == other.minWidth &&
      maxWidth == other.maxWidth &&
      minHeight == other.minHeight &&
      maxHeight == other.maxHeight &&
      paddingMode == other.paddingMode &&
      padding == other.padding &&
      titleMode == other.titleMode &&
      _sameRuns(spans, other.spans) &&
      iconTag == other.iconTag &&
      iconSelector == other.iconSelector &&
      iconSymbol == other.iconSymbol &&
      iconCodePoint == other.iconCodePoint &&
      iconFontWeight == other.iconFontWeight &&
      iconSize == other.iconSize &&
      iosControlSize == other.iosControlSize &&
      iosAppearance == other.iosAppearance &&
      iosCornerStyle == other.iosCornerStyle &&
      iconGap == other.iconGap &&
      iconPlacement == other.iconPlacement &&
      iconMirror == other.iconMirror &&
      preferredContentWidth == other.preferredContentWidth &&
      preferredContentHeight == other.preferredContentHeight &&
      glyphFit == other.glyphFit;

  @override
  int get hashCode => Object.hashAll([
    context,
    typographyVersion,
    iconMetricsVersion,
    iconSizeScale,
    if (typographyVersion != 0) brightness,
    title,
    family,
    style,
    fontFamily,
    fontSize,
    fontWeight,
    fontStyle,
    textScaleFactor,
    direction,
    alignment,
    linePolicy,
    minWidth,
    maxWidth,
    minHeight,
    maxHeight,
    paddingMode,
    padding,
    titleMode,
    Object.hashAll(spans),
    iconTag,
    iconSelector,
    iconSymbol,
    iconCodePoint,
    iconFontWeight,
    iconSize,
    iosControlSize,
    iosAppearance,
    iosCornerStyle,
    iconGap,
    iconPlacement,
    iconMirror,
    preferredContentWidth,
    preferredContentHeight,
    glyphFit,
  ]);
}

/// Canonical identity for every text-style input that can affect intrinsic geometry.
///
/// This is the single source of truth used by widget/layout invalidation and
/// measurement cache identity. Render-only properties such as text color do not
/// belong here.
class TextMetricsIdentity {
  /// Creates a canonical text metrics identity.
  const TextMetricsIdentity({
    this.fontFamily,
    this.fontSize = 14.0,
    this.fontWeight = FontWeight.normal,
    this.fontStyle = FontStyle.normal,
  });

  /// Platform font family, or null for the platform default.
  final String? fontFamily;

  /// Effective logical font size.
  final double fontSize;

  /// Effective font weight.
  final FontWeight fontWeight;

  /// Effective font style.
  final FontStyle fontStyle;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TextMetricsIdentity &&
          other.fontFamily == fontFamily &&
          other.fontSize == fontSize &&
          other.fontWeight == fontWeight &&
          other.fontStyle == fontStyle);

  @override
  int get hashCode => Object.hash(fontFamily, fontSize, fontWeight, fontStyle);

  @override
  String toString() =>
      'TextMetricsIdentity(fontFamily: $fontFamily, fontSize: $fontSize, '
      'fontWeight: $fontWeight, fontStyle: $fontStyle)';
}

/// Measurement-affecting style metrics for a run of text within an intrinsic layout leaf.
class TextRunMetrics {
  /// Creates text run metrics.
  const TextRunMetrics({
    required this.start,
    required this.end,
    this.fontSize = 14.0,
    this.fontWeight = FontWeight.normal,
    this.fontStyle = FontStyle.normal,
    this.fontFamily,
  });

  /// The UTF-16 code unit offset at which this run begins (inclusive).
  final int start;

  /// The UTF-16 code unit offset at which this run ends (exclusive).
  final int end;

  /// Effective logical font size.
  final double fontSize;

  /// Effective font weight.
  final FontWeight? fontWeight;

  /// Effective font style.
  final FontStyle? fontStyle;

  /// Platform font family, or null for default.
  final String? fontFamily;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TextRunMetrics &&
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
      'TextRunMetrics(range: $start..$end, fontSize: $fontSize, '
      'fontWeight: $fontWeight, fontStyle: $fontStyle, fontFamily: $fontFamily)';
}

/// Encapsulates parameters for an intrinsic measurement query.
class MeasurementRequest extends MeasurementKey {
  /// Creates a measurement request.
  const MeasurementRequest({
    required this.content,
    this.fontFamily,
    this.fontSize = 14.0,
    this.fontWeight,
    this.fontStyle,
    this.lineHeight,
    this.maxLines,
    this.wrappingMode,
    this.maxWidth = double.infinity,
    this.maxHeight = double.infinity,
    this.textScaleFactor = 1.0,
    this.locale,
    this.environmentVersion,
    this.properties = const {},
    this.runs = const [],
  });

  /// The text content or payload to be measured.
  final String content;

  /// Font family name or platform font descriptor.
  final String? fontFamily;

  /// Font size in logical points.
  final double fontSize;

  /// Font weight (e.g. bold, normal).
  final FontWeight? fontWeight;

  /// Font style (e.g. italic, normal).
  final FontStyle? fontStyle;

  /// Line height multiplier.
  final double? lineHeight;

  /// Maximum number of lines permitted before truncation.
  final int? maxLines;

  /// Wrapping mode or policy that can affect measured geometry.
  final String? wrappingMode;

  /// Maximum available width for layout wrapping.
  final double maxWidth;

  /// Maximum available height from the surrounding Dart layout constraint.
  ///
  /// Phase 6 intrinsic text shaping is width-driven. This value is applied by
  /// Dart when the measured intrinsic size is constrained, and therefore does
  /// not participate in measurement cache identity.
  final double maxHeight;

  /// Accessibility text scaling factor.
  final double textScaleFactor;

  /// Locale string for font and shaping resolution.
  final String? locale;

  /// Version/identity of any platform environment inputs that affect measurement.
  final String? environmentVersion;

  /// Additional extensible measurement-affecting inputs.
  ///
  /// Keys and values participate in request equality and hashing. Callers must
  /// therefore treat this map and its values as immutable while the request is
  /// used as a cache key.
  final Map<String, Object?> properties;

  /// Additional styled runs over [content] for rich text measurement.
  final List<TextRunMetrics> runs;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is MeasurementRequest &&
            other.content == content &&
            other.textMetricsIdentity == textMetricsIdentity &&
            other.lineHeight == lineHeight &&
            other.maxLines == maxLines &&
            other.wrappingMode == wrappingMode &&
            other.maxWidth == maxWidth &&
            other.textScaleFactor == textScaleFactor &&
            other.locale == locale &&
            other.environmentVersion == environmentVersion &&
            _listEquals(other.runs, runs) &&
            _mapEquals(other.properties, properties));
  }

  @override
  int get hashCode => Object.hash(
    content,
    textMetricsIdentity,
    lineHeight,
    maxLines,
    wrappingMode,
    maxWidth,
    textScaleFactor,
    locale,
    environmentVersion,
    Object.hashAll(runs),
    _mapHashCode(properties),
  );

  /// Canonical measurement-affecting text style for this request.
  TextMetricsIdentity get textMetricsIdentity => TextMetricsIdentity(
    fontFamily: fontFamily,
    fontSize: fontSize,
    fontWeight: fontWeight ?? FontWeight.normal,
    fontStyle: fontStyle ?? FontStyle.normal,
  );

  @override
  String toString() =>
      'MeasurementRequest(content: $content, fontFamily: $fontFamily, '
      'fontSize: $fontSize, fontWeight: $fontWeight, fontStyle: $fontStyle, '
      'lineHeight: $lineHeight, maxLines: $maxLines, '
      'wrappingMode: $wrappingMode, maxWidth: $maxWidth, '
      'maxHeight: $maxHeight, textScaleFactor: $textScaleFactor, '
      'locale: $locale, environmentVersion: $environmentVersion, '
      'runs: $runs, properties: $properties)';
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

bool _mapEquals(Map<String, Object?> a, Map<String, Object?> b) {
  if (identical(a, b)) {
    return true;
  }
  if (a.length != b.length) {
    return false;
  }
  for (final entry in a.entries) {
    if (!b.containsKey(entry.key) || b[entry.key] != entry.value) {
      return false;
    }
  }
  return true;
}

int _mapHashCode(Map<String, Object?> values) {
  final keys = values.keys.toList()..sort();
  return Object.hashAll(keys.map((key) => Object.hash(key, values[key])));
}

/// The result of an intrinsic measurement query.
class MeasurementResult {
  /// Creates a measurement result.
  const MeasurementResult({required this.size, this.baseline, this.paragraph});

  /// The measured size in logical units.
  final Size size;

  /// The first text baseline offset from top, if applicable.
  final double? baseline;

  final NativeParagraphMetrics? paragraph;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MeasurementResult &&
          other.size == size &&
          other.baseline == baseline &&
          other.paragraph == paragraph);

  @override
  int get hashCode => Object.hash(size, baseline, paragraph);

  @override
  String toString() => 'MeasurementResult(size: $size, baseline: $baseline)';
}

/// Abstract contract for leaf intrinsic measurement.
///
/// Implemented by fake test services in tests, and connected to native host
/// measurement in production.
abstract class IntrinsicMeasurementService {
  const IntrinsicMeasurementService();

  MeasurementResult measureSwitch(SwitchMeasurementRequest request) =>
      measureSwitchBatch([request]).single;

  MeasurementResult measureSlider(SliderMeasurementRequest request) =>
      measureSliderBatch([request]).single;

  MeasurementResult measureSegmentedButton(
    SegmentedButtonMeasurementRequest request,
  ) => measureSegmentedButtonBatch([request]).single;

  List<MeasurementResult> measureSegmentedButtonBatch(
    List<SegmentedButtonMeasurementRequest> requests,
  ) {
    if (requests.isEmpty) return const [];
    throw UnsupportedError(
      'Native SegmentedButton measurement is unavailable.',
    );
  }

  MeasurementResult measureLinearProgress(
    LinearProgressMeasurementRequest request,
  ) => measureLinearProgressBatch([request]).single;

  List<MeasurementResult> measureLinearProgressBatch(
    List<LinearProgressMeasurementRequest> requests,
  ) {
    if (requests.isEmpty) return const [];
    throw UnsupportedError(
      'Native linear progress measurement is unavailable.',
    );
  }

  List<MeasurementResult> measureSliderBatch(
    List<SliderMeasurementRequest> requests,
  ) {
    if (requests.isEmpty) return const [];
    throw UnsupportedError('Native Slider measurement is unavailable.');
  }

  List<MeasurementResult> measureSwitchBatch(
    List<SwitchMeasurementRequest> requests,
  ) {
    if (requests.isEmpty) return const [];
    throw UnsupportedError('Native Switch measurement is unavailable.');
  }

  MeasurementResult measureListTile(ListTileMeasurementRequest request) =>
      measureListTileBatch([request]).single;

  List<MeasurementResult> measureListTileBatch(
    List<ListTileMeasurementRequest> requests,
  ) {
    if (requests.isEmpty) return const [];
    throw UnsupportedError('Native ListTile measurement is unavailable.');
  }

  MeasurementResult measureParagraph(ParagraphMeasurementRequest request) =>
      measureParagraphBatch([request]).single;

  List<MeasurementResult> measureParagraphBatch(
    List<ParagraphMeasurementRequest> requests,
  ) {
    if (requests.isEmpty) return const [];
    throw UnsupportedError('Native paragraph geometry is unavailable.');
  }

  MeasurementResult measureProgress(
    ProgressIndicatorMeasurementRequest request,
  ) => measureProgressBatch([request]).single;

  List<MeasurementResult> measureProgressBatch(
    List<ProgressIndicatorMeasurementRequest> requests,
  ) {
    if (requests.isEmpty) return const [];
    throw UnsupportedError(
      'Native circular progress measurement is unavailable.',
    );
  }

  /// Measures the intrinsic dimensions for the given [request].
  MeasurementResult measure(MeasurementRequest request);

  /// Measures a batch of intrinsic dimensions for the given [requests].
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests);

  MeasurementResult measureSymbol(SystemSymbolMeasurementRequest request) =>
      measureSymbolBatch([request]).single;

  List<MeasurementResult> measureSymbolBatch(
    List<SystemSymbolMeasurementRequest> requests,
  ) {
    if (requests.isEmpty) return const [];
    throw UnsupportedError('System-symbol measurement is unavailable.');
  }

  MeasurementResult measureAppBar(StaticAppBarMeasurementRequest request) =>
      measureAppBarBatch([request]).single;

  List<MeasurementResult> measureAppBarBatch(
    List<StaticAppBarMeasurementRequest> requests,
  ) {
    if (requests.isEmpty) return const [];
    throw UnsupportedError(
      'Static AppBar intrinsic measurement is unavailable.',
    );
  }

  double measureNavigationBar({
    required double width,
    required double maxHeight,
    required String configuration,
  }) => throw UnsupportedError(
    'NavigationBar intrinsic measurement is unavailable.',
  );

  /// Legacy text-only services fail explicitly instead of fabricating button sizes.
  ConfiguredButtonMeasurementContext queryButtonContext() =>
      throw UnsupportedError('Configured-button measurement is unavailable.');

  MeasurementResult measureButton(ConfiguredButtonMeasurementRequest request) =>
      measureButtonBatch([request]).single;

  List<MeasurementResult> measureButtonBatch(
    List<ConfiguredButtonMeasurementRequest> requests,
  ) {
    if (requests.isEmpty) return const [];
    throw UnsupportedError('Configured-button measurement is unavailable.');
  }
}

/// A deterministic in-memory fake measurement service for unit and layout tests.
class FakeIntrinsicMeasurementService extends IntrinsicMeasurementService {
  final Map<MeasurementRequest, MeasurementResult> _seededResults = {};

  MeasurementResult Function(MeasurementRequest request)? _handler;

  /// Sets a handler to dynamically answer measurement queries.
  void setHandler(
    MeasurementResult Function(MeasurementRequest request) handler,
  ) {
    _handler = handler;
  }

  /// Seeds a static result for the complete measurement [request].
  void seed(MeasurementRequest request, Size size, {double? baseline}) {
    _seededResults[request] = MeasurementResult(size: size, baseline: baseline);
  }

  @override
  MeasurementResult measure(MeasurementRequest request) {
    if (_handler != null) {
      return _handler!(request);
    }
    final seeded = _seededResults[request];
    if (seeded != null) {
      return seeded;
    }
    throw StateError(
      'No fake intrinsic measurement registered for request: $request',
    );
  }

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) {
    return requests.map(measure).toList();
  }

  @override
  List<MeasurementResult> measureParagraphBatch(
    List<ParagraphMeasurementRequest> requests,
  ) {
    // Ordinary Text fixtures seed intrinsic sizes using their text record.
    // Tests that exercise paragraph options or line geometry supply their own
    // paragraph implementation.
    if (requests.any((request) => request.softWrap == null)) {
      return super.measureParagraphBatch(requests);
    }
    return [for (final request in requests) measure(request.text)];
  }
}

/// A leaf layout node that delegates sizing to an [IntrinsicMeasurementService].
class IntrinsicLeafLayoutNode extends LayoutNode {
  /// Creates an intrinsic leaf layout node with the given [content] and [measurementService].
  IntrinsicLeafLayoutNode({
    required String content,
    required IntrinsicMeasurementService measurementService,
    double fontSize = 14.0,
    FontWeight? fontWeight,
    FontStyle? fontStyle,
    String? fontFamily,
    double textScaleFactor = 1.0,
    List<TextRunMetrics> runs = const [],
    bool softWrap = true,
    int? maxLines,
    EdgeInsets contentPadding = EdgeInsets.zero,
    double minimumHeight = 0.0,
    String? secondaryContent,
    TextMetricsIdentity? secondaryTextMetricsIdentity,
    this.onLayout,
  }) : _content = content,
       _measurementService = measurementService,
       _fontSize = fontSize,
       _fontWeight = fontWeight,
       _fontStyle = fontStyle,
       _fontFamily = fontFamily,
       _textScaleFactor = textScaleFactor,
       _runs = runs,
       _softWrap = softWrap,
       _maxLines = maxLines,
       _contentPadding = contentPadding,
       _minimumHeight = minimumHeight,
       _secondaryContent = secondaryContent,
       _secondaryTextMetricsIdentity = secondaryTextMetricsIdentity {
    assert(contentPadding.isNonNegative);
    assert(minimumHeight >= 0.0);
  }

  /// Optional callback invoked after layout completes.
  void Function()? onLayout;

  /// Extra vertical space introduced by [minimumHeight] in the last layout.
  /// Parent-imposed expansion and measured secondary content are not surplus.
  double get minimumHeightSurplus => _minimumHeightSurplus;
  double _minimumHeightSurplus = 0.0;

  /// Optional touch allocation floor. Native measurement still determines fit.
  Size? get interactionMinimum => _interactionMinimum;
  Size? _interactionMinimum;

  set interactionMinimum(Size? value) {
    if (_interactionMinimum == value) return;
    _interactionMinimum = value;
    markNeedsLayout();
  }

  /// Native measured content and padding height before touch/parent expansion.
  double get fittedHeight => _fittedHeight;
  double _fittedHeight = 0;

  double? _alphabeticBaseline;

  @override
  double? get alphabeticBaseline => _alphabeticBaseline;

  String _content;
  IntrinsicMeasurementService _measurementService;
  double _fontSize;
  FontWeight? _fontWeight;
  FontStyle? _fontStyle;
  String? _fontFamily;
  double _textScaleFactor;
  List<TextRunMetrics> _runs;
  bool _softWrap;
  int? _maxLines;
  EdgeInsets _contentPadding;
  double _minimumHeight;
  String? _secondaryContent;
  TextMetricsIdentity? _secondaryTextMetricsIdentity;

  /// Whether intrinsic text may wrap within the available content width.
  bool get softWrap => _softWrap;
  set softWrap(bool value) {
    if (_softWrap == value) return;
    _softWrap = value;
    markNeedsLayout();
  }

  /// Maximum measured line count, or null when unbounded.
  int? get maxLines => _maxLines;
  set maxLines(int? value) {
    if (_maxLines == value) return;
    _maxLines = value;
    markNeedsLayout();
  }

  /// Insets between the native leaf bounds and its measured content.
  EdgeInsets get contentPadding => _contentPadding;
  set contentPadding(EdgeInsets value) {
    assert(value.isNonNegative);
    if (_contentPadding == value) return;
    _contentPadding = value;
    markNeedsLayout();
  }

  /// Minimum outer height of the intrinsic leaf.
  double get minimumHeight => _minimumHeight;
  set minimumHeight(double value) {
    assert(value >= 0.0);
    if (_minimumHeight == value) return;
    _minimumHeight = value;
    markNeedsLayout();
  }

  /// Optional second text sample whose metrics also contribute to sizing.
  String? get secondaryContent => _secondaryContent;
  set secondaryContent(String? value) {
    if (_secondaryContent == value) return;
    _secondaryContent = value;
    markNeedsLayout();
  }

  /// Metrics used for [secondaryContent].
  TextMetricsIdentity? get secondaryTextMetricsIdentity =>
      _secondaryTextMetricsIdentity;
  set secondaryTextMetricsIdentity(TextMetricsIdentity? value) {
    if (_secondaryTextMetricsIdentity == value) return;
    _secondaryTextMetricsIdentity = value;
    markNeedsLayout();
  }

  /// Styled runs for rich text measurement.
  List<TextRunMetrics> get runs => _runs;
  set runs(List<TextRunMetrics> value) {
    if (_listEquals(_runs, value)) return;
    _runs = value;
    markNeedsLayout();
  }

  /// The content string to measure.
  String get content => _content;
  set content(String value) {
    if (_content == value) return;
    _content = value;
    markNeedsLayout();
  }

  /// The measurement service used by this leaf node.
  IntrinsicMeasurementService get measurementService => _measurementService;
  set measurementService(IntrinsicMeasurementService value) {
    if (_measurementService == value) return;
    _measurementService = value;
    markNeedsLayout();
  }

  /// Canonical measurement-affecting style identity for this leaf.
  TextMetricsIdentity get textMetricsIdentity => TextMetricsIdentity(
    fontFamily: _fontFamily,
    fontSize: _fontSize,
    fontWeight: _fontWeight ?? FontWeight.normal,
    fontStyle: _fontStyle ?? FontStyle.normal,
  );

  /// Replaces all measurement-affecting style inputs atomically.
  set textMetricsIdentity(TextMetricsIdentity value) {
    if (textMetricsIdentity == value) return;
    _fontFamily = value.fontFamily;
    _fontSize = value.fontSize;
    _fontWeight = value.fontWeight;
    _fontStyle = value.fontStyle;
    markNeedsLayout();
  }

  /// Font size input.
  double get fontSize => _fontSize;
  set fontSize(double value) {
    if (_fontSize == value) return;
    _fontSize = value;
    markNeedsLayout();
  }

  /// Font weight input.
  FontWeight? get fontWeight => _fontWeight;
  set fontWeight(FontWeight? value) {
    if (_fontWeight == value) return;
    _fontWeight = value;
    markNeedsLayout();
  }

  /// Font style input.
  FontStyle? get fontStyle => _fontStyle;
  set fontStyle(FontStyle? value) {
    if (_fontStyle == value) return;
    _fontStyle = value;
    markNeedsLayout();
  }

  /// Font family input.
  String? get fontFamily => _fontFamily;
  set fontFamily(String? value) {
    if (_fontFamily == value) return;
    _fontFamily = value;
    markNeedsLayout();
  }

  /// Accessibility text scaling factor used by native intrinsic measurement.
  double get textScaleFactor => _textScaleFactor;
  set textScaleFactor(double value) {
    if (_textScaleFactor == value) return;
    _textScaleFactor = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final outerConstraints = constraints!;
    final contentMaxWidth = _softWrap
        ? math.max(0.0, outerConstraints.maxWidth - _contentPadding.horizontal)
        : double.infinity;
    final contentMaxHeight = math.max(
      0.0,
      outerConstraints.maxHeight - _contentPadding.vertical,
    );
    final result = _measure(
      content: _content,
      metrics: textMetricsIdentity,
      maxWidth: contentMaxWidth,
      maxHeight: contentMaxHeight,
      runs: _runs,
    );
    _alphabeticBaseline = result.baseline == null
        ? null
        : result.baseline! + _contentPadding.top;
    var measuredWidth = result.size.width;
    var measuredHeight = result.size.height;
    final secondaryContent = _secondaryContent;
    final secondaryMetrics = _secondaryTextMetricsIdentity;
    if (secondaryContent != null && secondaryMetrics != null) {
      final secondary = _measure(
        content: secondaryContent,
        metrics: secondaryMetrics,
        maxWidth: contentMaxWidth,
        maxHeight: contentMaxHeight,
      );
      measuredWidth = math.max(measuredWidth, secondary.size.width);
      measuredHeight = math.max(measuredHeight, secondary.size.height);
    }
    final fittedHeight = math.max(
      _minimumHeight,
      measuredHeight + _contentPadding.vertical,
    );
    final interactionMinimum = _interactionMinimum;
    _fittedHeight = fittedHeight.clamp(0, outerConstraints.maxHeight);
    size = outerConstraints.constrain(
      Size(
        math.max(
          measuredWidth + _contentPadding.horizontal,
          interactionMinimum?.width ?? 0,
        ),
        math.max(fittedHeight, interactionMinimum?.height ?? 0),
      ),
    );
    _minimumHeightSurplus = math.max(
      0.0,
      math.min(size.height, _minimumHeight) -
          measuredHeight -
          _contentPadding.vertical,
    );
    onLayout?.call();
  }

  MeasurementResult _measure({
    required String content,
    required TextMetricsIdentity metrics,
    required double maxWidth,
    required double maxHeight,
    List<TextRunMetrics> runs = const [],
  }) => _measurementService.measure(
    MeasurementRequest(
      content: content,
      fontSize: metrics.fontSize,
      fontWeight: metrics.fontWeight,
      fontStyle: metrics.fontStyle,
      fontFamily: metrics.fontFamily,
      maxLines: _maxLines,
      wrappingMode: _softWrap ? 'wrap' : 'noWrap',
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      textScaleFactor: _textScaleFactor,
      runs: runs,
    ),
  );

  @override
  void visitChildren(void Function(LayoutNode child) visitor) {
    // Leaf node: has no children.
  }
}
