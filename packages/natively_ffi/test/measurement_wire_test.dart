import 'dart:ffi';
import 'dart:typed_data';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:test/test.dart';

void main() {
  test(
    'transport rejects a nonzero per-result status before returning metrics',
    () {
      final transport = FfiMeasurementTransport(
        bindings: _MeasurementBindings(),
      );
      expect(
        () => transport.measureBatch([
          const NativeMeasurementRequest(content: 'failure'),
        ]),
        throwsA(
          isA<NativelyHostException>().having(
            (e) => e.errorCode,
            'errorCode',
            -13,
          ),
        ),
      );
      expect(transport.nativeCrossingCount, 1);
    },
  );

  group('NativelyMeasurementEncoder & Decoder', () {
    const encoder = NativelyMeasurementEncoder();
    const decoder = NativelyMeasurementDecoder();

    test('round-trips empty request batch', () {
      final bytes = encoder.encode([]);
      expect(bytes.length, NativelyMeasurementProtocol.headerLength);

      final byteData = ByteData.sublistView(bytes);
      expect(
        byteData.getUint32(0, Endian.little),
        NativelyMeasurementProtocol.requestMagic,
      );
      expect(
        byteData.getUint32(4, Endian.little),
        NativelyMeasurementProtocol.version,
      );
      expect(byteData.getUint32(8, Endian.little), 0);
      expect(byteData.getUint32(12, Endian.little), 0);
    });

    test(
      'encodes multiple requests with string lengths and numeric constraints',
      () {
        final requests = [
          const NativeMeasurementRequest(
            content: 'Hello Natively',
            fontSize: 18.0,
            fontWeight: 700,
            fontStyle: 0,
            fontFamily: 'Helvetica',
            maxWidth: 200.0,
            maxHeight: 100.0,
            maxLines: 2,
            textScaleFactor: 1.5,
          ),
          const NativeMeasurementRequest(
            content: 'Emoji 🚀 and Unicode ñ',
            fontSize: 14.0,
            fontWeight: 400,
            fontStyle: 1,
            fontFamily: '',
            maxWidth: -1.0, // Unconstrained
            maxHeight: -1.0,
          ),
        ];

        final bytes = encoder.encode(requests);
        expect(
          bytes.length,
          greaterThan(NativelyMeasurementProtocol.headerLength),
        );

        final byteData = ByteData.sublistView(bytes);
        expect(
          byteData.getUint32(0, Endian.little),
          NativelyMeasurementProtocol.requestMagic,
        );
        expect(
          byteData.getUint32(4, Endian.little),
          NativelyMeasurementProtocol.version,
        );
        expect(byteData.getUint32(8, Endian.little), 2);
      },
    );

    test('encodes rich text measurement request with spans (ABI v2)', () {
      final requests = [
        const NativeMeasurementRequest(
          content: 'Hello 🚀 Natively',
          fontSize: 14.0,
          spans: [
            NativeMeasurementSpan(start: 0, end: 5, fontSize: 14.0),
            NativeMeasurementSpan(
              start: 6,
              end: 17,
              fontSize: 24.0,
              fontWeight: 700,
              fontStyle: 1,
              fontFamily: 'Helvetica',
            ),
          ],
        ),
      ];

      final bytes = encoder.encode(requests);
      expect(
        bytes.length,
        greaterThan(NativelyMeasurementProtocol.headerLength),
      );

      final byteData = ByteData.sublistView(bytes);
      expect(
        byteData.getUint32(0, Endian.little),
        NativelyMeasurementProtocol.requestMagic,
      );
      expect(
        byteData.getUint32(4, Endian.little),
        NativelyMeasurementProtocol.version,
      );
      expect(byteData.getUint32(8, Endian.little), 1);
    });

    test('decodes valid response buffer with results and baselines', () {
      // Craft a valid response buffer manually:
      // Header: 16 bytes. 2 records: 2 * 28 = 56 bytes. Total = 72 bytes.
      final byteData = ByteData(72);
      byteData.setUint32(
        0,
        NativelyMeasurementProtocol.responseMagic,
        Endian.little,
      );
      byteData.setUint32(4, NativelyMeasurementProtocol.version, Endian.little);
      byteData.setUint32(8, 2, Endian.little); // 2 results
      byteData.setUint32(12, 56, Endian.little); // 56 bytes payload

      // Record 0: 120.5 x 24.0, baseline 18.0, status 0
      byteData.setFloat64(16, 120.5, Endian.little);
      byteData.setFloat64(24, 24.0, Endian.little);
      byteData.setFloat64(32, 18.0, Endian.little);
      byteData.setInt32(40, 0, Endian.little);

      // Record 1: 85.0 x 18.0, baseline -1.0 (no baseline), status 0
      byteData.setFloat64(44, 85.0, Endian.little);
      byteData.setFloat64(52, 18.0, Endian.little);
      byteData.setFloat64(60, -1.0, Endian.little);
      byteData.setInt32(68, 0, Endian.little);

      final results = decoder.decode(byteData.buffer.asUint8List());
      expect(results.length, 2);

      expect(results[0].width, 120.5);
      expect(results[0].height, 24.0);
      expect(results[0].baseline, 18.0);
      expect(results[0].status, 0);

      expect(results[1].width, 85.0);
      expect(results[1].height, 18.0);
      expect(results[1].baseline, isNull);
      expect(results[1].status, 0);
    });

    test('rejects truncated or malformed response buffer', () {
      // Too short
      expect(
        () => decoder.decode(Uint8List(10)),
        throwsA(isA<NativelyWireFormatException>()),
      );

      // Invalid magic
      final badMagic = ByteData(16);
      badMagic.setUint32(0, 0x12345678, Endian.little);
      badMagic.setUint32(4, 1, Endian.little);
      expect(
        () => decoder.decode(badMagic.buffer.asUint8List()),
        throwsA(isA<NativelyWireFormatException>()),
      );

      // Invalid version
      final badVersion = ByteData(16);
      badVersion.setUint32(
        0,
        NativelyMeasurementProtocol.responseMagic,
        Endian.little,
      );
      badVersion.setUint32(4, 99, Endian.little);
      expect(
        () => decoder.decode(badVersion.buffer.asUint8List()),
        throwsA(isA<NativelyWireFormatException>()),
      );

      // Negative geometry rejected
      final badGeo = ByteData(44);
      badGeo.setUint32(
        0,
        NativelyMeasurementProtocol.responseMagic,
        Endian.little,
      );
      badGeo.setUint32(4, 1, Endian.little);
      badGeo.setUint32(8, 1, Endian.little);
      badGeo.setUint32(12, 28, Endian.little);
      badGeo.setFloat64(16, -10.0, Endian.little); // Negative width
      badGeo.setFloat64(24, 20.0, Endian.little);
      badGeo.setFloat64(32, -1.0, Endian.little);
      badGeo.setInt32(40, 0, Endian.little);
      expect(
        () => decoder.decode(badGeo.buffer.asUint8List()),
        throwsA(isA<NativelyWireFormatException>()),
      );
    });
  });
}

// Injects an independently constructed NATR failure, exercising transport
// handling rather than only decoding a status field.
class _MeasurementBindings implements NativelyFfiBindings {
  @override
  NativeMeasureTextWithDiagnosticsFn? get measureTextWithDiagnostics => null;

  @override
  NativeMeasureTextFn get measureText =>
      (request, requestLength, response, capacity, length) {
        final bytes = ByteData(44)
          ..setUint32(0, 0x5254414E, Endian.little)
          ..setUint32(4, 1, Endian.little)
          ..setUint32(8, 1, Endian.little)
          ..setUint32(12, 28, Endian.little)
          ..setFloat64(16, 20, Endian.little)
          ..setFloat64(24, 14, Endian.little)
          ..setFloat64(32, 10, Endian.little)
          ..setInt32(40, -13, Endian.little);
        response.asTypedList(44).setAll(0, bytes.buffer.asUint8List());
        length.value = 44;
        return 0;
      };

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
