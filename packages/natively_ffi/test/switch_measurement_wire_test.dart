import 'dart:ffi';
import 'dart:typed_data';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:test/test.dart';

void main() {
  test('v31 measurement sends only typed context identity', () {
    final host = _Host(1);
    final transport = FfiMeasurementTransport(bindings: host);

    final results = transport.measureSwitchBatch([0x0102030405060708]);
    expect(
      host.request,
      orderedEquals([
        0x4e,
        0x41,
        0x54,
        0x4d,
        31,
        0,
        0,
        0,
        1,
        0,
        0,
        0,
        16,
        0,
        0,
        0,
        16,
        0,
        0,
        0,
        7,
        0,
        0,
        0,
        8,
        7,
        6,
        5,
        4,
        3,
        2,
        1,
      ]),
    );
    expect((results.single.width, results.single.height), (63, 28));
    expect(results.single.baseline, isNull);
  });

  test('capability and context validity precede the native crossing', () {
    for (final version in [null, 0, 2]) {
      final transport = FfiMeasurementTransport(bindings: _Host(version));
      expect(() => transport.measureSwitchBatch([1]), throwsUnsupportedError);
      expect(transport.nativeCrossingCount, 0);
    }
    final transport = FfiMeasurementTransport(bindings: _Host(1));
    expect(() => transport.measureSwitchBatch([0]), throwsArgumentError);
    expect(transport.nativeCrossingCount, 0);
  });

  test('malformed result is rejected before returning any size', () {
    for (final mutate in <void Function(ByteData)>[
      (bytes) => bytes.setUint32(4, 30, Endian.little),
      (bytes) => bytes.setUint32(8, 2, Endian.little),
      (bytes) => bytes.setUint32(12, 27, Endian.little),
      (bytes) => bytes.setFloat64(16, 0, Endian.little),
      (bytes) => bytes.setFloat64(24, double.nan, Endian.little),
      (bytes) => bytes.setFloat64(32, 0, Endian.little),
      (bytes) => bytes.setInt32(40, 1, Endian.little),
    ]) {
      final host = _Host(1, mutate: mutate);
      final transport = FfiMeasurementTransport(bindings: host);
      expect(() => transport.measureSwitchBatch([7]), throwsFormatException);
    }
  });
}

class _Host implements NativelyFfiBindings {
  _Host(this.version, {this.mutate});

  final int? version;
  final void Function(ByteData)? mutate;
  late Uint8List request;

  @override
  int Function()? get switchVersion => version == null ? null : () => version!;

  @override
  NativeMeasureTextWithDiagnosticsFn? get measureTextWithDiagnostics => null;

  @override
  NativeMeasureTextFn get measureText =>
      (input, length, output, capacity, written) {
        request = Uint8List.fromList(input.asTypedList(length));
        final result = ByteData(44)
          ..setUint32(0, 0x5254414e, Endian.little)
          ..setUint32(4, 31, Endian.little)
          ..setUint32(8, 1, Endian.little)
          ..setUint32(12, 28, Endian.little)
          ..setFloat64(16, 63, Endian.little)
          ..setFloat64(24, 28, Endian.little)
          ..setFloat64(32, -1, Endian.little);
        mutate?.call(result);
        output.asTypedList(capacity).setAll(0, result.buffer.asUint8List());
        written.value = 44;
        return 0;
      };

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
