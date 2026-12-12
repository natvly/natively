import 'package:natively/natively.dart';
import 'package:test/test.dart';

void main() {
  test('action label keeps native options and the result independent', () {
    const action = AlertDialogAction<bool>.label(
      'Discard',
      result: true,
      ios: IOSAlertDialogAction(style: .destructive, preferred: true),
      android: AndroidAlertDialogAction(button: .positive),
    );
    expect(action.child.data, 'Discard');
    expect(action.result, isTrue);
    expect(action.iosPreferred, isTrue);
    expect(action.style, AlertDialogActionStyle.destructive);
    expect(action.androidButton, AndroidAlertDialogButton.positive);
  });

  test('custom dialog admits widget slots and ordinary buttons', () {
    final footer = FilledButton(onPressed: () {}, child: const Text('Done'));
    final dialog = AlertDialog<void>.custom(
      title: const SizedBox(width: 80),

      content: const TextField(),

      actionArea: footer,
    );
    expect(dialog.content, isA<TextField>());
    expect(dialog.actionArea, same(footer));
    expect(dialog.actions, isEmpty);
  });

  test('AlertDialog defaults to an empty declared action list', () {
    const message = Text('Running');
    const implicit = AlertDialog<String>(content: message);
    const explicit = AlertDialog<String>(content: message, actions: []);

    expect(implicit.content, same(message));
    expect(implicit.actions, isEmpty);
    expect(explicit.actions, isEmpty);
  });
}
