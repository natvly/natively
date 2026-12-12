import 'dart:convert';
import 'dart:typed_data';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:test/test.dart';

void main() {
  Uint8List encode(NativeValue value) =>
      const BinaryMutationBatchEncoder().encode(
        MutationBatch([
          SetPropertyMutation(
            id: const NativeNodeId(1),
            name: 'c',
            value: value,
          ),
        ]),
      );
  NativeValue decode(Uint8List bytes) =>
      (const BinaryMutationBatchDecoder().decode(bytes).mutations.single
              as SetPropertyMutation)
          .value;

  test('legacy ARGB retains its exact existing byte format', () {
    expect(encode(const NativeValue.color(0xff123456)).sublist(16), [
      7,
      1,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      1,
      0,
      99,
      7,
      0x56,
      0x34,
      0x12,
      0xff,
    ]);
  });

  test('lossless color is tag 9, u32 length and canonical UTF8 data', () {
    const color = Color.from(
      alpha: .5,
      red: .123456,
      green: .2,
      blue: .3,
      colorSpace: ColorSpace.displayP3,
    );
    final bytes = encode(const NativeValue.colorValue(color));
    expect(bytes[28], 9);
    final count = ByteData.sublistView(bytes).getUint32(29, Endian.little);
    expect(count, bytes.length - 33);
    expect(jsonDecode(utf8.decode(bytes.sublist(33))), [
      1,
      0,
      2,
      .5,
      .123456,
      .2,
      .3,
    ]);
    expect(decode(bytes), const NativeValue.colorValue(color));
  });

  test('mixed attributed runs preserve precise and legacy colors', () {
    const precise = Color.from(
      alpha: .5,
      red: .25,
      green: .75,
      blue: 1,
      colorSpace: ColorSpace.displayP3,
    );
    const value = NativeValue.attributedText(
      NativeAttributedText(
        text: 'ab',
        runs: [
          NativeTextRun(start: 0, end: 1, color: 0xff102030),
          NativeTextRun(start: 1, end: 2, colorValue: precise),
        ],
      ),
    );
    final bytes = encode(value);
    expect(bytes[28], 10);
    expect(decode(bytes), value);
  });

  test('legacy attributed runs keep tag 8', () {
    const value = NativeValue.attributedText(
      NativeAttributedText(
        text: 'a',
        runs: [NativeTextRun(start: 0, end: 1, color: 0xff102030)],
      ),
    );
    expect(encode(value)[28], 8);
    expect(decode(encode(value)), value);
  });

  test(
    'swatch-backed declarations and mixed run spellings retain paint identity',
    () {
      const role = Color.iosSystem(IOSSystemColor.label, fallback: Colors.grey);
      const value = NativeValue.colorValue(role);
      final roundTrip = decode(encode(value));
      expect(roundTrip, value);
      expect(roundTrip.hashCode, value.hashCode);
      const text = NativeValue.attributedText(
        NativeAttributedText(
          text: 'ab',
          runs: [
            NativeTextRun(start: 0, end: 1, colorValue: Colors.red),
            NativeTextRun(start: 1, end: 2, colorValue: role),
          ],
        ),
      );
      final decodedText = decode(encode(text));
      expect(decodedText, text);
      expect(decodedText.hashCode, text.hashCode);
    },
  );

  test(
    'adaptive color stays a declaration, malformed/truncated records fail',
    () {
      const color = Color.iosSystem(
        IOSSystemColor.label,
        fallback: Color(0xffabcdef),
      );
      final bytes = encode(const NativeValue.colorValue(color));
      expect(decode(bytes), const NativeValue.colorValue(color));
      final malformed = Uint8List.fromList(bytes);
      malformed[33] = 123; // invalid JSON object start in place of array
      expect(
        () => decode(malformed),
        throwsA(isA<NativelyWireFormatException>()),
      );
      final truncated = Uint8List.fromList(bytes.sublist(0, bytes.length - 1));
      expect(
        () => decode(truncated),
        throwsA(isA<NativelyWireFormatException>()),
      );
    },
  );
}
