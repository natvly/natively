import 'dart:convert';
import 'dart:ffi';
import 'dart:typed_data';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:test/test.dart';

const _tile = '[1,1,1,"Title",null,null,null,null,null,null,true,true,false]';
const _header =
    '[2,1,5,"Header",null,null,null,null,null,null,false,true,false]';

void main() {
  test('ListTile v30 sends exact record framing and returns fit order', () {
    final host = _Host(11);
    final transport = FfiMeasurementTransport(bindings: host);
    final fits = transport.measureListTileBatch([
      (
        serial: 7,
        width: 300.0,
        maxHeight: double.infinity,
        configuration: _tile,
      ),
      (serial: 7, width: 320.0, maxHeight: 80.0, configuration: _header),
    ]);
    final wire = ByteData.sublistView(host.lastRequest);
    expect(
      [
        for (var offset = 0; offset < 16; offset += 4)
          wire.getUint32(offset, Endian.little),
      ],
      [0x4d54414e, 30, 2, host.lastRequest.length - 16],
    );
    var offset = 16;
    for (final (index, payload, width, height) in [
      (1, _tile, 300.0, -1.0),
      (2, _header, 320.0, 80.0),
    ]) {
      final length = 32 + utf8.encode(payload).length;
      expect(wire.getUint32(offset, Endian.little), length);
      expect(wire.getUint32(offset + 4, Endian.little), index);
      expect(wire.getInt64(offset + 8, Endian.little), 7);
      expect(wire.getFloat64(offset + 16, Endian.little), width);
      expect(wire.getFloat64(offset + 24, Endian.little), height);
      expect(
        utf8.decode(host.lastRequest.sublist(offset + 32, offset + length)),
        payload,
      );
      offset += length;
    }
    expect(fits.map((fit) => (fit.width, fit.height)), [(300, 64), (320, 36)]);
  });

  test('unsupported hosts never receive unnegotiated measurement requests', () {
    for (final version in [null, 1, 12]) {
      final host = _Host(version);
      final transport = FfiMeasurementTransport(bindings: host);
      expect(
        () => transport.measureListTileBatch([
          (serial: 7, width: 320.0, maxHeight: 80.0, configuration: _header),
        ]),
        throwsUnsupportedError,
      );
      expect(transport.nativeCrossingCount, 0);
    }
  });

  test('stale serial, wrong result identity and invalid dimensions fail', () {
    for (final mutate in <void Function(ByteData)>[
      (bytes) => bytes.setUint64(24, 6, Endian.little),
      (bytes) => bytes.setUint32(16, 2, Endian.little),
      (bytes) => bytes.setFloat64(40, double.nan, Endian.little),
      (bytes) => bytes.setFloat64(32, 319, Endian.little),
    ]) {
      final host = _Host(2, mutate: mutate);
      final transport = FfiMeasurementTransport(bindings: host);
      expect(
        () => transport.measureListTileBatch([
          (serial: 7, width: 300.0, maxHeight: 80.0, configuration: _tile),
        ]),
        throwsFormatException,
      );
    }
  });
}

class _Host implements NativelyFfiBindings {
  _Host(this.version, {this.mutate});

  final int? version;
  final void Function(ByteData)? mutate;
  late Uint8List lastRequest;

  @override
  int Function()? get listTileVersion =>
      version == null ? null : () => version!;

  @override
  NativeMeasureTextWithDiagnosticsFn? get measureTextWithDiagnostics => null;

  @override
  NativeMeasureTextFn get measureText =>
      (input, length, output, capacity, written) {
        lastRequest = Uint8List.fromList(input.asTypedList(length));
        final two = capacity == 80;
        final result = ByteData(capacity)
          ..setUint32(0, 0x5254414e, Endian.little)
          ..setUint32(4, 30, Endian.little)
          ..setUint32(8, two ? 2 : 1, Endian.little)
          ..setUint32(12, two ? 64 : 32, Endian.little)
          ..setUint32(16, 1, Endian.little)
          ..setUint64(24, 7, Endian.little)
          ..setFloat64(32, 300, Endian.little)
          ..setFloat64(40, 64, Endian.little);
        if (two) {
          result
            ..setUint32(48, 2, Endian.little)
            ..setUint64(56, 7, Endian.little)
            ..setFloat64(64, 320, Endian.little)
            ..setFloat64(72, 36, Endian.little);
        }
        mutate?.call(result);
        output.asTypedList(capacity).setAll(0, result.buffer.asUint8List());
        written.value = capacity;
        return 0;
      };

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
