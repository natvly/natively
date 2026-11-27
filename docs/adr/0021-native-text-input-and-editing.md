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

`TextField` maps directly to one retained native editor:
- **iOS single-line**: `UITextField` (via `NativelyTextField` subclass)
- **iOS multi-line**: `UITextView` (via `NativelyTextView` subclass, configured `isEditable = true`)
- **Android**: `EditText` (via `NativelyEditText` subclass)

The editor itself owns fill, border, content insets, focus appearance, and all
editing interaction. A field without accessories has no generic native wrapper.
This corrects the earlier Phase 13 decision to construct a generic native
decoration container around the editor; that composition recreated Flutter's
`InputDecorator` structure and could expose two competing visual field owners.

`InputDecoration.prefixIcon`, `prefix`, `suffix`, and `suffixIcon` remain in
the Flutter-facing type audit but are not admitted by this phase. Non-null use
fails loudly. UIKit `UITextField.leftView` / `rightView` is the identified
future single-line path. `UITextView` and Android arbitrary-widget accessories
require deliberate platform-native input-host designs. Neither is approximated
with a Dart `Row`, generic `UIView` / `NativelyViewGroup`, fixed Material slot
constraints, or a transparent second field. The eight-case decision and future
admission gate are recorded in
`docs/tasks/phase_13_input_decoration_architecture_correction.md`.

`EditableText` is **not admitted** as a public widget. In Flutter it is the
low-level rendering-layer widget that paints custom software carets and
selection handles. In Natively the native platform control performs all
rendering.

### Multiline viewport sizing (September 25 correction)

The user-requested multiline completion keeps structural layout in Dart and
measurement in the existing native intrinsic service. `maxLines` without
`minLines`, or equal minimum and maximum counts, measures a stable line sample:
live edits do not invalidate outer layout. Distinct minimum/maximum counts
measure live text capped by the maximum, with a minimum-line sample contributing
the height floor through `IntrinsicLeafLayoutNode.secondaryContent`. Null
maximum permits unbounded growth subject to parent constraints. Native editors
own overflow scrolling; no parallel text wrapping or layout algorithm is added.

`TextFormField` forwards this policy to its existing `TextField`. This extends
the previously deferred intrinsic-layout slice; `expands` remains deferred.
Native line metrics deliberately remain platform-specific. Admission requires
the min/max conformance matrix and both-platform runtime verification.

Crossing the single-line boundary changes the logical native editor family.
The stateful TextField keeps its controller and FocusNode, but keys its internal
editor by that family so ordinary reconciliation disposes the incompatible
element and allocates a fresh native ID. A previously focused field requests
focus for the replacement once at mount, subject to enabled/focus eligibility.
The new editor receives the current editing value as initial state; subsequent
native edits retain the existing no-echo contract. NativeDiffer's incompatible
type invariant is unchanged.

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

Phase 13 admits deterministic action-key traversal for mounted native text
editors without introducing a second public focus tree. Default `next` and
`previous` completion walks the existing logical element tree in preorder,
wraps at the root edge like Flutter's default closed-loop focus scope, and
selects the first enabled client whose widget and `FocusNode` both allow focus.
Removed clients are absent from the walk. The destination is marked focused
before the old editor is cleared so the native hosts perform a direct responder
transfer without dismissing the IME. After responder acquisition, the existing
editing-state transport replays the destination controller's last
platform-reported selection once; ordinary native selection changes remain
platform-owned. A custom `onEditingComplete` still replaces this default.
Completion actions with a direct native-first meaning (`done`,
`go`, `search`, `send`, and single-line `newline`) give up focus when no custom
callback overrides the default.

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
`.onDrag`; Android hides the IME only after native touch slop establishes
a real drag. Android retains `adjustNothing`.

This does not move, recreate, or custom-render the native editor. Caret,
selection, composition, and IME state remain owned by the platform control.

#### Approved amendment — iOS multiline editor below a native AppBar (2026-11-27)

