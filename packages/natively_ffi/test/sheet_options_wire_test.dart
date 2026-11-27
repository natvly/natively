import 'dart:typed_data';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:test/test.dart';

void main() {
  const identity = NavigationTransactionIdentity(1, 2, 3, 0);
  final configured = NavigationPresentation.sheet(
    ios: IOSSheetOptions(prefersGrabberVisible: true),
    android: AndroidSheetOptions(
      initialState: AndroidSheetState.expanded,
      fitToContents: false,
    ),
  );
  NativeNavigationPresentation descriptor(NavigationPresentation kind) =>
      NativeNavigationPresentation(
        lifetimeId: 2,
        presentationId: 2,
        rootNodeId: 20,
        presenterId: 1,
        kind: kind,
      );
  NativeNavigationCommand command(NavigationPresentation kind) =>
      NativeNavigationCommand.prepare(identity, [
        NativeNavigationEdit.insert(index: 1, presentation: descriptor(kind)),
      ]);

  test('default sheet preserves action one and exact legacy length', () {
    final bytes = NativeNavigationCodec.encodeCommand(
      command(const NavigationPresentation.sheet()),
    );
    expect(bytes.length, 77);
    expect(bytes[0], 1);
    expect(bytes.last, 2);
    expect(
      NativeNavigationCodec.encodeCommand(
        command(
          NavigationPresentation.sheet(
            ios: IOSSheetOptions(),
            android: AndroidSheetOptions(),
          ),
        ),
      ),
      bytes,
    );
  });

  test(
    'configured sheet has separate action and independently specified payload',
    () {
      final bytes = NativeNavigationCodec.encodeCommand(command(configured));
      expect(bytes[0], 8);
      expect(bytes.length, 88);
      expect(ByteData.sublistView(bytes).getUint32(77, Endian.little), 7);
      // iOS bit 2=true; Android bits 0,1 = expanded,false. No default flags.
      expect(bytes.sublist(81), [4, 0, 1, 3, 0, 1, 0]);
      expect(NativeNavigationCodec.decodeCommand(bytes), command(configured));
      for (var length = 0; length < bytes.length; length++) {
        expect(
          () => NativeNavigationCodec.decodeCommand(bytes.sublist(0, length)),
          throwsA(isA<Exception>()),
        );
      }
      final unknown = Uint8List.fromList(bytes)..[82] = 128;
      expect(
        () => NativeNavigationCodec.decodeCommand(unknown),
        throwsA(isA<Exception>()),
      );
    },
  );

  test('settlement v3 carries exact options and v1 remains unchanged', () {
    const page = NativeNavigationPresentation(
      lifetimeId: 1,
      presentationId: 1,
      rootNodeId: 10,
      presenterId: 0,
      kind: NavigationPresentation.page,
    );
    final event = NativeNavigationEvent.settled(
      identity,
      NavigationOutcome.committed,
      1,
      0,
      [page, descriptor(configured)],
    );
    final bytes = NativeNavigationCodec.encodeEvent(event);
    expect(bytes[0], 3);
    expect(bytes.length, 139);
    expect(NativeNavigationCodec.decodeEvent(bytes), event);
    final invalidKind = Uint8List.fromList(bytes)..[2] = 2;
    expect(
      () => NativeNavigationCodec.decodeEvent(invalidKind),
      throwsA(isA<Exception>()),
    );
  });

  test(
    'shared options append a versioned suffix and preserve authored selection',
    () {
      final presentation = NavigationPresentation.sheet(
        stops: [SheetStop.height(120), SheetStop.fraction(0.5), SheetStop.full],
        initialStop: SheetStop.fraction(0.5),
      );
      final bytes = NativeNavigationCodec.encodeCommand(command(presentation));
      expect(bytes[0], 8);
      expect(ByteData.sublistView(bytes).getUint32(77, Endian.little), 27);
      expect(bytes.sublist(81), [
        0, 0, 0, 0, // Omitted iOS and Android options.
        1, 0, 3, 2, // Extension v1, no override, three stops, second selected.
        2, 0, 0, 0, 0, 0, 0, 0x5e, 0x40, // Fixed 120.
        3, 0, 0, 0, 0, 0, 0, 0xe0, 0x3f, // Fraction 0.5.
        1, // Full.
      ]);
      expect(NativeNavigationCodec.decodeCommand(bytes), command(presentation));
      expect(
        () => NativeNavigationCodec.decodeCommand(
          Uint8List.fromList(bytes)..[85] = 2,
        ),
        throwsA(isA<Exception>()),
      );
      expect(
        () => NativeNavigationCodec.decodeCommand(
          Uint8List.fromList(bytes)..[88] = 4,
        ),
        throwsA(isA<Exception>()),
      );
      expect(
        () => NativeNavigationCodec.decodeCommand(
          Uint8List.fromList(bytes)..[89] = 99,
        ),
        throwsA(isA<Exception>()),
      );

      const page = NativeNavigationPresentation(
        lifetimeId: 1,
        presentationId: 1,
        rootNodeId: 10,
        presenterId: 0,
        kind: NavigationPresentation.page,
      );
      final event = NativeNavigationEvent.settled(
        identity,
        NavigationOutcome.committed,
        1,
        0,
        [page, descriptor(presentation)],
      );
      expect(
        NativeNavigationCodec.decodeEvent(
          NativeNavigationCodec.encodeEvent(event),
        ),
        event,
      );
    },
  );

  test(
    'shared suffix carries Android override even without legacy option bits',
    () {
      final presentation = NavigationPresentation.sheet(
        stops: const [SheetStop.full],
        android: AndroidSheetOptions(useSharedStops: false),
      );
      final bytes = NativeNavigationCodec.encodeCommand(command(presentation));
      expect(bytes.sublist(81), [0, 0, 0, 0, 1, 1, 1, 0, 1]);
      expect(NativeNavigationCodec.decodeCommand(bytes), command(presentation));
    },
  );
}
