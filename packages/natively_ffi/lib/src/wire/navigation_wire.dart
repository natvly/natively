import 'dart:convert';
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
  NativeNavigationAction.failPreparation: 7,
};
const _edits = {
  NativeNavigationEditKind.remove: 0,
  NativeNavigationEditKind.insert: 1,
  NativeNavigationEditKind.replacePresentation: 2,
};
final _presentations = {
  NavigationPresentation.page: 0,
  NavigationPresentation.modal: 1,
  const NavigationPresentation.sheet(): 2,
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
    final configured = command.edits.any(
      (e) => e.incoming?.kind.hasOptions ?? false,
    );
    final w = _Writer(configured: configured)..identity(command.identity);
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
      case NativeNavigationAction.failPreparation:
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
      ..number(configured ? 8 : _actions[command.action]!, 1)
      ..number(body.length, 4);
    framed.bytes.add(body);
    return framed.bytes.takeBytes();
  }

  /// [bytes] contains action/length/body, excluding the NATV opcode.
  static NativeNavigationCommand decodeCommand(Uint8List bytes) {
    final r = _Reader(bytes);
    final actionTag = r.number(1);
    r.configured = actionTag == 8;
    final action = _tag(_actions, r.configured ? 1 : actionTag);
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
      case NativeNavigationAction.failPreparation:
        command = NativeNavigationCommand.failPreparation(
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
    final configured = event.projection.any((p) => p.kind.hasOptions);
    final w = _Writer(configured: configured)..identity(event.identity);
    switch (event.kind) {
      case NativeNavigationEventKind.interactionStart:
        w.number(event.lifetimeId, 8);
        w.number(event.presentationId, 8);
      case NativeNavigationEventKind.metrics:
        w.number(event.presentationId, 8);
        w.number(event.generation, 8);
        w.bytes.add(NativeEnvironmentCodec.encode(event.metrics!));
        if (event.layoutOffer case final offer?) {
          w.scalar(offer.width);
          w.scalar(offer.height);
        }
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
    final version = switch (event) {
      NativeNavigationEvent(belowBarPrimaryScroll: true) => 4,
      _ when configured => 3,
      NativeNavigationEvent(layoutOffer: Object()) => 2,
      _ => 1,
    };
    final framed = _Writer()
      ..number(version, 2)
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
    final version = r.number(2);
    _check(
      version >= 1 && version <= 4,
      'Unsupported navigation event version',
    );
    final kind = _tag(_events, r.number(1));
    _check(
      version == 1 ||
          (version == 2 && kind == NativeNavigationEventKind.metrics) ||
          (version == 3 && kind == NativeNavigationEventKind.settled) ||
          (version == 4 && kind == NativeNavigationEventKind.metrics),
      'Invalid navigation event version/kind',
    );
    r.configured = version == 3;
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
          layoutOffer: version == 2
              ? (width: r.scalar(), height: r.scalar())
              : null,
          belowBarPrimaryScroll: version == 4,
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
        command.identity.transactionId.isOdd && command.edits.length <= 65535,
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
    case NativeNavigationAction.failPreparation:
      _check(
        command.identity.transactionId.isOdd,
        'Preparation failure requires a Dart-origin request identity',
      );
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
      if (event.layoutOffer case final offer?) {
        _check(
          !event.belowBarPrimaryScroll,
          'A sheet layout offer cannot request a below-bar primary scroll',
        );
        _check(
          offer.width.isFinite &&
              offer.width > 0 &&
              offer.height.isFinite &&
              offer.height > 0,
          'Invalid sheet layout offer',
        );
      }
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
  _Writer({this.configured = false});

  final bool configured;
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

  void scalar(double value) {
    bytes.add(
      (ByteData(8)..setFloat64(0, value, Endian.little)).buffer.asUint8List(),
    );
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
    number(p.kind.kind.index, 1);
    if (configured) {
      final options = _Writer();
      options.sheet(p.kind);
      final payload = options.bytes.takeBytes();
      number(payload.length, 4);
      bytes.add(payload);
    }
  }
}

class _Reader {
  _Reader(Uint8List bytes) : data = ByteData.sublistView(bytes);
  final ByteData data;
  bool configured = false;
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

  double scalar() {
    require(8);
    final value = data.getFloat64(offset, Endian.little);
    offset += 8;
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
  NativeNavigationPresentation presentation() {
    final lifetime = number(8),
        presentation = number(8),
        root = number(8),
        presenter = number(8);
    var kind = _tag(_presentations, number(1));
    if (configured) {
      final length = number(4);
      _check(length <= 16384, 'Sheet options payload too large');
      final options = _Reader(take(length));
      kind = options.sheet(kind);
      options.end();
    }
    return NativeNavigationPresentation(
      lifetimeId: lifetime,
      presentationId: presentation,
      rootNodeId: root,
      presenterId: presenter,
      kind: kind,
    );
  }
}

extension on _Writer {
  void string(String value) {
    final encoded = utf8.encode(value);
    number(encoded.length, 2);
    bytes.add(encoded);
  }

  void sheet(NavigationPresentation value) {
    final ios = value.ios, android = value.android;
    final i = <Object?>[
      ios?.detents,
      ios?.initialDetent,
      ios?.prefersGrabberVisible,
      ios?.prefersScrollingExpandsWhenScrolledToEdge,
      ios?.prefersEdgeAttachedInCompactHeight,
      ios?.widthFollowsPreferredContentSizeWhenEdgeAttached,
      ios?.preferredContentWidth,
      ios?.preferredCornerRadius,
      ios?.prefersPageSizing,
      ios?.dismissible,
    ];
    final a = <Object?>[
      android?.initialState,
      android?.fitToContents,
      android?.peekHeight,
      android?.halfExpandedRatio,
      android?.expandedOffset,
      android?.maxWidth,
      android?.maxHeight,
      android?.draggable,
      android?.draggableOnNestedScroll,
      android?.skipCollapsed,
      android?.dismissible,
      android?.dismissOnTouchOutside,
      android?.showDragHandle,
      android?.accessibilityPaneTitle,
      android?.stops,
    ];
    number(_mask(i), 2);
    for (var bit = 0; bit < i.length; bit++) {
      final field = i[bit];
      if (field == null) continue;
      if (bit == 0) {
        final detents = ios!.detents!;
        number(detents.length, 1);
        for (final d in detents) {
          string(d.identifier);
          number(d.kind, 1);
          if (d.value != null) scalar(d.value!);
        }
      } else if (bit == 1) {
        string(ios!.initialDetent!.identifier);
      } else if (field is bool) {
        number(field ? 1 : 0, 1);
      } else {
        scalar(field as double);
      }
    }
    number(_mask(a), 2);
    for (var bit = 0; bit < a.length; bit++) {
      final field = a[bit];
      if (field == null) continue;
      if (field is List<AndroidSheetStop>) {
        final initial = android!.initialStop;
        number(field.length, 1);
        number(initial == null ? 0 : field.indexOf(initial) + 1, 1);
        for (final stop in field) {
          number(stop.kind, 1);
          if (stop.value case final scalarValue?) scalar(scalarValue);
        }
      } else if (field is AndroidSheetState) {
        number(field.index, 1);
      } else if (field is bool) {
        number(field ? 1 : 0, 1);
      } else if (field is String) {
        string(field);
      } else {
        scalar(field as double);
      }
    }
  }
}

int _mask(List<Object?> values) {
  var result = 0;
  for (var i = 0; i < values.length; i++) {
    if (values[i] != null) result |= 1 << i;
  }
  return result;
}

extension on _Reader {
  String string() => utf8.decode(take(number(2)));

  bool boolean() {
    final value = number(1);
    _check(value <= 1, 'Invalid boolean sheet option');
    return value == 1;
  }

  NavigationPresentation sheet(NavigationPresentation kind) {
    final im = number(2);
    _check(im < 1 << 10, 'Unknown iOS sheet options');
    final i = List<Object?>.filled(10, null);
    for (var bit = 0; bit < i.length; bit++) {
      if (im & (1 << bit) == 0) continue;
      if (bit == 0) {
        i[bit] = List.generate(number(1), (_) {
          final id = string(), tag = number(1);
          return switch (tag) {
            0 when id == 'medium' => IOSSheetDetent.medium,
            1 when id == 'large' => IOSSheetDetent.large,
            2 => IOSSheetDetent.height(id, scalar()),
            3 => IOSSheetDetent.fraction(id, scalar()),
            4 when id == IOSSheetDetent.content.identifier =>
              IOSSheetDetent.content,
            _ => _invalid('Invalid sheet detent'),
          };
        });
      } else if (bit == 1) {
        i[bit] = string();
      } else if (bit == 6 || bit == 7) {
        i[bit] = scalar();
      } else {
        i[bit] = boolean();
      }
    }
    final am = number(2);
    _check(am < 1 << 15, 'Unknown Android sheet options');
    _check(kind.isSheet || (im == 0 && am == 0), 'Options require a sheet');
    final a = List<Object?>.filled(14, null);
    for (var bit = 0; bit < a.length; bit++) {
      if (am & (1 << bit) == 0) continue;
      a[bit] = bit == 0
          ? _tag(const {
              AndroidSheetState.collapsed: 0,
              AndroidSheetState.expanded: 1,
              AndroidSheetState.halfExpanded: 2,
            }, number(1))
          : bit == 13
          ? string()
          : bit >= 2 && bit <= 6
          ? scalar()
          : boolean();
    }
    if (!kind.isSheet) return kind;
    List<AndroidSheetStop>? androidStops;
    AndroidSheetStop? initialStop;
    if (am & (1 << 14) != 0) {
      final count = number(1);
      final initial = number(1);
      _check(
        count >= 1 && count <= 3 && initial <= count,
        'Invalid Android sheet stop count or selection',
      );
      androidStops = List.generate(count, (_) {
        switch (number(1)) {
          case 0:
            return AndroidSheetStop.content;
          case 1:
            return AndroidSheetStop.full;
          case 2:
            return AndroidSheetStop.height(scalar());
          case 3:
            final fraction = scalar();
            _check(fraction < 1, 'Use the full stop tag for fraction one');
            return AndroidSheetStop.fraction(fraction);
          default:
            return _invalid('Unknown Android sheet stop');
        }
      });
      initialStop = initial == 0 ? null : androidStops[initial - 1];
    }
    final detents = i[0] as List<IOSSheetDetent>?;
    IOSSheetDetent? selected;
    if (i[1] != null) {
      final matching = (detents ?? [IOSSheetDetent.large]).where(
        (d) => d.identifier == i[1],
      );
      _check(matching.length == 1, 'Unresolved initial sheet detent');
      selected = matching.single;
    }
    return NavigationPresentation.sheet(
      ios: im == 0
          ? null
          : IOSSheetOptions(
              detents: detents,
              initialDetent: selected,
              prefersGrabberVisible: i[2] as bool?,
              prefersScrollingExpandsWhenScrolledToEdge: i[3] as bool?,
              prefersEdgeAttachedInCompactHeight: i[4] as bool?,
              widthFollowsPreferredContentSizeWhenEdgeAttached: i[5] as bool?,
              preferredContentWidth: i[6] as double?,
              preferredCornerRadius: i[7] as double?,
              prefersPageSizing: i[8] as bool?,
              dismissible: i[9] as bool?,
            ),
      android: am == 0
          ? null
          : AndroidSheetOptions(
              stops: androidStops,
              initialStop: initialStop,
              initialState: a[0] as AndroidSheetState?,
              fitToContents: a[1] as bool?,
              peekHeight: a[2] as double?,
              halfExpandedRatio: a[3] as double?,
              expandedOffset: a[4] as double?,
              maxWidth: a[5] as double?,
              maxHeight: a[6] as double?,
              draggable: a[7] as bool?,
              draggableOnNestedScroll: a[8] as bool?,
              skipCollapsed: a[9] as bool?,
              dismissible: a[10] as bool?,
              dismissOnTouchOutside: a[11] as bool?,
              showDragHandle: a[12] as bool?,
              accessibilityPaneTitle: a[13] as String?,
            ),
    );
  }
}
