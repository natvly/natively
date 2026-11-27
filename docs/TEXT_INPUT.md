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

Phase 13 admits the narrow traversal slice required by native text-action keys.
It uses mounted logical element preorder and the root's default closed loop;
disabled editors, editors whose widget or `FocusNode` has
`canRequestFocus == false`, and removed/unmounted editors are not destinations.
This does not expose Flutter's general `FocusTraversalPolicy`, traversal groups,
directional geometry, or public `FocusNode.nextFocus`/`previousFocus` APIs.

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

During an iOS interactive page pop, the keyboard preview can move with the
departing page while UIKit has already placed its keyboard guide offscreen.
The departing page keeps its measured keyboard depth. The revealed page
excludes that preview while the departing editor has focus, including its
first layout before the guide moves. When UIKit restores focus to an editor on
the revealed page, that page receives the preview's measured depth. UIKit continues
to own focus, preview clipping and the terminal transition.

### Focused-editor visibility

Keyboard avoidance is a shared framework/native-scroll contract, not an iOS or
Android root pan/resize policy. Phase 10 reports software-keyboard occlusion
through `MediaQuery.viewInsets`; Phase 11 native scroll hosts own the actual
physical offset. Phase 13 joins those contracts:

- a focused `TextField` subscribes to environment inset changes and uses the
  existing native-root geometry notification after layout;
- on focus, or a changed effective viewport rectangle/boundary occlusion, it asks
  the nearest compatible Natively scrollable to reveal its layout rectangle.
  Deferred requests coalesce; unchanged geometry and unrelated rebuilds do not
  repeat a reveal. A moved viewport origin counts even when dimensions and
  nearest residual viewInsets remain unchanged;
- geometry and original occlusion are resolved in the nearest measured
  NavigationPresentationRoot, or NativeControlRoot for root content. Consumed
  descendant media is not reconstructed. An already resized viewport receives no
  second keyboard exclusion; a non-resized viewport uses its actual intersection
  with the boundary's unobscured rectangle;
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
  `onDrag` maps to native immediate drag dismissal (`.onDrag`) on iOS and hides the Android IME only
  after touch slop establishes a genuine drag. The experimental Natively extension
  `interactive` uses UIKit's reversible `.interactive` mode; Android uses the
  approved immediate-on-drag fallback. Only this third value requires independent
  `scrollKeyboardDismissal: 1` host support; omission/null remains manual;
- if no surrounding scrollable can move the field, Natively does not fabricate
  layout movement outside the application's declared widget tree.

The native editor continues to own caret, selection, composition, and IME state
throughout the reveal operation.

On iOS, the unbounded multiline `TextField` directly in the body of a Scaffold
with a managed AppBar can act as the route's native content scroll view. UIKit
adjusts the resting inset, so the placeholder and first line start below the
bar while the document can scroll behind it. Explicit
`extendBodyBehindAppBar: true` keeps raw underlap. An older host retains the
previous behavior. With a surrounding scroll view, that view keeps ownership
and reveals the focused native caret when the whole multiline field cannot fit.
The standalone editor can also reveal its current caret when a native edit or
viewport resize obscures it. The reveal leaves selection and composition with
UIKit and yields to an active scroll gesture.

A failed deferred reveal reports the original exception and stack through
the framework error observer. Geometry is recorded for deduplication only
after the scroll host accepts the request. A fresh visibility check can retry
the same geometry without disturbing the focused editor.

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

`TextField.autofillHints` and `TextFormField.autofillHints` map only the audited
declarative subset in `docs/API_FIDELITY.md`. Null disables autofill. An empty
iterable enables native inference. Unknown hints fail loudly.

An `AutofillGroup` supplies stable group identity and registration for its
mounted native editor clients. Only the topmost group finishes the platform
context when disposed; nested groups share that context. Android API 26+ maps
all supplied hints to `setAutofillHints`, sets the appropriate importance, and
uses `AutofillManager.commit`/`cancel`. iOS maps the first hint to
`UITextContentType`; UIKit has no public explicit context commit/cancel call,
so native editor teardown and UIKit own completion.

An autofill replacement is a native user edit, not a second state channel. It
must emit exactly one ordinary `edit` payload, update the controller and form
state once, run applicable validation, invoke `onChanged` once, and suppress a
Dart-to-native property echo.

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
- `maxLines: 1` is single-line; every value greater than one creates a fixed
  multiline viewport, and `maxLines: null` is unbounded multiline. Fixed
  multiline overflow remains in the genuine native editor and scrolls through
  its platform-owned text interaction rather than a Dart scrolling model.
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
- `TextField.style` and `InputDecoration.hintStyle` independently map the
  admitted color, size, weight, style, and family subset to the retained native
  editor and native placeholder/hint.
- `filled` uses the canonical native decoration background and requires an
  explicit `fillColor`; Natively does not synthesize a Material theme default.
  Null/false `filled` does not apply `fillColor`.
- `contentPadding` resolves directionally in Dart, contributes to the
  framework-owned intrinsic height, and maps directly to the retained platform
  editor's native text inset. It does not create a Dart or generic-native
  decoration container.
- An outlined Material 3 field with omitted `contentPadding` uses Flutter's
  observable 56px outer minimum and centered 16px native content inset. The
  intermediate asymmetric decorator padding is not sent directly to the
  platform editor, because doing so visibly shifts native text downward.
- `InputDecoration.isCollapsed` and the admitted subset of
  `InputDecoration.collapsed` remove the ordinary decoration minimum and use
  zero padding unless explicit `contentPadding` is supplied.
