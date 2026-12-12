import 'package:natively/natively.dart';

import 'session.dart';
import 'theme.dart';
import 'ui.dart';

class Overview extends StatefulWidget {
  const Overview({super.key, required this.session, required this.onSignOut});

  final DemoSession session;
  final void Function() onSignOut;

  @override
  State<Overview> createState() => _OverviewState();
}

class _OverviewState extends State<Overview> {
  DemoSession get _session => widget.session;
  int _tab = 0;

  void _browse() => Navigator.goPath(context, '/workspace/supplier');

  void _track() => Navigator.goPath(context, '/workspace/tracking');

  void _notifications() =>
      Navigator.goPath(context, '/workspace/notifications');

  Future<void> _payout() async {
    final added = await Navigator.pushPath<bool>(context, '/workspace/payouts');
    if (added == true && mounted) _session.addPayout();
  }

  Future<void> _follow() async {
    final followed = await Navigator.pushPath<bool>(
      context,
      '/workspace/producers',
    );
    if (followed == true && mounted) _session.followProducers();
  }

  @override
  Widget build(BuildContext context) {
    final palette = FreshPalette.of(context);
    return Scaffold(
      backgroundColor: palette.paper,

      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (index) => setState(() => _tab = index),
        backgroundColor: palette.panel,
        height: 64,
        indicatorColor: palette.mint,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        ios: const IOSNavigationBarOptions(
          minimizeBehavior: IOSTabBarMinimizeBehavior.never,
        ),

        destinations: [
          NavigationDestination(icon: Glyph.home.tabIcon, label: 'Overview'),

          NavigationDestination(icon: Glyph.box.tabIcon, label: 'Inventory'),

          NavigationDestination(icon: Glyph.truck.tabIcon, label: 'Shipments'),

          NavigationDestination(icon: Glyph.account.tabIcon, label: 'Account'),
        ],
      ),

      body: ListenableBuilder(
        listenable: _session,
        builder: (context, _) {
          return SingleChildScrollView(
            key: ValueKey((_tab, _session.hasPipeline)),
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),

            child: SafeArea(
              bottom: false,

              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,

                children: [
                  _Greeting(
                    active: _session.workspace == Workspace.activeBusiness,
                    onNotifications: _notifications,
                  ),

                  const SizedBox(height: 23),

                  if (_tab == 0)
                    AdaptiveColumns(
                      primary: _session.hasPipeline
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              spacing: 14,

                              children: [
                                _ReadyCard(onBrowse: _browse),

                                _PayoutBanner(
                                  session: _session,
                                  onPressed: _payout,
                                ),
                              ],
                            )
                          : _SetupCard(
                              session: _session,
                              onPayout: _payout,
                              onFollow: _follow,
                            ),

                      secondary: _Pipeline(
                        session: _session,
                        onBrowse: _browse,
                      ),
                    )
                  else
                    _WorkspaceTab(
                      index: _tab,
                      session: _session,
                      onBrowse: _browse,
                      onTrack: _track,
                      onPayout: _payout,
                      onSignOut: widget.onSignOut,
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Greeting extends StatelessWidget {
  const _Greeting({required this.active, required this.onNotifications});

  final bool active;
  final void Function() onNotifications;

  @override
  Widget build(BuildContext context) {
    final palette = FreshPalette.of(context);
    return Row(
      children: [
        CircleBadge(
          size: 48,
          fill: palette.mint,
          outline: palette.line,

          child: Text(
            'TO',
            style: type(19, color: palette.teal, weight: FontWeight.w700),
          ),
        ),

        const SizedBox(width: 12),

        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              Text(
                active ? 'Good Morning!' : 'Welcome to FreshLine',
                style: type(14, color: palette.muted),
              ),

              const SizedBox(height: 2),

              Text(
                'Timilehin Oladapo',
                style: type(20, weight: FontWeight.w700),
              ),
            ],
          ),
        ),

        RoundAction(
          Glyph.bell,
          label: 'Notifications',
          onPressed: onNotifications,
        ),
      ],
    );
  }
}

class _ReadyCard extends StatelessWidget {
  const _ReadyCard({required this.onBrowse});

  final void Function() onBrowse;

  @override
  Widget build(BuildContext context) {
    return ForestPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,

            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: FreshPalette.brandControl,
                  border: Border.all(color: FreshPalette.darkLine),
                  borderRadius: BorderRadius.circular(20),
                ),

                child: Row(
                  children: [
                    Glyph.truck.icon(size: 15, color: FreshPalette.leaf),

                    const SizedBox(width: 5),

                    Text(
                      'READY TO MOVE',
                      style: type(
                        11,
                        color: FreshPalette.onBrand,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),

              Text(
                'Within 30 km of you',
                style: type(12, color: FreshPalette.onForest),
              ),
            ],
          ),

          const SizedBox(height: 9),

          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '1,240',
                  style: type(
                    46,
                    color: FreshPalette.onBrand,
                    weight: FontWeight.w700,
                  ),
                ),
                TextSpan(
                  text: ' kg',
                  style: type(
                    24,
                    color: FreshPalette.onBrand,
                    weight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 4),

          Text(
            'Tomatoes available from 18 producers nearby',
            style: type(14, color: FreshPalette.onForest),
          ),

          const SizedBox(height: 15),

          const Rule(color: FreshPalette.darkLine),

          const SizedBox(height: 12),

          AdaptiveColumns(
            breakpoint: 300,
            spacing: 12,

            primary: const Row(
              children: [
                Expanded(child: _QuickStat('Avg price', '₦620/kg', dark: true)),

                Expanded(child: _QuickStat('Top grade', 'A · 92%', dark: true)),
              ],
            ),

            secondary: ActionPill(
              'View suppliers',
              onPressed: onBrowse,
              fill: FreshPalette.leaf,
              color: FreshPalette.forest,
              glyph: Glyph.northeast,
              fontSize: 14,
              height: 44,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickStat extends StatelessWidget {
  const _QuickStat(this.label, this.value, {this.dark = false});

  final String label;
  final String value;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final palette = FreshPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        Text(
          label,
          style: type(12, color: dark ? FreshPalette.onForest : palette.muted),
        ),

        const SizedBox(height: 4),

        Text(
          value,
          style: type(
            16,
            color: dark ? FreshPalette.onBrand : palette.ink,
            weight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _PayoutBanner extends StatelessWidget {
  const _PayoutBanner({required this.session, required this.onPressed});

  final DemoSession session;
  final void Function() onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = FreshPalette.of(context);
    final active = session.workspace == Workspace.activeBusiness;
    final booked = session.shipment == ShipmentStatus.booked;
    return Panel(
      fill: palette.mint,
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),

      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: palette.paper,
              borderRadius: BorderRadius.circular(12),
            ),

            child: Glyph.money.icon(color: palette.teal),
          ),

          const SizedBox(width: 11),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  active
                      ? '₦2.1M pending payout'
                      : booked
                      ? '$shipmentTotal held in escrow'
                      : 'Escrow released',
                  style: type(18, weight: FontWeight.w600),
                ),

                const SizedBox(height: 2),

                Text(
                  active
                      ? '₦620k releases today · 9 lots in escrow'
                      : booked
                      ? 'Releases after delivery is confirmed'
                      : '$shipmentTotal released to the supplier',
                  style: type(12, color: palette.muted),
                ),
              ],
            ),
          ),

          SizedBox.square(
            dimension: 48,

            child: IconButton(
              tooltip: 'View payouts',
              onPressed: onPressed,
              ios: const IOSButtonStyle(appearance: IOSButtonAppearance.plain),

              icon: Glyph.next.icon(size: 15, color: palette.muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _SetupCard extends StatelessWidget {
  const _SetupCard({
    required this.session,
    required this.onPayout,
    required this.onFollow,
  });

  final DemoSession session;
  final void Function() onPayout;
  final void Function() onFollow;

  @override
  Widget build(BuildContext context) {
    final completed =
        1 + (session.payoutAdded ? 1 : 0) + (session.followsProducers ? 1 : 0);
    return ForestPanel(
      radius: 17,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          Text(
            'Finish setting up',
            style: type(
              20,
              color: FreshPalette.onBrand,
              weight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 7),

          Text(
            '$completed of 3 done',
            style: type(13, color: FreshPalette.onForest),
          ),

          const SizedBox(height: 15),

          Row(
            spacing: 6,

            children: [
              for (var segment = 0; segment < 3; segment++)
                Expanded(
                  child: Container(
                    height: 6,
                    decoration: BoxDecoration(
                      color: segment < completed
                          ? FreshPalette.leaf
                          : FreshPalette.darkLine,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                ),
            ],
          ),

          const _SetupRow('Business profile added', complete: true),

          const Rule(color: FreshPalette.darkLine),

          _SetupRow(
            'Add your payout account',
            complete: session.payoutAdded,
            onPressed: onPayout,
          ),

          const Rule(color: FreshPalette.darkLine),

          _SetupRow(
            'Follow 3 producers near you',
            complete: session.followsProducers,
            onPressed: onFollow,
          ),
        ],
      ),
    );
  }
}

class _SetupRow extends StatelessWidget {
  const _SetupRow(this.label, {required this.complete, this.onPressed});

  final String label;
  final bool complete;
  final void Function()? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 49 * MediaQuery.textScaleFactorOf(context).clamp(1.0, 1.5),

      child: Row(
        children: [
          CircleBadge(
            size: 18,
            fill: FreshPalette.forest,
            outline: complete ? FreshPalette.leaf : FreshPalette.darkLine,

            child: Glyph.check.icon(
              size: 12,
              color: complete ? FreshPalette.leaf : const Color(0x00000000),
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Stack(
              alignment: Alignment.centerRight,

              children: [
                SizedBox(
                  width: double.infinity,

                  child: TextButton(
                    onPressed: complete ? null : onPressed,
                    style: TextButton.styleFrom(
                      foregroundColor: FreshPalette.onBrand,
                      disabledForegroundColor: FreshPalette.onForest,
                      alignment: Alignment.centerLeft,
                      padding: EdgeInsets.only(right: complete ? 0 : 22),
                    ),

                    child: Text(
                      label,
                      style: type(
                        15,
                        color: complete
                            ? FreshPalette.onForest
                            : FreshPalette.onBrand,
                      ),
                    ),
                  ),
                ),

                if (!complete)
                  Glyph.next.icon(size: 14, color: FreshPalette.leaf),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Pipeline extends StatelessWidget {
  const _Pipeline({required this.session, required this.onBrowse});

  final DemoSession session;
  final void Function() onBrowse;

  @override
  Widget build(BuildContext context) {
    final palette = FreshPalette.of(context);
    final active = session.workspace == Workspace.activeBusiness;
    final booked = session.shipment != null;
    final delivered = session.shipment == ShipmentStatus.delivered;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,

      children: [
        Row(
          spacing: 12,

          children: [
            Expanded(
              child: Text(
                'This week’s pipeline',
                style: type(19, weight: FontWeight.w700),
              ),
            ),

            if (session.hasPipeline)
              Text(
                '${active ? (booked ? '3,180' : '2,860') : '320'} kg committed',
                style: type(13, color: palette.muted),
              ),
          ],
        ),

        const SizedBox(height: 12),

        if (!session.hasPipeline)
          Panel(
            padding: const EdgeInsets.symmetric(vertical: 38, horizontal: 20),

            child: Column(
              children: [
                CircleBadge(
                  size: 70,
                  fill: palette.frost,
                  child: Glyph.basket.icon(size: 30, color: palette.teal),
                ),

                const SizedBox(height: 16),

                Text(
                  'No lots sourced yet',
                  style: type(20, weight: FontWeight.w700),
                ),

                const SizedBox(height: 8),

                Text(
                  'Once you source your first lot, you’ll track it moving from farm to buyer right here.',
                  textAlign: TextAlign.center,
                  style: type(14, color: palette.muted),
                ),

                const SizedBox(height: 18),

                ActionPill(
                  'Browse nearby lots',
                  onPressed: onBrowse,
                  fill: FreshPalette.actionGreen,
                  glyph: Glyph.northeast,
                  stretch: false,
                  height: 48,
                ),
              ],
            ),
          )
        else
          Stack(
            children: [
              Positioned(
                top: 27,
                left: 41,
                right: 41,

                child: Rule(color: palette.line),
              ),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,

                children: [
                  _PipelineStop('Sourced', active ? '480' : '0', Glyph.basket),

                  _PipelineStop(
                    'In transit',
                    active
                        ? (booked && !delivered ? '1,500' : '1,180')
                        : delivered
                        ? '0'
                        : '320',
                    Glyph.truck,
                  ),

                  _PipelineStop('In store', active ? '340' : '0', Glyph.store),

                  _PipelineStop(
                    'Delivered',
                    active
                        ? (delivered ? '1,180' : '860')
                        : delivered
                        ? '320'
                        : '0',
                    Glyph.check,
                    complete: true,
                  ),
                ],
              ),
            ],
          ),
      ],
    );
  }
}

class _PipelineStop extends StatelessWidget {
  const _PipelineStop(
    this.label,
    this.kilograms,
    this.glyph, {
    this.complete = false,
  });

  final String label;
  final String kilograms;
  final Glyph glyph;
  final bool complete;

  @override
  Widget build(BuildContext context) {
    final palette = FreshPalette.of(context);
    return Column(
      children: [
        CircleBadge(
          size: 54,
          fill: complete ? palette.teal : palette.frost,
          outline: palette.teal,

          child: glyph.icon(
            size: 23,
            color: complete ? FreshPalette.onBrand : palette.teal,
          ),
        ),

        const SizedBox(height: 7),

        Text('$kilograms kg', style: type(16, weight: FontWeight.w700)),

        const SizedBox(height: 2),

        Text(label, style: type(12, color: palette.muted)),
      ],
    );
  }
}

class _WorkspaceTab extends StatelessWidget {
  const _WorkspaceTab({
    required this.index,
    required this.session,
    required this.onBrowse,
    required this.onTrack,
    required this.onPayout,
    required this.onSignOut,
  });

  final int index;
  final DemoSession session;
  final void Function() onBrowse;
  final void Function() onTrack;
  final void Function() onPayout;
  final void Function() onSignOut;

  @override
  Widget build(BuildContext context) {
    final palette = FreshPalette.of(context);
    final (title, detail) = switch (index) {
      1 => (
        'Inventory',
        session.shipment == null
            ? 'Nearby lots are available from $supplierName.'
            : 'LOT-4471 · 320 kg tomatoes from $supplierName',
      ),
      2 => (
        'Shipments',
        switch (session.shipment) {
          null => 'Book a shipment from a nearby producer to track it here.',
          ShipmentStatus.booked => '$shipmentId · Driver assigning within 2h',
          ShipmentStatus.delivered =>
            '$shipmentId · Delivered · Escrow released',
        },
      ),
      _ => (
        'Account',
        session.workspace == Workspace.activeBusiness
            ? 'Active workspace · Timilehin Oladapo'
            : 'New workspace · Timilehin Oladapo',
      ),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,

      children: [
        Text(title, style: type(29, weight: FontWeight.w700)),

        const SizedBox(height: 15),

        Panel(child: Text(detail, style: type(16))),

        const SizedBox(height: 15),

        if (index == 1 || (index == 2 && session.shipment == null))
          ActionPill(
            'Browse nearby lots',
            onPressed: onBrowse,
            glyph: Glyph.northeast,
          ),

        if (index == 2 && session.shipment != null)
          ActionPill(
            'Track shipment',
            onPressed: onTrack,
            glyph: Glyph.northeast,
          ),

        if (index == 3) ...[
          ActionPill('View payout account', onPressed: onPayout),

          const SizedBox(height: 10),

          ActionPill(
            'Sign out',
            onPressed: onSignOut,
            fill: palette.mint,
            color: FreshPalette.forest,
          ),
        ],
      ],
    );
  }
}

class WorkspaceNotifications extends StatelessWidget {
  const WorkspaceNotifications({super.key, required this.session});

  final DemoSession session;

  @override
  Widget build(BuildContext context) {
    return PageFrame(
      title: 'Notifications',

      child: Panel(
        child: Text(
          session.shipment != null
              ? '$shipmentId was booked with $supplierName.'
              : session.workspace == Workspace.activeBusiness
              ? 'Your next payout of ₦620k is scheduled for today.'
              : 'You’re all caught up.',
          style: type(16),
        ),
      ),
    );
  }
}

class WorkspacePayouts extends StatelessWidget {
  const WorkspacePayouts({super.key, required this.session});

  final DemoSession session;

  @override
  Widget build(BuildContext context) {
    return PageFrame(
      title: 'Payouts',

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          Panel(
            child: Text(
              session.workspace == Workspace.activeBusiness
                  ? '₦2.1M pending payout\n₦620k releases today · 9 lots in escrow'
                  : session.payoutAdded
                  ? 'Demo payout account is connected.'
                  : 'Connect a demo payout account to finish setup.',
              style: type(16),
            ),
          ),

          if (!session.payoutAdded) ...[
            const SizedBox(height: 16),

            ActionPill(
              'Connect demo account',
              onPressed: () => Navigator.pop(context, true),
            ),
          ],
        ],
      ),
    );
  }
}

class WorkspaceProducers extends StatelessWidget {
  const WorkspaceProducers({super.key});

  @override
  Widget build(BuildContext context) {
    return PageFrame(
      title: 'Nearby producers',

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          Panel(
            child: Text(
              'Adeyemi Family Farms · 18.9 km\nObasanjo Growers · 22 km\nGreenfield Cooperative · 28 km',
              style: type(16),
            ),
          ),

          const SizedBox(height: 16),

          ActionPill(
            'Follow 3 producers',
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );
  }
}
