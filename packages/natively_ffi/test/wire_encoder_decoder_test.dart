// Unit tests for binary wire encoder and decoder.
//
// Conforms to docs/FFI_ABI.md and docs/TESTING.md.

import 'dart:typed_data';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:test/test.dart';

void main() {
  const encoder = BinaryMutationBatchEncoder();
  const decoder = BinaryMutationBatchDecoder();

  group('BinaryMutationBatchEncoder & Decoder', () {
    test('encodes and decodes an empty batch', () {
      final bytes = encoder.encode(MutationBatch.empty);

      expect(bytes.length, equals(nativelyWireHeaderLength));
      final byteData = ByteData.sublistView(bytes);
      expect(byteData.getUint32(0, Endian.little), equals(nativelyWireMagic));
      expect(
        byteData.getUint32(4, Endian.little),
        equals(nativelyWireAbiVersion),
      );
      expect(byteData.getUint32(8, Endian.little), equals(0)); // mutation count
      expect(
        byteData.getUint32(12, Endian.little),
        equals(0),
      ); // payload length

      final decoded = decoder.decode(bytes);
      expect(decoded.isEmpty, isTrue);
      expect(decoded.length, equals(0));
    });

    test('deterministic encoding produces byte-for-byte identical output', () {
      final batch = MutationBatch([
        const CreateNodeMutation(
          id: NativeNodeId(42),
          viewType: NativeViewType('container'),
        ),
        const SetFrameMutation(
          id: NativeNodeId(42),
          frame: Rect.fromLTWH(10, 20, 300, 400),
        ),
        const SetPropertyMutation(
          id: NativeNodeId(42),
          name: 'backgroundColor',
          value: NativeValue.color(0xFF112233),
        ),
      ]);

      final bytes1 = encoder.encode(batch);
      final bytes2 = encoder.encode(batch);

      expect(bytes1, equals(bytes2));
    });

    test('roundtrips every canonical mutation opcode and property type', () {
      final batch = MutationBatch([
        // Stage 1: UNREGISTER_EVENT
        const UnregisterEventMutation(id: NativeNodeId(10), eventType: 'tap'),
        // Stage 2: REMOVE_CHILD
        const RemoveChildMutation(
          parentId: NativeNodeId(1),
          childId: NativeNodeId(10),
        ),
        // Stage 3: DELETE_NODE
        const DeleteNodeMutation(id: NativeNodeId(99)),
        // Stage 4: CREATE_NODE
        const CreateNodeMutation(
          id: NativeNodeId(42),
          viewType: NativeViewType('container'),
        ),
        // Stage 5: SET_FRAME (normal, zero, fractional, negative position)
        const SetFrameMutation(
          id: NativeNodeId(42),
          frame: Rect.fromLTWH(-15.5, 20.25, 320.0, 480.75),
        ),
        // Stage 6: SET_PROPERTY with all supported value types
        const SetPropertyMutation(
          id: NativeNodeId(42),
          name: 'clearMe',
          value: NativeValue.nullValue(),
        ),
        const SetPropertyMutation(
          id: NativeNodeId(42),
          name: 'isVisible',
          value: NativeValue.bool(true),
        ),
        const SetPropertyMutation(
          id: NativeNodeId(42),
          name: 'count',
          value: NativeValue.int(-9223372036854775807),
        ),
        const SetPropertyMutation(
          id: NativeNodeId(42),
          name: 'opacity',
          value: NativeValue.double(0.875),
        ),
        const SetPropertyMutation(
          id: NativeNodeId(42),
          name: 'title',
          value: NativeValue.string('Hello, Natively! 🚀 日本語'),
        ),
        const SetPropertyMutation(
          id: NativeNodeId(42),
          name: 'bounds',
          value: NativeValue.rect(Rect.fromLTWH(1.5, 2.5, 30.5, 40.5)),
        ),
        const SetPropertyMutation(
          id: NativeNodeId(42),
          name: 'preferredSize',
          value: NativeValue.size(Size(100.25, 200.75)),
        ),
        const SetPropertyMutation(
          id: NativeNodeId(42),
          name: 'backgroundColor',
          value: NativeValue.color(0xAABBCCDD),
        ),
        const SetPropertyMutation(
          id: NativeNodeId(42),
          name: 'richText',
          value: NativeValue.attributedText(
            NativeAttributedText(
              text: 'Hello 🚀 Natively',
              runs: [
                NativeTextRun(start: 0, end: 5, fontSize: 16.0),
                NativeTextRun(
                  start: 6,
                  end: 17,
                  fontSize: 20.0,
                  fontWeight: 700,
                  fontStyle: 1,
                  fontFamily: 'Helvetica',
                  color: 0xFF112233,
                ),
              ],
            ),
          ),
        ),
        // Stage 7: REGISTER_EVENT
        const RegisterEventMutation(id: NativeNodeId(42), eventType: 'tap'),
        // Stage 8: MOVE_CHILD
        const MoveChildMutation(
          parentId: NativeNodeId(1),
          childId: NativeNodeId(42),
          newIndex: 3,
        ),
        // Stage 9: INSERT_CHILD
        const InsertChildMutation(
          parentId: NativeNodeId(1),
          childId: NativeNodeId(42),
          index: 0,
        ),
        // Stage 10: SCROLL_TO
        const ScrollToMutation(
          id: NativeNodeId(42),
          offset: 1250.5,
          animated: true,
        ),
        // Stage 11: ENSURE_VISIBLE
        const EnsureVisibleMutation(
          id: NativeNodeId(42),
          descendantRect: Rect.fromLTWH(20, 980, 280, 48),
          scrollPadding: EdgeInsets.all(20),
          viewportInsets: EdgeInsets.only(bottom: 320),
          animated: true,
          duration: Duration(milliseconds: 250),
          curveId: 3,
        ),
      ]);

      final bytes = encoder.encode(batch);
      final decoded = decoder.decode(bytes);

      expect(decoded.length, equals(batch.length));
      for (var i = 0; i < batch.length; i++) {
        expect(
          decoded[i],
          equals(batch[i]),
          reason: 'Mismatch at mutation index $i',
        );
      }
      expect(decoded, equals(batch));
    });

    group('Malformed buffer rejection', () {
      test('rejects buffer shorter than 16 bytes', () {
        expect(
          () => decoder.decode(Uint8List(15)),
          throwsA(isA<NativelyWireFormatException>()),
        );
      });

      test('rejects invalid magic', () {
        final bytes = encoder.encode(MutationBatch.empty);
        bytes[0] = 0x00; // corrupt magic
        expect(
          () => decoder.decode(bytes),
          throwsA(
            isA<NativelyWireFormatException>().having(
              (e) => e.message,
              'message',
              contains('Invalid wire magic'),
            ),
          ),
        );
      });

      test('rejects preceding, future and unknown ABI versions', () {
        for (final version in [8, 10, 99]) {
          final bytes = encoder.encode(MutationBatch.empty);
          ByteData.sublistView(bytes).setUint32(4, version, Endian.little);
          expect(
            () => decoder.decode(bytes),
            throwsA(
              isA<NativelyWireFormatException>().having(
                (e) => e.message,
                'message',
                contains('Unsupported ABI version'),
              ),
            ),
          );
        }
      });

      test('rejects buffer length mismatch', () {
        final bytes = encoder.encode(MutationBatch.empty);
        final oversized = Uint8List(bytes.length + 4);
        oversized.setAll(0, bytes);
        expect(
          () => decoder.decode(oversized),
          throwsA(
            isA<NativelyWireFormatException>().having(
              (e) => e.message,
              'message',
              contains('Buffer length mismatch'),
            ),
          ),
        );
      });

      test('rejects truncated mutation record', () {
        final batch = MutationBatch([
          const CreateNodeMutation(
            id: NativeNodeId(1),
            viewType: NativeViewType('container'),
          ),
        ]);
        final validBytes = encoder.encode(batch);
        // Truncate the buffer by 2 bytes
        final truncated = validBytes.sublist(0, validBytes.length - 2);
        // Fix header payloadLength to match truncated length so it gets past header check
        ByteData.sublistView(
          truncated,
        ).setUint32(12, truncated.length - 16, Endian.little);

        expect(
          () => decoder.decode(truncated),
          throwsA(isA<NativelyWireFormatException>()),
        );
      });

      test('rejects unknown opcode', () {
        final batch = MutationBatch([
          const DeleteNodeMutation(id: NativeNodeId(1)),
        ]);
        final bytes = encoder.encode(batch);
        bytes[16] = 0xFE; // Unknown opcode at start of first record
        expect(
          () => decoder.decode(bytes),
          throwsA(
            isA<NativelyWireFormatException>().having(
              (e) => e.message,
              'message',
              contains('Unknown mutation opcode'),
            ),
          ),
        );
      });

      test('rejects unknown property value tag', () {
        final batch = MutationBatch([
          const SetPropertyMutation(
            id: NativeNodeId(1),
            name: 'test',
            value: NativeValue.bool(true),
          ),
        ]);
        final bytes = encoder.encode(batch);
        // Find property value tag offset: 16 (header) + 1 (opcode) + 8 (id) + 2 (nameLen) + 4 ("test") = offset 31
        bytes[31] = 0xEE; // Invalid value tag
        expect(
          () => decoder.decode(bytes),
          throwsA(
            isA<NativelyWireFormatException>().having(
              (e) => e.message,
              'message',
              contains('Unknown value type tag'),
            ),
          ),
        );
      });

      test('rejects non-canonical boolean property byte', () {
        final batch = MutationBatch([
          const SetPropertyMutation(
            id: NativeNodeId(1),
            name: 'flag',
            value: NativeValue.bool(true),
          ),
        ]);
        final bytes = encoder.encode(batch);
        // Header (16) + Opcode (1) + NodeId (8) + NameLen (2) + "flag" (4) + ValueTag (1) = offset 32 (the bool value byte)
        expect(bytes[32], equals(1));
        bytes[32] = 0x02; // Non-canonical bool byte
        expect(
          () => decoder.decode(bytes),
          throwsA(
            isA<NativelyWireFormatException>().having(
              (e) => e.message,
              'message',
              contains('Invalid boolean byte 2'),
            ),
          ),
        );
      });

      test('rejects non-finite double property value', () {
        final batch = MutationBatch([
          const SetPropertyMutation(
            id: NativeNodeId(1),
            name: 'val',
            value: NativeValue.double(1.0),
          ),
        ]);
        final bytes = encoder.encode(batch);
        // Header (16) + Opcode (1) + NodeId (8) + NameLen (2) + "val" (3) + ValueTag (1) = offset 31
        final byteData = ByteData.sublistView(bytes);
        byteData.setFloat64(31, double.nan, Endian.little);
        expect(
          () => decoder.decode(bytes),
          throwsA(
            isA<NativelyWireFormatException>().having(
              (e) => e.message,
              'message',
              contains('Invalid non-finite double value'),
            ),
          ),
        );

        byteData.setFloat64(31, double.infinity, Endian.little);
        expect(
          () => decoder.decode(bytes),
          throwsA(
            isA<NativelyWireFormatException>().having(
              (e) => e.message,
              'message',
              contains('Invalid non-finite double value'),
            ),
          ),
        );
      });

      test('attributed text wire omits color bytes when hasColor is zero', () {
        final batch = MutationBatch([
          const SetPropertyMutation(
            id: NativeNodeId(1),
            name: 'text',
            value: NativeValue.attributedText(
              NativeAttributedText(
                text: 'A',
                runs: [
                  NativeTextRun(
                    start: 0,
                    end: 1,
                    fontSize: 14,
                    fontWeight: 400,
                    fontStyle: 0,
                    fontFamily: 'F',
                  ),
                ],
              ),
            ),
          ),
        ]);

        final bytes = encoder.encode(batch);
        final data = ByteData.sublistView(bytes);
        var offset = nativelyWireHeaderLength;

        expect(data.getUint8(offset), NativeOpcode.setProperty.code);
        offset += 1 + 8;
        final nameLength = data.getUint16(offset, Endian.little);
        offset += 2 + nameLength;
        expect(data.getUint8(offset), NativeValueTag.attributedTextType.code);
        offset += 1;
        final textLength = data.getUint16(offset, Endian.little);
        offset += 2 + textLength;
        expect(data.getUint16(offset, Endian.little), 1);
        offset += 2;

        expect(data.getUint32(offset, Endian.little), 0);
        expect(data.getUint32(offset + 4, Endian.little), 1);
        expect(data.getFloat64(offset + 8, Endian.little), 14);
        expect(data.getUint16(offset + 16, Endian.little), 400);
        expect(data.getUint8(offset + 18), 0);
        expect(data.getUint8(offset + 19), 0); // hasColor
        offset += 20;

        // Native wire contract places familyLength immediately after
        // hasColor when no colour is present. There are no four placeholder
        // colour bytes in this case.
        expect(data.getUint16(offset, Endian.little), 1);
        offset += 2;
        expect(data.getUint8(offset), 'F'.codeUnitAt(0));
        offset += 1;
        expect(offset, bytes.length);
      });

      test('rejects negative rect geometry in property value', () {
        final batch = MutationBatch([
          const SetPropertyMutation(
            id: NativeNodeId(1),
            name: 'rect',
            value: NativeValue.rect(Rect.fromLTWH(0, 0, 10, 10)),
          ),
        ]);
        final bytes = encoder.encode(batch);
        // Header (16) + Opcode (1) + NodeId (8) + NameLen (2) + "rect" (4) + ValueTag (1) = offset 32
        // Rect: left (8), top (8), width (8), height (8) -> width is offset 32 + 16 = 48
        final byteData = ByteData.sublistView(bytes);
        byteData.setFloat64(48, -5.0, Endian.little); // Negative width
        expect(
          () => decoder.decode(bytes),
          throwsA(
            isA<NativelyWireFormatException>().having(
              (e) => e.message,
              'message',
              contains('Invalid rect geometry'),
            ),
          ),
        );
      });

      test('rejects negative size geometry in property value', () {
        final batch = MutationBatch([
          const SetPropertyMutation(
            id: NativeNodeId(1),
            name: 'size',
            value: NativeValue.size(Size(10, 10)),
          ),
        ]);
        final bytes = encoder.encode(batch);
        // Header (16) + Opcode (1) + NodeId (8) + NameLen (2) + "size" (4) + ValueTag (1) = offset 32
        // Size: width (8), height (8) -> height is offset 32 + 8 = 40
        final byteData = ByteData.sublistView(bytes);
        byteData.setFloat64(40, -1.0, Endian.little); // Negative height
        expect(
          () => decoder.decode(bytes),
          throwsA(
            isA<NativelyWireFormatException>().having(
              (e) => e.message,
              'message',
              contains('Invalid size geometry'),
            ),
          ),
        );
      });

      test(
        'encodes and decodes ScrollToMutation with animated false and true',
        () {
          final batch = MutationBatch([
            const ScrollToMutation(
              id: NativeNodeId(101),
              offset: 0.0,
              animated: false,
            ),
            const ScrollToMutation(
              id: NativeNodeId(102),
              offset: 450.75,
              animated: true,
              duration: Duration(milliseconds: 350),
              curveId: 4,
            ),
          ]);
          final bytes = encoder.encode(batch);
          final decoded = decoder.decode(bytes);
          expect(decoded.length, equals(2));
          expect(decoded[0], equals(batch[0]));
          expect(decoded[1], equals(batch[1]));
          final m1 = decoded[1] as ScrollToMutation;
          expect(m1.duration, equals(const Duration(milliseconds: 350)));
          expect(m1.curveId, equals(4));
        },
      );

      test('rejects negative or non-finite offset in ScrollToMutation', () {
        expect(
          () => ScrollToMutation(id: const NativeNodeId(1), offset: -1.0),
          throwsA(isA<AssertionError>()),
        );
        expect(
          () => ScrollToMutation(id: const NativeNodeId(1), offset: double.nan),
          throwsA(isA<AssertionError>()),
        );
        expect(
          () => ScrollToMutation(
            id: const NativeNodeId(1),
            offset: 10.0,
            curveId: 5,
          ),
          throwsA(isA<AssertionError>()),
        );

        final negDurationBatch = MutationBatch([
          const ScrollToMutation(
            id: NativeNodeId(1),
            offset: 10.0,
            animated: true,
            duration: Duration(milliseconds: -10),
          ),
        ]);
        expect(
          () => encoder.encode(negDurationBatch),
          throwsA(isA<ArgumentError>()),
        );
      });

      test('encodes the complete EnsureVisibleMutation payload', () {
        const mutation = EnsureVisibleMutation(
          id: NativeNodeId(77),
          descendantRect: Rect.fromLTWH(5, 280, 90, 40),
          scrollPadding: EdgeInsets.fromLTRB(10, 20, 30, 40),
          viewportInsets: EdgeInsets.fromLTRB(1, 2, 3, 80),
          animated: true,
          duration: Duration(milliseconds: 250),
          curveId: 3,
        );
        final decoded = decoder.decode(
          encoder.encode(MutationBatch([mutation])),
        );
        expect(decoded.mutations, equals([mutation]));
      });

      test('CORRECT_SCROLL_OFFSET is a relative 17-byte record', () {
        const mutation = CorrectScrollOffsetMutation(
          id: NativeNodeId(77),
          delta: -560.5,
        );
        final bytes = encoder.encode(MutationBatch([mutation]));
        final data = ByteData.sublistView(bytes);
        expect(data.getUint32(4, Endian.little), 9);
        expect(data.getUint32(12, Endian.little), 17);
        expect(data.getUint8(16), 0x0E);
        expect(data.getUint64(17, Endian.little), 77);
        expect(data.getFloat64(25, Endian.little), -560.5);
        expect(decoder.decode(bytes).mutations, equals([mutation]));
      });

      test('CORRECT_SCROLL_OFFSET rejects a non-finite delta', () {
        for (final delta in [double.nan, double.infinity]) {
          expect(
            () => encoder.encode(
              MutationBatch([
                CorrectScrollOffsetMutation(
                  id: const NativeNodeId(1),
                  delta: delta,
                ),
              ]),
            ),
            throwsArgumentError,
          );
          final bytes = Uint8List(nativelyWireHeaderLength + 17);
          final data = ByteData.sublistView(bytes);
          data.setUint32(0, nativelyWireMagic, Endian.little);
          data.setUint32(4, nativelyWireAbiVersion, Endian.little);
          data.setUint32(8, 1, Endian.little);
          data.setUint32(12, 17, Endian.little);
          data.setUint8(16, NativeOpcode.correctScrollOffset.code);
          data.setUint64(17, 1, Endian.little);
          data.setFloat64(25, delta, Endian.little);
          expect(
            () => decoder.decode(bytes),
            throwsA(isA<NativelyWireFormatException>()),
          );
        }
      });

      test('decoder rejects negative scroll offset in wire bytes', () {
        const payloadLength = 1 + 8 + 8 + 1;
        final bytes = Uint8List(nativelyWireHeaderLength + payloadLength);
        final data = ByteData.sublistView(bytes);
        data.setUint32(0, nativelyWireMagic, Endian.little);
        data.setUint32(4, nativelyWireAbiVersion, Endian.little);
        data.setUint32(8, 1, Endian.little);
        data.setUint32(12, payloadLength, Endian.little);

        var offset = nativelyWireHeaderLength;
        data.setUint8(offset, NativeOpcode.scrollTo.code);
        offset += 1;
        data.setUint64(offset, 42, Endian.little);
        offset += 8;
        data.setFloat64(offset, -15.0, Endian.little);
        offset += 8;
        data.setUint8(offset, 0);

        expect(
          () => decoder.decode(bytes),
          throwsA(
            isA<NativelyWireFormatException>().having(
              (e) => e.message,
              'message',
              contains('Invalid scroll offset'),
            ),
          ),
        );
      });

      test('decoder rejects truncated animated scrollTo payload', () {
        // Missing durationMicros and curveId
        const payloadLength = 1 + 8 + 8 + 1;
        final bytes = Uint8List(nativelyWireHeaderLength + payloadLength);
        final data = ByteData.sublistView(bytes);
        data.setUint32(0, nativelyWireMagic, Endian.little);
        data.setUint32(4, nativelyWireAbiVersion, Endian.little);
        data.setUint32(8, 1, Endian.little);
        data.setUint32(12, payloadLength, Endian.little);

        var offset = nativelyWireHeaderLength;
        data.setUint8(offset, NativeOpcode.scrollTo.code);
        offset += 1;
        data.setUint64(offset, 42, Endian.little);
        offset += 8;
        data.setFloat64(offset, 150.0, Endian.little);
        offset += 8;
        data.setUint8(offset, 1); // animated = true, but no duration/curve!

        expect(
          () => decoder.decode(bytes),
          throwsA(isA<NativelyWireFormatException>()),
        );
      });

      test('decoder rejects unknown curveId in wire bytes', () {
        const payloadLength = 1 + 8 + 8 + 1 + 4 + 1;
        final bytes = Uint8List(nativelyWireHeaderLength + payloadLength);
        final data = ByteData.sublistView(bytes);
        data.setUint32(0, nativelyWireMagic, Endian.little);
        data.setUint32(4, nativelyWireAbiVersion, Endian.little);
        data.setUint32(8, 1, Endian.little);
        data.setUint32(12, payloadLength, Endian.little);

        var offset = nativelyWireHeaderLength;
        data.setUint8(offset, NativeOpcode.scrollTo.code);
        offset += 1;
        data.setUint64(offset, 42, Endian.little);
        offset += 8;
        data.setFloat64(offset, 150.0, Endian.little);
        offset += 8;
        data.setUint8(offset, 1); // animated = true
        offset += 1;
        data.setUint32(offset, 300000, Endian.little); // 300ms
        offset += 4;
        data.setUint8(offset, 99); // Invalid curveId > 4

        expect(
          () => decoder.decode(bytes),
          throwsA(
            isA<NativelyWireFormatException>().having(
              (e) => e.message,
              'message',
              contains('curve'),
            ),
          ),
        );
      });
    });
  });
}
