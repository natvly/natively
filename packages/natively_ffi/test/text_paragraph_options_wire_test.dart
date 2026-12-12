import 'dart:typed_data';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:test/test.dart';

const _text = NativeMeasurementRequest(
  content: 'Garden 🌱',
  fontSize: 16,
  maxWidth: 100,
  maxLines: 2,
);

NativeParagraphRequest _options({
  NativeMeasurementRequest text = _text,
  bool wrap = true,
  int overflow = 0,
}) => NativeParagraphRequest(
  text: text,
  alignment: -1,
  direction: 0,
  softWrap: wrap,
  overflow: overflow,
);

// Literal v25 table; independent of the request/response implementation.
Uint8List _response() {
  final bytes = ByteData(56)
    ..setUint32(0, 0x5254414e, Endian.little)
    ..setUint32(4, 25, Endian.little)
    ..setUint32(8, 1, Endian.little)
    ..setUint32(12, 40, Endian.little)
    ..setUint32(16, 40, Endian.little)
    ..setUint16(20, 6, Endian.little)
    ..setFloat64(28, 90, Endian.little)
    ..setFloat64(36, 40, Endian.little)
    ..setFloat64(44, 15, Endian.little);
  return bytes.buffer.asUint8List();
}

class _OldHost implements NativelyFfiBindings {
  _OldHost([this.version = 0]);

  final int version;
  int calls = 0;

  @override
  int Function()? get textParagraphOptionsVersion =>
      () => version;

  @override
  NativeMeasureTextWithDiagnosticsFn? get measureTextWithDiagnostics => null;

  @override
  NativeMeasureTextFn get measureText => (_, _, _, _, _) {
    calls++;
    return -4;
  };

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const encoder = NativelyMeasurementEncoder();
  const decoder = NativelyMeasurementDecoder();

  test('v25 embeds canonical v2 then its complete paragraph options', () {
    final bytes = encoder.encodeParagraphs([_options(wrap: false)]);
    final canonical = encoder.encode([_text]);
    final data = ByteData.sublistView(bytes);
    expect(data.getUint32(4, Endian.little), 25);
    expect(data.getUint16(20, Endian.little), 6);
    expect(bytes.sublist(28, bytes.length - 16), canonical.sublist(16));
    expect(data.getInt32(bytes.length - 16, Endian.little), -1);
    expect(data.getInt32(bytes.length - 12, Endian.little), 0);
    expect(data.getUint32(bytes.length - 8, Endian.little), 0);
    expect(data.getUint32(bytes.length - 4, Endian.little), 0);
    expect(decoder.decodeTextOptions(_response(), 1).single.baseline, 15);
  });

  test('all admitted overflow values retain the v25 field', () {
    for (final mode in [0, 1, 2, 3]) {
      final bytes = encoder.encodeParagraphs([_options(overflow: mode)]);
      expect(
        ByteData.sublistView(bytes).getUint32(bytes.length - 4, Endian.little),
        mode,
      );
    }
  });

  test('unknown options and malformed native records reject', () {
    expect(
      () => encoder.encodeParagraphs([_options(overflow: 4)]),
      throwsArgumentError,
    );
    for (final offset in [0, 4, 8, 12, 16, 20, 22, 24, 52]) {
      final bytes = _response();
      bytes[offset] ^= 1;
      expect(() => decoder.decodeTextOptions(bytes, 1), throwsFormatException);
    }
    for (final invalid in [double.nan, double.infinity, -1.0]) {
      final bytes = _response();
      ByteData.sublistView(bytes).setFloat64(28, invalid, Endian.little);
      expect(() => decoder.decodeTextOptions(bytes, 1), throwsFormatException);
    }
  });

  test(
    'zero sizes and unbounded width survive; invalid caps and runs reject',
    () {
      final zero = _options(
        text: const NativeMeasurementRequest(
          content: '🌱',
          fontSize: 0,
          maxWidth: -1,
          spans: [NativeMeasurementSpan(start: 0, end: 2, fontSize: 0)],
        ),
      );
      expect(encoder.encodeParagraphs([zero]), isNotEmpty);
      for (final text in [
        const NativeMeasurementRequest(content: 'A', maxLines: 0),
        const NativeMeasurementRequest(content: 'A', maxLines: 0x80000000),
        const NativeMeasurementRequest(
          content: '🌱',
          spans: [NativeMeasurementSpan(start: 0, end: 1)],
        ),
        const NativeMeasurementRequest(
          content: 'AB',
          spans: [NativeMeasurementSpan(start: 1, end: 2)],
        ),
        const NativeMeasurementRequest(
          content: 'AB',
          spans: [NativeMeasurementSpan(start: 0, end: 1)],
        ),
        const NativeMeasurementRequest(
          content: 'AB',
          spans: [NativeMeasurementSpan(start: 0, end: 2, fontSize: -1)],
        ),
      ]) {
        expect(
          () => encoder.encodeParagraphs([_options(text: text)]),
          throwsArgumentError,
        );
      }
    },
  );

  test('version one admits clip but rejects nonclip before crossing', () {
    final host = _OldHost(1);
    final transport = FfiMeasurementTransport(bindings: host);
    for (final mode in [1, 2, 3]) {
      expect(
        () => transport.measureParagraphBatch([_options(overflow: mode)]),
        throwsUnsupportedError,
      );
    }
    expect(host.calls, 0);
    expect(
      () => transport.measureParagraphBatch([_options()]),
      throwsA(isNot(isA<UnsupportedError>())),
    );
    expect(host.calls, 1);
  });

  test('version two admits all modes at the native boundary', () {
    final host = _OldHost(2);
    final transport = FfiMeasurementTransport(bindings: host);
    for (final mode in [0, 1, 2, 3]) {
      expect(
        () => transport.measureParagraphBatch([_options(overflow: mode)]),
        throwsA(isNot(isA<UnsupportedError>())),
      );
    }
    expect(host.calls, 4);
  });

  test('old host rejects before native crossing', () {
    final host = _OldHost();
    expect(
      () => FfiMeasurementTransport(
        bindings: host,
      ).measureParagraphBatch([_options()]),
      throwsUnsupportedError,
    );
    expect(host.calls, 0);
  });
}
