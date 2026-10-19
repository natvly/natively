import 'dart:ffi';
import 'dart:typed_data';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:test/test.dart';

const _context = NativeConfiguredButtonContext(
  platform: 1,
  mappingVersion: 1,
  metricContextSerial: 7,
  density: 2,
  locale: 'en',
  resourceIdentity: 'r',
);

// Handwritten little-endian fixtures from ADR-0037's byte-offset tables.
const _contextRequest =
    '4e41544d03000000010000000c000000'
    '0c0000000000000001000100';
const _contextResponse =
    '4e41545203000000010000002b000000'
    '2b00000000000000000000000100000001000000'
    '070000000000000000000000000000400200656e010072';
const _emptyRecord =
    '670000000100000001000100010000000700000000000000'
    '0100720200656e0000000000000040000000000000000000002c40'
    '9001000100000000000000000000f03f0000000000000040'
    '00000000000054400000000000000840000000000080564001000000';
const _unicodeRecord =
    '6e0000000100000001000100010000000700000000000000'
    '0100720200656e00000000000000400700476f20f09f90a600000000000000002c40'
    '9001000100000000000000000000f03f0000000000000040'
    '00000000000054400000000000000840000000000080564001000000';
const _fitResponse =
    '4e415452030000000100000034000000'
    '3400000001000000000000000000000000a054400000000000003f40'
    '000000000000000000000000000000000700000000000000';

Uint8List _hex(String value) => Uint8List.fromList([
  for (var offset = 0; offset < value.length; offset += 2)
    int.parse(value.substring(offset, offset + 2), radix: 16),
]);

NativeConfiguredButtonRequest _request(String title) =>
    NativeConfiguredButtonRequest(
      context: _context,
      title: title,
      minWidth: 2,
      maxWidth: 80,
      minHeight: 3,
      maxHeight: 90,
    );

