# Text Input Specification

## Status

Design contract only. Do not implement until the roadmap reaches the text-input phase.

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

Exact public API is not yet frozen.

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

## Selection

Selection changes are first-class editing state.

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