The [issue #25 correction](../tasks/app_bar_multiline_editor_2026-11-27.md)
was approved by the coordinating reviewer under the owner's delegated
authority. The unbounded multiline TextField directly occupying the body
slot of a managed iOS AppBar Scaffold may nominate its existing UITextView
for ADR-0037's native top scroll association. The viewport stays edge-to-edge.
UIKit owns the adjusted inset and resting offset. Explicit
`extendBodyBehindAppBar: true` retains raw underlap. An outer scroll view,
single-line input, other body composition or Android keeps its existing owner.
The existing `contentScrollView` scalar admits this additional native type
when the iOS AppBar content capability supports it.

The existing iOS ensure-visible request may use the current collapsed native
caret when the attached, focused multiline editor matches the requested
rectangle and cannot fit in its outer viewport. Actual growth in a resized
Scaffold can trigger the existing reveal path even when descendant MediaQuery
has consumed the keyboard inset. Active native gestures, marked text and
range selection take precedence. If the standalone association still leaves
an insertion caret obscured after an edit or resize, the editor may do a
bounded native reveal in response to that event. This amendment adds no
wrapper, selection replay or new transport record.

### Forms and Validation

Forms are framework state, not a native rendering or transport concern.
`FormState` owns an ordered registration set of descendant
`FormFieldState<T>` objects using the existing stateful-widget and inherited-
dependency lifecycle. Fields register with the nearest form, unregister on
deactivation/disposal, and retain state across compatible reconciliation.

`TextFormField` composes a `FormField<String>` around the existing `TextField`.
There is no second editing element, node type, native view, or callback path.
Controller changes flow into form state through the existing controller
listener; native edits update the controller first and therefore reach form
state before the public `onChanged` callback. Synchronous validation changes
only framework error state and the minimal error-text child/layout. It does not
write editing state, replace the native editor, or disturb focus, selection,
composition, IME, secure-entry, or autofill state.

Basic accessible error text is admitted as a functional Phase 13 seam. Full
Material `InputDecorator` error layout/animation, error borders, and theme
resolution remain outside this ADR and Phase 15-owned where a native-first
capability is later approved.

### Native Autofill

Autofill remains a native editing transaction. Dart supplies only audited
semantic hints and group identity. UIKit/Android changes the native editor,
the host emits one ordinary complete `edit` value, and Dart adopts it through
the existing native-first controller path. Host callback suppression prevents
the resulting declarative rebuild from replaying that same edit.

`AutofillGroup` is a framework scope with stable identity and deterministic
client registration. Only a topmost group requests context completion when it
is disposed; nested groups share the outer platform context. Android API 26+
maps admitted hints to `setAutofillHints`, controls autofill importance, and
uses `AutofillManager.commit()`/`cancel()`. iOS maps the first admitted hint to
`UITextContentType`, consistent with Flutter's UIKit path. UIKit exposes no
public explicit equivalent of Android's finish calls, so UIKit owns completion
as native editors and Natively references are released.

Null hints disable registration. An empty iterable enables platform inference.
Unsupported hints fail loudly rather than being silently ignored. Destruction
and host reset clear group metadata, delegates/watchers, context-action
diagnostics, and event registrations so stale fields cannot receive fills.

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

### Android native default border amendment — 2026-11-19

The owner approved correcting the omitted Android input-border mapping. When no
applicable state-specific or general border is supplied, the retained Android
editor delegates its background and state tint to the current native EditText
theme for a direct editor without `suffixIcon`. Do not encode an implicit black
border as an explicit developer override.
Explicit black, `InputBorder.none`, other supplied borders, and explicit text,
hint and fill colors remain authoritative. Clearing an override restores the
current native default without replacing the editor or its Editable, selection,
composition, focus or IME session. iOS mapping is unchanged. This uses canonical
property omission/reset, not a new ABI property or opcode. It is native appearance,
not a promise to reproduce Flutter InputDecorator painting/theme resolution.

The Android host's existing environment refresh re-resolves native text/hint
state lists and the native default background against the current app theme;
explicit style spans and property overrides survive that refresh. Default native
appearance is compared with a freshly constructed equivalent EditText under the
same native theme, independently of Natively's resolver.

The owner explicitly retained ADR-0022's `suffixIcon` shared-decoration owner in
this slice. Those fields keep the prior omitted-border fallback on the passive
parent and suppress the editor's own border. Native default shared-accessory
decoration needs a separate mapping decision; this amendment does not silently
drop its full-width border or claim to correct its default dark contrast.

- `EditableText` is not exposed; developers use `TextField` directly.
- Custom caret appearance (width, height, radius, animation) is not
  admitted because caret rendering is owned by the OS.
- Custom selection handles/controls are not admitted.
- `obscuringCharacter` is not admitted; the native bullet character is used.
- Input formatters are deferred to a dedicated subsystem.
- Undo/redo controllers are deferred; native undo (shake-to-undo, OS text
  undo) is used.
- The admitted `InputDecoration` subset is native-first: single-line
  `hintText`, independent partial `hintStyle`, explicit `filled`/`fillColor`,
  framework-owned `contentPadding`, and `border`/`enabledBorder`/`focusedBorder`/
  `disabledBorder` using `InputBorder.none`, `UnderlineInputBorder`, or
  `OutlineInputBorder`. State borders fall back to `border` and then the
  default underline. These values update the retained native editor through
  existing canonical decoration properties; they do not create a Material
  renderer or a second editing path.
- `contentPadding` contributes to framework-owned intrinsic geometry and maps
  once to the genuine editor's native content inset (`UITextField` rect
  overrides, `UITextView.textContainerInset`, or `EditText.setPadding`). Dart
  owns the editor frame; the native host does not perform structural layout.
  Padding, visual style, and border changes preserve editor identity, text,
  selection, composition, focus, and IME state.
