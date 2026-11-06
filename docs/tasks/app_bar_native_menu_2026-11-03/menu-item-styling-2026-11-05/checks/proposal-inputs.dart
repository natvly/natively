import 'package:natively/natively.dart';

void main() {
  final style = ButtonStyle(
    foregroundColor: WidgetStateProperty.resolveWith<Color?>(
      (states) => states.contains(WidgetState.disabled)
          ? const Color(0xff777777)
          : const Color(0xff2058b0),
    ),
    iconColor: const WidgetStatePropertyAll<Color?>(Color(0xff2058b0)),
    padding: const WidgetStatePropertyAll<EdgeInsetsGeometry?>(
      EdgeInsetsDirectional.symmetric(horizontal: 20, vertical: 12),
    ),
  );
  const icon = Icon.adaptive(
    material: Icons.person,
    sfSymbol: SFSymbols.person,
  );
  if (style.foregroundColor!.resolve({WidgetState.disabled}) !=
          const Color(0xff777777) ||
      style.foregroundColor!.resolve({}) != const Color(0xff2058b0) ||
      style.padding!.resolve({})!.resolve(TextDirection.rtl).left != 20 ||
      icon is! Icon) {
    throw StateError('Existing proposal input contracts failed');
  }
  print('Existing style/state/inset/icon inputs compile and resolve.');
  print('MenuItemButton.style is proposed and is not exercised by this check.');
}
