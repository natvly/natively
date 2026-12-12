import 'package:natively/natively.dart';

/// Presentation colors only. Brightness updates never replace conversation state.
class ChatColors {
  const ChatColors._(this.dark);

  final bool dark;

  static ChatColors of(BuildContext context) =>
      ChatColors._(Theme.brightnessOf(context) == .dark);

  Color get surface => dark ? const Color(0xFF101010) : const Color(0xFFF5F1EA);

  Color get canvas => dark ? const Color(0xFF0A0A0A) : const Color(0xFFF5F1EA);

  Color get incoming => dark ? const Color(0xFF232626) : Colors.white;

  Color get outgoing =>
      dark ? const Color(0xFF154D38) : const Color(0xFFD8FCD2);

  Color get editor => dark ? const Color(0xFF282828) : Colors.white;

  Color get editorBorder =>
      dark ? const Color(0xFF3B3B3B) : const Color(0xFFD0D0D0);

  Color get text => dark ? const Color(0xFFFAFAFA) : const Color(0xFF0A0A0A);

  Color get avatarRing =>
      dark ? const Color(0xFF23C063) : const Color(0xFFBBC1C2);

  Color get muted => dark ? const Color(0xFFA6AAA7) : const Color(0xFF5B6659);

  Color quoteFill({required bool outgoing}) => dark
      ? (outgoing ? const Color(0xFF0F3D2C) : const Color(0xFF1D1E1E))
      : (outgoing ? const Color(0xFFD5F3CF) : const Color(0xFFF5F5F5));

  Color get quoteAccent =>
      dark ? const Color(0xFFFC9775) : const Color(0xFFC4532D);

  Color get ownQuoteAccent =>
      dark ? const Color(0xFF53A6FD) : const Color(0xFF0063CF);

  Color get read => dark ? const Color(0xFF53BDEA) : const Color(0xFF027BFB);

  Color get quoteText =>
      dark ? const Color(0xFFC0C8C2) : const Color(0xFF333831);

  Color get composerAction =>
      dark ? const Color(0xFF23C063) : const Color(0xFF1CAA61);

  double get wallpaperOpacity => dark ? 0.28 : 0.18;

  String get wallpaper =>
      dark ? 'assets/garden-doodles.png' : 'assets/garden-doodles-light.png';
}
