import 'dart:typed_data';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:test/test.dart';

const _request = NativeParagraphRequest(
  text: NativeMeasurementRequest(content: 'Yes', fontSize: 16, maxWidth: 120),
  alignment: 0,
  direction: 1,
);

// Independent field-offset fixture from the approved v24 table.
Uint8List _response() {
  final bytes = ByteData(100)
    ..setUint32(0, 0x5254414e, Endian.little)
    ..setUint32(4, 24, Endian.little)
    ..setUint32(8, 1, Endian.little)
    ..setUint32(12, 84, Endian.little)
    ..setUint32(16, 84, Endian.little)
    ..setUint16(20, 5, Endian.little);
  final fields = [40.0, 40.0, 15.0, 0.0, 30.0, 20.0, 40.0, 35.0];
  for (var i = 0; i < fields.length; i++) {
    bytes.setFloat64(28 + 8 * i, fields[i], Endian.little);
  }
  bytes.setInt32(92, 1, Endian.little);
  return bytes.buffer.asUint8List();
}

class _OldHost implements NativelyFfiBindings {
  _OldHost(this.version);

  final int? version;
  int calls = 0;

  @override
  int Function()? get paragraphMetricsVersion =>
      version == null ? null : () => version!;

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

  test('request embeds the unchanged v2 record at the documented offsets', () {
    final paragraph = encoder.encodeParagraphs([_request]);
    final canonical = encoder.encode([_request.text]);
    final data = ByteData.sublistView(paragraph);
    expect(data.getUint32(4, Endian.little), 24);
    expect(data.getUint32(16, Endian.little), canonical.length - 16 + 20);
    expect(data.getUint16(20, Endian.little), 5);
    expect(data.getUint16(22, Endian.little), 0);
    expect(paragraph.sublist(28, paragraph.length - 8), canonical.sublist(16));
    expect(data.getInt32(paragraph.length - 8, Endian.little), 0);
    expect(data.getInt32(paragraph.length - 4, Endian.little), 1);
  });

  test(
    'final-line geometry, trailing blank line and native alignment decode',
    () {
      final result = decoder.decodeParagraphs(_response(), [120]).single;
      expect(result.width, 40);
      expect(result.finalBaseline, 35);
      expect(result.top, 20);
      final blank = _response();
      ByteData.sublistView(blank).setFloat64(60, 0, Endian.little);
      expect(decoder.decodeParagraphs(blank, [120]).single.right, 0);

      // Right-aligned occupied coordinates refer to the allocated width, while
      // width remains the natural fit. They are deliberately separate quantities.
      final aligned = _response();
      ByteData.sublistView(aligned)
        ..setFloat64(52, 90, Endian.little)
        ..setFloat64(60, 120, Endian.little);
      expect(decoder.decodeParagraphs(aligned, [120]).single.left, 90);
    },
  );

  test(
    'malformed headers, records, intervals and nonfinite metrics reject',
    () {
      for (final (offset, value) in [
        (4, 23),
        (8, 2),
        (16, 83),
        (20, 1),
        (96, 1),
      ]) {
        final bytes = _response();
        ByteData.sublistView(bytes).setUint32(offset, value, Endian.little);
        expect(
          () => decoder.decodeParagraphs(bytes, [120]),
          throwsFormatException,
        );
      }
      for (final value in [double.nan, double.infinity, -1.0, 1000.0]) {
        final bytes = _response();
        ByteData.sublistView(bytes).setFloat64(84, value, Endian.little);
        expect(
          () => decoder.decodeParagraphs(bytes, [120]),
          throwsFormatException,
        );
      }
      expect(
        () => decoder.decodeParagraphs(_response().sublist(0, 99), [120]),
        throwsFormatException,
      );
    },
  );

  test(
    'absent and old capability reject only the opt-in before a crossing',
    () {
      for (final version in [null, 0]) {
        final host = _OldHost(version);
        expect(
          () => FfiMeasurementTransport(
            bindings: host,
          ).measureParagraphBatch([_request]),
          throwsUnsupportedError,
        );
        expect(host.calls, 0);
      }
    },
  );
}
