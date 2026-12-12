import 'dart:convert';
import 'dart:ffi';
import 'dart:typed_data';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:test/test.dart';

const _context = NativeConfiguredButtonContext(
  platform: 1,
  osMajorVersion: 27,
  osMinorVersion: 0,
  osPatchVersion: 0,
  mappingVersion: 9,
  metricContextSerial: 41,
  density: 2,
  locale: 'en',
  resourceIdentity: 'fixture',
  appBarSubtreeVersion: 3,
);

NativeConfiguredButtonRequest _glyph(String name, int owner) =>
    NativeConfiguredButtonRequest(
      context: _context,
      title: '',
      family: 2,
      iconTag: 4,
      iconSymbol: name,
      iconFontWeight: 400,
      iconSize: 0,
      glyphFit: (owner: owner, appearanceFlags: 5),
    );

class _MeasurementHost implements NativelyFfiBindings {
  const _MeasurementHost({
    this.exchangeStatus = 0,
    this.recordStatuses = const [],
    this.diagnostic,
  });

  final int exchangeStatus;
  final List<int> recordStatuses;
  final ({Uint8List bytes, int length})? diagnostic;

  @override
  int Function() get measurementAbiVersion =>
      () => 3;

  @override
  int Function() get contentButtonMeasurementAbiVersion =>
      () => 11;

  @override
  int Function() get appBarSubtreeAbiVersion =>
      () => 3;

  @override
  NativeMeasureTextWithDiagnosticsFn? get measureTextWithDiagnostics {
    final diagnostic = this.diagnostic;
    if (diagnostic == null) return null;

    return (request, length, output, capacity, written, buffer, limit, size) {
      expect(limit, 256);
      expect(size.value, 0);
      buffer.asTypedList(limit).setAll(0, diagnostic.bytes);
      size.value = diagnostic.length;
      return measureText(request, length, output, capacity, written);
    };
  }

