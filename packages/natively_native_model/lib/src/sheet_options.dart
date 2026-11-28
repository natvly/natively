/// Immutable creation options for a modal native sheet.
///
/// Null properties leave the corresponding native default untouched. These
/// values do not control an interaction after the presentation has been created.
library;

import 'dart:typed_data';

abstract class _SheetValue {
  const _SheetValue();

  List<Object?> get _fields;

  @override
  bool operator ==(Object other) =>
      other.runtimeType == runtimeType &&
      other is _SheetValue &&
      _equal(_fields, other._fields);

  @override
  int get hashCode => Object.hashAll(_fields.map(_hash));
}

bool _equal(List<Object?> a, List<Object?> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] case final List<Object?> value) {
      if (b[i] is! List<Object?> || !_equal(value, b[i] as List<Object?>)) {
        return false;
      }
    } else if (a[i] != b[i]) {
      return false;
    }
  }
  return true;
}

int _hash(Object? value) =>
    value is List<Object?> ? Object.hashAll(value.map(_hash)) : value.hashCode;

void _require(bool condition, String message) {
  if (!condition) throw ArgumentError(message);
}

void _positive(double? value, String name, {bool zero = false}) {
  if (value == null) return;
  _require(
    value.isFinite && (zero ? value >= 0 : value > 0),
    '$name must be finite and ${zero ? 'nonnegative' : 'positive'}',
  );
}

/// A resting position for a Material modal sheet on Android.
final class AndroidSheetStop extends _SheetValue {
  const AndroidSheetStop._(this.kind, this.value);

  /// Fits the ordinary laid-out child up to the available native extent.
  ///
  /// When this is the only stop, an outer Scaffold can fit its bars and a
  /// short body. A body that expands under the offer can reach full height.
  /// Use a shrink-wrapped child if content and full must remain distinct.
  static const content = AndroidSheetStop._(0, null);

  /// Uses the entire available native sheet extent.
  static const full = AndroidSheetStop._(1, null);

  /// Requests a finite positive height in logical pixels.
  ///
  /// The available native extent caps this height when the container shrinks.
  factory AndroidSheetStop.height(double logicalPixels) {
    _positive(logicalPixels, 'logicalPixels');
    return AndroidSheetStop._(2, logicalPixels);
  }

  /// Requests a finite fraction of the available native extent in `(0, 1]`.
  /// A value of one is the same stop as [full].
  factory AndroidSheetStop.fraction(double fraction) {
    _require(
      fraction.isFinite && fraction > 0 && fraction <= 1,
      'fraction must be in (0, 1]',
    );
    return fraction == 1 ? full : AndroidSheetStop._(3, fraction);
  }

  /// The native model tag for this stop.
  final int kind;

  /// Logical pixels or a fraction for numeric stops.
  final double? value;

  @override
  List<Object?> get _fields => [kind, value];
}

/// A UIKit detent. Custom values exclude the bottom safe area, as UIKit does.
/// Fixed heights are capped by UIKit's available maximum after adaptation.
final class IOSSheetDetent extends _SheetValue {
  const IOSSheetDetent._(this.identifier, this.kind, this.value);

  /// Creates a fixed-height detent in iOS points, excluding bottom safe area.
  ///
  /// [height] must be finite and positive. UIKit caps it at its available
  /// maximum when the container shrinks. [identifier] must be nonempty, at
  /// most 128 UTF-16 code units, and must not be `medium` or `large`.
  /// On iOS 15 this maps to native large; custom heights require iOS 16+.
  factory IOSSheetDetent.height(String identifier, double height) {
    _customIdentifier(identifier);
    _positive(height, 'height');
    return IOSSheetDetent._(identifier, 2, height);
  }

