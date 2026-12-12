## Read and update text

Use `TextField` to edit text. Set `onChanged` if you only need to respond to typing. Use a `TextEditingController` when you need to read the current value on submit, start with text, or clear it after a successful action.

Create a controller once in the field's state and dispose it when that state is removed. Reusing the controller keeps the editor's text and selection during ordinary rebuilds.

## Move focus and submit

Use a `FocusNode` when an action should focus a particular field. Configure the keyboard with `keyboardType` and its submit label with `textInputAction`. For example, `TextInputType.emailAddress` asks for a keyboard suited to email addresses. Validate the address in your app.

## Keep fields visible

Use a scroll view for a form that can exceed the height of the screen. `MediaQuery.viewInsetsOf(context)` tells you how much of the window the keyboard covers. Check the padding your surrounding screen already adds before adding your own keyboard spacing.

Use `SelectableText` when a user should be able to select and copy text without editing it.

## Change selection and editing values

`TextEditingController.value` combines text, `TextSelection` and the composing `TextRange`. `TextPosition` describes one offset, a collapsed selection places a caret, and a noncollapsed selection identifies a range. Offsets are UTF-16 code units. For an explicit reset, you can assign a `TextEditingValue` with `text: 'Draft'` and `selection: const TextSelection.collapsed(offset: 5)`. Assigning `text` alone can clear selection and composing state.

Use these writes for deliberate app actions such as restoring a saved draft. Let the native editor finish platform selection and IME composition during ordinary typing. A programmatic write does not emit a user `onChanged` callback. See [text entry and validation](/forms/#move-focus-deliberately).
