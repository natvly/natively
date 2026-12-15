// MediaQuery and MediaQueryData implementations for Natively.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 compatibility baseline.

import 'dart:math' as math;

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'orientation.dart';

enum _MediaQueryAspect {
  size,
  orientation,
  devicePixelRatio,
  textScaleFactor,
  padding,
  viewPadding,
  viewInsets,
  systemGestureInsets,
  platformBrightness,
  highContrast,
  disableAnimations,
}

/// Information about a piece of media (e.g. the window).
class MediaQueryData {
  /// Creates data for a [MediaQuery] with the given metrics.
  const MediaQueryData({
    this.size = Size.zero,
    this.devicePixelRatio = 1.0,
    this.textScaleFactor = 1.0,
    this.padding = EdgeInsets.zero,
    this.viewPadding = EdgeInsets.zero,
    this.viewInsets = EdgeInsets.zero,
    this.systemGestureInsets = EdgeInsets.zero,
    this.platformBrightness = Brightness.light,
    this.highContrast = false,
    this.disableAnimations = false,
  }) : _appearanceAspects = 7,
       _appearanceAvailability = 0;

  const MediaQueryData._({
    required this.size,
    required this.devicePixelRatio,
    required this.textScaleFactor,
    required this.padding,
    required this.viewPadding,
    required this.viewInsets,
    required this.systemGestureInsets,
    required this.platformBrightness,
    required this.highContrast,
    required this.disableAnimations,
    required this._appearanceAspects,
    required this._appearanceAvailability,
  });

  /// The size of the media in logical pixels (e.g. the size of the screen).
  final Size size;

  /// The number of device pixels for each logical pixel.
  final double devicePixelRatio;

  /// The platform accessibility text scaling factor.
  ///
  /// This participates in native intrinsic text measurement identity so text
  /// geometry is recomputed when the user changes system text size.
  final double textScaleFactor;

  /// Remaining safe-area padding in logical pixels, measured from each edge.
  ///
  /// The native window computes each edge as
  /// `max(0, viewPadding - viewInsets)`. A descendant scope can consume some
  /// of that padding, such as when a `SafeArea` has already applied it.
  final EdgeInsets padding;

  /// Safe-area padding for system bars and display cutouts, independent of
  /// [viewInsets] such as the on-screen keyboard.
  ///
  /// Values are in logical pixels and scoped to this media data. An ancestor
  /// can adjust them when it consumes an inset.
  final EdgeInsets viewPadding;

  /// Areas fully covered by system UI, measured in logical pixels from each
  /// edge. A docked keyboard typically produces a bottom inset.
  final EdgeInsets viewInsets;

  /// Areas along the display edges where the operating system consumes
  /// navigation gestures. This is primarily populated on Android.
  final EdgeInsets systemGestureInsets;

  /// The system appearance. Unavailable native observations resolve to light.
  final Brightness platformBrightness;

  /// Whether the platform requests increased contrast; false when unavailable.
  final bool highContrast;

  /// Whether the platform requests disabled animations; false when unavailable.
  final bool disableAnimations;

  // Presence controls inheritance; availability describes native provenance.
  // Root v3 supplies fallbacks even on unsupported OS versions. Route v2 does
  // not supply these aspects. Public construction is a full local override.
  final int _appearanceAspects;
  final int _appearanceAvailability;

  static int _aspectBit(Object aspect) => switch (aspect) {
    _MediaQueryAspect.platformBrightness => 1,
    _MediaQueryAspect.highContrast => 2,
    _MediaQueryAspect.disableAnimations => 4,
    _ => 0,
  };

  /// The orientation of the media in logical pixels.
  Orientation get orientation =>
      size.width > size.height ? Orientation.landscape : Orientation.portrait;

