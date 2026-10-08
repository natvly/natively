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
