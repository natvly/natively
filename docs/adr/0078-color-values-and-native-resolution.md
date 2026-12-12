# ADR-0078: Color values and native resolution

Status: **accepted by the owner on 11 December 2026; implemented with verification recorded in the task report**.
The owner approved this concrete transport and snapshot design after reviewing
the stage-one packet. Capability advertisement and support publication remain
conditional on the consumer and verification matrix below.

## Requirement

The owner approved a floating-point color model, Display P3, complete methods and
palettes, native iOS system colors with explicit Android fallback, adaptive
transformations, explicit numerical snapshots and automatic conversion at native
color-space limits. See the
[task contract](../tasks/color_model_2026-12-11/README.md) and
[complete API audit](../tasks/color_model_2026-12-11/API.md).

The current u32 COLOR value cannot express these requirements. The approved
public shape does not determine a wire format or authorize a second renderer.

## Existing abstractions inspected

- Color/Colors and the current widget interpolation helpers.
- NativeValue.color, NativeTextRun and native mutation/property validators.
- NativeControlRoot and registered native control IDs.
- Bootstrap-injected services and FfiClipboardService's bounded host-read pattern.
- Native theme, decoration, text, list/menu/bar and component state owners.
- The existing platform UI-thread, commit, reset and node lifetime contracts.

## Ownership analysis

- Dart owns immutable requested color components, space, role, fallback and
  transformations. Equality/hash do not depend on appearance.
- Natively owns canonical value validation, transport, property integration,
  selecting the snapshot environment and supported-space conversion policy.
- UIKit owns native semantic resolution using the supplied/current destination
  traits, dynamic UIColor behavior, control feedback and actual compositing.
- Android owns native conversion/setter behavior, Material state choice and
  actual drawing. Its app-selected fallback is not an inferred iOS palette.

Platform requirement being satisfied: native semantic colors change with the
destination traits, and native APIs have different color-space acceptance.

Why existing ownership is insufficient: current projection irreversibly packs
colors before they reach the native owner. Native appearance changes cannot
recover a semantic role or precision from that integer.

## Proposed representation

Extend the existing Color value rather than introduce a second public color
hierarchy. Numeric colors keep a/r/g/b and ColorSpace. An unresolved value stores
an immutable role/fallback or a transformation of color operands. No platform
pointer, Element, BuildContext, callback or mutable native cache lives in Color.

The foundation package exposes the minimal typed description needed by existing
internal packages through its package barrel. The canonical application barrel
exports only the approved public color types/functions, not transport helpers.
Cross-package src imports remain forbidden. A private implementation union may
represent literal, role, component replacement, interpolation and blend values;
no general expression engine or callback execution is admitted.

Color-producing operations defer when an operand is unresolved. Numeric colors
calculate in pure Dart. Numeric reads of an unresolved value produce a clear
explicit-snapshot error; they do not choose an arbitrary current environment.

Use structural declaration identity for adaptive equality/hash. Native trait
changes update paint without changing a Dart Color object's identity.

## Proposed canonical color record

Use one versioned immutable color record for generic properties, attributed
runs and nested component descriptions. JSON encoding is already used for those
existing component records; its numeric serialization must round-trip doubles.
The JSON array below is a transport representation of typed data, not a dynamic
application configuration map.

```text
legacy: unsigned ARGB integer

literal: [1, 0, space, alpha, red, green, blue]
role:    [1, 1, roleName, androidFallback]
values:  [1, 2, operand, alpha?, red?, green?, blue?, targetSpace?]
legacy8: [1, 3, operation, operand, value]
lerp:    [1, 4, leftOrNull, rightOrNull, t]
over:    [1, 5, foreground, background]
```

Spaces are 0 sRGB, 1 extendedSRGB, 2 displayP3. `legacy8.operation` is one of
alpha/red/green/blue/opacity and has the documented pinned quantization behavior.
Lerp handles null endpoints without a new public scaling primitive. Child colors
use this same record, never a host-global color ID.

The native decoder validates version, exact arity, known roles/operations, finite
numbers, allowed alpha/range contracts and complete input before effects. Parse
and evaluate within existing buffer/resource limits. Do not add arbitrary public
limits on the number of ordinary color transformations for implementation ease.

## Proposed mutation transport

Keep tag 0x07 COLOR and tag 0x08 ATTRIBUTED_TEXT byte-for-byte unchanged.
Use the next free value tags, provisionally 0x09 and 0x0A, **only after rechecking
the live registry at implementation**:

```text
COLOR_VALUE:
  uint32 byteLength
  UTF-8 bytes of the canonical versioned color array

ATTRIBUTED_TEXT_VALUE:
  existing text/run/font fields
  each present run color uses uint32 length + the same canonical color record
```

