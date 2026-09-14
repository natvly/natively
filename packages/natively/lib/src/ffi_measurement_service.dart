import 'package:natively_ffi/natively_ffi.dart';
import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_layout/natively_layout.dart';

/// Production measurement service connecting Natively layout with platform host text measurement.
///
/// Implements [IntrinsicMeasurementService]. Conforms to ADR-0012, docs/LAYOUT.md, and docs/MODULE_BOUNDARIES.md.
/// Delegates binary framing and ABI calls to [FfiMeasurementTransport] without directly importing `dart:ffi`.
class FfiMeasurementService implements IntrinsicMeasurementService {
  FfiMeasurementService({
    required NativelyFfiBindings bindings,
    FfiMeasurementTransport? transport,
  }) : transport = transport ?? FfiMeasurementTransport(bindings: bindings);

  /// The active FFI measurement transport.
  final FfiMeasurementTransport transport;

  /// Number of host FFI crossings made for measurement.
  int get nativeCrossingCount => transport.nativeCrossingCount;

  /// Total number of leaves measured across the host boundary.
  int get measuredLeafCount => transport.measuredLeafCount;

  /// Resets instrumentation counters.
  void resetMetrics() => transport.resetMetrics();

  @override
  MeasurementResult measure(MeasurementRequest request) {
    return measureBatch([request]).first;
  }

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) {
    if (requests.isEmpty) return const [];

    final nativeRequests = requests.map((req) {
      return NativeMeasurementRequest(
        content: req.content,
        fontSize: req.fontSize,
        fontWeight: req.fontWeight?.value ?? 0,
        fontStyle: req.fontStyle == FontStyle.italic ? 1 : 0,
        fontFamily: req.fontFamily ?? '',
        maxWidth: req.maxWidth.isFinite ? req.maxWidth : -1.0,
        maxHeight: req.maxHeight.isFinite ? req.maxHeight : -1.0,
        maxLines: req.maxLines ?? -1,
        textScaleFactor: req.textScaleFactor,
      );
    }).toList();

    final results = transport.measureBatch(nativeRequests);

    return results.map((r) {
      return MeasurementResult(
        size: Size(r.width, r.height),
        baseline: r.baseline,
      );
    }).toList();
  }
}
