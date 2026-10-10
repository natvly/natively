import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'align.dart';
import 'decorated_box.dart';
import 'decoration.dart';
import 'flex.dart';
import 'media_query.dart';
import 'native_theme.dart';
import 'padding.dart';
import 'safe_area.dart';
import 'sized_box.dart';
import 'stack.dart';

/// Optional finite screen composition with generic application-widget bars.
///
/// The body retains unconsumed safe-area information. Bottom keyboard exclusion
/// defaults to enabled; native navigation/chrome and body extension are absent.
class Scaffold extends StatelessWidget {
  const Scaffold({
    super.key,
    this.body,
    this.appBar,
    this.bottomNavigationBar,
    this.floatingActionButton,
    this.backgroundColor,
    this.resizeToAvoidBottomInset,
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

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.maybeOf(context);
    final resize = resizeToAvoidBottomInset ?? true;
    final columnMedia = resize
        ? media?.removeViewInsets(removeBottom: true)
        : media;
    final color =
        backgroundColor ??
        (context.getInheritedWidgetOfExactType<Theme>() == null
            ? null
            : Theme.backgroundColorOf(context));

    // All three branches remain present. Replacing an empty bar cannot move
    // the compatible body to a different reconciliation slot.
    Widget column = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ScaffoldBar(content: appBar, top: true, hasMedia: media != null),
        Expanded(
          child: columnMedia == null
              ? _ScaffoldBody(
                  body: body,
                  floatingActionButton: floatingActionButton,
                  hasMedia: false,
                )
              : MediaQuery(
                  data: columnMedia.removePadding(
                    removeTop: appBar != null,
                    removeBottom: bottomNavigationBar != null,
                  ),
                  child: _ScaffoldBody(
                    body: body,
                    floatingActionButton: floatingActionButton,
                    hasMedia: true,
                  ),
                ),
        ),
        _ScaffoldBar(
          content: bottomNavigationBar,
          top: false,
          hasMedia: media != null,
        ),
      ],
    );
    if (columnMedia != null) {
      column = MediaQuery(data: columnMedia, child: column);
    }

    // Decoration is retained even when its colour becomes null. Padding uses
    // incoming constraints; MediaQuery.size is never a sizing substitute.
    return DecoratedBox(
      decoration: BoxDecoration(color: color),
      child: Padding(
        padding: EdgeInsets.only(
          bottom: resize ? media?.viewInsets.bottom ?? 0 : 0,
        ),
        child: column,
      ),
    );
  }
}

class _ScaffoldBody extends StatelessWidget {
  const _ScaffoldBody({
    required this.body,
    required this.floatingActionButton,
    required this.hasMedia,
  });

  final Widget? body;
  final Widget? floatingActionButton;
  final bool hasMedia;

  @override
  Widget build(BuildContext context) {
    Widget floating = Padding(
      padding: const EdgeInsets.all(16),
      child: Align(
        // Preserve the existing null-slot contract without Directionality.
        alignment: floatingActionButton == null
            ? Alignment.bottomRight
            : AlignmentDirectional.bottomEnd,
        child: floatingActionButton ?? const SizedBox.shrink(),
      ),
    );
    if (hasMedia) floating = SafeArea(child: floating);

    // Both virtual branches persist; only the actual action is materialised
    // above the body's native leaves. Expand retains the body's tight rectangle.
    return Stack(
      alignment: Alignment.topLeft,
      fit: StackFit.expand,
      children: [
        body ?? const SizedBox.shrink(),
        Positioned.fill(child: floating),
      ],
    );
  }
}

class _ScaffoldBar extends StatelessWidget {
  const _ScaffoldBar({
    required this.content,
    required this.top,
    required this.hasMedia,
  });

  final Widget? content;
  final bool top;
  final bool hasMedia;

  @override
  Widget build(BuildContext context) {
    final child = content ?? const SizedBox.shrink();
    if (!hasMedia) return child;
    final present = content != null;
    return SafeArea(
      left: present,
      top: present && top,
      right: present,
      bottom: present && !top,
      child: child,
    );
  }
}
