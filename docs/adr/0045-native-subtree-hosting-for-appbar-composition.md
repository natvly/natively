# ADR-0045: Reusable native subtree hosting for AppBar composition

## Accepted supplementary host use — 7 November 2026

Owner-approved H reuses this retained passive leading host beside native back,
as specified in ADR-0041's supplementary-leading amendment. Existing native
offer/allocation callbacks and clipping remain authoritative; no fixed bar height
or suppression of accessibility scale is admitted. Chat may explicitly move its
complete contact row below the native bar when measured content cannot fit,
reserving ordinary body space. Selection must use real native intrinsic fitting
and available allocation, not estimated glyph widths. Native actions/back retain
their existing identities and interaction owners. This does not introduce a
general accessory host or change unrelated AppBar content contracts.

Status: **Accepted for implementation — scoped owner approval, 2026-11-03.**

Date: 2026-11-03

The owner explicitly approved the four decisions below on 2026-11-03: reusable
native-slot hosting and its independent capability/association/geometry/measurement
protocol; passive leading/compact titles and passive content in existing native
buttons; and native input/background feedback without synthesized foreground
fading or tint inheritance. Approval is limited to this slice and does not admit
unvalidated APIs or authorize unrelated architecture changes. Implementation and
acceptance evidence are recorded separately. Phase 15 remains open.

## Body extension — owner-approved E2, 4 November 2026

The owner explicitly approved ADR-0047 E1–E4, including E2's bounded extension
of this host to passive live body IconButton content. The [exact amendment](../tasks/app_bar_native_menu_2026-11-03/body-submenus-2026-11-04/proposed-amendment.md)
defines finite parent constraints, preferred-content measurement23 and subtree
capability2. Body outer frames remain Dart-parent owned; preferred extent must
not independently resize them. Existing AppBar offer/allocation and native
background/input ownership are unchanged. Implementation approval is separate
from runtime acceptance.

## Context and accepted decisions

The first acceptance slice is decorative/avatar leading, one actionable avatar
in leading/actions, and an avatar beside name/status in the compact title.
These are compositions, not a new avatar leaf. Existing `SizedBox`, `ClipOval`,
`DecoratedBox`/`DecorationImage`, `Center`, `Row`, `Column`, `Flexible` and `Text`
provide the content. There is no need for public `Avatar`/`CircleAvatar`.

Current AppBar projection cannot carry those descendants. ADR-0038's item is
frameless and has a private native control, not a structural child subtree.
ADR-0037's accepted native-title/image projection does not admit arbitrary button
content. ADR-0042's title/subtitle are native labels, not a custom title view.
Removing Dart validation would violate these accepted boundaries.

The owner approved these specific amendments together on 2026-11-03:

1. Associate an ordinary, separately laid-out native subtree root with a native
   slot. Native owns the outside slot; Dart owns all structure inside the root.
2. Add the independently negotiated sizing/association protocol below, through
   the existing mutation, measurement and event paths on both transports.
3. Admit passive compact title/leading composition and a single native-button
   action with passive composed `IconButton.icon`/`selectedIcon` content, under
   the restrictions below. Existing projected glyph/title paths stay unchanged.
4. For composed button content, accept native feedback on the backing control
   without promising UIKit title/image fading of the independently hosted
   descendants. No replacement fade, ripple, gesture recognizer or animation is
   authorized. This is an explicit compatibility decision, not an implementation
   detail. If this limitation is unacceptable, the interactive portion must not
   be implemented under this contract.

These amend only the specified portions of ADRs 0037, 0038, 0041 and 0042.
ADR-0044 search ownership/lifetime is unchanged.

## Current evidence, including superseded findings

Inspected baseline: `f759107` (2026-11-03). The initial composition assessment is
historical. The committed Android leading correction is retained: a native
horizontal chrome row contains the configured leading control followed by the
weighted retained MaterialToolbar. Do not move composed leading into Toolbar's
custom START children or demote it to its icon-only navigation slot. Preserve
the corrected shared detached/mounted fitting, pinned-row sizing, search ordering
and native Expressive overflow context. See the
[leading evidence](../tasks/stage_3_appbar_evidence/android_leading_2026-11-02/implementation-followup.md)
and [overflow evidence](../tasks/stage_3_appbar_evidence/android_leading_2026-11-02/overflow-followup.md).

