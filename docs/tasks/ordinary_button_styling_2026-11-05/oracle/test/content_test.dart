import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _button = ValueKey('button');
const _label = ValueKey('label');
const _icon = ValueKey('icon');

void main() {
  test('styleFrom retains optional fields and resolves states', () {
    final empty = TextButton.styleFrom();
    expect(empty.textStyle, isNull);
    expect(empty.foregroundColor?.resolve({}), isNull);
    expect(empty.iconColor?.resolve({}), isNull);
    final style = TextButton.styleFrom(
      foregroundColor: Colors.red,
      disabledForegroundColor: Colors.grey,
      iconColor: Colors.green,
      disabledIconColor: Colors.orange,
      textStyle: const TextStyle(fontSize: 20),
    );
    for (final states in <Set<WidgetState>>[
      {},
      {WidgetState.pressed},
      {WidgetState.hovered},
      {WidgetState.focused},
      {WidgetState.disabled},
    ]) {
      final disabled = states.contains(WidgetState.disabled);
      expect(style.textStyle!.resolve(states)!.fontSize, 20);
      expect(
        style.foregroundColor!.resolve(states),
        disabled ? Colors.grey : Colors.red,
      );
      expect(
        style.iconColor!.resolve(states),
        disabled ? Colors.orange : Colors.green,
      );
    }
  });

  for (final withIcon in [false, true]) {
    testWidgets('resolved content and clearing icon=$withIcon', (tester) async {
      final observations = <Map<String, Object?>>[];
      var calls = 0;
      Element? identity;

      Future<void> check(
        String name, {
        ButtonStyle? style,
        TextStyle? childStyle,
        Color? childIconColor,
        bool enabled = true,
        double? font,
        Color? labelColor,
        Color? imageColor,
      }) async {
        await tester.pumpWidget(
          _OracleHost(
            withIcon: withIcon,
            style: style,
            childStyle: childStyle,
            childIconColor: childIconColor,
            onPressed: enabled ? () => calls++ : null,
          ),
        );
        await tester.pumpAndSettle();
        final element = tester.element(find.byKey(_button));
        identity ??= element;
        expect(element, same(identity));
        final rich = tester.widget<RichText>(
          find.descendant(
            of: find.byKey(_label),
            matching: find.byType(RichText),
          ),
        );
        final text = rich.text as TextSpan;
        final textStyle = text.style!;
        if (font != null) expect(textStyle.fontSize, font);
        if (labelColor != null) expect(textStyle.color, labelColor);
        Color? effectiveIconColor;
        if (withIcon) {
          final icon = tester.widget<Icon>(find.byKey(_icon));
          effectiveIconColor =
              icon.color ??
              IconTheme.of(tester.element(find.byKey(_icon))).color;
          if (imageColor != null) expect(effectiveIconColor, imageColor);
        }
        final before = calls;
        await tester.tap(find.byKey(_button));
        await tester.pumpAndSettle();
        expect(calls - before, enabled ? 1 : 0);
        observations.add({
          'case': name,
          'fontSize': textStyle.fontSize,
          'label': textStyle.color?.toARGB32(),
          'icon': effectiveIconColor?.toARGB32(),
          'enabled': enabled,
        });
      }

      await check('omitted');
      final defaults = observations.last;
      await check(
        'font20',
        style: TextButton.styleFrom(textStyle: const TextStyle(fontSize: 20)),
        font: 20,
      );
      await check(
        'foreground',
        style: TextButton.styleFrom(foregroundColor: Colors.red),
        labelColor: Colors.red,
        imageColor: Colors.red,
      );
      await check(
        'icon-override',
        style: TextButton.styleFrom(
          foregroundColor: Colors.red,
          iconColor: Colors.green,
        ),
        labelColor: Colors.red,
        imageColor: Colors.green,
      );
      await check(
        'children',
        style: TextButton.styleFrom(
          foregroundColor: Colors.red,
          iconColor: Colors.green,
          textStyle: const TextStyle(fontSize: 20),
        ),
        childStyle: const TextStyle(fontSize: 26, color: Colors.purple),
        childIconColor: Colors.orange,
        font: 26,
        labelColor: Colors.purple,
        imageColor: Colors.orange,
      );
      await check(
        'disabled',
        enabled: false,
        style: TextButton.styleFrom(
          foregroundColor: Colors.red,
          disabledForegroundColor: Colors.grey,
          iconColor: Colors.green,
          disabledIconColor: Colors.orange,
        ),
        labelColor: Colors.grey,
        imageColor: Colors.orange,
      );
      await check(
        'remove-icon-only',
        style: TextButton.styleFrom(foregroundColor: Colors.red),
        labelColor: Colors.red,
        imageColor: Colors.red,
      );
      await check('clear');
      expect(observations.last['fontSize'], defaults['fontSize']);
      expect(observations.last['label'], defaults['label']);
      expect(observations.last['icon'], defaults['icon']);
      print(
        'BUTTON_CONTENT_ORACLE=${jsonEncode({'withIcon': withIcon, 'cases': observations})}',
      );
    });
  }
}

class _OracleHost extends StatelessWidget {
  const _OracleHost({
    required this.withIcon,
    this.style,
    this.childStyle,
    this.childIconColor,
    this.onPressed,
  });

  final bool withIcon;
  final ButtonStyle? style;
  final TextStyle? childStyle;
  final Color? childIconColor;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final label = Text('Add', key: _label, style: childStyle);
    return MaterialApp(
      theme: ThemeData(platform: TargetPlatform.android, useMaterial3: true),
      home: Scaffold(
        body: Center(
          child: withIcon
              ? TextButton.icon(
                  key: _button,
                  onPressed: onPressed,
                  style: (style ?? const ButtonStyle()).copyWith(
                    animationDuration: Duration.zero,
                  ),
                  label: label,
                  icon: Icon(Icons.add, key: _icon, color: childIconColor),
                )
              : TextButton(
                  key: _button,
                  onPressed: onPressed,
                  style: (style ?? const ButtonStyle()).copyWith(
                    animationDuration: Duration.zero,
                  ),
                  child: label,
                ),
        ),
      ),
    );
  }
}