These are property value types, not mutation opcodes. Ordinary eight-bit sRGB
properties/runs continue emitting old records. The new attributed record is
used only where a run needs the extended color representation. Native model
values stay typed and shared by development and FFI transports.

Existing JSON/tuple/CSV component owners receive a versioned advanced-color
form containing the same record. Their legacy schemas stay accepted. In
particular nativeTheme schema 1 remains unchanged for legacy colors; schema 2
allows advanced roles/accent/surface under the new color capability. Do not
repurpose an old scalar field without validation/version admission.

Add an independent optional `natively_{ios,android}_color_abi_version()`
capability, version 1. Do not change navigation settlement or metric
identities. Advertise it only once the consumer matrix is complete. Capability
transport belongs to the existing root/bootstrap service, not layout or a new
appearance scheduler.

## Native resolution and conversion

UIKit constructs a real UIColor in its declared RGB space. A role resolves to
the public named UIColor. A transformed adaptive color uses a public dynamic
provider that evaluates immutable operands against the **traits supplied by
UIKit**. The provider does not call Dart, inspect framework state, retain wire
pointers or replay a cached global light/dark table.

Native numerical transformation code implements the specified color math; it
does not draw controls. Validate it independently against Dart fixtures and
native color-space references. The role catalog and math are bounded data, not
a second renderer.

UIColor-taking properties retain that dynamic object where supported. CGColor
consumers must resolve against their existing owning view and refresh through
public local trait callbacks. Extend the current paint owner. Do not add a
timer, polling loop, global per-frame color registry or structural wrapper view.
Paint-only updates must retain native controls and active interaction state.

On Android, resolve each iOS role to its explicit fallback before native
painting. Public Color/ColorSpace APIs provide conversions. Use wide-gamut
native setters where they exist; convert to sRGB before int-only setters,
preserving existing native selectors, alpha, ripple and component precedence.
No color-support request authorizes a custom replacement for a native control.

`toARGB32` is not the native fallback converter: it packs channel values without
color-space transformation. The projection boundary converts first.

## Explicit snapshot operation

Public API: `Future<Color> resolveColor(BuildContext context, Color color)` in
the widgets/public composition layer. Numeric input can return its existing
numeric value. An Android iOS-role expression evaluates its fallback. A native
semantic snapshot uses the nearest committed native ancestor of the supplied
mounted context, including presentation/slot ancestry already represented by
the existing native tree.

The implementation schedules the explicit operation on the normal
Dart event loop, outside the current build/layout/commit stack. Before native
access it revalidates the context/root and registered native ID. It does not
queue a new framework flush, call layout, create a hidden probe node or hold a
native object past its lifetime.

The existing injection pattern supplies a platform-neutral color-resolution
service to the existing NativeControlRoot. Its FFI implementation uses a bounded
optional read function analogous in lifetime discipline to clipboard reads:

```c
int32_t natively_<platform>_resolve_color(
    uint64_t native_node_id,
    const uint8_t *color_record,
    uint32_t record_length,
    double *out_rgba,       /* caller-owned, four doubles in a,r,g,b order */
    uint32_t *out_space);
```

The function executes on the platform UI thread, completes before return and
retains no caller pointers. It reads the selected registered view's actual
traits. The Dart Future describes API scheduling, not asynchronous native
pointer ownership. A retired/uncommitted target fails clearly; there is no
retry/replay against a replacement view. Native thread and malformed-input
failures use existing host error conventions.

A snapshot resolves the abstract semantic value, not physical pixels or a
component's clipped display output. It remains fixed, while the original
declaration remains dynamic. No snapshot participates in structural layout.

## Availability

New host + old Dart: legacy records and values stay supported.

New Dart + older host: numeric colors convert to that supported sRGB record as
agreed. An iOS semantic request cannot silently freeze into a numeric fallback;
detect missing native support before mutation and provide the host-upgrade
diagnostic. This is a paired-protocol limitation, distinct from runtime API
availability. Android fallback evaluation does not need UIKit support.

Current catalog entries exist by iOS 15, below the host's iOS 16 minimum.
Newer native color APIs added later need their own documented native alternative
assessment rather than an automatic unsupported exception.

## Empirical admission checks

The independent iOS 27.0 probe confirmed automatic UIColor background updates,
fixed CGColor snapshots, native local-trait refresh and inherited tint updates.
It also confirmed UIKit may return an extended-sRGB representation for a P3
input while preserving out-of-sRGB components. Snapshot code must preserve the
actual value rather than demand an unchanged native color-space tag. See the
task's checkpoint evidence and exact source/result digests.

