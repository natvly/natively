// Error types and lifecycle assertions for Natively foundation.

import 'dart:async';

/// A handled Natively failure with its original exception and stack.
///
/// Operation and context describe the failure for human diagnostics. Context
/// may include widget ancestry, destination, or native event information.
typedef FrameworkErrorDetails = ({
  Object exception,
  StackTrace stack,
  String operation,
  String? context,
});

({FutureOr<void> Function(FrameworkErrorDetails) callback, Zone zone})?
_frameworkErrorObserver;
bool _notifyingFrameworkErrorObserver = false;

/// Uses [observer] for handled Natively errors in the current isolate.
///
/// Passing null clears it. The observer runs in its registration zone. Natively
/// always prints its primary diagnostic and reports observer failures separately.
void setFrameworkErrorObserver(
  FutureOr<void> Function(FrameworkErrorDetails details)? observer,
) {
  _frameworkErrorObserver = observer == null
      ? null
      : (callback: observer, zone: Zone.current);
}

/// Reports a failure caught by a framework operation.
@pragma('vm:notify-debugger-on-exception')
void reportFrameworkError(
  String operation,
  Object error,
  StackTrace stack, {
  Zone? zone,
  String? context,
}) {
  final reportingZone = zone ?? Zone.current;
  final details = (
    exception: error,
    stack: stack,
    operation: operation,
    context: context,
  );
  _printFrameworkError(details, reportingZone);

  final observer = _frameworkErrorObserver;
  if (observer == null || _notifyingFrameworkErrorObserver) return;

  void observerFailed(Object exception, StackTrace trace) {
    _printFrameworkError((
      exception: exception,
      stack: trace,
      operation: 'framework error observer',
      context: 'While observing $operation.',
    ), reportingZone);
  }

  _notifyingFrameworkErrorObserver = true;
  try {
    observer.zone.run(() {
      final result = observer.callback(details);
      if (result is Future<void>) {
        unawaited(result.then<void>((_) {}, onError: observerFailed));
      }
    });
  } catch (exception, trace) {
    observerFailed(exception, trace);
  } finally {
    _notifyingFrameworkErrorObserver = false;
  }
}

void _printFrameworkError(FrameworkErrorDetails details, Zone zone) {
  final context = details.context;
  // A native status describes a whole batch. Lead with the app-level
  // diagnosis while keeping the original exception and stack intact.
  final contextFirst = details.operation == 'native commit' && context != null;
  final message =
      'Natively ${details.operation} failed\n'
      '${contextFirst ? '$context\n' : ''}'
      '${_diagnosticText(details.exception)}\n'
      '${context == null || contextFirst ? '' : '$context\n'}${_diagnosticText(details.stack)}';
  try {
    zone.print(message);
  } catch (_) {
    // A custom print sink must not interrupt delivery to the observer.
    Zone.root.print(message);
  }
}

String _diagnosticText(Object value) {
  try {
    return value.toString();
  } catch (_) {
    return Error.safeToString(value);
  }
}

/// An error thrown by the Natively framework when a framework invariant or
/// lifecycle contract is violated.
class FrameworkError extends Error {
  /// Creates a [FrameworkError] with the given [message].
  FrameworkError(this.message);

  /// Description of the error.
  final String message;

  @override
  String toString() => 'FrameworkError: $message';
}