  /// Creates a copy of this [MediaQueryData] but with the given fields replaced
  /// with the new values.
  MediaQueryData copyWith({
    Size? size,
    double? devicePixelRatio,
    double? textScaleFactor,
    EdgeInsets? padding,
    EdgeInsets? viewPadding,
    EdgeInsets? viewInsets,
    EdgeInsets? systemGestureInsets,
    Brightness? platformBrightness,
    bool? highContrast,
    bool? disableAnimations,
  }) {
    return MediaQueryData._(
      size: size ?? this.size,
      devicePixelRatio: devicePixelRatio ?? this.devicePixelRatio,
      textScaleFactor: textScaleFactor ?? this.textScaleFactor,
      padding: padding ?? this.padding,
      viewPadding: viewPadding ?? this.viewPadding,
      viewInsets: viewInsets ?? this.viewInsets,
      systemGestureInsets: systemGestureInsets ?? this.systemGestureInsets,
      platformBrightness: platformBrightness ?? this.platformBrightness,
      highContrast: highContrast ?? this.highContrast,
      disableAnimations: disableAnimations ?? this.disableAnimations,
      appearanceAspects:
          _appearanceAspects |
          (platformBrightness != null ? 1 : 0) |
          (highContrast != null ? 2 : 0) |
          (disableAnimations != null ? 4 : 0),
      appearanceAvailability:
          _appearanceAvailability &
          ~((platformBrightness != null ? 1 : 0) |
              (highContrast != null ? 2 : 0) |
              (disableAnimations != null ? 4 : 0)),
    );
  }

  /// Creates a copy of this [MediaQueryData] but with the given [padding] removed.
  MediaQueryData removePadding({
    bool removeLeft = false,
    bool removeTop = false,
    bool removeRight = false,
    bool removeBottom = false,
  }) {
    if (!(removeLeft || removeTop || removeRight || removeBottom)) {
      return this;
    }
    return copyWith(
      padding: EdgeInsets.fromLTRB(
        removeLeft ? 0.0 : padding.left,
        removeTop ? 0.0 : padding.top,
        removeRight ? 0.0 : padding.right,
        removeBottom ? 0.0 : padding.bottom,
      ),
      viewPadding: EdgeInsets.fromLTRB(
        removeLeft
            ? math.max(0.0, viewPadding.left - padding.left)
            : viewPadding.left,
        removeTop
            ? math.max(0.0, viewPadding.top - padding.top)
            : viewPadding.top,
        removeRight
            ? math.max(0.0, viewPadding.right - padding.right)
            : viewPadding.right,
        removeBottom
            ? math.max(0.0, viewPadding.bottom - padding.bottom)
            : viewPadding.bottom,
      ),
    );
  }

  /// Creates a copy of this [MediaQueryData] but with the given [viewPadding] removed.
  MediaQueryData removeViewPadding({
    bool removeLeft = false,
    bool removeTop = false,
    bool removeRight = false,
    bool removeBottom = false,
  }) {
    if (!(removeLeft || removeTop || removeRight || removeBottom)) {
      return this;
    }
    return copyWith(
      padding: EdgeInsets.fromLTRB(
        removeLeft ? 0.0 : padding.left,
        removeTop ? 0.0 : padding.top,
        removeRight ? 0.0 : padding.right,
        removeBottom ? 0.0 : padding.bottom,
      ),
      viewPadding: EdgeInsets.fromLTRB(
        removeLeft ? 0.0 : viewPadding.left,
        removeTop ? 0.0 : viewPadding.top,
        removeRight ? 0.0 : viewPadding.right,
        removeBottom ? 0.0 : viewPadding.bottom,
      ),
    );
  }

  /// Creates a copy of this [MediaQueryData] but with the given [viewInsets] removed.
  MediaQueryData removeViewInsets({
    bool removeLeft = false,
    bool removeTop = false,
    bool removeRight = false,
    bool removeBottom = false,
  }) {
    if (!(removeLeft || removeTop || removeRight || removeBottom)) {
      return this;
    }
    return copyWith(
      viewPadding: EdgeInsets.fromLTRB(
        removeLeft
            ? math.max(0.0, viewPadding.left - viewInsets.left)
            : viewPadding.left,
        removeTop
            ? math.max(0.0, viewPadding.top - viewInsets.top)
            : viewPadding.top,
        removeRight
            ? math.max(0.0, viewPadding.right - viewInsets.right)
            : viewPadding.right,
        removeBottom
            ? math.max(0.0, viewPadding.bottom - viewInsets.bottom)
            : viewPadding.bottom,
      ),
      viewInsets: EdgeInsets.fromLTRB(
        removeLeft ? 0.0 : viewInsets.left,
        removeTop ? 0.0 : viewInsets.top,
        removeRight ? 0.0 : viewInsets.right,
        removeBottom ? 0.0 : viewInsets.bottom,
      ),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is MediaQueryData &&
        other.size == size &&
        other.devicePixelRatio == devicePixelRatio &&
        other.textScaleFactor == textScaleFactor &&
        other.padding == padding &&
        other.viewPadding == viewPadding &&
        other.viewInsets == viewInsets &&
        other.systemGestureInsets == systemGestureInsets &&
        other.platformBrightness == platformBrightness &&
        other.highContrast == highContrast &&
        other.disableAnimations == disableAnimations &&
        other._appearanceAspects == _appearanceAspects &&
        other._appearanceAvailability == _appearanceAvailability;
  }

  @override
  int get hashCode => Object.hash(
    size,
    devicePixelRatio,
    textScaleFactor,
    padding,
    viewPadding,
    viewInsets,
    systemGestureInsets,
    platformBrightness,
    highContrast,
    disableAnimations,
    _appearanceAspects,
    _appearanceAvailability,
  );

  @override
  String toString() =>
      'MediaQueryData(size: $size, devicePixelRatio: ${devicePixelRatio.toStringAsFixed(1)}, '
      'textScaleFactor: ${textScaleFactor.toStringAsFixed(2)}, padding: $padding, '
      'viewPadding: $viewPadding, viewInsets: $viewInsets, '
      'systemGestureInsets: $systemGestureInsets)';
}

/// Establishes a subtree in which media queries resolve to the given data.
class MediaQuery extends InheritedModel<Object> {
  /// Creates a widget that provides [MediaQueryData] to its descendants.
  const MediaQuery({super.key, required this.data, required super.child});