ADR-0037 G-H4.0 already tested passive sibling and nested UIKit content: neither
inherited native title/image fade. The subsequent animation workaround was
stopped. This decision reuses that negative evidence; it does not restart the
stopped experiment or claim a different result. The approval admits the restricted passive-content mapping below; runtime acceptance remains separately scoped.

Primary native contracts provide the placement mechanisms:

- [UIKit titleView](https://developer.apple.com/documentation/uikit/uinavigationitem/titleview)
  replaces the compact title and can receive a narrower native allocation.
- [UIBarButtonItem customView](https://developer.apple.com/documentation/uikit/uibarbuttonitem/init(customview:))
  provides a native bar-item attachment point.
- [Android MenuItem action views](https://developer.android.com/reference/android/view/MenuItem#setActionView(android.view.View))
  replace the visible action representation; overflow needs separate semantics.
- [Toolbar.LayoutParams](https://developer.android.com/reference/androidx/appcompat/widget/Toolbar.LayoutParams)
  supplies native custom-child gravity and measurement.

These establish placement ownership. Fresh implementation and reference evidence is recorded in the [task report](../tasks/app_bar_avatar_2026-11-03/README.md). The existing independent platform evidence
answers the relevant ownership question; a broad framework survey is unnecessary.

## Existing abstractions inspected

| Responsibility | Existing owner and proposed reuse |
| --- | --- |
| Mount/update/keys/State | `Element.updateChild/updateChildren`, `_AppBarContentsElement`, `_ConfiguredButtonElement`; mount wrappers normally, never inspect their Widget configuration without mounting |
| Layout | `LayoutElement`/`LayoutNode`, existing constraints, flex/proxy nodes and native leaf measurement; one structural layout algorithm |
| Native root registration | `NativeHostElement.isPresentationRoot`, `NativeControlRootElement` presentation-layout attachment, one registry/snapshot/differ; reuse the detached-root mechanism used by `NativePresentationRoot` |
| Environment | Route `MediaQuery`/`Directionality` and existing inherited dependencies; preserve route media size, text scaling, brightness and locale |
| Native content | Existing Text, decoration/image and clipping nodes, image providers/loaders, native object identity and property clearing |
| Button | Existing configured native button factories, bounds/style resolver, native input and current event IDs; extend content sizing, not control-state ownership |
| Slot association | Existing AppBar leading item ID, action order/groups, UIKit item projection and Android `NativelyAppBar` chrome/Toolbar/actionView paths |
| Native fitting | Existing `NativeMeasurementService`, context/cache, static AppBar request and detached factories; add size descriptors rather than another fitter |
| Input | Native button events, host dispatcher and latest registered Dart callbacks; no second recognizer or onTap overlay |
| Teardown | Ordinary unmount, event unregister, canonical native diff and existing publication handling where required; native association cleared before root release |

Reason a new abstraction is necessary:

- No existing adapter connects a frameless native slot to an ordinary Dart-laid-out
  subtree. Introduce one **private** hosted-subtree adapter using those owners.
  It is independent of avatar content and reusable by later approved slot clients.
- Do not reuse navigation preparation, readiness, settlement, release commands or
  search-results disposal policy. `NativePresentationRoot` currently also installs
  a tight local environment; reuse its root plumbing, not that search-specific
  environment contract. No public host widget, package or renderer is introduced.

## Ownership analysis

- Dart owns: application composition, keys/State, inherited dependencies, internal
  constraints/layout and the preferred content extent.
- Natively owns: validating admissible descendants, associating registered roots,
  translating native offers/allocations, canonical publication and event routing.
- Native platform owns: bar/control appearance, outside placement, hit testing,
  control tracking/cancellation, overflow and search/navigation transitions.

Platform requirement being satisfied: native slots can allocate less than their
content's preferred size; custom native views do not run Dart structural layout.

Why existing ownership is insufficient: current projection removes structural
content before publication; its native item deliberately has no Dart frame.
Giving the item an ordinary structural frame would incorrectly transfer toolbar
placement to Dart. A separate content root preserves that boundary.

## Minimum hosting and sizing contract

Each host association identifies one ordinary native UIView/ViewGroup root. It
has a single Element owner and appears once in the canonical snapshot as an
existing presentation root, not also as an AppBar structural child. The native
slot wrapper is private platform implementation. No frame is sent to the
frameless item. Frames for the root and descendants are root-local Dart frames.
The adapter terminates the enclosing AppBar/button projection scope: Text and
decoration below it mount as ordinary native descendants, not projected labels.
It must not interpret their widgets through a second rendering path.

1. Native creates/retains the slot attachment and reports its finite content
   offer: maximum width/height in logical units, excluding native control insets.
   Width comes from the real containing bar, never device size. Height is the
   native compact content row, not the expanded header or aggregate safe area.
   Even an empty attachment obtains this offer from its containing native row;
   it must not infer the offer from its own initially zero-sized content view.
2. Before a positive offer, retain an empty reservation as existing native roots
   do. Do not fabricate geometry or mount application content against zero or
   infinite bounds. Use the ordinary event/flush path after native layout.
3. On a changed offer, composition, scale or metric context, the normal layout
   owner computes a preferred size under loose finite offer constraints. It
   publishes only that size to the native host. Component State is mounted once;
   a preferred/final layout pass must not create a second Element tree.
4. Native fitting uses the preferred extent plus native insets/minima and existing
   explicit bounds. UIKit/Toolbar decides the final outside allocation. Native
   reports its actual content rectangle. It never assigns descendant positions.
5. Dart lays out the same subtree under tight actual content bounds and publishes
   local descendant frames. Native clips to that rectangle immediately, including
   between the allocation notification and the following ordinary flush.

Keep preferred extent independent of the actual allocation: allocation-only
events relayout content, without replacing its preferred size with its clamped
size. This prevents size feedback oscillation without epochs, queues or a new
scheduler. Deduplicate identical native bounds using the existing event path.
Both layouts use the same existing LayoutNodes; materialise only final geometry.
An invalid/unsatisfiable constraint fails clearly; never substitute a fallback.

The inherited MediaQuery remains route media, as for ordinary toolbar children;
slot width is a layout constraint, not an invented screen size. Text uses native
leaf measurement at the inherited scale. Long-name fixtures use an explicit
flexible text region. Existing Text wraps and the finite host clips; this slice does not add ellipsis or maxLines. Scaling can clip content beyond
the finite compact row; it does not silently shrink fonts or expand native chrome.
Avatar size comes from application constraints, not a host hardcoded diameter.

When native hides a slot (overflow, active search, transition, no available width),
retain its mounted content and last valid layout. Disable native hit testing and
accessibility for the hidden toolbar representation. A hidden/zero allocation
is not a new valid layout environment or a disposal signal. When visible again,
native reports the current allocation. Explicit removal/replacement uses normal
reconciliation and unregisters events/resources; stale events cannot activate a
removed item. Compatible content/theme/image updates retain State and native IDs.
No identity guarantee is added for moving a subtree between different slots.

Fixed-size `DecorationImage` loads replace pixels through existing native loaders;
they do not change layout dimensions. Paint changes must not request fitting.
Changing application size/text invalidates existing geometry normally. Existing
image URI/current-node checks prevent late completion updating replaced content.
Use an initials/background child as the application's loading/error visual;
there is no existing public image loadingBuilder/errorBuilder or Dart image-load
callback to invent here. Test real completion, failure, replace and remove paths.

## Slot, interaction and availability matrix

The mappings below are implemented as **experimental**, with verified execution limited to the runtimes in the task report. Native OS behavior is separate from the new host-protocol capability. Older-runtime execution remains open.

The [29 November native-item correction](0038-adaptive-native-icons.md#owner-correction--native-ios-appbar-iconbutton-identity-2026-11-29)
requires an Icon terminal for an iOS AppBar IconButton. The historical
AppBar IconButton rows below describe evidence for the former live
configured-control path. The correction leaves distinct passive AppBar
slots, body IconButton content and Android unchanged. Toolbar artwork needs
its own decision before any passive image capture path is admitted.

| Composition | UIKit iOS 16+ | Android API 24+ (existing minimum) | First-slice boundary |
| --- | --- | --- | --- |
| Passive leading | Item customView containing hosted root | Same retained leading sibling in corrected native chrome row; generalize its Button-only attachment to View | No button, native background, action, focus stop or accessibility announcement is invented |
| Actionable leading | Existing configured native button plus passive content host, in customView | Same native leading sibling, containing existing configured button plus passive host | One native action/accessibility target; explicit leading still replaces back/up |
| Actionable trailing | Same native control host and existing item groups/menuRepresentation | Existing configured actionView and native IF_ROOM/menu | Require nonempty tooltip for current accessible/overflow name |
| Passive compact title | UINavigationItem.titleView | Toolbar native custom child | Standard title size only; native placement and finite clipping |
| Avatar beside native plain title in expanded bar | Leading avatar and existing native title/subtitle | Leading avatar and existing native title/subtitle, including native collapse | This is leading + plain title, not custom expanded-title composition |

No newly introduced API depends on iOS 26 or a new Android API. Use the existing
native button appearance fallback on iOS 16–25, and native Liquid Glass only where
already available. Existing optional iOS grouping/prominence limits remain.
Android uses the already pinned MDC/AppCompat stack and resource resolution,
including the corrected native Expressive popup theme. Do not add a dependency.
OS-side execution on older supported runtimes must be recorded before admission;
availability-branch unit tests alone are insufficient evidence. If such runtimes
are unavailable, leave verification open rather than admitting an unverified row.
The minimums above are the existing framework/native-stack minimums; this feature
does not raise them. There is no image/action-discarding no-op on older supported
OS versions: these hosting APIs exist there. Old-host protocol rejection is a
separate case requiring a matching host build.

Custom title replaces the plain projected title/subtitle. Reject a simultaneous
external `AppBar.subtitle`; put name/status Text inside the composition instead.
Removing the custom title clears titleView/custom child and restores the existing
native plain-label path and default styling. Android uses native custom-child
START/center-vertical gravity by default; explicit compact start/center uses
Toolbar.LayoutParams gravity. Clearing restores that native custom-view default.
This differs from the native TextView title's themed alignment. No arbitrary
offset or Dart centering allocator is added.

Reject a custom title with medium/large/title-collapse intent in this first slice.
Arbitrary expanded title, morphing, compact-to-large animation and simultaneous
custom compact/native expanded title need a later explicit API/mapping decision.
Leading/action avatars with ordinary native expanded/collapsed titles remain
validation targets. This restriction is not a claim of platform impossibility.

Search keeps its accepted mappings: UIKit's retired inline field stays retired;
managed search must not be replaced with a titleView search workaround. Android
automatic placement keeps the separate row. For integrated search, native owns
competition for compact title space, including hiding it. No essential action
may exist only inside title composition. Search activity does not dispose slot
State; search-results retention/release stays governed by ADR-0044 independently.

### Decorative versus interactive content

Passive leading is excluded from the accessibility tree. Passive title retains
its meaningful native text accessibility; initials duplicating the adjacent name
use existing Text semantics configuration in the fixture. No gesture detector is
added to decoration. Admit only passive native-backed descendants in this slice:
structural/decoration/text/icon leaves, not editors, nested buttons, scrollables,
platform views or native menus hidden inside a composed action.
On iOS 26+, passive leading suppresses the item's shared control background via
the public item API; on older iOS the container is transparent. It supplies no
menuRepresentation action. Native bar surface appearance remains unchanged.

An actionable avatar uses existing `IconButton(icon: composition, tooltip: ...,
onPressed: ...)`, including its existing constructors. Its native button alone
owns hit testing, focus, accessibility, enabled/selected state and cancellation.
The passive content layer never intercepts touches and is excluded from separate
button accessibility. The platform wrapper keeps the native control in front for
input and the content in front for drawing, using native hit testing, not another
tap listener. Button geometry includes existing native minima, padding/alignment
and explicit bounds; do not stretch the avatar image to the hit target.

On UIKit, use the existing configured UIButton with a passive sibling content
container. On Android, use a native ViewGroup containing the existing configured
Button/MaterialButton and that content container; MaterialButton is not turned
into a ViewGroup. Extend the shared factory's fit input with content extent and
obtain content placement from native allocation/alignment. UIKit's configured
button reserves the preferred extent with an empty native image; its public
imageView frame supplies the final rectangle, intersected with legitimate control
bounds. Nominal configuration insets are not the compressed content rectangle.
Android retains its existing native inset/alignment allocation.
Do not guess offsets from the final screenshot. Native controls retain background,
border, corner, native focus/pressed effects and their existing styling/clearing.
Explicit content styling belongs to ordinary descendants.
Nested Icon content requiring button-provided IconTheme size/tint is deferred to
the icon-inheritance subsystem: reject that composed configuration instead of
silently losing inheritance. Direct projected Icons and ordinary Icons in passive
leading/title keep their existing mapping. Image/initials compositions need no
new icon-inheritance API. This is a first-client limit, not an avatar type check.

**Approved feedback limitation:** passive content does not
inherit UIKit's native title/image fade, and is not promised native text/icon
state tint. Native foreground styles are not generalized into an inherited
arbitrary-widget styling system. For the new composed mode, explicit button
foreground/tint requests without a supported projection are rejected; callers
style Text/decoration themselves. This does not alter the existing projected
Icon path. No native title/image is captured into a bitmap of the subtree.

Null onPressed disables both visible button and overflow action. Callback
replacement uses current registration, with no second target on the item/wrapper.
Require a nonempty tooltip; never derive essential menu text from image pixels or
initials. `selectedIcon` uses ordinary retained subtree reconciliation. Changing
the same keyed class/content retains identity; incompatible replacement disposes
the replaced branch normally.

Overflow is semantic: current label, enabled/selected state and primary callback,
not the avatar pixels or arbitrary structural content. Reuse existing UIKit
menuRepresentation/Android menu dispatch and popup theme. A composed action with
onLongPress is rejected before publication because its essential second action
has no existing overflow representation. Do not apply this new restriction to
already admitted projected controls. Existing hover/focus behavior is native to
the visible representation; toolbar focus is not promised while it is overflowed.
Already-open menu refresh/removal must be verified for this slice; existing open
gaps cannot be relabelled as passes. If native snapshot menus need to close on
configuration change, use a documented native invalidation, not stale callbacks.

## Accepted versioned boundary

Do not change the mutation header from ABI 8 or introduce a new opcode. Add an
optional exact-version export `natively_<platform>_app_bar_subtree_abi_version()`
returning 1. Missing/unknown is unsupported host protocol; reject only requested
composed configurations before mutation. Existing noncomposed bars keep working.
The platform-neutral configuration/event model is shared across transports. Production FFI is verified; no executable Live Dev consumer is present. A future consumer must use this exact contract.

New scalar properties using existing typed SET_PROPERTY:

| Owner/property | Contract |
| --- | --- |
| AppBar `appBarTitleRoot` | Positive registered presentation-root ID or null to clear |
| AppBarIconButton `hostedSubtreeRoot` | Positive registered presentation-root ID or null; existing item remains frameless |
| AppBarIconButton `hostedSubtreeMode` | 0 passive leading, 1 configured button; null clears composed mode |
| Root `hostedPreferredWidth`, `hostedPreferredHeight` | Finite nonnegative logical content extents, bounded by current native offer |

Preserve `appBarLeadingId`, action order and existing button/style/event fields.
Validate final complete associations before effects: root exists, is marked as
presentation root, has one host, no cycles/duplicate/ordinary-parent attachment,
correct owning AppBar, passive descendants, compatible role/mode and dimensions.
Passive mode is leading-only; a raw decorative trailing subtree has no safe
overflow semantics in this slice. Title root is incompatible with projected
title/subtitle or nonstandard title size. Unknown properties/modes fail clearly.
Both preferred extents may be absent only for the initial empty reservation;
otherwise supply/clear the pair together. Clearing an association removes the
native attachment before its referenced root is deleted in the same validated
batch. Hidden native state alone must never clear the association.

Register `hostedBounds` on the associated root through the ordinary event path.
Its little-endian body is exactly 48 bytes: `u32 format=1`, `u32 flags` (bit 0
visible, all others zero), `u64 metricContextSerial`, then four `f64` values in
order: offerWidth, offerHeight, allocatedContentWidth, allocatedContentHeight.
Offer dimensions must be finite positive; allocations finite nonnegative and no
larger than the offer. Visible requires both allocations positive. The native
wrapper samples its real local content rectangle after layout, outside mutation
validation; no synchronous Dart build is called from native measure/layout.
Commit-generated events follow existing transaction-local event buffering.
Ignore events for an unregistered root or obsolete metric context. No pointer
survives callback return and no lifecycle acknowledgement/epoch is added.

Android detached whole-bar fitting uses NATM/NATR **v19**, static-AppBar
intrinsic capability **4** (retain v12–18 paths). Retain the exact v18 kind-3
prefix, then append `u32 extensionByteLength` followed by:
`u16 format=1`, `u16 count`, and count 20-byte descriptors:
`u8 role` (0 leading, 1 title, 2 action), `u8 mode` (0 passive, 1 button),
`u16 actionIndex` (zero for nonactions), `f64 preferredWidth`,
`f64 preferredHeight`. Extension length is exactly `4 + 20*count`, excluding its
own u32. Entries are role order then increasing actionIndex; duplicates reject.
Count cannot exceed the existing 4096 action bound plus leading/title. Existing
enclosing record/exchange bounds still win. No node IDs, callbacks or colors
enter measurement. The cache includes descriptor presence/mode, content extents,
native offer, scale/context and existing native button metric intent.

Composed-button descriptors identify the corresponding nested v14 configured
button record, with contentless icon projection; v19 explicitly admits that
otherwise-invalid empty projection only when exactly one matching descriptor
provides content size. Passive leading has no nested button; title has no plain
label/subtitle. A missing descriptor or unmatched nested record is invalid.
Use the same content-size/native-control fit adapter for detached and mounted
factories. Preserve the existing kind-3 response shape, echoing version 19.
Reject malformed lengths/enums, nonfinite/negative geometry, reserved fields,
invalid indices and trailing bytes atomically; no partial cache population.

UIKit outer chrome remains native-measured; no Android intrinsic protocol is
invented for iOS. Its configured content fitting extends the existing native
factory with the same preferred extent/native inset contract. Old OS with new
host is distinct from old host. Existing binary fixtures remain byte-identical.
Implementation must add exact byte fixtures and missing/unknown capability tests
before declaring this boundary usable.

## API fidelity and admission

The [complete API audit](../reports/appbar-avatar-api-audit-2026-11-03.md)
classifies AppBar's 34 pinned entries, four IconButton constructors' 26 entries,
styleFrom and relevant properties. No new public avatar/gesture/host widget,
convenience field or expandedTitle field is proposed. Existing primitive audits
remain scoped to their current admitted behavior.

The normative specifications and supported surface record only the implemented experimental mapping. The repeated audit and task report distinguish public semantics, native evidence and unavailable verification. Approval does not itself constitute runtime or visual acceptance.

## Validation and implementation sequence

The [task report and acceptance plan](../reports/appbar-avatar-hosting-gate-2026-11-03.md)
defines separate fixtures, independent references, protected registration and
required evidence. Implementation followed this order:

1. Capability/association/event/measurement byte and rejection tests; extend the
   existing root, request/cache, transport and native validation paths.
2. Generic passive root hosting and detached/mounted geometry tests, including
   offer versus allocation independence and hide/reveal without disposal.
3. Decorative leading and standard passive title; then configured button content
   with native input, accessibility and semantic overflow tests.
4. Application fixtures and native reference runs on both platforms; only then
   admit each verified combination. Keep unavailable runtime checks explicit.

Owning modules: `natively_widgets` composition/adapters; `natively_layout`
platform-neutral measurement values/cache; `natively_native_model` canonical
association validation vocabulary; existing `natively_ffi`/runtime adapter
transport; existing iOS/Android native hosts for attachment/fitting/input. Layout
does not import platform or transport APIs. No new navigation coordination.

## Alternatives and reversal conditions

- Avatar-only native type or rendered snapshot: rejected; duplicates primitives
  and bypasses State/native descendant identity.
- Just relax projection checks: rejected; leaves frame/size/overflow unowned.
- New Avatar/CircleAvatar or generic tap widget: unnecessary for these cases;
  existing IconButton can supply the single primary action after this amendment.
- Replace toolbar or emulate large-title transitions: rejected.
- Force nested controls into one overflow callback: rejected; loses actions.
- Reintroduce coordinated foreground fade: rejected; stopped work remains stopped.

If public native APIs cannot provide stable content rectangles or detached/live
fitting parity, stop and revise this proposal with narrow native evidence before
adding compensating machinery. If static composed foreground feedback is not
accepted, retain the projected-only interactive contract; do not quietly ship an
avatar-specific control. No broader AppBar composition completion follows from
avatar acceptance.

## Implementation status — 2026-11-03

The private reusable adapter, native slot wrappers, independent capability 1,
association properties, 48-byte event and Android v19 extension are implemented.
No public avatar or host widget was added. The committed Android leading row,
configured-button factories, normal Element reconciliation, layout nodes,
presentation roots, canonical mutation path and existing input dispatch are reused.

The [implementation report](../tasks/app_bar_avatar_2026-11-03/README.md) records
fresh tests, native references, application input and compact visual evidence.
The initial client remains experimental. Fresh follow-up verifies Android API 24,
actual native root/control identity across VM-service reload/restart on both
platforms, TalkBack traversal/activation/restoration and already-open overflow.
iOS 16–25 execution and full VoiceOver acceptance remain open. No executable Live
Dev consumer exists; production FFI/shared protocol evidence is separate. Broader
composition and Phase 15 remain open.

Matched UIKit fitting corrects the earlier inset interpretation: the filled 56×36
button preserves a 32×32 image at(12,2), compressing nominal 7-point vertical margins.
The existing configured-button factory reserves preferred content with an empty,
always-original image and the existing slot uses its public native image frame.
No subtree rasterization, corrective offset or synthesized foreground effect is
introduced. Tight Dart allocation now preserves 32-square content in both toolbar
positions; smaller genuine parent bounds still constrain/clip. Preferred extent
updates refresh the retained control's reservation. Initial/repeated fitting,
padding/alignment/clearing and finite insufficient bounds have matched native
reference and regression evidence. The former 32×22 result was a bug, not an
approved geometry deviation. Optional title status removal publishes only the
associated retained root's preferred geometry through existing removal validation.
Unsupported clip quality, rich content or image-direction behavior does not
become supported merely by appearing in a toolbar.

Already-open native overflow has a platform-specific mapping: Android updates
visible rows; UIKit's More menu snapshots them until dismissal. An independent
UIKit app reproduces this. Current enabled/existence guards prevent stale snapshot
rows from activating disabled/removed actions; reopening shows current state and
uses the current callback. No live UIKit row-refresh promise is made.

## Accepted bounded amendment — explicitly styled nested icons, 7 November 2026

The owner approved [the exact call-icon admission](../tasks/chat_example_2026-11-07/CALL_ICON_DECISION.md).
Passive nested Icon leaves in existing composed IconButton content are admitted
when size and color are explicit. The existing Icon leaf owns resource resolution,
native intrinsic measurement and explicit weight/direction/scaling. No new native
hierarchy, transport or interaction owner is introduced. Stack positions are
ordinary Dart structural layout within the existing native content allocation.

The enclosing retained button remains the sole touch/accessibility/menu owner.
Its existing native background, pressed and disabled behavior are preserved.
The existing passive-foreground feedback limitation above remains: descendants
do not inherit projected native image fade or state tint. Nested icons lacking
explicit size or color still reject. ButtonStyle/IOSButtonStyle icon overrides
remain applicable to direct projected icons, not arbitrary composed descendants;
unsupported composed foreground requests continue to reject. Clearing composition
back to a direct icon uses the existing projection/host cleanup behavior.

The complete Icon/IconButton baseline audit in ADR-0038 remains applicable;
there is no new constructor parameter. This is a bounded admission change to the
existing experimental composition surface, not general IconTheme inheritance.

## Accepted bounded amendment — composed IconButton inheritance, 18 November 2026

The owner approved the [composed icon proposal](../tasks/chat_example_2026-11-07/COMPOSED_ICON_INHERITANCE_PROPOSAL.md)
in the coordinating Chat review and asked for independent native defaults
validation on both platforms. This supersedes the explicit-only limit above
for supported composed IconButton glyphs on hosts advertising the new capability.

An explicit descendant size or color takes precedence independently. A
missing field resolves through the existing button style and button theme,
then through the configured native control's glyph defaults. Native default
tint follows the backing control's live state. Existing explicit descendant
weight, direction and media scaling remain applicable. Direct projections
retain their established precedence. Lead/title text and decoration keep
their ordinary leaf styling. The passive subtree retains its existing limit
on projected-image transition animation.

The configured-button intrinsic measurement service gains a versioned glyph
fit. It uses the platform's chosen control and effective traits. Admission
for each role requires matching a mounted native reference, including after
native trait changes. The existing slotted content association identifies
glyph leaves requiring native defaults. The retained native button still
owns interaction, accessibility, menus and appearance transitions. Dart
owns descendant configuration and placement. The native host translates
glyph properties for the existing passive leaf and owns native tint.

Older hosts keep the explicit-only path. The scope adds no public widget,
constructor parameter, generic IconTheme, mutation opcode, navigation
coordination or alternate glyph renderer.

### Accepted older-host capability query, 18 November 2026

The delegated Chat review approved `IconButton.supportsComposedIconDefaults`
as an experimental Natively extension. It reads the nearest active native
root's negotiated subtree capability and returns true only for version 3.
Inactive or detached contexts, missing roots or snapshots, and unknown
capabilities return false. The query does not subscribe to changes. Host ABI
selection is fixed for the mounted host and independent of metric revisions.
Callers may choose an ordinary projected icon to keep the same native action
on an older host. Menu availability and allowable composition are independent.
See the [host matrix and compatibility evidence](../tasks/chat_example_2026-11-07/COMPOSED_ICON_INHERITANCE_PROPOSAL.md#older-host-compatibility).

## Paired UIKit bottom accessory

The coordinating Navigation API review approved a single interactive
bottom accessory on the paired UIKit tab controller. The direct
`NavigationBar.ios.bottomAccessory` declaration supplies one builder and
receives `IOSTabAccessoryPlacement.regular` or `.inline`. This extends
retained native-slot hosting for this placement. It uses an existing
detached `NativePresentationRoot` with no new general-purpose host,
navigation session or rendering path.

UIKit supplies the `UITabAccessory` allocation, trait, animation,
clipping, hit testing and native accessibility/focus. This placement
reports actual bounds. It does not request app-controlled fitting of
the surrounding chrome. Dart owns the ordinary layout under those bounds
and the app's interaction callbacks and state. The builder receives the
current placement and retains compatible children across its changes.
The app's route MediaQuery, directionality and styling remain inherited.
The hosted slot admits ordinary layout and passive leaves with existing
native buttons. Independent scrolling, text entry and nested navigation
belong in the app's ordinary content. A hidden or unallocated accessory
keeps its last valid mounted subtree. Explicit removal retires it normally.

The `UITabAccessory` path requires iOS 26 and later and navigation bar
options capability 8. The coordinating review approved extending
this slot to a direct standalone Scaffold footer with capability 10.
The existing route-local tab controller owns UIKit presentation, including
when the standalone footer also declares detached Search. The same
detached root owns content across UIKit placement and Search visibility.
The overlay admits a hit in the accessory content subtree while ordinary
body hit routing remains with the Scaffold route. The availability of a
UIKit slot does not guarantee that it is currently visible, so the app
must keep its essential controls accessible in its ordinary routes.
See [ADR-0053](0053-scaffold-navigation-shell.md).

[ADR-0058](0058-legacy-ios-bottom-accessory.md) extends this retained root
to a regular strip above a visible stock bottom bar on legacy iOS with
host capability 12. Android and earlier hosts keep the ordinary route with
the app's functional in-route controls.
