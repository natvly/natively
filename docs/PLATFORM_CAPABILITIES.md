# Platform Capability Model

## Purpose

Natively's goal is to render **real native components and platform behaviour**, not to force every Flutter concept into a fake native equivalent.

Every proposed widget or feature must be classified before implementation.

## Capability classes

### Public SF Symbols catalogue — approved 2026-11-04

The existing native image/attachment projection (Class B) and native button/bar
controls (Class A) admit every public release name in the identified Apple SF
Symbols baseline, including public aliases, localized/directional variants and
usage-conditioned names. UIKit owns rendering and automatic native adaptation.
Only the existing curated `arrowBackward` pair promises per-icon Dart direction
selection; lack of another fixed pair cannot exclude a public symbol. Native
images and text attachments can adapt differently; no container trait override
or synthetic mirroring is added to equalize them.

No new capability, ABI or renderer is needed. Existing minimum-version validation
and UIKit lookup reject unavailable selections clearly, without substituting
another glyph. `introducedIn` records minimum OS metadata, not live capability.
Apple usage permission remains separate from technical availability. See
[ADR-0038's accepted amendment](adr/0038-adaptive-native-icons.md#accepted-amendment--complete-public-catalogue-and-uikit-direction-2026-11-04)
and the [catalogue contract](../tool/icon_catalogues/README.md). Runtime visual
acceptance gaps remain explicit; the surface is experimental and Phase 15 open.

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

Neither a correct native mapping, admitted compatibility behavior (including a
documented/tested no-op), nor an approved graphics-surface implementation covers
the request, after the assessment required by
[COMPATIBILITY](COMPATIBILITY.md#native-alternatives-across-platforms-and-runtime-versions).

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
6. native alternatives and intentional no-ops have been assessed under COMPATIBILITY;
   validated fallbacks, documented/tested no-ops, unsupported platform asymmetry
   and unverified runtime coverage are distinguished; declared availability-boundary
   behavior, resulting limitations and caller adaptation are documented and tested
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
- Keyboard dismissal: manual by default; `onDrag` uses UIKit immediate dismissal
  and Android IME hide after native touch slop. The experimental Natively
  `interactive` option uses reversible UIKit dismissal and the approved Android
  immediate-on-drag fallback. It requires independent `scrollKeyboardDismissal: 1`
  host support; missing or unknown versions reject before effects.
- Unsupported: any Flutter API requiring custom caret/selection overlays,
  renderer gesture semantics, or Material decoration emulation.


## AppBar secondary content and placement — ADR-0042

Experimental Class A/C native content: plain Text subtitle with optional partial
font/color/direction. Android Toolbar/CTL and iOS 26+ managed compact/expanded
subtitles own presentation. Supported iOS releases before iOS 26 deliberately
display neither subtitle nor styling, with no prompt/titleView or geometry change. The existing measurement
context exposes `appBarContentVersion` (independent projection capability 1) and
`supportsAppBarSubtitle` (protocol plus numeric OS availability). A missing host
capability is separate from the admitted older-OS no-op.

Android nullable compact/expanded start/center placement uses native centering and
gravity, with native defaults restored on clear; it is a documented iOS no-op.
Experimental `AppBar.centerTitle` resolves into that existing compact request:
Android-specific `titleAlignment` wins, otherwise true→center / false→start /
null→omission. An effective explicit Android request requires existing
`appBarContentVersion == 1`; no new capability is introduced. On iOS all three
shared values emit no alignment property and require no alignment capability.
Subtitle and composed-content prerequisites remain independently applicable.
Automatic native wrapping/truncation remains authoritative. No exact line count,
forced newline, search lifecycle, new scheduling or native structural-layout
ownership is admitted. Android intrinsic capability 3/v15 carries identical
optional metric intent through the existing measurement service/cache/transport.

## Adaptive AppBar search entry — ADR-0044, capability 1

`appBarSearchEntry` is independent of search, results lifecycle, hidden cleanup,
placement, configured-button and intrinsic capabilities. Nondefault icon/field/none
requires version 1 before mounted or measurement effects. Adaptive emits no new
property and does not require/upgrade entry support. Explicit appBar still requires
its separate placement capability. Existing search/results/cleanup prerequisites
remain mandatory. The numeric capability describes host protocol, not OS API
availability. Apply ADR-0044's approved native fallback mappings independently.
The capability is unchanged by the 2026-11-01 retirement of the iOS inline field:
an iOS host maps field to its separate row for both placements, so version 1
does not promise inline field placement on iOS.

Mounted `searchEntry` is absent for adaptive or the string icon/field/none.
Unknown types/values and unequal retained entry reject in complete prevalidation.
Dev and FFI carry the same generic property semantics. The optional FFI capability
export and development context report the same independent version. Android
AppBar intrinsic v18 appends one entry byte to the complete v17 record; existing
v14 nested-button capability selection is unchanged. See FFI_ABI for exact framing.
No new event, publication opcode, ABI 8 admission, scheduling or renderer is added.

### Circular progress / passive AppBar status (ADR-0046)

Independent capabilities are `circularProgress` (1/2, current hosts 2) and
`passiveAppBarActions` (exactly1). Active platform variant/style requires circular
capability2/mapping2; omitted selectors retain capability1/mapping1. They are not inferred from subtree/button/search support.
Missing/unknown/unsupported hosts reject requested use before measurement or
publication. Android static AppBar intrinsic version5 is additionally required
for passive-action fitting; ordinary prior requests keep their versions.

Android24+ has a concrete native MDC1.14 Expressive indeterminate/determinate
mapping, with explicit native flat/wavy selection in either mode. iOS16+ uses
UIKit medium/large activity (both native styles available since iOS13). Valid
numeric input displays indeterminate activity on iOS; Android-only track color,
thickness, gap and variant are documented no-ops. UIKit style is an Android no-op.
Selectors are independent. Invalid arguments still fail before effects. There is
no OS availability boundary within these floors: MDC1.14 is bundled, and both
UIKit styles predate the floor. Native UIProgressView is not substituted. No renderer or SwiftUI dependency is introduced. Current execution covers
Android36 and iOS26.4/27; older runtime execution is an acceptance gap, not a silent
fallback or a claim of verified availability. macOS progress is unsupported.

### Application MenuAnchor — ADR-0047

`appBarMenuVersion` is independent of button hosting, subtree, AppBar fitting and
search capabilities. Accepted D1–D4/E1–E4 negotiation is:

| Known version | Admitted protocol requests |
| --- | --- |
| 2 | Compatible flat AppBar MenuAnchor declarations, controller commands and root lifecycle observations. |
| 3 | Version 2 behavior plus body anchors and recursive SubmenuButton declarations in either location. |
| 4 | Version 3 behavior plus styled MenuItemButton command leaves, descriptor4. |
| 5 | Version 4 behavior plus explicit destructive MenuItemButton command leaves, descriptor5. |
| Missing, 0, 1 or unknown | Reject requested use before publication; never flatten hierarchy or silently omit actions. |

Current Android and iOS17.4+ hosts report **5**; iOS16–17.3 reports **0** under the
owner-approved initial availability amendment of5 November2026. Natively's minimum
iOS16 is unchanged. Known2 compatibility remains; an OS number alone never upgrades
a missing/unknown protocol. Apps inspect the existing root measurement-context
snapshot before constructing MenuAnchor and choose a meaningful ordinary action
or alternative UI. Unavailable declarations remain unsupported requests rejected
before publication under COMPATIBILITY/ADR-0006, not inert menus or action-dropping
no-ops. Detached controller open/closeChildren still fail with StateError; detached
close is harmless. See the complete [application example](NATIVE_MENUS.md).

Body live IconButton content additionally requires known subtree capability **2**,
finite parent max-width/max-height and configured-button **NATM/NATR23** fitting
(iOS mapping9/content11, Android mapping3/content5). Subtree2 includes the previous
AppBar subtree1 behavior; AppBar composition accepts known1/2 and keeps its existing
button-hosting/fitting prerequisites. Menu3/4 alone does not authorize composed
hosting or a measurement request. Plain projected body buttons retain their
existing configured-button measurement path; they do not require23 merely because
they are associated with a menu. See [FFI_ABI](FFI_ABI.md#body-menuanchor--recursive-hierarchy--adr-0047-e1e4).

`closeChildren()` requires attachment. For flat declarations it intentionally does
nothing, including UIKit's internal wrapper; for hierarchical declarations it
throws `UnsupportedError` because child-only native dismissal has no admitted
mapping. It never substitutes for `close()`, which requests complete dismissal.
Root `isOpen`/`onOpen`/`onClose` do not report child navigation.

Android24+ bundles official Compose Expressive menus. UIKit visible direct
programmatic opening uses public UIButton primary action on17.4+. The public
edit-menu interaction exists from16, but its wrapper adds an activation and is
removed from visible-trigger presentation. Automatic More retains its separately
approved edit wrapper on admitted runtimes. D5 public preferredElementSize is
absent. Actual16–17.3 execution is unavailable and cannot be inferred from modern
execution/target16 compilation; older menu admission is now a separate follow-up,
not an initial experimental-scope gate. See
[ADR-0047](adr/0047-appbar-application-native-menus.md) and the
[resolution report](tasks/app_bar_native_menu_2026-11-03/implementation/commit-review-resolution-2026-11-05/README.md).
