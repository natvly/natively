import 'package:natively/natively.dart';
import 'package:natively_widgets/natively_widgets.dart'
    show NativeControlRootElement;

class const MiniPlayer(
  final IOSTabAccessoryPlacement placement, {
  super.key,
}) extends StatefulWidget {
  @override
  State<MiniPlayer> createState() => _MiniPlayerState();
}

class _MiniPlayerState extends State<MiniPlayer> {
  bool playing = false;

  @override
  Widget build(BuildContext context) {
    final regular = widget.placement == IOSTabAccessoryPlacement.regular;
    final styled = regular && _isIOS18(context);
    final dark = styled && Theme.brightnessOf(context) == Brightness.dark;
    final scheme = styled ? Theme.colorSchemeOf(context) : null;
    final surface = dark ? const Color(0xFF201E21) : Colors.white;

    const radius = BorderRadius.all(Radius.circular(16));

    final player = Container(
      padding: styled
          ? const .only(left: 8, right: 4)
          : const .only(left: 15, right: 5),
      decoration: styled
          ? BoxDecoration(
              color: surface,
              borderRadius: radius,
              border: dark
                  ? Border.all(color: const Color(0x12FFFFFF), width: 0.5)
                  : null,
            )
          : null,

      child: Row(
        children: [
          Container(
            height: styled ? 40 : 30,
            width: styled ? 40 : 30,
            decoration: BoxDecoration(
              borderRadius: .all(.circular(styled ? 6 : 5)),
              image: const DecorationImage(
                image: AssetImage('assets/music-cover.jpg'),
                fit: .cover,
              ),
            ),
          ),

          SizedBox(width: styled ? 8 : 10),

          Expanded(
            child: Text(
              '${playing ? 'Now' : 'Not'} Playing',
              style: styled
                  ? TextStyle(
                      color: scheme?.onSurface,
                      fontSize: 14,
                      fontWeight: .w600,
                    )
                  : const TextStyle(fontWeight: .bold),
            ),
          ),

          IconButton(
            onPressed: () {
              setState(() => playing = !playing);
            },
            ios: IOSButtonStyle(
              appearance: .plain,
              controlSize: .mini,
              symbolSize: styled ? 22 : 18,
            ),
            icon: Icon.adaptive(
              sfSymbol: playing ? SFSymbols.stopFill : SFSymbols.playFill,
              material: Icons.play_arrow,
            ),
          ),

          if (styled) const SizedBox(width: 7),

          if (regular)
            IconButton(
              onPressed: null,
              ios: IOSButtonStyle(
                appearance: .plain,
                controlSize: .mini,
                symbolSize: styled ? 21 : 18,
              ),
              icon: const Icon.adaptive(
                sfSymbol: SFSymbols.forwardFill,
                material: Icons.forward,
              ),
            ),
        ],
      ),
    );

    if (!styled) return player;

    // Paint the card over the shadow so the surface stays opaque and bright.
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 2, 12, 6),
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: dark ? const Color(0xA6000000) : const Color(0x8C000000),
            offset: dark ? const Offset(0, 5) : const Offset(0, 7),
            blurRadius: 24,
          ),
        ],
      ),

      child: player,
    );
  }
}

bool _isIOS18(BuildContext context) {
  for (
    Element? ancestor = context as Element;
    ancestor != null;
    ancestor = ancestor.parent
  ) {
    if (ancestor is NativeControlRootElement) {
      final host = ancestor.measurementContext;
      return host?.platform == 1 && host?.osMajorVersion == 18;
    }
  }
  return false;
}
