import 'package:natively/natively.dart';

import 'session.dart';
import 'theme.dart';
import 'ui.dart';

class ShipmentConfirmation extends StatelessWidget {
  const ShipmentConfirmation({super.key, required this.session});

  final DemoSession session;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) => _ConfirmationFrame(
        delivered: session.shipment == ShipmentStatus.delivered,
      ),
    );
  }
}

class _ConfirmationFrame extends StatelessWidget {
  const _ConfirmationFrame({required this.delivered});

  final bool delivered;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FreshPalette.forest,

      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, viewport) {
            final scale = MediaQuery.textScaleFactorOf(context).clamp(1.0, 1.6);
            final wide = viewport.maxWidth - 46 >= 700 * scale;
            final top = wide
                ? 30.0
                : ((viewport.maxHeight - 480 * scale) * .4).clamp(22.0, 116.0);
            final summary = _ConfirmationSummary(delivered: delivered);
            final facts = _ShipmentFacts(dark: true, delivered: delivered);

            return SingleChildScrollView(
              primary: false,
              padding: EdgeInsets.fromLTRB(23, top, 23, 0),

              child: wide
                  ? AdaptiveColumns(
                      spacing: 28,

                      primary: summary,

                      secondary: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 14,

                        children: [
                          facts,

                          const _ConfirmationActions(),
                        ],
                      ),
                    )
                  : ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: (viewport.maxHeight - top).clamp(
                          0.0,
                          viewport.maxHeight,
                        ),
                      ),

                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 24,

                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: 26,

                            children: [
                              summary,

                              facts,
                            ],
                          ),

                          const _ConfirmationActions(),
                        ],
                      ),
                    ),
            );
          },
        ),
      ),
    );
  }
}

class _ConfirmationActions extends StatelessWidget {
  const _ConfirmationActions();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 11,

      children: [
        ActionPill(
          'Track shipment',
          onPressed: () =>
              Navigator.goPath(context, '/workspace/confirmation/tracking'),
          fill: FreshPalette.leaf,
          color: FreshPalette.forest,
          glyph: Glyph.northeast,
        ),

        ActionPill(
          'Back to overview',
          onPressed: () => Navigator.goPath(context, '/workspace'),
          fill: FreshPalette.forest,
          outline: FreshPalette.darkLine,
        ),
      ],
    );
  }
}

class _ConfirmationSummary extends StatelessWidget {
  const _ConfirmationSummary({required this.delivered});

  final bool delivered;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleBadge(
          size: 132,
          fill: FreshPalette.brandPanel,

          child: CircleBadge(
            size: 102,
            fill: FreshPalette.leaf,

            child: Glyph.check.icon(size: 48, color: FreshPalette.forest),
          ),
        ),

        const SizedBox(height: 24),

        Text(
          delivered ? 'Shipment delivered' : 'Shipment booked',
          textAlign: TextAlign.center,
          style: type(30, color: FreshPalette.onBrand, weight: FontWeight.w600),
        ),

        const SizedBox(height: 12),

        Text(
          delivered
              ? '$shipmentId is delivered. $shipmentTotal was released to $supplierName.'
              : '$shipmentId is confirmed. $shipmentTotal is held in escrow until you confirm delivery.',
          textAlign: TextAlign.center,
          style: type(15, color: FreshPalette.onForest),
        ),
      ],
    );
  }
}

class ShipmentTracking extends StatelessWidget {
  const ShipmentTracking({super.key, required this.session});

  final DemoSession session;

  @override
  Widget build(BuildContext context) {
    final palette = FreshPalette.of(context);
    return ListenableBuilder(
      listenable: session,

      builder: (context, _) {
        final delivered = session.shipment == ShipmentStatus.delivered;
        return PageFrame(
          title: 'Track shipment',
          wide: true,

          child: AdaptiveColumns(
            primary: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,

              children: [
                Text(
                  shipmentId,
                  style: type(20, color: palette.teal, weight: FontWeight.w700),
                ),

                const SizedBox(height: 6),

                Text(
                  delivered
                      ? 'Delivered · Escrow released'
                      : 'Booked · Awaiting driver assignment',
                  style: type(16, color: palette.muted),
                ),

                const SizedBox(height: 15),

                _ShipmentFacts(delivered: delivered),
              ],
            ),

            secondary: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 15,

              children: [
                Panel(
                  fill: delivered ? palette.mint : palette.panel,

                  child: Text(
                    delivered
                        ? '$shipmentTotal was released to $supplierName.'
                        : '$shipmentTotal is held in demo escrow until you confirm delivery.',
                    style: type(
                      15,
                      color: delivered ? palette.ink : palette.muted,
                    ),
                  ),
                ),

                ActionPill(
                  delivered ? 'Delivery confirmed' : 'Confirm demo delivery',
                  onPressed: delivered ? null : session.confirmDelivery,
                  glyph: Glyph.check,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ShipmentFacts extends StatelessWidget {
  const _ShipmentFacts({this.dark = false, this.delivered = false});

  final bool dark;
  final bool delivered;

  @override
  Widget build(BuildContext context) {
    final palette = FreshPalette.of(context);
    final dividerColor = dark ? FreshPalette.darkLine : palette.line;
    return Panel(
      fill: dark ? FreshPalette.brandPanel : palette.panel,
      outline: dark ? Colors.transparent : palette.line,
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 15),

      child: Column(
        children: [
          _ShipmentFact('Pickup', 'Tomorrow 05:30', Glyph.sprout, dark: dark),

          Rule(color: dividerColor),

          _ShipmentFact('Drop-off', 'Ikeja · Bay 4', Glyph.store, dark: dark),

          Rule(color: dividerColor),

          _ShipmentFact(
            'Driver',
            delivered ? 'Delivery complete' : 'Assigning · within 2h',
            Glyph.truck,
            dark: dark,
          ),
        ],
      ),
    );
  }
}

class _ShipmentFact extends StatelessWidget {
  const _ShipmentFact(this.label, this.value, this.glyph, {required this.dark});

  final String label;
  final String value;
  final Glyph glyph;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final palette = FreshPalette.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 50),

      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),

        child: Row(
          children: [
            glyph.icon(
              size: 17,
              color: dark ? FreshPalette.leaf : palette.teal,
            ),

            const SizedBox(width: 14),

            Text(
              label,
              style: type(
                14,
                color: dark ? FreshPalette.onForest : palette.muted,
              ),
            ),

            const SizedBox(width: 8),

            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.right,
                style: type(
                  14,
                  color: dark ? FreshPalette.onBrand : palette.ink,
                  weight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
