Build a profile editor that reads two native text fields, validates them on submission, and displays a message that explains what to fix.

## Validate a profile form

Create a `TextEditingController` for each field whose value the page needs to read or change. Keep the controllers in `State` and dispose them with the page. Read `.text` on submission. Update the controller only when your app needs to change its value, for example when loading a saved draft.

Replace `lib/main.dart` with the example. Tap **Save profile** with both fields empty. Enter a name and try the keyboard's **Next** action. Enter an address and submit with **Done**. The example checks for basic input and records no data outside the page. Apply the validation your app and server require before saving.

{{example:edit_profile.dart}}

## Move focus deliberately

`TextInputAction.next` moves to the next eligible mounted editor. A `FocusNode` lets the page explicitly focus a field after a validation error. Keep the fields in a meaningful reading order and check that the keyboard actions follow it. Both platforms support the traversal for `previous`. On iOS the return key can look neutral because UIKit has no Previous key style.

Use `onChanged` for user edits and `onSubmitted` for a keyboard submission. Assigning controller text from Dart updates the editor without emitting a user `onChanged` callback. Avoid rewriting `.text` while people are typing, since doing so can interrupt selection or IME composition.

## Keep fields reachable

Put short forms in a `SingleChildScrollView` and let `Scaffold` make room for the keyboard. `TextField.scrollPadding` gives a focused field some breathing room when a supported ancestor scrolls it into view. Try the form in landscape and with a software keyboard. Check it with screen-reader focus and the languages your app accepts.

Use `obscureText` for a single-line secret entry and verify the native keyboard in your app. This guide uses `TextField` and explicit validation through `package:natively/natively.dart`. The same import exposes experimental forms, autofill and input formatters. Wrap a `TextFormField` in a `Form` to validate related fields together. Use `AutofillGroup` for related autofill hints and `TextInputFormatter` for input transformations. See [Text input](/contracts/text-input/) for editor behavior.

Next, [add a save and progress flow](/actions/) or [check keyboards on both platforms](/test-your-app/#run-the-native-interactions).

## Edit secrets and notes

For a secret use a single-line `TextField` with `obscureText: true`. The field's masked appearance does not encrypt its value. A multiline notes field can use `minLines`, `maxLines`, `TextInputType.multiline` and `TextInputAction.newline`. Newline inserts a line break without submitting. `TextCapitalization.sentences` gives native keyboard guidance.

Use `InputDecoration.border` with `OutlineInputBorder` or `UnderlineInputBorder`, and use `InputBorder.none` when no painted border is wanted. Give the fields a finite width. On both platforms, type a demo secret, move with Next, and add enough lines to the note to reach its limit. The platform controls masking, growth and internal editor scrolling. Keep important labels visible above their fields so they remain available after hint text disappears.

{{example:settings_editors.dart}}

## Restore a draft and select part of it

Run the workshop editor. Tap **Restore draft and select title**. The field is populated, receives focus and selects **Draft**. The user-edit count stays put until you type. On iOS and Android, long-press or drag the handles to select another range. Long-press **Reference WS-42** below the editor to copy styled read-only text with `SelectableText.rich`.

Assign one `TextEditingValue` to change the text, `TextSelection` and composing `TextRange` together. Offsets are UTF-16 code units. A collapsed range places the caret. Use `TextRange.empty` when deliberately discarding a previous composing range. Avoid writing to the controller from every `TextField.onChanged` callback. Let UIKit or Android finish predictive input, character composition and native selection. Use `FocusNode.requestFocus` after a deliberate action.

For secure entry, run the separate [secret and notes example](#edit-secrets-and-notes). Test typing, clearing, changing focus and reopening the field on your supported keyboards. Keep obscured entry single-line and leave native text display and selection menus to the OS. Repeat with real input methods and assistive technology using [the test matrix](/test-your-app/#run-the-native-interactions).

{{example:editor_selection.dart}}