  @override
  NativeMeasureTextFn get measureText =>
      (request, length, output, capacity, written) {
        if (exchangeStatus != 0) return exchangeStatus;
        final header = ByteData.sublistView(request.asTypedList(length));
        final version = header.getUint32(4, Endian.little);
        expect(header.getUint32(8, Endian.little), recordStatuses.length);

        final response = ByteData.sublistView(output.asTypedList(capacity));
        var offset = 16;
        for (final status in recordStatuses) {
          final size = status == 0 ? 52 : 12;
          response
            ..setUint32(offset, size, Endian.little)
            ..setUint16(offset + 4, 1, Endian.little)
            ..setUint16(offset + 6, 0, Endian.little)
            ..setInt32(offset + 8, status, Endian.little);
          if (status == 0) {
            response
              ..setFloat64(offset + 12, 18, Endian.little)
              ..setFloat64(offset + 20, 20, Endian.little)
              ..setUint64(offset + 28, 0, Endian.little)
              ..setUint64(offset + 36, 0, Endian.little)
              ..setUint64(
                offset + 44,
                _context.metricContextSerial,
                Endian.little,
              );
          }
          offset += size;
        }

        response
          ..setUint32(
            0,
            NativelyMeasurementProtocol.responseMagic,
            Endian.little,
          )
          ..setUint32(4, version, Endian.little)
          ..setUint32(8, recordStatuses.length, Endian.little)
          ..setUint32(12, offset - 16, Endian.little);
        written.value = offset;
        return 0;
      };

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Uint8List _diagnostic({
  int status = -105,
  int index = 1,
  int kind = 1,
  int reserved = 0,
  List<int>? reason,
}) {
  final text =
      reason ?? utf8.encode('The native fitting environment is unavailable.');
  final wire = ByteData(16 + text.length)
    ..setInt32(0, status, Endian.little)
    ..setUint32(4, index, Endian.little)
    ..setUint16(8, kind, Endian.little)
    ..setUint16(10, reserved, Endian.little)
    ..setUint32(12, text.length, Endian.little);
  return wire.buffer.asUint8List()..setAll(16, text);
}

void main() {
  test(
    'framed fitting rejection identifies the failed request in the batch',
    () {
      final transport = FfiMeasurementTransport(
        bindings: const _MeasurementHost(recordStatuses: [0, -105]),
      );
      expect(
        () => transport.measureButtonBatch([
          _glyph('star', 11),
          _glyph('phone', 37),
        ]),
        throwsA(
          isA<NativelyHostException>()
              .having((error) => error.errorCode, 'status', -105)
              .having(
                (error) => error.toString(),
                'diagnostic',
                allOf([
                  contains('Native fitting rejected'),
                  contains(
                    'Configured-button fitting (NATR v26, record 2 of 2)',
                  ),
                  contains('iOS 27.0.0, mapping=9, context=41'),
                  contains('width=0.0..unbounded'),
                  contains('symbol=phone'),
                  contains('glyph owner=37'),
                  contains('subtree capability=3'),
                  contains(
                    'The host did not provide the underlying rejection reason.',
                  ),
                  isNot(contains('symbol=star')),
                ]),
              ),
        ),
      );
    },
  );

  test(
    'exchange failure describes the operation and only known request fields',
    () {
      final transport = FfiMeasurementTransport(
        bindings: const _MeasurementHost(exchangeStatus: -104),
      );
      expect(
        () => transport.measureButtonBatch([_glyph('phone', 37)]),
        throwsA(
          isA<NativelyHostException>().having(
            (error) => error.toString(),
            'diagnostic',
            allOf(
              contains('Stale native measurement context'),
              contains(
                'Configured-button fitting exchange (NATM v26, 1 request record)',
              ),
              contains('glyph owner=37'),
            ),
          ),
        ),
      );

      expect(
        () => transport.measureBatch([
          const NativeMeasurementRequest(content: 'private text', fontSize: 14),
        ]),
        throwsA(
          isA<NativelyHostException>().having(
            (error) => error.toString(),
            'diagnostic',
            allOf(
              contains('Text measurement exchange (NATM v2, 1 request record)'),
              contains('fontSize=14'),
              isNot(contains('private text')),
            ),
          ),
        ),
      );
    },
  );

  test('framed failure attaches only its matching native reason', () {
    final requests = [_glyph('star', 11), _glyph('phone', 37)];
    final bytes = _diagnostic();
    final transport = FfiMeasurementTransport(
      bindings: _MeasurementHost(
        recordStatuses: [0, -105],
        diagnostic: (bytes: bytes, length: bytes.length),
      ),
    );

    expect(
      () => transport.measureButtonBatch(requests),
      throwsA(
        isA<NativelyHostException>().having(
          (error) => error.toString(),
          'diagnostic',
          allOf(
            contains('record 2 of 2'),
            contains('symbol=phone'),
            contains(
              'Native reason: The native fitting environment is unavailable.',
            ),
          ),
        ),
      ),
    );
  });

  test('negative exchange correlates the cause to its exact request', () {
    final bytes = _diagnostic(status: -104);
    final transport = FfiMeasurementTransport(
      bindings: _MeasurementHost(
        exchangeStatus: -104,
        diagnostic: (bytes: bytes, length: bytes.length),
      ),
    );

    expect(
      () => transport.measureButtonBatch([
        _glyph('star', 11),
        _glyph('phone', 37),
      ]),
      throwsA(
        isA<NativelyHostException>()
            .having((error) => error.errorCode, 'status', -104)
            .having(
              (error) => error.toString(),
              'diagnostic',
              allOf(
                contains('NATM v26, 2 request records, record 2'),
                contains('symbol=phone'),
                contains('Native reason:'),
              ),
            ),
      ),
    );
  });

  test(
    'bad sidecar bytes preserve the primary failure and success results',
    () {
      final requests = [_glyph('star', 11), _glyph('phone', 37)];
      final matching = _diagnostic();
      final cases = [
        (bytes: matching, length: 0),
        (bytes: matching, length: 257),
        (bytes: matching, length: 14),
        (bytes: matching, length: matching.length - 1),
        for (final bytes in [
          _diagnostic(index: 0),
          _diagnostic(index: 2),
          _diagnostic(index: 0xffffffff),
          _diagnostic(kind: 3),
          _diagnostic(status: -104),
          _diagnostic(reserved: 1),
          _diagnostic(reason: [0xff]),
          _diagnostic(reason: [10, 65]),
        ])
          (bytes: bytes, length: bytes.length),
      ];
      for (final diagnostic in cases) {
        final transport = FfiMeasurementTransport(
          bindings: _MeasurementHost(
            recordStatuses: [0, -105],
            diagnostic: diagnostic,
          ),
        );
        expect(
          () => transport.measureButtonBatch(requests),
          throwsA(
            isA<NativelyHostException>()
                .having((error) => error.errorCode, 'status', -105)
                .having(
                  (error) => error.toString(),
                  'diagnostic',
                  allOf(
                    contains('record 2 of 2'),
                    isNot(contains('Native reason:')),
                  ),
                ),
          ),
        );
      }

      final successful = FfiMeasurementTransport(
        bindings: _MeasurementHost(
          recordStatuses: [0, 0],
          diagnostic: (bytes: matching, length: matching.length),
        ),
      );
      expect(successful.measureButtonBatch(requests), hasLength(2));
    },
  );
}
