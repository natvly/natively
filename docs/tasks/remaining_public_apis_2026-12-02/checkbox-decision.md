# Checkbox native mapping decision for review

Status: candidate ownership and acceptance boundary. The current mapping
preflight identifies two representation decisions and an accessibility
boundary. No production ABI allocation is proposed yet.

Apple limits the checkbox style of UISwitch to the Mac idiom in Mac Catalyst.
On iPhone and iPad it remains a slider switch. Android has the stock
tri-state `MaterialCheckBox`. A shared Checkbox therefore needs a decision
about whether a native UIKit button with system checkbox symbols is an
acceptable iOS representation.

## Candidate slice

Dart owns the requested state and whether the user can activate the control.
The observable pinned cycle is unchecked → checked → mixed → unchecked in
tristate mode, and unchecked ↔ checked otherwise. Null requested value
requires tristate. A null callback disables activation. Accepting a native
proposal must avoid a duplicate write. Rejection must preserve the requested
state without requiring an application rebuild.

- On Android use `MaterialCheckBox`. Review a narrow override of its public
  `toggle()` operation in tristate mode. Stock toggle uses the binary checked
  flag. The native control still owns touch, ripple, animation and focus. It
  commits the next checked state using its existing setter. The API 24
  probe requires a compatible state description for mixed state. Keep the
  default MDC state descriptions on API 30 and later.
- On iOS use a real `UIButton` with stock square, checked square and mixed
  square SF Symbols, and native primary action delivery. Native UIKit owns
  highlight, press, focus, cancellation and rendering. The three-state symbol
  projection and semantics are Natively configuration. The supported public
  toggle trait starts in iOS 17. Apply the disabled trait explicitly if
  replacing the native button traits. Review providing the native button
  role and a localized checked/mixed value on iOS 16.
- Reuse Switch's observation/commit owner if both platforms demonstrate a
  terminal state that the root can adopt. If the UIKit button must wait for
  app commitment before changing its symbol, keep that projection distinction
  explicit and verify that rejection does not create a redundant transition.
- Reuse the intrinsic native fitting service. Probe the actual mounted
  factories and native touch ranges. A new view type and request record, if
  needed, require an approved wire decision after the native representation
  passes. No measurement version is reserved by this preflight.

## Device evidence

| Device | Observation |
| --- | --- |
| Android 7.0, API 24 | Stock MDC tap produced unchecked → checked → unchecked. Starting mixed, accessible `ACTION_CLICK` produced checked. The proposed native `toggle()` override produced unchecked → checked → mixed → unchecked through accessibility actions at the same bounds. Native tap, touch cancel and disabled action rejection passed. |
| Android 7.0, API 24 | Stock mixed and unchecked both exposed `isChecked == false`, with no state description. `ViewCompat.setStateDescription` exposed a distinct mixed value through the AndroidX accessibility node while retaining the checkbox role and label. Service consumption and spoken feedback remain open. |
| iOS 26.4 | A stock UIButton with SF Symbols and the public toggle trait exposed a Button with the unchanged label and three distinct accessible values, and used native primary actions. A plain button-trait candidate on the same runtime exposed the same distinct values. The toggle-trait candidate required an explicit disabled trait to expose disabled state. Native disabled touch left the value unchanged. |

The iOS reference fixes the button at 50 × 50 pt to isolate input and
accessibility. It does not choose production fitting. The iOS 16 branch
was simulated using the ordinary button traits on iOS 26.4. Real iOS 16
execution, spoken announcement and direct VoiceOver activation remain
open. The [Android probe](checkbox_android_probe.kt.txt),
[iOS reference](checkbox_ios_reference.swift.txt) and
[iOS UI test](checkbox_ios_ui_test.swift.txt) reproduce these observations
in the disposable Switch verification scaffold.

The implementation review held this candidate. The UIKit evidence establishes
a button with a toggle trait and distinct state values. It does not establish
platform-owned checkbox appearance or a checkbox role. Before allocating an
ABI, identify a native Checkbox representation or review that difference
explicitly, then verify older-OS state descriptions with assistive technology.

The release probe must compare real click, accessibility activation,
disabled rejection, cancellation, the three-state cycle, native role and
spoken state, and unchanged identity under resizes and explicit app updates.
A menu-only checked row, an iOS binary slider with a different role, or a
Dart-drawn box cannot substitute for this contract.

## Pinned API fidelity

Flutter 3.47.2 / Dart 3.13.2 at
`d3b14c876900e553bc736ca19295fc09e3853e8e`, Material `checkbox.dart`.
The default and adaptive constructors have the same arguments. The
candidate uses a native default constructor, pending a separate decision
on whether to add the adaptive alias.

| Surface | Proposed disposition |
| --- | --- |
| `key`, `value`, `tristate`, `onChanged`, `semanticLabel` | Admit after the native states, null validation, action and accessibility contracts pass. Reuse app ownership and ordinary key identity. |
| `activeColor`, `fillColor`, `checkColor` | Defer to the control theming review. Compare each native mark, icon and fill state and clearing against the retained factory defaults. |
| `focusNode` | Deferred to shared non-editor focus. |
| `autofocus`, `focusColor`, `hoverColor`, `mouseCursor` | Defer focus control to shared focus. Native hover, color and cursor affordances use the platform behavior for the initial slice. |
| `overlayColor`, `splashRadius` | Outside the proposed cross-platform native feedback mapping. UIKit owns button feedback. |
| `materialTapTargetSize`, `visualDensity` | Defer until stock native fitting, allocated target and visible shape can be verified independently. |
| `shape`, `side` | Outside the proposed stock system-symbol representation. Reconsider only with a native mapping independent of custom drawing. |
| `isError` | Defer to control error state and accessibility. MDC exposes an error state. UIKit needs a deliberate semantic and native appearance decision. |

The accepted Drawer exclusion and existing unsupported boundaries remain
tracked by the [application API inventory](README.md). Radio needs its own
choice-group and keyboard/focus audit. This Checkbox candidate does not
introduce a reusable selection group or imply that UIKit offers a native
two-thumb range control.

[UIKit checkbox style](https://developer.apple.com/documentation/uikit/uiswitch/style-swift.enum/checkbox)
and [toggle trait](https://developer.apple.com/documentation/uikit/uiaccessibilitytraits/togglebutton).
[MDC MaterialCheckBox](https://developer.android.com/reference/com/google/android/material/checkbox/MaterialCheckBox)
and [AndroidX accessibility state descriptions](https://developer.android.com/reference/androidx/core/view/accessibility/AccessibilityNodeInfoCompat#setStateDescription(java.lang.CharSequence)).
