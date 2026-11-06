# Proposed bounded amendment to ADR-0038: checkmark bubbles

Status: **SUPERSEDED, 2026-11-04 — not adopted.** The owner approved a consistent
catalogue-wide UIKit direction contract, replacing this two-symbol exception.
See the [accepted amendment](../../adr/0038-adaptive-native-icons.md#accepted-amendment--complete-public-catalogue-and-uikit-direction-2026-11-04).
The original proposal below is retained as investigation history.

This text is an exact proposed addition to ADR-0038's direction rule. It does
not change that accepted ADR until approved. Evidence and reproduction are in
[README.md](README.md).

## Decision proposed for approval

Only `checkmark.bubble` and `checkmark.bubble.fill` may be admitted as
**native-container-directed** SF Symbols, as an experimental, documented
exception to the fixed-variant admission rule. This exception admits neither
other directional symbols nor explicit localized selections.

For these two entries:

1. Dart sends the original base name unchanged. `SFSymbol.resolve(ltr)` and
   `SFSymbol.resolve(rtl)` both return `name`. `leftToRight` and `rightToLeft`
   remain null; `directional` means "has a Natively fixed direction pair" and
   is false here, rather than promising visual invariance for these entries.
2. UIKit owns the live symbol's presentation in its native container. Natively
   adds no mirroring, rasterization, image wrapper, trait override, custom bar
   view, or alternate rendering path. Icon size, weight, color, accessibility,
   measurement, identity and structural layout retain their existing owners.
3. `Icon.textDirection` and Dart `Directionality` do not choose or force an SF
   variant for these entries. This is an intentional compatibility deviation,
   documented on both generated constants and the Icon/SFSymbol API. It does
   not alter Android's Material `matchTextDirection` behavior. An app requiring
   a per-icon override independent of its native container must choose another
   already admitted symbol with the required contract.
4. Container equivalence of direction is **not promised for these two names**.
   On iOS 26.4 and 27.0, the base image in a UILabel text attachment follows
   the app/window direction at initial presentation and does not respond to
   the label's local trait override in this probe. Configured UIButton and
   UINavigationBar item images follow their displaying native trait direction.
   The bubble tail changes;
   UIKit preserves the checkmark's handedness. Semantic content direction alone
   did not select the image variant in the probe. These are recorded native
   observations, not instructions to reproduce UIKit internals.
5. Availability stays iOS 15.0 for both base entries. Natively's iOS minimum
   stays 16. No `.rtl` substitution is made on any runtime. Native symbol
   lookup and availability validation retain their existing fail-clearly
   behavior, with no invented image fallback. Actual rendering/direction on
   iOS 16–25 and other untested releases remains an explicit acceptance gap;
   it is not classified as unsupported merely because it has not been probed.
6. `checkmark.bubble.rtl` and `checkmark.bubble.fill.rtl` remain excluded public
   locale variants. Their recorded introduction is iOS 17.0, and fresh probes
   establish fixed RTL presentation on 26.4 and 27.0 only. They are evidence
   references, not transport dependencies or new public constants in this
   amendment.
7. The catalogue snapshot records `directionPolicy: "native-container"` on
   exactly the two base entries. The importer preserves this exact curated
   decision, removing only their `unverified direction` reason, never alias,
   restriction or locale exclusions. Generation validates that this policy is
   confined to these names and emits the compatibility documentation. Other
   directional and locale exclusion rules remain intact.

The fixed-pair rules for `arrowBackward` and all existing entries remain in
force. This amendment grants no general admission rule based on a `.rtl`
counterpart and no approval for future ownership mechanisms.

## Implementation and acceptance after approval

- Extend the existing importer/generator and recorded admission metadata;
  regenerate Dart constants, the Swift availability table and exclusions.
- Add focused regressions for `checkmarkBubble` / `checkmarkBubbleFill`, their
  names and iOS 15.0 metadata, unchanged resolution in both Dart directions,
  explicit RTL/unrelated exclusions, importer policy preservation and exact
  generation from recorded inputs.
- Document the bounded deviation in ADR-0038, the catalogue README and
  SUPPORTED_SURFACE after checks pass. Keep the API experimental and the
  older-runtime acceptance gap open.
- Add a separately runnable Natively usage example using these generated
  constants, without modifying Counter or Xcode project files. Validate it
  with the existing framework tooling and distinguish it from this pure
  UIKit ownership probe.

This proposal intentionally requires approval before changing production
admission or public direction promises.
