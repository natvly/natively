import 'package:natively/natively.dart';

import 'session.dart';
import 'theme.dart';
import 'ui.dart';

class SupplierDetail extends StatelessWidget {
  const SupplierDetail({super.key, required this.alreadyBooked});

  final bool alreadyBooked;

  @override
  Widget build(BuildContext context) {
    final palette = FreshPalette.of(context);
    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            tooltip: 'About this supplier',
            onPressed: () =>
                Navigator.goPath(context, '/workspace/supplier/about'),

            icon: Glyph.more.icon(color: palette.ink),
          ),
        ],
      ),

      body: SingleChildScrollView(
        child: _SupplierContent(alreadyBooked: alreadyBooked),
      ),
    );
  }
}

class _SupplierContent extends StatelessWidget {
  const _SupplierContent({required this.alreadyBooked});

  final bool alreadyBooked;

  @override
  Widget build(BuildContext context) {
    final insets = MediaQuery.paddingOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,

      children: [
        _SupplierProfile(insets: insets),

        Padding(
          padding: EdgeInsets.fromLTRB(
            16 + insets.left,
            14,
            16 + insets.right,
            24 + insets.bottom,
          ),

          child: AdaptiveColumns(
            spacing: 14,

            primary: const Column(
              spacing: 12,

              children: [
                _SupplierStats(),

                _SupplierLot(),
              ],
            ),

            secondary: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 16,

              children: [
                const _QualityCard(),

                ActionPill(
                  alreadyBooked ? 'Lot already booked' : 'Book shipment',
                  onPressed: alreadyBooked
                      ? null
                      : () => Navigator.goPath(
                          context,
                          '/workspace/supplier/review',
                        ),
                  glyph: Glyph.forward,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SupplierProfile extends StatelessWidget {
  const _SupplierProfile({required this.insets});

  final EdgeInsets insets;

  @override
  Widget build(BuildContext context) {
    return ForestPanel(
      radius: 0,
      padding: EdgeInsets.fromLTRB(18 + insets.left, 18, 18 + insets.right, 18),

      child: Row(
        children: [
          CircleBadge(
            size: 57,
            fill: FreshPalette.brandControl,
            outline: FreshPalette.darkLine,

            child: Glyph.sprout.icon(
              size: 28,
              color: FreshPalette.leaf,
            ),
          ),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        supplierName,
                        style: type(
                          23,
                          color: FreshPalette.onBrand,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),

                    const SizedBox(width: 6),

                    Glyph.verified.icon(size: 16, color: FreshPalette.leaf),
                  ],
                ),

                const SizedBox(height: 7),

                Row(
                  children: [
                    Glyph.pin.icon(size: 15, color: FreshPalette.onBrand),

                    const SizedBox(width: 5),

                    Expanded(
                      child: Text(
                        'Ilaro, Ogun State · 18.9 km away',
                        style: type(13, color: FreshPalette.onBrand),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SupplierStats extends StatelessWidget {
  const _SupplierStats();

  @override
  Widget build(BuildContext context) {
    final palette = FreshPalette.of(context);
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 16),

      child: Row(
        children: [
          const Expanded(child: _SupplierStat('4.8', 'Rating', star: true)),

          Container(width: 1, height: 40, color: palette.line),

          const Expanded(child: _SupplierStat('128', 'Lots supplied')),

          Container(width: 1, height: 40, color: palette.line),

          const Expanded(child: _SupplierStat('1.2%', 'Reject rate')),
        ],
      ),
    );
  }
}

class _SupplierStat extends StatelessWidget {
  const _SupplierStat(this.value, this.label, {this.star = false});

  final String value;
  final String label;
  final bool star;

  @override
  Widget build(BuildContext context) {
    final palette = FreshPalette.of(context);
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,

          children: [
            if (star) ...[
              Glyph.star.icon(size: 16, color: FreshPalette.rating),

              const SizedBox(width: 4),
            ],

            Text(value, style: type(19, weight: FontWeight.w700)),
          ],
        ),

        const SizedBox(height: 3),

        Text(label, style: type(12, color: palette.muted)),
      ],
    );
  }
}

class _SupplierLot extends StatelessWidget {
  const _SupplierLot();

  @override
  Widget build(BuildContext context) {
    final palette = FreshPalette.of(context);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,

            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Text('Ready to move', style: type(14, color: palette.muted)),

                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '320',
                          style: type(32, weight: FontWeight.w700),
                        ),
                        TextSpan(
                          text: ' kg tomatoes',
                          style: type(16, weight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              Column(
                crossAxisAlignment: CrossAxisAlignment.end,

                children: [
                  Text(
                    '₦610',
                    style: type(
                      25,
                      color: palette.teal,
                      weight: FontWeight.w700,
                    ),
                  ),

                  Text('per kg', style: type(13, color: palette.muted)),
                ],
              ),
            ],
          ),

          const SizedBox(height: 12),

          const Rule(),

          const SizedBox(height: 12),

          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,

            children: [
              _LotFact(Glyph.calendar, 'Harvested', '2 days ago'),

              _LotFact(Glyph.box, 'Lot', 'LOT-4471'),

              _LotFact(Glyph.escrow, 'Grade', 'A · 92%'),
            ],
          ),
        ],
      ),
    );
  }
}

class _LotFact extends StatelessWidget {
  const _LotFact(this.glyph, this.label, this.value);

  final Glyph glyph;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = FreshPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        Row(
          children: [
            glyph.icon(size: 13, color: palette.muted),

            const SizedBox(width: 4),

            Text(label, style: type(13, color: palette.muted)),
          ],
        ),

        const SizedBox(height: 6),

        Text(value, style: type(15, weight: FontWeight.w500)),
      ],
    );
  }
}

class _QualityCard extends StatelessWidget {
  const _QualityCard();

