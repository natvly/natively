// Error types and lifecycle assertions for Natively foundation.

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
