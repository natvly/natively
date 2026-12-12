# ADR-0071: Continuous native Slider

**Status:** Continuous ownership and implementation approved 3 December 2026.
Public admission follows native and pinned compatibility verification.
See the [API audit and probes](../tasks/remaining_public_apis_2026-12-02/slider-decision.md).

## Ownership

Dart owns the finite ordered range, requested value, enabled state,
callback, padding and allocation. UIKit `UISlider` and MDC `Slider` own
touch tracking, tap and drag recognition, feedback, accessibility and thumb
position while a gesture is active. Use the continuous platform mode and a
normalized 0–1 native Float range. Preserve exact public Double endpoints.
Disable an equal-endpoint range while keeping a valid native range.

Deliver native user samples as proposals during tracking. A returned app
value remains the declarative owner. The host accepts canonical property
updates during tracking without writing the thumb. On a genuine terminal
native observation, Dart adopts the actual native Float position as its
next diff baseline. This corrects a rejected value or applies an explicit
app update when the gesture ends, even when no callback rebuilt the app.
Use the existing native observation and acknowledgement path.

On MDC, keep the stock `ACTION_CANCEL` and its rollback. The leaf knows
when it is handling that native event. A rollback dispatched by the stock
listener inside it is an observation, so it does not become a new Dart
`onChanged` proposal. The terminal event settles the current app value.
UIKit has a native tracking cancellation hook. Controls retain native
identity and recognition priority. A direct accessible/keyboard adjustment
is a terminal proposal without a touch lifetime. Never infer a touch start
or end from accessibility interaction. Do not admit public start/end
callbacks until common lifecycles have been separately verified.

The existing Switch control provides the property-baseline pattern.
Slider needs a new native leaf and event discriminator because Switch has
only terminal proposals. Reuse directional padding, the root event and
visibility gates, typed native fitting/cache and mutation validation. Do
not add an input recognizer, coordinator or value polling.

## Additive wire allocation

Canonical host/Dart allocations through v31 were inspected on 3 December.
ListTile retains v30, Switch retains v31. Use independent optional capability
`natively_<platform>_slider_abi_version()` returning 1. The constructor
requires it, with a capability query for fallback on old host binaries.

Use **NATM/NATR v32**, kind u16 = 8. One measurement record contains u32
length 24, u16 kind, u16 reserved zero, u64 metric-context serial and f64
finite positive offered logical width, all little endian. The standard
16-byte envelope and positive finite size/status response apply. Measure
stock native fitting at that width and return its usable height. Reject
an offer if the platform cannot give an operable continuous track.
The first slice requires a finite horizontal allocation. Test narrow, wide,
RTL and height-constrained offers. Keep native fitting and padding separate.

Use view type `NativeSlider` with existing `enabled`, `semanticsLabel`, `textDirection`,
ordinary hidden state, and `sliderPosition`, the normalized native Float
represented exactly as a finite Dart binary64 in [0,1]. The exclusive
`sliderChanged` event uses one phase byte followed by little-endian Float32
position bits. Phase 0 is a continuous user proposal, phase 1 is an observed
tracking endpoint, and phase 2 is a direct terminal user proposal.
All other tags and out-of-range values are invalid. Buffers remain owned by
the existing event transport. The host treats a programmatic write as
configuration, including where MDC would otherwise emit a listener event.

The proposed public slice is the single native-by-default constructor with
`key`, required `value` and nullable `onChanged`, `min`, `max` and
`padding`. Add `semanticsLabel` and `isSupported(context)` following
Switch's naming. The full pinned disposition remains in the linked audit.