- The omitted-padding outline default is normalized in Dart to Flutter's
  observable centered content rect: 16 logical pixels on every side with a
  56-pixel minimum outer height. `isCollapsed` removes that decoration
  minimum and defaults the content inset to zero.
- `prefixIcon`, `prefix`, `suffix`, and `suffixIcon` are not admitted until a
  native accessory representation passes the capability and identity gates.
  The former 48-by-48 slot minimum and 4-pixel slot gap were Material
  `InputDecorator` implementation details and are removed with the generic
  wrapper architecture.
- Material floating labels, label gaps (`OutlineInputBorder.gapPadding`),
  helper/error/counter content, error borders, prefix/suffix text/style/color/
  constraint conveniences, theme-derived defaults, and Flutter path/paint APIs remain not admitted;
  they are not promised as Phase 15 work without a new native capability
  decision.
- Grapheme-aware `maxLength` and `maxLengthEnforcement` are deferred to the
  input-formatter subsystem; Phase 13 does not mislabel UTF-16 length as Flutter
  character semantics.
- Form validation/autovalidation is synchronous. Asynchronous validation is not
  admitted by this phase.
- `AutovalidateMode.onUnfocus` is not approximated with editor-local focus; it
  fails loudly until a general focus-tree notification contract exists.
- Autofill hint support is the audited subset in `docs/API_FIDELITY.md`, not a
  claim that every Flutter hint has an equivalent on both platforms.

## Declined amendment: persistent multiline viewport padding

**Status: declined by the user on September 25, 2026; not implemented.**
The user chose to retain the current implementation rather than introduce the
proposed host. The accepted single-editor/no-wrapper decision above remains
authoritative. Native document-inset behavior is retained; this decision does
not waive the remaining editing, identity, scrolling or runtime checks.

The September 25 runtime reproduction with 128 pasted paragraphs shows that
`UITextView.textContainerInset` does not provide persistent top/bottom viewport
padding: UIKit automatically scrolls the document inset away while revealing
the caret. Empty/short-text inset tests pass, but do not cover this case.

A candidate correction is a dedicated native multiline-input host containing
one retained UITextView. The outer field would own decoration; the editor's
physical viewport would occupy the content rectangle computed by Dart from the
field geometry and contentPadding. UIKit would still own all text rendering,
scrolling, caret, selection, menus, composition, undo, and responder behavior.
No Flutter InputDecorator slots, native layout manager, second editor, gesture
implementation, padding masks, or scroll-offset correction loop would be added.

This would change the accepted native platform composition and decoration
ownership. It needs explicit approval and a concrete node/property-routing
design before production implementation. Approval must not be inferred from
this proposal. Existing TextField/IntrinsicLeafLayoutNode/editor/decorative
owners were inspected; none currently provides a separate stationary content
viewport. The proposed host is necessary only if persistent viewport padding
is chosen over UITextView's document-inset semantics.

Acceptance must cover initial empty/short text, automatic caret reveal after
large paste, manual scrolling, both selection handles, hit testing in padded
areas, focus, IME, autofill, accessibility, identity under padding updates,
single/multiline replacement, clipping, and both transports. Android mapping
must be verified independently; do not add a host there without evidence it is
needed. This proposal does not approve a public API or claim conformance.

## References

- `docs/TEXT_INPUT.md`
- `docs/API_FIDELITY.md`
- `docs/FFI_ABI.md`
- Flutter 3.47.2 `TextField`, `TextFormField`, `Form`, `FormField`,
  `AutofillGroup`, `AutofillHints`, and `EditableText` API documentation

## 2026-09-25 formatter admission amendment

The formerly deferred input-formatter subsystem is now implemented in
`natively_widgets`: ordered `TextInputFormatter` transformations, allow/deny
filtering, grapheme length limits and composition-aware enforcement. The same
native edit path serves TextField and TextFormField, including native autofill.
ADR-0022 governs observed-state reconciliation and no-replay acknowledgment.
Counter presentation and `expands` remain deferred/not admitted as classified in
`docs/API_FIDELITY.md`; this amendment admits no other editable surface.
