# Native retained-content showDialog verification

> Historical record. See the [current dialog contract and verification](dialog-extensions-validation.md) for changes to this scope.

The owner rejected the shipped UIKit form-sheet presentation for ordinary
builder content. Its retained layout and interaction results remain
historical evidence. The [centered iOS correction](retained-ios-dialog-review.md)
is incomplete.

The bounded production entry is `showDialog<T>` with `context`, `builder`,
`barrierDismissible`, `useSafeArea`, `useRootNavigator` and `routeSettings`.
An immediate `AlertDialog` uses the [stock alert path](alert-dialog-validation.md).
The first builder execution inherits the presenting geometry. Retained
content then mounts inside the measured route. `Navigator.pop<T>(value)`
supplies its typed result. The existing viewport observes the native window
size and passes a separate available content constraint where the platform
offers one. The host leaves the editor and ordinary State mounted during
layout, keyboard changes and in-place actions. [ADR-0077](../../adr/0077-native-retained-dialog.md).

## Runtime checks

| Runtime | Result |
| --- | --- |
| iPhone 17e, iOS 26.4 simulator | Edited a native text field with the software keyboard shown, hid it, and retained the same editor identity and text. The form-sheet content viewport grew from 244 to 354 points and returned to 244. The native keyboard presentation reported a 545-point viewport. Two Preview actions left the route open. Finish returned `2 retained draft` exactly once. UIKit dismissed an unlocked sheet through the visible backdrop and through a downward swipe on separate presentations. Both gestures were blocked for the locked sheet, which still accepted explicit pop. |
| Android API 24, historical emulator run before the Material custom-panel change | Edited a native EditText with the software keyboard shown and hid the keyboard through native Back. The same EditText and its text survived both operations. A separate physical tap on Hide keyboard changed the input method's `mInputShown` from true to false and retained the entered text. The floating content viewport grew from 266 to 376 logical pixels and shrank to 266. Finish returned `2 retained draft` once. Outside tap and Back each returned null for separate unlocked dialogs. The locked dialog stayed open on both native attempts and accepted explicit pop. |
| Earlier Android host from `4cfe37590a3e` | The native binary had no floating-dialog export. The current Dart entry reported capability false and rejected before presenting. |

Android's native floating window reports an `AT_MOST` height for available
content before its exact sheet placement pass. The adapter preserves that
offer separately from observed bounds. The device confirmed that a stale
exact bound would otherwise strand the dialog at the previous content height.

UIKit owns adaptive form placement. The iPhone runtime used a bottom-attached
native sheet. The extent of exposed backdrop depends on the native
presentation size. `barrierDismissible` permits UIKit's native exposed-area
and swipe dismissal, when UIKit offers them. On Android it permits native
outside touch and Back. Native dismissal returns null. Explicit pop works
for either setting. Back can separately hide the Android software keyboard
while the dialog remains open.

UIKit uses the existing sheet options capability. A host advertising version
1 uses the existing native large form. Version 2 supplies content fitting.
The deployment target remains iOS 15. The actual live UIKit test was on 26.4.
An older Android host needs the independent floating-dialog capability.
Spoken assistive tech, physical devices and older UIKit runtimes were outside
these checks.

## Flutter 3.47.2 audit