void main() {
  const encoder = NativelyMeasurementEncoder();
  const decoder = NativelyMeasurementDecoder();

  test('v4 exact asymmetric padding golden and versioned context/results', () {
    const context = NativeConfiguredButtonContext(
      platform: 1,
      mappingVersion: 2,
      metricContextSerial: 7,
      density: 2,
      locale: 'en',
      resourceIdentity: 'r',
    );
    const request = NativeConfiguredButtonRequest(
      context: context,
      title: '',
      minWidth: 2,
      maxWidth: 80,
      minHeight: 3,
      maxHeight: 90,
      paddingMode: 1,
      paddingLeft: 7,
      paddingTop: 3,
      paddingRight: 13,
      paddingBottom: 5,
    );
    // 136 fixed bytes plus three resource/locale bytes; mapping 2 at offset 12.
    const record =
        '8b0000000100000001000100020000000700000000000000'
        '0100720200656e0000000000000040000000000000000000002c40'
        '9001000100000000000000000000f03f0000000000000040'
        '00000000000054400000000000000840000000000080564001000000'
        '010000000000000000001c4000000000000008400000000000002a400000000000001440';
    expect(
      encoder.encodeButtons([request]),
      _hex('4e41544d04000000010000008b000000$record'),
    );
    expect(
      encoder.encodeButtonContext(version: 4),
      _hex('4e41544d04000000010000000c0000000c0000000000000001000100'),
    );
    final response = _hex(_contextResponse)
      ..[4] = 4
      ..[32] = 2;
    expect(decoder.decodeButtonContext(response, version: 4).mappingVersion, 2);
    final fit = _hex(_fitResponse)..[4] = 4;
    expect(decoder.decodeButtons(fit, [7], version: 4).single.width, 82.5);
    expect(
      () => decoder.decodeButtons(fit, [7]),
      throwsA(isA<NativelyWireFormatException>()),
    );
    expect(
      encoder.encodeButtons([], version: 4),
      _hex('4e41544d040000000000000000000000'),
    );
  });

  test(
    'v4 padding validation and legacy profile cannot carry styled padding',
    () {
      const context = NativeConfiguredButtonContext(
        platform: 1,
        mappingVersion: 2,
        metricContextSerial: 7,
        density: 2,
        locale: 'en',
        resourceIdentity: 'r',
      );
      for (final mode in [-1, 0, 2]) {
        expect(
          () => encoder.encodeButtons([
            NativeConfiguredButtonRequest(
              context: context,
              title: '',
              paddingMode: mode,
              paddingLeft: 7,
            ),
          ]),
          throwsArgumentError,
        );
      }
      for (final value in [-1.0, double.nan, double.infinity]) {
        expect(
          () => encoder.encodeButtons([
            NativeConfiguredButtonRequest(
              context: context,
              title: '',
              paddingMode: 1,
              paddingBottom: value,
            ),
          ]),
          throwsArgumentError,
        );
      }
      expect(
        () => encoder.encodeButtons([
          const NativeConfiguredButtonRequest(
            context: _context,
            title: '',
            paddingMode: 1,
          ),
        ]),
        throwsArgumentError,
      );
      final native = encoder.encodeButtons([
        const NativeConfiguredButtonRequest(context: context, title: ''),
      ]);
      expect(native.sublist(native.length - 36), List<int>.filled(36, 0));
      expect(
        () => encoder.encodeButtons([
          const NativeConfiguredButtonRequest(context: context, title: ''),
          _request(''),
        ]),
        throwsArgumentError,
      );
    },
  );

  test(
    'context, empty title, Unicode and two-fit independent golden bytes',
    () {
      expect(encoder.encodeButtonContext(), _hex(_contextRequest));
      expect(
        encoder.encodeButtons([_request('')]),
        _hex('4e41544d030000000100000067000000$_emptyRecord'),
      );
      expect(
        encoder.encodeButtons([_request('Go 🐦')]),
        _hex('4e41544d03000000010000006e000000$_unicodeRecord'),
      );
      expect(
        encoder.encodeButtons([_request(''), _request('Go 🐦')]),
        _hex('4e41544d0300000002000000d5000000$_emptyRecord$_unicodeRecord'),
      );
      expect(
        encoder.encodeButtons([]),
        _hex('4e41544d030000000000000000000000'),
      );
    },
  );

  test('independently recorded context and fit responses', () {
    final context = decoder.decodeButtonContext(_hex(_contextResponse));
    expect(
      [
        context.platform,
        context.mappingVersion,
        context.metricContextSerial,
        context.density,
        context.locale,
        context.resourceIdentity,
      ],
      [1, 1, 7, 2, 'en', 'r'],
    );
    final result = decoder.decodeButtons(_hex(_fitResponse), [7]).single;
    expect(
      [result.width, result.height, result.baseline, result.status],
      [82.5, 31, null, 0],
    );
    expect(
      decoder.decodeButtons(_hex('4e415452030000000000000000000000'), []),
      isEmpty,
    );
  });

  test(
    'framing, reserved fields, stale context, UTF-8 and finite result failures',
    () {
      for (final offset in [0, 4, 8, 12, 16, 20, 22, 44, 45, 52, 60]) {
        final bytes = _hex(_fitResponse);
        bytes[offset] ^= 1;
        expect(
          () => decoder.decodeButtons(bytes, [7]),
          throwsA(isA<NativelyWireFormatException>()),
          reason: 'offset $offset',
        );
      }
      for (var length = 0; length < 68; length++) {
        expect(
          () => decoder.decodeButtons(
            Uint8List.fromList(_hex(_fitResponse).take(length).toList()),
            [7],
          ),
          throwsA(isA<NativelyWireFormatException>()),
        );
      }
      final badSize = _hex(_fitResponse);
      ByteData.sublistView(badSize).setFloat64(28, double.nan, Endian.little);
      expect(
        () => decoder.decodeButtons(badSize, [7]),
        throwsA(isA<NativelyWireFormatException>()),
      );
      final invalidUtf8 = _hex(_contextResponse)..[54] = 0xff;
      expect(
        () => decoder.decodeButtonContext(invalidUtf8),
        throwsA(isA<NativelyWireFormatException>()),
      );
      expect(
        () => decoder.decodeButtons(
          _hex('4e41545203000000010000000c0000000c0000000100000098ffffff'),
          [7],
        ),
        throwsA(
          isA<NativelyHostException>().having(
            (error) => error.errorCode,
            'code',
            -104,
          ),
        ),
      );
    },
  );

  test(
    'unbounded encoding, invalid numeric input and oversized strings fail',
    () {
      final bytes = encoder.encodeButtons([
        const NativeConfiguredButtonRequest(context: _context, title: ''),
      ]);
      final data = ByteData.sublistView(bytes);
      expect(data.getFloat64(16 + 72 + 3, Endian.little), -1);
      expect(data.getFloat64(16 + 88 + 3, Endian.little), -1);
      for (final bound in [double.nan, double.infinity, -2.0]) {
        expect(
          () => encoder.encodeButtons([
            NativeConfiguredButtonRequest(
              context: _context,
              title: '',
              maxHeight: bound,
            ),
          ]),
          throwsArgumentError,
        );
      }
      expect(
        () => encoder.encodeButtons([
          NativeConfiguredButtonRequest(context: _context, title: 'a' * 65536),
        ]),
        throwsArgumentError,
      );
    },
  );

  test('missing/wrong capability and empty batches never invoke fitting', () {
    for (final version in [null, 2, 4]) {
      final bindings = _Bindings(version);
      final transport = FfiMeasurementTransport(bindings: bindings);
      expect(transport.measureButtonBatch([]), isEmpty);
      expect(() => transport.queryButtonContext(), throwsUnsupportedError);
      expect(
        () => transport.measureButtonBatch([_request('')]),
        throwsUnsupportedError,
      );
      expect(bindings.calls, 0);
    }
  });

  test(
    'styled capability negotiates v4 while v3 clients keep their profile',
    () {
      for (final styled in [null, 3, 4, 5]) {
        final bindings = _Bindings(3, styledVersion: styled);
        final transport = FfiMeasurementTransport(bindings: bindings);
        final context = transport.queryButtonContext();
        expect(context.mappingVersion, styled == 4 ? 2 : 1);
        final result = transport.measureButtonBatch([
          NativeConfiguredButtonRequest(context: context, title: ''),
        ]);
        expect(result.single.width, 82.5);
        expect(bindings.observedVersions, styled == 4 ? [4, 4] : [3, 3]);
        transport.measureButtonBatch([_request('')]);
        expect(bindings.observedVersions.last, 3);
      }
      const styledContext = NativeConfiguredButtonContext(
        platform: 1,
        mappingVersion: 2,
        metricContextSerial: 7,
        density: 2,
        locale: 'en',
        resourceIdentity: 'r',
      );
      for (final cap in [null, 3, 5]) {
        final bindings = _Bindings(3, styledVersion: cap);
        expect(
          () => FfiMeasurementTransport(bindings: bindings).measureButtonBatch([
            const NativeConfiguredButtonRequest(
              context: styledContext,
              title: '',
            ),
          ]),
          throwsUnsupportedError,
        );
        expect(bindings.calls, 0);
      }
    },
  );

  test(
    'optional native-title capability uses v5 without changing legacy clients',
    () {
      final bindings = _Bindings(3, styledVersion: 4, contentVersion: 5);
      final transport = FfiMeasurementTransport(bindings: bindings);
      final context = transport.queryButtonContext();
      expect(context.mappingVersion, 3);
      expect(
        transport
            .measureButtonBatch([
              NativeConfiguredButtonRequest(context: context, title: 'Save'),
            ])
            .single
            .width,
        82.5,
      );
      expect(bindings.observedVersions, [5, 5]);
      transport.measureButtonBatch([_request('')]);
      expect(bindings.observedVersions.last, 3);

      for (final unsupported in [null, 4, 6]) {
        final legacy = _Bindings(
          3,
          styledVersion: 4,
          contentVersion: unsupported,
        );
        final fallback = FfiMeasurementTransport(bindings: legacy);
        expect(fallback.queryButtonContext().mappingVersion, 2);
        expect(
          () => fallback.measureButtonBatch([
            NativeConfiguredButtonRequest(context: context, title: 'Save'),
          ]),
          throwsUnsupportedError,
        );
        expect(legacy.observedVersions, [4]);
      }
    },
  );

  test('capacity is validated before reading native response memory', () {
    final bindings = _Bindings(3)..invalidLength = true;
    final transport = FfiMeasurementTransport(bindings: bindings);
    expect(
      () => transport.measureButtonBatch([_request('')]),
      throwsA(isA<NativelyWireFormatException>()),
    );
    expect(bindings.calls, 1);
    expect(transport.contextQueryCount, 0);
  });
}

