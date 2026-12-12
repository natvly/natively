import 'package:natively/natively.dart';

import 'theme.dart';

TextStyle type(
  double size, {
  Color? color,
  FontWeight weight = FontWeight.w400,
}) => TextStyle(fontSize: size, fontWeight: weight, color: color);

enum Glyph {
  sprout(Icons.spa_outlined, SFSymbols.leaf),
  truck(Icons.local_shipping_outlined, SFSymbols.truckBox),
  basket(Icons.shopping_basket_outlined, SFSymbols.basket),
  store(Icons.warehouse_outlined, SFSymbols.building2),
  check(Icons.check_circle_outline, SFSymbols.checkmarkCircle),
  verified(Icons.verified_outlined, SFSymbols.checkmarkSeal),
  escrow(Icons.verified_user_outlined, SFSymbols.checkmarkShield),
  money(Icons.payments_outlined, SFSymbols.banknote),
  account(Icons.account_circle_outlined, SFSymbols.personCropCircle),
  bell(Icons.notifications_none, SFSymbols.bell),
  pin(Icons.location_on_outlined, SFSymbols.mappinCircle),
  time(Icons.schedule, SFSymbols.clock),
  box(Icons.inventory_2_outlined, SFSymbols.shippingbox),
  northeast(Icons.arrow_outward, SFSymbols.arrowUpRight),
  forward(Icons.arrow_forward, SFSymbols.arrowRight),
  next(Icons.chevron_right, SFSymbols.chevronRight),
  more(Icons.more_vert, SFSymbols.ellipsis),
  home(Icons.home_filled, SFSymbols.houseFill),
  star(Icons.star_border, SFSymbols.star),
  calendar(Icons.calendar_today_outlined, SFSymbols.calendar),
  back(Icons.arrow_back, SFSymbols.arrowLeft);

  const Glyph(this.material, this.ios);

  final IconData material;
  final SFSymbol ios;

  Icon get tabIcon => Icon.adaptive(material: material, sfSymbol: ios);

  Icon icon({double size = 20, Color? color}) {
    return Icon.adaptive(
      material: material,
      sfSymbol: ios,
      size: size,
      color: color,
    );
  }
}

class ActionPill extends StatelessWidget {
  const ActionPill(
    this.label, {
    required this.onPressed,
    this.fill,
    this.color,
    this.outline,
    this.glyph,
    this.leading = false,
    this.height = 52,
    this.fontSize = 16,
    this.stretch = true,
  });

  final String label;
  final void Function()? onPressed;
  final Color? fill;
  final Color? color;
  final Color? outline;
  final Glyph? glyph;
  final bool leading;
  final double height;
  final double fontSize;
  final bool stretch;

  @override
  Widget build(BuildContext context) {
    final palette = FreshPalette.of(context);
    final inverse = palette.brightness == Brightness.dark && fill == null;
    final background = fill ?? (inverse ? palette.teal : FreshPalette.forest);
    final foreground =
        color ?? (inverse ? FreshPalette.forest : FreshPalette.onBrand);
    return SizedBox(
      width: stretch ? double.infinity : null,
      height: height * MediaQuery.textScaleFactorOf(context).clamp(1.0, 1.5),

      child: FilledButton.icon(
        onPressed: onPressed,
        iconAlignment: leading ? IconAlignment.start : IconAlignment.end,
        ios: IOSButtonStyle(
          appearance: IOSButtonAppearance.filled,
          cornerStyle: IOSButtonCornerStyle.capsule,
          backgroundColor: background,
          foregroundColor: foreground,
          backgroundStateColors: IOSButtonStateColors(disabled: palette.frost),
          foregroundStateColors: IOSButtonStateColors(disabled: palette.muted),
          borderColor: outline,
          borderWidth: outline == null ? null : 1,
          contentInsets: const EdgeInsets.symmetric(horizontal: 14),
        ),
        style: TextButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          disabledBackgroundColor: palette.frost,
          disabledForegroundColor: palette.muted,
          textStyle: type(fontSize, color: foreground, weight: FontWeight.w500),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          side: outline == null ? null : BorderSide(color: outline!),
        ),

        icon: glyph?.icon(size: fontSize, color: foreground),
        label: Text(label),
      ),
    );
  }
}

