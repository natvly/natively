import 'dart:typed_data';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:test/test.dart';

Uint8List hex(String value) => Uint8List.fromList([
  for (final byte in value.trim().split(RegExp(r'\s+')))
    int.parse(byte, radix: 16),
]);

void main() {
  const identity = NavigationTransactionIdentity(1, 2, 3, 0);
  test('stock alert prepare carries an explicit zero action count', () {
    final command = NativeNavigationCommand.prepare(identity, [
      NativeNavigationEdit.insert(
        index: 1,
        presentation: NativeNavigationPresentation(
          lifetimeId: 2,
          presentationId: 8,
          rootNodeId: 101,
          presenterId: 7,
          kind: nativeStockDialogPresentation(
            NativeStockDialog(
              title: null,
              message: 'Live',
              dismissible: true,
              actions: const [],
            ),
          ),
        ),
      ),
    ]);
    final bytes = NativeNavigationCodec.encodeCommand(command);
    expect(bytes.first, 8);
    expect(
      bytes.sublist(bytes.length - 17),
      hex('0d 00 00 00 00 00 00 90 05 04 00 4c 69 76 65 00 00'),
    );
    expect(NativeNavigationCodec.decodeCommand(bytes), command);
    expect(
      () => NativeNavigationCodec.decodeCommand(bytes..[bytes.length - 2] = 1),
      throwsFormatException,
    );
  });
  test(
    'stock alert prepare reserves the native descriptor without Dart values',
    () {
      final command = NativeNavigationCommand.prepare(identity, [
        NativeNavigationEdit.insert(
          index: 1,
          presentation: NativeNavigationPresentation(
            lifetimeId: 2,
            presentationId: 8,
            rootNodeId: 101,
            presenterId: 7,
            kind: nativeStockDialogPresentation(
              NativeStockDialog(
                title: 'Erase',
                message: null,
                dismissible: true,
                actions: const [
                  (
                    label: 'OK',
                    style: 2,
                    enabled: true,
                    preferred: false,
                    androidButton: 1,
                  ),
                ],
              ),
            ),
          ),
        ),
      ]);
      final bytes = NativeNavigationCodec.encodeCommand(command);
      expect(bytes.first, 8);
      expect(
        bytes.sublist(bytes.length - 25),
        hex('''
        15 00 00 00  00 00 00 90 03
        05 00 45 72 61 73 65  01 00
        02 00 4f 4b 02 01 01
      '''),
      );
      expect(NativeNavigationCodec.decodeCommand(bytes), command);
      expect(
        () =>
            NativeNavigationCodec.decodeCommand(bytes..[bytes.length - 1] = 4),
        throwsFormatException,
      );
    },
  );

  test('stock action settles only as a committed native removal', () {
    const page = NativeNavigationPresentation(
      lifetimeId: 1,
      presentationId: 7,
      rootNodeId: 100,
      presenterId: 0,
      kind: NavigationPresentation.page,
    );
    final event = NativeNavigationEvent.settled(
      const NavigationTransactionIdentity(1, 2, 4, 2),
      NavigationOutcome.committed,
      3,
      0,
      [page],
      stockDialogResult: (presentationId: 8, action: 2),
    );
    final bytes = NativeNavigationCodec.encodeEvent(event);
    expect(bytes.take(3), [7, 0, 4]);
    expect(bytes.skip(bytes.length - 10), hex('08 00 00 00 00 00 00 00 02 00'));
    expect(
      NativeNavigationCodec.decodeEvent(bytes, expectedNavigatorId: 2),
      event,
    );
    expect(
      () => NativeNavigationCodec.decodeEvent(
        bytes..[bytes.length - 10] = page.presentationId,
      ),
      throwsFormatException,
    );
  });

  test('typed input settlement is distinct from plain action results', () {
    const page = NativeNavigationPresentation(
      lifetimeId: 1,
      presentationId: 7,
      rootNodeId: 100,
      presenterId: 0,
      kind: NavigationPresentation.page,
    );
    final event = NativeNavigationEvent.settled(
      const NavigationTransactionIdentity(1, 2, 4, 2),
      NavigationOutcome.committed,
      3,
      0,
      [page],
      stockDialogResult: (presentationId: 8, action: 1),
      stockDialogInput: '["é"]',
    );
    final bytes = NativeNavigationCodec.encodeEvent(event);
    expect(bytes.take(3), [8, 0, 4]);
    expect(bytes.skip(bytes.length - 10), hex('06 00 00 00 5b 22 c3 a9 22 5d'));
    expect(NativeNavigationCodec.decodeEvent(bytes), event);
    bytes[bytes.length - 10] = 7;
    expect(
      () => NativeNavigationCodec.decodeEvent(bytes),
      throwsFormatException,
    );
  });

  test('Android retained binding uses a distinct length-prefixed marker', () {
    final command = NativeNavigationCommand.prepare(identity, [
      NativeNavigationEdit.insert(
        index: 1,
        presentation: NativeNavigationPresentation(
          lifetimeId: 2,
          presentationId: 8,
          rootNodeId: 101,
          presenterId: 7,
          kind: nativeAndroidFloatingDialogPresentation(
            dismissible: true,
            binding: 'keys',
          ),
        ),
      ),
    ]);
    final bytes = NativeNavigationCodec.encodeCommand(command);
    expect(bytes.sublist(bytes.length - 11), [
      0,
      0,
      1,
      160,
      1,
      4,
      0,
      107,
      101,
      121,
      115,
    ]);
    expect(NativeNavigationCodec.decodeCommand(bytes), command);
    expect(
      () => NativeNavigationCodec.decodeCommand(bytes..[bytes.length - 6] = 5),
      throwsFormatException,
    );
  });

  for (final dismissible in [false, true]) {
    test(
      'floating Android dialog carries a native dismissal policy of $dismissible',
      () {
        final command = NativeNavigationCommand.prepare(identity, [
          NativeNavigationEdit.insert(
            index: 1,
            presentation: NativeNavigationPresentation(
              lifetimeId: 2,
              presentationId: 8,
              rootNodeId: 101,
              presenterId: 7,
              kind: nativeAndroidFloatingDialogPresentation(
                dismissible: dismissible,
              ),
            ),
          ),
        ]);
        final bytes = NativeNavigationCodec.encodeCommand(command);
        expect(bytes.first, 8);
        expect(bytes.sublist(bytes.length - 9), [
          5,
          0,
          0,
          0,
          0,
          0,
          0,
          0xa0,
          if (dismissible) 1 else 0,
        ]);
        expect(NativeNavigationCodec.decodeCommand(bytes), command);
        expect(
          () => NativeNavigationCodec.decodeCommand(
            bytes..[bytes.length - 1] = 2,
          ),
          throwsFormatException,
        );
      },
    );
  }
  test(
    'Android date range keeps a signed first day and an absent selection',
    () {
      final command = NativeNavigationCommand.prepare(identity, [
        NativeNavigationEdit.insert(
          index: 1,
          presentation: NativeNavigationPresentation(
            lifetimeId: 2,
            presentationId: 8,
            rootNodeId: 101,
            presenterId: 7,
            kind: nativeAndroidDatePickerPresentation((
              firstDay: -1,
              lastDay: 1,
              initialDay: null,
              openDay: 0,
            )),
          ),
        ),
      ]);
      final bytes = NativeNavigationCodec.encodeCommand(command);
      expect(bytes.first, 8);
      expect(
        bytes.sublist(bytes.length - 24),
        hex('''
      14 00 00 00 00 00 00 c0
      ff ff ff ff 01 00 00 00 00 00 00 80 00 00 00 00
    '''),
      );
      expect(NativeNavigationCodec.decodeCommand(bytes), command);
      expect(
        () =>
            NativeNavigationCodec.decodeCommand(bytes..[bytes.length - 4] = 2),
        throwsFormatException,
      );
    },
  );

  test('version six returns a pre-epoch day from a matching removal', () {
    final bytes = hex('''
      06 00 04 64 00 00 00
      01 00 00 00 00 00 00 00
      02 00 00 00 00 00 00 00
      04 00 00 00 00 00 00 00
      02 00 00 00 00 00 00 00
      00 03 00 00 00 00 00 00 00 00 00 00 00 01 00
      01 00 00 00 00 00 00 00
      07 00 00 00 00 00 00 00
      64 00 00 00 00 00 00 00
      00 00 00 00 00 00 00 00
      00 04 00 00 00 00 00 00 00
      08 00 00 00 00 00 00 00 ff ff ff ff
    ''');
    final event = NativeNavigationCodec.decodeEvent(bytes);
    expect(event.datePickerResult, (presentationId: 8, day: -1));
    expect(event.timePickerResult, isNull);
    expect(NativeNavigationCodec.encodeEvent(event), bytes);
    expect(
      () => NativeNavigationCodec.decodeEvent(bytes..[bytes.length - 1] = 0x7f),
      throwsFormatException,
    );
  });
  test('Android picker prepares as one exclusive configured sheet option', () {
    const time = (hour: 23, minute: 58);
    final overlay = NativeNavigationPresentation(
      lifetimeId: 2,
      presentationId: 8,
      rootNodeId: 101,
      presenterId: 7,
      kind: nativeAndroidTimePickerPresentation(time),
    );
    final command = NativeNavigationCommand.prepare(identity, [
      NativeNavigationEdit.insert(index: 1, presentation: overlay),
    ]);
    final bytes = NativeNavigationCodec.encodeCommand(command);
    expect(bytes.first, 8);
    expect(
      bytes.sublist(bytes.length - 10),
      hex('06 00 00 00 00 00 00 80 17 3a'),
    );
    expect(NativeNavigationCodec.decodeCommand(bytes), command);
    expect(
      () => NativeNavigationCodec.decodeCommand(bytes..[bytes.length - 2] = 24),
      throwsFormatException,
    );
  });

  test('version five reports exact native removal, presentation and time', () {
    final bytes = hex('''
      05 00 04 62 00 00 00
      01 00 00 00 00 00 00 00
      02 00 00 00 00 00 00 00
      04 00 00 00 00 00 00 00
      02 00 00 00 00 00 00 00
      00 03 00 00 00 00 00 00 00 00 00 00 00 01 00
      01 00 00 00 00 00 00 00
      07 00 00 00 00 00 00 00
      64 00 00 00 00 00 00 00
      00 00 00 00 00 00 00 00
      00 04 00 00 00 00 00 00 00
      08 00 00 00 00 00 00 00 17 3a
    ''');
    final event = NativeNavigationCodec.decodeEvent(bytes);
    expect(event.timePickerResult, (
      presentationId: 8,
      time: (hour: 23, minute: 58),
    ));
    expect(event.actualRevision, 3);
    expect(event.projection.single.presentationId, 7);
    expect(NativeNavigationCodec.encodeEvent(event), bytes);

    for (final (index, value) in [
      (23, 5),
      (bytes.length - 10, 7),
      (bytes.length - 1, 60),
    ]) {
      expect(
        () => NativeNavigationCodec.decodeEvent(
          Uint8List.fromList(bytes)..[index] = value,
        ),
        throwsFormatException,
      );
    }
  });
  test(
    'sheet metrics extend version one without changing observed viewport',
    () {
      const environment = NativeEnvironmentSnapshot(
        logicalWidth: 300,
        logicalHeight: 100,
        devicePixelRatio: 2,
        paddingLeft: 0,
        paddingTop: 0,
        paddingRight: 0,
        paddingBottom: 0,
        viewPaddingLeft: 0,
        viewPaddingTop: 0,
        viewPaddingRight: 0,
        viewPaddingBottom: 0,
        viewInsetsLeft: 0,
        viewInsetsTop: 0,
        viewInsetsRight: 0,
        viewInsetsBottom: 0,
        orientation: 1,
        textDirection: 1,
      );
      final legacy = NativeNavigationCodec.encodeEvent(
        NativeNavigationEvent.metrics(identity, 4, 1, environment),
      );
      expect(legacy.length, 231);
      expect(legacy[0], 1);
      expect(NativeNavigationCodec.decodeEvent(legacy).layoutOffer, isNull);
      expect(
        NativeNavigationCodec.decodeEvent(legacy).belowBarPrimaryScroll,
        isFalse,
      );

      // The only byte changed in a positive recommendation is the version.
      final belowBar = Uint8List.fromList(legacy)..[0] = 4;
      final belowBarEvent = NativeNavigationCodec.decodeEvent(belowBar);
      expect(belowBarEvent.belowBarPrimaryScroll, isTrue);
      expect(belowBarEvent.metrics!.logicalHeight, 100);
      expect(NativeNavigationCodec.encodeEvent(belowBarEvent), belowBar);
      expect(
        () => NativeNavigationCodec.decodeEvent(
          Uint8List.fromList(belowBar)..[2] = 3,
        ),
        throwsFormatException,
      );

      // Independent v2 envelope: 240-byte body and appended doubles 300/700.
      final extended = Uint8List.fromList([
        ...legacy,
        ...hex('00 00 00 00 00 c0 72 40 00 00 00 00 00 e0 85 40'),
      ]);
      extended[0] = 2;
      extended[3] = 240;
      final event = NativeNavigationCodec.decodeEvent(extended);
      expect(event.layoutOffer, (width: 300.0, height: 700.0));
      expect(event.metrics!.logicalHeight, 100);
      expect(NativeNavigationCodec.encodeEvent(event), extended);
      for (final bad in [0.0, -1.0, double.infinity, double.nan]) {
        final bytes = Uint8List.fromList(extended);
        ByteData.sublistView(bytes).setFloat64(239, bad, Endian.little);
        expect(
          () => NativeNavigationCodec.decodeEvent(bytes),
          throwsFormatException,
        );
      }
      final wrongKind = Uint8List.fromList(extended)..[2] = 3;
      expect(
        () => NativeNavigationCodec.decodeEvent(wrongKind),
        throwsFormatException,
      );
      expect(
        () => NativeNavigationCodec.decodeEvent(extended.sublist(0, 246)),
        throwsFormatException,
      );
    },
  );
  // Independently transcribed from the ABI table: action 3, 32-byte body,
  // epoch 1, Navigator 2, transaction 3, revision 0 (little endian).
  final begin = hex('''
    03 20 00 00 00
    01 00 00 00 00 00 00 00
    02 00 00 00 00 00 00 00
    03 00 00 00 00 00 00 00
    00 00 00 00 00 00 00 00
  ''');
  test('begin command matches independently specified bytes', () {
    final command = NativeNavigationCommand.begin(identity);
    expect(NativeNavigationCodec.encodeCommand(command), begin);
    expect(NativeNavigationCodec.decodeCommand(begin), command);
  });

  test('preparation failure carries an exact presentation and generation', () {
    final bytes = hex('''
      07 30 00 00 00
      01 00 00 00 00 00 00 00
      02 00 00 00 00 00 00 00
      03 00 00 00 00 00 00 00
      00 00 00 00 00 00 00 00
      04 00 00 00 00 00 00 00
      05 00 00 00 00 00 00 00
    ''');
    final command = NativeNavigationCommand.failPreparation(identity, 4, 5);

    expect(NativeNavigationCodec.encodeCommand(command), bytes);
    expect(NativeNavigationCodec.decodeCommand(bytes), command);
    expect(
      () => NativeNavigationCodec.decodeCommand(
        Uint8List.fromList(bytes)..[21] = 4,
      ),
      throwsFormatException,
    );
    expect(
      () => NativeNavigationCodec.decodeCommand(
        Uint8List.fromList(bytes)..[45] = 0,
      ),
      throwsFormatException,
    );
  });

  test('zero-edit prepare uses the existing action and count field', () {
    final bytes = hex('''
      01 22 00 00 00
      01 00 00 00 00 00 00 00
      02 00 00 00 00 00 00 00
      03 00 00 00 00 00 00 00
      00 00 00 00 00 00 00 00
      00 00
    ''');
    final command = NativeNavigationCommand.prepare(identity, const []);

    expect(NativeNavigationCodec.encodeCommand(command), bytes);
    expect(NativeNavigationCodec.decodeCommand(bytes), command);
    expect(
      () => NativeNavigationCodec.decodeCommand(
        bytes.sublist(0, bytes.length - 1),
      ),
      throwsFormatException,
    );
  });

  test('every truncated command prefix is rejected', () {
    for (var length = 0; length < begin.length; length++) {
      expect(
        () => NativeNavigationCodec.decodeCommand(begin.sublist(0, length)),
        throwsFormatException,
        reason: 'prefix length $length',
      );
    }
  });

  test(
    'unknown action, trailing bytes and invalid identities are rejected',
    () {
      for (final offset in [0, 5, 13, 21]) {
        final invalid = Uint8List.fromList(begin)..[offset] = 0;
        expect(
          () => NativeNavigationCodec.decodeCommand(invalid),
          throwsFormatException,
        );
      }
      expect(
        () => NativeNavigationCodec.decodeCommand(
          Uint8List.fromList([...begin, 0]),
        ),
        throwsFormatException,
      );
      final overflow = Uint8List.fromList(begin)..[12] = 128;
      expect(
        () => NativeNavigationCodec.decodeCommand(overflow),
        throwsFormatException,
      );
    },
  );

  test('began event has an independent versioned frame', () {
    final bytes = hex('''
      01 00 03 20 00 00 00
      01 00 00 00 00 00 00 00
      02 00 00 00 00 00 00 00
      03 00 00 00 00 00 00 00
      00 00 00 00 00 00 00 00
    ''');
    final event = NativeNavigationEvent.began(identity);
    expect(NativeNavigationCodec.encodeEvent(event), bytes);
    expect(NativeNavigationCodec.decodeEvent(bytes), event);
    expect(
      NativeNavigationCodec.decodeEvent(bytes, expectedNavigatorId: 2),
      event,
    );
    expect(
      () => NativeNavigationCodec.decodeEvent(bytes, expectedNavigatorId: 99),
      throwsFormatException,
    );
    for (var length = 0; length < bytes.length; length++) {
      expect(
        () => NativeNavigationCodec.decodeEvent(bytes.sublist(0, length)),
        throwsFormatException,
      );
    }
  });

  test('acknowledgement cannot advance a cancelled revision', () {
    expect(
      () => NativeNavigationCodec.encodeCommand(
        NativeNavigationCommand.acknowledge(
          identity,
          NavigationOutcome.cancelled,
          1,
        ),
      ),
      throwsFormatException,
    );
  });

  test('retireNavigator has only the existing identity body', () {
    final bytes = hex('''
      06 20 00 00 00
      01 00 00 00 00 00 00 00
      02 00 00 00 00 00 00 00
      03 00 00 00 00 00 00 00
      00 00 00 00 00 00 00 00
    ''');
    final command = NativeNavigationCommand.retireNavigator(identity);
    expect(NativeNavigationCodec.encodeCommand(command), bytes);
    expect(NativeNavigationCodec.decodeCommand(bytes), command);
    expect(
      () => NativeNavigationCodec.encodeCommand(
        NativeNavigationCommand.retireNavigator(
          const NavigationTransactionIdentity(1, 2, 4, 0),
        ),
      ),
      throwsFormatException,
    );
  });

  test('navigatorReleased carries independently specified sorted evidence', () {
    final bytes = hex('''
      01 00 08 32 00 00 00
      01 00 00 00 00 00 00 00
      02 00 00 00 00 00 00 00
      03 00 00 00 00 00 00 00
      00 00 00 00 00 00 00 00
      02 00
      07 00 00 00 00 00 00 00
      09 00 00 00 00 00 00 00
    ''');
    final event = NativeNavigationEvent.navigatorReleased(identity, [7, 9]);
    expect(NativeNavigationCodec.encodeEvent(event), bytes);
    expect(NativeNavigationCodec.decodeEvent(bytes), event);
    expect(
      () => NativeNavigationCodec.encodeEvent(
        NativeNavigationEvent.navigatorReleased(identity, [9, 7]),
      ),
      throwsFormatException,
    );
  });
}
