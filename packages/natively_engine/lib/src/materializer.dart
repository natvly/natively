// Native materialisation boundary for Natively engine.
//
// Conforms to docs/NODE_MODEL.md, docs/PERFORMANCE_ARCHITECTURE.md,
// docs/MODULE_BOUNDARIES.md, and ARCHITECTURE.md.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_native_model/natively_native_model.dart';

/// Result of a native tree materialisation pass.
///
/// Bundles the platform-neutral desired [NativeTreeSnapshot] with an optional
/// [NativeChangeSet] describing localized mutations relative to the previous frame.
class NativeMaterializationResult {
  const NativeMaterializationResult({
    required this.snapshot,
    this.changeSet = NativeChangeSet.full,
  });

  /// The resulting platform-neutral native tree snapshot.
  final NativeTreeSnapshot snapshot;

  /// Precise change information describing what changed relative to previous state.
  /// Defaults to [NativeChangeSet.full] indicating that a full-tree diff is required.
  final NativeChangeSet changeSet;
}

/// Contract for materialising declarative framework and layout state into
/// a platform-neutral [NativeTreeSnapshot].
///
/// Native materialisation turns resolved framework Elements and layout geometry
/// into desired logical native state.
///
/// Invariants:
/// - Must NOT depend on concrete widget classes or UIKit/Android host types.
/// - Must produce platform-neutral desired state, NOT mutations directly.
abstract interface class NativeTreeMaterializer {
  /// Materialises the complete native logical tree snapshot from the given [rootElement].
  NativeTreeSnapshot materialise(Element rootElement);

  /// Incrementally materialises the next snapshot from [rootElement] given
  /// the [previous] snapshot.
  ///
  /// Implementations can override this to perform work proportional to dirty elements
  /// and return a precise [NativeChangeSet].
  NativeMaterializationResult materialiseIncremental({
    required Element rootElement,
    required NativeTreeSnapshot previous,
  });
}

/// A materializer that delegates to one or more callbacks.
///
/// Useful for testing and custom materialisation strategies without coupling
/// the engine to concrete widget classes.
class DelegateNativeTreeMaterializer implements NativeTreeMaterializer {
  const DelegateNativeTreeMaterializer(
    this._materialise, {
    this._materialiseIncremental,
  });

  final NativeTreeSnapshot Function(Element rootElement) _materialise;
  final NativeMaterializationResult Function(
    Element rootElement,
    NativeTreeSnapshot previous,
  )?
  _materialiseIncremental;

  @override
  NativeTreeSnapshot materialise(Element rootElement) =>
      _materialise(rootElement);

  @override
  NativeMaterializationResult materialiseIncremental({
    required Element rootElement,
    required NativeTreeSnapshot previous,
  }) {
    if (_materialiseIncremental != null) {
      return _materialiseIncremental(rootElement, previous);
    }
    return NativeMaterializationResult(
      snapshot: materialise(rootElement),
      changeSet: NativeChangeSet.full,
    );
  }
}
