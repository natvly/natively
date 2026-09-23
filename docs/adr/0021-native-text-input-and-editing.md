# ADR-0021: Native Text Input and Editing

- **Status**: Accepted
- **Date**: 2026-09-21
- **Phase**: 13

## Context

Natively needs editable text input controls that expose a Flutter-compatible
`TextField` API while using genuine platform controls underneath:
`UITextField` / `UITextView` on iOS, `EditText` on Android.

Flutter's `EditableText` owns a complete software text renderer, custom
caret painting, custom selection handles, custom selection overlays, and a
custom gesture arena. Natively must **not** replicate any of these because
native platform controls already provide them.

## Decision

### Widget Architecture

`TextField` maps directly to:
- **iOS single-line**: `UITextField` (via `NativelyTextField` subclass)
- **iOS multi-line**: `UITextView` (via `NativelyTextView` subclass, configured `isEditable = true`)
- **Android**: `EditText` (via `NativelyEditText` subclass)

`EditableText` is **not admitted** as a public widget. In Flutter it is the
low-level rendering-layer widget that paints custom software carets and
selection handles. In Natively the native platform control performs all
rendering.

### Editing State Model

`TextEditingController` holds a `TextEditingValue` containing:
- `text`: the edited string
- `selection`: a `TextSelection` (base/extent offsets in UTF-16 code units)
- `composing`: a `TextRange` for active IME marked text

All three platforms (Dart, iOS, Android) use UTF-16 code-unit indexing,
ensuring zero conversion overhead for selection and composing ranges across
FFI.

### Two-Way Synchronization

A feedback-loop prevention mechanism is required:

1. **Native → Dart**: User typing triggers the native control's editing
   delegate, which dispatches an `edit` event to Dart via the FFI event
   bridge. Dart updates the controller value and invokes `onChanged`.
   If the resulting rebuild produces the same text/selection, zero mutations
   are emitted back.

2. **Dart → Native**: Programmatic `controller.text = '...'` triggers a
   rebuild that produces `SET_PROPERTY` mutations. The native host sets
   `isProgrammaticUpdate = true` before applying changes and suppresses
   the editing-change delegate callback.

### Focus Model

`FocusNode` is a lightweight focus-management token that commands native
first responder / focus transitions:
- `requestFocus()` → `becomeFirstResponder()` (iOS) / `requestFocus()` (Android)
- `unfocus()` → `resignFirstResponder()` (iOS) / `clearFocus()` (Android)

Native user focus changes (tapping into/out of the field) dispatch
`focusChange` events back to Dart. Setting `canRequestFocus` to false clears an
existing native focus request/focus.

On iOS, native selection remains UIKit-owned during system text actions such as
Look Up and Translate. Natively does not treat selection callbacks that arrive
while the editor is not first responder as application editing commands. Native
editing state accepted by Dart is adopted by the controller. Adopted text stays
current in the declarative projection, while native selection/composing ranges
do not replace the last Dart-authored range command. They are therefore not
echoed back to the same editor during a later unrelated frame; a later explicit
controller change remains a genuine Dart -> native range command.

UIKit may temporarily invoke `didEndEditing` while presenting its system text
interaction controller and later invoke `didBeginEditing` for the same editor.
The iOS host treats that pair as one uninterrupted logical focus session: it
does not emit a Dart focus loss/gain pair, and it restores the selection UIKit
held when the system interaction took ownership. Ordinary responder changes
continue to emit `focusChange` normally.

Flutter's default `next`/`previous` submission behaviour depends on its focus
traversal tree. Phase 13 deliberately does not recreate that tree. Those action
keys are still represented where the platform supports them, but default
submission retains the current native focus and application code may choose a
new field from `onSubmitted`. Completion actions with a direct native-first
meaning (`done`, `go`, `search`, `send`, and single-line `newline`) give up
focus when no custom `onEditingComplete` overrides the default.

### Focused Editor Visibility and Keyboard Insets

Keyboard avoidance remains Dart-owned and cross-platform. Native hosts report
IME occlusion through the existing Phase 10 `MediaQuery.viewInsets` environment
contract; they do not independently pan or resize the Natively root.

When a `TextField` has focus, it subscribes to environment inset changes. On
focus and on subsequent `viewInsets` changes, the element asks the nearest
compatible Natively scrollable to reveal the editor's layout rectangle plus
`scrollPadding` (default `EdgeInsets.all(20.0)`). `SingleChildScrollView` and the
lazy `ListView`/`GridView` pipeline translate that request into the canonical
ABI v3 `EnsureVisibleMutation`. Dart supplies content-space geometry, padding,
and local viewport occlusion. The native host uses its actual physical offset,
retains the exact offset when the target is already visible, and otherwise
animates the minimum movement over 250 ms with ease-out. No synchronous native
offset query or permanent scroll-event observation is introduced.

If keyboard occlusion makes the final field unreachable within ordinary content
bounds, the host temporarily extends only the native end range. It removes that
range after a genuine keyboard-hidden signal and safely clamps the offset.
Ensure-visible received during native dragging/deceleration is dropped rather
than replayed after interaction settles. A user scroll is authoritative even
while the editor remains focused; a later focus or inset transition may issue a
fresh reveal request.

Surrounding scrollables admit `ScrollViewKeyboardDismissBehavior.manual` and
`onDrag`. Null resolves to manual because Natively does not admit Flutter's
ambient `ScrollBehavior`. iOS maps `onDrag` to `UIScrollViewKeyboardDismissMode`
`.interactive`; Android hides the IME only after native touch slop establishes
a real drag. Android retains `adjustNothing`.

This does not move, recreate, or custom-render the native editor. Caret,
selection, composition, and IME state remain owned by the platform control.

### ABI Additions

Three new host event types:
- `edit`: binary payload with text UTF-8 + selection/composing offsets
- `submit`: binary payload with text UTF-8
- `focusChange`: single byte (0/1)

New `SET_PROPERTY` names for keyboard configuration, selection, and
text-input behaviour.

Mutation ABI v3 adds `ENSURE_VISIBLE` (`0x0B`) with descendant rectangle,
scroll padding, viewport insets, animation duration, and curve. The previous
one-shot scroll-offset C export and all corresponding Dart bindings are removed.

The multiline logical type is `NativelyTextView`, not `UITextView`. This keeps
editable multiline controls distinct from ADR-0020's read-only selectable
`UITextView` nodes on both hosts. Editable controls are not transaction-recycled
because stale delegate/watcher, focus, selection, or IME state is unsafe to bind
to another logical node.

## Consequences

- `EditableText` is not exposed; developers use `TextField` directly.
- Custom caret appearance (width, height, radius, animation) is not
  admitted because caret rendering is owned by the OS.
- Custom selection handles/controls are not admitted.
- `obscuringCharacter` is not admitted; the native bullet character is used.
- Input formatters are deferred to a dedicated subsystem.
- Undo/redo controllers are deferred; native undo (shake-to-undo, OS text
  undo) is used.
- `InputDecoration.hintText` is admitted only for single-line native placeholder
  support. Material floating labels, error text, outline borders, prefix/suffix
  widgets, and the remaining decorator surface are not admitted; they are not
  promised as Phase 15 work without a new native capability decision.
- Grapheme-aware `maxLength` and `maxLengthEnforcement` are deferred to the
  input-formatter subsystem; Phase 13 does not mislabel UTF-16 length as Flutter
  character semantics.

## References

- `docs/TEXT_INPUT.md`
- `docs/API_FIDELITY.md`
- `docs/FFI_ABI.md`
- Flutter 3.47.2 `TextField` and `EditableText` API documentation