  /// Creates a fraction of UIKit's available maximum detent height.
  ///
  /// [fraction] must be finite and in `(0, 1]`. UIKit resolves it again as
  /// the native container adapts. Identifier rules match [IOSSheetDetent.height].
  /// On iOS 15 this maps to native large.
  factory IOSSheetDetent.fraction(String identifier, double fraction) {
    _customIdentifier(identifier);
    _require(
      fraction.isFinite && fraction > 0 && fraction <= 1,
      'fraction must be in (0, 1]',
    );
    return IOSSheetDetent._(identifier, 3, fraction);
  }

  /// UIKit's native approximately half-height stop (iOS 15+).
  /// UIKit makes it inactive in compact-height environments.
  static const medium = IOSSheetDetent._('medium', 0, null);

  /// UIKit's native full-height stop (iOS 15+), also its default detent.
  static const large = IOSSheetDetent._('large', 1, null);

  /// Fits the child under the available sheet height on iOS 16 and later.
  ///
  /// When this is the only detent, an outer Scaffold can fit its AppBar and a
  /// short body. An expanding body can reach the available height.
  /// When followed by [large], an expanding child can make both positions
  /// coincide. iOS 15 maps this to native large.
  static const content = IOSSheetDetent._('content', 4, null);

  /// Stable identity used by [IOSSheetOptions.initialDetent].
  final String identifier;

  /// Canonical category: medium=0, large=1, fixed=2, fraction=3, content=4.
  /// Applications normally use the named constructors and constants.
  final int kind;

  /// Fixed points or maximum-height fraction; null for other detents.
  final double? value;

  static void _customIdentifier(String identifier) {
    _require(
      identifier.isNotEmpty &&
          identifier.length <= 128 &&
          identifier != 'medium' &&
          identifier != 'large',
      'Custom detent identifier must be unique, nonempty and at most 128 characters; medium/large are reserved',
    );
  }

  @override
  List<Object?> get _fields => [identifier, kind, value];
}

/// UIKit-only modal sheet creation options (iOS 15+).
/// Custom detents use native large on iOS 15, including initial selection.
///
/// Detents must ascend. Use ordered system detents, content alone or followed
/// by large, or one numeric family optionally followed by large.
final class IOSSheetOptions extends _SheetValue {
  /// Configures a new UIKit sheet without assigning any omitted property.
  ///
  /// The detent list is copied and made immutable. Invalid order, duplicate
  /// identifiers, an unresolved initial detent, or invalid numbers throw
  /// [ArgumentError]. Options cannot change on a retained logical sheet route;
  /// remove that route and create another to use a different configuration.
  /// See `docs/NATIVE_SHEETS.md` for platform behavior and complete examples.
  IOSSheetOptions({
    List<IOSSheetDetent>? detents,
    this.initialDetent,
    this.prefersGrabberVisible,
    this.prefersScrollingExpandsWhenScrolledToEdge,
    this.prefersEdgeAttachedInCompactHeight,
    this.widthFollowsPreferredContentSizeWhenEdgeAttached,
    this.preferredContentWidth,
    this.preferredCornerRadius,
    this.prefersPageSizing,
    this.dismissible,
  }) : detents = detents == null ? null : List.unmodifiable(detents) {
    final stops = this.detents;
    if (stops != null) {
      _require(stops.isNotEmpty && stops.length <= 32, 'Provide 1–32 detents');
      _require(
        stops.map((s) => s.identifier).toSet().length == stops.length,
        'Detent identifiers must be unique',
      );
      _require(
        !stops.contains(IOSSheetDetent.content) ||
            (stops.first == IOSSheetDetent.content &&
                (stops.length == 1 ||
                    stops.length == 2 && stops.last == IOSSheetDetent.large)),
        'Use the iOS content detent on its own or followed by large',
      );
      final customKinds = stops
          .where((s) => s.value != null)
          .map((s) => s.kind)
          .toSet();
      _require(
        customKinds.length <= 1 &&
            !(customKinds.isNotEmpty && stops.contains(IOSSheetDetent.medium)),
        'Use ordered system detents or one custom numeric family, optionally followed by large',
      );
      for (var i = 1; i < stops.length; i++) {
        final previous = stops[i - 1], current = stops[i];
        _require(
          previous != IOSSheetDetent.large &&
              (current == IOSSheetDetent.large ||
                  (previous.value != null &&
                      current.value != null &&
                      previous.value! < current.value!)),
          'Detents must be ordered from smallest to largest',
        );
      }
    }
    if (initialDetent != null) {
      _require(
        (stops ?? [IOSSheetDetent.large]).contains(initialDetent),
        'initialDetent must match an enabled detent',
      );
    }
    _positive(preferredContentWidth, 'preferredContentWidth');
    _positive(preferredCornerRadius, 'preferredCornerRadius', zero: true);
  }