class RoundAction extends StatelessWidget {
  const RoundAction(
    this.glyph, {
    required this.label,
    required this.onPressed,
  });

  final Glyph glyph;
  final String label;
  final void Function() onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = FreshPalette.of(context);
    return SizedBox.square(
      dimension: 48,

      child: IconButton(
        tooltip: label,
        onPressed: onPressed,
        ios: IOSButtonStyle(
          appearance: IOSButtonAppearance.filled,
          cornerStyle: IOSButtonCornerStyle.capsule,
          foregroundColor: palette.ink,
          backgroundColor: palette.panel,
          borderColor: palette.line,
          borderWidth: 1,
        ),
        style: IconButton.styleFrom(
          foregroundColor: palette.ink,
          backgroundColor: palette.panel,
          side: BorderSide(color: palette.line),
        ),

        icon: glyph.icon(size: 21, color: palette.ink),
      ),
    );
  }
}

class CircleBadge extends StatelessWidget {
  const CircleBadge({
    required this.size,
    required this.fill,
    required this.child,
    this.outline,
  });

  final double size;
  final Color fill;
  final Color? outline;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fill,
        shape: BoxShape.circle,
        border: outline == null ? null : Border.all(color: outline!),
      ),

      child: child,
    );
  }
}

class Panel extends StatelessWidget {
  const Panel({
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.fill,
    this.outline,
    this.radius = 19,
  });

  final Widget child;
  final EdgeInsets padding;
  final Color? fill;
  final Color? outline;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final palette = FreshPalette.of(context);
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: fill ?? palette.panel,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: outline ?? palette.line),
      ),

      child: child,
    );
  }
}

class ForestPanel extends StatelessWidget {
  const ForestPanel({
    required this.child,
    this.radius = 22,
    this.padding = const EdgeInsets.all(18),
  });

  final Widget child;
  final double radius;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),

      child: Container(
        color: FreshPalette.forest,

        child: Stack(
          children: [
            const Positioned(
              right: -54,
              top: -74,

              child: CircleBadge(
                size: 190,
                fill: FreshPalette.brandMotifTop,

                child: SizedBox(),
              ),
            ),

            const Positioned(
              left: -60,
              bottom: -64,

              child: CircleBadge(
                size: 148,
                fill: FreshPalette.brandMotifBottom,

                child: SizedBox(),
              ),
            ),

            Padding(padding: padding, child: child),
          ],
        ),
      ),
    );
  }
}

class Rule extends StatelessWidget {
  const Rule({this.color});

  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 1,
      color: color ?? FreshPalette.of(context).line,
    );
  }
}

class PageFrame extends StatelessWidget {
  const PageFrame({
    required this.title,
    required this.child,
    this.wide = false,
  });

  final String title;
  final Widget child;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),

      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),

        child: SafeArea(
          top: false,

          child: Align(
            alignment: Alignment.topCenter,

            child: SizedBox(
              width: wide ? 864 : 604,

              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Puts related sections next to one another only when both have room.
class AdaptiveColumns extends StatelessWidget {
  const AdaptiveColumns({
    super.key,
    required this.primary,
    required this.secondary,
    this.breakpoint = 700,
    this.spacing = 24,
  });

  final Widget primary;
  final Widget secondary;
  final double breakpoint;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScaleFactorOf(context).clamp(1.0, 1.6);
        final width = constraints.maxWidth;
        final split = width >= breakpoint * scale;
        final primaryWidth = split ? (width - spacing) / 2 : width;
        final secondaryWidth = split ? width - spacing - primaryWidth : width;

        // Keep the same child slots when a window crosses the breakpoint.
        return Flex(
          direction: split ? Axis.horizontal : Axis.vertical,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: spacing,

          children: [
            SizedBox(width: primaryWidth, child: primary),

            SizedBox(width: secondaryWidth, child: secondary),
          ],
        );
      },
    );
  }
}
