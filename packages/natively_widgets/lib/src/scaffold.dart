import 'dart:math' as math;

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'align.dart';
import 'decorated_box.dart';
import 'decoration.dart';
import 'media_query.dart';
import 'multi_child_layout_widget.dart';
import 'native_control.dart';
import 'native_theme.dart';
import 'padding.dart';
import 'safe_area.dart';
import 'sized_box.dart';
import 'stack.dart';
import 'text_button.dart';

/// Optional finite screen composition with generic application-widget bars.
///
/// The body retains unconsumed safe-area information. Bottom keyboard exclusion
/// defaults to enabled for the body/action pocket. The bottom bar stays at the
/// local bottom when covered by the keyboard. Bars are generic widgets.
class Scaffold extends StatelessWidget {
  const Scaffold({
    super.key,
    this.body,
    this.appBar,
    this.bottomNavigationBar,
    this.floatingActionButton,
    this.backgroundColor,
    this.resizeToAvoidBottomInset,
    this.extendBodyBehindAppBar = false,
    this.extendBody = false,
  });

  final Widget? body;
  final Widget? appBar;
  final Widget? bottomNavigationBar;

  /// Generic content placed at the body's trailing-bottom edge, with 16 logical
  /// pixels beyond residual safe padding. Does not reserve body content space
  /// or add an implicit animation. A null value creates no native action view.
  final Widget? floatingActionButton;

  final Color? backgroundColor;
  final bool? resizeToAvoidBottomInset;

  /// Extends the body beneath a present generic appBar. Body media top padding
  /// contains its current measured occupied height for explicit SafeArea and
  /// automatic scroll padding consumers. Native chrome is unaffected.
  final bool extendBodyBehindAppBar;

  /// Extends the body beneath a present bottom bar when the effective keyboard
  /// obstruction does not exceed its measured height. Body media includes that
  /// height as bottom padding; the floating action retains its original pocket.
  final bool extendBody;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.maybeOf(context);
    final resize = resizeToAvoidBottomInset ?? true;
    final color =
        backgroundColor ??
        (context.getInheritedWidgetOfExactType<Theme>() == null
            ? null
            : Theme.backgroundColorOf(context));

    Widget column = _ScaffoldSlots(
      media: media,
      resize: resize,
      body: body,
      appBar: appBar,
      bottomNavigationBar: bottomNavigationBar,
      floatingActionButton: floatingActionButton,
      extendBodyBehindAppBar: extendBodyBehindAppBar,
      extendBody: extendBody,
    );
    if (media != null) {
      column = MediaQuery(data: media, child: column);
    }

    // Retain both ancestors across keyboard/resize updates. The measured slots
    // use full incoming constraints; only the body/action pocket excludes IME.
    return DecoratedBox(
      decoration: BoxDecoration(color: color),
      child: Padding(padding: EdgeInsets.zero, child: column),
    );
  }
}

// Stable logical slots are body, top, bottom. Native projection paints bar
// leaves after body/action leaves; only real bar bounds intercept interaction.
class _ScaffoldSlots extends MultiChildLayoutWidget {
  const _ScaffoldSlots({
    required this.media,
    required this.resize,
    required this.body,
    required this.appBar,
    required this.bottomNavigationBar,
    required this.floatingActionButton,
    required this.extendBodyBehindAppBar,
    required this.extendBody,
  });

  final MediaQueryData? media;
  final bool resize;
  final Widget? body;
  final Widget? appBar;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;
  final bool extendBodyBehindAppBar;
  final bool extendBody;

  @override
  MultiChildLayoutElement createElement() => _ScaffoldSlotsElement(this);

  @override
  LayoutNode createLayoutNode() =>
      throw StateError('Scaffold Element installs the measured callback.');

  @override
  void updateLayoutNode(BuildContext context, LayoutNode layoutNode) {}
}

class _ScaffoldSlotsElement extends MultiChildLayoutElement {
  _ScaffoldSlotsElement(_ScaffoldSlots super.widget);

