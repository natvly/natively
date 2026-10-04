import 'dart:typed_data';

import 'package:natively_native_model/natively_native_model.dart';

import 'environment_wire.dart';
import 'protocol.dart';

const _actions = {
  NativeNavigationAction.prepare: 1,
  NativeNavigationAction.contentReady: 2,
  NativeNavigationAction.begin: 3,
  NativeNavigationAction.acknowledgeSettlement: 4,
  NativeNavigationAction.queryStatus: 5,
  NativeNavigationAction.retireNavigator: 6,
};
const _edits = {
  NativeNavigationEditKind.remove: 0,
  NativeNavigationEditKind.insert: 1,
  NativeNavigationEditKind.replacePresentation: 2,
};
const _presentations = {
  NavigationPresentation.page: 0,
  NavigationPresentation.modal: 1,
  NavigationPresentation.sheet: 2,
};
const _outcomes = {
  NavigationOutcome.committed: 0,
  NavigationOutcome.cancelled: 1,
  NavigationOutcome.rolledBack: 2,
};
const _events = {
  NativeNavigationEventKind.interactionStart: 1,
  NativeNavigationEventKind.metrics: 2,
  NativeNavigationEventKind.began: 3,
  NativeNavigationEventKind.settled: 4,
  NativeNavigationEventKind.released: 5,
  NativeNavigationEventKind.fault: 6,
  NativeNavigationEventKind.status: 7,
  NativeNavigationEventKind.navigatorReleased: 8,
};
const _phases = {
  NativeNavigationPhase.preparing: 0,
  NativeNavigationPhase.begun: 1,
  NativeNavigationPhase.settled: 2,
  NativeNavigationPhase.released: 3,
  NativeNavigationPhase.unknown: 4,
  NativeNavigationPhase.retiring: 5,
};

Never _invalid(String message) => throw NativelyWireFormatException(message);
void _check(bool valid, String message) {
  if (!valid) _invalid(message);
}

T _tag<T>(Map<T, int> tags, int value) {
  for (final entry in tags.entries) {
    if (entry.value == value) return entry.key;
  }
  return _invalid('Unknown navigation tag $value');
}

/// Navigation payload codec inside the existing mutation and event transports.
/// No pointers or borrowed byte buffers survive decoding.
abstract final class NativeNavigationCodec {
  static Uint8List encodeCommand(NativeNavigationCommand command) {
    _validateCommand(command);
    final w = _Writer()..identity(command.identity);
    switch (command.action) {
      case NativeNavigationAction.prepare:
        w.number(command.edits.length, 2);
        for (final edit in command.edits) {
          w.number(_edits[edit.kind]!, 1);
          w.number(edit.index, 4);
          switch (edit.kind) {
            case NativeNavigationEditKind.remove:
              w.number(edit.lifetimeId, 8);
              w.number(edit.presentationId, 8);
            case NativeNavigationEditKind.insert:
              w.presentation(edit.incoming!);
            case NativeNavigationEditKind.replacePresentation:
              w.number(edit.presentationId, 8);
              w.presentation(edit.incoming!);
          }
        }
      case NativeNavigationAction.contentReady:
        w.number(command.presentationId, 8);
        w.number(command.generation, 8);
      case NativeNavigationAction.begin:
      case NativeNavigationAction.queryStatus:
      case NativeNavigationAction.retireNavigator:
        break;
      case NativeNavigationAction.acknowledgeSettlement:
        w.number(_outcomes[command.outcome]!, 1);
        w.number(command.actualRevision, 8);
    }
    final body = w.bytes.takeBytes();
    final framed = _Writer()
      ..number(_actions[command.action]!, 1)
      ..number(body.length, 4);
    framed.bytes.add(body);
    return framed.bytes.takeBytes();
  }