  @override
  Widget build(BuildContext context) {
    final palette = FreshPalette.of(context);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,

            children: [
              Text(
                'Quality snapshot',
                style: type(18, weight: FontWeight.w700),
              ),

              Text(
                'Last inspection · 12 Aug',
                style: type(12, color: palette.muted),
              ),
            ],
          ),

          const SizedBox(height: 14),

          const _QualityMetric('Size uniformity', 92),

          const SizedBox(height: 14),

          const _QualityMetric('Moisture level', 78),
        ],
      ),
    );
  }
}

class _QualityMetric extends StatelessWidget {
  const _QualityMetric(this.label, this.percent);

  final String label;
  final int percent;

  @override
  Widget build(BuildContext context) {
    final palette = FreshPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,

      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,

          children: [
            Text(label, style: type(14, color: palette.muted)),

            Text(
              '$percent%',
              style: type(14, color: palette.teal, weight: FontWeight.w600),
            ),
          ],
        ),

        const SizedBox(height: 6),

        LayoutBuilder(
          builder: (context, constraints) {
            return Container(
              height: 6,
              alignment: Alignment.centerLeft,
              decoration: BoxDecoration(
                color: palette.frost,
                borderRadius: BorderRadius.circular(4),
              ),

              child: Container(
                width: constraints.maxWidth * percent / 100,
                height: 6,
                decoration: BoxDecoration(
                  color: palette.teal,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class BookingReview extends StatelessWidget {
  const BookingReview({super.key, required this.onConfirm});

  final void Function() onConfirm;

  @override
  Widget build(BuildContext context) {
    final palette = FreshPalette.of(context);
    return PageFrame(
      title: 'Review shipment',
      wide: true,

      child: AdaptiveColumns(
        primary: Panel(
          child: Text(
            '$supplierName\n320 kg tomatoes · LOT-4471\n\nProduce  ₦195,200\nCold van  ₦19,400\nTotal held in escrow  $shipmentTotal',
            style: type(16),
          ),
        ),

        secondary: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 18,

          children: [
            Text(
              'Pickup tomorrow at 05:30. Drop-off at Ikeja · Bay 4. This booking uses demo funds.',
              style: type(15, color: palette.muted),
            ),

            ActionPill(
              'Confirm booking',
              onPressed: onConfirm,
              glyph: Glyph.forward,
            ),
          ],
        ),
      ),
    );
  }
}