  /// The data associated with this widget.
  final MediaQueryData data;

  /// Returns the [MediaQueryData] from the closest [MediaQuery] instance that
  /// encloses the given context.
  ///
  /// Subscribes the context to all changes in [data].
  static MediaQueryData of(BuildContext context) {
    final query = InheritedModel.inheritFrom<MediaQuery>(context);
    assert(
      query != null,
      'No MediaQuery ancestor could be found starting from context $context.',
    );
    return _resolveData(context, query!.data);
  }

  /// Returns the [MediaQueryData] from the closest [MediaQuery] instance, or null
  /// if none is found.
  static MediaQueryData? maybeOf(BuildContext context) {
    final query = InheritedModel.inheritFrom<MediaQuery>(context);
    return query == null ? null : _resolveData(context, query.data);
  }

  /// Returns the [Size] from the closest [MediaQuery] instance.
  ///
  /// Subscribes only to changes in [MediaQueryData.size].
  static Size sizeOf(BuildContext context) {
    return _lookupAspect(context, _MediaQueryAspect.size).size;
  }

  /// Returns the [Orientation] from the closest [MediaQuery] instance.
  ///
  /// Subscribes only to changes in [MediaQueryData.orientation].
  static Orientation orientationOf(BuildContext context) {
    return _lookupAspect(context, _MediaQueryAspect.orientation).orientation;
  }

  /// Returns the device pixel ratio from the closest [MediaQuery] instance.
  ///
  /// Subscribes only to changes in [MediaQueryData.devicePixelRatio].
  static double devicePixelRatioOf(BuildContext context) {
    return _lookupAspect(
      context,
      _MediaQueryAspect.devicePixelRatio,
    ).devicePixelRatio;
  }

  /// Returns the platform text scale factor from the closest [MediaQuery].
  ///
  /// Subscribes only to changes in [MediaQueryData.textScaleFactor].
  static double textScaleFactorOf(BuildContext context) {
    final value = maybeTextScaleFactorOf(context);
    assert(
      value != null,
      'No MediaQuery ancestor could be found starting from context $context.',
    );
    return value!;
  }

  /// Returns the platform text scale factor from the closest [MediaQuery], or
  /// null when no [MediaQuery] is in scope.
  ///
  /// When present, this subscribes only to text-scale changes.
  static double? maybeTextScaleFactorOf(BuildContext context) {
    return InheritedModel.inheritFrom<MediaQuery>(
      context,
      aspect: _MediaQueryAspect.textScaleFactor,
    )?.data.textScaleFactor;
  }

  /// Returns the remaining safe-area padding from the closest [MediaQuery].
  ///
  /// Use this for manual safe-area layout. Read it where the padding will be
  /// applied so an inset already consumed by an ancestor is counted once.
  ///
  /// Subscribes only to changes in [MediaQueryData.padding].
  static EdgeInsets paddingOf(BuildContext context) {
    return _lookupAspect(context, _MediaQueryAspect.padding).padding;
  }

  /// Returns safe-area padding independent of keyboard occlusion from the
  /// closest [MediaQuery].
  ///
  /// Use this to keep a safe-area gap as the keyboard opens or closes.
  ///
  /// Subscribes only to changes in [MediaQueryData.viewPadding].
  static EdgeInsets viewPaddingOf(BuildContext context) {
    return _lookupAspect(context, _MediaQueryAspect.viewPadding).viewPadding;
  }

