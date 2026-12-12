import 'package:natively/natively.dart';

const chatGreen = Color(0xFF00AF5A);

ThemeData chatTheme(Brightness brightness) {
  final dark = brightness == .dark;

  return .new(
    brightness: brightness,
    useSystemColors: true,
    // Keep the brand accent explicit and use the seeded scheme as fallback.

    navigationBarTheme: .new(
      badgeAppearance: const .new(
        backgroundColor: Color(0xFF00AF5A),
        foregroundColor: Colors.black,
      ),

      ios: .new(
        selectedItemColor: dark ? Colors.white : Colors.black,
      ),
    ),

    filledButtonTheme: .new(
      ios: IOSButtonStyle(
        backgroundColor: dark ? const Color(0xFF181818) : Colors.white,
        foregroundColor: dark
            ? const Color(0xFFFAFAFA)
            : const Color(0xFF0A0A0A),
      ),
      style: FilledButton.styleFrom(
        textStyle: const TextStyle(fontWeight: .w600, fontSize: 12),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        // shape: const StadiumBorder(),
        backgroundColor: dark ? const Color(0xFF181818) : Colors.white,
        foregroundColor: dark
            ? const Color(0xFFFAFAFA)
            : const Color(0xFF0A0A0A),
      ),
    ),

    textButtonTheme: .new(
      style: TextButton.styleFrom(
        foregroundColor: dark ? Colors.white : Colors.black,
      ),
    ),

    iconButtonTheme: .new(
      style: IconButton.styleFrom(
        foregroundColor: dark ? Colors.white : Colors.black,
      ),
    ),

    accentColor: chatGreen,
    colorScheme: .fromSeed(
      seedColor: chatGreen,
      brightness: brightness,
      surface: dark ? const Color(0xFF101010) : const Color(0xFFF4F4F4),
      // Keep the exact brand fill paired with a readable semantic foreground.
      // UIKit prominent/glass controls still own their native contrast treatment.
      primary: chatGreen,
      onPrimary: Colors.black,
    ),
  );
}