  @override
  List<Widget> get childConfigurations {
    final configuration = widget as _ScaffoldSlots;
    return [
      const _ScaffoldBodyBoundary(),
      _ScaffoldBar(
        content: configuration.appBar,
        top: true,
        hasMedia: configuration.media != null,
      ),
      _ScaffoldBar(
        content: configuration.bottomNavigationBar,
        top: false,
        hasMedia: configuration.media != null,
        preserveBottomViewPadding: !configuration.resize,
      ),
    ];
  }

  @override
  MultiChildLayoutNode createLayoutNode() => MultiChildLayoutNode.measuredSlots(
    configureBody: _configureBody,
    bottomObstruction: _bottomObstruction,
  );

  double _bottomObstruction() {
    final configuration = widget as _ScaffoldSlots;
    return configuration.resize
        ? configuration.media?.viewInsets.bottom ?? 0
        : 0;
  }

  @override
  void update(covariant _ScaffoldSlots newWidget) {
    final previous = widget as _ScaffoldSlots;
    if (previous.media != newWidget.media ||
        previous.resize != newWidget.resize ||
        !identical(previous.body, newWidget.body) ||
        !identical(
          previous.floatingActionButton,
          newWidget.floatingActionButton,
        ) ||
        previous.extendBodyBehindAppBar != newWidget.extendBodyBehindAppBar ||
        previous.extendBody != newWidget.extendBody ||
        (previous.appBar == null) != (newWidget.appBar == null) ||
        (previous.bottomNavigationBar == null) !=
            (newWidget.bottomNavigationBar == null)) {
      layoutNode.markNeedsLayout();
    }
    super.update(newWidget);
  }

  (bool, bool) _configureBody(
    double topHeight,
    double bottomHeight,
    double height,
    double obstruction,
    double contentBottom,
  ) {
    final configuration = widget as _ScaffoldSlots;
    Element? root = this;
    while (root != null && root is! NativeControlRootElement) {
      root = root.parent;
    }
    final managedAppBar =
        configuration.appBar is AppBar &&
        root is NativeControlRootElement &&
        root.measurementContext?.platform == 1;
    final extended =
        !managedAppBar &&
        configuration.extendBodyBehindAppBar &&
        configuration.appBar != null;
    final bottomExtended =
        configuration.extendBody &&
        configuration.bottomNavigationBar != null &&
        obstruction <= bottomHeight;
    var residual = configuration.media?.removePadding(
      removeTop: configuration.appBar != null && !managedAppBar,
      removeBottom: configuration.bottomNavigationBar != null,
    );
    if (configuration.resize) {
      residual = residual?.removeViewInsets(removeBottom: true);
    }
    if (extended && residual != null) {
      residual = residual.copyWith(
        padding: residual.padding.copyWith(
          top: math.max(residual.padding.top, topHeight),
        ),
      );
    }

    final actionMedia = residual;
    if (configuration.extendBody && residual != null) {
      residual = residual.copyWith(
        padding: residual.padding.copyWith(
          bottom: math.max(
            residual.padding.bottom,
            bottomExtended ? bottomHeight : 0,
          ),
        ),
      );
    }
    final bodyTop = extended ? 0.0 : topHeight;
    final bodyHeight = math.max(
      0.0,
      (bottomExtended ? height : contentBottom) - bodyTop,
    );
    final actionHeight = math.max(0.0, contentBottom - bodyTop);

    final boundary = children.first as _ScaffoldBodyBoundaryElement;
    final currentScheduler = scheduler;
    if (currentScheduler == null) {
      throw StateError('Measured Scaffold requires the framework scheduler.');
    }
    currentScheduler.runLayoutConfiguration(boundary, () {
      boundary.configure(
        residual,
        actionMedia,
        bodyHeight - actionHeight,
        configuration.body,
        configuration.floatingActionButton,
      );
    });
    return (extended, bottomExtended);
  }
}

class _ScaffoldBodyBoundary extends MultiChildLayoutWidget {
  const _ScaffoldBodyBoundary();

  @override
  MultiChildLayoutElement createElement() => _ScaffoldBodyBoundaryElement(this);

  @override
  LayoutNode createLayoutNode() => StackLayoutNode(fit: StackFit.expand);

  @override
  void updateLayoutNode(BuildContext context, LayoutNode layoutNode) {}
}

class _ScaffoldBodyBoundaryElement extends MultiChildLayoutElement {
  _ScaffoldBodyBoundaryElement(_ScaffoldBodyBoundary super.widget);