  /// Ordered enabled stops. Null retains UIKit’s native list (large only).
  /// Content or an ascending numeric family may be followed by large.
  /// iOS 15 converts custom stops to native large.
  final List<IOSSheetDetent>? detents;

  /// Initial selection, applied once at native creation. Must equal an enabled
  /// stop; without an explicit list only large is enabled. Null lets UIKit
  /// choose the smallest active stop. Native interaction owns later selection.
  final IOSSheetDetent? initialDetent;

  /// Shows UIKit’s native grabber when true; null retains its native default.
  /// The grabber supplies native accessibility resizing actions.
  final bool? prefersGrabberVisible;

  /// Allows native scrolling at the top edge to expand the sheet.
  /// Null retains UIKit’s default; Natively does not intercept the gesture.
  final bool? prefersScrollingExpandsWhenScrolledToEdge;

  /// Uses UIKit’s edge-attached presentation in compact height when true.
  /// Null retains native adaptation, which can use full-screen presentation.
  final bool? prefersEdgeAttachedInCompactHeight;

  /// Lets preferred content width influence an edge-attached sheet.
  /// UIKit ignores this in compact-width, regular-height environments.
  final bool? widthFollowsPreferredContentSizeWhenEdgeAttached;

  /// Preferred content width in iOS points; finite and positive.
  /// A preference, not a forced frame. Native presentation mode and traits
  /// determine whether UIKit uses it.
  final double? preferredContentWidth;

  /// Preferred radius in iOS points; finite and nonnegative.
  /// Zero requests square corners; null leaves UIKit’s automatic radius.
  final double? preferredCornerRadius;

  /// Whether UIKit sizes for readable page width rather than form-sheet content.
  /// Uses the native property on iOS 17+ and page/form presentation styles on
  /// iOS 15–16. Null leaves the OS-specific default untouched.
  final bool? prefersPageSizing;

  /// Allows native user dismissal when true. False sets UIKit’s
  /// `isModalInPresentation`; programmatic Navigator.pop remains available.
  /// This does not implement Flutter PopScope or a Dart dismissal veto.
  final bool? dismissible;

  /// Whether every property is omitted; equal to no platform options.
  bool get isEmpty => _fields.every((value) => value == null);

  @override
  List<Object?> get _fields => [
    detents,
    initialDetent,
    prefersGrabberVisible,
    prefersScrollingExpandsWhenScrolledToEdge,
    prefersEdgeAttachedInCompactHeight,
    widthFollowsPreferredContentSizeWhenEdgeAttached,
    preferredContentWidth,
    preferredCornerRadius,
    prefersPageSizing,
    dismissible,
  ];
}

/// Stable visible states supported by Material's native bottom-sheet behavior.
enum AndroidSheetState {
  /// The native peek-height state; content may extend below the visible fold.
  collapsed,

  /// The native expanded state, respecting fit-to-content and expanded offset.
  expanded,

  /// The native ratio-based intermediate state. Requires fitToContents=false.
  halfExpanded,
}

