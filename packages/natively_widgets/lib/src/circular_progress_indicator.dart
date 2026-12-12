import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'constrained_box.dart';
import 'directionality.dart';
import 'media_query.dart';
import 'native_control.dart';
import 'native_theme.dart';
import 'padding.dart';

/// Android-only native appearance; has no effect on UIKit's activity style.
enum AndroidCircularProgressVariant {
  /// Uses a smooth circular track without wave displacement.
  flat,

  /// Uses Material's native wavy track profile. The host owns its animation.
  wavy,
}

/// UIKit-only native size style; has no effect on Android's circular variant.
enum IOSActivityIndicatorStyle {
  /// Uses UIKit's medium activity size and native fitting.
  medium,

  /// Uses UIKit's larger activity size and native fitting.
  large,
}

/// Native circular progress on Android; native activity on iOS (experimental).
///
/// Android uses MDC Material 3 Expressive circular progress. UIKit uses
/// UIActivityIndicatorView: even a numeric [value] displays indeterminate activity.
/// [backgroundColor], [strokeWidth], [trackGap] and [androidVariant] are documented
/// no-ops on iOS; [iosStyle] is a no-op on Android. Both platforms apply [color]
/// and explicit accessibility strings. Native controls own fitting and animation.
///
/// Available with bundled MDC 1.14.0 on Android 24+ and UIKit on iOS 16+;
/// medium/large styles predate the minimum iOS version. No OS fallback is needed
/// within those targets. macOS is not admitted. A matching native circular host
/// capability 1 or 2 is required; active [androidVariant]/[iosStyle] requires 2.
/// An incompatible host fails before native effects, with rebuild guidance.
///
/// Null styling uses current native defaults, never fixed theme-independent
/// geometry/colors. Compatible updates retain native identity, including adding,
/// changing or clearing [padding] and [constraints]; changing [key]
/// follows [Widget.key]. Removing and reinserting follows normal reconciliation.
/// Native animation starts/stops with native attachment and visibility; detached
/// measurement controls do not animate. Native appearance is not Flutter drawing.
///
/// Shared code can supply platform options without platform checks:
/// ```dart
/// const CircularProgressIndicator(
///   value: .4,
///   color: Color(0xff006699),
///   backgroundColor: Color(0xffdddddd),
///   strokeWidth: 3,
///   trackGap: 2,
///   androidVariant: AndroidCircularProgressVariant.wavy,
///   iosStyle: IOSActivityIndicatorStyle.large,
///   semanticsLabel: 'Uploading',
///   semanticsValue: '4 of 10 files',
/// )
/// ```
/// Android shows a styled wavy 40% circle; iOS shows a colored large activity
/// indicator. The application-provided accessible value describes the task;
/// it does not claim that UIKit draws percentage completion.
class CircularProgressIndicator extends StatelessWidget {
  /// Creates a native indicator. All appearance overrides are optional.
  ///
  /// See each field for platform behavior, clearing, validity and defaults.
  /// [key] is inherited from [Widget.key] and has identical semantics on both
  /// platforms; it does not select a native appearance or restart animation.
  const CircularProgressIndicator({
    super.key,
    this.value,
    this.backgroundColor,
    this.color,
    this.strokeWidth,
    this.semanticsLabel,
    this.semanticsValue,
    this.constraints,
    this.trackGap,
    this.padding,
    this.androidVariant,
    this.iosStyle,
  });

  /// Shared progress intent: null means activity. Must be finite when non-null;
  /// NaN/infinity throws ArgumentError before effects. Finite input is clamped
  /// to the range 0–1 for Android MDC determinate progress; null restores indeterminate
  /// mode on the retained control. UIKit always displays native activity,
  /// including numeric input: the number has no visual or metric effect there.
  /// UIKit does not generate an accessible percentage from this value. Android
  /// supplies a rounded percentage unless [semanticsValue] overrides it.
  /// No additional OS availability boundary applies (see class documentation).
  final double? value;

  /// Android-only MDC track color (ARGB); intentional no-op on iOS, which has no
  /// activity track. Null/clear restores the current native themed track color;
  /// changes update the retained Android control. All Color values are valid.
  /// Availability is the same as this widget; no older-runtime substitution.
  final Color? backgroundColor;

  /// Shared ARGB indicator color: MDC indicatorColor on Android and UIKit color
  /// on iOS. Null/clear restores the current native theme/trait and selected-style
  /// default. Changes preserve control identity and native animation ownership.
  /// All Color values are valid; availability is the same as this widget.
  final Color? color;

