# Stage 2 — Button content projection and native fitting design

**Status: READY FOR OWNER ARCHITECTURAL REVIEW.** Design proposal only; no
architecture, measurement ABI, public API or implementation approval is implied.

The historical candidate below was subsequently approved as decisions A–F in
[Accepted ADR-0037](../adr/0037-button-content-projection-and-native-fitting.md)
by the project owner on 2026-10-11, with separate bounded implementation approval.
The original investigation status and findings below remain historical evidence;
implementation initially stopped at the G4 UIKit fitting gate. The owner-approved
narrow amendment and subsequent G1–G7 completion are recorded in the
[implementation record](stage_2_text_button_implementation.md). That first
experimental admission does not broaden this historical design's scope.

The coordinated continuation separately accepts H1/H2 and approves H3 in
[ADR-0037 H](../adr/0037-button-content-projection-and-native-fitting.md#h-expanded-button-contract--partially-accepted).
That later implementation and its open expanded verification gates are recorded
in the implementation record. H4 remains Proposed; this historical design and
its original status are preserved.

This advances the two blockers in the [TextButton ownership preflight](stage_2_text_button_widget_child_ownership_preimplementation.md).
That record remains BLOCKED and unchanged. Its alternative of splitting every
Text Element from its physical adapter is not selected here. Recommend a
parent-selected, immutable projection role for a direct Text child, together
with a typed configured-button fitting operation in the existing measurement
service. General Widget composition remains **BLOCKED** on a separate native
content-hosting/interaction contract.

`Repository` below means inspected current source; `Platform` means linked public
documentation or pinned open-source declarations; `Proposal` describes work that
has not been implemented or tested. Readiness means the proposed source mapping
is reviewable, not that native fitting or a TextButton has passed acceptance.

## 1. Baseline, authority and scope

Repository inspected on `phase/15-theme-adaptive-design`, HEAD
`45fa4eacf67573f661aa5d9ef2ece5edefb2ffae`, with an empty index. The completed
generic Button checkpoints are:

- `29e409e1b615861bd1338130a4b3e582db353611`: label API and native disabled state.
- `45fa4eacf67573f661aa5d9ef2ece5edefb2ffae`: accepted contracts and evidence.

The generic Button is still the only admitted button API and remains temporary.
Its implementation and passing evidence are unchanged. AppBar remains a separate
blocked investigation. ADR-0036 remains Proposed/BLOCKED. No numbered Phase 15
subphase is created. Pending navigation/signup work, motion evidence, AppBar
investigations and all Phase 15A–15E evidence are preserved.

The required AGENTS reading order, domain specifications and applicable accepted
ADRs were reviewed. In particular, [ADR-0001](../adr/0001-layout-in-dart-no-yoga.md),
[ADR-0003](../adr/0003-single-mutation-pipeline.md),
[ADR-0012](../adr/0012-native-text-measurement-and-styling.md),
[NODE_MODEL](../NODE_MODEL.md), [RECONCILIATION](../RECONCILIATION.md),
[RUNTIME_LIFECYCLE](../RUNTIME_LIFECYCLE.md) and
[API_FIDELITY](../API_FIDELITY.md) constrain this proposal. The exact filenames of
the remaining relevant ADRs are listed in the implementation mapping below.

Documentation verification: all 43 relative source/document links resolve;
tracked and new-file whitespace checks pass. All 1,892 protected entry-file
SHA-256 hashes match, HEAD/branch/index are unchanged, and this record is the
only added path. No acceptance programme, native probe or implementation was
run; no existing record or evidence was edited and nothing was staged.

Reuse the pinned **Flutter 3.47.2 / Dart 3.13.2** constructor/property inventory in
the [button family investigation](stage_2_button_variants_appbar_dependency_review.md)
and [TextButton preflight](stage_2_text_button_widget_child_ownership_preimplementation.md).
Do not reinterpret missing Flutter parameters as unsupported. The intended
future family remains TextButton, FilledButton, OutlinedButton, ElevatedButton
and IconButton, including their relevant named variants; no CupertinoButton or
second public button family is proposed.

## 2. Existing owners and exact missing capabilities

| Repository boundary | Current behaviour; proposed extension |
|---|---|
| [Widget.createElement / Element.inflateWidget, updateChild, updateChildren](../../packages/natively_framework/lib/src/element.dart) and [Widget](../../packages/natively_framework/lib/src/widget.dart) | Normal factory, mount, keyed compatibility, replacement and failed-mount cleanup. `inflateWidget` is virtual and can be specialised by the immediate parent before any native registration. No framework-wide projection dispatcher is needed. |
| [NativeControl, NativeControlElement, NativeHostElement](../../packages/natively_widgets/lib/src/native_control.dart) | Native controls create a layout node and register one ID before mounting their child. `update` currently computes new properties **before** `updateChild`; this is insufficient for projected content. Add a scoped child-first adapter hook, with current ordering retained by default. |
| [Text](../../packages/natively_widgets/lib/src/text.dart), [TextStyle](../../packages/natively_widgets/lib/src/text_style.dart) | Text normally creates a physical UILabel/TextView and an intrinsic layout leaf. `computeProperties` resolves local MediaQuery scale, Directionality, font metrics, explicit colour and semantics. There is no configuration-only Text Element today. |
| [LayoutElement](../../packages/natively_widgets/lib/src/layout_element.dart), [LayoutOwner](../../packages/natively_layout/lib/src/layout_owner.dart) | Widgets adapter attaches layout-bearing descendants; Dart owns constraints, size and positions. A projected Text must never attach a label layout node. A configured-button intrinsic leaf is missing. |
| [InheritedElement](../../packages/natively_framework/lib/src/inherited_element.dart), [MediaQuery](../../packages/natively_widgets/lib/src/media_query.dart), [Theme](../../packages/natively_widgets/lib/src/native_theme.dart) | Real Element subscriptions and aspect invalidation already exist. Use local scale/direction on the child and brightness on the button; no new dependency graph. Text does not implicitly read Theme or DefaultTextStyle. |
| [NativeControlRootElement](../../packages/natively_widgets/lib/src/native_control.dart) | `_controls`, `_properties`, `_frames`, `_events`, `_node`, `materialise` and incremental materialisation own registration and desired native state. They already represent one physical button under virtual Widget ancestors. |
| [MeasurementRequest / IntrinsicMeasurementService](../../packages/natively_layout/lib/src/intrinsic_measurement.dart), [MeasurementCache / CachedIntrinsicMeasurementService](../../packages/natively_layout/lib/src/measurement_cache.dart) | Synchronous, cache-first text sizing; text keys intentionally omit maxHeight. Add a separately typed two-axis button request and a shared bounded cache, not text-field tricks or another service. |
| [FfiMeasurementService](../../packages/natively/lib/src/ffi_measurement_service.dart), [FfiMeasurementTransport](../../packages/natively_ffi/lib/src/transport/ffi_measurement_transport.dart), [measurement_protocol](../../packages/natively_ffi/lib/src/wire/measurement_protocol.dart) | Actual protocol is NATM/NATR **v2**, with legacy v1 on both hosts. It has text/spans but no native button kind, resource context or fitting query. |
| [ProductionDirtyQueue](../../packages/natively_engine/lib/src/dirty_queue.dart), [NativelyEngine.flush](../../packages/natively_engine/lib/src/engine.dart) | Existing transaction budget, rebuild drain, layout completion, materialisation and single commit. No engine scheduling extension is proposed. |
| [NativeNode](../../packages/natively_native_model/lib/src/node.dart), [NativeDiffer](../../packages/natively_engine/lib/src/diff.dart) | Desired type/property/frame/event values become ordinary canonical mutations; compatible button ID retained. No projected-child mutation operation is needed. |
| [iOS host](../../native/ios/Sources/NativelyIos/NativelyIosHost.swift), [Android host](../../native/android/src/main/kotlin/com/natively/android/NativelyAndroidHost.kt) | Validators/factories currently admit the generic button and physical text separately. Admit one new TextButton type and its typed properties; preserve generic Button behaviour and reject physical children of the new native leaf. |
| [bootstrap environment delivery](../../packages/natively/lib/src/bootstrap.dart) and both hosts' `updateEnvironment` | Native and Dart deduplicate equal environment packets. Locale/resource changes are not sufficient cache identity today. Extend this existing delivery owner narrowly as specified in §6; do not add an environment channel. |

Existing abstractions inspected: the owners above, existing lazy-child layout and
ADR-0035 dependency completion, navigation activity/native leases, native text
style resolvers, property validators, pooling and event dispatch.

Reason new types are necessary: a private projected Text Element needs a logical
lifecycle without a physical leaf; a typed configured-button request and leaf
need actual native-control fitting rather than text-only sizing. None introduces
a universal content adapter, native registry, renderer or scheduler.

## 3. Parent-selected Text projection and identity

**Proposal:** `TextButton` uses a private `_TextButtonElement extends
NativeControlElement`. Its `inflateWidget` override recognises only its direct
plain Text child slot (concrete `runtimeType == Text`, no rich span), validates
the admitted subset, constructs a private
`_ProjectedTextElement extends Element` holding that **actual Text widget**, and
mounts it with the same failed-active-child cleanup as `Element.inflateWidget`.
No proxy Text widget, cached Widget-to-properties traversal or unmounted label
configuration stands in for the child.

The projected role and owning button are final constructor inputs. The role
cannot change during compatible updates. Ordinary `Text.createElement` remains
the existing inherited `NativeControl.createElement` path; standalone Text is
not rewritten into a generic projection/adaptation architecture. The exception
to the normal child factory is explicit and local to this button's direct slot.
Do not call `Text.createElement` and then undo registration.

```text
Logical tree                     Physical native tree
TextButton Element [button key]   registered UIButton / MaterialButton [one ID]
└─ projected Text Element         └─ platform-owned title representation
   [Text key, inherited deps]        [no Natively ID or frame]
```

The projected Element is neither NativeHostElement nor LayoutElement. It owns
no LayoutNode, NativeNodeId, event registration or transport state. The button
owns its native ID and a configured-button intrinsic leaf. Its single physical
node receives title/style/semantics and SET_FRAME. Native internal title views
are UIKit/MaterialButton implementation details, never registered or inspected
to synthesise another Natively frame.

`updateChild` preserves the Text Element when runtime type/key are compatible;
equal or const widgets can skip configuration updates but not their ordinary
inherited notifications. Different Text keys unmount/mount logical children
without recreating the compatible button. No State is introduced into Text;
compatible ancestor State remains intact. No cross-parent/global-key migration
between standalone and projected roles is promised. Reusing a local key in a
different parent does not preserve a native UILabel/TextView.

NODE_MODEL's non-one-to-one relationship permits a logical Element without a
physical view. Its Text/native-leaf examples and Text's documented physical
contract still require an **owner-approved role clarification**. Preserving the
projected Text Element is not a promise of distinct native title-view identity.

### Publication lifecycle

- **Mount:** base Element mount establishes parent, slot and inherited ancestry.
  Resolve supported Text fields in that Element's BuildContext, then publish an
  immutable resolved record to its already-mounted owning button.
- **Compatible update:** replace `element.widget` first. Mark configuration work
  dirty before resolving; resolve/publish synchronously in this adapter update,
  clear dirty only on success. Mount, update and inherited rebuild share one
  private `resolveAndPublish` configuration routine. Do not recursively call
  `rebuild` or flush a queue.
- **Inherited rebuild:** `performRebuild` resolves current local scale/direction
  before clearing dirty. Standard inherited subscriptions deliver const updates.
- **Publication:** accept only the active source whose parent is the owning
  button and whose current widget is the button's current child. Keep source
  identity with the record. Coalesce equality; property-only differences mark
  `_properties`, metric differences update the button leaf and mark existing
  layout work. No native call or parent rebuild is performed by the sink.
- **Replacement/unmount:** detach the sink only if its source is this Element;
  normal deactivation unregisters inherited dependencies. A stale departing child
  cannot clear a replacement's publication. Button removal releases both roles.

Use `isActive`, not merely `mounted`, for publication admission. Source identity
may be established during mount before the parent's child field is assigned;
after `updateChild` returns, the adapter must verify that the returned child is
the published source before exposing final button properties or layout inputs.
There is no commit while this check or child work is outstanding.

## 4. Child-first ordering and standalone Text protection

**Proposal:** in `NativeControlElement.update`, extract the existing child-update
block into an internal method and add one internal overridable ordering hook,
`reconcileChildBeforeProperties`, default **false**, and a default-no-op internal
`completeChildConfiguration` hook. Only `_TextButtonElement` selects true and
implements completion. These are adapter extension points, not public Widget
members.

For the true branch: validate the candidate child before side effects; capture
last **validated** properties/callback-name snapshots; replace the button widget;
reconcile the child; call `completeChildConfiguration`; verify publication;
update the existing button leaf; compute final new properties; mark property/
event/geometry differences and record the validated comparison snapshots. Do not
derive old comparisons from a Widget left unresolved by a failed update. The
existing `_lastProperties` can store the property snapshot; callback-name
snapshotting is scoped to the true branch. The false branch retains today's
behaviour. Mount already mounts the child before `performRebuild`.

`completeChildConfiguration` checks the returned projected child and calls its
`resolveAndPublish` if it is dirty, including an unchanged const child skipped by
`updateChild`. This is finite resolution of the actual mounted Text's fields and
dependencies, not execution of an application build method or a queue drain.
Clear that child's dirty bit via its base `performRebuild` only after successful
publication. Its existing queued record is then skipped as clean by
ProductionDirtyQueue; no rescheduling loop or extra transaction is introduced.
Later notifications still mark it dirty normally. The button's own
`performRebuild` uses the same completion hook and resolves current appearance/
context before invoking the base adapter's property comparison/dirty completion.

The button Widget's `computeProperties(context)` reads the private mounted button
Element's validated record; no-context access fails rather than extracting an
unmounted Text. Its leaf is created at the existing pre-child mount point with
an explicit unresolved configuration state. Publication installs the typed
request inputs before first layout. Unresolved layout/materialisation throws;
there is no placeholder size/title or tight-constraint measurement bypass.

If child reconciliation throws after deactivating the previous child, clear the
private child handle if it is no longer active before rethrowing. This prevents
a repair from attempting a compatible update on an already-unmounted child.
An active failed child retains dirty configuration work for the existing retry.
Validate final source/readiness in button layout and properties access. Never
materialise the last good label with a new unresolved Widget configuration.

For inherited changes, the child publishes during the normal dirty drain or the
scoped parent-update completion above, before layout. If first mounted by
existing layout-time lazy-child work, initial
publication is synchronous and uses the existing bounded/scoped ADR-0035 path.
No layout-time projection rebuild phase is required.

The projection resolver reuses Text's existing public `computeProperties` and
TextStyle metrics, with typed validation of the admitted plain-text map. It
must not invent a second font algorithm. Current defaults remain 14 logical
units, normal weight/style, platform font family; effective size is base size
times the child's local text scale. Obtain the unscaled identity from the actual
`Text.style?.metricsIdentity ?? const TextMetricsIdentity()` and the scale from
that mounted Element's MediaQuery lookup; Text.computeProperties supplies the
resolved direction/appearance and already-scaled font value. Validate their
agreement, but never multiply that already-scaled property again. Convert Text's
alignment codes (left 0, right 1, centre 2) explicitly to the button schema
(left 1, right 2, centre 3); absent alignment is button code 0.
Button-native content alignment is centred
when Text.textAlign is absent; explicit start/end are resolved using direction.
This context-specific default alignment is a proposed compatibility deviation.

Standalone Text's factory, leaf measurement, native view/ID, keys, metrics,
rich-text path, semantics, colour invalidation and accepted reconciliation stay
unchanged. The hook defaults off and no global Text method/factory refactor is
needed. Do not repair unrelated standalone local/root measurement semantics in
this slice. Existing evidence remains valid; add focused adjacent standalone
regression cases for the new adapter branch only.

## 5. Typed measurement protocol proposal

**Current:** text NATM/NATR v2 uses a 16-byte header and 28-byte result record;
both hosts also decode v1. No button measurement exists.

**Proposal:** NATM/NATR **v3** admits separately tagged configured-button fitting
and measurement-context queries through the existing synchronous C entry point
`natively_{ios,android}_measure_text` and FfiMeasurementTransport. The historical
function name is retained for binary compatibility; text requests continue to
use their exact v2 encoder/decoder and response. v3 contains no re-encoded text
operation. This is a **measurement ABI extension**, distinct from mutation v5.

Add optional `uint32_t natively_{ios,android}_measurement_abi_version(void)` to
the existing bindings/headers/JNI bridge. Missing symbol means text-only v1/v2
capability, never guessed v3 support. A return of 3 admits this exact schema;
another value fails closed for buttons until explicitly supported. Do not infer
measurement capability from the mutation ABI version or attempt a live button
first. Legacy generic Button and text continue to work on older hosts.

### Exact v3 framing

All numeric fields are little endian; doubles are IEEE-754 float64. There is no
implicit alignment/padding. Header fields remain `magic:u32`, `version:u32=3`,
`count:u32`, `payloadByteLength:u32`; magic is NATM `0x4D54414E` or NATR
`0x5254414E`. Count must match the complete records and payload length exactly.

Each request record is `recordByteLength:u32` (including this field), `kind:u16`,
`flags:u16=0`, followed by its body. Response records are the same envelope plus
`status:i32`, followed by the kind-specific body on success only. Failed records
have length 12 and no body. Results preserve request order and kind. Unknown
kinds/flags, noncanonical lengths or trailing bytes fail; no best-effort skipping.

`string` below is `utf8ByteLength:u16` plus exactly that many valid UTF-8 bytes.
An empty optional family means platform default; text may be empty; locale and
resource identity must be nonempty. No NUL terminator. Strings longer than 65535
bytes fail before crossing. No arbitrary properties map is transported.

| Kind | Request body, in wire order | Successful response body, in wire order |
|---|---|---|
| `0`: configured-button measurement context | `family:u16=1`, `style:u16=1` | `platform:u32` (1 UIKit, 2 Android); `mappingVersion:u32=1`; `metricContextSerial:u64`; `density:f64`; `locale:string`; `resourceIdentity:string` |
| `1`: configured-button fitting | See fixed sequence below | `width:f64`, `height:f64`, `baselinePresent:u8=0`, seven reserved zero bytes, `baseline:f64=0`, `metricContextSerial:u64` |

Kind 0 batches must contain exactly one record. Nonempty kind 1 batches contain
only fitting records and may deduplicate independent equal misses. A zero-count
message has zero payload and returns a header-only response; the service's empty
batch normally returns in Dart without crossing. A successful fit
body is **40 bytes**, response record 52 bytes. Kind 0 response capacity is
bounded by `16 + 12 + 28 + 2*65535` bytes, including its two string prefixes.
Header/payload/count arithmetic must be checked for overflow before allocation.

Kind 1 body, exact ordered fields:

1. `family:u16=1` (TextButton); `style:u16=1` (native text style).
2. `mappingVersion:u32=1`; `metricContextSerial:u64` (nonzero, <= signed-int64 max).
3. `resourceIdentity:string`; `locale:string`; `density:f64` (>0, finite).
4. `title:string`; `fontFamily:string`; `baseFontSize:f64` (>0, finite).
5. `fontWeight:u16` (100..900, multiples of 100); `fontStyle:u8` (0 normal, 1 italic);
   `direction:u8` (0 RTL, 1 LTR).
6. `alignment:u8` (0 native centre default, 1 left, 2 right, 3 centre);
   `linePolicy:u8=0` (single line, trailing truncation); `reserved:u16=0`.
7. `textScale:f64` (>0, finite).
8. `minWidth:f64`, `maxWidth:f64`, `minHeight:f64`, `maxHeight:f64`.
   Minima are finite/nonnegative; maxima are finite >= their minima, or exactly
   `-1.0` for unbounded. NaN, other negatives and infinity on the wire fail.
9. `brightness:u8` (0 dark, 1 light); three reserved zero bytes.

The style enum selects platform-specific mapped native resources, not a Flutter
painting recipe. Other families/styles/content kinds are unassigned and rejected
until their own mappings/ABI admission. No fake font family, text sentinel or
reserved-field encoding is allowed for icons, spans or padding.

Response dimensions are logical units: UIKit points, Android measured pixels
divided by the context density. No button baseline is claimed. Any nonfinite or
negative dimension, invalid reserved field, wrong kind/count/version/context,
extra bytes, or invalid baseline combination rejects the **entire result batch**
before caching. Dart applies `constraints.constrain(result.size)` as final outer
authority, including subpixel Android rounding; native output is leaf fitting
information, never a replacement parent layout.

### Errors and buffers

Retain existing transport errors `-1` null pointer, `-2` invalid length, `-3`
magic, `-4` version, `-5` truncation, `-14` UI-thread violation, `-15` trailing
bytes, `-16` UTF-8 and `-19` host unavailable. Proposed **measurement-local**
record errors are `-101` unknown kind, `-102` unsupported family/style/mapping,
`-103` invalid input/constraint/flag, `-104` stale native measurement context,
`-105` native configuration/fitting failure, `-106` invalid native result and
`-107` insufficient response capacity. They do not extend mutation opcodes or
the mutation error enum implicitly.

Entry-point status reports malformed whole messages, thread/capacity failures;
valid record failures use the record status. Dart treats either as a failed
measurement and caches none of that batch. Out-length is initialised to zero,
written only for a complete response, checked against allocated capacity before
decoding. There is no guessed size, silent font substitute beyond the existing
documented resolver policy, asynchronous fallback or partially cached response.

## 6. Cache identity and native resource changes

**Proposal:** extend IntrinsicMeasurementService with typed `measureButton` /
`measureButtonBatch` operations and a platform-neutral immutable
`ConfiguredButtonMeasurementRequest`. Add immutable
`ConfiguredButtonMeasurementContext` for kind 0's exact result fields and an
internal `queryButtonContext(family, style)` on FfiMeasurementService, forwarding
to FfiMeasurementTransport. NativelySession invokes that query at the refresh
points below and passes its result to the existing root/adapter. Bootstrap
retains the existing locally constructed `ffiService`'s query method as an
optional private constructor callback on NativelySession alongside the initial
context. Context refresh bypasses MeasurementCache; leaves never call it. Missing
capability has no query callback and rejects new buttons explicitly. Existing
test-service overrides need a seeded context/query only for new button tests;
they are not made to invent a native configuration. There is no second context
service. Preserve existing text methods and exact
MeasurementRequest equality. Generalise MeasurementCache's internal key type
to a closed text/button identity with disjoint kind tags, sharing its existing
1000-entry LRU budget, counters, miss deduplication and session reset. Do not
install a parallel button cache/service.

Button metric identity includes kind, platform, mapping version, resource
identity/context serial, actual native density/locale, title, base font metrics,
scale, direction/alignment/line policy, style, and **all four** constraint bounds.
Unlike text keys, button height bounds participate. Native content insets and
minimums are represented by the selected resource profile and context serial;
no public padding/minimum override is admitted in the first slice.

Explicit foreground, semanticsLabel, callback identity and enabled/pressed/
focused state are excluded. For the first profile, these states and native
brightness/contrast must preserve font, content insets and minimums; native tests
must prove
that before treating them as render-only. Brightness is supplied to the factory
but excluded from the metric key only for this certified profile. Contrast uses
the platform defaults/fallbacks in §§7–8, without a synthetic contrast field.
A future profile whose appearance changes metrics must include the relevant
appearance input in its key. Do not generalise this exception to every style.

Current NATE has scale/density/appearance, but no locale or native-resource stamp.
Simply tagging a text request with `environmentVersion` or clearing on Widget
updates is insufficient. A cache hit cannot sample native configuration without
violating ADR-0012's zero-crossing rule.

The following **narrow existing-owner extension requires approval**:

1. Both measurement hosts maintain a UI-thread-owned metric context serial for
   this profile. It advances when native locale, density, relevant font/resource
   configuration or host generation changes. The resource identity names the
   platform/OS resource revision and native mapping, including pinned MDC 1.13.0
   on Android. Serial comparison uses an exact stored configuration record,
   not a probabilistic hash. Render-only colour changes do not advance it.
2. Query kind 0 once at application bootstrap after host readiness and on an
   existing `__natively_environment__` delivery, **before** Dart's equality early
   return. The service keeps that immutable context for requests/cache lookup.
   This is a context refresh, not a per-leaf or per-layout polling query.
3. Hosts' `updateEnvironment` deduplication compares both NATE and metric context.
   If context changed with identical NATE, deliver the same valid root packet
   through the existing event. Extend existing iOS environment observers for
   `NSLocale.currentLocaleDidChangeNotification` and existing Android root
   `NativelyViewGroup.onConfigurationChanged` for locale/resource changes.
   Sampling on foreground/root attachment also detects missed background changes.
   Do not change packet fields, create a new event/channel or observe geometry
   through a button-owned notification pipeline.
4. `NativelySession.updateEnvironment` processes the refreshed context
   before its existing MediaQuery equality return. Add an internal
   `NativeControlRootElement.updateMeasurementContext` using its existing
   `_controls` collection and a default-no-op native-host adapter hook. Only
   configured-button owners update the leaf context and property stamp, marking
   normal metric/property work. Equal MediaQuery does not rebuild unrelated
   inherited consumers; no extra subscription graph is created.
5. Request one existing runtime flush when this context changed even if media did
   not. Ordinary cache hits still perform **zero FFI calls**. Native fitting and
   mutation Phase A reject a stale context rather than committing old metrics.
   Do not swallow a valid context-refresh failure in bootstrap's current broad
   malformed-environment catch: keep the last committed state, report the error
   and prevent a configured-button transaction until context is refreshed.

Root NATE stays v3/192 bytes and route NATE v2/176 bytes. Local media overrides
still control scale/direction/appearance; pixel conversion uses the host's actual
density, not a synthetic local devicePixelRatio. Native locale in this first
slice is the current host locale, recorded for identity and checked in fitting;
no new public Text locale parameter is invented. Older hosts need no context
handshake unless the new button capability is admitted.

Hot restart clears cache/context with the existing session reset. Compatible hot
reload keeps Elements/views but re-resolves current content and validates mapping
capability. Loading a different native binary/resources requires restart; Dart
reload is not proof of Swift/Kotlin or resource migration.

Root propagation visits active configured-button adapters only. An already
frozen retiring navigation lease retains its committed configuration under
ADR-0025; do not remeasure it or reject an unrelated batch merely because its
snapshot contains an older context stamp. Phase A checks current stamps on new
or updated configured-button candidates. No second retirement/context lease is
introduced. Active covered pages refresh through their existing retained owners.

## 7. UIKit configuration, pure fitting and live parity

**Platform:** [UIButton.Configuration.plain](https://developer.apple.com/documentation/uikit/uibutton/configuration-swift.struct/plain())
is available from iOS 15 and supplies a native transparent-background style.
[titleTextAttributesTransformer](https://developer.apple.com/documentation/uikit/uibutton/configuration-swift.struct/titletextattributestransformer)
supports state-related title attributes; [titleLineBreakMode](https://developer.apple.com/documentation/uikit/uibutton/configuration-swift.struct/titlelinebreakmode)
distinguishes multiline wrapping from single-line modes. These declarations were
checked through Apple's documentation data. The package's iOS 16 floor and
Counter's existing iOS 15 deployment setting both admit configuration APIs;
neither floor is changed.

**Proposal:** a host-private native text-button configuration helper builds a
validated immutable descriptor from the shared resolved input. Both detached
measurement and live CREATE/SET_PROPERTY use that helper, existing
[NativelyTextStyleResolver](../../native/ios/Sources/NativelyIos/NativelyTextStyleResolver.swift),
and UIButton.Configuration.plain. Set title, effective font exactly once,
direction/content alignment and `.byTruncatingTail`; preserve configuration
content insets and native intrinsic minimums. Do not add a universal 44-point
button size or reuse the generic unconfigured UIButton's dimensions.

This new button explicitly consumes `Theme.brightnessOf` and applies
[overrideUserInterfaceStyle](https://developer.apple.com/documentation/uikit/uiview/overrideuserinterfacestyle)
(iOS 13+) to its own UIButton, light or dark, on both query and live paths.
No window/controller override is made. This proposed local consumer does not
change ThemeMode's accepted token-only/global-appearance contract or retheme
existing controls. Actual native contrast traits continue to govern UIKit's
dynamic foreground/state presentation. Synthetic MediaQuery.highContrast
overrides do not force a new native contrast palette in this slice; that
limitation is explicit, and no ignored button contrast property is admitted.
Do not replace native contrast behaviour with a Dart colour transform.

**Pure fitting proposal:** create one detached UIButton per unique cache miss,
configure the descriptor, and use public
[systemLayoutSizeFitting(_:withHorizontalFittingPriority:verticalFittingPriority:)](https://developer.apple.com/documentation/uikit/uiview/systemlayoutsizefitting(_:withhorizontalfittingpriority:verticalfittingpriority:)).
Use `UIView.layoutFittingCompressedSize` and fitting-size priorities, with
temporary required self-width/self-height inequalities for finite bounds and
equalities for tight bounds. Unbounded maxima add no upper constraint; do not
substitute a device width or large magic number. These constraints measure only
the detached native leaf, never Natively Row/Column/Stack or a live parent.
Deactivate temporary constraints and release the control after the synchronous
query, on success or failure. Normal configuration title layout determines
padding/minimum participation; independent native tests must verify this exact
algorithm rather than assume a configured button behaves like a UILabel.

Large text increases actual native font metrics and fitting size. Finite parent
constraints may truncate/clip its single-line title; Dart still sets the outer
rectangle. No promised minimum touch target can override restrictive parent
constraints. Multiline titles are deferred, not silently flattened.

For live updates, retain the UIButton and replace validated configuration using
the same helper. A native-local `configurationUpdateHandler`/system configuration
update preserves UIKit state feedback; it does not call Dart, reset highlighted
state on unrelated commits or drive a custom press animation. A font-only title
transformer preserves system-resolved foreground attributes. An explicit Text
colour applies to enabled title appearance; disabled appearance restores the
configuration's native foreground. This state policy is an intentional proposal
requiring approval, not Flutter's immutable foreground painting contract.

Expose one native accessibility button with current title or Text.semanticsLabel,
enabled trait/state and normal UIKit activation. No separate accessible label
view is introduced. Null-cleared colour/font-family/semantics overrides restore
the declared base configuration; handlers capture no Dart closure and are removed
when the button is retired/deleted. Do not access or position private title
subviews. Plain configuration does not imply Liquid Glass; independently selected
future genuine system glass styles require their own availability/mapping proof.

## 8. Android Material configuration, pure fitting and live parity

**Repository:** Material Components **1.13.0**, AppCompat 1.7.0, compile/target
SDK 36 and minSdk 24; the current Activity theme is not a compatible Material
theme. None is upgraded. The existing generic factory creates android.widget.Button
and removes padding; that factory is not reused for TextButton dimensions.

**Platform/pinned source:**
[MaterialButton 1.13.0](https://github.com/material-components/material-components-android/blob/1.13.0/lib/java/com/google/android/material/button/MaterialButton.java)
has native managed content/background and public icon/style update APIs.
[Widget.Material3.Button.TextButton resources](https://github.com/material-components/material-components-android/blob/1.13.0/lib/java/com/google/android/material/button/res/values/styles.xml)
select text appearance, insets and padding. Theme/style resources, rather than
invented Flutter padding constants, supply the native profile.

**Proposal:** create a local Configuration context using the selected brightness
and the host's locale/density, wrap it with a complete compatible
`Theme.Material3.DayNight.NoActionBar`, then construct
`MaterialButton(themedContext, null, androidx.appcompat.R.attr.borderlessButtonStyle)`.
The installed 1.13.0 AAR's `Base.V14.Theme.Material3.Light` and `.Dark` both map
that attribute to `Widget.Material3.Button.TextButton`. Validate that resolved
resource explicitly. The ordinary default `materialButtonStyle` selects a filled
button and must not be used here. No new XML overlay or global theme is needed.
The private resolver/factory is shared by pure fitting and live admission. Do
not replace the Activity theme, choose an Expressive resource, install dynamic
colour machinery or set a custom background drawable. Explicit Text metrics
replace only the font inputs; retain native resource padding/insets/minimums.

Use existing [NativelyTextStyleResolver](../../native/android/src/main/kotlin/com/natively/android/NativelyTextStyleResolver.kt).
Convert base font size times local textScale times actual native density to px
once; set TextView text size with COMPLEX_UNIT_PX. Never use scaledDensity/SP for
an already-scaled value. Keep single-line trailing ellipsis, disable all-caps
transformation for the literal Text title, apply native text/layout direction
and explicit alignment. Host locale is the same in query and live contexts.
The existing resolver uses exact numeric weights on API 28+; API 24–27 reduce
weights to normal/bold (bold at 700+) with italic preserved. Retain and document
that accepted fallback on both paths, including the existing family fallback;
do not claim nine distinct weights on older Android.

**Pure fitting proposal:** construct one detached MaterialButton for each unique
miss, apply the same descriptor and call public View.measure using
[MeasureSpec](https://developer.android.com/reference/android/view/View.MeasureSpec):
tight finite dimension -> EXACTLY; loose finite maximum -> AT_MOST; unbounded
maximum -> UNSPECIFIED. Convert finite bounds with checked ceiling arithmetic;
raise public minimumWidth/minimumHeight only to meet supplied minima, retaining
resource minimums when larger. Pixel-rounding excess of at most one pixel is
resolved by Dart's final constraint operation. Reject overflow beyond MeasureSpec
capacity instead of truncating bits. Read measuredWidth/Height, divide by density
and release the detached control/temporary context references. No listener,
registry ID, hierarchy attachment or Dart event exists for the query.

Retained light/dark updates **cannot** be achieved by retheming a ContextThemeWrapper
behind an existing MaterialButton. Phase A resolves a fresh local resource
descriptor/template when the appearance context changes. Apply its public text
ColorStateList, background/ripple tint, stroke, shape, insets/padding/minimums and
native animator resources to the retained button as applicable to this profile.
Use independent drawable/animator instances; do not share a template's mutable
drawable/target with a live control. Never overwrite MaterialButton's managed
background. Resource-derived metrics must agree with the queried profile.

An explicit Text foreground replaces enabled colours while the resource-derived
disabled entry remains native. Ripple, focus and pressed feedback remain native;
no Dart press handler paints a state. Tests must establish state-list and retained
theme-update behaviour, including clearing an override. No unsupported contrast
palette or universally native API-24 high-contrast mapping is claimed; use the
accepted environment availability/fallback contract and existing Material/native
resources. This profile does not invent contrast resources when the platform
theme lacks them, and a synthetic MediaQuery.highContrast override does not
recolour it. Native setting delivery remains available to application consumers.
These are explicit first-slice fallbacks, not a supplied button property that is
silently ignored. Unsupported OS settings remain documented fallbacks.

The native accessible object remains MaterialButton with one label/contentDescription
and disabled/activation state. `setOnClickListener` remains the normal onPressed
input owner; callback removal, coverage and retirement follow current host rules.
Do not recycle this type through the generic android Button pool. Initially
exclude TextButton from both hosts' generic pools; compatible updates still
retain its live object. Pool reuse may be admitted later with complete reset proof.

## 9. Shared resolved configuration and mutation admission

The immutable projected record contains title, base TextMetricsIdentity, local
scale, effective direction/alignment, optional colour and semanticsLabel. The
button combines it with native profile/context and aspect-specific Theme
brightness, producing **one immutable configuration**. Derive its metric request
and render-property map from this record, not independent font/default resolvers.
Base size times scale is applied once in the shared native resolver on both paths.

**Proposal:** admit NativeViewType `TextButton`, keeping generic `UIButton` type
unchanged. Existing CREATE_NODE string type and SET_PROPERTY typed values can
carry the following vocabulary; no mutation format/opcode change is needed:

| Proposed property | Value / contract |
|---|---|
| `title`, `semanticsLabel` | string; optional semantics null restores title |
| `buttonFamily`, `buttonStyle`, `buttonMappingVersion` | int; exactly 1 in this slice |
| `buttonMetricContext` | int; matching nonzero context serial |
| `buttonResourceIdentity`, `buttonLocale` | string; matches negotiated native context |
| `buttonDensity` | double; actual context density |
| `buttonFontSize`, `buttonTextScale` | double; unscaled base and explicit scale |
| `buttonFontWeight`, `buttonFontStyle` | int; validated exact enums/weight range |
| `buttonFontFamily` | optional string; null restores platform family |
| `textDirection`, `buttonAlignment`, `buttonLinePolicy` | int; exact values in §5 |
| `buttonBrightness` | int; effective Theme brightness, exact values in §5 |
| `textColor` | optional colour; null removes enabled foreground override |
| `enabled` | bool; `onPressed != null` |

SET_FRAME targets only the button. REGISTER_EVENT/UNREGISTER_EVENT target its
onPressed, ordinary child insertion attaches the button to its external native
container, and DELETE_NODE retires it. No physical Text child, placeholder node,
content INSERT_CHILD into a native button, fabricated label frame or discarded
SET_FRAME is allowed. Retain the native type for compatible family/style updates
only when a future admission proves compatibility; cross-family identity is not
promised simply because UIKit uses UIButton for several styles.

Both hosts must extend type factories, complete typed property validators,
null-clear/reset handling, leaf-child rejection, style application and cleanup.
Existing whole-batch Phase A must resolve the **final merged** configuration after
all property clears/sets, then validate context and resources before touching
live views. It must not configure a live control one partial property at a time.

For new controls, prepare the actual detached native candidate in Phase A after
validation and before any live batch application; Phase B adopts that object.
For retained controls, pre-resolve resource/font/configuration inputs without
mutating the existing view. A batch-local preparation map is discarded after
success/failure; it is not a second registry or new publication mechanism.

The existing mutation owner is sufficient. **New type/property admission and
measurement ABI approval are still required.** Preserve mutation ABI v5, root
NATE v3/192 and route NATE v2/176; do not describe the measurement ABI as unchanged.

## 10. One canonical transaction and failure limits

Ownership analysis:

- Dart owns Widget configuration, retained Element/State, dependencies, native
  metric request identity and the constrained/positioned outer rectangle.
- Natively owns the scoped projection sink, cache/transport, physical-node
  materialisation, canonical differ, validation and current navigation lifecycle.
- UIKit/Android own font shaping, configured-button intrinsic/internal content
  arrangement, native appearance, touch/focus/accessibility and native animation.
- Platform requirement: titles/images live inside genuine native controls and
  configured controls include native padding/minimums in fitting.
- Existing ownership is insufficient only at the two missing adapter/query
  contracts and native resource-cache delivery; existing engine/layout ownership
  and navigation must not change.

**Execution sequence:** prevalidate direct Text -> mount/update the real projected
Element and publish its final configuration -> complete existing dirty drain ->
fit/cache the configured button during existing leaf layout -> Dart constrain
and position -> materialise one native button node -> NativeDiffer -> whole-batch
native Phase A -> one Phase B application/commit -> advance committed snapshot
only on success. No post-frame correction, recursive flush, second scheduler,
extra layout pass or measurement-produced native mutation is permitted.

| Scenario | Rebuild/configuration; metrics; canonical native result |
|---|---|
| Initial mount | Child resolves before button layout/properties. One button CREATE, its frame/properties/event and external attachment; no label CREATE. |
| Label changes | Compatible Text Element replaces widget before publication. Query key/layout and title property change; same button ID/object, one commit. |
| Font size/weight/family/style changes | Publish metrics, update intrinsic leaf, query under current bounds and apply current font/title/frame as necessary in one batch. |
| Colour-only change | Publish render difference; same metric key/leaf geometry, zero fitting call, only required property update. |
| Const Text with local text-scale/direction change | Existing aspect dependency rebuilds the projected child; current scale/direction reaches both request and render input before layout. Unrelated media consumers are untouched. |
| Disable/re-enable | Retain title/metrics/view; enabled property and event set change. Native owns state feedback. Prove state-independent metrics for the selected profile. |
| Callback replacement | Same event-name set need not reregister. Existing root dispatch reads latest button Element callback; no old callback replay. |
| Child key replacement | Old logical child releases dependencies/sink; new logical child publishes. Compatible button retained; equal final payload need not create native mutations. |
| Unsupported child/newline/rich Text | Reject candidate before replacement/native work. No guessed title, ignored subtree or stale commit; report explicit UnsupportedError and permit repaired configuration retry. |
| Button removal | Post-order Text/button teardown; normal unregister/detach/delete and native configuration handler/resource cleanup. No title-view DELETE. |
| Page coverage/retirement | Existing NavigationActivity/input/a11y gating and leases remain authoritative. Retiring physical button freezes with its accepted snapshot until native release; no separate projection lease/session. |
| Hot reload/restart | Compatible reassembly retains Element/State/button and re-resolves content; restart resets Dart/native host/cache/context. Introducing the new role into an already running old implementation requires the declared restart boundary. |

Validation/resolution/measurement failure throws before materialisation/commit;
the old **committed** native tree remains visible. New desired Dart configuration
may be dirty/partially reconciled, as in current failure handling; do not promise
rollback of State or Element.widget. Keep source readiness false and work dirty
until corrected. Native validation failure changes no live view, and the engine
retains its last committed snapshot for retry. A stale context must trigger a
refresh through the existing environment owner before retry, not an automatic
query/commit loop. Never cache failures or manufacture a fallback measurement.

There is **no general native Phase B rollback** today. Preparing resource/config
failures in Phase A covers this slice's expected failures, not OOM, an unexpected
platform exception or arbitrary failure after live mutation begins. Such a failure
is a host fault; stop acceptance and report it. Do not claim an atomic restoration
guarantee or add a rollback state machine without separate architectural approval.

## 11. Forward compatibility without a false Widget guarantee

| Content | Proposed first slice? | Future strategy, native support and ownership boundary |
|---|---|---|
| Direct plain Text | Yes, proposed single-line subset | Real projected Text Element -> native title. Normal key/dependency lifecycle; one physical button. |
| Text.rich | No | Same fixed title-projection role can publish attributed runs using existing FlattenedText/NativeAttributedText ownership. UIKit attributedTitle supports spans; Android Spannable title support requires exact shaping/a11y/state-colour parity. Admit a new typed fitting kind for runs; cannot reuse text-only span geometry as whole-button fitting. No label view needed for the mapped subset; interactive/unsupported spans remain rejected. |
| Icon | No | Native-configurable image projection is possible using UIButton.Configuration.image and MaterialButton.setIcon. A real Icon Element/resource owner is missing today. Approve resource identity/load/release, tint/a11y semantics and image size in typed measurement before admission; no private subview access or Flutter glyph-copy assumption. |
| Native icon + label / `.icon` variants | No | Dedicated private composition Widgets can mount separate logical label/icon roles; the owner combines title/image, image placement and padding through public native APIs. Preserve their keys/dependencies; outer button fitting includes both. Named variants need their own pinned API audit and image/resource measurement schema. No implicit admission of an arbitrary Row. |
| Row/Column | **BLOCKED** | These are real Dart layout subtrees. Native UIButton/MaterialButton title/image APIs cannot represent arbitrary child positioning, multiple controls, State or independent native frames. A separate physical child-host/interaction/a11y contract is required; ordinary title projection is not a flattening algorithm. |
| StatefulWidget wrapper returning native-configurable content | Deferred | A later scoped component strategy could reconcile the genuine wrapper/State through normal `updateChild`, then select a projected terminal Text/Icon before registration. It needs explicit layout-producing descendant rejection, role-change/cleanup and State tests. First slice rejects wrappers before mounting; it does not execute build methods to inspect content. |
| Arbitrary custom composed content | **BLOCKED** | Requires retained component/layout subtree plus physical content roots. Candidate smallest alternative is a native control-owned content host: UIKit UIControl/container and Android clickable native container with native feedback/accessibility, hosting Dart-positioned registered child views. Neither is ordinary configured UIButton/MaterialButton title content, and Android MaterialButton is not a ViewGroup. Approve semantic/control identity, nested interactions, focus/a11y, clipping, measurement and native appearance limits independently. No custom renderer is approved. |

Multiple scoped internal strategies behind the **same public family** are credible;
they are not implemented by this proposal. Projection role remains fixed for an
Element lifetime. A future strategy change may replace the child role while
retaining wrapper State only if its reconciliation contract proves that mapping.
Physical button continuity across title projection and a different native content
host is not promised. Public type `Widget` alone never establishes support for
every subtree. No universal adapter, recursive Widget flattening or generic
press-state renderer is introduced to erase the blocked composition boundary.

## 12. Rejected alternatives

- **Split all Text Elements from their native adapters now:** larger compatibility
  surface than the virtual immediate-parent inflation seam; unnecessary for direct
  Text and not sufficient to solve arbitrary composition.
- **Read Text fields without mounting it:** loses logical keys/dependencies and
  const inherited updates; public Widget child becomes a disguised label string.
- **Mount a label then hide/delete/discard its frame:** creates invalid physical
  ownership and ghost nodes. Native title representation has no Natively ID.
- **Provisional old-child properties followed by a second commit:** introduces
  stale geometry/content. Child-first adapter ordering resolves it before layout.
- **Text measurement plus guessed padding or universal size:** does not measure
  configured native button minima/resources. Native fitting owns those metrics.
- **Per-layout context polling or button-owned notifications:** violates cache-hit
  zero-crossing behaviour or adds an environment owner. Use scoped refresh through
  the existing bootstrap/host delivery path, subject to approval.
- **A Flutter Material renderer, custom title subview layout or new press scheduler:**
  changes platform ownership and does not establish native API compatibility.
- **Immediate arbitrary child container support:** combines a second interaction
  boundary with title projection and fitting. Keep the distinct contract blocked.

## 13. Exact proposed implementation mapping after approval

| Existing file/owner | Bounded future change |
|---|---|
| `packages/natively_widgets/lib/src/native_control.dart` | Child-first/completion hooks, validated comparison snapshots, update helper and failed-replacement handle cleanup; existing-root measurement-context propagation/default adapter hook. No global factory or native registry replacement. |
| Proposed `packages/natively_widgets/lib/src/text_button.dart` | Public subset, private button/projected Text Elements, typed configuration resolution/publication; private Widget classes for any extracted composition, never Widget-returning helpers. |
| `packages/natively_layout/lib/src/intrinsic_measurement.dart`, `measurement_cache.dart` | Separately typed button/context contracts and shared cache operations; preserve text API/equality. |
| Proposed `packages/natively_layout/lib/src/configured_button_layout_node.dart` | Native intrinsic information only; service requests and Dart outer constraint/geometry ownership, no native/platform imports. |
| `packages/natively/lib/src/ffi_measurement_service.dart`, `bootstrap.dart` | Translate typed requests/context, bootstrap negotiation and existing environment refresh ordering/failure handling. |
| `packages/natively_ffi/lib/src/wire/measurement_protocol.dart`, `measurement_encoder.dart`, `measurement_decoder.dart`, `transport/ffi_measurement_transport.dart`, `transport/bindings.dart` | Exact v3 typed framing/capability; legacy text path unchanged. No mutation codec change. |
| `native/ios/Sources/NativelyIos/NativelyMeasurementHost.swift`, `NativelyIosHost.swift`, `native/ios/include/natively_ios.h` | Shared configuration helper, pure fitting/context/capability, type/property Phase A preparation, retained apply/cleanup and existing environment dedup/observer extension. UIKit unavailable -> button capability fails; existing CoreText text path remains. |
| `native/android/src/main/kotlin/com/natively/android/NativelyMeasurementHost.kt`, `NativelyAndroidHost.kt`, `NativelyAndroidBridge.kt`, `NativelyViewGroup.kt`, `native/android/src/main/cpp/natively_android_jni.cpp`, `native/android/include/natively_android.h` | Shared Material configuration/fitting, context/capability dispatch, root configuration notification, validators/preparation/retained apply. No Activity theme, SDK/dependency or managed-background change. |
| `packages/natively_native_model`, `natively_engine`, framework Element/InheritedElement | Reuse unchanged model/differ/transaction/identity owners. No engine/layout scheduling modification proposed. |

Proposed helper/leaf filenames are not existing implementations. New native
configuration helpers belong to the existing hosts/measurement modules and may
be shared files there; no new package/service is justified.

Relevant accepted ADR review also covered
[0007](../adr/0007-native-animation-execution.md),
[0014](../adr/0014-stack-layout-and-parent-data.md),
[0016](../adr/0016-environment-viewport-insets-and-directionality.md),
[0017](../adr/0017-native-backed-scrolling.md),
[0023](../adr/0023-native-navigation-and-routing.md),
[0024](../adr/0024-ios-no-chrome-interactive-page-pop.md),
[0025](../adr/0025-scoped-navigator-retirement.md) and
[0035](../adr/0035-layout-local-descendant-configuration.md).
Do not change these ownership boundaries implicitly. After owner selection,
draft the narrowly scoped role/measurement/delivery ADR and obtain acceptance
before production; no ADR is created or accepted by this task.

## 14. Finite proof plan and stopping conditions

All cases below are **required future tests**, not claimed passes. Add to existing
test layers; do not rerun Phase 15A–15E or the full generic Button programme.

| Layer / finite cases | Independent evidence and stop condition |
|---|---|
| Widgets adapter tests | One mounted projection fixture covers initial mount, keyed same/replaced child, equal/const scale/direction notification (also pending during parent update), unrelated inherited aspect, colour vs font/label invalidation, detach and unsupported replacement/repair. Inspect real Element identities and exactly one button/no label NativeNode; compare full/incremental snapshots. Prove failed candidates cannot corrupt cached old property/event comparisons. Stop on unresolved child or stale publication. |
| Layout/engine integration tests | Independent recording service returns specified intrinsic values under loose/tight/unbounded width **and height**, with frame expectations calculated separately. Cover missing/failing measurement and repaired retry; cache-hit no crossing; exactly one successful commit and no commit on failure. Verify parent State/keys and adjacent standalone Text native ID. No second flush/layout mechanism. |
| Measurement wire/service tests | Fixed manually specified bytes for both kinds, zero/one/multiple records, v1/v2 preservation, missing/wrong capability, kind/flags/UTF-8/length/status/context errors, capacity/overflow and invalid sizes. Button keys vary platform/profile/native resource, locale/density, each font field/scale and each bound; colour/semantics/callback/enabled preserve metrics. Failed batches cache no entries. |
| Native measurement/host tests, each platform | Actual detached configured control and separately built live control use equivalent native fonts/resource insets/minimums. Measure independently through public APIs under a small loose/tight/unbounded fixture set; record point/pixel conversion. Check no registry/listener/event/hierarchy side effects, cleanup on failure, stale context rejection and whole-batch Phase A failure preserving live content. |
| Native retained-state tests, each platform | Real enabled/disabled/focused/pressed feedback and accessible single button; explicit foreground/clear, larger font, appearance refresh and control object identity. Prove first-profile state/appearance metric invariance before excluding it from cache identity; if contradicted, revise identity/mapping for review, not assertion weakening. |
| Existing environment/bootstrap tests | Same-NATE/new-context delivery reaches only configured-button metric/property work; equal context no work; real locale/configuration/foreground source uses the existing channel; failure stops configured-button commit; cache hit performs no query. Reset clears context/cache and observers. No packet-size or second-channel change. |
| Pinned Flutter conformance | Reuse full button inventory, add only the admitted direct Text child/key, callback/null-disabled and scale/style semantic fixtures. Record intentional native appearance/intrinsic-size deviations; Flutter pixel dimensions are not native size expectations. Audit all baseline members again before API admission. |
| Genuine public runtime, one shared Dart example / one flow per platform | After approval, add a small dedicated private-widget-class example through actual Natively runtime. Measured native taps increment current callback; replace label/font/colour, disable/tap/re-enable, larger local/system text scale, appearance change and open/cover/return/remove page. Capture one button ID/object, logical Text identity, actual fitted rectangle and one accessible action. No direct callback injection or native-only replacement fixture. Stop at the first real requirement failure. |

The native runtime flow uses one healthy existing iOS simulator and API 36 AVD,
not a versions × configurations campaign. Reuse accepted navigation/scroll/
keyboard behaviour when unchanged. Do not reopen API 37 ANR, Scaffold keyboard
motion, sheet overflow or AppBar acceptance. Add one post-admission compatible
reload and restart lifecycle check to the existing runtime layer, preserving
normal lifecycle evidence rather than rerunning older programmes.

Implementation sequence after all required approvals: (1) record accepted narrow
contracts; (2) typed codec/service/cache/context tests and host pure-query parity;
(3) private projection/child-first adapter tests and implementation; (4) host
type/property preparation and retained configuration; (5) genuine shared runtime
flow plus bounded conformance/lifecycle checks; (6) repeat complete API audit and
update supported surface only after passing evidence. Stop if any step needs a
new scheduler, native child host, mutation opcode or different interaction owner.

## 15. Proposed public subset and exact owner decisions

Illustrative proposed API, **not implemented/exported**:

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

First constructor proposal: `const TextButton({Key? key, required VoidCallback?
onPressed, required Widget child})`; retain the inherited `Widget? child` property
type, as in the pinned upstream inherited surface, with non-null construction
validated for this slice. Admit direct plain Text with current style
metrics/foreground, textDirection, supported textAlign values and semanticsLabel;
empty title is permitted. Rich text, line separators/newlines, wrappers, arbitrary
subtrees, Text subclasses with unapproved overrides, `.icon` and other named
variants fail explicitly in this first slice.
No `label` string convenience, new content-policy parameter or Cupertino API.
The full pinned constructor inventory remains classified in the earlier audit;
style/focus/hover/long-press/animation/state-controller and remaining members are
deferred/not admitted as recorded there, not silently accepted.

Intentional deviations requiring approval: limited Widget-child subset; native
single-line title/truncation and native centred default alignment; real native
appearance/content insets/minimums rather than Flutter Material painting; current
Text defaults rather than an invented Material TextTheme; enabled explicit
foreground with native disabled foreground; no distinct native title-view ID.
The new button consumes Theme brightness locally; it neither changes the global
system appearance nor adds a synthetic high-contrast palette. UIKit native
contrast and Android resource/availability fallbacks remain explicit.
Native-selected plain/TextButton style does not claim every button is glass or
that later Flutter variants already have equivalent platform behaviour.

**Owner decisions, all unresolved approval items:**

1. Approve parent-selected immutable projection, NODE_MODEL/Text role clarification
   and the scoped child-first/completion NativeControlElement adapter hooks, instead of
   refactoring every Text Element.
2. Approve NATM/NATR v3 schema, optional measurement-version export, typed service/
   cache extension and exact metric/native-resource context contract.
3. Approve context refresh via the existing environment delivery/deduplication
   owner, including same-packet notification and failure handling. NATE formats
   and existing navigation remain unchanged; zero-crossing cache hits remain.
4. Approve the bounded public TextButton subset, native type/property admission,
   UIKit plain/locally themed MDC TextButton mapping and listed deviations,
   including single-line limitation and foreground state policy.
5. Approve the Phase A preparation boundary and its explicit lack of general
   Phase B rollback, and require the finite proof plan before surface admission.

These are concrete architectural/public-semantic proposals, not accepted ADRs.
The two original missing mechanisms now have specified execution and wire
contracts suitable for owner review. General composed content remains BLOCKED
on native hosting/interaction/a11y and measurement admission; icons/rich content
remain deferred with explicit extension paths. The next step is owner architectural
selection followed by an approved narrow ADR and explicit implementation scope.
**Stop here; no production work is authorised by this design record.**