class _Bindings implements NativelyFfiBindings {
  _Bindings(this.version, {this.styledVersion, this.contentVersion});

  final int? version;
  final int? styledVersion;
  final int? contentVersion;
  final observedVersions = <int>[];
  bool invalidLength = false;
  int calls = 0;

  @override
  int Function()? get contentButtonMeasurementAbiVersion =>
      contentVersion == null ? null : () => contentVersion!;

  @override
  int Function()? get styledButtonMeasurementAbiVersion =>
      styledVersion == null ? null : () => styledVersion!;

  @override
  int Function()? get measurementAbiVersion =>
      version == null ? null : () => version!;

  @override
  NativeMeasureTextFn get measureText =>
      (request, length, response, capacity, outLength) {
        calls++;
        expect(outLength.value, 0);
        if (invalidLength) {
          outLength.value = capacity + 1;
          return 0;
        }
        final input = request.asTypedList(length);
        final protocolVersion = ByteData.sublistView(
          input,
        ).getUint32(4, Endian.little);
        observedVersions.add(protocolVersion);
        final contextQuery =
            ByteData.sublistView(input).getUint16(20, Endian.little) == 0;
        final bytes = _hex(contextQuery ? _contextResponse : _fitResponse)
          ..[4] = protocolVersion;
        if (contextQuery && protocolVersion == 4) bytes[32] = 2;
        if (contextQuery && protocolVersion == 5) bytes[32] = 3;
        response.asTypedList(bytes.length).setAll(0, bytes);
        outLength.value = bytes.length;
        return 0;
      };

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
