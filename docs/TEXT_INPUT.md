# Text Input Specification

## Status

Phase 13 experimental implementation. ADR-0021 is authoritative for the
admitted native-control architecture; `docs/API_FIDELITY.md` is authoritative
for the public surface.

## Purpose

Text input is a platform subsystem, not merely `Text` plus `onChanged`.

Natively should delegate editing behaviour to real native text controls while Dart owns declarative application state and configuration.

## Native controls

Initial target:

```text
iOS     -> UITextField / UITextView as appropriate
Android -> EditText / appropriate native text editor
```

## Responsibilities

### Native host owns

- IME/keyboard integration
- cursor rendering
- selection interaction
- composing regions
- platform editing gestures
- autocorrect implementation
- native text-services integration
- secure-entry platform behaviour
- autofill integration
- accessibility editing behaviour

### Dart/Natively owns

- declarative configuration
- logical controller/value API
- widget lifecycle
- callback registration
- reconciliation
- synchronisation policy
- focus model abstraction
- validation/application state
- mutation generation

## Editing value

Do not model text input as only a `String`.

The minimum logical editing value should be capable of representing:

```text
text
selection start/end
composing range
```

Conceptually:

```dart
class TextEditingValue {
  final String text;
  final TextSelection selection;
  final TextRange composing;
}
```

Phase 13 uses UTF-16 code-unit offsets end-to-end. Host input is rejected if a
selection is neither `(-1, -1)` nor in bounds, or if a composing range is
neither `(-1, -1)` nor normalized and in bounds.

## Synchronisation

Natively must distinguish:

```text
native-user edit
programmatic Dart update
```

to avoid feedback loops.

Conceptual user-edit flow:

```text
user types
    |
    v
native editor updates
    |
    v
native event contains complete editing value
    |
    v
Dart controller/application notified
    |
    v
State may update
```

Conceptual programmatic flow:

```text
Dart controller changes value
    |
    v
native desired state diff
    |
    v
SET_EDITING_VALUE
    |
    v
native editor updates without generating a duplicate logical edit event
```

The host must have a suppression/origin mechanism where necessary.

## Focus

Focus requires its own logical model.

Do not use raw native pointers as public focus identity.

Natively must eventually define:

- focus ownership
- request focus
- unfocus
- focus traversal
- native focus event ingress
- focus restoration
- lifecycle disposal

## Keyboard/IME

The framework must account for:

- keyboard type
- return/action key
- submit action
- composing text
- international IMEs
- hardware keyboards
- keyboard visibility/environment insets

Do not assume Latin single-code-unit input.

### Focused-editor visibility

Keyboard avoidance is a shared framework/native-scroll contract, not an iOS or
Android root pan/resize policy. Phase 10 reports software-keyboard occlusion
through `MediaQuery.viewInsets`; Phase 11 native scroll hosts own the actual
physical offset. Phase 13 joins those contracts:

- a focused `TextField` subscribes to environment inset changes;
- on focus, and again when `viewInsets` changes, it asks the nearest compatible
  Natively scrollable to reveal its layout rectangle;
- the requested rectangle includes `TextField.scrollPadding`, which defaults to
  `EdgeInsets.all(20.0)` like the Flutter baseline;
- `SingleChildScrollView` and lazy `ListView`/`GridView` emit the canonical
  `EnsureVisibleMutation` with descendant content geometry, padding, and local
  viewport occlusion; the native host makes the visibility decision from its
  actual physical offset;
- no offset-query ABI, platform `adjustPan`, `adjustResize`, UIKit automatic
  content-inset adjustment, permanent scroll observation, or parallel renderer
  is introduced;
- if the padded editor rectangle is already fully inside the unobscured viewport,
  the scroll offset is left untouched; focus never aligns a visible field to the
  keyboard merely because the keyboard is present;
- if a final editor needs more range while the keyboard is present, the native
  host temporarily extends only its native end range. The extension is removed
  after an actual keyboard-hidden signal and the offset is clamped safely;
- ensure-visible work never fights an active drag/deceleration. A user-owned
  scroll cancels stale reveal intent; requests received while the user owns the
  viewport are dropped rather than replayed after interaction settles;
- reveal uses a native 250 ms ease-out animation;
- `ScrollViewKeyboardDismissBehavior.manual` is the default.
  `onDrag` maps to interactive dismissal on iOS and hides the Android IME only
  after touch slop establishes a genuine drag;
- if no surrounding scrollable can move the field, Natively does not fabricate
  layout movement outside the application's declared widget tree.

The native editor continues to own caret, selection, composition, and IME state
throughout the reveal operation.

## Selection

Selection changes are first-class editing state.

On iOS, UIKit remains authoritative for system-owned text-selection UI such as
Look Up and Translate. Selection callbacks are published to Dart only while the
native editor is first responder. Accepted native editing state is adopted by
the Dart controller. Text continues to follow that adopted controller value,
while the declarative selection/composing projection retains the last explicit
Dart-authored ranges. Only a subsequent Dart controller change becomes a native
range command. This prevents unrelated rebuilds or keyboard/environment changes
from replaying an intermediate handle-drag range or stale caret over UIKit's
current selection without restoring stale text over native typing.
If UIKit temporarily ends editing while presenting one of those system text
interactions, the iOS host keeps logical focus in Dart, snapshots the native
selection, and restores it when the same editor resumes. A genuine blur still
emits `focusChange(false)`. The temporary UIKit lifecycle must not be translated
into a Dart focus command and then echoed back to the editor.

