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
    'Android stop list is a platform field and preserves authored selection',
    () {
      final presentation = NavigationPresentation.sheet(
        android: AndroidSheetOptions(
          stops: [
            AndroidSheetStop.height(120),
            AndroidSheetStop.fraction(0.5),
            AndroidSheetStop.full,
          ],
          initialStop: AndroidSheetStop.fraction(0.5),
        ),
      );
      final bytes = NativeNavigationCodec.encodeCommand(command(presentation));
      expect(bytes[0], 8);
      expect(ByteData.sublistView(bytes).getUint32(77, Endian.little), 25);
      expect(bytes.sublist(81), [
        0, 0, 0, 64, // Omitted iOS and Android bit 14.
        3, 2, // Three stops, second selected.
        2, 0, 0, 0, 0, 0, 0, 0x5e, 0x40, // Fixed 120.
        3, 0, 0, 0, 0, 0, 0, 0xe0, 0x3f, // Fraction 0.5.
        1, // Full.
      ]);
      expect(NativeNavigationCodec.decodeCommand(bytes), command(presentation));
      for (final corrupt in [
        Uint8List.fromList(bytes)..[84] = 128,
        Uint8List.fromList(bytes)..[86] = 4,
        Uint8List.fromList(bytes)..[87] = 99,
      ]) {
        expect(
          () => NativeNavigationCodec.decodeCommand(corrupt),
          throwsA(isA<Exception>()),
        );
      }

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

  test('iOS content detent and Android positions encode independently', () {
    final ios = IOSSheetOptions(
      detents: const [.content, .large],
      initialDetent: .content,
    );
    final android = AndroidSheetOptions(
      stops: const [.content, .full],
      initialStop: .full,
    );
    const iosPayload = [
      3, 0, 2, // iOS bits 0 and 1, two detents.
      7, 0, 99, 111, 110, 116, 101, 110, 116, 4, // content.
      5, 0, 108, 97, 114, 103, 101, 1, // large.
      7, 0, 99, 111, 110, 116, 101, 110, 116, // selected content.
    ];
    const androidPayload = [0, 64, 2, 2, 0, 1];

    for (final (presentation, payload) in [
      (NavigationPresentation.sheet(ios: ios), [...iosPayload, 0, 0]),
      (
        NavigationPresentation.sheet(android: android),
        [0, 0, ...androidPayload],
      ),
      (
        NavigationPresentation.sheet(ios: ios, android: android),
        [...iosPayload, ...androidPayload],
      ),
    ]) {
      final bytes = NativeNavigationCodec.encodeCommand(command(presentation));
      expect(bytes.sublist(81), payload);
      expect(NativeNavigationCodec.decodeCommand(bytes), command(presentation));
    }
  });
}
