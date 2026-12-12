# SegmentedButton single-selection decision

The owner approved a horizontal, text-only stock segmented control with
exactly one selected value. Public admission awaits runtime evidence under
[ADR-0073](../../adr/0073-stock-single-selection-segmented-button.md).

## Native boundary

UIKit `UISegmentedControl` provides one selected index, native fitting,
per-segment enablement and a `.valueChanged` action for selection changes.
Its `noSegment` index makes programmatic clearing possible. An optional
selection contract also requires a second activation of the selected segment
to clear it, including from accessibility. The ordinary UIKit event does not
promise that action. UIKit displays a title or an image per segment.
`UIAction` construction also prefers the image when given both. See
[UISegmentedControl](https://developer.apple.com/documentation/uikit/uisegmentedcontrol)
and [selectedSegmentIndex](https://developer.apple.com/documentation/uikit/uisegmentedcontrol/selectedsegmentindex).

The centrally bundled MDC 1.14.0 has a `MaterialButtonToggleGroup` with
single selection and selection required. In single selection, switching
buttons changes both the former and new checked state. Consume the final
checked ID as one user proposal, with ordinary programmatic commits muted.
Confirm exact listener timing empirically on the bundled version. See
[MaterialButtonToggleGroup](https://developer.android.com/reference/com/google/android/material/button/MaterialButtonToggleGroup)
and [MDC segmented button guide](https://github.com/material-components/material-components-android/blob/1.14.0/docs/components/ToggleButtonGroup.md).

UIKit and MDC would own presentation, pressing and drag behavior, focus,
accessibility and internal segment layout. Dart would own `selected`, the
app's values of type `T` and user callback. Natively would own the retained
association, validate native selection events and reconcile the latest
requested selection at the end of native interaction. Reuse the native
property observation and reconciliation path used for `Switch` and `Slider`
where native end-of-interaction evidence permits it. A selection-only
committed update must retain the control and its segments.

## Pinned Flutter audit

Source is Flutter 3.47.2 at `d3b14c876900e553bc736ca19295fc09e3853e8e`,
`packages/flutter/lib/src/material/segmented_button.dart`.

| Surface | Proposed disposition |
| --- | --- |
| `SegmentedButton.key`, `segments`, `selected`, `onSelectionChanged` | Admit existing key and controlled callback semantics for a nonempty list of unique values and a set containing exactly one listed value. A null callback disables the full control. Activating the selected segment produces no callback. A rejected proposal must restore the app's selected value and allow repetition without an app rebuild. |
| `ButtonSegment.value`, `enabled` | Admit Dart-owned generic values and stock enablement. A programmatically selected segment may be disabled. |
| `ButtonSegment.label` | Admit the familiar `Text('…')` spelling for a nonempty single-line plain title. Reject omitted, styled, rich and arbitrary widget content explicitly. The native title supplies the accessible name, pending runtime verification. |
| `ButtonSegment.icon` | Outside this slice. Icon-only stock content may be possible after accessible labels and matched catalogue mapping are verified. A combined title and icon lacks a stock UIKit segment mapping. |
| `ButtonSegment.tooltip` | No shared stock per-segment mapping established. |
| `multiSelectionEnabled`, `emptySelectionAllowed`, vertical `direction` | No shared stock mapping. Baseline permits all three as opt-in behaviors. Android's capability alone does not establish the iOS contract. Horizontal order follows native layout direction on both hosts. |
| `showSelectedIcon`, `selectedIcon` | No shared stock mapping. UIKit's own selected treatment differs from Flutter's default leading checkmark. |
| `expandedInsets` | Ordinary composition can express padding or width constraints. Exact Flutter expanded sizing requires its own mapped layout contract. |
| `style`, `styleFrom` | Widget state styling and its convenience constructor have no shared stock mapping for the proposed slice. This includes text, foreground, selected and disabled colors, background, elevation, shadow and surface tint, icon styling, overlay, padding, sizes, border and shape, cursors, density, tap target, animation, feedback, alignment and splash. |
| `createState` and `SegmentedButtonState` | Flutter lifecycle and testing internals. Natively uses its existing element and native-control lifecycle. |

## Wire and verification decision

Reuse the retained native-control projection, typed leaf measurement and
stock layout. The ordered segment descriptor needs an opaque token, title
and enabled flag for each segment. Menu descriptors already encode an
ordered native item list and return a token mapped by the framework. Use the
same transport pattern with a separate validated descriptor for this control.
Generic values stay in Dart. A terminal event refers to its attached control
and the segment token. It must never select the new occupant of a reordered
index. A host selection write must use the existing muted programmatic path.
Fit from native content with parent constraints applied by Natively layout.
The optional capability, node and event IDs, descriptor format and typed
measurement revision require a scoped ADR and canonical registry recheck
before allocation.

Require matched tests for selected and disabled semantics, exact single
proposal delivery, rejected and accepted actions, external changes,
selection-only updates, reordered and removed values, sizing and RTL.
Measure UIKit and MDC in a normal attached window. Verify accessibility
activation on each runtime separately from ordinary touch. If native event
timing or accessibility requires replacing the stock interaction owner,
bring that evidence back for review before implementing.