  Widget? _configuration;
  MediaQueryData? _media;
  MediaQueryData? _actionMedia;
  double? _actionBottom;
  Widget? _body;
  Widget? _action;

  @override
  List<Widget> get childConfigurations => [
    _configuration ?? const SizedBox.shrink(),
  ];

  void configure(
    MediaQueryData? media,
    MediaQueryData? actionMedia,
    double actionBottom,
    Widget? body,
    Widget? action,
  ) {
    if (_configuration != null &&
        _media == media &&
        _actionMedia == actionMedia &&
        _actionBottom == actionBottom &&
        identical(_body, body) &&
        identical(_action, action)) {
      return;
    }

    final content = _ScaffoldBody(
      body: body,
      floatingActionButton: action,
      actionMedia: actionMedia,
      actionBottom: actionBottom,
    );
    final next = media == null
        ? content
        : MediaQuery(data: media, child: content);
    // Record only after reconciliation succeeds; a failed direct update remains
    // eligible for the existing retry path with current measured inputs.
    configureChild(0, next);
    _configuration = next;
    _media = media;
    _actionMedia = actionMedia;
    _actionBottom = actionBottom;
    _body = body;
    _action = action;
  }
}

class _ScaffoldBody extends StatelessWidget {
  const _ScaffoldBody({
    required this.body,
    required this.floatingActionButton,
    required this.actionMedia,
    required this.actionBottom,
  });

  final Widget? body;
  final Widget? floatingActionButton;
  final MediaQueryData? actionMedia;
  final double actionBottom;

  @override
  Widget build(BuildContext context) {
    // Both virtual branches persist. Body synthesis never reserves extra action
    // space: the measured pocket independently ends at the unextended boundary.
    return Stack(
      alignment: Alignment.topLeft,
      fit: StackFit.expand,
      children: [
        body ?? const SizedBox.shrink(),
        Positioned(
          left: 0,
          top: 0,
          right: 0,
          bottom: actionBottom,
          child: _ScaffoldFloatingAction(
            media: actionMedia,
            child: floatingActionButton,
          ),
        ),
      ],
    );
  }
}

class _ScaffoldFloatingAction extends StatelessWidget {
  const _ScaffoldFloatingAction({required this.media, required this.child});

  final MediaQueryData? media;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    Widget floating = Padding(
      padding: const EdgeInsets.all(16),
      child: Align(
        // Preserve the existing null-slot contract without Directionality.
        alignment: child == null
            ? Alignment.bottomRight
            : AlignmentDirectional.bottomEnd,
        child: child ?? const SizedBox.shrink(),
      ),
    );
    if (media != null) {
      floating = MediaQuery(
        data: media!,
        child: SafeArea(child: floating),
      );
    }
    return floating;
  }
}

class _ScaffoldBar extends StatelessWidget {
  const _ScaffoldBar({
    required this.content,
    required this.top,
    required this.hasMedia,
    this.preserveBottomViewPadding = false,
  });

  final Widget? content;
  final bool top;
  final bool hasMedia;
  final bool preserveBottomViewPadding;

  @override
  Widget build(BuildContext context) {
    final child = content ?? const SizedBox.shrink();
    if (!hasMedia) return child;

    if (!top) {
      var media = MediaQuery.of(context).removePadding(removeTop: true);
      if (preserveBottomViewPadding && media.viewInsets.bottom != 0) {
        media = media.copyWith(
          padding: media.padding.copyWith(bottom: media.viewPadding.bottom),
        );
      }
      return MediaQuery(data: media, child: child);
    }

    Element? ancestor = context is Element ? context : null;
    while (ancestor != null && ancestor is! NativeControlRootElement) {
      ancestor = ancestor.parent;
    }
    if (content is AppBar &&
        ancestor is NativeControlRootElement &&
        ancestor.measurementContext?.platform == 1) {
      // The controller owns the occupied region. Primary scroll bodies use
      // UIKit adjustment; other consumers retain media for explicit SafeArea.
      return SizedBox(height: 0, child: child);
    }

    final present = content != null;
    return SafeArea(
      left: present,
      top: present,
      right: present,
      bottom: false,
      child: child,
    );
  }
}
