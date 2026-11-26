import 'dart:convert';
import 'dart:ffi';
import 'dart:typed_data';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:test/test.dart';

class _Bindings implements NativelyFfiBindings {
  _Bindings({this.status = 0, this.responseVersion = 27});

  final int status;
  final int responseVersion;
  Uint8List? request;

  @override
  NativeMeasureTextFn get measureText =>
      (input, inputLength, output, capacity, outputLength) {
        request = Uint8List.fromList(input.asTypedList(inputLength));
        if (status != 0) return status;
        expect(capacity, 24);
        final data = ByteData.sublistView(output.asTypedList(capacity))
          ..setUint32(0, 0x5254414e, Endian.little)
          ..setUint32(4, responseVersion, Endian.little)
          ..setUint32(8, 1, Endian.little)
          ..setUint32(12, 8, Endian.little)
          ..setFloat64(16, 70, Endian.little);
        outputLength.value = data.lengthInBytes;
        return 0;
      };

  @override
  NativeMeasureTextWithDiagnosticsFn? get measureTextWithDiagnostics => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const configuration = '[0,true,false,[["Accueil",null,"glyph",true]]]';

  test('v27 keeps the width, height offer and full UTF-8 configuration', () {
    final bindings = _Bindings();
    final transport = FfiMeasurementTransport(bindings: bindings);
    expect(
      transport.measureNavigationBar(
        width: 540,
        maxHeight: double.infinity,
        configuration: configuration,
      ),
      70,
    );
    final bytes = bindings.request!;
    final header = ByteData.sublistView(bytes);
    expect(bytes.take(4), [0x4e, 0x41, 0x54, 0x4d]);
    expect(header.getUint32(4, Endian.little), 27);
    expect(header.getUint32(8, Endian.little), 1);
    expect(header.getUint32(12, Endian.little), bytes.length - 16);
    expect(header.getFloat64(16, Endian.little), 540);
    expect(header.getFloat64(24, Endian.little), -1);
    expect(utf8.decode(bytes.sublist(32)), configuration);
  });

  test('an older host fails explicitly and unknown result versions reject', () {
    for (final (bindings, error) in [
      (_Bindings(status: -4), isA<NativelyHostException>()),
      (_Bindings(responseVersion: 26), isA<FormatException>()),
    ]) {
      final transport = FfiMeasurementTransport(bindings: bindings);
      expect(
        () => transport.measureNavigationBar(
          width: 540,
          maxHeight: 800,
          configuration: configuration,
        ),
        throwsA(error),
      );
    }
  });
}
