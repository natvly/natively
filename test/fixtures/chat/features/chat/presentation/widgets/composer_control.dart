import 'package:natively/natively.dart';

import '../theme/chat_colors.dart';

/// Small native symbols retain a separate, accessible 48-point control frame.
class ComposerControl extends StatelessWidget {
  const ComposerControl({
    super.key,
    required this.label,
    required this.material,
    required this.symbol,
    required this.onPressed,
    this.filled = false,
    this.imageAsset,
    this.iconSize = 22,
    this.materialIconSize,
    this.contentPadding = EdgeInsets.zero,
  });

  final String label;
  final IconData material;
  final SFSymbol symbol;
  final void Function() onPressed;
  final bool filled;
  final String? imageAsset;
  final double iconSize;
  final double? materialIconSize;
  final EdgeInsetsGeometry contentPadding;

  @override
  Widget build(BuildContext context) {
    final colors = ChatColors.of(context);
    final imageAsset = this.imageAsset;
    final visibleSize = filled ? const Size(32, 32) : const Size(48, 48);
    final foreground = filled
        ? (colors.dark ? const Color(0xFF0A0A0A) : Colors.white)
        : colors.text;

    final style = IconButton.styleFrom(
      foregroundColor: imageAsset == null ? foreground : null,
      backgroundColor: filled ? colors.composerAction : null,
      minimumSize: visibleSize,
      fixedSize: visibleSize,
      maximumSize: visibleSize,
      visualDensity: .standard,
      padding: filled ? .zero : contentPadding,
      tapTargetSize: .padded,
    );

    final ios = IOSButtonStyle(
      appearance: filled ? .filled : .plain,
      controlSize: .mini,
      symbolSize: imageAsset == null ? (filled ? 18 : iconSize) : null,
      foregroundColor: imageAsset == null ? foreground : null,
      backgroundColor: filled ? colors.composerAction : null,
      contentInsets: filled ? const .all(6) : contentPadding,
      cornerStyle: .capsule,
      visualSize: visibleSize,
      minimumTapTargetSize: const Size(48, 48),
    );

    return SizedBox.square(
      dimension: 48,

      child: filled
          ? IconButton.filled(
              tooltip: label,
              onPressed: onPressed,
              ios: ios,
              style: style,

              icon: Icon.adaptive(
                material: material,
                sfSymbol: symbol,
                size: 18,
                applyTextScaling: false,
              ),
            )
          : IconButton(
              tooltip: label,
              onPressed: onPressed,
              ios: ios,
              style: style,

              icon: imageAsset == null
                  ? Icon.adaptive(
                      material: material,
                      sfSymbol: symbol,
                      size: materialIconSize ?? iconSize,
                      applyTextScaling: false,
                    )
                  : Image.asset(
                      imageAsset,
                      scale: 3,
                      width: 20,
                      height: 20,
                      fit: .contain,
                      excludeFromSemantics: true,
                    ),
            ),
    );
  }
}