Programmatic selection must map to the native control.

Native selection changes must be observable where the API promises them.

## Composition

Composing regions are essential for many IMEs.

Never destroy/recreate the native editor during normal edits because that can lose:

- composition
- cursor
- selection
- keyboard state
- autofill context

## Secure input

Password/secure input uses the platform's native secure-entry capability.

Natively should not implement masking manually in Dart.

## Autofill

Autofill uses native platform facilities.

A future autofill API must map declarative hints/roles to native equivalents.

## Text scaling/style

Measurement and displayed editing style must use the same resolved properties.

## Lifecycle

A text editor's native identity should normally persist across compatible widget rebuilds.

Changing ordinary properties should produce mutations, not replacement.

## Hot reload

Compatible hot reload should preserve the active editor where safely possible, including focus/selection/composition.

If a code change makes that impossible, the limitation must be explicit.

## Hot restart

Hot restart resets Dart application state and Natively-owned text-input registrations. Native first-responder/IME state must not retain stale Natively callbacks.

## Testing

Required categories:

- typing
- deletion
- selection
- programmatic update
- no feedback loop
- composing text
- Unicode/grapheme-heavy input
- focus/unfocus
- submit/action
- secure input
- autofill where testable
- hot reload identity preservation
- hot restart cleanup
- iOS integration
- Android integration

## Non-goal

Do not recreate a Dart text editing engine when the real native editor already provides the platform behaviour Natively exists to preserve.

## Phase 13 implementation contract

- Single-line: `NativelyTextField : UITextField` and `NativelyEditText : EditText`.
- Multiline: `NativelyTextView : UITextView` and the same Android
  `NativelyEditText` configured multiline. The logical type
  `NativelyTextView` is deliberately distinct from Phase 12's read-only
  `UITextView` node.
- `maxLines: 1` is single-line; `maxLines: null` is unbounded multiline.
  Fixed multiline limits remain deferred and fail loudly.
- Editable native controls are not transaction-recycled. Compatible element
  updates retain the same node/platform object; deletion performs delegate,
  watcher, host, focus, and event cleanup.
- UIKit read-only text fields retain interaction and selection while delegates
  reject replacement edits. Android preserves focus/selection and removes the
  editable key listener. `UITextView.isEditable` is the multiline native path.
- Native-user edits update the controller before `onChanged`. Programmatic
  mutations use host-side suppression flags so watchers/delegates do not echo
  a second logical edit event.
- Programmatic selection/composition is applied to the same Android `Editable`.
  UIKit selection is applied to the same `UITextInput`; active marked text is
  observed and never replaced by a second Dart editing engine.
- Autofocus is a mount-time request. Ordinary rebuilds do not re-request it.
- `TextInputType.none` suppresses the iOS input view and uses Android
  `TYPE_NULL` without disabling native focus or hardware-key handling policy.
- Android editor traits are rebuilt from canonical stored state rather than
  incrementally OR-ing flags. This makes keyboard type, capitalization,
  autocorrect, suggestions, secure entry, and read-only behaviour independent
  of mutation order. Toggling read-only back off restores the native key
  listener; later trait mutations cannot accidentally make a read-only field
  editable.
- UIKit has no independent suggestions switch: on iOS `enableSuggestions`
  follows the native `autocorrect` relationship and therefore does not override
  `autocorrectionType`. Android applies its independent suggestion flags.

### Submit/completion contract

- A multiline `TextInputAction.newline` remains a native edit and does not emit
  a logical submit event. Single-line newline finalizes like a completion
  action.
- A supplied `onEditingComplete` runs before `onSubmitted` and replaces the
  default completion behaviour.
- Without a custom `onEditingComplete`, composing state is cleared first.
  `done`, `go`, `search`, `send`, and single-line `newline` then give up native
  focus before `onSubmitted`.
- `none`, `unspecified`, `continueAction`, `join`, `route`, and
  `emergencyCall` retain focus. `next` and `previous` also retain focus in
  Phase 13 because Flutter's default behaviour depends on a focus-traversal
  tree that Natively has not admitted. Application code may explicitly move
  focus from `onSubmitted`; Natively does not fake traversal.

## Event ABI

All integers are little-endian. Native callback payload memory is borrowed only
for the callback and copied by the existing event bridge.

```text
edit:
  uint32 textUtf8Length
  uint8[textUtf8Length] textUtf8 (strict UTF-8)
  int32 selectionBase
  int32 selectionExtent
  int32 composingStart
  int32 composingEnd

submit:
  uint32 textUtf8Length
  uint8[textUtf8Length] textUtf8 (strict UTF-8)

focusChange:
  uint8 hasFocus (0 or 1)
```

Trailing bytes, truncation, malformed UTF-8, and invalid ranges are rejected.
