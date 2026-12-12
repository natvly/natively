# Switch native control proposal

The approved ownership and wire reservation are in
[ADR-0070](../../adr/0070-stock-native-switch.md). The
[implementation report](switch-validation.md) records verification and open
release checks. The tables below distinguish the production candidate from
stock-control evidence collected before implementation.

## Pinned Flutter API

`packages/flutter/lib/src/material/switch.dart` at Flutter 3.47.2,
Dart 3.13.2, framework `d3b14c876900e553bc736ca19295fc09e3853e8e`.
`Switch` and `Switch.adaptive` are const. Both require a Boolean `value`
and nullable `onChanged`. Flutter displays a disabled control when
`onChanged` is null. The callback reports a proposal. The caller's
next `value` remains authoritative.

| Flutter parameters and public properties | Disposition for the staged implementation |
| --- | --- |
| `key`, `value`, `onChanged` | Admit standard identity and the controlled Boolean using stock UIKit and MDC controls. |
| `padding` | Admit from the existing directional Padding owner, outside the native control. Null preserves the current fitting. |
| `activeTrackColor` | Deferred to control theming. Matched evidence for setting and clearing the override and retaining inactive and disabled appearance is still required. |
| `activeColor` | Deferred to control theming. Flutter deprecates this alias and resolves Material and adaptive color precedence differently. |
| `activeThumbColor`, `inactiveThumbColor`, `inactiveTrackColor`, `thumbColor`, `trackColor` | Defer to control theming. Stock APIs expose different roles and state selectors, which need default-preserving tint and disabled-state verification. |
| `activeThumbImage`, `onActiveThumbImageError`, `inactiveThumbImage`, `onInactiveThumbImageError`, `thumbIcon` | Outside this native mapping. MDC exposes thumb icons. UIKit's documented thumb tint and deprecated track images do not establish equivalent thumb image or image-loading lifetimes. |
| `trackOutlineColor`, `trackOutlineWidth`, `overlayColor`, `splashRadius` | No shared stock Material outline or ripple equivalent in UIKit. Do not paint a replacement control. |
| `materialTapTargetSize` | Do not expose a Material target selector with insufficient evidence for the corresponding UIKit semantics. Keep platform fitting and interaction regions. |
| `dragStartBehavior`, `mouseCursor`, `focusColor`, `hoverColor` | Outside the stock native input contract. Native recognizers, cursors, focused/hovered appearance and input priorities remain native. |
| `focusNode`, `onFocusChange`, `autofocus` | Defer to shared non-editor focus ownership. Existing text editor FocusNode association is not a switch focus mapping. |
| `applyCupertinoTheme` (`.adaptive` only) | Outside admission. UIKit and MDC resolve their native styles and the actual OS determines the adaptive factory. |

The implementation adds an explicit `semanticsLabel` Natively extension for
the native accessible name. It uses the same native label capability as
existing controls. UIKit and Android expose switch role, enabled state
and on/off value through the actual control. Host-created state value and
actions take precedence over application text.

Most materially, the default constructor uses the platform control on
both OSes. It does not promise Flutter's custom Material painting on iOS.
The separate adaptive constructor is intentionally omitted for this slice.

## Existing abstractions and ownership

- `NativeControlElement`, the ordinary projection and the existing node
  lifetime remain the owners of native identity.
- `NativeControlRootElement.adoptNativeProperties` captures observed
  native state for the next acknowledged commit. Existing text input uses
  it to avoid rewriting state already held by native controls.
- The existing intrinsic measurement service and request cache own
  standalone native-leaf fitting. A switch needs its stock measured size
  with the same factory/theme as the mounted view. A guessed fixed size
  would lose actual native rendering and interaction geometry.
- The host capability handshake identifies a wire implementation that can
  measure and mount the switch. Existing hosts without it remain
  compatible for existing widgets. Constructing a switch against such
  a host would report that the capability requires rebuilding the host.
  The required stock controls exist on the supported OS versions with the
  project's bundled MDC dependency.

Dart owns the requested Boolean and label. Natively owns validation,
node lifetime, and updating the committed diff baseline from an observed
terminal change. UIKit `UISwitch` and Android MDC `MaterialSwitch` own
native touch, drag, accessibility, value animation and temporarily visible
interactive state. A terminal event proposes the native Boolean to Dart.
An accepted proposal needs no repeated native write. A rejected proposal
diffs the unchanged requested Boolean against the observed native value
and restores it in the next ordinary accepted commit. A failed commit
retains the observation. Programmatic Android checked-property writes
must not echo into the application listener.

## Required independent evidence

Confirm with stock controls when tap, drag release, cancellation and
accessibility deliver changes. Check whether a change can still be reported
while tracking, and measure the actual fitted size and native disabled
behavior. A native change during tracking would need a different terminal
boundary and review. Then test accepted and rejected controlled values,
changes during interaction, one callback per user change, programmatic
changes without feedback, retained identity across resize/theme updates,
and native label/role/state. Verify the old-host capability rejection
before creating native nodes. Native Swift and Kotlin tests must also
verify the additive request and event decoding.

## Recorded stock and Flutter behavior

| Observation | UIKit on iOS 26.4 | MDC on Android 16, API 36 |
| --- | --- | --- |
| Fitted control | 63 × 28 pt | 156 × 144 px at 3× density |
| Tap and drag | One value change each after tracking. No further callback when disabled. | One checked callback each during ACTION_UP. The view still reported pressed while dispatching the terminal event. Disabled input emitted no callback. |
| Programmatic assignment | `setOn` changed value without sending a callback. | `isChecked` changed value and invoked the same checked listener. |
| Native accessibility tree | Switch role and values 0 / 1 | Checked state, enabled state and application content description |

The pinned [Flutter oracle](switch_oracle_test.dart.txt) passes the default
Material and adaptive Cupertino controlled-value cases. Two successive
rejected taps propose true twice. A programmatic true value emits no
callback, and the next tap proposes false. A disabled tap emits nothing.

Android delivery happens in the platform touch-up call. The Dart observation
uses the normal queued reconciliation rather than synchronously writing the
control inside that platform callback. The host suppresses its checked
listener only around writes from the accepted property batch.

Sources: [UIKit UISwitch](https://developer.apple.com/documentation/uikit/uiswitch)
and [MDC MaterialSwitch](https://developer.android.com/reference/com/google/android/material/materialswitch/MaterialSwitch).