  /// [bytes] contains action/length/body, excluding the NATV opcode.
  static NativeNavigationCommand decodeCommand(Uint8List bytes) {
    final r = _Reader(bytes);
    final action = _tag(_actions, r.number(1));
    final size = r.number(4);
    _check(size == r.remaining, 'Navigation body length mismatch');
    final id = r.identity();
    final NativeNavigationCommand command;
    switch (action) {
      case NativeNavigationAction.prepare:
        final count = r.number(2);
        r.require(count * 21);
        final edits = <NativeNavigationEdit>[];
        for (var i = 0; i < count; i++) {
          final kind = _tag(_edits, r.number(1));
          final index = r.number(4);
          edits.add(switch (kind) {
            NativeNavigationEditKind.remove => NativeNavigationEdit.remove(
              index: index,
              lifetimeId: r.number(8),
              presentationId: r.number(8),
            ),
            NativeNavigationEditKind.insert => NativeNavigationEdit.insert(
              index: index,
              presentation: r.presentation(),
            ),
            NativeNavigationEditKind.replacePresentation =>
              NativeNavigationEdit.replacePresentation(
                index: index,
                presentationId: r.number(8),
                presentation: r.presentation(),
              ),
          });
        }
        command = NativeNavigationCommand.prepare(id, edits);
      case NativeNavigationAction.contentReady:
        command = NativeNavigationCommand.contentReady(
          id,
          r.number(8),
          r.number(8),
        );
      case NativeNavigationAction.begin:
        command = NativeNavigationCommand.begin(id);
      case NativeNavigationAction.acknowledgeSettlement:
        command = NativeNavigationCommand.acknowledge(
          id,
          _tag(_outcomes, r.number(1)),
          r.number(8),
        );
      case NativeNavigationAction.queryStatus:
        command = NativeNavigationCommand.query(id);
      case NativeNavigationAction.retireNavigator:
        command = NativeNavigationCommand.retireNavigator(id);
    }
    r.end();
    _validateCommand(command);
    return command;
  }

  static Uint8List encodeEvent(NativeNavigationEvent event) {
    _validateEvent(event);
    final w = _Writer()..identity(event.identity);
    switch (event.kind) {
      case NativeNavigationEventKind.interactionStart:
        w.number(event.lifetimeId, 8);
        w.number(event.presentationId, 8);
      case NativeNavigationEventKind.metrics:
        w.number(event.presentationId, 8);
        w.number(event.generation, 8);
        w.bytes.add(NativeEnvironmentCodec.encode(event.metrics!));
      case NativeNavigationEventKind.began:
        break;
      case NativeNavigationEventKind.settled:
        w.number(_outcomes[event.outcome]!, 1);
        w.number(event.actualRevision, 8);
        w.error(event.error);
        w.number(event.projection.length, 2);
        for (final entry in event.projection) {
          w.presentation(entry);
        }
      case NativeNavigationEventKind.released:
      case NativeNavigationEventKind.navigatorReleased:
        w.number(event.released.length, 2);
        for (final id in event.released) {
          w.number(id, 8);
        }
      case NativeNavigationEventKind.fault:
        w.error(event.error);
      case NativeNavigationEventKind.status:
        w.number(_phases[event.phase]!, 1);
    }
    final body = w.bytes.takeBytes();
    final framed = _Writer()
      ..number(1, 2)
      ..number(_events[event.kind]!, 1)
      ..number(body.length, 4);
    framed.bytes.add(body);
    return framed.bytes.takeBytes();
  }

  static NativeNavigationEvent decodeEvent(
    Uint8List bytes, {
    int? expectedNavigatorId,
  }) {
    final r = _Reader(bytes);
    _check(r.number(2) == 1, 'Unsupported navigation event version');
    final kind = _tag(_events, r.number(1));
    final size = r.number(4);
    _check(size == r.remaining, 'Navigation event length mismatch');
    final id = r.identity();
    _check(
      expectedNavigatorId == null || id.navigatorId == expectedNavigatorId,
      'Navigation event target does not match its identity',
    );
    final NativeNavigationEvent event;
    switch (kind) {
      case NativeNavigationEventKind.interactionStart:
        event = NativeNavigationEvent.start(id, r.number(8), r.number(8));
      case NativeNavigationEventKind.metrics:
        final presentation = r.number(8), generation = r.number(8);
        final environment = NativeEnvironmentCodec.decode(
          r.take(NativeEnvironmentCodec.packetSize),
        );
        event = NativeNavigationEvent.metrics(
          id,
          presentation,
          generation,
          environment,
        );
      case NativeNavigationEventKind.began:
        event = NativeNavigationEvent.began(id);
      case NativeNavigationEventKind.settled:
        final outcome = _tag(_outcomes, r.number(1));
        final revision = r.number(8), error = r.error();
        final count = r.number(2);
        r.require(count * 33);
        event = NativeNavigationEvent.settled(
          id,
          outcome,
          revision,
          error,
          List.generate(count, (_) => r.presentation()),
        );
      case NativeNavigationEventKind.released:
      case NativeNavigationEventKind.navigatorReleased:
        final count = r.number(2);
        r.require(count * 8);
        final released = List.generate(count, (_) => r.number(8));
        event = kind == NativeNavigationEventKind.released
            ? NativeNavigationEvent.released(id, released)
            : NativeNavigationEvent.navigatorReleased(id, released);
      case NativeNavigationEventKind.fault:
        event = NativeNavigationEvent.fault(id, r.error());
      case NativeNavigationEventKind.status:
        event = NativeNavigationEvent.status(id, _tag(_phases, r.number(1)));
    }
    r.end();
    _validateEvent(event);
    return event;
  }
}

