import 'dart:async';

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart' show Axis;
import 'package:natively_native_model/natively_native_model.dart';

import 'indexed_stack.dart';
import 'list_view.dart';
import 'native_control.dart';
import 'navigation/activity.dart';
import 'single_child_scroll_view.dart';

/// Starts the attached [RefreshIndicator] from an app action.
///
/// Use the same controller with one indicator at a time. To give users an
/// alternative to pulling, call [refresh] from an accessible button or menu.
class RefreshController {
  _RefreshIndicatorState? _owner;

  bool get isAttached => _owner != null;

  /// Starts refreshing, or returns the pending operation if already active.
  /// The Future completes with the original callback result or error.
  Future<void> refresh() {
    final owner = _owner;
    if (owner == null) {
      throw StateError('RefreshController has no attached indicator.');
    }
    return owner._start();
  }

  void _attach(_RefreshIndicatorState owner) {
    if (_owner != null && !identical(_owner, owner)) {
      throw StateError(
        'RefreshController can attach to only one RefreshIndicator.',
      );
    }
    _owner = owner;
  }

  void _detach(_RefreshIndicatorState owner) {
    if (identical(_owner, owner)) _owner = null;
  }
}

/// Native pull-to-refresh for one direct, ordinary vertical scroll.
///
/// [child] is a forward vertical [ListView] or [SingleChildScrollView]. The
/// platform owns the pull gesture, indicator and its appearance. The
/// indicator runs until [onRefresh] completes, even when the Future fails.
class RefreshIndicator extends StatefulWidget {
  const RefreshIndicator({
    super.key,
    required this.onRefresh,
    required this.child,
    this.controller,
  });

  final Future<void> Function() onRefresh;
  final Widget child;
  final RefreshController? controller;

  /// Whether this native host binary includes the refresh implementation.
  static bool isSupported(BuildContext context) {
    for (
      Element? element = context is Element ? context : null;
      element != null;
      element = element.parent
    ) {
      if (element is NativeControlRootElement) {
        return element.refreshIndicatorVersion == 1;
      }
      if (element is NativeControlElement) {
        return element.root.refreshIndicatorVersion == 1;
      }
    }
    return false;
  }

  @override
  State<RefreshIndicator> createState() => _RefreshIndicatorState();
}

class _RefreshIndicatorState extends State<RefreshIndicator> {
  Completer<void>? _operation;
  RefreshController? _attachedController;

  @override
  void didUpdateWidget(RefreshIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!Widget.canUpdate(oldWidget.child, widget.child)) _operation = null;
  }

  @override
  void deactivate() {
    _attachedController?._detach(this);
    _attachedController = null;
    super.deactivate();
  }

  @override
  void dispose() {
    _attachedController?._detach(this);
    _operation = null;
    super.dispose();
  }

  Future<void> _start() {
    if (_operation case final inFlight?) return inFlight.future;

    final operation = Completer<void>();
    setState(() => _operation = operation);
    Future<void>.sync(widget.onRefresh).then<void>(
      (_) {
        _settled(operation);
        operation.complete();
      },
      onError: (Object error, StackTrace stack) {
        _settled(operation);
        operation.completeError(error, stack);
      },
    );
    return operation.future;
  }

  void _settled(Completer<void> operation) {
    if (mounted && identical(_operation, operation)) {
      setState(() => _operation = null);
    }
  }

  void _nativeRefresh() {
    unawaited(
      _start().then<void>(
        (_) {},
        onError: (Object error, StackTrace stack) {
          reportFrameworkError('RefreshIndicator.onRefresh', error, stack);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.child;
    final supportedChild = switch (child) {
      SingleChildScrollView(:final scrollDirection, :final reverse) =>
        scrollDirection == Axis.vertical && !reverse,
      ListView(:final scrollDirection, :final reverse) =>
        scrollDirection == Axis.vertical && !reverse,
      _ => false,
    };
    if (!supportedChild) {
      throw UnsupportedError(
        'RefreshIndicator requires a direct, forward vertical ListView or SingleChildScrollView.',
      );
    }
    if (!RefreshIndicator.isSupported(context)) {
      throw UnsupportedError(
        'RefreshIndicator requires native capability 1. Use RefreshIndicator.isSupported(context) to select a fallback.',
      );
    }

    final controller = widget.controller;
    if (!identical(controller, _attachedController)) {
      controller?._attach(this);
      _attachedController?._detach(this);
      _attachedController = controller;
    }

    return _RefreshControl(
      key: ValueKey((child.runtimeType, child.key)),
      refreshing: _operation != null,
      onRefresh: _nativeRefresh,

      child: child,
    );
  }
}

class _RefreshControl extends NativeControl {
  const _RefreshControl({
    required super.key,
    required this.refreshing,
    required this.onRefresh,
    required super.child,
  });

  final bool refreshing;
  final VoidCallback onRefresh;

  @override
  NativeViewType get viewType => const NativeViewType('NativeRefreshIndicator');

  @override
  Map<String, NativeValue> get properties => {
    'refreshing': NativeValue.bool(refreshing),
  };

  @override
  NativeControlElement createElement() => _RefreshElement(this);
}

class _RefreshElement extends NativeControlElement {
  _RefreshElement(_RefreshControl super.widget);

  @override
  Map<String, Function> get callbacks => {'refreshRequested': _requested};

  void _requested() {
    if (!mounted) return;

    root.adoptNativeProperties(
      nativeId,
      {'refreshing': const NativeValue.bool(true)},
      () {
        if (isIndexedStackBranchVisible(this) &&
            NavigationActivity.acceptsNativeAction(this)) {
          (widget as _RefreshControl).onRefresh();
        }
      },
    );
  }
}