/// Material Components Views creation options. Dimensions are logical pixels.
/// Use [peekHeightAuto] to request Material's native automatic peek explicitly.
final class AndroidSheetOptions extends _SheetValue {
  /// Configures a stock Material modal sheet on Android API 24+.
  ///
  /// Null values preserve the application theme/library defaults. Values are
  /// initial creation configuration, not live commands. Contradictory options
  /// and invalid numbers throw [ArgumentError]; dimensions that cannot be
  /// represented at the actual device density fail native admission.
  AndroidSheetOptions({
    List<AndroidSheetStop>? stops,
    this.initialStop,
    this.initialState,
    this.fitToContents,
    this.peekHeight,
    this.halfExpandedRatio,
    this.expandedOffset,
    this.maxWidth,
    this.maxHeight,
    this.draggable,
    this.draggableOnNestedScroll,
    this.skipCollapsed,
    this.dismissible,
    this.dismissOnTouchOutside,
    this.showDragHandle,
    this.accessibilityPaneTitle,
  }) : stops = stops == null ? null : List.unmodifiable(stops) {
    final positions = this.stops;
    if (positions == null) {
      _require(
        initialStop == null,
        'Android initialStop requires Android stops',
      );
    } else {
      _require(
        positions.isNotEmpty &&
            positions.length <= 3 &&
            positions.toSet().length == positions.length,
        'Provide 1–3 distinct Android sheet stops',
      );
      _require(
        initialStop == null || positions.contains(initialStop),
        'Android initialStop must occur in Android stops',
      );
      _require(
        !positions.contains(AndroidSheetStop.full) ||
            positions.last == AndroidSheetStop.full,
        'Put the Android full stop last',
      );
      _require(
        !positions.contains(AndroidSheetStop.content) ||
            (positions.first == AndroidSheetStop.content &&
                (positions.length == 1 ||
                    positions.length == 2 &&
                        positions.last == AndroidSheetStop.full)),
        'Use the Android content stop on its own or followed by full',
      );
      for (final kind in [2, 3]) {
        double previous = 0;
        for (final stop in positions.where((stop) => stop.kind == kind)) {
          _require(
            stop.value! > previous,
            'Android stops of the same numeric kind must ascend',
          );
          previous = stop.value!;
        }
      }
      _require(
        initialState == null &&
            fitToContents == null &&
            peekHeight == null &&
            halfExpandedRatio == null &&
            expandedOffset == null &&
            maxHeight == null &&
            skipCollapsed == null,
        'Android stops cannot be combined with initialState, fitToContents, '
        'peekHeight, halfExpandedRatio, expandedOffset, maxHeight or skipCollapsed',
      );
    }

    if (peekHeight != peekHeightAuto) {
      _positive(peekHeight, 'peekHeight', zero: true);
    }
    _positive(expandedOffset, 'expandedOffset', zero: true);
    _positive(maxWidth, 'maxWidth');
    _positive(maxHeight, 'maxHeight');
    if (halfExpandedRatio != null) {
      _require(
        halfExpandedRatio!.isFinite &&
            halfExpandedRatio! > 0 &&
            halfExpandedRatio! < 1 &&
            (ByteData(4)..setFloat32(0, halfExpandedRatio!)).getFloat32(0) >
                0 &&
            (ByteData(4)..setFloat32(0, halfExpandedRatio!)).getFloat32(0) < 1,
        'halfExpandedRatio must be in (0, 1)',
      );
    }
    _require(
      initialState != AndroidSheetState.halfExpanded || fitToContents == false,
      'halfExpanded requires explicit fitToContents: false',
    );
    _require(
      (halfExpandedRatio == null && expandedOffset == null) ||
          fitToContents == false,
      'halfExpandedRatio and expandedOffset require fitToContents: false',
    );
    _require(
      dismissible != false || dismissOnTouchOutside != true,
      'A nondismissible sheet cannot allow outside dismissal',
    );
    _require(
      dismissible != false || skipCollapsed != true,
      'skipCollapsed requires a dismissible sheet',
    );
    _require(
      accessibilityPaneTitle == null ||
          (accessibilityPaneTitle!.trim().isNotEmpty &&
              accessibilityPaneTitle!.length <= 256),
      'accessibilityPaneTitle must contain 1–256 characters',
    );
  }

