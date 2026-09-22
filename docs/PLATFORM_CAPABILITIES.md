# Platform Capability Model

## Purpose

Natively's goal is to render **real native components and platform behaviour**, not to force every Flutter concept into a fake native equivalent.

Every proposed widget or feature must be classified before implementation.

## Capability classes

### Class A: Native control

Directly represented by a real native platform control.

Examples:

```text
Text        -> UILabel / TextView
Button      -> UIButton / Android native button
TextField   -> UITextField / EditText
Switch      -> UISwitch / Android native switch
Image       -> UIImageView / ImageView
```

Preferred whenever a natural platform control exists.

### Class B: Native composition / platform layer

The feature can be represented using native views/layers/properties while Natively still owns its declarative semantics.

Examples may include:

```text
background colour
corner radius
borders
simple clipping
opacity
simple transforms
```

Exact mappings are platform-specific.

### Class C: Native platform subsystem

The feature maps to a larger native subsystem rather than a single view.

Examples:

```text
navigation
text input/focus/IME
lazy lists
scrolling
accessibility
menus
sheets
platform lifecycle
```

These require dedicated specifications.

### Class D: Graphics surface

The feature fundamentally requires custom graphics/raster/GPU rendering.

Potential examples:

```text
CustomPaint
arbitrary Path painting
shader effects
complex masks
custom canvases
```

These are outside the initial native-view-only core.

A future optional graphics surface may support them.

### Class E: Unsupported

No correct native mapping or approved graphics-surface implementation exists yet.

The API must not pretend to work.

## Decision rule

For every new feature, answer:

```text
Which capability class is it?
What real native object/subsystem implements it?
Does it require native materialisation?
Does it affect layout?
Does it require intrinsic measurement?
Does it require a new stacking/clipping boundary?
Does it require a dedicated subsystem spec?
```

## Native-first principle

When a real native component provides the desired semantics, use it.

Do not redraw a native control with custom painting merely to look like Flutter.

## Platform fidelity

Semantic parity does not require identical implementation or identical pixels across iOS and Android.

Natively should respect platform-native behaviour where the public Natively API permits it.

## Decoration

Decoration must not turn `Container` into an uncontrolled catch-all renderer.

Simple native-representable decoration should use platform-native view/layer facilities.

Examples:

```text
iOS:
UIView / CALayer properties

Android:
View backgrounds / drawable/layer APIs
```

If a requested decoration cannot be represented faithfully through approved native capabilities, classify it as:

- graphics-surface required, or
- unsupported

Do not approximate silently.

## Custom painting

Initial Natively core does not promise Flutter Canvas/CustomPaint compatibility.

If a graphics surface is introduced later, it must be isolated behind its own module and ADR so it cannot contaminate the native-control architecture.

## Feature admission gate

A public feature cannot be implemented until:

1. capability class is recorded
2. native mapping is defined
3. ownership module is identified
4. semantics are specified
5. required tests are identified
6. unsupported platform asymmetry is documented
7. if the feature is Flutter-like, the complete pinned-baseline API-fidelity audit from `docs/API_FIDELITY.md` is recorded before implementation and repeated before completion

## Phase 13 admission: native text input

- Capability class: C (native platform subsystem) backed by Class A controls.
- iOS: `UITextField` for single-line and `UITextView` for multiline.
- Android: `EditText` configured single-line or multiline.
- Native materialisation: one editor platform object per compatible `TextField`
  element; Phase 12 read-only selectable text remains a distinct logical type.
- Layout impact: intrinsic editable-text measurement only; Dart retains
  structural geometry.
- Native-owned behavior: cursor, selection UI, context menu, marked/composing
  text, keyboard/IME, autocorrect, secure glyphs, and accessibility editing.
- Focused visibility: Dart supplies content-space descendant geometry through
  the ABI v3 ensure-visible command; the native scroll host uses its physical
  offset, temporary keyboard-only end range, and 250 ms ease-out animation.
- Keyboard dismissal: manual by default; UIKit interactive dismissal and
  Android IME hide after native touch slop are admitted mappings for `onDrag`.
- Unsupported: any Flutter API requiring custom caret/selection overlays,
  renderer gesture semantics, or Material decoration emulation.