  /// Android-only MDC track thickness, in logical pixels. Intentional iOS no-op.
  /// Must be finite, positive and representable in native pixels; invalid input
  /// throws ArgumentError even on iOS. Android also rejects physical thickness
  /// below half a native pixel or exceeding half the selected native diameter
  /// before effects. Null/clear restores current
  /// selected-profile native thickness; changes retain the control. Availability
  /// is the same as this widget; no scaled UIKit or custom geometry fallback.
  final double? strokeWidth;

  /// Shared native accessible label (MDC content description / UIKit label).
  /// Null/clear restores the native unlabelled state; any string is valid.
  /// Empty explicitly marks decorative content and excludes it from passive
  /// AppBar status summaries. A passive action requires nonempty summary content
  /// somewhere in its subtree, otherwise ArgumentError is raised before effects.
  /// Updates preserve identity. Native accessibility and menu snapshot behavior
  /// apply on all supported runtimes; this does not make a status actionable.
  final String? semanticsLabel;

  /// Shared application-provided accessible value: Android state description and
  /// UIKit accessibilityValue; also used in passive AppBar status summaries.
  /// Any string (including empty) is valid. Changes update retained content;
  /// native open overflow menus may retain their opening snapshot until reopened.
  /// Null/clear restores Android's numeric percentage when [value] is numeric;
  /// UIKit clears the value and never fabricates a percentage. This information
  /// describes application status independently of UIKit's activity appearance.
  /// Availability is the same as this widget, using existing native AX adapters.
  final String? semanticsValue;

  /// Shared structural constraints, applied by ConstrainedBox before native leaf
  /// fitting on both platforms. Null/clear removes this extra constraint, leaving
  /// parent constraints authoritative. Updates relayout without replacing native
  /// identity. Must satisfy BoxConstraints invariants (nonnegative ordered bounds,
  /// no NaN); invalid constraints fail through the existing layout validation.
  /// Native intrinsic geometry remains platform/style-owned on every runtime;
  /// constraints neither select UIKit large nor scale a medium spinner.
  final BoxConstraints? constraints;

  /// Android-only native MDC indicator/track gap in logical pixels; intentional
  /// iOS no-op. Must be finite, nonnegative and native-pixel representable, or
  /// ArgumentError is thrown even on iOS. Null/clear restores the current native
  /// selected-profile default. Changes retain identity; runtime availability is
  /// the same as this widget, with no UIKit track or replacement drawing.
  final double? trackGap;

  /// Shared structural outer padding on both platforms, resolved using inherited
  /// Directionality. Null/clear adds no padding (framework-defined); updates
  /// relayout while retaining compatible native identity. Insets must satisfy
  /// Padding's existing finite nonnegative layout contract. Padding never alters
  /// native stroke/style or fitting ownership; no runtime-specific fallback.
  final EdgeInsetsGeometry? padding;

  /// Natively-specific Android-only selector: flat or wavy in both progress modes.
  /// Wavy resolves MDC's actual Expressive Wavy style, not merely its theme.
  /// Null/clear restores the current ordinary native factory profile. Changes
  /// update retained native geometry and intrinsic measurement. Intentional iOS
  /// no-op, independent of [iosStyle]. Enum values are the only valid choices.
  /// Bundled MDC 1.14.0 supplies both on Android 24+; active use needs host
  /// capability 2 (otherwise UnsupportedError before effects). No new OS cutoff.
  final AndroidCircularProgressVariant? androidVariant;

  /// Natively-specific iOS-only selector: actual UIKit medium or large style.
  /// Null/clear restores the existing medium factory; changes mutate style and
  /// refit the retained native object, without scaling or arbitrary dimensions.
  /// Intentional Android no-op, independent of [androidVariant]. Enum values are
  /// the only valid choices. Both styles exist since iOS 13, below the iOS 16
  /// floor; active use needs host capability 2 (otherwise UnsupportedError before
  /// effects). Numeric [value] still displays activity in either style.
  final IOSActivityIndicatorStyle? iosStyle;

  @override
  Widget build(BuildContext context) {
    if (value != null && !value!.isFinite) {
      throw ArgumentError.value(value, 'value', 'must be finite or null');
    }
    // Keep the leaf at the same reconciliation position when optional layout
    // overrides change. These neutral wrappers add no native views or geometry.
    return Padding(
      padding: padding ?? EdgeInsets.zero,
      child: ConstrainedBox(
        constraints: constraints ?? const BoxConstraints(),
        child: _NativeCircularProgress(this),
      ),
    );
  }
}

class _NativeCircularProgress extends NativeControl {
  const _NativeCircularProgress(this.configuration);

  final CircularProgressIndicator configuration;

  @override
  NativeViewType get viewType => const NativeViewType('NativeCircularProgress');

  @override
  Map<String, NativeValue> get properties =>
      throw StateError('Circular progress requires a mounted host context.');

