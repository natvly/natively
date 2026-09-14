// Production FFI text measurement transport for Natively.
//
// Conforms to docs/FFI_ABI.md, docs/MODULE_BOUNDARIES.md, and ADR-0012.

import 'dart:ffi';
import 'dart:typed_data';

import '../wire/measurement_decoder.dart';
import '../wire/measurement_encoder.dart';
import '../wire/measurement_protocol.dart';
import '../wire/protocol.dart';
import 'bindings.dart';

final _malloc = DynamicLibrary.process()
    .lookupFunction<
      Pointer<Uint8> Function(IntPtr),
      Pointer<Uint8> Function(int)
    >('malloc');

final _free = DynamicLibrary.process()
    .lookupFunction<Void Function(Pointer), void Function(Pointer)>('free');

/// Production FFI transport that encodes [NativeMeasurementRequest]s into the
/// binary wire format and transmits them across the C ABI via a single
/// synchronous batch call.
class FfiMeasurementTransport {
  FfiMeasurementTransport({
    required this.bindings,
    this.encoder = const NativelyMeasurementEncoder(),
    this.decoder = const NativelyMeasurementDecoder(),
  });

  /// The active C ABI bindings.
  final NativelyFfiBindings bindings;

  /// The binary request encoder.
  final NativelyMeasurementEncoder encoder;

  /// The binary response decoder.
  final NativelyMeasurementDecoder decoder;

  int _nativeCrossingCount = 0;
  int _measuredLeafCount = 0;

  /// Number of host FFI crossings made for measurement.
  int get nativeCrossingCount => _nativeCrossingCount;

  /// Total number of leaves measured across the host boundary.
  int get measuredLeafCount => _measuredLeafCount;

  /// Resets instrumentation counters.
  void resetMetrics() {
    _nativeCrossingCount = 0;
    _measuredLeafCount = 0;
  }

  /// Measures a batch of text requests across the C ABI boundary.
  List<NativeMeasurementResult> measureBatch(
    List<NativeMeasurementRequest> requests,
  ) {
    if (requests.isEmpty) return const [];

    final measureFn = bindings.measureText;
    if (measureFn == null) {
      throw UnsupportedError(
        'Native text measurement is not supported or exported by the current host.',
      );
    }

    final reqBytes = encoder.encode(requests);
    final reqPtr = _malloc(reqBytes.length);
    if (reqPtr == nullptr) {
      throw NativelyHostException(
        NativeHostErrorCode.errorNullPointer.code,
        'Failed to allocate memory for native measurement request buffer',
      );
    }

    // Response capacity: header + records + safety margin
    final respCap =
        NativelyMeasurementProtocol.headerLength +
        (requests.length * NativelyMeasurementProtocol.resultRecordLength) +
        64;
    final respPtr = _malloc(respCap);
    if (respPtr == nullptr) {
      _free(reqPtr);
      throw NativelyHostException(
        NativeHostErrorCode.errorNullPointer.code,
        'Failed to allocate memory for native measurement response buffer',
      );
    }

    final outLenPtr = _malloc(8).cast<Uint64>();
    if (outLenPtr == nullptr) {
      _free(reqPtr);
      _free(respPtr);
      throw NativelyHostException(
        NativeHostErrorCode.errorNullPointer.code,
        'Failed to allocate memory for native measurement length output',
      );
    }

    try {
      reqPtr.asTypedList(reqBytes.length).setAll(0, reqBytes);
      _nativeCrossingCount++;
      _measuredLeafCount += requests.length;

      final status = measureFn(
        reqPtr,
        reqBytes.length,
        respPtr,
        respCap,
        outLenPtr,
      );

      if (status != 0) {
        throw NativelyHostException(
          status,
          'Native host measurement failed with error code $status',
        );
      }

      final bytesWritten = outLenPtr.value;
      final respBytes = Uint8List.fromList(respPtr.asTypedList(bytesWritten));
      final decodedResults = decoder.decode(respBytes);

      if (decodedResults.length != requests.length) {
        throw StateError(
          'Host returned ${decodedResults.length} measurement results, expected ${requests.length}',
        );
      }

      for (var i = 0; i < decodedResults.length; i++) {
        final result = decodedResults[i];
        if (result.status != 0) {
          throw NativelyHostException(
            result.status,
            'Native host measurement result #$i failed with error code ${result.status}',
          );
        }
      }

      return decodedResults;
    } finally {
      _free(reqPtr);
      _free(respPtr);
      _free(outLenPtr);
    }
  }
}
