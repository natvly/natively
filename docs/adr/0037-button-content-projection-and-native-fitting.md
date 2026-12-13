# ADR-0037: Lifecycle-preserving button-content projection and synchronous native fitting

- **Status:** Accepted — decisions A–F explicitly approved by the project owner
  on 2026-10-11, with separate approval for the bounded implementation and
  acceptance. The owner authorised a narrow UIKit fitting amendment on
  2026-10-11; the bounded implementation now passes G1–G7 and is admitted as
  experimental. See the [implementation record](../tasks/stage_2_text_button_implementation.md)
  and [gate ledger](../tasks/stage_2_text_button_evidence/checks/test-and-gate-ledger.json).
- **Date:** 2026-10-11
- **Scope:** Direct plain Text content in a first experimental TextButton;
  synchronous whole-button intrinsic fitting and its resource-context delivery.
- **Baseline:** `phase/15-theme-adaptive-design`, inspected HEAD
  `f4b632bbb8a37bf8331cd4c0690ff579116c078f`. Index empty; the pre-existing
  `.gitignore` modification is excluded and preserved.
- **Approval boundary:** A–F below are accepted for the first direct-plain-Text
  slice only. Approval does not constitute passing evidence or change the
  supported surface. Candidate fitting and retained parity must be verified.
  [Amendment H](#h-expanded-button-contract--partially-accepted) records the
  separate 2026-10-11 approval of H1 styled-text v4, H2 non-layout component
  projection and H3 ordinary styling/interactions. On 2026-10-12 the owner
  conditionally approved the coordinated H4 sequence, requiring G-H4.0 first.
  That arbitrary-content gate FAILED. The owner's subsequent native-local
  feedback investigation was stopped and superseded on 2026-10-12 by the
  **approved native-first H4 revision** below. A–F and H1–H3 remain accepted.
  H4 implementation is authorised for native titles/images only; admission and
  production-readiness still require its independent wire and runtime gates.

## Context and authority

The completed [projection/fitting design](../tasks/stage_2_button_content_projection_and_fitting_design.md)
identifies a concrete gap: an actual mounted Text child must retain normal
Element lifecycle without creating a registered label inside a native button,
and sizing must include the configured native control's own title arrangement,
insets and minima. The existing generic Button is a finite-tight native leaf;
text shaping plus guessed padding cannot supply whole-button fitting.

This ADR formalises that candidate, reusing the earlier
[ownership preflight](../tasks/stage_2_text_button_widget_child_ownership_preimplementation.md),
[complete button-family audit](../tasks/stage_2_button_variants_appbar_dependency_review.md#3-complete-pinned-flutter-button-family-api-audit)
and [accepted generic Button slice](../tasks/stage_2_button_label_disabled_preimplementation.md).
Their historical recommendations and statuses remain intact. The approved
parent-role decision authorises only the narrow normative clarifications recorded
in the implementation record; it does not complete a blocked investigation or
admit a public surface. [AppBar](../tasks/stage_2_native_app_bar_api_preimplementation.md)
remains separately BLOCKED on native item hosting and frame authority;
[ADR-0036](0036-ios-keyboard-following-geometry.md) remains Proposed/BLOCKED.

The required AGENTS reading order and applicable specifications were reviewed.
The proposal preserves [ADR-0001](0001-layout-in-dart-no-yoga.md),
[ADR-0003](0003-single-mutation-pipeline.md),
[ADR-0007](0007-native-animation-execution.md),
[ADR-0012](0012-native-text-measurement-and-styling.md),
[ADR-0016](0016-environment-viewport-insets-and-directionality.md),
[ADR-0025](0025-scoped-navigator-retirement.md) and
[ADR-0035](0035-layout-local-descendant-configuration.md).
The owner-approved decision explicitly extends the text-only measurement contract and
environment-delivery semantics, and clarifies Text's parent-selected physical
role. Its source-level mapping is verified by the gates below. The owner inventory
records the pre-implementation baseline; A–F describe the accepted extensions,
now implemented for this subset. Later-content proposals remain deferred.

## Existing owners and concrete extension points

Existing abstractions inspected:

| Existing source / owner | Pre-implementation contract; accepted extension |
|---|---|
| [Element](../../packages/natively_framework/lib/src/element.dart): `inflateWidget`, `updateChild`, `deactivateChild`, `scheduleDirtyDescendantsForRetry` | Virtual inflation before mounting; normal keyed compatibility, replacement and failed-mount cleanup. The immediate button parent selects a private projected role. No global factory change. |
| [NativeControlElement](../../packages/natively_widgets/lib/src/native_control.dart): `mount`, `update`, `performRebuild`, `properties`, `_child`, `_lastProperties` | Mount already reconciles child before `performRebuild`; update currently resolves layout/properties before child. Proposed opt-in ordering/completion hooks and validated comparison snapshots are needed. Neither hook exists today. |
| [Text](../../packages/natively_widgets/lib/src/text.dart): `computeProperties`, metrics, ordinary native leaf | Mounted resolution already reads local scale/direction and explicit style/semantics. Reuse it from the projected actual Text; standalone factory, layout and physical mapping remain unchanged. |
| [LayoutElement](../../packages/natively_widgets/lib/src/layout_element.dart), [intrinsic service](../../packages/natively_layout/lib/src/intrinsic_measurement.dart), [cache](../../packages/natively_layout/lib/src/measurement_cache.dart) | Adapter attachment, synchronous intrinsic information and one bounded LRU. Add a typed button request/context and private intrinsic leaf; preserve text equality and operations. |
| [InheritedElement](../../packages/natively_framework/lib/src/inherited_element.dart), [MediaQuery](../../packages/natively_widgets/lib/src/media_query.dart), [Theme](../../packages/natively_widgets/lib/src/native_theme.dart) | Existing aspect dependencies deliver local scale/direction/brightness. No new dependency graph or implicit Material typography. |
| `NativeControlRootElement` in [native_control.dart](../../packages/natively_widgets/lib/src/native_control.dart) | `_controls`, `_properties`, `_frames`, `_events`, `_node`, `materialise` and incremental projection own registered physical nodes. Extend context propagation over active configured controls; guard unresolved publication. |
| [ProductionDirtyQueue](../../packages/natively_engine/lib/src/dirty_queue.dart), [NativelyEngine.flush](../../packages/natively_engine/lib/src/engine.dart) | Existing depth/FIFO drain, shared bound, failure retention, layout completion and one commit. Reuse unchanged transaction ownership and ADR-0035 final-work checks. |
| [FfiMeasurementService](../../packages/natively/lib/src/ffi_measurement_service.dart), [transport](../../packages/natively_ffi/lib/src/transport/ffi_measurement_transport.dart), [protocol](../../packages/natively_ffi/lib/src/wire/measurement_protocol.dart), [bindings](../../packages/natively_ffi/lib/src/transport/bindings.dart) | Text NATM/NATR v2 with v1 host compatibility; optional-symbol lookup exists. Add separately dispatched v3 button/context records and capability, not text sentinels. |
| [bootstrap / NativelySession](../../packages/natively/lib/src/bootstrap.dart) | Creates the FFI service/cache, wires `__natively_environment__`, updates media before staged root layout. Context refresh must precede `updateEnvironment`'s equality return; refresh errors cannot enter the malformed-packet catch. |
| [iOS measurement](../../native/ios/Sources/NativelyIos/NativelyMeasurementHost.swift), [host](../../native/ios/Sources/NativelyIos/NativelyIosHost.swift), [font resolver](../../native/ios/Sources/NativelyIos/NativelyTextStyleResolver.swift) | Synchronous leaf service, `updateEnvironment`/`ensureEnvironmentObservers`, whole-batch Phase A, factories, property application and cleanup. Share one configured-button resolver between detached query and live preparation. |
| [Android measurement](../../native/android/src/main/kotlin/com/natively/android/NativelyMeasurementHost.kt), [host](../../native/android/src/main/kotlin/com/natively/android/NativelyAndroidHost.kt), [font resolver](../../native/android/src/main/kotlin/com/natively/android/NativelyTextStyleResolver.kt), [root view](../../native/android/src/main/kotlin/com/natively/android/NativelyViewGroup.kt) | Same host/service boundaries. Root currently has layout/size/inset callbacks, **no `onConfigurationChanged` override**: that callback is a proposed addition, not an existing capability. |

Reason a new abstraction is necessary: a private projected Element needs logical
identity without label layout/native ownership; a separately typed button request
and leaf need actual two-axis native fitting. These are scoped extensions inside
existing modules. A second service, cache, scheduler, environment channel, native
registry, renderer or navigation owner is unnecessary.

Ownership analysis:

- Dart owns immutable Widgets, retained Element/State, dependencies, structural
  constraints, final outer size/position and desired native configuration.
- Natively owns role selection, validated publication, cache/transport and the
  existing canonical transaction and native registry boundaries.
- UIKit/Android own title arrangement, resource minima/insets, native object
  lifecycle, press/focus/accessibility feedback and intrinsic control fitting.
- Platform requirement being satisfied: one genuine native button owns its
  internal title and interaction; detached fitting must describe that same control.
- Why existing ownership is insufficient: ordinary Text creates a physical
  label, generic Button has no intrinsic fit, and equal NATE delivery omits locale/
  resource changes. None requires transferring structural layout to the host.

## A. Projected Text identity and lifecycle — accepted

```text
Logical:                          Physical:
TextButton Element                one registered UIButton / MaterialButton
└── Projected Text Element        └── platform-owned internal title
    holding the actual Text Widget
```

`_TextButtonElement extends NativeControlElement` overrides the existing
virtual `inflateWidget` only for its immediate child slot. Validate an actual
concrete plain Text (`runtimeType == Text`, no rich spans, no line separators)
before parent native registration on mount and before candidate replacement on
update. It constructs `_ProjectedTextElement extends Element` holding that actual
Text Widget, with final parent/role inputs. Failed mount uses `deactivateChild`
cleanup equivalent to ordinary inflation. No label is created and then discarded.

The projection role is fixed for that Element's lifetime. Ordinary `updateChild`
retains a compatible same-key Text Element, replaces a different key and updates
`element.widget` before resolution. The projected Element has normal active/
mounted state, inherited subscriptions, slot, update and post-order teardown;
it has no NativeNodeId, LayoutNode, registry entry or SET_FRAME. It never attaches
through `LayoutElement`. The button owns the only physical ID/outer leaf.

Standalone `Text.createElement`, UILabel/TextView mapping, intrinsic measurement
and compatible standalone native identity are unchanged. Crossing between a
standalone label and a button-title role uses ordinary replacement; no UILabel/
TextView continuity across different parents/roles is promised.

If accepted, clarify [NODE_MODEL](../NODE_MODEL.md)'s Text/native-leaf examples
and [API_FIDELITY](../API_FIDELITY.md)'s physical Text identity description:
Text normally has native presence, but an explicitly admitted immediate parent
may select a configuration-only role before inflation. Compatible identity is
preserved **within** that role; logical identity does not imply one native view
per Widget. Record the same scope in the Text supported contract only after
proof. No framework-wide Text split or arbitrary subtree projection is approved.

## B. Scoped child-first ordering, publication and failure — accepted

Add these proposed hooks to `NativeControlElement`:

```dart
bool get reconcileChildBeforeProperties => false;
void completeChildConfiguration() {}
```

Factor its existing child-update block into a private adapter helper. Default
controls retain today's ordering and behaviour. The button opts in; it owns
candidate validation and a private `resolveAndPublish` operation on its projected
child. These names describe future extensions, not callable current APIs.

Within **Rebuild → Layout → Materialise → Commit**:

1. Before mutation of candidate configuration, reject unsupported child kinds.
   Save the last successfully validated property map and event-name set; do not
   obtain the old comparison by recomputing from a possibly dirty child. The
   existing `properties` getter currently overwrites `_lastProperties`; the opt-in
   branch must retain a validated snapshot instead.
2. `super.update` replaces the button Widget. Reconcile its child first through
   `updateChild`. Mount publication may occur before `_child` assignment, so treat
   it as pending until the returned handle is installed and revalidated. If a
   failed replacement leaves the old handle inactive, clear that handle and retain
   readiness=false; do not mistake it for a successful retained source.
3. `completeChildConfiguration` resolves the active direct child's current Text.
   Identical/const Widget reuse still completes an already dirty inherited child.
   Resolve locally, without recursively calling the queue, engine or layout flush.
   The child calls base `Element.performRebuild` to clear dirty state only after
   successful resolution/publication. Its later clean queue record is pruned by
   the existing queue. This is scoped adapter completion, not another global phase.
4. Publication validates active source, owning active parent, exact current child
   handle and the child's actual Widget against `control.child`. A retired source
   may clear only its own pending/current contribution; it cannot clear a new
   child's publication. Initial layout is explicitly unresolved until validated
   publication, including under tight constraints.
5. Derive one immutable configuration from the projected record plus Theme
   brightness and current native context. Update the intrinsic leaf and compare
   properties/events against validated snapshots. Only then acknowledge those
   snapshots/clear parent build work. In inherited `performRebuild`, completion
   precedes the current base dirty clear and property comparison.
6. The normal queue finishes affected dependencies, then the existing LayoutOwner
   measures/layouts. The root's full and incremental materialisers read only a
   ready current configuration. Final pending-work checks precede the ordinary
   differ and single native batch; no post-frame correction or second commit.

Reuse actual `Text.computeProperties` for mounted local resolution; do not inspect
an unmounted Widget tree. Preserve base font metrics and local scale separately:
its computed fontSize is already scaled and must never be scaled again. Resolve
start/end with effective Directionality. Existing label alignment values (left=0,
right=1, centre=2) require explicit conversion to the button enum in C; absent
Text alignment selects the proposed native centred default.

| Change | Existing invalidation responsibility |
|---|---|
| Foreground / semantics only | Mark button properties; preserve metric identity, layout and native object. |
| Title / font / scale / direction / metric context / constraints | Update typed metric identity, mark existing leaf relayout and affected native property/frame domains. |
| Enabled / callback | Properties and changed event-name set; current root dispatch reads latest callback. Metric reuse is conditional on gate G5. |
| Unrelated inherited aspect | No projected resolution or button invalidation. Local Text scale/direction and button brightness use existing aspect subscriptions. |
| Child key replacement | Ordinary logical teardown/replacement; compatible button ID remains. Equal final payload may require no native property mutation. |

Failure retains last **validated comparison snapshots**, readiness=false and
active dirty descendants. Use existing `scheduleDirtyDescendantsForRetry` for
synchronous update failures; `markNeedsBuild` alone loses already-dirty work.
Unsupported candidates fail before publication; dependency/resolution/layout
failures rethrow and abort before materialisation. Repaired configuration retries
through the existing ordinary drain and commits current content once. No stale
record, partial geometry or fallback size is permitted.

The queue's existing bound/reentrancy checks remain authoritative. Do not add
recursive completion, a new budget, scheduler or general rebuild phase. Last
committed native state surviving precommit failure is **not** rollback of arbitrary
State, Element.widget or all native Phase B exceptions.

## C. Typed measurement ABI, capability and cache — accepted

Extend the existing `IntrinsicMeasurementService` with typed `measureButton` and
`measureButtonBatch`, an immutable `ConfiguredButtonMeasurementRequest` and
`ConfiguredButtonMeasurementContext`. Proposed names are platform-neutral layout
contracts; the layout package imports no FFI/platform types. A private configured
button leaf invokes this service synchronously and applies
`constraints.constrain(result.size)`; parents still set its position. Even tight
constraints require valid content/context; no guessed dimensions hide failure.

### Capability and version admission

Propose optional `uint32_t natively_<platform>_measurement_abi_version(void)` via
existing bindings/headers/JNI bridge. Missing symbol means legacy text-only
capability. Exactly 3 enables this candidate schema; any other value rejects
new buttons explicitly until separately supported. Do not infer it from mutation
ABI v5. Missing capability leaves generic Button and text usable, creates no
button/query and does not require an older host to emit new semantics. Non-UIKit
iOS test hosts do not advertise configured-button support.

Reuse existing `natively_<platform>_measure_text` C signature for tagged v3
operations. Existing text operations keep their v1/v2 framing, record layouts,
error semantics and cache equality; new text is not automatically encoded as v3.
There is no mixed legacy/button message or text-field sentinel. All v3 numbers
are little endian; f64 is IEEE-754; offsets are byte offsets with **no implicit
alignment**. Strings are u16 UTF-8 byte length plus exactly those valid bytes,
no terminator; maximum 65535 bytes each. Locale/resource identity are nonempty;
title may be empty and empty family selects the existing platform fallback.

### Exact v3 wire tables

Shared 16-byte header:

| Offset | Type | Value |
|---|---|---|
| 0 | u32 | NATM request `0x4D54414E`, NATR response `0x5254414E` |
| 4 | u32 | version 3 |
| 8 | u32 | record count |
| 12 | u32 | payload byte length, excluding header |

Request envelope at each record offset 0: `recordByteLength:u32` (includes itself),
`kind:u16` at 4, `flags:u16=0` at 6, body at 8. Response adds `status:i32` at 8,
body at 12. Status 0 has exactly its kind's successful body; nonzero status has
record length 12 and no body. Order/kind/count must match the request.

Kind 0 context request: family u16=1 at 8, style u16=1 at 10; record length 12,
whole single-record request 28. Kind 0 successful response:

| Record offset | Type | Value |
|---|---|---|
| 12 | u32 | platform: UIKit=1, Android=2 |
| 16 | u32 | mappingVersion=1 |
| 20 | u64 | metricContextSerial: 1..signed-int64 max |
| 28 | f64 | actual native density >0, finite |
| 36 | string | host locale, UTF-8 length L |
| 38+L | string | resource identity, UTF-8 length R |

Context body length `28+L+R`, record `40+L+R`, whole response `56+L+R`.
Maximum context response capacity **131126** bytes (`56+2*65535`).

Kind 1 fitting request, with R/L/T/F the resource/locale/title/family byte lengths
and S=R+L+T+F:

| Record offset | Type | Value / units |
|---|---|---|
| 8 / 10 | u16 / u16 | family=1 TextButton / style=1 native text style |
| 12 | u32 | mappingVersion=1 |
| 16 | u64 | current metricContextSerial |
| 24 | string | resourceIdentity (R) |
| 26+R | string | locale (L) |
| 28+R+L | f64 | native density |
| 36+R+L | string | title (T) |
| 38+R+L+T | string | fontFamily (F) |
| 40+S | f64 | baseFontSize >0, finite, logical units before scaling |
| 48+S | u16 | fontWeight 100..900, multiples of 100 |
| 50+S / 51+S | u8 / u8 | fontStyle normal=0/italic=1; direction RTL=0/LTR=1 |
| 52+S / 53+S | u8 / u8 | alignment native-centre-default=0/left=1/right=2/centre=3; linePolicy=0 single-line trailing truncation |
| 54+S | u16 | reserved=0 |
| 56+S | f64 | explicit textScale >0, finite |
| 64+S / 72+S | f64 / f64 | minWidth / maxWidth in logical units |
| 80+S / 88+S | f64 / f64 | minHeight / maxHeight in logical units |
| 96+S | u8 | brightness dark=0/light=1 |
| 97+S | 3 bytes | reserved all zero |

Kind 1 body `92+S`, record **100+S**; maximum record 262240 bytes. Minima are
finite/nonnegative. Maxima are finite >= minima, or exactly -1.0 for unbounded;
tight means equal finite bounds. Wire NaN, infinity and other negatives fail.
There is no device-size/magic substitute for an unbounded dimension.

Kind 1 successful response:

| Record offset | Type | Value |
|---|---|---|
| 12 / 20 | f64 / f64 | width / height, finite nonnegative logical units |
| 28 | u8 | baselinePresent=0; no button baseline admitted |
| 29 | 7 bytes | reserved zero |
| 36 | f64 | baseline=0 |
| 44 | u64 | matching metricContextSerial |

Fit body 40 bytes, record **52**; capacity for N fits is `16+52*N`, sufficient
also for 12-byte error records. Kind 0 count is exactly one; kind 1 nonempty batches
are homogeneous. Zero count has zero payload and header-only response; the Dart
empty service batch returns without crossing. Mixed kinds, unknown values/flags,
truncated/noncanonical lengths, invalid UTF-8 and trailing bytes fail closed.

Header payload equals the sum of complete record lengths exactly. Validate count,
each length, all sums/products and platform allocation/MeasureSpec limits before
allocation or decoding. Check finite positive baseSize*scale and Android pixel
conversion before configuring a control; do not rely on resolver fallbacks to
repair invalid numeric input.

### Errors, capacity and complete-batch publication

Keep existing transport categories: -1 null pointer, -2 invalid length, -3 magic,
-4 version, -5 truncation, -14 UI thread, -15 trailing bytes, -16 UTF-8, -19 host
unavailable. Candidate measurement-local statuses: -101 unknown kind, -102
unsupported family/style/mapping, -103 invalid input/constraint/flag, -104 stale
context, -105 configuration/fitting failure, -106 invalid native result, -107
insufficient response capacity. These are not mutation-enum/opcode additions.

Whole-message framing/thread/capacity errors return at the C entry point; -107 is
an entry-point error, never a size-dependent partial record. Well-framed records
with invalid kind/profile/input or native fit failure return their record status.
Any nonzero entry/record status fails the entire Dart batch. Initialise out-length
to zero and write it only for a complete response; verify it fits allocated
capacity before `asTypedList`/decode. Validate all results, versions, counts,
kinds, reserved bytes, context and finite sizes before returning or caching any.
No partial result/cache, clamped invalid size or asynchronous fallback is allowed.

### Cache identity and detached-query purity

Generalise the existing `MeasurementCache` to closed disjoint text/button keys;
share the current 1000-entry LRU, counters, miss deduplication and reset. Preserve
legacy text equality, including its deliberate exclusion of maxHeight.
Button keys contain kind/family/style, platform, mappingVersion, resource identity,
context serial, actual density/locale, title, all base font fields, local scale,
effective direction/alignment/linePolicy and **all four constraint bounds**.
Resource/context identity covers native insets/minima; no public override of
those is proposed. Context queries bypass this cache; leaves never query context.

Exclude colour, semantics, callback and enabled/pressed/focused state only after
G5 proves metric invariance of this exact profile. Brightness is a fitting/live
input but may be excluded from the metric key only after the same light/dark
invariance proof. Native contrast follows E's fallbacks; no synthetic contrast
field is transported. A contradictory result requires revising this mapping/key
for approval, not weakening the invariant or generalising it to future styles.

Validate every new miss result before inserting any from that batch. Failure
caches none of its new misses; already valid earlier entries remain intact.
Ordinary button/text cache hits have **zero native crossings**, including context
queries. Native misses configure detached controls with the same resolved inputs
as live controls: no registry ID, hierarchy attachment, listeners, event dispatch,
live-view mutation, Dart reentry or scheduling. Dart constrains the valid outer
result; native fit does not lay out a Natively subtree.

## D. Native measurement-context delivery — accepted

Both existing measurement hosts own an immutable exact configuration record and
UI-thread serial for the admitted profile. Advance the nonzero serial for native
locale, actual density, relevant font/resource configuration or host generation
changes; never silently wrap/reuse it. Resource identity names platform/OS resource
revision and mapping, including MDC 1.13.0 on Android. Serial comparison uses the
stored inputs, not a probabilistic hash. Render-only appearance does not advance
it only when G5 establishes the invariance used by C.

1. After host readiness/reset and before mounting the first app tree, bootstrap
   negotiates the optional capability and queries kind 0 once. Retain the existing
   local FFI service's `queryButtonContext(family, style)` as a proposed private
   NativelySession callback plus initial context. No second context service.
   Seed the newly created root Element through the proposed
   `updateMeasurementContext` before `root.mount`; it stores the context for later
   registered button adapters as well as propagating subsequent changes. Session
   construction currently follows root mount, so seeding cannot wait for it.
   An initial query failure aborts bootstrap through its existing cleanup path.
   Test measurement overrides seed/query context only for new button fixtures.
   Legacy hosts have no callback/context and explicitly reject TextButton.
2. On existing `__natively_environment__` ingress, decode the valid root packet,
   refresh kind 0 and process context **before** media/direction equality returns.
   Extend both hosts' `updateEnvironment` deduplication to `(NATE, metric context)`.
   A changed context with equal NATE sends the same valid root packet through
   that event; do not manufacture a different media field to force notification.
3. Extend iOS `ensureEnvironmentObservers` with locale notification, keeping its
   existing `UIApplication.didBecomeActiveNotification` source and root setter.
   Propose Android `NativelyViewGroup.onConfigurationChanged`,
   `onAttachedToWindow` and `onWindowFocusChanged(true)` overrides, calling super
   and then the existing host `updateEnvironment` only for its current root.
   These hooks do not exist on that root today; window-focus gain is the proposed
   foreground resampling point, without an Activity/navigation lifecycle owner.
   The current root size/inset path remains. Add a private context-delivery option
   to each host's existing environment path: configuration/locale, foreground and
   root-attachment sources send a valid packet even when the context/packet pair
   equals the last delivery, for capability-enabled sessions. This permits retry
   after a failed Dart refresh; native deduplication is not a refresh-success
   acknowledgement. Normal geometry notifications retain pair deduplication.
   No button-owned observer, new event, polling or subscription loop is introduced.
4. Proposed `NativeControlRootElement.updateMeasurementContext` iterates existing
   `_controls`, invoking a proposed default-no-op hook on `NativeHostElement`.
   Only active configured-button adapters accept the change, rederive the record,
   invalidate the leaf and stamp properties through existing domains. Equal media
   leaves unrelated inherited consumers untouched. Request the existing coalesced
   runtime flush for changed context even when media is equal.
5. Native fitting and mutation Phase A validate request/new-or-updated control
   stamps against the current host context. A stale stamp fails, including after
   a cache hit; it cannot publish old geometry. Retiring ADR-0025 leases remain
   frozen committed snapshots: skip their inactive adapters and do not reject an
   unrelated batch for merely retaining an old untouched leased stamp. Reactivated
   eligible content must refresh before new measurement/publication.
6. Split malformed transport rejection from valid refresh failure at bootstrap's
   currently broad catch. Report the latter with stack through existing runtime/
   Zone error reporting; mark configured context unavailable and block button
   measurement/publication. Do not cache a failed refresh or treat the last context
   as current. The proposed session refresh helper runs at `updateEnvironment`
   ingress, before `updateRoot`'s explicit application replacement and before
   bootstrap's existing `reassembleTree` closure marks the tree dirty. These
   named points retry the same callback, including with equal media; a failed
   refresh aborts that attempted update before publication. Capture the existing
   application Zone at bootstrap for error/stack reporting. A stale fitting or
   Phase A context rejection fails the transaction and requires refresh at one
   of these points before retry; it does not schedule a self-retrying flush or
   query from a leaf. Forced foreground/attachment delivery in step 3 supplies
   recovery even when native deduplication would otherwise suppress the packet.
   Tests must prove recovery with equal media and retained dirty work.
7. Session close/reset clears cache/context and native context/observer resources.
   Compatible hot reload retains Elements/State/native objects, refreshes context
   and resolves child configuration through existing reassembly. Hot restart resets
   the application and host; a new native binary/resource mapping requires restart.
   Old-session delivery is ignored through existing closed/session ownership.

Root NATE **v3/192 bytes**, route NATE **v2/176 bytes** remain unchanged. This is
nevertheless an explicit **environment-delivery semantic extension**, requiring
owner approval alongside the new measurement capability. Local media overrides
still supply scale/direction/brightness; actual native density and host locale
come from the context, not a synthetic devicePixelRatio or new Text locale API.
No route geometry, navigation reconciliation or focus/keyboard policy changes.

## E. Configured native admission, appearance and preparation — accepted

Reuse verified platform declarations/resources in the
[design's iOS mapping](../tasks/stage_2_button_content_projection_and_fitting_design.md#7-uikit-configuration-pure-fitting-and-live-parity)
and [Android mapping](../tasks/stage_2_button_content_projection_and_fitting_design.md#8-android-material-configuration-pure-fitting-and-live-parity).
Those sources establish available APIs, **not** tested fitting/live parity.

### UIKit mapping

**Owner-authorised native appearance correction, 2026-10-12:** one existing
`NativelyConfiguredButton(type: .system)` with its default configuration unset.
The previous `.plain()` mapping selected a different feedback profile and did
not establish parity with the owner's traditional system-button reference.
Keep the existing floors and generic `UIButton` factory untouched.
Use the shared font resolver with baseSize*localScale once, effective direction,
resolved alignment and a single trailing-truncated title. Do not apply independent
Dynamic Type rescaling to the already scaled font. Native configuration owns
title arrangement/insets/minima; no universal 44-point or Flutter padding constant.
Use `setTitle(_:for: .normal)`, `titleLabel.font`, physical `contentEdgeInsets`
(UIKit's zero default when absent), optional `backgroundColor` and `isEnabled`.
Set an explicit normal foreground through `setTitleColor`; clearing it restores
inherited native tint. H3's resolved disabled foreground maps to `.disabled`;
otherwise leave that state native. Do not override `.highlighted` colours, alpha
or animation. Background/overlay inputs retain their existing colour composition;
absence clears the fill. Detached preparation and live retained updates use this
same native profile and preserve active highlighting except on actual disabling.

**Owner-authorised implicit-overlay correction, 2026-10-12:**
`TextButton.styleFrom` retains whether its overlay was derived automatically from
foreground styling. Public state resolution remains Flutter-compatible. Before
widget-to-component-theme fallback, the existing native resolver excludes that
derived overlay on iOS only. Foreground, font and padding therefore do not request
a pressed background; UIKit retains its ordinary system-button fade. Copy/merge
and component themes retain the provenance. Explicit widget or component-theme
overlays still use the admitted native colour composition above, including
explicit transparency and clearing; this is a native state-resolved background
fill, not Flutter Material ink. Explicit backgrounds remain independent. Android
continues receiving the derived Material overlay. No native host, ABI, animation
or H4 admission changes are required. See the
[focused public-demo verification](../tasks/stage_2_text_button_implementation.md#implicit-foreground-overlay-correction--verified-2026-10-12).

**Owner-authorised scroll touch-delivery correction, 2026-10-12:** the existing
`NativelyScrollView` delivers touch-down immediately (`delaysContentTouches = false`).
The default delay suppressed visible feedback on quick taps even though held
presses faded. UIKit still owns tracking, highlighting, cancellation and scrolling.
Its `touchesShouldCancel(in:)` hook permits cancellation for `UIButton`, including
the existing `NativelyConfiguredButton`; sliders retain the superclass policy.
(Amended 2026-11-09: text fields also yield. Without the content-touch delay,
the superclass policy refuses to cancel a `UITextField`, so a drag starting on a
field never scrolled a form; a default-delay `UIScrollView` scrolls it.) With immediate delivery, ordinary button contacts must also
yield when UIKit begins scrolling. UIKit's default cancellation policy excludes
UIControl objects, so limiting the hook to TextButton blocks drags beginning on
ordinary buttons in mixed content.
No custom fade, gesture recognizer, state machine or Dart animation is added.
Verify short-tap intermediate appearance in the public demo, as well as dragging
from the button into a scroll without activation or a stuck highlight. Held-press
evidence alone does not establish quick-tap feedback. See Apple's
[touch delay](https://developer.apple.com/documentation/uikit/uiscrollview/delayscontenttouches)
and [cancellation hook](https://developer.apple.com/documentation/uikit/uiscrollview/touchesshouldcancel(in:))
contracts. Fitting, detached/live configuration and non-scroll button mapping are
unchanged.

**Owner-authorised UIKit amendment, 2026-10-11:** fit a detached configured
control using public `systemLayoutSizeFitting` with compressed target and fitting
priorities to obtain native **preferred-size information**. Do not install self
constraints to pretend this query allocates the outer frame. Validate all requested
bounds and the finite/nonnegative result; keep all four bounds in the agreed request
and cache identity. Dart's existing `BoxConstraints.constrain` supplies the final
outer size before materialisation; the canonical frame mutation allocates it.
No native clamp, guessed padding/minimum, extra layout pass or post-commit repair.
Release the detached update handler/references on every exit. This distinction
changes neither the wire shape nor the native ownership of title layout/input.

The historical independent [allocation comparison](../tasks/stage_2_text_button_evidence/checks/ios-allocation-comparison-3.txt)
uses the previous plain profile and shows both the original required-self-constraint
recipe and an actual-target / required-priority query returning natural sizes at
fonts 14 and 28. The default system profile honours required self constraints in
that diagnostic query; it still does not allocate the detached control's frame.
The production query installs no self constraints and continues to request
compressed native preferred information. The focused regression compares both
queries with independently configured default system buttons. Allocated
natural, 180 × 60, 20 × 12 and 24 × 16 frames retain their assigned bounds and
match independently configured UIKit title layout, label and hit bounds. Tiny
frames produce a zero-width title viewport; they promise neither readability nor
an adequate touch target. The original failing assertions remain historical.
G4 additionally requires deterministic Dart constraint application, preparation,
error/purity and Android evidence. Those layers now pass in the linked ledger;
this allocation comparison alone is not the whole gate.

Retained updates copy validated value inputs through the shared resolver;
local `overrideUserInterfaceStyle` follows effective Theme brightness without
changing global appearance. Apply title/font/colour/insets synchronously to the
detached control and retained live control; no configuration update handler is
needed for this profile. An explicit Text colour applies when enabled; disabled
foreground stays native unless the accepted H3 resolved style supplies it.
Clearing colour/family/semantics restores declared native defaults/title. Preserve
native highlighted/focus state and feedback. Existing state-event observation
does not replay native contact. Do not call `updateConfiguration()` directly.
The historical
[scheduled-update comparison](../tasks/stage_2_text_button_evidence/checks/ios-foreground-diagnosis.txt)
compared the earlier configured profile, not the traditional system-button fade.
The 48 earlier `.plain()` rendered comparisons also remain historical evidence
for that profile only. Acceptance of this correction requires intermediate visible
fade under genuine touch in the running public Dart demo, against an independent
default system UIButton, plus affected fitting, styling and identity checks.
Actual UIKit contrast is native; a
synthetic highContrast override does not invent a palette. No glass admission.

### Android mapping

Installed MDC **1.13.0**, AppCompat **1.7.0**, compile/target **36**, min **24**
remain unchanged. The current Activity is not Material-themed. Use a button-local
Configuration context with selected brightness/current host locale/density, a
complete `Theme.Material3.DayNight.NoActionBar`, and
`MaterialButton(themedContext, null, androidx.appcompat.R.attr.borderlessButtonStyle)`.
Validate resolution to installed `Widget.Material3.Button.TextButton`; the default
`materialButtonStyle` selects filled appearance. No Activity retheme, dependency
upgrade, Expressive resources, dynamic-colour system or managed-background replacement.

Shared `NativelyTextStyleResolver` resolves font/family and applies baseSize*scale*
actualDensity once with COMPLEX_UNIT_PX; never SP/scaledDensity. Preserve native
resource insets/padding/minima, disable all-caps, use single line/trailing ellipsis
and effective text/layout direction/alignment. API 28+ uses numeric weights;
API 24–27 uses the accepted normal/bold (700+) plus italic/family fallback on both
paths. No claim of nine distinct older-platform weights.

Fit detached MaterialButton with checked-ceiling pixel bounds: EXACTLY for tight
finite axes, AT_MOST for finite loose maxima, UNSPECIFIED for unbounded maxima.
Raise public minima to max(resource minimum, requested minimum). Check MeasureSpec
capacity before conversion; never truncate bits. Divide measured pixel dimensions
by actual density, release references, then Dart applies final outer constraints
(at most one pixel rounding excess). The independent G4 comparisons and the
API 36 public-runtime flow now verify this profile; no broader style is admitted.

A retained button cannot acquire resource defaults simply by retheming its old
ContextThemeWrapper. Phase A prepares a fresh local template/descriptor; Phase B
applies public state text colours, background/ripple tint, stroke/shape, insets/
padding/minima and native animator resources appropriate to this profile. Clone
mutable drawable/animator instances; preserve MaterialButton's managed background.
Enabled explicit foreground preserves resource-derived disabled entries; clearing
restores state lists. Native press/ripple/focus remain platform-owned. G5 must prove
retained appearance/resource parity and metric invariance before admission.
Native resource/setting fallbacks remain explicit: no universal API-24 contrast
mapping or synthetic MediaQuery.highContrast palette is claimed.

### Single physical button and canonical mutation preparation

Both platforms expose one accessible native button with title or semanticsLabel,
enabled state and normal activation; no separately accessible projected label.
Native listeners/targets use existing callback/event/coverage ownership and cleanup.
Initially exclude the new configured type from generic recycling on **creation
and deletion classification**; a UIButton/MaterialButton subclass must not fall
into the current broad `is UIButton` / `is Button` pool tests. Compatible live
updates still retain the same object. Pooling needs separate reset proof later.

Propose `NativeViewType('TextButton')`; existing generic `UIButton` is unchanged.
Existing CREATE_NODE string type and typed SET_PROPERTY/CLEAR values can carry:

| Property | Exact proposed type / meaning |
|---|---|
| `title`, `semanticsLabel` | string; optional semantics clear restores title |
| `buttonFamily`, `buttonStyle`, `buttonMappingVersion` | int, exactly 1 |
| `buttonMetricContext` | int, matching nonzero serial <= signed-int64 max |
| `buttonResourceIdentity`, `buttonLocale` | nonempty string, negotiated context |
| `buttonDensity` | double, actual finite positive native density |
| `buttonFontSize`, `buttonTextScale` | double, finite positive unscaled base / explicit scale |
| `buttonFontWeight`, `buttonFontStyle` | int, exact C weight/style values |
| `buttonFontFamily` | optional string; clear restores platform family |
| `textDirection`, `buttonAlignment`, `buttonLinePolicy` | int, exact C enums |
| `buttonBrightness` | int, dark=0/light=1 |
| `textColor` | optional colour; clear removes enabled foreground override |
| `enabled` | bool, onPressed != null |

Derive both fit request and property map from the same immutable resolved record.
SET_FRAME targets only the outer button; normal insertion attaches it to an
external container. Reject physical children of TextButton. onPressed registration
and deletion use ordinary mutations; no title-node/frame/content opcode.

Extend both existing host validators/factories/applicators and cleanup. Whole-batch
Phase A merges all final sets/clears, validates type/enums/context/resources and
prepares actual detached candidates for new controls before live application.
For retained controls prepare immutable font/resource/configuration inputs without
mutating the live view. A temporary batch-local preparation map is not a registry.
Phase B adopts prepared new controls or applies a complete prepared retained
configuration, never partial property-by-property configuration.

Predictable validation/resource/fit failures precede live mutation. Unexpected
Phase B platform exceptions/OOM remain host faults: stop and report; no general
native rollback guarantee or state machine is introduced. Mutation ABI **v5 stays
unchanged**, but these new type/property/event-validator semantics require explicit
owner admission and tests. They are not approved by unchanged framing.

## F. First experimental TextButton public subset — accepted

Flutter API verified: reuse the complete pinned inventory linked above, at revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`, **Flutter 3.47.2 / Dart 3.13.2**.
The [completion audit](../API_FIDELITY.md#experimental-textbutton-completion--2026-10-11)
rechecks every TextButton entry and preserves the earlier family inventory.

```dart
// Implemented experimental constructor; direct plain Text content only.
const TextButton({
  Key? key,
  required VoidCallback? onPressed,
  required Widget child,
});
```

| Public member / content | Exact accepted admission decision |
|---|---|
| key | Existing nullable Widget key; normal compatible identity. |
| onPressed | `final VoidCallback?`; required nullable constructor argument. Existing VoidCallback alias is available. Null disables native input and omits callback registration. |
| child | Required non-null `Widget` constructor argument, retain inherited `final Widget? child` field type from NativeControl, matching upstream's inherited surface. Direct admitted Text required at runtime. No duplicate/narrowed field. |
| enabled | `bool get enabled => onPressed != null`, approved in F. Upstream enables also for onLongPress; that callback is not in this subset. No enabled parameter. |
| Text inputs | Plain data (including empty), key, semanticsLabel, textDirection, left/right/centre/start/end textAlign and TextStyle colour/size/weight/style/family. Defaults remain current Text (14/system, normal weight/style); no implicit DefaultTextStyle/Material TextTheme. |
| Unsupported content | Reject rich Text, justify, CR/LF/other line separators, Text subclasses, icons, wrappers and arbitrary subtrees before publication; no string convenience or silent flattening. |
| Remaining baseline surface | Earlier full audit remains controlling: long-press/hover/focus and named variants deferred to their named slices; style/state-controller/layer/render members without approved mappings remain not admitted. No omitted member becomes accepted by this ADR. The complete inventory was rechecked at experimental completion in API_FIDELITY. |

Illustrative experimental usage:

```dart
TextButton(
  key: const ValueKey('save-button'),
  onPressed: canSave ? save : null,
  child: const Text(
    'Save',
    key: ValueKey('save-title'),
    semanticsLabel: 'Save changes',
  ),
)
```

Owner-approved intentional deviations: limited Widget content, single-line
native truncation/centred default, native appearance/insets/minima/intrinsic sizes
instead of Flutter Material painting, current Text defaults, explicit enabled
foreground/native disabled foreground, and no separate title-view native identity.
Theme brightness is local; synthetic contrast fallback is explicit. Permanent
direction remains **one Flutter-shaped family**: TextButton/FilledButton/
OutlinedButton/ElevatedButton/IconButton and relevant named variants, admitted
individually. No CupertinoButton/competing native public family. Generic Button
remains usable under its existing experimental contract; no deprecation/removal now.

### Forward compatibility; no arbitrary Widget guarantee

| Content | Status / later native boundary |
|---|---|
| Direct plain Text | Verified experimental first slice; mounted projected identity, platform-owned title and whole-control fit. |
| Rich Text | Later attributed UIKit title / Android Spannable mapping using existing flattened-run ownership, with typed whole-button fitting, state/a11y parity and unsupported-span rejection. No label needed for admitted runs. |
| Icon / native icon+label | Later real Icon Element/resource lifecycle and UIButton.Configuration.image / MaterialButton icon mapping. Private widget classes may compose logical title/icon roles; whole-button measurement includes placement/padding. A Row is not implicitly admitted. |
| Stateful wrapper returning native-configurable content | Later normal retained State/child reconciliation plus terminal projection, role-change/cleanup and layout-descendant rejection rules. First slice rejects wrappers without invoking build to inspect them. |
| Row/Column / arbitrary custom content | BLOCKED on separate native containment, interaction, frame and accessibility contract. Candidate UIControl/container and clickable Android container differ from configured title APIs; MaterialButton is not ViewGroup. No custom renderer/universal flattening or physical continuity across strategies is promised. |

Every later path requires separate API/native admission; this is not a permanently
text-only architecture. Extracted subtrees use dedicated private StatelessWidget
classes (StatefulWidget only for genuine owned state), constructor dependencies/
const where possible and preserved keys; no Widget-returning composition helpers.

### Filled, tonal, outlined and elevated label controls

Extend the ordinary configured label-button path to `FilledButton`,
`FilledButton.tonal`, `OutlinedButton` and `ElevatedButton`, including their
Flutter-named icon constructors. The new classes share the existing projected
title/image, style resolution, intrinsic fit, native event and accessibility
owners. A filled-to-tonal update at a compatible position retains its control.
The toolbar and menu placement contracts remain separately admitted.

Android uses the pinned MDC Expressive filled, tonal, outlined and elevated
style attributes. The selected style owns default insets, minimum size, ripple,
shape and elevation animation. A supplied Natively palette resolves the
corresponding MDC color roles while retaining native selector state and alpha.
iOS uses UIKit's filled and tinted configurations for the two filled variants.
Outlined and elevated label buttons both use UIKit's bordered configuration.
UIKit owns the default border and shadow for each configuration. An explicit
button style can supply a stroke. An ordinary IOSButtonStyle can select another
native appearance. Android retains its native elevation animator. Arbitrary
Flutter elevation, shadow color, tint animation and ink layers remain outside
the shared style contract.

Local `ButtonStyle` fields precede the nearest matching component theme and
then the native defaults. With no component scope, `ThemeData` supplies the
component defaults. Filled and tonal share a theme. Theme changes re-resolve
the existing descriptor; the control still owns its transient interaction.
Explicit content and native platform overrides use the established H4 rules.

The existing label family (`1`) keeps profile `1` for TextButton and adds
profiles `2` (filled), `3` (tonal), `4` (outlined) and `5` (elevated).
The optional `natively_<platform>_label_button_variants_abi_version` export
advertises these profiles independently. A missing or unknown version requires
rebuilding the native host before using the new classes. Dart rejects these
profiles before producing a fit or mutation on an older host. The existing
profile field, fit record versions, host view type, context identity and old
profile bytes retain their meanings.

## Finite implementation gates

Reuse the [design proof plan](../tasks/stage_2_button_content_projection_and_fitting_design.md#14-finite-proof-plan-and-stopping-conditions).
These are the required proof obligations. All seven now pass for the approved
subset; the [implementation evidence](../tasks/stage_2_text_button_evidence/README.md)
identifies the actual selections, independent references and historical failures.
No completed Phase 15A–15E programme was rerun for this task.

| Gate | Exact existing layer / required independent evidence |
|---|---|
| G1 projected lifecycle / standalone regression | Framework `inherited_test.dart`; widget adapter tests alongside existing Text/native controls. Real actual Text mount/update/key replacement/teardown, const scale/direction change during parent update, unrelated aspects, unsupported candidate and repaired retry. Parent State and standalone label ID remain; projected Text has no physical node. |
| G2 ordering / one commit | Widgets adapter integration, `engine_flush_test.dart`, `dirty_queue_test.dart`. Recording service supplies independent loose/tight/unbounded two-axis sizes; full/incremental snapshots have one physical button. Current child before layout/materialisation, colour vs metric domains, failed old comparisons/readiness, no stale publication or commit; corrected retry exactly one commit. No engine extension required. |
| G3 ABI / cache / capability | `measurement_wire_test.dart`, `ffi_measurement_service_test.dart`, layout `measurement_cache_test.dart` and `intrinsic_measurement_test.dart`. Handwritten v3 golden bytes, separately checked decoder results, missing/wrong capability, status/length/UTF-8/context/overflow/out-length errors; every key field/bound, zero crossings on hits and failed-batch no insertion. Preserve the exact legacy files below. |
| G4 native fit / preparation | Existing iOS `NativelyIosTests.swift` and Android `NativelyMeasurementHostTest.kt` / `NativelyAndroidHostTest.kt`. Independently configure live controls and fit them through public APIs under small loose/tight/unbounded fixtures; compare detached font/insets/minima/point-pixel results. No registry/hierarchy/event side effects; cleanup/stale/resource rejection, final set/clear order and Phase A failure leave live state untouched. For UIKit, distinguish raw native preferred information from Dart-constrained final size and independently allocated native geometry/title/input bounds. Preserve the original failed raw-size assertions as historical; Android resource/MeasureSpec and native preparation remain unproven until here. |
| G5 retained appearance / invariance | Same two native host layers with genuine configured controls: enabled/disabled/pressed/focused, light/dark/native contrast, explicit foreground/clear and accessibility. Retained object/public setters match new resource configuration; excluded metric inputs preserve dimensions/font/insets/minima. Contradiction blocks key/mapping approval rather than weakening assertions. |
| G6 context / failure / lifecycle | Existing `bootstrap_test.dart`, `runtime_session_test.dart`, host environment tests and widgets root tests. Same NATE/new context affects configured controls only, equality coalesces, native locale/configuration/foreground sources deliver, refresh failure aborts/report/retries with equal media, retired leases remain frozen. Cache hits never query; reset clears; compatible reload retains and restart resets. |
| G7 public/native admission | `button_public_api_test.dart` and pinned Flutter oracle: exact constructor/field/getter/key/nullable callback semantics plus explicit deviations. One shared small Dart demo through actual runtime, one healthy iOS simulator flow via `RunnerTests.swift`/external `ControlTests.swift` and one API 36 Android `CounterAcceptanceTest.kt` flow: genuine measured uncovered taps, current callbacks, disable/re-enable, title/font/colour/scale/appearance, cover/return/remove, one native accessible button/object and cleanup. Not direct callback injection or native-only replacement. |

Precise legacy protection (reuse accepted evidence when unchanged; these layers
must also verify compatibility if their implementation is extended):

- [Dart wire tests](../../packages/natively_ffi/test/measurement_wire_test.dart):
  `round-trips empty request batch`,
  `encodes multiple requests with string lengths and numeric constraints`,
  `encodes rich text measurement request with spans (ABI v2)`,
  `decodes valid response buffer with results and baselines`,
  `rejects truncated or malformed response buffer`, and
  `transport rejects a nonzero per-result status before returning metrics`.
- [FFI service tests](../../packages/natively/test/ffi_measurement_service_test.dart):
  `fails loudly for unadmitted production measurement inputs`,
  `rejects non-positive finite maxLines` and
  `admits native wrap and finite-line requests`.
- [Cache tests](../../packages/natively_layout/test/measurement_cache_test.dart):
  retain default canonicalisation, accounting and existing LRU cases, especially
  `serves cache hits without invoking delegate`,
  `deduplicates identical uncached requests within one batch` and
  `batches only uncached misses in measureBatch`.
  [Intrinsic tests](../../packages/natively_layout/test/intrinsic_measurement_test.dart)
  protect `maxHeight is a post-measure constraint, not intrinsic identity` and
  `request equality includes all measurement-affecting inputs`.
- [iOS NativelyIosTests](../../native/ios/Tests/NativelyIosTests/NativelyIosTests.swift):
  `testNativeTextMeasurementBasicAsciiAndProportional`,
  `testNativeTextMeasurementUnicodeAndEmoji`,
  `testNativeTextMeasurementFontSizeScaling`,
  `testNativeTextMeasurementConstrainedWidth`,
  `testNativeTextMeasurementFixedMaxLinesCapsNativeLayoutHeight`,
  `testNativeTextMeasurementMalformedBuffer`,
  `testNativeTextMeasurementWithMixedStylesVersion2` and
  `testNativeTextMeasurementVersion2RejectsInvalidSpanStyleFields`.
- [Android NativelyMeasurementHostTest](../../examples/counter/android/app/src/test/kotlin/com/natively/android/NativelyMeasurementHostTest.kt):
  `testMeasurementBasicAsciiAndProportional`, `testMeasurementUnicodeAndEmoji`,
  `testMeasurementFontSizeScaling`, `testMeasurementConstrainedWidth`,
  `testMeasurementFixedMaxLinesCapsNativeLayoutHeight`,
  `testMeasurementDensityScalingInvariance`,
  `testMultilineMeasurementMatchesEditTextLineViewport`,
  `testTextViewTextColorAndFontPropertyMutations`,
  `testMalformedBuffers`, `testNativeTextMeasurementWithMixedStylesVersion2`,
  `testNativeTextMeasurementVersion2RejectsOutOfBoundsSpan` and
  `testNativeTextMeasurementVersion2RejectsInvalidSpanStyleFields`.

Required **new golden fixtures**, specified before implementation: one kind-0
request/response (known R/L); one empty-title/default-family fit; one UTF-8 title/
family with non-unit scale/density and asymmetric finite bounds; two ordered fits
including an unbounded axis; header-only zero count; status-only failure; malformed
reserved/length/context/capacity variants. Assert independent fixed byte arrays,
offsets and computed lengths, never expectations generated by the same codec.

No device/version/configuration cross-product, completed Phase 15A–15E rerun,
API 37 ANR investigation, motion/overflow or AppBar acceptance. G4/G5 use the current
SDK availability/fallbacks; G7 is one flow per platform. Stop at the first genuine
contract failure. If a gate requires new ownership, scheduler, child host, ABI
opcode or wider rollback, return for review instead of bypassing the assertion.

## Consequences, alternatives and reversal

The scoped role retains real Dart child lifecycle and native control ownership,
but requires private projection, ordering and readiness checks. The measurement
schema is a real ABI amendment; new type/property and context-delivery semantics
also require admission despite unchanged mutation/NATE framing. Full arbitrary
Widget content and Flutter Material styling remain unresolved outside this slice.

Rejected alternatives, using the completed design findings:

- Split every Text Element/native adapter: broader change than parent inflation,
  and still does not solve arbitrary native content hosting.
- Read unmounted Text fields or mount/discard a label: loses dependencies/keys
  or creates ghost native/layout ownership.
- Publish old child then repair next frame: stale content/geometry and extra commit.
- Text-only fit plus guessed padding/universal size: misses native control resources.
- Poll context on layout or button-owned notifications: defeats cache hits or
  introduces another delivery owner.
- Flutter rendering/press scheduler or immediate arbitrary container: changes
  native interaction ownership and combines a separately blocked contract.

Revisit the affected decision if actual source integration needs broader lifecycle
ordering/rollback, if detached/live parity fails, if state/appearance changes
metrics, or if installed native resources/public setters cannot preserve retained
identity. Defer the TextButton admission if the smallest scoped mapping fails;
do not invent architecture merely to preserve the proposed spelling.

## Bounded implementation sequence — completed under separate approval

1. Record owner decisions A–F and narrow amendments to NODE_MODEL/Text, measurement
   and environment contracts; retain explicit limitations and baseline inventory.
2. Implement independent codec/capability/cache/context fixtures and pure native
   queries in existing service/host owners; establish G3/G4 before public admission.
3. Add private projected Element/configured leaf and opt-in adapter hooks with
   G1/G2 failure/identity evidence. Extend root/bootstrap context handoff with G6.
4. Admit native type/property validators, final Phase A preparation, retained
   configuration and cleanup; establish G4/G5 before enabling the public surface.
5. Add the minimal public API/shared private-widget-class demo, G7 plus bounded
   affected lifecycle/conformance checks; no new native input/animation owner.
6. Repeat complete pinned public audit and required affected project gates; update
   experimental supported surface only after all gates pass. Stop at this slice.

Implemented file groups: `native_control.dart`; `text_button.dart` and the
private configured-button leaf in existing widgets/layout packages; existing
intrinsic service/cache; FFI protocol/encoder/decoder/transport/bindings; FFI service/
bootstrap; both existing measurement/host/font-resolution modules plus public
headers and Android bridge/JNI/root callbacks. Model/differ/queue/engine and
standalone Text owners are reused, not redesigned. Exact authored paths and hashes
are recorded in the implementation evidence manifest.

## Exact owner approval checklist

Decisions A–F were explicitly **approved on 2026-10-11**, with separate bounded
implementation approval. The checklist records that approval's scope:

- **A:** Select parent-owned fixed Text projection role, real logical lifecycle
  and narrow NODE_MODEL/Text physical identity clarification.
- **B:** Accept the opt-in child-first/completion hooks, validated comparison/
  readiness failure contract and ordinary dirty retry, without engine phases.
- **C:** Approve exact NATM/NATR v3/capability/error schema and typed two-axis
  service/shared-cache contract, subject to explicit fitting/invariance gates.
- **D:** Approve same-NATE/new-context delivery semantics, bootstrap/root/host
  refresh and failure handling; packet shape/channel remain unchanged.
- **E:** Originally approve native plain UIButton / locally themed installed MaterialButton
  profile, state/contrast fallbacks, retained appearance/preparation and new
  mutation type/property semantics; no generic Button replacement. The 2026-10-12
  owner correction above replaces the iOS profile with a default system UIButton.
- **F:** Approve experimental required Widget constructor/inherited Widget? field,
  nullable VoidCallback, enabled getter and direct plain Text subset with
  recorded deviations; no public family/style/containment blanket approval.

Approval does not prove the G4/G5 platform assumptions or G6 integration behaviour.
The first implementation attempt stopped at a concrete G4 UIKit fitting discrepancy
and unresolved foreground parity. The owner subsequently authorised the narrow
UIKit recipe amendment and foreground correction above; the initial failing evidence
remains historical. Stages A–D have since completed their G1–G7 evidence and final
checks. The measured evidence and exact experimental boundary are in the
implementation record. The approved wire schema and metric-key policy were not
changed to compensate; only F's direct-plain-Text TextButton is admitted.
ADR-0036 remains Proposed/BLOCKED; no staging, commit or push is authorised.

## H. Expanded button contract — partially Accepted

**Status: H1 Accepted; H2 component-wrapper projection Accepted; H3 ordinary
styling/interactions approved by explicit project-owner instruction on 2026-10-11.**
The remaining resource, composed-content and public-semantic decisions are Proposed.
Approval authorises implementation, not a verification pass or full production
readiness. A–F and their historical evidence remain unchanged.

### Concrete dependency and reusable owners

At the pre-amendment baseline, `ConfiguredButtonMeasurementRequest`,
`NativeConfiguredButtonRequest` and `encodeButtons` encoded exactly the v3 profile: text/font/scale, horizontal title
alignment, context and four constraints. They contain **no content-padding inputs**.
The native descriptors consume that same profile for fit and live preparation.
Consequently applying ButtonStyle padding only to live views, subtracting it from
bounds, or using reserved bytes would violate C and the expanded task's measurement
contract. Colour/font/constraint fields alone cannot implement padding consistently.

The smallest styled-text extension uses the existing intrinsic service/cache,
FFI measurement transport and both measurement hosts. Keep `_ButtonConfiguration`
as the single resolved configuration feeding detached fit and live properties.
Resolve nullable state properties independently: widget → component theme → native
defaults. Resolve the entire TextStyle property before merging explicit child
fields; do not merge individual widget-style fields with component-style fields.
`foregroundColor` replaces colour in the resolved button TextStyle; explicit child
colour takes precedence. Preserve standalone Text defaults and once-only local scale.

Put shared `WidgetStateProperty`/`WidgetStatesController` primitives beside existing
foundation ChangeNotifier; ButtonStyle and TextButtonTheme/Data belong beside
existing widgets TextStyle/ThemeData. Add a component-style Theme aspect, rather
than a second theme graph. `FocusNode`/`FocusClient`, root focus ownership,
`NativeControlElement`, native event registration/cleanup, route-activity filtering,
Phase A preparation and the existing transaction remain the implementation owners.
New event names require explicit validation and action gating; the current
onPressed/onTap gate does not protect onLongPress automatically.

### H1. Accepted styled-text measurement amendment

**Accepted on 2026-10-11:** implement this exact styled-text schema; icon bytes and
future fields remain outside approval:

- Add optional `uint32_t natively_ios_styled_button_measurement_abi_version(void)`
  and the corresponding Android symbol, returning exactly **4**. Leave the existing
  `*_measurement_abi_version` result **3** so existing v3 clients keep working.
- Use the same `*_measure_text` entry point and 16-byte NATM/NATR header, explicitly
  dispatching version **4**. Text v1/v2 and button v3 remain separately supported.
  Missing/incorrect new capability rejects styled fitting before mount/publication;
  it must not silently run a styled control through the v3 profile.
- v4 context kind 0 retains v3's field order/result shape, with mappingVersion **2**.
  Legacy v3 context/fit retain mappingVersion **1** and unchanged responses. v4
  fit kind 1 requires mappingVersion **2**, retains the v3 field order, then appends
  **36 bytes**: u8 paddingMode
  (0 = native default, 1 = explicit), three zero reserved bytes, then four
  little-endian f64 values in **left, top, right, bottom** order. Fit record length
  is **136 + the four existing UTF-8 string byte lengths** (maximum **262276**).
  For their summed length S, mode starts at record offset 100+S; the f64 fields
  start at 104+S, 112+S, 120+S and 128+S. In mode 0 all four
  values must be zero; mode 1 requires finite nonnegative logical-unit values.
  Directional padding is resolved in Dart before encoding. No old reserved field
  changes meaning. v4 results retain v3's 52-byte record structure/status meanings,
  versioned in the header; fit response capacity is 16+52*N. Context response
  capacity remains 131126; exact capacity/overflow checks remain mandatory.
- The typed request/cache identity adds paddingMode and all four values, alongside
  mapping/context identity, resolved typography and effective constraints. Default
  native padding is retained when absent; explicit padding **replaces** native
  content padding, including managed Android content insets. Detached/live helpers
  must demonstrate once-only padding and actual density conversion independently.
- Style min/fixed/max and parent precedence stay in Dart's existing layout adapter:
  constrain fixedSize through style limits, enforce incoming parent constraints,
  query the same resolved native control, validate preferred information and apply
  the final outer constraint. Preserve the accepted UIKit preferred-fit amendment.
  Colour-only updates reuse fit; new metric-dependent state values cannot inherit
  the old plain-profile invariance assumption without new proof.

This schema deliberately describes styled **text**. It does not invent icon bytes
before selecting their resource representation. The accepted v4 bytes are frozen. H4 proposes a separate optional v5 glyph
profile; it must be approved before implementation. H1 can complete independently
for styled text and is not blanket permission for resource or hosting fields.

### H2. Accepted component wrappers; remaining content proposals

Before H2, `_TextButtonElement.inflateWidget` selected `_ProjectedTextElement`
only for its **immediate** plain Text child. Normal `ComponentElement.performRebuild`
calls `Element.updateChild`/`inflateWidget`, which invokes the terminal Text's
ordinary `createElement` and creates a physical label. Thus accepting a wrapper
without extending that selection path would manufacture an inadmissible child.

Recommended small extension for **non-layout component wrappers**: add an opt-in
child-inflation hook to existing Element inflation, selected by the nearest button
within its logical child branch. Ordinary Stateless/Stateful/Inherited elements
keep their normal classes, State, keys and dependencies. Before terminal inflation,
the scoped hook selects the existing projected Text role. It rejects native/layout
terminals and multiple terminals before publication. `_TextButtonElement` validates
the current reachable terminal rather than requiring immediate-child identity;
its completion/readiness checks still run after affected descendants finish and
before materialisation. Teardown/replacement clears the terminal association;
failures retain dirty work and validated comparison state, with no stale commit.
No global widget factory, terminal flattening, disposable mounted label or new
scheduler is proposed. This approved extension revises A's immediate-parent boundary;
keyed-State/const-dependency/failure tests remain required before admission.

**This does not solve Padding/Align/Row/Column or arbitrary Widget content.** Those
widgets own structural layout; dropping their LayoutNodes would discard semantics.
Android's installed MaterialButton is an AppCompatButton, not a ViewGroup, and
the current host rejects button child insertion. UIKit permitting subviews does
not establish a common hosted-content, hit-routing or accessibility contract.
There is no safe existing arbitrary-content mapping to turn on. Do not add an
unapproved outer container, replace the managed button background, flatten a Row,
or call that support implemented.

`.icon` additionally requires actual resource identity and native image metrics:
UIKit configuration image/imagePlacement/imagePadding and Android icon/iconSize/
iconGravity/iconPadding are reusable platform capabilities. Natively currently
has ImageProvider/managed bundled **decoration** assets, but no public Icon/IconData/
IconTheme or synchronous glyph-to-button-image contract. Existing asynchronous
`loadImage` mutates a live decoration and cannot serve a pure detached fit. Decide
whether to admit a bundled-image/registered-font projection and its public source
types/resource lifecycle, or require a separate common content host. A symbol-name
substitution for a caller's glyph is not compatible. Exact resource and measurement
representation remains unresolved; no new resource API or icon constructor is exposed.

### H3. Native styling, interaction and compatibility boundary

The existing 25-field ButtonStyle / 29-argument styleFrom audit remains the complete
inventory. The expanded request supersedes its old minimal-slice exclusions, but
does not supply a native mapping for every Flutter rendering primitive:

| Group from the existing inventory | Implementation direction / unresolved decision |
|---|---|
| textStyle; foreground/background/overlay; padding; min/fixed/max; alignment | Authorised ordinary work through existing resolver, native descriptors and Dart layout; padding needs H1. Default native feedback stays native; explicit state resolution uses existing events/transactions. |
| side, shape | Native stroke/corner configuration is reusable. Initial public shape admission must explicitly specify supported rounded-border forms; arbitrary Flutter paths cannot be ignored or replaced by a guessed radius. |
| iconColor/iconSize/iconAlignment | Needs H2's real icon resource/metric contract, not an empty style field. |
| mouseCursor, visualDensity, tapTargetSize | Genuine pointer cursor where supported; density and visual-versus-hit constraints require an explicit common native mapping. A larger Flutter input wrapper is not proof that the current native view has that hit region. |
| shadowColor, surfaceTintColor, elevation, animationDuration | Android native resources/setters exist; UIKit's default system UIButton has no equivalent Material elevation/tint-transition contract. Owner must select explicit platform-specific unsupported values or a native-intent deviation; never accept and ignore them. |
| enableFeedback | Native activation/feedback ownership; a documented disable mapping needs genuine platform verification. It does not authorise synthesising Flutter haptic/audio/ink. |
| splashFactory; backgroundBuilder/foregroundBuilder | Flutter ink/layer rendering or arbitrary hosted Widget composition. No approved common native mapping; remain unavailable unless an explicit architectural decision supplies one. |
| clipBehavior; isSemanticButton | Native clipping of admitted content and accessible role must be verified on both platforms. Suppressing a genuine button's semantic role is a public-semantic decision; it cannot be implemented by ignoring the flag. `.icon` does not have an isSemanticButton argument in the pin. |

Use native long-press recognition (UIKit UILongPressGestureRecognizer; Android
native long-click) without a Dart timer. Recognition must cancel tap delivery;
cancel/disable/removal/coverage clears the current target without stale actions.
Native hover/focus/press changes update controller state through existing event
ingress, not a reentrant commit or a native focus setter disguised as a controller.
Reuse FocusClient with **button-specific** native request/resign mappings; do not
reuse editor selection/IME properties. UIKit eligibility is an explicit test gate,
not a promise established by becomeFirstResponder or a simulated event.

Internally owned controllers are disposed; caller-owned controllers/nodes are
detached, listeners replaced, pressed cleared on disable, and not disposed by the
button. Native default highlighting/ripple must respond immediately without waiting
for Dart. Retained style updates must preserve native highlighted/contact state.

### Ordering and finite gates

One transaction remains **Rebuild → Layout → Materialise → Commit**. Resolve the
current child/style/state through existing inherited dependencies and dirty drain;
install one complete immutable descriptor; fit misses synchronously through the
existing cache/service; constrain the final frame in Dart; reject unresolved or
failed configuration before materialisation. Native Phase A validates final
set/clear inputs and prepares detached configuration before applying the same
descriptor to retained views. Do not add another pass, queue or per-frame exchange.

Before expanded admission, require these finite groups:

1. Corresponding Natively checks for the executed expanded Flutter fixture groups:
   field/default types, OR-enabled/exclusive actions, style precedence/null/clear,
   unsized five-layout cases, exact explicit constraints/padding and real lifecycle.
2. v4 independent golden bytes/capacity/capability/invalid-input cases; legacy v1–v3
   controls; metric versus colour keys, cache hits without native queries and failed
   batch atomicity. Scoped wrapper identity/dependencies/one-commit failure/retry.
3. One paired independent native configuration/fit/state selection per platform,
   followed by one expanded public-runtime demo flow on each. Unsized main controls,
   real tap/hold/cancel, AX, state/style updates, covered/removal, identity and reload/
   restart; real pointer/hardware-focus checks only through available genuine input.
4. Affected shared-owner regressions, architecture/API audit and release builds.
   Reuse unchanged first-slice evidence. Do not infer native success from Flutter.

Stop if detached/live parity, genuine focus, native feedback, content hosting or
failure-before-publication cannot be demonstrated. No unsupported fields are
silently admitted; full production readiness remains blocked while a required
content/resource or public-semantic choice remains unresolved.

### H4. Native-first title, image and styling completion — Accepted scope

**Owner-approved revised architecture, 2026-10-12; implementation present,
final Android runtime gate BLOCKED.** Independent UIKit/Material references,
resource/projection/wire and pinned conformance gates pass. The actual iOS public
flow passes with genuine title/image fade. Android's complete flow has not passed;
partial rendered feedback does not replace the rejected-input/ANR investigation.
See the [current gate results](../tasks/stage_2_text_button_implementation.md#native-first-h4-completion--2026-10-12).
Production readiness is not established; no stopped composed-feedback proposal is
revived.
The latest direction supersedes the arbitrary-content and native-local-feedback
proposals. Approval authorises native-compatible implementation, not a passing
acceptance claim. UIKit remains a configuration-nil system UIButton. Android
remains the current MaterialButton profile. No passive-content compartment,
stable composed host, coordinated opacity, custom ripple or replacement control
is admitted.

#### Historical failed feasibility gates

The original G-H4.0 probe found that passive sibling content did not inherit
traditional UIButton fade. The follow-up found the same for ordinary UILabel /
UIImageView descendants directly inside the button or inside a nested compartment.
Those failures and their rendered evidence remain in the
[implementation record](../tasks/stage_2_text_button_implementation.md#h4-native-feasibility-gate--2026-10-12)
and [follow-up](../tasks/stage_2_text_button_implementation.md#h4-inside-control-feedback-alternatives--2026-10-12).
The later native-local animation/foreground-ripple candidate was an investigation,
not an implemented or accepted production mapping. The owner stopped it; do not
resume it. These findings prohibit claiming arbitrary Widget composition, but do
not block independently supported native title/image functionality.

#### Decision and existing owners

One retained native control owns native plain/attributed title and glyph image.
Accept plain Text, representable single-line Text.rich, eligible Icon/Text pairs,
and existing non-layout StatelessWidget/StatefulWidget/InheritedWidget chains.
Reject Row, Column, Padding, Stack and other layout content explicitly before
publication. Do not flatten arbitrary trees or create a registered child label.

| Existing owner / extension point | Approved scoped responsibility |
|---|---|
| `_TextButtonElement`, `_ProjectedTextElement`, `completeChildConfiguration` | Retain actual terminal/component Elements, keys, State and inherited dependencies; extend the existing scoped terminal projection to rich title and icon descriptors. |
| `_ConfiguredButtonLayoutNode`, intrinsic service / measurement cache | Query whole native title/image fitting; Dart applies style and parent constraints. No chrome-only query or composed child layout. |
| NativeControlElement/root, property diff / canonical transaction | One control ID, callbacks, focus, retirement and publication. No host/container or child edge for projected content. |
| Both NativelyMeasurementHost configure/make/apply methods and host Phase A | Same descriptor for detached and live controls, complete validation before commit, sparse retained setters. UIKit configuration stays nil; Material managed background stays intact. |
| Existing CLI asset sync / native font resolvers / context readiness | Package declared font faces, validate immutable resource identity, resolve actual glyphs and bind measurement/live content to the existing context generation. |
| Existing FFI service, optional bindings and measurement codecs | Optional native-title/icon v5; preserve v1–v4 and mutation ABI v5. No new transport or environment channel. |

Existing abstractions inspected: the sources in the owner inventory above, existing
FlattenedText/native attributed builders, asset packaging and platform font resolution.
Reason new values are necessary: typed icon metadata and v5 title/image metrics are
missing. They extend those owners; no universal button base, renderer, layout system,
resource service, scheduler or registry is required.

Dart owns configuration, inherited dependencies and allocated geometry. Natively
owns terminal projection, validated resource/metric identity and canonical publication.
UIKit/Android own contact, cancellation, focus, accessibility activation and feedback.
Their built-in title/image APIs satisfy the required feedback; passive views do not.

#### Public API inventory and defaults

Flutter API verified: local pinned **Flutter 3.47.2 / Dart 3.13.2**, revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`;
`material/text_button.dart`, `button_style.dart`, `button_style_button.dart`,
`theme_data.dart`, `widgets/icon.dart`, `icon_data.dart`, `icon_theme.dart`,
`icon_theme_data.dart` and the painting border declarations. This is a source
inventory, not new conformance evidence. Reuse the 23 passing expanded oracle
cases only for unchanged semantics; add the finite H4 cases below.

Both constructors retain key, required nullable onPressed, onLongPress, onHover,
onFocusChange, style, focusNode, autofocus=false, statesController and their
required child/label. Add pinned `Clip? clipBehavior`; null/default resolves none.
The ordinary constructor adds `bool? isSemanticButton` (null resolves true).
The pinned `.icon` constructor has **no isSemanticButton parameter**; add its
`IconAlignment? iconAlignment`, keep `Widget? icon`, and retain required label.
Enabled means onPressed OR onLongPress is non-null. No convenience `gap`,
resource-name, content-strategy or platform-appearance public parameter.

The following table exhausts the pinned **25 ButtonStyle fields and 29 styleFrom
parameters**. "Existing" preserves H1–H3; "H4" is owner-approved admission implemented under the
specified gates; completion evidence is recorded separately; deferred/not admitted values must fail explicitly, never be
silently accepted. Widget style → component theme → native default precedence
and per-state null fallback remain unchanged. styleFrom-only disabled values
form the corresponding state property, not extra ButtonStyle fields.

| ButtonStyle field | Exact styleFrom parameter(s) | Decision, native mapping and finite check |
|---|---|---|
| textStyle | textStyle | Existing; same native font resolver for fit/live, local scale once. Extend rich metric runs; metric change refits, colour-only change does not. |
| foregroundColor | foregroundColor, disabledForegroundColor | Existing; UIKit title/tint and Android text tint, explicit child colour precedence. Default/disabled/clear/held update reference. |
| backgroundColor | backgroundColor, disabledBackgroundColor | Existing; explicit UIKit background and managed Material background tint; replacement/clear test. Never infer background from foreground. |
| overlayColor | overlayColor | Existing; retain explicit source and native background/ripple mapping. Foreground-derived styleFrom overlay stays excluded on UIKit and meaningful on Android. Held/cleared source test. |
| padding | padding | Existing; resolved directional insets once; native content insets are applied once. Fit/RTL fixture. |
| minimumSize | minimumSize | Existing; Dart constraints and native preferred size. Constraint fixture. |
| fixedSize | fixedSize | Existing; Dart final size, including admitted infinite-axis handling. Constraint fixture. |
| maximumSize | maximumSize | Existing; Dart constraint cap, never hidden fallback geometry. Constraint fixture. |
| alignment | alignment | Existing nine anchors; resolve direction then native horizontal/vertical content alignment . Arbitrary fractional alignment needs a separate verified mapping and is not admitted. |
| iconColor | iconColor, disabledIconColor | H4; native image tint, explicit Icon colour wins. Disabled/clear test. |
| iconSize | iconSize | H4; finite nonnegative logical square, same resource image fit/live. Scale/zero/explicit-size fixture. |
| iconAlignment | iconAlignment | H4; start/end, direction-aware image/title ordering; constructor override as below. RTL reference. |
| side | side | H4; existing uniform BorderSide value, native border/stroke; explicit side overrides shape.side, null falls back. Width/colour/state/clear reference; no stroke outside allocated bounds. |
| shape | shape | H4; native rounded-rectangle/stadium geometry described below; no Flutter path painter. Shape/clip/state reference. |
| visualDensity | visualDensity | H4; VisualDensity(horizontal=0, vertical=0), each in [-4,4], existing Dart constraint adjustment by (4h,4v). Standard/compact/tight fixture, not an Android resource-density change. |
| tapTargetSize | tapTargetSize | H4; padded/shrinkWrap, default native profile remains unchanged. Explicit padded allocates at least 48+4h by 48+4v logical units, subject to parent constraints; shrinkWrap adds no hit minimum. Genuine edge-hit/AX fixture. |
| enableFeedback | enableFeedback | H4; null/true native defaults; false Android sound/haptic flags, UIKit adds no sound/haptic. Visual fade/ripple and OS accessibility feedback are not suppressed. Native flag/input check. |
| mouseCursor | enabledMouseCursor, disabledMouseCursor | Deferred to a separately verified pointer-cursor mapping in the existing native interaction owner; native default hover is retained. UIKit hover is not an exact Flutter MouseCursor mapping. No ignored explicit cursors. |
| shadowColor | shadowColor | Not admitted for Flutter shadow rendering; would require a separately approved native elevation profile. No implied TextButton shadow. |
| surfaceTintColor | surfaceTintColor | Not admitted: Flutter tonal elevation overlay is not the native text-button profile. |
| elevation | elevation | Deferred to future ElevatedButton's native elevation profile; not an ignored zero on TextButton. |
| animationDuration | animationDuration | Not admitted as caller control of platform feedback timing. UIKit/Material own transition timing. |
| splashFactory | splashFactory | Not admitted: InkFeature creation is Flutter rendering ownership. |
| backgroundBuilder | backgroundBuilder | Not admitted: arbitrary interactive/stateful layer builders have no approved native button-layer contract. Native title/image projection does not admit them. |
| foregroundBuilder | foregroundBuilder | Not admitted for the same reason; no covert overlay renderer. |

The added ButtonStyle types are `WidgetStateProperty<Color?>? iconColor`,
`WidgetStateProperty<double?>? iconSize`, `IconAlignment? iconAlignment`,
`WidgetStateProperty<BorderSide?>? side`,
`WidgetStateProperty<OutlinedBorder?>? shape`, `VisualDensity? visualDensity`,
`MaterialTapTargetSize? tapTargetSize` and `bool? enableFeedback`; all default
null. Corresponding styleFrom inputs are nullable plain Color/double/enum /
BorderSide/OutlinedBorder/VisualDensity/MaterialTapTargetSize/bool values;
`disabledIconColor` is Color?, not a second icon-size or role argument.
VisualDensity's standard/comfortable/compact values and effectiveConstraints /
baseSizeAdjustment/copy/equality use the pinned value arithmetic. Adaptive
platform defaults remain deferred to native pointer/profile verification; do not
copy Flutter's platform selection into native touch defaults.

Retain existing ButtonStyle copyWith/merge/equality/hash and add admitted fields
to value resolution/diffing. Pinned `lerp` is value interpolation, not a native
animation owner: defer it to the existing animation/value subsystem, along with
Flutter diagnostic-builder helpers. TextButton's Material-specific defaultStyleOf /
themeStyleOf and ButtonStyleButton factory helpers remain not admitted as public
native-theme promises; existing native/theme resolution owns those responsibilities.

The admitted shape input is `WidgetStateProperty<OutlinedBorder?>?`, with
RoundedRectangleBorder({side=BorderSide.none, borderRadius=BorderRadius.zero})
and StadiumBorder({side=BorderSide.none}). Admit circular uniform corners and
uniform existing BorderSide; reject custom ShapeBorder paths, elliptical/unequal
corners, arbitrary stroke alignment and CircleBorder eccentricity. Native
corner/border decoration and MaterialButton shapeAppearanceModel/stroke suffice
for the admitted values; preserve the Material-managed background/ripple.
Shape painting/path methods are not public rendering capabilities. Clip.none,
hardEdge and antiAlias use the accepted ADR-0015 native geometric clipping
normalisation; antiAliasWithSaveLayer is not admitted. Clip applies to the retained native control, without an invented feedback layer.

For explicit padded targets the native control occupies the allocated hit
rectangle; content stays aligned with resolved insets. Its explicit background /
shape also occupies that rectangle. This differs from Flutter's separate visual
and enlarged hit boxes and avoids overlapping sibling hit routing. Unspecified
targets retain existing native profile geometry. Parent constraints can prevent
a requested minimum; do not reach outside the allocated frame with TouchDelegate
or a new event router. Density changes alter metric keys; colour/side/shape-only
changes within existing bounds do not trigger native fitting.

#### Glyph resources, icons and rich title

Admit IconData(codePoint, {fontFamily, fontPackage,
matchTextDirection=false}) and
Icon(IconData? icon, {key, size, color, semanticLabel, textDirection,
applyTextScaling, fontWeight}). Non-null data requires a declared bundled font;
fontFamilyFallback is deferred to native font-fallback verification, not ignored.
The remaining pinned Icon fields fill/weight/grade/opticalSize are deferred to
native variable-font support (Android Typeface.Builder starts at API 26 whereas
Natively supports API 24); shadows/blendMode are not admitted without a native
leaf contract. fontWeight selects a declared static face, not synthetic variable
axes. Null Icon allocates the same resolved square with no resource/image.

No new IconTheme admission is needed for TextButton: resolved button style supplies
its projected icon defaults. Pinned IconTheme's
constructor/merge/of/data/updateShouldNotify and IconThemeData's nine fields
(size, fill, weight, grade, opticalSize, color, opacity, shadows,
applyTextScaling), copyWith/merge/resolve/isConcrete/lerp/fallback/equality/hash /
diagnostics are **deferred to the IconTheme foundation**, using existing inherited
aspect tracking and native font resolution. Standalone Icon uses explicit values,
local media and native tint; it does not pretend a nonexistent IconTheme exists.
This is an explicit compatibility limit, not another content-host subset.

Size resolves explicit Icon → button iconSize → 24 logical units; colour resolves
explicit Icon → button iconColor → button foreground → native tint. Explicit
applyTextScaling=true applies local linear scaling once; default false. A state
change updates only children using that default. A child-explicit colour remains
unchanged when button foreground changes. No glyph substitution with SF Symbols
or Android named drawables. *(Amended by
[ADR-0038](0038-adaptive-native-icons.md), accepted for implementation
2026-10-21: on iOS a built-in Material icon renders only through an explicit
`Icon.adaptive` pairing, as a live SF Symbol (resource kind 3). iOS renders no
icon fonts, custom fonts included; Android is unchanged. Directional symbols on
iOS versions other than 27.0 are an open acceptance gate.)* Mirror only matchTextDirection glyphs in RTL, not the
whole title or content tree. One accessible button combines label and meaningful
icon semantic text; redundant images/child labels are not separate activation nodes.
`isSemanticButton=false` removes the UIKit button trait / Android button class
annotation while retaining the label, enabled state and activation action. It
never hides the control or permits interactive children. Verify accessibility
snapshots and genuine activation for labelled, disabled and icon-only content.

Reuse conventional pubspec `flutter.fonts` entries (family, fonts with asset,
weight and style), package resolution via package_config, and the existing asset
sync destinations. The immutable UTF-8 JSON manifest is:
`{"version":1,"fonts":[{"package":null,"family":"AppIcons","asset":"assets/icons.ttf","weight":400,"style":"normal","sha256":"<64 lowercase hex>"}]}`.
Package is null for the root or the exact package name; sort unique entries by
(package-or-empty, family, weight, style, asset). Resource ID is the canonical
JSON array `[package,family,weight,style,asset]`; SHA-256 is of the bundled file.
Serialize canonical arrays as UTF-8 JSON with no insignificant whitespace,
unescaped Unicode and standard JSON escaping; do not normalize caller identifiers.
The manifest identity is SHA-256 of the sorted resource-ID arrays, each followed
by a tab, its lowercase file hash and a newline. Name the packaged file
`font_manifest.json` in existing Android `natively_assets` / iOS `NativelyAssets`
roots. Paths stay relative to that asset root; reject traversal, symlink escape,
duplicate identities and hash mismatch.
No caller-supplied filesystem URL, download, ad hoc registry or asynchronous
image loading participates in synchronous fit.

Extend `currentButtonContext` in each NativelyMeasurementHost to validate/register
the packaged manifest before returning the existing context query. The existing
`FfiMeasurementService.queryButtonContext` / root context-readiness path delivers
its opaque identity; no resource packet/channel is added. Resource registration
must complete before measurement or Phase A, and queries never attach live views.
CoreText registers the bundled face and resolves its font; Android uses
Typeface.createFromAsset (available below API 26). Resolve glyph
presence in that face, not successful fallback to an unrelated font. Native
font rasterisation creates a template UIImage / tinted Drawable at the resolved
square; reuse the same descriptor and resource generation for detached/live
controls. Retain resources with existing host/application lifetime. The existing native
font resolvers retain rasterised glyphs in a 16 MiB NSCache / LruCache, cleared
with the host resource generation; the existing measurement cache retains
metrics. No separate resource service or unbounded global cache is introduced. Restart retires the generation, reload
retains unchanged resources; asset/font changes require native rebuild/restart.
Missing resource/glyph/face or incompatible context fails before publication.

`.icon` projects only an eligible Icon plus projected plain/rich Text label;
other terminals and arbitrary layout subtrees fail explicitly. The pinned ordering is
constructor iconAlignment → component-theme iconAlignment → resolved button
style iconAlignment → start. For the eligible pair use the pinned scaled gap:
`t = clamp(localScale * (resolvedFontSize ?? 14) / 14, 1, 2) - 1`, `gap = 8 - 4*t`.
Zero icon remains a mounted square; null icon has no square/gap. UIKit uses public contentEdgeInsets/titleEdgeInsets/imageEdgeInsets and native
setImage/setAttributedTitle; there are no titleRect/imageRect overrides or private
subview positioning; do not assign a UIButton.Configuration. Android
uses MaterialButton icon/iconSize/iconPadding/iconGravity and compound text.
Ineligible pairs are rejected; ordinary Row/Flex semantics outside buttons remain unchanged.
Native title truncation/minima remain native differences; no Flutter M3 metrics
are inferred from the class name.

Text.rich reuses FlattenedText.fromSpan and the existing attributed-text value /
NSAttributedString/Spannable builders. Runs retain existing UTF-16 boundaries,
font/style/colour semantics; metric runs fit synchronously, colours do not refit.
The projected title remains the existing single-line native title profile;
wrapping/multiple text children are not admitted inside buttons. Existing unsupported
InlineSpan features (embedded WidgetSpan/recognizers/custom text rendering) stay
unsupported; they are not covertly flattened. Rich title never becomes a second
registered UILabel/TextView. Clearing rich/plain/icon content clears only obsolete
native title/image properties while retaining the control and interaction.

#### Optional native-title/icon measurement v5 — exact approved revision

Keep root NATE v3/192 bytes, route NATE v2/176 bytes and mutation ABI v5 unchanged.
Negotiate `*_content_button_measurement_abi_version()` = 5 through existing optional
symbol lookup, NATM/NATR entry point and 16-byte envelope. Versions 1–4 retain
exact bytes. Mapping 3 uses context kind 0 unchanged (capacity 131126) and fit kind
1 only. **Kind 2 is invalid:** there is no composed-chrome protocol.

The existing opaque context resourceIdentity incorporates the validated manifest
identity and mapping revision. Dart has no asset-manifest reader; therefore the
request carries a canonical face selector `[package,family,weight,style]`, not a
caller-selected file path/hash. Native resolution maps this unique selector to the
manifest's full resource ID and validated source hash in the current generation.
Reject duplicate selectors even when their assets differ. Metric keys include the
selector and entire context identity, so replacing bytes invalidates metrics.
This keeps resource identity native-owned through the existing context query;
no second resource query/channel or asynchronous font loading is introduced.

Kind 1 retains the complete v4 request prefix (B=136+S; S is the sum of the four
UTF-8 string lengths) and appends:

| Offset from B | Little-endian field |
|---|---|
| 0,1,2,3 | u8 titleMode (0 plain, 1 rich), iconTag (0 none, 1 glyph, 2 empty square), placement (0 leading, 1 trailing), mirror (0/1) |
| 4,6 | u16 runCount; zero reserved u16 |
| 8 | u32 Unicode scalar, glyph only; no surrogate |
| 12,20 | f64 resolved icon square and gap |
| 28 | u32 face-selector UTF-8 byte length R, at most 65535 |
| 32,34 | u16 static face weight; zero reserved u16 |
| 36 | u32 metric-run byte length T |
| 40 | R selector bytes, followed by T metric-run bytes |

Each run reuses text-v2 metric fields: u32 UTF-16 start/end, f64 already-scaled
font size, u16 weight, u8 style, u16 family length F and F UTF-8 bytes (21+F).
Runs cover the title exactly in order, without overlap or surrogate splits; plain
mode requires zero runs/T. Empty rich title has zero runs. Record length is
**176+S+R+T**. No icon requires all icon fields zero; empty square permits size/gap /
placement but no scalar, selector, weight or mirror. Glyph requires a registered
unique face, present glyph and finite nonnegative size/gap. Colours and semantics
are absent. Native code never applies text scale twice to rich runs.

Success remains the exact 52-byte fit response and serial check; capacity 16+52*N.
Errors keep the existing 12-byte framing/statuses. Bound requests to 1 MiB per
record and 16 MiB payload; perform checked allocation and validate all lengths,
reserved bits, UTF-8/scalars/runs, finite metrics, context/resource, output capacity
and UI-thread availability before preparation. Never accept partial results or
lossily downgrade rich/icon content on a host lacking v5. H1–H3 still use v3/v4.

Live properties use existing typed values: title String/NativeAttributedText,
icon tag/selector/scalar/static weight/size/gap/placement/mirror/tint, plus mapped
border/shape/clip/role/feedback values. No contentMode or resource-hash property
is sent: resource validation is bound to the current context. Extend existing
allowlists and merged Phase A validation; resolve the complete configuration
before sparse retained setters. Cache includes metric runs, glyph selector,
size/gap/direction, padding/constraints/context; excludes colours/callbacks/AX.

#### Ordering, interaction and failure

Reconcile actual projected child/components → complete scoped configuration →
query whole-control intrinsic fitting → Dart layout → materialise existing control
properties/frame → validate complete descriptor in native Phase A → one commit.
Use existing ADR-0035 completion and failed-work retention; no recursive flush,
new phase, intermediate batch or native structural layout. Failure must retain the
previous live batch. Rich/plain/icon clearing removes obsolete content only;
compatible Element, State, control and parent identities remain stable.

Native resources share existing host/application lifetime. Restart retires the
resource generation; reload retains unchanged packaged assets. Native code/font
changes require rebuild/restart. Contact/focus state remains native-owned; unchanged
and callback-only rebuilds must not assign native content again.

Relevant primary contracts remain Apple's
[UIButton](https://developer.apple.com/documentation/uikit/uibutton),
[attributed titles](https://developer.apple.com/documentation/uikit/uibutton/setattributedtitle(_:for:)),
[content insets](https://developer.apple.com/documentation/uikit/uibutton/contentedgeinsets),
[image insets](https://developer.apple.com/documentation/uikit/uibutton/imageedgeinsets)
and [font registration](https://developer.apple.com/documentation/coretext/ctfontmanagerregisterfontsforurl(_:_:_:)).
Android uses [Typeface](https://developer.android.com/reference/android/graphics/Typeface)
and [MDC 1.13.0 MaterialButton](https://github.com/material-components/material-components-android/blob/1.13.0/lib/java/com/google/android/material/button/MaterialButton.java).
Constraints remain minSdk24/target36, AppCompat1.7.0 and MDC1.13.0; no upgrade.

#### Finite acceptance and implementation sequence

| Gate | Required affected evidence |
|---|---|
| Native reference first | Real configuration-nil UIButton / existing MaterialButton: plain and attributed title plus image, genuine held/released frames; no passive-content experiments repeated. Reference collection is not public-runtime acceptance. |
| Resources/wire before admission | Existing asset-sync and FFI tests: root/package identity, hashes, missing/ambiguous face/glyph, legacy bytes, independent v5 golden lengths/runs/capacity/context and fail-before-live-change. |
| Projection/layout | Existing widget/state/intrinsic tests: plain/rich/icon terminal and retained non-layout wrappers; unsupported layout fails; isolated media dependencies, constraints/gap/RTL/target fixtures and failure retry. |
| API conformance | Pinned Flutter oracle for admitted precedence, gap/order, state, density/targets and border/clip/role values; explicit native profile/allocated-hit-rectangle deviations. |
| Native configuration/fitting | Existing host tests: independent rich/glyph fit/live parity, RTL, disabled/clear tint, padding/shape/stroke/clip, no query mutates live control. |
| Public runtime, both platforms | Readable public Dart demo with real font glyph, rich title, resource loading, RTL, disable/re-enable, live/held updates, actual fade/ripple, AX/focus, callbacks/cleanup, retained control/parent identities. Inspect intermediate genuine contact frames. |
| Shared family / final gates | Existing zero-redundant-write/update/retirement contract plus affected analysis/formatting/architecture/ABI/docs checks; no unaffected programme rerun. |

Order: (1) independent native title/image reference; (2) exact schema and independent
fixtures, then resource/readiness and v5 implementation; (3) rich/glyph projection
and sparse native title/image mapping; (4) admitted style/target/role APIs;
(5) bounded public-runtime acceptance on both platforms and affected final gates;
(6) only then update surface/completion classifications. All extracted Dart
subtrees use dedicated widget classes. No arbitrary composition or custom feedback
may be substituted to bypass a failed requirement. AppBar, ADR-0036 and other
variants remain outside scope.

## I. IconButton and native AppBar item ownership — Accepted amendment

The project owner explicitly approved the narrow amendment recommended in
[the AppBar investigation, Section 11](../tasks/stage_2_native_app_bar_api_preimplementation.md#11-stage-3-native-glass-comparison--2026-10-13)
on 2026-10-13, together with implementation of standalone IconButton and one
Flutter-shaped AppBar. This approval supersedes the historical custom-view and
zero/one generic Button action recommendations. It does not accept unverified
runtime behaviour, complete TextButton H4's Android gate, or authorise ADR-0036.

### Existing owners and exact extension

- `NativeNode` records native-item geometry authority explicitly, with no Dart
  rectangle. Ordinary view nodes retain Dart frames. `NativeControlRootElement`
  materialises that distinction; `NativeDiffer` produces identical full and
  incremental mutations and never emits `SET_FRAME` for an item.
- Existing `CREATE_NODE`, ordered `INSERT_CHILD`/`MOVE_CHILD`/`REMOVE_CHILD`,
  property and event mutations carry a distinct AppBar action-item semantic type.
  Both Phase A validators require an AppBar parent, reject item frames and
  unsupported properties, and validate the complete final ordered item list
  before live changes. Mutation v5 framing, NATE packets and navigation records
  remain unchanged. An incompatible change to that wire design requires further
  owner approval; accepting this amendment is not permission for a new ABI.
- Extend the existing host registry to represent either a view or a native item
  under one node ID. Existing event routing, staging/publication and scoped
  retirement remain authoritative. No duplicate control, parallel item registry,
  event channel, ignored frame or post-commit reparenting is permitted.
- A hosted IconButton maps to one system-managed `UIBarButtonItem` on iOS and one
  Toolbar `MenuItem` on Android. UIKit/Toolbar own its sizing, placement,
  grouping, hit testing, accessibility and interaction feedback. Compatible
  updates retain that object and route the latest callback by node ID. Removal
  unregisters events and releases native references through the existing
  lifecycle. Crossing standalone/hosted representations may replace the native
  object; it must preserve compatible Dart Element/State lifecycles.
- Direct item removal remains an ordinary canonical ordered removal/deletion.
  `NativeControlRootElement.prepareIncompatibleChildReplacement` excludes a
  committed native-owned-geometry item from view-root publication admission:
  the item has neither a view rectangle nor a drawable view boundary. Existing
  view/ancestor publication and scoped retirement continue to own their normal
  cases. No item-specific publication protocol or native hold is introduced.
- **Historical iOS mapping, superseded by the owner on 2026-10-13:** AppBar is a
  local `UINavigationBar`/`UINavigationItem` or AppCompat Toolbar.
  Dart supplies only the bar's outer rectangle. The navigation controller's bar
  remains hidden and ADR-0024 remains unchanged. Mounted limited Text title
  projection supplies native title configuration; arbitrary title/action layout
  is rejected before publication. Scaffold and ADR-0035 remain the sole owners
  of outer slot allocation and residual media; no extra safe-area consumption,
  native height-return path or layout pass follows from this amendment.
  Android's Toolbar mapping remains approved. The iOS replacement direction and
  its unresolved preparation ordering are recorded
  [below](#controller-managed-ios-appbar--approved-direction-and-preparation-blocker).

### Public and native compatibility boundaries

Hosted actions admit the default icon action's image, callback, enabled/selected
state, native tint and accessibility label. Standalone named variants,
ButtonStyle, long press, hover/focus callbacks and pressed-state observers do not
automatically map to bar items. Unsupported hosted configuration must fail
explicitly, rather than substitute a `customView` or silently ignore arguments.

Standalone IconButton uses genuine UIKit UIButton configurations, including
available iOS 26 glass profiles and native older-system fallbacks, and MDC 1.13.0
MaterialButton icon profiles on Android. Native feedback remains platform-owned.
Its whole-control measurement has a separate family/profile identity; the
TextButton family=1/style=1 fit and metric context are not an IconButton fallback.
Existing measurement transport, resource readiness and cache owners must carry
and validate the selected profile before admission. No new renderer, measurement
algorithm, scheduler or native interaction state machine is approved.

### Ordering, failure and finite proof obligations

Within the canonical Rebuild → Layout → Materialise → Commit transaction,
ordinary keyed children reconcile, mounted title/icon configuration completes,
standalone controls fit through their own negotiated native profile, Dart lays
out outer views, and materialisation produces view frames plus frameless item
nodes. Hosts validate the entire batch before applying the final item projection.
Failure retains the last coherent batch through existing retry/publication
ownership. Native transient state is not replayed on unchanged or callback-only
updates.

Required deterministic evidence: explicit item geometry/parent validation,
full/incremental diff equivalence, zero item frames, ordered keyed identity,
latest callbacks, sparse updates, separate fitting identity and cleanup.
Required native/public evidence: all standalone variants and intermediate native
feedback; real iOS system-item glass grouping/held appearance; Android Toolbar
actions and standard-profile visible feedback; genuine input, focus/AX, RTL,
removal, route coverage, publication and Scaffold geometry. Completed independent
probes are reused, with their unverified capabilities remaining gates. Surface
admission and production-readiness claims wait for those gates.

### Android keyed item reordering — Accepted exception, 2026-10-13

The native-item ownership amendment above remains Accepted. Its retained native
object requirement for every reordered Android item cannot be implemented using
the approved Toolbar APIs; the accepted exception below resolves that conflict.
Android's public [MenuItem.getOrder](https://developer.android.com/reference/android/view/MenuItem#getOrder())
is read-only; [Menu.add](https://developer.android.com/reference/android/view/Menu#add(int,int,int,java.lang.CharSequence))
creates a new item with its order. There is no public move/reinsert-existing-item
operation. AppCompat Toolbar's Menu does not add such a contract.

A disposable AppCompat 1.7.0 / MDC 1.13.0 probe on the responsive API 36 emulator
entered `ToolbarOrderTest.changedOrderRequiresDifferentNativeItem` and passed
one test, zero failures, in 30.428 seconds. Updating title and enabled state kept
the exact MenuItem. Reversing two actions by removing/readding item 101 with a
new order preserved its integer ID but replaced its MenuItem object; item 102
was retained. This proves the supported replacement path, not retained identity
through reorder or public Natively acceptance. Probe source and results remain
outside the repository under `/tmp/natively-stage3-icon-appbar-20261013/`.

**Owner-approved narrow exception:** Android may replace only native MenuItems
whose order cannot be expressed through supported APIs. Dart keys, Elements,
State, node IDs, inherited dependencies and latest callbacks remain retained.
Unchanged rebuilds, callback-only updates, ordinary property changes and updates
that do not require native reordering retain the exact MenuItem objects. Validate
the complete resulting order before mutating the live menu; retain unaffected
items rather than rebuilding the menu.

Recreated items retain their integer item IDs and receive the current icon, tint,
enabled/selected state, accessibility and event configuration. Remove replaced
items and release their references/listeners through the existing registry and
event lifecycle. No stale callbacks, duplicate activation or orphaned references
are permitted. Active press/focus can be interrupted by native replacement; this
is an explicit Android platform limitation, with no interaction-state restoration
or synthetic feedback. UIKit's retained UIBarButtonItem requirement is unchanged.
This approval resolves the preceding implementation stop, but does not establish
passing production/native acceptance. The existing finite proof obligations
remain mandatory, including affected-only replacement and genuine public input.

The implementation now includes four standalone IconButton profiles, inherited
IconButton theme styling, mounted keyed AppBar title/actions and native host
projection. Android plans the complete final order before live mutation, retains
the largest feasible ordered set of existing items and replaces only remaining
items with their original IDs and current configuration. UIKit retains its
UIBarButtonItems and uses no custom action views. Focused tests cover keyed Dart
identity, inherited dependencies, sparse updates, latest callbacks, replacement
state/accessibility and cleanup. These implementation results do not establish
completed public-runtime acceptance; see the [current checkpoint](../tasks/stage_2_native_app_bar_api_preimplementation.md#stage-3-implementation-and-runtime-checkpoint--2026-10-13).
Android standard IconButton visible feedback remains an independent required
gate; the earlier probe's passing state assertions did not prove that appearance.
TextButton H4's separate Android public-runtime blocker is unchanged.

### Controller-managed iOS AppBar — approved direction and preparation blocker

**Ownership approved by the project owner on 2026-10-13; production correction
not implemented.** This supersedes Section I's Scaffold-local iOS bar and
Dart-owned outer bar rectangle. It does not supersede standalone IconButton,
UIKit action-item identity, Android Toolbar or Android MenuItem reordering.
Existing standalone-bar results remain historical evidence, not acceptance of
the replacement architecture.

Existing abstractions inspected:

- `AppBar`, its mounted title/action projection and `Scaffold` slot composition.
- `NativeControlRootElement`, `NativeNode`, `NativeDiffer`, native registry and
  Phase A validation/Phase B application in `NativelyIosHost`.
- `MountedNavigationHost`, `NavigationPresentationRoot`,
  `NavigationTransactionBinding`, `NativelyPageNavigation` and
  `NativelyRouteViewController`; existing measured environment and retirement.

Reason a new abstraction is necessary: none is established. Extend these owners
only after the preparation blocker below is resolved; no second bar, registry,
navigation controller, environment channel or layout system is approved.

#### Route-scoped mapping

Dart retains AppBar Widget/Element lifecycle, keys, title/action configuration
and callbacks. The existing navigation presentation-root association must
identify the exact owning route controller, through the existing navigator and
presentation IDs. Do not infer ownership from a global flag or whichever
controller happens to be visible. On iOS, AppBar becomes non-view configuration
of that controller's `navigationItem`; real `UIBarButtonItem`s remain registered
under their existing node IDs and use public title/action APIs, never
`customView`. One route may have one native AppBar owner. Incompatible or
ambiguous ownership must fail before live mutation.

Compatible updates retain item objects, current callback routing and inherited
dependencies; unchanged/callback-only rebuilds remain sparse. Removal clears
only the owning route's configuration. Offscreen controllers retain their own
items; teardown and retirement release them through existing acknowledgement
and registry ownership. Visibility follows actual destination/restoration in
the navigation delegate, including programmatic and interactive transitions.
[ADR-0024's amendment](0024-ios-no-chrome-interactive-page-pop.md#phase-15-controller-managed-chrome--approved-ownership-2026-10-13)
preserves no-chrome fallback and requires genuine built-in visible-bar proof.

### Sheet-owned native chrome amendment — approved 2026-10-23

**Navigation review qualification (2026-10-23):** feature approval below does not
replace the Phase 14 navigation audit. The per-sheet containment mapping and
extended asynchronous restoration guard are reviewed in
[ADR-0040](0040-sheet-navigation-containment-and-recovery.md), **Proposed and
awaiting owner review**. Existing working-tree behavior is not retroactively
approved by that proposal; its completion-risk item remains open.

The owner explicitly approved native AppBar support in iOS sheets. Each sheet
presentation now owns one UINavigationController containing its existing route
controller, including when its bar is hidden. This is UIKit containment, not an
additional Dart Navigator or route stack. The wrapper identity remains stable
when chrome changes. Full-screen modal and unowned-root AppBars remain rejected.
This supersedes the earlier prohibition on wrapping sheets only.

NativelyPageNavigation owns the wrapper under the existing presentation ID.
Presentation, restoration, dismissal, rollback and release checks use that outer
controller; content readiness, route metrics and UINavigationItem ownership stay
with the contained route. Release requires the outer controller to be detached
and its content off-window, then existing acknowledgement releases both. No new
queue, transaction state, mutation or ABI is introduced. The existing restoration
flag spans UIKit dismissal/presentation completion: child disappearance is an
intermediate observation, not authority to declare a partially restored sheet
stack faulty.

UIKit owns the sheet presentation controller, medium/large detents, native drag
and dismissal, navigation-bar layout and aggregate safe areas. Configure detents
on the presented navigation controller, never the child. Do not borrow the page
bar, simulate dismissal, add bar height to native safe areas, or attach the page
pop delegate/gesture machinery to the sheet. Existing native dismissal callbacks
continue to report the same logical presentation identity.

Dart owns route configuration and structural layout; Natively correlates native
containment with existing route identity. Android is unchanged. The existing
AppBar public surface and its admitted title/actions remain unchanged.

Verification must cover sheet chrome association, independent presenting-page
chrome, hidden/visible updates, native detent geometry, programmatic and native
dismissal acknowledgement, and release/rollback. Apple documents configuring
[UISheetPresentationController](https://developer.apple.com/documentation/uikit/uisheetpresentationcontroller)
on the controller being presented; its native geometry remains authoritative.

The current frameless native-item representation is leaf-only. An AppBar
configuration parent with action children therefore needs explicit geometry and
parent validation in the existing model/materialisation/registry owners; it
cannot be represented as a dummy zero-height UIView or an item that silently
ignores a Dart frame. No change to mutation v5 framing or NATE packets has been
established as necessary or approved.

#### Public semantics and geometry

Keep the single `AppBar` with mounted limited Text title and icon actions. On
iOS, a non-null `toolbarHeight` must fail explicitly: UIKit owns the managed
height. The nullable/default path requests native geometry. Android's existing
height policy remains unchanged. No extra API, aliases, arbitrary title layout
or synthetic native back-button API is admitted by this amendment.

UIKit supplies the real controller bounds and aggregate safe-area contribution
through the existing route NATE v2 environment. Scaffold must not allocate a
second iOS bar rectangle or add status-bar and bar heights to that aggregate.
Existing MediaQuery transforms, explicit SafeArea and automatic scroll padding
remain the consumers of residual information. `extendBodyBehindAppBar` retains
behind-chrome content according to actual local coordinates, with residual
media delivered once; its corrected managed-bar fixtures remain an acceptance
gate. Generic application-widget slots and Android layout remain unchanged.
No native bar-height feedback channel, guessed offset or layout loop is approved.

Ownership analysis:

- Dart owns: immutable widget configuration, retained Elements/State, logical
  routes and structural body layout under measured local constraints.
- Natively owns: route-to-AppBar association, sparse canonical mutations,
  environment delivery, readiness validation and terminal acknowledgement.
- Native platform owns: the real controller, navigationItem, managed bar,
  occupied safe area, native items, gestures, transitions and Liquid Glass.
- Platform requirement being satisfied: managed chrome contributes to actual
  route geometry before the first visible frame and transitions with its route.
- Why existing ownership is insufficient: the local bar model bypasses this
  integration; the existing first-metrics/content-ready ordering has no admitted
  chrome-configuration handoff before geometry-dependent content is released.

#### Concrete preparation conflict — stop before implementation

In `MountedNavigationHost.build`, route content is null until measured route
environment exists. Thus an AppBar nested in ordinary route content is first
mounted after initial metrics. `NavigationTransactionBinding.contentReady`
queues readiness and `_beginIfReady` queues begin in the same ordinary
materialisation batch. `NativelyRouteViewController.viewIsAppearing` publishes
metrics, consumes one idle runtime frame, lays out the native view, then requires
matching readiness before returning to UIKit. Published phase-zero routes do
not publish changed metrics from `viewDidLayoutSubviews`.

Making the managed bar visible during that batch may change the sampled safe
area. `acceptsReady` checks equality with the actual live environment; accepting
stale body geometry would violate ADR-0023. The current host validates navigation
commands before live application and projects AppBar title/actions after the
command loop. Moving that projection alone does not supply a final measured
generation and newly laid-out body before content-ready/begin.

This is a source-established ordering gap, not a reproduced failure of a new
implementation and not evidence that UIKit cannot support the intended design.
ADR-0023 already requires invalidation/re-layout if pre-visible metrics change;
the current single-flush preparation path does not establish that sequence for
newly discovered chrome. A safe **chrome configuration → authoritative metrics
→ ordinary content layout/materialisation → current-generation content-ready
→ first frame** handoff must be specified and reviewed at these existing owners.
It must preserve whole-batch validation, idle/non-recursive execution, bounded
completion and failure-before-visible-content. Do not add repeated flushes,
preevaluate arbitrary unmounted widgets or relax readiness as a workaround.

The owner required a stop if this integration changes the canonical navigation
preparation model. That handoff remains **unapproved and BLOCKED**. Neither this
ownership amendment nor the old standalone-bar tests approves it. The finite
source-level and native gates are listed in the
[existing AppBar record](../tasks/stage_2_native_app_bar_api_preimplementation.md#controller-managed-ios-ownership-correction--2026-10-13).


### Approved controller-managed chrome preparation handoff — 2026-10-13

The owner approved this narrow lifecycle extension and its implementation. The
previous preparation blocker is resolved by this approval; the historical failure
and proposed alternatives above remain evidence, not the current stop condition.

Before pushing each incoming page, the existing asynchronous preparation turn
samples the current navigation-controller viewport as a **provisional** first
route measurement. One ordinary runtime frame mounts/reconciles the destination
and commits its AppBar configuration while the controller is still outside the
stack. UIKit therefore receives the destination's actual navigation item and
bar/no-bar intent before `pushViewController` or `setViewControllers`; an absent
AppBar remains a genuine no-bar route. This owner-approved ordering correction
supersedes publishing that first page measurement in `viewIsAppearing`, which
hid and then showed the bar during a visible-bar push. The provisional viewport
is not authoritative destination geometry and cannot attach content. Bare modal
and sheet presentations retain their appearance-time provisional measurement.
`NativelyIosHost` validates the entire shadow tree and associates each frameless AppBar with exactly one eligible page root before any
native mutation. The existing `NativelyPageNavigation` configures that route's
`navigationItem` and destination-based managed-bar visibility. Bare presentations
and duplicate or missing route associations fail validation.

After that frame returns, UIKit starts the page transition with known chrome.
In `viewIsAppearing`, UIKit completes layout of the existing navigation controller
and route. The route controller publishes a distinct authoritative
measurement generation, even if its environment values equal the provisional
values. A second ordinary runtime frame lays out/materialises current content.
`NavigationTransactionCommit` withholds iOS content-ready/begin for generation 1;
the native route rejects that provisional generation as well. Current-generation
and actual-geometry guards remain mandatory. Android's first-generation protocol
is unchanged. This is bounded preparation using the existing route environment,
not a new packet, renderer, recursive flush or polling loop.

No provisional content is attached to the route. Content-ready attaches the
retained presentation root only after authoritative layout, and begin remains
subject to the existing transaction/publication guards. Failure follows existing
rollback/fault handling and cannot admit provisional or stale geometry. Staged
navigation uses the same authoritative generation before publication; subsequent
native environment changes use the existing generation delivery and dirty queue.

UIKit owns navigation-bar geometry, safe areas, transitions and appearance.
AppBar is route configuration in the existing platform-node registry, not a
UIView. Its retained native items remain keyed and callback-addressed as before.
Scaffold consumes the actual aggregate native top safe inset once for normal
body layout, or retains that occupied top region as body padding when extending
behind the bar. No standalone bar height is allocated. Non-null iOS
`toolbarHeight` is rejected; Android Toolbar allocation is unchanged.

Verification must prove the provisional/authoritative ordering, rejection of
stale readiness, first visible geometry, rollback/restoration, route association,
retained item identity and genuine controller-managed visual/navigation behaviour
before claiming completion. Visible-bar routes use UIKit navigation; ADR-0024's
custom no-chrome fallback applies only while the managed bar is hidden.

The managed-bar mapping preserves UIKit's unstyled title font and existing
navigation-bar appearances. Ordinary Text's default font must not become an
implicit native title override. Explicit title font/colour inputs use the existing
title-attribute mapping; clearing them restores UIKit defaults. Applying title
attributes must not replace standard or scroll-edge appearance objects. Route
direction uses the public semantic-content attributes of the controller view and
its managed bar, with retained items; UIKit owns their resulting placement.

The iOS public demo explicitly enables the already admitted
`extendBodyBehindAppBar` and automatic ListView padding to exercise UIKit's
under-bar scrolling and scroll-edge treatment. Scaffold's default remains false:
normal body allocation consumes the aggregate native top safe region once. The
demo setting does not change that public default or supply native bar geometry.

### Managed iOS primary-scroll ownership — approved 2026-10-13

The owner approves `bool? primary = null` as the sole additional public member
on the existing scroll constructors. This supersedes the earlier residual-safe
padding description **only for the selected primary scroll on a managed iOS
AppBar route**. UIKit owns automatic safe inset adjustment and content-scroll
integration; Dart lays out that viewport at the full local route bounds, without
allocating a top slot or synthetic top padding. This applies regardless of
`extendBodyBehindAppBar`. Non-scroll bodies preserve MediaQuery padding for
explicit SafeArea. Other scrolls use their existing Dart padding and `.never`.

Selection belongs to the existing widget/layout adapter and presentation root:
first eligible non-nested scroll in tree order, defaulting to controller-free
vertical scrolling; explicit false opts out, true plus controller fails.
ADR-0035's existing scoped child configuration completes dependent media before
viewport layout. The existing native property pipeline carries the designation;
the route owner calls `setContentScrollView(_:for: .top)`. No second registry,
scheduler, geometry channel, controller inheritance or ABI shape is added.
Validation uses the same current route ownership as AppBar, including retiring
views until acknowledgement executes. Native logical offsets account for
UIKit's adjusted insets rather than clamping its resting negative physical offset.

Android behaviour, pop-recognizer eligibility, no-chrome fallback, navigation
containment, direction and title mapping are unchanged. Android lift-on-scroll
association is deferred. See the [API audit](../API_FIDELITY.md#primary-scroll-correction--2026-10-13)
for the intentional Flutter deviations and the existing AppBar task record for
verification; this amendment does not claim owner visual or swipe acceptance.

The approved [issue #25 amendment in ADR-0021](0021-native-text-input-and-editing.md#approved-amendment--ios-multiline-editor-below-a-native-appbar-2026-11-27)
admits the retained UITextView of a direct unbounded multiline Scaffold body
for the managed top association. It is not a tab-edge scroll candidate.

### Hosted background grouping extension — 23 October 2026

ADR-0038's owner-approved keyed AppBar amendment adds iOS-only declared action
groups and `IOSBarItemStyle.sharesBackground`. It extends the admitted hosted
configuration above without admitting standalone `IOSIconButtonStyle`,
ButtonStyle, customView or Dart-owned item geometry. UIKit retains appearance,
spacing and interaction ownership; Android's existing MenuItem path is unchanged.


## Owner amendment — Android native shape ownership (2026-10-26)

The owner approves excluding arbitrary Android button-shape overrides as part of
the Expressive migration, superseding this ADR's earlier Android rounded/stadium
admission. `ButtonStyle.shape`, including `styleFrom` and component-theme inputs,
fails explicitly on Android. iOS admission is unchanged. Native constructor/style
shapes remain native-owned; explicit `side`, colors and other admitted properties
are unaffected. No native-view replacement exception is admitted. See
[ADR-0042's approved policy](0042-native-appbar-large-titles.md#owner-decision--native-android-button-shapes-2026-10-26).

## Accepted amendment — native-default Android button typography (2026-10-27)

**Status: Accepted by the owner, 2026-10-27.** The owner approved the independent
typography capability, NATM/NATR v13 and versioned mounted-property semantics
below. This approval is scoped to native-default Android button typography. The owner
requires unspecified typography to preserve the current native Expressive
component default, explicit supported typography to remain effective, and clearing
to restore the current default on the same mounted control. That intended outcome
is authorised together with the capability and wire amendment below.
This is part of the current Expressive migration, not deferred phase work.

### Confirmed defect and existing owners

The shared button resolver converts an optional TextStyle through ordinary
TextStyle.metricsIdentity, making absent size/weight/style into 14/400/normal.
Both the fitting request and live properties then carry those concrete values.
Android's configured-button factory unconditionally sets typeface and textSize;
with no family it also starts from Typeface.DEFAULT rather than the native
component's themed typeface. Detached measurement and retained updates share
this factory, so both consistently implement the wrong default. Rich runs undergo
the same loss of optional fields. This is not a brightness-notification defect.

An independent MDC 1.14.0 Expressive TextButton comparison records native weight
500 versus configured weight 400 in both light and dark configurations. Native
size happened to equal 14 in that fixture; it is not a permissible framework
default. Family/style loss is established by the configuration path, not a claim
that every native theme currently selects a different family or italic face.
See the [minimal reproduction and trace](../tasks/stage_3_appbar_evidence/expressive_foundation_2026-10-26/button-native-typography.md).

Reuse the existing shared button inputs/configuration resolver, projected label
runs, IntrinsicMeasurementService/cache, measurement transport/codec, Android
themed button factory, retained configuration updater and state/event owners.
Do not change ordinary Text metricsIdentity or bundled icon-font descriptors.
No public universal base, new renderer, scheduler, resource cache, native view
replacement or shape assignment is proposed.

### Accepted semantic contract

Resolve explicit label, ButtonStyle, component-theme and explicit inherited Theme
inputs with their existing precedence, **field by field**. Absence remaining
after that resolution means native default, not FontWeight.normal. Explicit
FontWeight.w400 remains distinguishable from absence. Existing icon symbol/face
weight inputs are independent. All compatible shared button configurations use
the same semantics in standalone, leading and actions; constructor names are not
a permanent whitelist. Generic Button's separate public-policy decision remains
open; do not redefine its finite-tight sizing or default presentation here.

Construct the existing detached, currently themed native variant and retain its
native typeface/textSize as the basis for partial typography. Apply only explicit
fields. Native default size receives the admitted text scale once, using the same
unit/scaling convention in measurement and rendering; explicit point size keeps
the current scale/density conversion. Partial family, weight and italic requests
resolve against the native typeface, not Typeface.DEFAULT. Unspecified rich-run
fields inherit the resolved button root per field. Unsupported registered-font
combinations keep their existing explicit failure behavior.

The existing retained updater obtains fresh defaults from that same factory
under the **current** brightness/resources and copies effective typography onto
the mounted control. It must not save one old default, replace the native view,
register another callback, or modify the native stateful shape. Clearing any
override follows this path. Existing foreground/state lists, focus, callbacks,
selection and native press/shape animations remain owned by their current paths.

Metric keys distinguish absence from explicit values, include optional root and
run fields and the themed variant/context, and include brightness where it selects
different native font resources. Render-only colors stay out of metric keys.
Stale-context invalidation and all-or-nothing failed-batch caching are unchanged.

### Accepted independent capability and wire contract

1. Add optional Android export
   `natively_android_native_button_typography_abi_version()`, returning **1**.
   Exact 1 admits this amendment; absent/zero/unknown fails explicitly before
   transport when Android native-default typography is needed. Do not silently
   turn omission into 400 on an older host. No iOS capability or behavior changes.
   Fully concrete legacy requests retain their existing encoding and validation.
2. Android content-button ABI remains **5**, mapping **3**. Context queries keep
   their current version. Independent AppBar capability 1/2 remains independent.
   Never infer button mapping 11 from the new exchange version or enable AppBar
   measurement because typography capability exists.
3. NATM/NATR **v13** uses the existing 16-byte little-endian header: u32 magic,
   u32 version=13, u32 recordCount, u32 payloadByteLength. Exact payload
   consumption is required. Count is 1..4096, total header plus payload <=16 MiB,
   each complete record <=1 MiB. Request kinds admitted are **1** (configured
   button) and **3** (AppBar); kinds 0/2 are rejected. Kind 3 additionally requires
   the independently negotiated AppBar capability and its presentation rules.
4. Kind 1 retains v5's exact **176+S+R+T** framing, field order, strings and
   extension table above; its mapping field remains exactly 3. Only typography
   validation gains optional sentinels: root f64 size **0** = native size, u16
   weight **0** = native weight, u8 style **255** = native style. Empty family
   means native family. Explicit size is finite positive <=4096; explicit weight
   is 100..900 in hundreds; style is 0 normal/1 italic. Reject negative/nonfinite
   sizes and all other values. Scaled explicit pixels must be representable.
   Existing constraints, profile, padding, icon fields and reserved-zero checks
   are unchanged, including rejection of arbitrary Android shapes and iOS fields.
5. Rich metric runs keep **21+F** bytes: u32 UTF-16 start/end, f64 size, u16
   weight, u8 style, u16 family byte length, F bytes. Zero size/weight, style 255
   and empty family mean **inherit that field from the resolved root**. Explicit
   run size remains already scaled and is not scaled twice. Strict UTF-8, u16
   string bounds, exact ordered coverage, surrogate boundaries, title-mode rules,
   run count and run-byte-length validation are unchanged. Root and run optional
   fields are retained in metric keys; do not canonicalise omission to 400/14.
6. Kind 3 retains v12's exact field order and lengths in FFI_ABI. Its nested
   leading/action records are now complete **v13-semantic kind-1 records**, each
   including its own length and respecting the outer record boundary. Context,
   density, locale/resource equality, mapping 3 and existing nested constraints
   still apply. Outer title typography already has these sentinel semantics and
   is unchanged. Capability 1 admits presentations 1/2; capability 2 also 0/3.
   Legacy v12 continues requiring concrete nested v5 typography.
7. Successful NATR records remain exactly **52 bytes**: u32 length=52, u16
   matching kind, u16 flags=0, i32 status=0, f64 width, f64 height, u64
   hasBaseline=0, f64 baseline=0, u64 metricContextSerial. Require finite
   nonnegative dimensions, the existing button constraints or AppBar allocated
   width contract, current serial, exact count/order and no trailing bytes.
   Error records remain 12 bytes with existing -101..-106 statuses; an existing
   negative exchange result may reject the entire batch without output. Never
   cache partial results, accept a wrong version/kind or downgrade missing fields.
8. Live Android configured-button properties add
   `buttonTypographyVersion: 1`, admitted only on capability-1 hosts. Existing
   `buttonFontSize/Weight/Style` use the same 0/0/255 sentinels; clearing family
   uses the existing null clear. Unmarked legacy configurations keep concrete
   validation. The existing ATTRIBUTED_TEXT (tag 0x08) framing is unchanged,
   but optional run values become a **versioned semantic ABI extension**:
   structural decoding can retain them; merged Phase-A validation admits them
   only for configured button title content with this marker. Ordinary Text,
   iOS and unmarked button content still reject them. Validate the complete
   merged record before any mutation, independent of property ordering.
9. Dev transport carries the same optional values/marker and enforces the same
   capability, bounds and component validation. It must not resolve native fonts
   in Dart or interpret labels differently. No opcode, root event layout,
   navigation contract or scheduling change is proposed.

This is an explicitly negotiated semantic/measurement ABI change, despite keeping
record field widths and mutation value tags. It must not be slipped into v5/v12
or enabled on old hosts. [The implemented FFI contract](../FFI_ABI.md#native-default-android-button-typography--v13)
records the negotiated version and validation bounds.

### Alternatives and approval boundary

Hardcoded 500, hardcoded native-family guesses, a saved previous-theme typeface,
silent legacy fallback, static shape copying and native-button replacement are
rejected. A separate mask/side channel would duplicate the existing optional-value
convention; 0/255 already express native-default title typography in AppBar v12.
Reusing them is the minimum change, but still requires negotiated validation.

The owner approved **the independent capability, v13 exchange and marked mutation
semantics above** on 2026-10-27. No new public parameters or native ownership
transfer are approved. Implementation and acceptance remain part of the current
migration; independent AppBar sizing work continues.

### Validation required after approval

- Characterisation before implementation: absence differs from explicit 400;
  another supported weight (700), partial family/size/style and rich runs retain
  intent. Test plain/icon variants and both hosted slots through shared inputs.
- Independent MDC controls under equivalent themes provide default typeface and
  fitting expectations, rather than asserting a universal 500. Check default →
  explicit 400 → 700 → clear, repeated cycles and light → dark → light on the
  same mounted node, including pressed/disabled state, current callbacks, focus
  and native shape animation. Measure and render equivalent effective fonts.
- Independent wire goldens cover v13 kinds 1/3, nested bounds/sentinels, old-host
  failure, unknown capability, no accidental mapping/capability upgrade,
  stale/malformed replies and atomic failed batches. Cache tests cover distinct
  optional keys, theme changes, hits/misses/deduplication; dev/FFI parity remains.
- Reuse unchanged iOS/scrolling evidence; rerun affected Dart/Android integration
  and representative standalone/leading/action input and visual comparisons.
  Fresh bounded acceptance is recorded below; broader migration gates remain open.

Flutter API verified: reuse the complete pinned **Flutter 3.47.2** button/style
inventory. Constructor surface and explicit style precedence are preserved.
Native-owned unspecified typography is an intentional Natively deviation from
Flutter's theme-token defaults, not a claim of complete Flutter compatibility.


### Implementation checkpoint — 2026-10-27

Implemented the approved independent typography capability 1, v13 configured-button
and nested AppBar requests, and marked live-property semantics. Omitted root fields
resolve from the current detached themed component; omitted rich-run fields inherit
the resolved root. Explicit 400/700, partial size/family/style and clearing retain
intent. Retained updates copy effective typography, not native shapes or controls.
Ordinary Text, iOS and unmarked legacy validation are unchanged.

[Fresh typography evidence](../tasks/stage_3_appbar_evidence/expressive_foundation_2026-10-26/button-native-typography.md)
records independent native comparisons, codec/cache tests and real Dart/JNI input
on the API 37 Fold emulator: light → dark → light, native → 400 → 700 → partial
size → clear, both toolbar slots and standalone, pressed/disabled states, retained
identity and 117 current callback increments. Full Android unit suite: 253 passed;
affected Dart suites: layout 299, FFI 119, widgets 1,027, natively 111; tool 34.
These bounded checks do not complete the migration or settle generic Button policy.


## Accepted amendment — native-default Android button icon metrics (2026-10-27)

**Status: Accepted by the owner, 2026-10-27.** The owner approved the scoped
independent icon-metrics capability 1 and NATM/NATR v14 extension. This approval
covers the contract below, not unrelated ABI or public API changes.
This amendment is separate from the accepted typography amendment above.

### Confirmed boundary and native evidence

The shared Dart resolver currently calls `Icon.resolvedSize`, supplying 24 when
neither the child nor ButtonStyle requests a size. It also calculates a text-button
gap of 8 down to 4 as text scale increases. The Android factory assigns both values,
for fitting and mounted updates. Standalone Icon's 24 default is appropriate to
that leaf; importing it into a native button displaces the selected component's
default. v13 explicitly retains concrete v5 icon fields, so neither zero (already
meaningful) nor a typography sentinel may silently be reinterpreted.

[Independent MDC 1.14.0 evidence](../tasks/stage_3_appbar_evidence/expressive_foundation_2026-10-26/button-native-icon-metrics.md)
records native getter values across component styles, themes and text scales.
Text-button style supplied 20 dp / 8 dp; icon-button styles supplied 24 dp / 0 dp
in this environment. These are observations, **not replacement constants**.
Public `get/setIconSize` and `get/setIconPadding` support resolving/reapplying the
current selected component's metrics without replacing the retained button or
its stateful background. No new image loader, layout or interaction owner is needed.

### Accepted request and mounted semantics

1. Extend existing configured-button inputs with optional icon size and gap,
   plus an icon-size scale multiplier. Null means current selected native component
   default. No public gap API is added. Android leaves gap absent for icon-bearing
   controls; MDC supplies its variant/context default. No-icon inputs remain
   canonical zero metrics. iOS and standalone Icon keep their existing semantics.
2. Preserve current explicit size precedence: child Icon.size before the resolved
   local/theme ButtonStyle.iconSize on Android. Existing Icon.applyTextScaling
   semantics use the icon's own inherited context. Explicit sizes are resolved and
   scaled in Dart as today. For absent size, send the applicable multiplier and
   let the native factory scale its own base icon size once; do not substitute
   root button textScale, which can differ from the icon's inherited value.
3. Resolve absence from the freshly constructed, correctly themed native component
   **before** creating its icon drawable. Use the same factory for detached fitting,
   visible controls and AppBar configured/system-item fitting inputs. Preserve
   placement, image order and provider identity. A native zero size means drawable
   intrinsic size under MDC's public contract; use a provider's genuine intrinsic
   size where available, otherwise fail explicitly rather than inventing geometry.
4. Retained updates reuse the existing fresh-template/resource-change path: apply
   the current effective icon size/padding to the same control. Clearing, variant,
   brightness, text-scale and relevant context changes resolve fresh defaults;
   no previous-theme default is retained. Include optional intent and multiplier
   in request equality/cache keys and resource invalidation. Explicit colors,
   typography, shape ownership, callbacks and overflow remain unchanged.

### Accepted versioned ABI — v14

- Independent optional export
  `natively_android_native_button_icon_metrics_abi_version()` returns exact **1**.
  Absence, zero or unknown capability fails actionably when optional icon metrics
  are required. Add this capability to the existing button context identity.
  It never upgrades content-button ABI 5 / mapping 3, typography capability 1,
  or independent AppBar capability 1/2.
- NATM/NATR **14** requires both icon-metrics capability 1 and typography capability
  1; v14 retains v13 optional typography semantics. Typography alone cannot admit
  v14. Text-only requests can still use v13. An AppBar kind-3 request separately
  requires its applicable AppBar capability. A heterogeneous v14 batch uses v14
  semantics for every nested kind-1 record, with no implicit capability upgrade.
- Retain the 16-byte header, little endian, count 1..4096, total <=16 MiB, each
  complete record <=1 MiB, exact ordered consumption. Admit kinds 1 and 3 only.
- Kind 1 retains every v13 field in its existing order. At the existing f64
  iconSize/iconGap positions, exact **-1** means native default for Android icon
  kinds 1/2 only; concrete values remain finite 0..4096 and other negatives fail.
  Append **one f64 iconSizeScale** after all existing selector/run bytes. Complete
  length becomes **184+S+R+T** (v13 is 176+S+R+T). This trailer is part of the
  enclosing record length, not an unframed extension. It is finite and positive;
  concrete explicit size is already scaled and requires canonical multiplier 1.
  Native size uses the supplied multiplier once. Reject invalid/unrepresentable
  effective scaled dimensions through existing size/pixel bounds before mutation.
  No-icon records require size=0, gap=0, scale=1 and existing empty resource/order
  fields. SF Symbol/native-iOS size semantics are not admitted on Android.
- Kind 3 retains the v12/v13 outer AppBar field order. Length-prefixed nested
  controls contain complete **v14 kind-1** records, including the trailer and all
  independent capabilities/context checks. Preserve hosted constraint resolution,
  system/configured representation and once-only insets; preferred intrinsic
  button size is still not an assigned toolbar width.
- NATR success remains length 52, matching kind/order, flags/status zero, finite
  constrained geometry, no baseline and current serial; errors remain length 12
  and the existing -101..-106 statuses. Header version must match 14 exactly.
  Retain stale-context rejection, strict nested/payload bounds and atomic failure;
  no partial response enters a cache. v5/v12/v13 reject the new sentinels/trailer.
- Mounted property marker **buttonIconMetricsVersion: 1** admits the same -1
  size/gap semantics and **buttonIconSizeScale** (canonical 1 unless native size
  needs scaling). Validate complete merged properties before applying a batch,
  independent of property order. Clearing a metric restores native intent; removing
  the marker requires a valid concrete legacy configuration. Unmarked controls
  retain existing strict validation; iOS rejects the Android marker. Dev transport
  carries identical values, capability checks and atomic validation. No opcode,
  value tag, public API, scheduler or native view type is added.

### Ownership, alternatives and acceptance before completion

Dart carries explicit configuration and optional intent, constraints and placement.
Natively resolves/configures the chosen native factory consistently for measurement
and rendering. MDC owns unspecified metrics and native interaction. The existing
intrinsic service/cache, codec, shared button factory and retained updater remain
responsible; no new coordination abstraction is proposed.

Hardcoding 20/8, retaining the Dart scaled-gap formula, using zero for both absence
and explicit zero, overloading typography fields, copying stale theme defaults,
or changing v13 without negotiation are rejected. Measurement-only omission would
leave mounted controls inconsistent; a mounted-only correction would leave fitting
and cache identity wrong. This small independent capability and versioned exchange
are needed together.

Implementation validation includes independent wire goldens and malformed/sentinel/
capability/context/atomic tests; cache hits, misses and batch deduplication; Dart
intent tests for all existing constructor/content paths; and MDC comparisons for
size/gap/fitting. The implementation exercises default → explicit size → clear,
partial typography, Icon.applyTextScaling, light → dark → light, standalone and
both AppBar slots, pressed/disabled states, native identity and current callbacks.
Fresh final v14+v13 generated-project input passes on the API 37 Fold emulator:
three retained controls, three theme phases and 117 current callback increments.
Thirty independent native size/gap/fitting comparisons cover five component
profiles, two themes and text scales 1/1.5/2. Full affected Dart suites and 257
Android host units pass. [Results and bounded visual evidence](../tasks/stage_3_appbar_evidence/expressive_foundation_2026-10-26/button-native-icon-metrics.md)
record remaining platform/accessibility limits; this does not complete the migration.

Flutter API verified: reuse the complete pinned Flutter **3.47.2** inventories for
TextButton, IconButton, ButtonStyle and Icon. No parameter is added or removed.
Native-owned unspecified hosted metrics intentionally differ from Flutter's
framework-selected tokens; explicit precedence/scaling stay as documented. This
is not complete Flutter compatibility or Phase 15 completion.

### Platform-specific component styles (2026-12-03)

For the Material label-button families and IconButton, a local or component
`ios` declaration selects UIKit styling. An `android` declaration takes
ButtonStyle and selects Material styling on Android. Resolve local fields before
component fields within the selected branch. Selecting either branch on its
platform excludes all legacy `style` fields there, including measurement
inputs. With neither declaration for the active platform, retain legacy
resolution. A missing UIKit content inset leaves UIButton.Configuration's
preset insets intact. ADR-0042's Android shape contract still applies.

Standalone IOSButtonStyle may specify visualSize and minimumTapTargetSize in
logical points. The configured-button layout constrains the visual rectangle
to the parent, then centers it within the constrained interaction allocation.
UIKit owns the single button and hit testing. Use the existing visual inset
properties. Omitting both sizes preserves the existing fit. Android uses its own style.

## 2026-12-12 amendment — remove the generic Button widget

The owner explicitly withdrew the Natively-specific `Button(label:, onPressed:)`
API. Remove it from both Dart entry points and retire its unconfigured
finite-tight and AppBar projection branches. Use the existing configured
label controls with a Text child, including FilledButton for the starter and
TextButton for text actions in AppBar. This is a breaking removal without a
compatibility alias. No Flutter 3.47.2 constructor is being withdrawn.
Keep native control types and wire decoding intact for existing clients.
Tests of raw fixed-size mutation and event delivery can exercise NativeControl
directly without exposing an application widget.
