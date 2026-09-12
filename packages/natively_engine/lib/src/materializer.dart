// Native materialisation boundary for Natively engine.
//
// Conforms to docs/NODE_MODEL.md, docs/MODULE_BOUNDARIES.md, and ARCHITECTURE.md.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_native_model/natively_native_model.dart';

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
  /// Materialises the native logical tree snapshot from the given [rootElement].
  NativeTreeSnapshot materialise(Element rootElement);
}

/// A materializer that delegates to a callback.
///
/// Useful for testing and custom materialisation strategies without coupling
/// the engine to concrete widget classes.
class DelegateNativeTreeMaterializer implements NativeTreeMaterializer {
  const DelegateNativeTreeMaterializer(this._materialise);

  final NativeTreeSnapshot Function(Element rootElement) _materialise;

  @override
  NativeTreeSnapshot materialise(Element rootElement) =>
      _materialise(rootElement);
}