  /// Sentinel requesting Material’s automatic peek calculation explicitly.
  static const double peekHeightAuto = -1;

  /// One to three distinct Material resting positions. The list is immutable.
  ///
  /// Content can stand alone or precede full. Within each numeric family,
  /// values must increase and full must be last. Material orders physical
  /// heights as space changes. Omit this list to use native geometry options.
  /// Check host availability with `Navigator.supportsAndroidSheetStopsOf`.
  final List<AndroidSheetStop>? stops;

  /// Opening stop. Must occur in [stops] and defaults to its first entry.
  /// Material owns later selection.
  final AndroidSheetStop? initialStop;

  /// Initial visible state. Null leaves Material’s opening state untouched.
  /// Hidden, dragging and settling are intentionally not initial-state choices.
  final AndroidSheetState? initialState;

  /// Uses Material’s content-fitting expanded height when true.
  /// Explicit false is required for half-expanded state, ratio or offset.
  final bool? fitToContents;

  /// Collapsed height in logical pixels, or [peekHeightAuto] for native auto.
  /// Finite nonnegative values are accepted; null preserves the themed default.
  final double? peekHeight;

  /// Native half-expanded height ratio, strictly between zero and one.
  /// Must also remain inside that interval at native float precision.
  /// Requires explicit fitToContents=false.
  final double? halfExpandedRatio;

  /// Expanded top offset in logical pixels; finite and nonnegative.
  /// Requires explicit fitToContents=false. Native inset policy still applies.
  final double? expandedOffset;

  /// Native maximum width in logical pixels; finite and positive.
  /// This is a limit, not a forced width or a Dart layout override.
  final double? maxWidth;

  /// Native maximum height in logical pixels; finite and positive.
  /// Native measurement continues to constrain the existing route content.
  final double? maxHeight;

  /// Allows native sheet dragging. Null retains Material’s default.
  /// Programmatic navigation and other dismissal mechanisms remain separate.
  final bool? draggable;

  /// Allows native nested scrolling gestures to drag the sheet.
  /// This does not add a second Dart gesture owner.
  final bool? draggableOnNestedScroll;

  /// Lets Material skip collapsed while hiding. Requires dismissibility;
  /// it does not request an expanded initial state.
  final bool? skipCollapsed;

  /// Controls native cancellation and drag-to-hide together. Programmatic pop
  /// remains available. This avoids contradictory dialog/behavior hide policies.
  final bool? dismissible;

  /// Allows native scrim/outside cancellation. True conflicts with
  /// dismissible=false. Null retains the native dialog’s policy.
  final bool? dismissOnTouchOutside;

  /// Adds Material’s native BottomSheetDragHandleView above route content.
  /// True reserves its measured native height and exposes native accessibility
  /// resizing actions. Null or false adds no handle.
  final bool? showDragHandle;

  /// Native accessibility pane title, containing 1–256 UTF-16 code units
  /// and non-whitespace content. Null leaves native labeling untouched.
  final String? accessibilityPaneTitle;

  /// Whether every property is omitted; equal to no platform options.
  bool get isEmpty => _fields.every((value) => value == null);

  @override
  List<Object?> get _fields => [
    stops,
    initialStop,
    initialState,
    fitToContents,
    peekHeight,
    halfExpandedRatio,
    expandedOffset,
    maxWidth,
    maxHeight,
    draggable,
    draggableOnNestedScroll,
    skipCollapsed,
    dismissible,
    dismissOnTouchOutside,
    showDragHandle,
    accessibilityPaneTitle,
  ];
}
