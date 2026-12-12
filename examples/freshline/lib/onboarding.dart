import 'dart:async';
import 'dart:math' as math;

import 'package:natively/natively.dart';

import 'session.dart';
import 'theme.dart';
import 'ui.dart';

class FreshLineLaunch extends StatefulWidget {
  const FreshLineLaunch({super.key});

  @override
  State<FreshLineLaunch> createState() => _FreshLineLaunchState();
}

class _FreshLineLaunchState extends State<FreshLineLaunch> {
  late final Timer _splashTimer;
  bool _showSplash = true;

  @override
  void initState() {
    super.initState();
    _splashTimer = Timer(const Duration(milliseconds: 2400), () {
      setState(() => _showSplash = false);
    });
  }

  @override
  void dispose() {
    _splashTimer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _showSplash ? const _Splash() : const Introduction(Intro.source);
  }
}

class _Wordmark extends StatelessWidget {
  const _Wordmark({this.large = false});

  final bool large;

  @override
  Widget build(BuildContext context) {
    final palette = FreshPalette.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,

      children: [
        Image.asset(
          'assets/leaf.png',
          width: large ? 30 : 20,
          height: large ? 42 : 28,
          excludeFromSemantics: true,
        ),

        SizedBox(width: large ? 12 : 10),

        Text(
          'FreshLine',
          style: type(
            large ? 36 : 19,
            color: large ? FreshPalette.onBrand : palette.ink,
            weight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FreshPalette.forest,

      body: Stack(
        fit: StackFit.expand,

        children: [
          Image.asset(
            'assets/market-splash.jpg',
            fit: BoxFit.cover,
            excludeFromSemantics: true,
          ),

          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: FreshPalette.photoTint,
              ),
            ),
          ),

          const Align(
            alignment: Alignment(0, -.03),

            child: _Wordmark(large: true),
          ),

          SafeArea(
            top: false,

            child: Align(
              alignment: Alignment.bottomCenter,

              child: Padding(
                padding: const EdgeInsets.only(bottom: 16),

                child: Text(
                  'Farm produce, moving on time.',
                  style: type(15, color: FreshPalette.onBrand),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum Intro {
  source(
    'See what’s ready\nto move today',
    'Live lots from verified producers near you — graded and priced before you commit.',
    'farm-field.jpg',
    'A farmer holding a crate of vegetables beside rows of crops',
    ('Adeyemi Farms', Glyph.sprout),
    ('Grade A', Glyph.verified),
    [
      ('1,240 kg', Glyph.basket),
      ('30 km', Glyph.pin),
      ('₦610/kg', Glyph.money),
    ],
  ),
  move(
    'Move it before\nit wilts',
    'Book a cold van, watch the route live, and know the moment it reaches the store.',
    'cold-van.jpg',
    'Crates of fresh produce on a pickup truck',
    ('SHP-0912 · Cold van', Glyph.sprout),
    ('In transit', Glyph.truck),
    [('5.8°C', Glyph.truck), ('4h 20m', Glyph.time), ('25 km away', Glyph.pin)],
  ),
  pay(
    'Get paid when\nit lands',
    'Funds sit in escrow until delivery is confirmed. Nobody chases anybody.',
    'payment-terminal.jpg',
    'A phone tapping a green payment terminal',
    ('Escrow · PAY-2291', Glyph.escrow),
    ('Released', Glyph.money),
    [('Escrow', Glyph.escrow), ('₦195,200', Glyph.money), ('24h', Glyph.time)],
  );

  const Intro(
    this.title,
    this.description,
    this.asset,
    this.imageLabel,
    this.tag,
    this.status,
    this.metrics,
  );

  final String title;
  final String description;
  final String asset;
  final String imageLabel;
  final (String, Glyph) tag;
  final (String, Glyph) status;
  final List<(String, Glyph)> metrics;
}

class Introduction extends StatelessWidget {
  const Introduction(this.page, {super.key});

  final Intro page;

  @override
  Widget build(BuildContext context) {
    final palette = FreshPalette.of(context);
    final last = page == Intro.pay;
    return Scaffold(
      backgroundColor: palette.frost,

      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: palette.introGradient,
            stops: [0, 0.60, 0.93],
          ),
        ),

        child: LayoutBuilder(
          builder: (context, constraints) {
            final insets = MediaQuery.paddingOf(context);
            final width = constraints.maxWidth - insets.horizontal;
            final height = constraints.maxHeight - insets.vertical;
            final wide =
                width >=
                690 * MediaQuery.textScaleFactorOf(context).clamp(1.0, 1.5);
            final imageWidth = wide ? width * .55 : width;
            final imageHeight = math.min(
              imageWidth * (last ? .79 : .85),
              (height *
                      (wide
                          ? .68
                          : last
                          ? .386
                          : .45))
                  .clamp(190.0, wide ? 490.0 : 370.0),
            );

            return SingleChildScrollView(
              primary: false,
              padding:
                  insets +
                  EdgeInsets.fromLTRB(
                    wide ? 32 : 18,
                    0,
                    wide ? 32 : 18,
                    12,
                  ),

              child: Column(
                mainAxisSize: MainAxisSize.min,

                children: [
                  const SizedBox(
                    height: 65,

                    child: Align(
                      alignment: Alignment(0, .23),

                      child: _Wordmark(),
                    ),
                  ),

                  SizedBox(height: wide ? 12 : 15),

                  AdaptiveColumns(
                    breakpoint: 620,
                    spacing: last ? 15 : 21,

                    primary: _IntroArt(page, imageHeight: imageHeight),

                    secondary: _IntroCopy(page, width: width),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _IntroCopy extends StatelessWidget {
  const _IntroCopy(this.page, {required this.width});

  final Intro page;
  final double width;

  void _signIn(BuildContext context, String method) {
    final path = switch (page) {
      Intro.source => '/sign-in',
      Intro.move => '/move/sign-in',
      Intro.pay => '/move/pay/sign-in',
    };
    Navigator.goPath(
      context,
      Uri(path: path, queryParameters: {'method': method}).toString(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = FreshPalette.of(context);
    final last = page == Intro.pay;

    return Column(
      mainAxisSize: MainAxisSize.min,

      children: [
        Text(
          page.title,
          textAlign: TextAlign.center,
          style: type(
            width < 360 ? 32 : 38,
            weight: FontWeight.w500,
          ),
        ),

        const SizedBox(height: 12),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),

          child: Text(
            page.description,
            textAlign: TextAlign.center,
            style: type(14, color: palette.muted),
          ),
        ),

        SizedBox(height: last ? 26 : 37),

        _PageIndicator(page),

        const SizedBox(height: 21),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 25),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,

            children: [
              if (last) ...[
                ActionPill(
                  'Continue with Email',
                  onPressed: () => _signIn(context, 'Email'),
                  height: 56,
                ),

                const SizedBox(height: 10),

                ActionPill(
                  'Continue with Google',
                  onPressed: () => _signIn(context, 'Google'),
                  fill: palette.panel,
                  color: palette.ink,
                  outline: palette.line,
                  height: 56,
                ),
              ] else
                ActionPill(
                  'Continue',
                  onPressed: () => Navigator.goPath(
                    context,
                    page == Intro.source ? '/move' : '/move/pay',
                  ),
                  glyph: Glyph.forward,
                  height: 56,
                ),

              Row(
                mainAxisAlignment: MainAxisAlignment.center,

                children: [
                  Text(
                    'Already have an account?',
                    style: type(13, color: palette.muted),
                  ),

                  SizedBox(
                    height: 36,

                    child: TextButton(
                      onPressed: () => _signIn(context, 'Sign in'),
                      style: TextButton.styleFrom(
                        foregroundColor: palette.teal,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                        ),
                      ),

                      child: Text(
                        'Sign in',
                        style: type(13, color: palette.teal),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _IntroArt extends StatelessWidget {
  const _IntroArt(this.page, {required this.imageHeight});

  final Intro page;
  final double imageHeight;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: imageHeight + 46,

      child: Stack(
        alignment: Alignment.topCenter,

        children: [
          Positioned(
            top: 29,
            left: 0,
            right: 0,
            height: imageHeight,

            child: ClipRRect(
              borderRadius: BorderRadius.circular(26),

              child: Image.asset(
                'assets/${page.asset}',
                fit: BoxFit.cover,
                alignment: page == Intro.source
                    ? const Alignment(.42, 0)
                    : Alignment.center,
                semanticLabel: page.imageLabel,
              ),
            ),
          ),

          Positioned(
            top: 0,
            left: 16,
            right: 16,

            child: _BadgeRail(
              top: true,
              children: [
                _ArtBadge(page.tag),

                _ArtBadge(page.status, dark: true),
              ],
            ),
          ),

          Positioned(
            bottom: 0,

            child: _BadgeRail(
              children: [
                for (final metric in page.metrics) _ArtBadge(metric),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BadgeRail extends StatelessWidget {
  const _BadgeRail({required this.children, this.top = false});

  final List<Widget> children;
  final bool top;

  @override
  Widget build(BuildContext context) {
    final palette = FreshPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: palette.introBadgeRail,
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: palette.introBadgeRail),
      ),

      child: Row(
        mainAxisSize: top ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: top
            ? MainAxisAlignment.spaceBetween
            : MainAxisAlignment.center,
        spacing: 5,

        children: children,
      ),
    );
  }
}

class _ArtBadge extends StatelessWidget {
  const _ArtBadge(this.item, {this.dark = false});

  final (String, Glyph) item;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final palette = FreshPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
      decoration: BoxDecoration(
        color: dark ? FreshPalette.forest : palette.panel,
        borderRadius: BorderRadius.circular(25),
      ),

      child: Row(
        mainAxisSize: MainAxisSize.min,

        children: [
          item.$2.icon(
            size: 13,
            color: dark ? FreshPalette.leaf : palette.teal,
          ),

          const SizedBox(width: 5),

          Text(
            item.$1,
            style: type(
              11.5,
              color: dark ? FreshPalette.onBrand : palette.ink,
              weight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _PageIndicator extends StatelessWidget {
  const _PageIndicator(this.page);

  final Intro page;

  @override
  Widget build(BuildContext context) {
    final palette = FreshPalette.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 4,

      children: [
        for (final entry in Intro.values)
          Container(
            width: entry == page ? 24 : 8,
            height: 8,
            decoration: BoxDecoration(
              color: entry == page ? palette.teal : palette.line,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
      ],
    );
  }
}

class SignIn extends StatelessWidget {
  const SignIn(this.method, {super.key, required this.onChoose});

  final String method;
  final void Function(Workspace) onChoose;

  @override
  Widget build(BuildContext context) {
    final palette = FreshPalette.of(context);
    return PageFrame(
      title: method == 'Sign in' ? method : 'Continue with $method',
      wide: true,

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          Text(
            'Choose a demo workspace. Both use local sample data.',
            style: type(16, color: palette.muted),
          ),

          const SizedBox(height: 20),

          AdaptiveColumns(
            spacing: 10,

            primary: ActionPill(
              'Open active workspace',
              onPressed: () => onChoose(Workspace.activeBusiness),
              glyph: Glyph.forward,
            ),

            secondary: ActionPill(
              'Start a new workspace',
              onPressed: () => onChoose(Workspace.newBusiness),
              glyph: Glyph.forward,
              fill: palette.frost,
              color: palette.teal,
              outline: palette.line,
            ),
          ),
        ],
      ),
    );
  }
}
