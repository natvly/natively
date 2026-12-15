import 'package:natively/natively.dart';
import 'package:test/test.dart';

void main() {
  const label = Text('Continue');
  const icon = Icon(Icons.add);

  test('each constructor is available from the public SDK', () {
    final buttons = <Widget>[
      const FilledButton(onPressed: null, child: label),
      const FilledButton.tonal(onPressed: null, child: label),
      const OutlinedButton(onPressed: null, child: label),
      const ElevatedButton(onPressed: null, child: label),
      FilledButton.icon(onPressed: null, icon: icon, label: label),
      FilledButton.tonalIcon(onPressed: null, icon: icon, label: label),
      OutlinedButton.icon(onPressed: null, icon: icon, label: label),
      ElevatedButton.icon(onPressed: null, icon: icon, label: label),
    ];

    expect(buttons.map((button) => button.runtimeType), [
      FilledButton,
      FilledButton,
      OutlinedButton,
      ElevatedButton,
      FilledButton,
      FilledButton,
      OutlinedButton,
      ElevatedButton,
    ]);
    expect(buttons, everyElement(isNot(isA<TextButton>())));
  });

  test('null icon preserves the label and long-press-only enables it', () {
    void onLongPress() {}
    final filled = FilledButton.tonalIcon(
      onPressed: null,
      onLongPress: onLongPress,
      label: label,
    );

    expect(filled.child, same(label));
    expect(filled.enabled, isTrue);
    expect(filled.callbacks, {'onLongPress': onLongPress});
    expect(
      OutlinedButton.icon(onPressed: null, label: label).child,
      same(label),
    );
    expect(ElevatedButton.icon(onPressed: null, label: label).enabled, isFalse);
  });

  test('family style builders and ThemeData preserve independent defaults', () {
    const disabled = Color(0xff112233);
    final filled = FilledButton.styleFrom(disabledForegroundColor: disabled);
    final outlined = OutlinedButton.styleFrom(side: const BorderSide(width: 2));
    final elevated = ElevatedButton.styleFrom(padding: const EdgeInsets.all(8));
    final theme = ThemeData(
      brightness: Brightness.light,
      filledButtonTheme: FilledButtonThemeData(android: filled),
      outlinedButtonTheme: OutlinedButtonThemeData(android: outlined),
      elevatedButtonTheme: ElevatedButtonThemeData(android: elevated),
    );

    final dark = theme.copyWith(brightness: Brightness.dark);
    expect(filled.foregroundColor!.resolve({WidgetState.disabled}), disabled);
    expect(filled.foregroundColor!.resolve({}), isNull);
    expect(dark.filledButtonTheme.android, same(filled));
    expect(dark.outlinedButtonTheme.android, same(outlined));
    expect(dark.elevatedButtonTheme.android, same(elevated));
    expect(theme.copyWith(), theme);
    expect(theme.copyWith().hashCode, theme.hashCode);
    expect(
      theme.copyWith(filledButtonTheme: const FilledButtonThemeData()),
      isNot(theme),
    );
  });
}
