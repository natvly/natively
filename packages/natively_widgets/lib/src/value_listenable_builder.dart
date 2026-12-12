import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';

/// Builds a widget with the current value and an optional prebuilt child.
typedef ValueWidgetBuilder<T> =
    Widget Function(BuildContext context, T value, Widget? child);

/// Rebuilds its subtree with the current value of [valueListenable].
class ValueListenableBuilder<T> extends StatefulWidget {
  const ValueListenableBuilder({
    super.key,
    required this.valueListenable,
    required this.builder,
    this.child,
  });

  final ValueListenable<T> valueListenable;
  final ValueWidgetBuilder<T> builder;
  final Widget? child;

  @override
  State<ValueListenableBuilder<T>> createState() =>
      _ValueListenableBuilderState<T>();
}

class _ValueListenableBuilderState<T> extends State<ValueListenableBuilder<T>> {
  late T _value;

  @override
  void initState() {
    super.initState();

    _value = widget.valueListenable.value;
    widget.valueListenable.addListener(_valueChanged);
  }

  @override
  void didUpdateWidget(ValueListenableBuilder<T> oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.valueListenable != widget.valueListenable) {
      oldWidget.valueListenable.removeListener(_valueChanged);

      _value = widget.valueListenable.value;
      widget.valueListenable.addListener(_valueChanged);
    }
  }

  void _valueChanged() {
    setState(() {
      _value = widget.valueListenable.value;
    });
  }

  @override
  void dispose() {
    widget.valueListenable.removeListener(_valueChanged);

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.builder(context, _value, widget.child);
  }
}
