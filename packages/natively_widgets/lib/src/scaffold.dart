import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'decorated_box.dart';
import 'decoration.dart';
import 'flex.dart';
import 'media_query.dart';
import 'native_theme.dart';
import 'padding.dart';
import 'safe_area.dart';
import 'sized_box.dart';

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
    this.backgroundColor,
    this.resizeToAvoidBottomInset,
  });

  final Widget? body;
  final Widget? appBar;
  final Widget? bottomNavigationBar;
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
        _bar(appBar, top: true, hasMedia: media != null),
        Expanded(
          child: columnMedia == null
              ? body ?? const SizedBox.shrink()
              : MediaQuery(
                  data: columnMedia.removePadding(
                    removeTop: appBar != null,
                    removeBottom: bottomNavigationBar != null,
                  ),
                  child: body ?? const SizedBox.shrink(),
                ),
        ),
        _bar(bottomNavigationBar, top: false, hasMedia: media != null),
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

  Widget _bar(Widget? content, {required bool top, required bool hasMedia}) {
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
