import 'package:natively_framework/natively_framework.dart';

/// Identifies either endpoint of a materialized section without counting gaps.
enum SectionRowPosition { single, first, middle, last }

/// Metadata for a single mounted slot of the existing lazy viewport.
class SectionRowScope extends InheritedWidget {
  const SectionRowScope({
    required super.key,
    required this.position,
    required this.heading,
    required super.child,
  });

  final SectionRowPosition? position;
  final bool heading;

  static SectionRowScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SectionRowScope>();

  @override
  bool updateShouldNotify(SectionRowScope oldWidget) =>
      position != oldWidget.position || heading != oldWidget.heading;
}