Pinned Dart 3.13.2 and framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`. See the
[editable and persistent action oracle](dialog_alert_oracle_test.dart.txt).

| Flutter parameters | Status |
| --- | --- |
| `context`, `builder`, `useRootNavigator`, `routeSettings`, `useSafeArea` | Admitted. Existing route selection and native environment, with optional Dart SafeArea. A caller-local nearest Natively theme and text direction are captured inside the dialog. |
| `barrierDismissible` | Admitted as the platform dismissal policy above. |
| `barrierColor`, `barrierLabel` | Not admitted. The platform owns backdrop appearance and its modal accessibility surface. |
| `anchorPoint`, `fullscreenDialog` | Not admitted in this native floating/adaptive form. |
| `traversalEdgeBehavior`, `requestFocus` | Not admitted. Native window focus and in-dialog native controls retain their ordinary behavior. |
| `animationStyle` | Not admitted. Presentation and dismissal use the native transition. |

`isDialogSupported` is the Natively query for retained content.
`AlertDialog.isSupported` checks the separate stock alert capability.

Reproduce with the [public app fixture](dialog_public_runtime_probe.dart.txt),
[UIKit driver](dialog_public_ios_test.swift.txt) and
[Android driver](dialog_public_android_test.kt.txt). The UIKit probe assigns
an accessibility identifier to each native text-field instance in the
copied Runner to distinguish retention from a value restored on a new editor.
Both drivers passed through the public package export. The pinned oracle and
361 Dart regression tests passed, covering the explicit wire marker and
existing route settlement and retirement.

## Android system appearance regression · 11 December 2026

On the existing Pixel 9 Pro emulator (API 36), the floating window's visible
surface previously sampled white before and after a live system switch to
dark mode. The revised host uses the Material dialog window drawable. On
cold presentation the sampled surface was `#FEF7FF` in light and `#131117`
in dark. The open dialog followed light, dark, then light again and kept the
same editor, text and in-place Preview state. Finish returned the typed
result once. The public fixture exercised keyboard dismissal and growth
from 265 to 375 logical pixels, followed by shrink to 265, in both modes.
Back and outside touch dismissed unlocked dialogs with null. Locked dialogs
stayed open and accepted explicit pop. This change affects the Android
floating window only. Material bottom-sheet surface tests also passed.

## Light and dark runtime checks · 11 December 2026

The existing iPhone 18 Pro Max simulator ran the public widget fixture on
iOS 27.0 (24A434) in both appearances. UIKit used a bottom-attached form
sheet in portrait. The dialog grew from 244 to 354 points and back to 244
in each mode. In-place Preview preserved native editor identity and typed
text through keyboard show and hide. Locked and unlocked backdrop taps and
downward swipes followed their respective native dismissal policies.
Explicit Finish returned one typed result.

During a light-to-dark-to-light switch with the dialog open, the sampled
sheet pixel's mean sRGB channel value changed from 0.878 to 0.125 and back
to 0.878. The same editor, its text and the Preview count survived the
switch. Finish returned `1 live appearance` once. The Android API 36
fixture likewise passed both cold appearances and a round-trip live
appearance change with the editor retained.

These checks used disposable app builds with the vendored Natively SDK.
The original iPhone dark appearance was restored and FreshLine returned to
the foreground with its original app process and debugger still attached.

## Material custom-content panel · 11 December 2026

The Android retained route now mounts in the actual Material alert window
through `MaterialAlertDialogBuilder.setView`. The app's builder still owns
its content, callbacks and typed pop. Material owns the surface, insets,
window animation, focus and cancellation. This retained path supplies
neither a stock alert title nor stock native actions.

The public fixture ran on the existing Pixel 9 Pro emulator (API 36).
Cold light and dark runs each verified the Material custom panel and
inset drawable, opening and hiding the software keyboard, content height
`265 → 375 → 265` logical pixels, editor retention, and one typed result.
Unlocked outside tap and Back each returned null. Both attempts left the
locked route open for explicit pop. The app's retained action buttons
were available as named targets to UI Automator.

With the dialog open, the default Material surface changed
`#ECE6F0 → #2B2930 → #ECE6F0`. An explicit app-supplied Material alert
overlay changed `#FFE2F0 → #234120 → #FFE2F0`. Both runs retained the
same dialog, editor, text and Preview state and returned
`1 retained across theme` once. Cold surface samples include window
elevation and are separate from these shape-fill values.

Robolectric on API 24 and 34 checked light and dark against independent
stock Material windows, reattachment, and isolation from a closed
session. Host tests checked reset before and after presentation. The
five Material bottom-sheet appearance checks and all 3,017 Dart package
tests passed. The new Android adapter ran on API 24 in Robolectric only.
