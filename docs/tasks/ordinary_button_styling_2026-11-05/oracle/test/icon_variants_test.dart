import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Oracle extends StatelessWidget {
  const _Oracle({
    required this.profile,
    this.style,
    this.themeStyle,
    this.iconColor,
    this.enabled = true,
    this.selected = false,
  });

  final int profile;
  final ButtonStyle? style;
  final ButtonStyle? themeStyle;
  final Color? iconColor;
  final bool enabled;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final icon = Icon(
      Icons.add,
      key: const ValueKey('image'),
      color: iconColor,
    );
    final callback = enabled ? () {} : null;
    final settled = (style ?? const ButtonStyle()).copyWith(
      animationDuration: Duration.zero,
    );
    return MaterialApp(
      home: Scaffold(
        body: IconButtonTheme(
          data: IconButtonThemeData(style: themeStyle),
          child: switch (profile) {
            1 => IconButton(
              onPressed: callback,
              icon: icon,
              style: settled,
              isSelected: selected,
            ),
            2 => IconButton.filled(
              onPressed: callback,
              icon: icon,
              style: settled,
              isSelected: selected,
            ),
            3 => IconButton.filledTonal(
              onPressed: callback,
              icon: icon,
              style: settled,
              isSelected: selected,
            ),
            _ => IconButton.outlined(
              onPressed: callback,
              icon: icon,
              style: settled,
              isSelected: selected,
            ),
          },
        ),
      ),
    );
  }
}

void main() {
  for (var profile = 1; profile <= 4; profile++) {
    testWidgets('IconButton profile $profile state precedence and clearing', (
      tester,
    ) async {
      Element? identity;
      Future<Color?> check({
        ButtonStyle? style,
        ButtonStyle? theme,
        Color? icon,
        bool enabled = true,
        bool selected = false,
      }) async {
        await tester.pumpWidget(
          _Oracle(
            profile: profile,
            style: style,
            themeStyle: theme,
            iconColor: icon,
            enabled: enabled,
            selected: selected,
          ),
        );
        await tester.pumpAndSettle();
        final element = tester.element(find.byKey(const ValueKey('image')));
        identity ??= element;
        expect(element, same(identity));
        return tester.widget<Icon>(find.byKey(const ValueKey('image'))).color ??
            IconTheme.of(element).color;
      }

      final defaults = await check();
      const theme = ButtonStyle(
        iconColor: WidgetStatePropertyAll(Colors.green),
      );
      expect(
        await check(
          style: IconButton.styleFrom(foregroundColor: Colors.red),
          theme: theme,
        ),
        Colors.red,
      );
      final style = ButtonStyle(
        foregroundColor: WidgetStateProperty.fromMap({
          WidgetState.disabled: const Color(0xffef9a9a),
          WidgetState.selected: Colors.blue,
          WidgetState.any: Colors.red,
        }),
      );
      expect(await check(style: style), Colors.red);
      expect(await check(style: style, selected: true), Colors.blue);
      expect(
        await check(style: style, selected: true, enabled: false),
        const Color(0xffef9a9a),
      );
      expect(await check(style: style, icon: Colors.orange), Colors.orange);
      expect(await check(theme: theme), Colors.green);
      expect(await check(), defaults);
    });
  }
}