void _positive(int id) =>
    _check(id > 0, 'Navigation ID must be positive signed-63-bit');
void _identity(NavigationTransactionIdentity id) {
  _positive(id.epoch);
  _positive(id.navigatorId);
  _positive(id.transactionId);
  _check(id.baseRevision >= 0, 'Negative navigation revision');
}

void _presentation(NativeNavigationPresentation p) {
  _positive(p.lifetimeId);
  _positive(p.presentationId);
  _positive(p.rootNodeId);
  _check(
    p.kind == NavigationPresentation.page
        ? p.presenterId == 0
        : p.presenterId > 0 && p.presenterId != p.presentationId,
    'Invalid presentation owner',
  );
}

void _revision(
  NavigationTransactionIdentity id,
  NavigationOutcome outcome,
  int actual,
) {
  _check(
    actual >= 0 &&
        (outcome != NavigationOutcome.committed ||
            id.baseRevision < 0x7fffffffffffffff) &&
        actual ==
            id.baseRevision + (outcome == NavigationOutcome.committed ? 1 : 0),
    'Invalid settlement revision',
  );
}

void _validateCommand(NativeNavigationCommand command) {
  _identity(command.identity);
  switch (command.action) {
    case NativeNavigationAction.prepare:
      _check(
        command.identity.transactionId.isOdd &&
            command.edits.isNotEmpty &&
            command.edits.length <= 65535,
        'Invalid preparation identity/count',
      );
      var additions = false, previousRemove = 0x100000000, previousAdd = -1;
      final incoming = <int>{},
          outgoing = <int>{},
          lifetimes = <int>{},
          roots = <int>{};
      for (final edit in command.edits) {
        _check(
          edit.index >= 0 && edit.index <= 0xffffffff,
          'Invalid navigation index',
        );
        if (edit.kind == NativeNavigationEditKind.remove) {
          _check(
            !additions && edit.index < previousRemove,
            'Removals must descend before additions',
          );
          previousRemove = edit.index;
          _positive(edit.lifetimeId);
          _positive(edit.presentationId);
          _check(
            outgoing.add(edit.presentationId),
            'Duplicate outgoing presentation',
          );
        } else {
          additions = true;
          _check(edit.index > previousAdd, 'Incoming edits must ascend');
          previousAdd = edit.index;
          final p = edit.incoming!;
          _presentation(p);
          _check(
            incoming.add(p.presentationId) &&
                lifetimes.add(p.lifetimeId) &&
                roots.add(p.rootNodeId),
            'Duplicate incoming ownership',
          );
          if (edit.kind == NativeNavigationEditKind.replacePresentation) {
            _positive(edit.presentationId);
            _check(
              edit.presentationId != p.presentationId &&
                  outgoing.add(edit.presentationId),
              'Invalid presentation replacement',
            );
          }
        }
      }
      _check(
        incoming.intersection(outgoing).isEmpty,
        'Retired presentation ID cannot be reused',
      );
    case NativeNavigationAction.contentReady:
      _positive(command.presentationId);
      _positive(command.generation);
    case NativeNavigationAction.acknowledgeSettlement:
      _revision(command.identity, command.outcome!, command.actualRevision);
    case NativeNavigationAction.begin:
    case NativeNavigationAction.queryStatus:
      break;
    case NativeNavigationAction.retireNavigator:
      _check(
        command.identity.transactionId.isOdd,
        'Retirement requires a Dart-origin request identity',
      );
  }
}

