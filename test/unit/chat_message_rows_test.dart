import 'package:test/test.dart';

// ignore: avoid_relative_lib_imports
import '../../examples/chat/lib/features/chat/data/in_memory_conversation.dart';
// ignore: avoid_relative_lib_imports
import '../../examples/chat/lib/features/chat/domain/chat_message.dart';
// ignore: avoid_relative_lib_imports
import '../../examples/chat/lib/features/chat/presentation/chat_controller.dart';
// ignore: avoid_relative_lib_imports
import '../../examples/chat/lib/features/chat/presentation/message_rows.dart';

import '../fixtures/chat_history_fixture.dart';

const _a = ChatMessage(
  id: 'a',
  text: 'Yesterday morning',
  outgoing: false,
  day: 'Yesterday',
  time: '09:00',
);

const _b = ChatMessage(
  id: 'b',
  text: 'Yesterday evening',
  outgoing: true,
  day: 'Yesterday',
  time: '18:00',
);

const _c = ChatMessage(
  id: 'c',
  text: 'Today',
  outgoing: false,
  day: 'Today',
  time: '09:00',
);

void main() {
  test(
    'chronological projection and index lookup use stable semantic identities',
    () {
      final prepared = MessageRows.fromMessages([_a, _b, _c]);

      expect(prepared.rows, [
        (message: _a, separator: true),
        (message: _a, separator: false),
        (message: _b, separator: false),
        (message: _c, separator: true),
        (message: _c, separator: false),
      ]);
      expect(prepared.indices, {
        ('day', 'a'): 0,
        'a': 1,
        'b': 2,
        ('day', 'c'): 3,
        'c': 4,
      });
      expect(() => prepared.rows.clear(), throwsUnsupportedError);
      expect(() => prepared.indices.clear(), throwsUnsupportedError);
    },
  );

  test('date boundary insertion, removal, edits and reorder refresh lookup', () {
    final repository = HistoryConversation(count: 0)
      ..edit((history) => history.addAll([_a, _b, _c]));
    final chat = ChatController(repository);
    final initial = chat.messageRows;

    // An older page begins in the existing first day, transferring its header.
    const earlier = ChatMessage(
      id: 'earlier',
      text: 'Earlier yesterday',
      outgoing: false,
      day: 'Yesterday',
      time: '08:00',
    );
    repository.edit((history) => history.insert(0, earlier));
    final paginated = chat.messageRows;
    expect(paginated.indices, {
      ('day', 'earlier'): 0,
      'earlier': 1,
      'a': 2,
      'b': 3,
      ('day', 'c'): 4,
      'c': 5,
    });
    expect(paginated.rows[2].message, same(_a));
    expect(initial.indices[('day', 'a')], 0);

    repository.edit((history) => history.removeAt(0));
    expect(chat.messageRows.indices, initial.indices);

    // A same-length edit moves a date boundary; length cannot invalidate this.
    const edited = ChatMessage(
      id: 'b',
      text: 'Edited content',
      outgoing: true,
      day: 'Today',
      time: '18:01',
      delivery: Delivery.read,
      quote: _a,
    );
    repository.edit((history) => history[1] = edited);
    expect(chat.messageRows.indices, {
      ('day', 'a'): 0,
      'a': 1,
      ('day', 'b'): 2,
      'b': 3,
      'c': 4,
    });
    expect(chat.messageRows.rows[3].message, same(edited));

    repository.edit((history) => history.removeAt(1));
    expect(chat.messageRows.indices, {
      ('day', 'a'): 0,
      'a': 1,
      ('day', 'c'): 2,
      'c': 3,
    });
    repository.edit((history) => history.insert(0, history.removeLast()));
    expect(chat.messageRows.indices, {
      ('day', 'c'): 0,
      'c': 1,
      ('day', 'a'): 2,
      'a': 3,
    });

    repository.edit((history) => history.clear());
    expect(chat.messageRows.rows, isEmpty);
    expect(chat.messageRows.indices, isEmpty);
    expect(repository.messageReads, 7);
  });

  test('controller reuses projection without reading or comparing history', () {
    final repository = HistoryConversation();
    final chat = ChatController(repository);
    final prepared = chat.messageRows;

    for (var index = 0; index < 100; index++) {
      chat
        ..selectReply(_a)
        ..cancelReply()
        ..openMenu()
        ..callLocally()
        ..rtl = index.isOdd
        ..large = index.isEven
        ..narrow = index.isOdd;

      expect(chat.messageRows, same(prepared));
      expect(chat.messageRows.rows, same(prepared.rows));
      expect(chat.messageRows.indices, same(prepared.indices));
    }
    expect(repository.messageReads, 1);

    // The private fixture list changes in place, without changing its length.
    final latest = repository.history.last;
    repository.edit((history) => history[999] = latest.withDelivery(.read));
    final updated = chat.messageRows;
    expect(updated, isNot(same(prepared)));
    expect(updated.rows.last.message.delivery, Delivery.read);
    expect(prepared.rows.last.message.delivery, Delivery.sent);
    expect(updated.indices, prepared.indices);
    expect(repository.messageReads, 2);
  });

  test(
    'all local message mutations advance revision, no-op actions do not',
    () {
      final repository = InMemoryConversation();
      final chat = ChatController(repository);
      var previous = chat.messageRows;
      var revision = repository.messageRevision;

      expect(chat.send(' \n '), isFalse);
      expect(repository.messageRevision, revision);
      expect(chat.messageRows, same(previous));

      for (final action in <void Function()>[
        () => chat.send('New message'),
        chat.receive,
        chat.loadOlder,
        () => chat.advanceDelivery(),
        () => chat.advanceDelivery(),
      ]) {
        action();
        expect(repository.messageRevision, ++revision);
        expect(chat.messageRows, isNot(same(previous)));
        previous = chat.messageRows;
        expect(chat.messageRows, same(previous));
      }

      expect(chat.advanceDelivery(), isFalse);
      chat.loadOlder();
      expect(repository.messageRevision, revision);
      expect(chat.messageRows, same(previous));
    },
  );

  test('repository exposes immutable snapshots despite in-place storage', () {
    final repository = InMemoryConversation();
    final before = repository.messages;

    repository.receive();
    expect(before, hasLength(7));
    expect(repository.messages, hasLength(8));
    expect(() => before.clear(), throwsUnsupportedError);
  });
}