  ProgressIndicatorMeasurementRequest request(
    BuildContext context,
    NativeControlRootElement root,
  ) {
    final host = root.measurementContext;
    if (host == null) {
      throw StateError('Circular progress needs native measurement context.');
    }
    final result = ProgressIndicatorMeasurementRequest(
      context: host,
      brightness:
          (context.getInheritedWidgetOfExactType<Theme>() == null
                  ? MediaQuery.maybePlatformBrightnessOf(context) ??
                        Brightness.light
                  : Theme.brightnessOf(context)) ==
              Brightness.dark
          ? 0
          : 1,
      direction: Directionality.maybeOf(context) == TextDirection.rtl ? 0 : 1,
      determinate: configuration.value != null,
      strokeWidth: configuration.strokeWidth,
      trackGap: configuration.trackGap,
      androidVariant: host.platform == 2 && configuration.androidVariant != null
          ? configuration.androidVariant!.index + 1
          : 0,
      iosStyle: host.platform == 1 && configuration.iosStyle != null
          ? configuration.iosStyle!.index + 1
          : 0,
    );
    result.validate();
    return result;
  }

  @override
  Map<String, NativeValue> computeProperties(BuildContext? context) {
    final element = context as NativeControlElement;
    final r = request(element, element.root);
    final c = configuration;
    final hasTheme = element.getInheritedWidgetOfExactType<Theme>() != null;
    final scheme = hasTheme ? Theme.colorSchemeOf(element) : null;
    final color =
        c.color ??
        (hasTheme ? Theme.accentColorOf(element) : null) ??
        scheme?.primary;
    final track = c.backgroundColor ?? scheme?.secondaryContainer;
    return {
      'progressMappingVersion': NativeValue.int(r.mappingVersion),
      'progressMetricContextSerial': NativeValue.int(
        r.context.metricContextSerial,
      ),
      'progressBrightness': NativeValue.int(r.brightness),
      'progressDirection': NativeValue.int(r.direction),
      if (r.androidVariant != 0)
        'progressAndroidVariant': NativeValue.string(c.androidVariant!.name),
      if (r.iosStyle != 0)
        'progressIOSStyle': NativeValue.string(c.iosStyle!.name),
      if (r.determinate)
        'progressValue': NativeValue.double(c.value!.clamp(0.0, 1.0)),
      if (color != null) 'progressColor': NativeValue.color(color.value),
      if (r.context.platform == 2 && track != null)
        'progressTrackColor': NativeValue.color(track.value),
      if (r.strokeWidth != null)
        'progressStrokeWidth': NativeValue.double(c.strokeWidth!),
      if (r.trackGap != null)
        'progressTrackGap': NativeValue.double(c.trackGap!),
      if (c.semanticsLabel != null)
        'semanticsLabel': NativeValue.string(c.semanticsLabel!),
      if (c.semanticsValue != null)
        'semanticsValue': NativeValue.string(c.semanticsValue!),
    };
  }

  @override
  NativeControlElement createElement() => _ProgressElement(this);

  @override
  LayoutNode createLayoutNode(NativeControlRootElement root) =>
      _ProgressLayoutNode(root.measurementService);

  @override
  void updateLayoutContext(
    BuildContext context,
    LayoutNode node,
    NativeControlRootElement root,
  ) => (node as _ProgressLayoutNode).configure(request(context, root));
}

class _ProgressElement extends NativeControlElement {
  _ProgressElement(super.widget);

  @override
  void updateMeasurementContext(ConfiguredButtonMeasurementContext? context) =>
      markNeedsBuild();
}

class _ProgressLayoutNode extends LayoutNode {
  _ProgressLayoutNode(this.service);

  final IntrinsicMeasurementService? service;
  ProgressIndicatorMeasurementRequest? _request;

  @override
  LayoutNode copyIsolatedLeaf() => IsolatedResolvedLeaf(this);

  void configure(ProgressIndicatorMeasurementRequest request) {
    if (_request == request) return;
    _request = request;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final r = _request!;
    final c = constraints!;
    final bounded = ProgressIndicatorMeasurementRequest(
      context: r.context,
      brightness: r.brightness,
      direction: r.direction,
      determinate: r.determinate,
      strokeWidth: r.strokeWidth,
      trackGap: r.trackGap,
      androidVariant: r.androidVariant,
      iosStyle: r.iosStyle,
      minWidth: c.minWidth,
      maxWidth: c.maxWidth,
      minHeight: c.minHeight,
      maxHeight: c.maxHeight,
    );
    bounded.validate();
    if (service == null) {
      throw StateError(
        'Circular progress requires native intrinsic measurement.',
      );
    }
    final result = service!.measureProgress(bounded);
    bounded.validateResult(result);
    size = result.size;
  }

  @override
  void visitChildren(void Function(LayoutNode child) visitor) {}
}
