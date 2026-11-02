import 'package:natively/natively.dart';
import 'package:test/test.dart';

void main() {
  test(
    'convenience import exposes the supported keyboard dismissal choices',
    () {
      final manual = ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.manual,
      );
      const immediate = SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      );
      final interactive = ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.interactive,
      );

      expect(
        manual.keyboardDismissBehavior,
        ScrollViewKeyboardDismissBehavior.manual,
      );
      expect(
        immediate.keyboardDismissBehavior,
        ScrollViewKeyboardDismissBehavior.onDrag,
      );
      expect(
        interactive.keyboardDismissBehavior,
        ScrollViewKeyboardDismissBehavior.interactive,
      );
    },
  );
}
