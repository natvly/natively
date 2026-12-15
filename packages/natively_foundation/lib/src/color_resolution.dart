import 'color.dart';

/// Internal root-injected native color snapshot boundary (ADR-0078).
/// Implementations complete synchronously and retain no native/caller pointers.
abstract interface class ColorSnapshotService {
  int get version;

  Color resolve(int nativeNodeId, Color color);
}