- Input borders resolve in this order: `disabledBorder` when disabled;
  otherwise `focusedBorder` when the native editor is focused; otherwise
  `enabledBorder`; then `border`. An omitted final border on a direct Android
  editor delegates to its current native EditText background/state tint
  (ADR-0021, 19 November amendment). iOS and the shared `suffixIcon` decoration
  retain the default `UnderlineInputBorder`.
  Disabled state takes precedence over focus. `InputBorder.none`,
  `UnderlineInputBorder`, and `OutlineInputBorder` reuse the canonical native
  decoration properties rather than introducing a second rendering path.
- Fill, border, and content-inset properties belong to the retained native
  editor itself. Decoration/style changes must not replace that editor,
  disturb focus or IME state, or rewrite text/selection/composing state.
- `prefixIcon`, `prefix`, `suffix`, and `suffixIcon` are not admitted. A
  non-null value fails loudly because no complete symmetric native accessory
  representation currently exists across `UITextField`, `UITextView`, and
  Android `EditText`. A future admission must use platform-native accessory
  mechanisms and independently prove editor identity preservation.

### Forms and validation contract

- `Form` owns an ordered set of its currently mounted `FormField` descendants.
  Dynamic removal unregisters immediately; a later reinsertion appends in the
  new registration order.
- `save`, `reset`, `clearError`, `validate`, and `validateGranularly` operate on
  that current set. Explicit validation includes disabled fields, while
  autovalidation skips them.
- `AutovalidateMode.disabled`, `always`, `onUserInteraction`, and
  `onUserInteractionIfError` follow the pinned Flutter 3.47.2 lifecycle.
  `onUnfocus` throws until Natively admits a generic focus-tree notification
  contract; native editor focus alone is not substituted for Flutter's tree.
- Compatible widget updates preserve `FormFieldState`, its current value, and
  the retained native editor. `clearError` never resets the value.
- `TextFormField` is a `FormField<String>` around exactly one existing
  `TextField`. A caller-owned controller and `initialValue` are mutually
  exclusive. Programmatic controller edits update form state/autovalidation
  without invoking `onChanged`; reset restores the captured initial value and
  invokes `onChanged` once.
- Basic validation errors are accessible text below the editor. They are not
  presented as full Material `InputDecoration.errorText` and do not admit
  error borders, helper layout, or theme-driven decoration.

### Autofill cleanup and restart contract

- Compatible rebuild and hot reload preserve group state, registration IDs,
  the editor `NativeNodeId`, platform object, text, selection, composing state,
  focus, and active IME/autofill session.
- Removing a field unregisters it and destroys its native view through the
  ordinary lifecycle cleanup. Disposing a topmost group requests its configured
  commit/cancel action once; nested disposal does not finish the context.
- Hot restart performs the existing host reset, clearing native editor
  registries, group metadata, pending context-action diagnostics, delegates,
  watchers, and event callbacks. No stale client may receive a later fill.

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
  `emergencyCall` retain focus.
- `next` and `previous` traverse eligible mounted text editors in deterministic
  logical preorder, wrapping at the edge. Disabled, removed/unmounted, and
  `canRequestFocus == false` destinations are skipped. Transfer completes
  before `onSubmitted`, preserves both retained native editor objects and their
  selections, and does not require application code to call `requestFocus()`.
  Selection preservation is a one-shot replay of the destination controller's
  last platform-reported selection after responder acquisition; the native
  editor remains authoritative during ordinary editing and selection changes.
- Android displays native Next/Previous IME actions. UIKit has a native Next
  return-key style but no Previous style, so iOS displays its neutral return key
  for `previous` while dispatching the same semantic action and traversal.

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

## Input formatting and length limits

The widget layer transforms complete native-proposed TextEditingValues. User
formatters run in order with the same pre-edit old value; maxLength limiting
runs last. Text changes and composition commits trigger the chain. Native
selection-only changes and programmatic controller assignments bypass it.
TextFormField forwards this configuration and validates the accepted value.

Length is counted with Unicode extended grapheme clusters (`characters`), while
selection/composition retain UTF-16 offsets. Null and TextField.noMaxLength (-1)
disable enforcement; -1's Flutter count-only presentation is not implemented.
Positive limits use the chosen MaxLengthEnforcement: none allows overflow;
enforced rejects overflow at an already-full collapsed old selection, otherwise
truncates; truncateAfterCompositionEnds permits active composition overflow
unless the old state was already full without composition, and truncates on
commit. Android defaults to enforced, iOS to truncateAfterCompositionEnds.
Custom formatters retain responsibility for their own IME composition policy.

The reconciliation baseline is the last committed desired snapshot overlaid
with an immutable captured generation of observed native properties (ADR-0022).
Adoption and recording are atomic with respect to scheduling. Accepted edits
emit no editing mutations; rejected edits are corrected even if the desired
value equals an earlier committed value. Successful zero-mutation passes still
advance the snapshot. Success acknowledges only the capture; newer observations
remain scheduled. Failure acknowledges nothing. Observations expire with their
native node lifetime, including single-line/multiline replacement.

Each complete native edit must record internally valid text, selection and
composition together. Native hosts use reported ranges for unchanged fields in
sparse corrections. Android keeps the live Editable/InputConnection during text
correction. Native caret, handles, IME, secure masking and scrolling stay owned
by the platform editor. No native max-length filter or new ABI opcode is used.