- Verify actual UIKit provider refresh for direct UIColor and snapshot CGColor
  destinations in Natively under local appearance, contrast and interface-level
  changes; the disposable native appearance case alone is not integration proof.
- Verify the documented self-referential tintColor restriction. Do not invent a
  parent tint, flatten it or advertise a provider combination UIKit disallows.
- Verify Android supported-setter conversion against ColorSpace, including API
  boundaries of existing decoration shaders and Material integer selectors.
- Verify snapshot scheduling, selected native ancestor, removal/reset failure,
  main-thread enforcement and no intrinsic-measurement call.

These tests are required before corresponding support is published. A failed
native mapping returns for bounded review; it does not authorize a renderer or
synchronization workaround.

## Alternatives rejected

- Packing every value into ARGB: loses precision, gamut and semantic identity.
- Resolving all UIKit colors from global brightness in Dart: ignores local
  traits/contrast and assumes OS color tables.
- Automatic Material substitutes for UIKit roles: the owner chose explicit
  Android fallback.
- Hidden native reads in numeric getters: the owner chose explicit snapshots.
- Polling/replaying resolved colors from Dart: conflicts with native trait
  ownership and introduces unnecessary synchronization.
- New rendering/transport path: violates the canonical mutation model.
- Overloading intrinsic measurement to query color: makes a render operation
  look like layout and contaminates metric ownership.

## Approval record

The owner approved the lossless value/descriptor extension, native dynamic
evaluation boundary and bounded snapshot service in this chat on 11 December
2026. API names and product behavior were previously approved in the plan.
Implementation must still meet the independent native admission checks above.

Implementation detail: the existing private native container subclass supplies
local paint callbacks for ordinary UIView nodes on iOS 16 as well as newer
systems. Its ordinary role preserves UIView hit testing. Exact-class admission
and recycling predicates recognize only that role alongside UIView itself;
unrelated UIKit subclasses remain excluded. This does not add a native view
type, a wrapper, or change the navigation/publication owner or protocol.

Native property/run equality compares canonical paint records, not the Dart
swatch subclass or its unused shade map. This preserves round-trip identity
when a role's fallback is Colors.grey, or when a mixed attributed run carries a
legacy primary through the extended record. Public Color/ColorSwatch equality
retains its pinned runtime-type distinction. Matching canonical paint records
also have matching native-model hashes; their role and operation identity is
never replaced by an evaluated current color.

## Approved Android color extension — 11 December 2026

The owner approved the complete Android source catalog and implementation in
this chat: OS semantic roles with explicit appearance, exact OS palette shades,
and native theme color attributes. Each requires an authored iOS fallback;
missing Android resources/attributes also use that fallback. No OS palette is
synthesized. The application SDK and both builds, public docs and website are
part of delivery; authored application source remains unchanged.

Extend the existing immutable color record with kinds 6, 7 and 8:

```text
androidSystem:  [1, 6, roleName, appearanceName, fallback]
androidPalette: [1, 7, paletteName, shadeName, fallback]
androidTheme:   [1, 8, attributeName, fallback]
```

Android color capability 2 admits these records and the existing bounded
`natively_android_resolve_color` signature. Tags, opcodes and structural owners
are unchanged. Before negotiation Dart removes only the other platform's
sources, recursively preserving its selected fallback and all transformations.
Thus a UIKit semantic fallback remains a genuine UIKit color on capability 1;
new Android declarations need capability 2 on Android and fail before mutation
on an older paired host. Runtime resource absence is different: it selects the
authored fallback without an upgrade exception.

Android evaluates against the destination native context and current resources.
Retained paint expressions are refreshed by the existing native environment
callback, not by a new timer, epoch, event, registry or Dart replay. Decoration
resolves at draw time. Native state lists select native states; an explicit
snapshot uses their default state. Only paint properties are refreshed: native
scroll offsets, text values, focus, actions and identity are not replayed.
Native theme attributes are read from actual XML/native overlays, not from a
Dart ColorScheme table. They do not modify those attributes, so referring to
native primary while setting a Dart role does not itself create a cycle.

Existing abstractions inspected: Color/ColorDescription, native property and
component decoders, decoration/state-list paint, host configuration callbacks,
NativeControlRoot's snapshot injection and JNI's bounded synchronous reads.
The private Android declaration variant and native source tables extend these
owners; no new public widget or rendering path is required.

Ownership: Dart owns immutable source/fallback/operation intent; Natively owns
validation, transport and destination binding; Android owns resource/theme/state
resolution, native control interaction and drawing; UIKit owns selected native
iOS fallbacks. No Flutter API equivalence is claimed for these extensions.