  /// Returns the edge insets fully covered by system UI in the closest
  /// [MediaQuery], such as the bottom inset of a docked keyboard.
  ///
  /// Use this for custom keyboard avoidance when the surrounding layout does
  /// not already account for the keyboard.
  ///
  /// Subscribes only to changes in [MediaQueryData.viewInsets].
  static EdgeInsets viewInsetsOf(BuildContext context) {
    return _lookupAspect(context, _MediaQueryAspect.viewInsets).viewInsets;
  }

  /// Returns the system gesture insets from the closest [MediaQuery].
  ///
  /// Subscribes only to changes in [MediaQueryData.systemGestureInsets].
  static EdgeInsets systemGestureInsetsOf(BuildContext context) {
    return _lookupAspect(
      context,
      _MediaQueryAspect.systemGestureInsets,
    ).systemGestureInsets;
  }

  /// Reads only the platformBrightness aspect, including through native route scopes.
  static Brightness platformBrightnessOf(BuildContext context) => _lookupAspect(
    context,
    _MediaQueryAspect.platformBrightness,
  ).platformBrightness;

  /// Nullable lookup when no MediaQuery is in scope.
  static Brightness? maybePlatformBrightnessOf(BuildContext context) =>
      InheritedModel.inheritFrom<MediaQuery>(
        context,
        aspect: _MediaQueryAspect.platformBrightness,
      )?.data.platformBrightness;

  /// Reads only the highContrast aspect, including through native route scopes.
  static bool highContrastOf(BuildContext context) =>
      _lookupAspect(context, _MediaQueryAspect.highContrast).highContrast;

  /// Nullable lookup when no MediaQuery is in scope.
  static bool? maybeHighContrastOf(BuildContext context) =>
      InheritedModel.inheritFrom<MediaQuery>(
        context,
        aspect: _MediaQueryAspect.highContrast,
      )?.data.highContrast;

  /// Reads only the disableAnimations aspect, including through native route scopes.
  static bool disableAnimationsOf(BuildContext context) => _lookupAspect(
    context,
    _MediaQueryAspect.disableAnimations,
  ).disableAnimations;

  /// Nullable lookup when no MediaQuery is in scope.
  static bool? maybeDisableAnimationsOf(BuildContext context) =>
      InheritedModel.inheritFrom<MediaQuery>(
        context,
        aspect: _MediaQueryAspect.disableAnimations,
      )?.data.disableAnimations;

  static MediaQueryData _resolveData(
    BuildContext context,
    MediaQueryData data,
  ) {
    if (data._appearanceAspects == 7) return data;
    MediaQueryData source(_MediaQueryAspect aspect) =>
        InheritedModel.inheritFrom<MediaQuery>(context, aspect: aspect)?.data ??
        data;
    final brightness = data._appearanceAspects & 1 != 0
        ? data
        : source(_MediaQueryAspect.platformBrightness);
    final contrast = data._appearanceAspects & 2 != 0
        ? data
        : source(_MediaQueryAspect.highContrast);
    final motion = data._appearanceAspects & 4 != 0
        ? data
        : source(_MediaQueryAspect.disableAnimations);
    return MediaQueryData._(
      size: data.size,
      devicePixelRatio: data.devicePixelRatio,
      textScaleFactor: data.textScaleFactor,
      padding: data.padding,
      viewPadding: data.viewPadding,
      viewInsets: data.viewInsets,
      systemGestureInsets: data.systemGestureInsets,
      platformBrightness: brightness.platformBrightness,
      highContrast: contrast.highContrast,
      disableAnimations: motion.disableAnimations,
      appearanceAspects: 7,
      appearanceAvailability:
          brightness._appearanceAvailability & 1 |
          contrast._appearanceAvailability & 2 |
          motion._appearanceAvailability & 4,
    );
  }

  @override
  bool isSupportedAspect(Object aspect) {
    final bit = MediaQueryData._aspectBit(aspect);
    return bit == 0 || data._appearanceAspects & bit != 0;
  }

  static MediaQueryData _lookupAspect(
    BuildContext context,
    _MediaQueryAspect aspect,
  ) {
    final query = InheritedModel.inheritFrom<MediaQuery>(
      context,
      aspect: aspect,
    );
    assert(
      query != null,
      'No MediaQuery ancestor could be found starting from context $context.',
    );
    return query!.data;
  }

