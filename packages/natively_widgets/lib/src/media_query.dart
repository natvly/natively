// MediaQuery and MediaQueryData implementations for Natively.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 compatibility baseline.

import 'dart:math' as math;

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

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

  /// The parts of the display that are partially obscured by system UI,
  /// typically by the hardware display notch or the system status bar.
  final EdgeInsets padding;

  /// The parts of the display that are partially obscured by system UI,
  /// independent of whether the on-screen keyboard is currently visible.
  final EdgeInsets viewPadding;

  /// The parts of the display that are completely obscured by system UI,
  /// typically by the device's keyboard.
  final EdgeInsets viewInsets;

  /// Areas along the display edges where the operating system consumes
  /// navigation gestures. This is primarily populated on Android.
  final EdgeInsets systemGestureInsets;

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
  }) {
    return MediaQueryData(
      size: size ?? this.size,
      devicePixelRatio: devicePixelRatio ?? this.devicePixelRatio,
      textScaleFactor: textScaleFactor ?? this.textScaleFactor,
      padding: padding ?? this.padding,
      viewPadding: viewPadding ?? this.viewPadding,
      viewInsets: viewInsets ?? this.viewInsets,
      systemGestureInsets: systemGestureInsets ?? this.systemGestureInsets,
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
        other.systemGestureInsets == systemGestureInsets;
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
    return query!.data;
  }

  /// Returns the [MediaQueryData] from the closest [MediaQuery] instance, or null
  /// if none is found.
  static MediaQueryData? maybeOf(BuildContext context) {
    return InheritedModel.inheritFrom<MediaQuery>(context)?.data;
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

  /// Returns the [EdgeInsets] padding from the closest [MediaQuery] instance.
  ///
  /// Subscribes only to changes in [MediaQueryData.padding].
  static EdgeInsets paddingOf(BuildContext context) {
    return _lookupAspect(context, _MediaQueryAspect.padding).padding;
  }

  /// Returns the [EdgeInsets] viewPadding from the closest [MediaQuery] instance.
  ///
  /// Subscribes only to changes in [MediaQueryData.viewPadding].
  static EdgeInsets viewPaddingOf(BuildContext context) {
    return _lookupAspect(context, _MediaQueryAspect.viewPadding).viewPadding;
  }

  /// Returns the [EdgeInsets] viewInsets from the closest [MediaQuery] instance.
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

  /// Wraps [child] in a [MediaQuery] that removes specified parts of [padding].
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
