# Native dialogs · 12 December 2026

Experimental. This record supersedes earlier sheet, widget-slot, button-order
and input limitations for the tested hosts. See the [developer guide](../../../packages/natively/doc/native_dialogs.md)
and [ADR-0077](../../adr/0077-native-retained-dialog.md).

## Existing abstractions inspected

The dialog builder, presentation root, native page transaction, stock picker
host, sheet options decoder, native theme property and typed settlement
already carry one presentation through release. Keep those owners. The
retained builder can run during route selection and again after measurement.
Keep side effects outside the builder.

## Reason a new abstraction is necessary

[UIKit alerts](https://developer.apple.com/documentation/uikit/uialertcontroller)
have native text fields and dismissing actions. UIKit supplies no arbitrary
widget slot. A centered UIPresentationController gives the retained route
its own bounds, backdrop and dismissal target without altering the private
alert hierarchy. [MaterialAlertDialogBuilder](https://developer.android.com/reference/com/google/android/material/dialog/MaterialAlertDialogBuilder)
provides setView for the existing retained route. AlertDialog.custom makes
widget ownership explicit. Its actionArea takes existing buttons. A
controller addresses existing stock slots, and a submission carries one
terminal input snapshot. Neither needs another route coordinator.

## Ownership analysis

- Dart owns the typed result, widget layout and explicit pop from custom actions.
- Natively owns presentation selection, the custom iOS frame and backdrop,
  validated input descriptors and matching one terminal event to the route.
- The platform owns transitions, editor state, stock chrome, button layout,
  actual activation and native list selection. An ordinary action never requests
  a field snapshot. Only submit captures input. Programmatic pop, outside
  dismissal and Back carry no native input.

## API fidelity and migration

Flutter 3.47.2 at d3b14c876900e553bc736ca19295fc09e3853e8e, Dart 3.13.2.
The [complete constructor audit](dialog-correction-review.md) applies with
these changes. Widget title and content are admitted via the custom constructor.
Arbitrary action widgets are admitted as a composed actionArea with explicit
pop. Stock actions remain typed native declarations. The title and content
getters now have type Widget? so callers reading Text.data must narrow first.
Android assigns two unqualified actions to negative then positive. Explicit
slots retain priority. Material decides visual order. Native input, controller,
resource options and action roles are Natively extensions. There is no
claim of Flutter rendering or callback parity.

## Public device checks

- iPhone 18 Pro Max, iOS 27, light and dark. A plain Text root was centered
  within 8 pt horizontally and 40 pt vertically with zero sheets. Outside tap
  returned null. A locked widget editor retained its draft and an ordinary
  button returned true. A stock alert returned the selected result. Live
  prompt updates preserved typed input. Secure submission and cancellation
  were checked separately.
- Pixel 9 Pro, Android API 36, light and dark. Checked stock and widget paths,
  live prompt updates, secure submit and cancel, plain list, single and multiple
  selections, resource layouts and Back-only dismissal.
- Four Dart packages passed 2,336 tests. Six isolated Swift decoder tests
  passed, including rejection of prefilled secrets and invalid capture indices.
  These counts exclude the wider Swift suite and older physical devices.

## Boundaries

Android host 5 closes the earlier adapter, cursor, key listener and mixed
Material button gaps through per-presentation application bindings.
The app implements NativelyDialogProvider. NativelyDialogBinding receives
the existing Material builder, then the live AlertDialog and a cleanup
callback. A native object needs synchronous Android access and cannot be
replaced with a Dart widget or serialized callback. The application handles
native-only button callbacks. Such a dismissal returns null to Dart.
The native row listener maps positions to declared Dart results. The
framework owns the fragment listeners and the retained body’s setView.
The app owns its cursor, key policy and ordering of bound data.

Pixel 9 Pro API 36 tests in light and dark exercised an ArrayAdapter row
returning 22, MatrixCursor row returning 11, native key handling that changed
the visible title, and a native positive action alongside a retained Dart body.
The four Dart suites now total 2,338 passes. The binding is an Android extension
to the previously audited Flutter baseline. App implementations of additional
builder overloads still need their own tests. Back cancellation on both the
cursor and mixed dialog returned null. Both appearances released the cursor
on cancellation and on selection. The positive callback fired only on activation.

XML layouts have no automatic Dart result binding. Use the custom constructor
for callback-driven bodies. Android component overrides equal to default role
colors can be ambiguous during theme projection. useNativeColors leaves the
native palette in control. Hardware key navigation, spoken screen readers,
resource shrinking and older-device interaction were not verified here.

Arbitrary UIKit stock subviews, a stock action dismissal veto and a UIKit
stock choice list are not admitted. There is no supported native slot for
these behaviors. Use the centered widget path.

## Release-readiness follow-up · 12 December 2026

Status remains experimental. The following results supersede the earlier
coverage counts for this run.

### Existing abstractions inspected and ownership

The presentation root already offers bounded width. Dart's custom dialog
now gives its body that width inside the existing padding. Previously an
empty editor measured a single space and stayed 5 pt wide even after typing.
A regression test reproduced a 45 pt panel under a 300 pt offer. The panel
now takes 300 pt, with intrinsic title and footer widths. The ordinary
retained builder still fits its child independently.

UIKit owns keyboard movement. NativelyDialogPresentation previously used
a transition container guide that failed to clear the keyboard on rotation.
It now samples the same docked inset as the active host environment and
requests panel layout when the available offer changes. Existing observation,
route identity, and transaction owners remain in place. No new abstraction,
ABI, notification timing rule or editor-state replay was needed.

### Acceptance observations

- On the iPhone 18 Pro Max simulator, rotate with an active editor and the
  software keyboard open. Before correction, the Finish button ended at
  y=274 pt and keyboard started at y=260 pt. After correction, the editor
  was 776 pt wide, and Finish ended at y=176 pt at Large and y=185 pt at
  Accessibility Medium. Both completed a Home/return cycle, four repeated
  alert presentations and a stock prompt return. One earlier immediate
  accessibility read returned empty on activation. The repeated checks
  waited for the draft to become accessible and both returned the draft.
- On a physical iPhone 14 Pro Max running iOS 27.2.1, the development-signed
  release fixture passed secure submission and cancel, live prompt updates,
  plain centered content, locked widget editing, editor width and stock
  confirmation. This used the existing device appearance.
- On Pixel 9 Pro API 36, a separate instrumentation APK drove the code-
  and resource-shrunk release APK in both appearances. The original combined
  runner lost androidx.tracing.Trace during shrinking. The independent driver
  kept the same release settings, including keep rules for resources resolved
  by name. Both runs covered native bindings, choices, secure fields,
  keyboard rotation, Home/return and five cancel/confirm cycles. A fullscreen
  Android IME can own the screen until dismissed. The driver checks that
  state before looking for the underlying footer.
- At Android font scale 1.6, killing the background process with a dialog
  open started a fresh route on return. New dialog results worked. This
  does not restore the prior Dart future or draft across process death.
- Hot reload preserved the dialog body State on both targets, including an
  edited Android value. Hot restart disposed the old body and mounted a new one.
- XCTest audits covered descriptions, traits, clipping and hit regions for
  stock and labeled custom content. An unnamed empty field failed the
  description audit. Supplying a meaningful hint passed. TalkBack focus on
  Android moved from the title to Cancel using Tab. Enter dismissed the alert.
- Five Dart suites passed 2,710 tests including 371 layout tests. Targeted
  analysis was clean. The pinned Flutter 3.47.2 constructor classification
  still applies. The custom body sizing and UIKit ownership decisions are
  Natively-specific. No new API parameters were added in this follow-up.

### Remaining evidence

No physical Android device was connected. Older live OS versions, freeform
window resizing, spoken TalkBack output, VoiceOver navigation and speech,
and a full accessibility settings matrix remain unverified. The physical
iPhone check did not cycle its system appearance. These tests do not establish
support for reconstructing dialogs across process death.