  /// Wraps [child] in a [MediaQuery] that removes specified parts of
  /// [MediaQueryData.padding].
  static Widget removePadding({
    Key? key,
    required BuildContext context,
    bool removeLeft = false,
    bool removeTop = false,
    bool removeRight = false,
    bool removeBottom = false,
    required Widget child,
  }) {
    return MediaQuery(
      key: key,
      data: MediaQuery.of(context).removePadding(
        removeLeft: removeLeft,
        removeTop: removeTop,
        removeRight: removeRight,
        removeBottom: removeBottom,
      ),
      child: child,
    );
  }

  @override
  bool updateShouldNotify(MediaQuery oldWidget) => data != oldWidget.data;

  @override
  bool updateShouldNotifyDependent(
    MediaQuery oldWidget,
    Set<Object> dependencies,
  ) {
    for (final aspect in dependencies) {
      if (aspect is _MediaQueryAspect) {
        switch (aspect) {
          case _MediaQueryAspect.platformBrightness:
          case _MediaQueryAspect.highContrast:
          case _MediaQueryAspect.disableAnimations:
            final bit = MediaQueryData._aspectBit(aspect);
            if ((data._appearanceAspects ^ oldWidget.data._appearanceAspects) &
                    bit !=
                0) {
              return true;
            }
            if (switch (aspect) {
              _MediaQueryAspect.platformBrightness =>
                data.platformBrightness != oldWidget.data.platformBrightness,
              _MediaQueryAspect.highContrast =>
                data.highContrast != oldWidget.data.highContrast,
              _ => data.disableAnimations != oldWidget.data.disableAnimations,
            }) {
              return true;
            }
          case _MediaQueryAspect.size:
            if (data.size != oldWidget.data.size) return true;
          case _MediaQueryAspect.orientation:
            if (data.orientation != oldWidget.data.orientation) return true;
          case _MediaQueryAspect.devicePixelRatio:
            if (data.devicePixelRatio != oldWidget.data.devicePixelRatio) {
              return true;
            }
          case _MediaQueryAspect.textScaleFactor:
            if (data.textScaleFactor != oldWidget.data.textScaleFactor) {
              return true;
            }
          case _MediaQueryAspect.padding:
            if (data.padding != oldWidget.data.padding) return true;
          case _MediaQueryAspect.viewPadding:
            if (data.viewPadding != oldWidget.data.viewPadding) return true;
          case _MediaQueryAspect.viewInsets:
            if (data.viewInsets != oldWidget.data.viewInsets) return true;
          case _MediaQueryAspect.systemGestureInsets:
            if (data.systemGestureInsets !=
                oldWidget.data.systemGestureInsets) {
              return true;
            }
        }
      }
    }
    return false;
  }
}

/// Converts a native environment [NativeEnvironmentSnapshot] into [MediaQueryData].
/// Internal conversion for the existing native_environment.dart owner.
MediaQueryData mediaQueryDataFromNativeSnapshot(
  NativeEnvironmentSnapshot snapshot,
) {
  return MediaQueryData._(
    platformBrightness:
        snapshot.appearanceAvailability & 1 != 0 &&
            snapshot.platformBrightness == 0
        ? Brightness.dark
        : Brightness.light,
    highContrast: snapshot.highContrast,
    disableAnimations: snapshot.disableAnimations,
    appearanceAspects: snapshot.hasAppearanceObservations ? 7 : 0,
    appearanceAvailability: snapshot.appearanceAvailability,
    size: Size(snapshot.logicalWidth, snapshot.logicalHeight),
    devicePixelRatio: snapshot.devicePixelRatio,
    textScaleFactor: snapshot.textScaleFactor,
    padding: EdgeInsets.fromLTRB(
      snapshot.paddingLeft,
      snapshot.paddingTop,
      snapshot.paddingRight,
      snapshot.paddingBottom,
    ),
    viewPadding: EdgeInsets.fromLTRB(
      snapshot.viewPaddingLeft,
      snapshot.viewPaddingTop,
      snapshot.viewPaddingRight,
      snapshot.viewPaddingBottom,
    ),
    viewInsets: EdgeInsets.fromLTRB(
      snapshot.viewInsetsLeft,
      snapshot.viewInsetsTop,
      snapshot.viewInsetsRight,
      snapshot.viewInsetsBottom,
    ),
    systemGestureInsets: EdgeInsets.fromLTRB(
      snapshot.systemGestureInsetsLeft,
      snapshot.systemGestureInsetsTop,
      snapshot.systemGestureInsetsRight,
      snapshot.systemGestureInsetsBottom,
    ),
  );
}