void _validateEvent(NativeNavigationEvent event) {
  _identity(event.identity);
  switch (event.kind) {
    case NativeNavigationEventKind.interactionStart:
      _check(
        event.identity.transactionId.isEven,
        'Native interaction requires even transaction ID',
      );
      _positive(event.lifetimeId);
      _positive(event.presentationId);
    case NativeNavigationEventKind.metrics:
      _positive(event.presentationId);
      _positive(event.generation);
      final env = event.metrics!;
      // Reuse the existing environment validation, including direction/insets.
      NativeEnvironmentCodec.decode(NativeEnvironmentCodec.encode(env));
      _check(
        env.logicalWidth > 0 && env.logicalHeight > 0,
        'Unmeasured route dimensions',
      );
    case NativeNavigationEventKind.settled:
      _revision(event.identity, event.outcome!, event.actualRevision);
      _check(
        event.outcome == NavigationOutcome.rolledBack
            ? event.error < 0
            : event.error == 0,
        'Invalid settlement error',
      );
      _check(event.projection.length <= 65535, 'Projection too large');
      final ids = <int>{}, lifetimes = <int>{}, roots = <int>{};
      for (var i = 0; i < event.projection.length; i++) {
        final p = event.projection[i];
        _presentation(p);
        _check(
          ids.add(p.presentationId) &&
              lifetimes.add(p.lifetimeId) &&
              roots.add(p.rootNodeId),
          'Duplicate projection ownership',
        );
        if (p.kind != NavigationPresentation.page) {
          _check(
            i > 0 &&
                i == event.projection.length - 1 &&
                p.presenterId == event.projection[i - 1].presentationId,
            'Invalid projection topology',
          );
        }
      }
      _check(
        event.projection.isNotEmpty ||
            (event.outcome == NavigationOutcome.rolledBack &&
                event.identity.baseRevision == 0),
        'Empty committed projection',
      );
    case NativeNavigationEventKind.released:
    case NativeNavigationEventKind.navigatorReleased:
      _check(
        event.released.length <= 65535 &&
            event.released.toSet().length == event.released.length,
        'Invalid release set',
      );
      if (event.kind == NativeNavigationEventKind.navigatorReleased) {
        _check(
          event.identity.transactionId.isOdd &&
              _strictlyAscending(event.released),
          'Invalid Navigator release evidence',
        );
      }
      for (final id in event.released) {
        _positive(id);
      }
    case NativeNavigationEventKind.fault:
      _check(event.error < 0, 'Fault requires a negative error');
    case NativeNavigationEventKind.began:
    case NativeNavigationEventKind.status:
      break;
  }
}

bool _strictlyAscending(List<int> values) {
  for (var i = 1; i < values.length; i++) {
    if (values[i] <= values[i - 1]) return false;
  }
  return true;
}

class _Writer {
  final bytes = BytesBuilder(copy: false);
  void number(int value, int size) {
    _check(
      value >= 0 && (size == 8 || value < (1 << (8 * size))),
      'Unsigned navigation scalar out of range',
    );
    final data = ByteData(size);
    switch (size) {
      case 1:
        data.setUint8(0, value);
      case 2:
        data.setUint16(0, value, Endian.little);
      case 4:
        data.setUint32(0, value, Endian.little);
      case 8:
        data.setUint64(0, value, Endian.little);
    }
    bytes.add(data.buffer.asUint8List());
  }

  void error(int error) {
    _check(
      error >= -0x80000000 && error <= 0x7fffffff,
      'Error code out of range',
    );
    bytes.add(
      (ByteData(4)..setInt32(0, error, Endian.little)).buffer.asUint8List(),
    );
  }

  void identity(NavigationTransactionIdentity id) {
    for (final value in [
      id.epoch,
      id.navigatorId,
      id.transactionId,
      id.baseRevision,
    ]) {
      number(value, 8);
    }
  }

  void presentation(NativeNavigationPresentation p) {
    for (final value in [
      p.lifetimeId,
      p.presentationId,
      p.rootNodeId,
      p.presenterId,
    ]) {
      number(value, 8);
    }
    number(_presentations[p.kind]!, 1);
  }
}

class _Reader {
  _Reader(Uint8List bytes) : data = ByteData.sublistView(bytes);
  final ByteData data;
  int offset = 0;
  int get remaining => data.lengthInBytes - offset;
  void require(int size) {
    _check(size >= 0 && size <= remaining, 'Truncated navigation payload');
  }

  void end() => _check(remaining == 0, 'Trailing navigation bytes');
  int number(int size) {
    require(size);
    final value = switch (size) {
      1 => data.getUint8(offset),
      2 => data.getUint16(offset, Endian.little),
      4 => data.getUint32(offset, Endian.little),
      8 => data.getInt64(offset, Endian.little),
      _ => throw StateError('Invalid scalar size'),
    };
    offset += size;
    _check(value >= 0, 'Navigation scalar exceeds signed-63-bit range');
    return value;
  }

  int error() {
    require(4);
    final value = data.getInt32(offset, Endian.little);
    offset += 4;
    return value;
  }

  Uint8List take(int size) {
    require(size);
    final bytes = Uint8List.fromList(
      data.buffer.asUint8List(data.offsetInBytes + offset, size),
    );
    offset += size;
    return bytes;
  }

  NavigationTransactionIdentity identity() =>
      NavigationTransactionIdentity(number(8), number(8), number(8), number(8));
  NativeNavigationPresentation presentation() => NativeNavigationPresentation(
    lifetimeId: number(8),
    presentationId: number(8),
    rootNodeId: number(8),
    presenterId: number(8),
    kind: _tag(_presentations, number(1)),
  );
}
