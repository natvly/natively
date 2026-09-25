# Phase 13 InputDecoration Architecture Correction

## Status

Accepted implementation plan for the Phase 13 correction requested on
2026-09-25. ADR-0021 remains authoritative after its matching correction.

## Ownership decision

An admitted `TextField` has exactly one visual field owner: its genuine native
editor. Dart owns the editor's outer frame and intrinsic geometry. The native
editor owns its border, fill, content inset, focus presentation, caret,
selection, composition, IME, autofill, and internal scrolling.

The previous generic `_InputDecorationContainer` and its Dart `Row` / `Padding`
slot composition are removed. A plain field therefore materialises no native
decoration wrapper.

The four widget accessory parameters are temporarily **not admitted**. A
non-null `prefix`, `prefixIcon`, `suffix`, or `suffixIcon` fails loudly before
native materialisation. This is intentional: the public Flutter types accept
arbitrary widgets, while the current mutation model has no semantic native
accessory slot. Treating those widgets as ordinary children of a generic box
recreates Flutter's `InputDecorator`, which is the architecture this correction
removes.

## Eight-case gate

| Case | Native editor | Native host required now | Border/fill owner | Content-padding owner | Accessory representation | Arbitrary widgets | Identity rule |
| --- | --- | --- | --- | --- | --- | --- | --- |
| iOS single-line, no accessories | `NativelyTextField` / `UITextField` | No | The field | `textRect`, `editingRect`, and `placeholderRect` on the field | None | N/A | The existing editor node is retained across compatible decoration changes. |
| iOS single-line, accessories | `NativelyTextField` / `UITextField` | A future semantic accessory adapter, not a generic decorator | The field | The field, combined once with native accessory exclusion | Future leading/trailing views through `leftView` / `rightView`, direction-aware | Not admitted now | Current configurations fail before an editor could be replaced. A future implementation must retain the same field while changing accessory views. |
| iOS multiline, no accessories | `NativelyTextView` / `UITextView` | No | The text view | `textContainerInset` with line-fragment padding removed | None | N/A | The existing text-view node is retained across compatible decoration changes. |
| iOS multiline, accessories | `NativelyTextView` / `UITextView` | A future dedicated native multiline-input host | The text view, not the host | The text view | No genuine `UITextView` accessory API; deferred | Not admitted now | Current configurations fail before materialisation. A future host must reparent, not recreate, the text view. |
| Android single-line, no accessories | `NativelyEditText` / `EditText` | No | The edit text | `EditText.setPadding` | None | N/A | The existing edit-text node is retained across compatible decoration changes. |
| Android single-line, accessories | `NativelyEditText` / `EditText` | A future dedicated Android native input-field host for arbitrary views | The edit text, not the host | The edit text, with one Dart-supplied accessory reservation | Compound drawables may later cover a narrow drawable-only subset; arbitrary widget slots require the host | Not admitted now | Current configurations fail before materialisation. A future host must wrap/reparent, not recreate, the edit text. |
| Android multiline, no accessories | Multiline `NativelyEditText` / `EditText` | No | The edit text | `EditText.setPadding` | None | N/A | The existing edit-text node is retained across compatible decoration and fixed-line viewport changes. |
| Android multiline, accessories | Multiline `NativelyEditText` / `EditText` | A future dedicated Android native input-field host for arbitrary views | The edit text, not the host | The edit text, with one Dart-supplied accessory reservation | No admitted representation yet | Not admitted now | Current configurations fail before materialisation. A future host must wrap/reparent, not recreate, the edit text. |

## Native capability findings

- `UITextField.leftView` / `rightView` and their display modes are the correct
  UIKit integration points for future single-line accessories. The existing
  explicit content-inset overrides must then start from UIKit's accessory-aware
  text/editing/placeholder rect rather than replacing it.
- `UITextView` has no corresponding leading/trailing accessory API. Supporting
  arbitrary child views requires a deliberate native host while retaining the
  text view as editing owner.
- Android `EditText` supports relative compound drawables, which may admit a
  future drawable-only subset. It does not host arbitrary widget views. The
  arbitrary-widget surface requires a deliberate native input host whose sole
  structural geometry comes from Dart.
- Material Components / `TextInputLayout` is not introduced: it would add a
  Material dependency and Material-specific semantics to a platform-native
  foundation.

## Constant audit

| Value | Previous use | Classification | Decision |
| --- | --- | --- | --- |
| `48.0` slot minimum | `prefixIcon` / `suffixIcon` constraints | Flutter Material implementation detail for an accessory surface that is no longer admitted | Remove with the faux decorator composition. |
| `4.0` slot gap | icon-to-prefix/suffix spacing | Flutter Material implementation detail for an accessory surface that is no longer admitted | Remove with the faux decorator composition. |
| `56.0` outline minimum | Omitted-padding outlined field height | Observable Flutter geometry intentionally admitted and independently recorded by the pinned Flutter oracle | Retain as Dart-owned outer field geometry. |
| `48.0` non-outline decorated minimum | Decorated field minimum height | Observable admitted geometry, not an accessory constraint | Retain pending a narrower oracle refresh; it affects only the editor frame. |
| `16.0` outline inset | Omitted-padding outlined editable rect | Observable Flutter geometry intentionally admitted and independently recorded by the pinned Flutter oracle | Retain and send once to the native editor. |
| `12.0 / 8.0` filled inset | Omitted-padding filled field | Observable admitted fallback currently documented for the native editor | Retain pending Phase 15 theme work; it is applied once by the editor. |

## Acceptance evidence required

1. Snapshot/mutation tests prove a no-accessory field materialises one editor
   native node and no generic decoration node.
2. Native host tests prove border, fill, content inset, and focused-border
   mutations target that editor on iOS and Android.
3. Compatible border/fill/content-padding/focus changes preserve the editor's
   native ID/object and editing state.
4. Accessory parameters fail loudly and are documented as not admitted rather
   than being silently ignored or approximated.
5. iOS Simulator and Android emulator runs show the plain outline field as one
   native control and verify focus, typing, selection, keyboard action
   traversal, and multiline native scrolling.

## Future admission gate for accessories

Accessory support requires a separate capability decision and tests for:
semantic leading/trailing roles, RTL, Dart-owned allocation, native hit testing,
caret visibility, long-text scrolling, multiline scrolling, accessibility, and
editor identity while adding/removing accessories. A generic `UIView` /
`NativelyViewGroup` pretending to be the field is not an acceptable fallback.
