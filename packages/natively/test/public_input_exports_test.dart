import 'package:natively/natively.dart';
import 'package:test/test.dart';

void main() {
  test('the application import exposes forms, autofill and formatters', () {
    final FormField<String> field = TextFormField(
      autofillHints: const [AutofillHints.telephoneNumber],
      inputFormatters: <TextInputFormatter>[
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(12),
      ],
      maxLength: 12,
      maxLengthEnforcement: MaxLengthEnforcement.enforced,
    );
    final group = AutofillGroup(
      onDisposeAction: AutofillContextAction.cancel,

      child: field,
    );
    final form = Form(
      autovalidateMode: AutovalidateMode.onUserInteraction,

      child: group,
    );

    expect(form.createState(), isA<FormState>());
    expect(group.createState(), isA<AutofillGroupState>());
    expect(field.createState(), isA<FormFieldState<String>>());
  });
}
