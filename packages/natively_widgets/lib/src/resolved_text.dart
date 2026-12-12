import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'attributed_text.dart';
import 'default_text_style.dart';
import 'directionality.dart';
import 'media_query.dart';
import 'native_theme.dart';
import 'text.dart';
import 'text_overflow.dart';
import 'text_scaler.dart';
import 'text_style.dart';

/// One resolved configuration shared by ordinary Text measurement and paint.
/// It contains concrete per-font sizes; colors remain outside metric identity.
class ResolvedText {
  ResolvedText(Text text, BuildContext? context) {
    final inherited = context == null
        ? null
        : DefaultTextStyle.maybeOf(context);
    final local = text.style;
    final hasTheme = context?.getInheritedWidgetOfExactType<Theme>() != null;
    final themeStyle = hasTheme ? Theme.textStyleOf(context!) : null;
    final semanticColor = hasTheme
        ? Theme.colorSchemeOf(context!)?.onSurface
        : null;
    final base = TextStyle(color: semanticColor).merge(themeStyle);
    final merged = local?.inherit == false
        ? local!
        : base.merge(inherited?.style).merge(local);

    if (text.textScaler != null && text.textScaleFactor != null) {
      throw ArgumentError('Specify textScaler or textScaleFactor, not both.');
    }
    final scaler =
        text.textScaler ??
        TextScaler.linear(
          text.textScaleFactor ??
              (context == null
                  ? null
                  : MediaQuery.maybeTextScaleFactorOf(context)) ??
              1,
        );
    final scaledSize = validatedScaledFontSize(
      scaler,
      merged.metricsIdentity.fontSize,
    );
    style = merged.copyWith(fontSize: scaledSize);
    rich = text.textSpan == null
        ? null
        : FlattenedText.fromSpan(
            text.textSpan!,
            defaultStyle: merged,
          ).scaled(scaler);
    content = rich?.plainText ?? text.data ?? '';

    direction =
        text.textDirection ??
        (context == null ? null : Directionality.maybeOf(context)) ??
        TextDirection.ltr;
    alignment = text.textAlign ?? inherited?.textAlign;
    softWrap = text.softWrap ?? inherited?.softWrap ?? true;
    overflow =
        text.overflow ??
        merged.overflow ??
        inherited?.overflow ??
        TextOverflow.clip;
    maxLines = text.maxLines ?? inherited?.maxLines;

    if (maxLines != null && (maxLines! <= 0 || maxLines! > 0x7fffffff)) {
      throw ArgumentError.value(
        maxLines,
        'maxLines',
        'Must be a positive signed 32-bit value or null.',
      );
    }
  }

  late final TextStyle style;
  late final FlattenedText? rich;
  late final String content;
  late final TextDirection direction;
  late final TextAlign? alignment;
  late final bool softWrap;
  late final TextOverflow overflow;
  late final int? maxLines;

  TextMetricsIdentity get metrics => style.metricsIdentity;

  int get nativeAlignment => switch (alignment) {
    TextAlign.left => 0,
    TextAlign.right => 1,
    TextAlign.center => 2,
    TextAlign.start => direction == TextDirection.rtl ? 1 : 0,
    TextAlign.end => direction == TextDirection.rtl ? 0 : 1,
    null => -1,
  };
}
