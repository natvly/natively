import 'package:natively/natively.dart';

/// Representative Phase 10 visual acceptance surface exercising:
/// - MediaQuery (size, orientation, DPR, safe area insets)
/// - SafeArea
/// - Directionality (ambient LTR / RTL switching)
/// - EdgeInsetsDirectional
/// - AlignmentDirectional
/// - PositionedDirectional
class EnvironmentAcceptanceSurface extends StatefulWidget {
  const EnvironmentAcceptanceSurface({super.key});

  @override
  State<EnvironmentAcceptanceSurface> createState() =>
      _EnvironmentAcceptanceSurfaceState();
}

class _EnvironmentAcceptanceSurfaceState
    extends State<EnvironmentAcceptanceSurface> {
  bool _overrideRtl = false;

  void _toggleDirection() {
    setState(() {
      _overrideRtl = !_overrideRtl;
    });
  }

  @override
  Widget build(BuildContext context) {
    final ambientDir = Directionality.of(context);
    final effectiveDir = _overrideRtl ? TextDirection.rtl : ambientDir;

    return Directionality(
      textDirection: effectiveDir,
      child: SafeArea(
        child: Container(
          padding: const EdgeInsets.all(16.0),
          decoration: BoxDecoration(
            color: const Color(0xFFF0F4F8),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Metrics display card
              _MetricsCard(),

              const SizedBox(height: 16),

              // Directionality toggle button.
              //
              // Button currently requires finite tight constraints. Column
              // supplies a tight width but a loose main-axis height.
              SizedBox(
                height: 48,
                child: Button(
                  title: effectiveDir == TextDirection.rtl
                      ? 'Switch to LTR'
                      : 'Switch to RTL',
                  onPressed: _toggleDirection,
                ),
              ),

              const SizedBox(height: 16),

              // Directional Alignment demo
              Container(
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFFE2E8F0),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Container(
                    padding: const EdgeInsetsDirectional.only(
                      start: 16,
                      end: 8,
                    ),
                    child: const Text(
                      'AlignmentDirectional.centerStart',
                      style: TextStyle(color: Colors.black),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Directional Stack with PositionedDirectional demo
              SizedBox(
                height: 80,
                child: Stack(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFFCBD5E1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    PositionedDirectional(
                      start: 12,
                      top: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF3B82F6),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'PositionedDirectional start: 12',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetricsCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final orientation = MediaQuery.orientationOf(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final padding = MediaQuery.paddingOf(context);
    final dir = Directionality.of(context);

    final orientationStr = orientation == Orientation.landscape
        ? 'Landscape'
        : 'Portrait';
    final dirStr = dir == TextDirection.rtl ? 'RTL' : 'LTR';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        borderRadius: BorderRadius.circular(8),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A000000),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Viewport: ${size.width.toInt()}x${size.height.toInt()}',
            style: const TextStyle(color: Colors.black),
          ),
          Text(
            'Orientation: $orientationStr | DPR: ${dpr.toStringAsFixed(1)}',
            style: const TextStyle(color: Colors.black),
          ),
          Text(
            'Insets: L:${padding.left.toInt()} T:${padding.top.toInt()} R:${padding.right.toInt()} B:${padding.bottom.toInt()}',
            style: const TextStyle(color: Colors.black),
          ),
          Text(
            'Direction: $dirStr',
            style: const TextStyle(color: Colors.black),
          ),
        ],
      ),
    );
  }
}
