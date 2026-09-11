// Test-only fixtures for Natively lifecycle tests.
//
// These are test harness helpers only; they are not public UI widgets.

import 'package:natively_framework/natively_framework.dart';

/// Event recorder for verifying lifecycle transition ordering.
class LifecycleRecorder {
  final List<String> events = [];

  void record(String event) {
    events.add(event);
  }

  void clear() {
    events.clear();
  }
}

/// A leaf widget for testing tree construction with no children.
class TestLeafWidget extends Widget {
  const TestLeafWidget({super.key, this.value = 0});

  final int value;

  @override
  Element createElement() => TestLeafElement(this);
}

/// Element for [TestLeafWidget].
class TestLeafElement extends Element {
  TestLeafElement(super.widget);

  int get value => (widget as TestLeafWidget).value;
}

/// A container widget that hosts a single child widget.
class TestSingleChildWidget extends StatelessWidget {
  const TestSingleChildWidget({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// A multi-child host widget for testing logical multi-child reconciliation.
class TestMultiChildWidget extends Widget {
  const TestMultiChildWidget({super.key, required this.children});

  final List<Widget> children;

  @override
  Element createElement() => TestMultiChildElement(this);
}

/// Element that manages multiple children via [updateChildren].
class TestMultiChildElement extends Element {
  TestMultiChildElement(super.widget);

  List<Element> _children = [];

  List<Element> get children => _children;

  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    final multiWidget = widget as TestMultiChildWidget;
    _children = updateChildren([], multiWidget.children);
  }

  @override
  void update(covariant TestMultiChildWidget newWidget) {
    super.update(newWidget);
    _children = updateChildren(_children, newWidget.children);
  }

  @override
  void visitChildren(ElementVisitor visitor) {
    for (final child in _children) {
      visitor(child);
    }
  }
}

/// A stateful widget that logs all lifecycle events to a [LifecycleRecorder].
class LifecycleLoggingWidget extends StatefulWidget {
  const LifecycleLoggingWidget({
    super.key,
    required this.recorder,
    this.value = 0,
  });

  final LifecycleRecorder recorder;
  final int value;

  @override
  State<LifecycleLoggingWidget> createState() {
    recorder.record('createState');
    return LifecycleLoggingState();
  }
}

/// State for [LifecycleLoggingWidget] recording all lifecycle hooks.
class LifecycleLoggingState extends State<LifecycleLoggingWidget> {
  int buildCount = 0;

  @override
  void initState() {
    super.initState();
    widget.recorder.record('initState');
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    widget.recorder.record('didChangeDependencies');
  }

  @override
  void didUpdateWidget(covariant LifecycleLoggingWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    widget.recorder.record(
      'didUpdateWidget(${oldWidget.value} -> ${widget.value})',
    );
  }

  @override
  void activate() {
    super.activate();
    widget.recorder.record('activate');
  }

  @override
  void deactivate() {
    widget.recorder.record('deactivate');
    super.deactivate();
  }

  @override
  void dispose() {
    widget.recorder.record('dispose');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    buildCount++;
    widget.recorder.record('build(count=$buildCount, value=${widget.value})');
    return TestLeafWidget(value: widget.value);
  }
}
