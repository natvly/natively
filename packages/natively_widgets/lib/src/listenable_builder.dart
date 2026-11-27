import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';

/// Builds a widget, optionally reusing a prebuilt child.
typedef TransitionBuilder =
    Widget Function(BuildContext context, Widget? child);

/// Rebuilds its subtree when [listenable] notifies its listeners.
class ListenableBuilder extends StatefulWidget {
  const ListenableBuilder({
    super.key,
    required this.listenable,
    required this.builder,
    this.child,
  });

  final Listenable listenable;
  final TransitionBuilder builder;
  final Widget? child;

  @override
  State<ListenableBuilder> createState() => _ListenableBuilderState();

  Widget build(BuildContext context) => builder(context, child);
}

class _ListenableBuilderState extends State<ListenableBuilder> {
  @override
  void initState() {
    super.initState();

    widget.listenable.addListener(_onChanged);
  }

  @override
  void didUpdateWidget(ListenableBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.listenable != widget.listenable) {
      oldWidget.listenable.removeListener(_onChanged);
      widget.listenable.addListener(_onChanged);
    }
  }

  void _onChanged() => setState(() {});

  @override
  void dispose() {
    widget.listenable.removeListener(_onChanged);

    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.build(context);
}
