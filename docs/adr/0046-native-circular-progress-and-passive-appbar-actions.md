# ADR-0046: Native circular progress and passive AppBar actions

**Status: Accepted for implementation — scoped owner approval, 2026-11-03.**

The owner explicitly approved this scoped API, native mappings, independent
capabilities, property contracts, v20/v21 extensions and passive overflow semantics.
Admission remains conditional on the acceptance checks below. It amends ADR-0006's feature mapping,
ADR-0012/0037's typed intrinsic requests, and ADR-0045's passive-content/action
admission. Accepted ADR-0045 fitting, feedback, identity and transient-refit rules
remain authoritative. Phase 15 stays open.

> Current contract: the accepted native-variant amendment and accepted compatibility
> correction at the end of this ADR supersede the initial UIKit rejection rules
> below. Numeric UIKit input displays activity; admitted Android styling is a
> documented no-op there. Native determinate UIKit drawing remains unadmitted.

## Approved decision

The owner approved the API subset, native mappings, properties, two independently
negotiated capabilities, NATM/NATR v20/v21 records and passive action semantics
below. This approval permits implementation and verification; it does not admit the
surface before tests or waive unavailable runtime/accessibility acceptance.
No mutation opcode/header, navigation, scheduling, runtime or dependency change
is proposed. No linear indicator, graphics renderer or AppBar-specific spinner.

## Contract and platform evidence

One `CircularProgressIndicator` composes in ordinary Dart layout and in existing
native AppBar subtree roots. Android uses MDC **1.14.0**
`CircularProgressIndicator(context)` with the existing Material 3 Expressive
themed context and its `circularProgressIndicatorStyle`. UIKit uses
`UIActivityIndicatorView(style: .medium)` on the existing iOS 16+ floor. Native
components own drawing, default metrics, animation, reduced-motion behavior and
native visibility. Dart owns only declarative configuration and structural layout.

Android supports null `value` (indeterminate) and finite non-null `value`
(determinate), clamped to [0,1] before serialization. Use native `setIndeterminate`
and `setProgressCompat(..., false)` with a fixed native max of 10000; the nearest
integer is the native visual quantization, not a loss of the Dart semantic value.
Do not await a native animation before applying the current declarative mode.
Test rapid determinate/indeterminate changes against an independent MDC reference.

UIKit admits **indeterminate only**. A non-null value fails before measurement
or publication with an error naming the unavailable circular determinate mapping.
`UIProgressView` can express determinate progress but has a linear presentation;
it is not substituted for a circular indicator. No public UIKit circular
determinate control was established. Drawing an arc, revealing activity ticks or
using a SwiftUI gauge would introduce unapproved rendering/dependency semantics.
This is a native-first limitation, not an older-OS availability no-op. Applications
must keep meaningful numeric progress in ordinary Text when selecting the UIKit
alternative. A determinate request must never silently become a spinner.

MDC's newer morphing `LoadingIndicator` was considered. It has a different
indeterminate shape contract; the MDC circular progress component supports both
admitted Android modes on the same retained view. Do not switch native families
on mode changes or force the wavy Expressive style. Native theme defaults select
the circular animation and appearance.

Primary sources (inspected 2026-11-03):

- [UIKit activity indicator](https://developer.apple.com/documentation/uikit/uiactivityindicatorview)
  and [UIKit progress view](https://developer.apple.com/documentation/uikit/uiprogressview).
- [MDC 1.14.0 progress guidance](https://github.com/material-components/material-components-android/blob/1.14.0/docs/components/ProgressIndicator.md),
  [loading guidance](https://github.com/material-components/material-components-android/blob/1.14.0/docs/components/LoadingIndicator.md)
  and [public circular implementation](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/progressindicator/CircularProgressIndicator.java).
- [Accepted AppBar hosting/overflow evidence](../tasks/app_bar_avatar_2026-11-03/README.md).

At approval time, no fresh runtime/reference comparison was claimed. Public APIs
answer the mode/ownership question. Existing overflow evidence establishes native
menu ownership and UIKit snapshot lifetime, not accessibility acceptance of a new
passive status row. That row has an explicit verification gate below.

## Public API and intentional deviations

The complete [pinned API inventory](../tasks/native_circular_progress_2026-11-03/api-audit.md)
is part of this decision. Implemented experimental constructor:

```dart
const CircularProgressIndicator({
  super.key,
  this.value,
  this.backgroundColor,
  this.color,
  this.strokeWidth,
  this.semanticsLabel,
  this.semanticsValue,
  this.constraints,
  this.trackGap,
  this.padding,
});
```

Types match the pinned fields: `double?` value/strokeWidth/trackGap, `Color?`
backgroundColor/color, `String?` semanticsLabel/semanticsValue,
`BoxConstraints?` constraints, `EdgeInsetsGeometry?` padding. Only `key` is
inherited. Omitted geometry/color stays native, rather than importing Flutter's
36-pixel minimum, padding, track or animation defaults. `backgroundColor` means
Android's track color, not the UIView background. Non-null backgroundColor,
strokeWidth or trackGap is rejected on iOS, rather than discarded.

Explicit Android strokeWidth must be finite and positive; trackGap finite and
nonnegative. A thickness invalid for the selected native diameter fails clearly;
do not silently enlarge the indicator. Invalid/nonfinite values fail on both
paths. Supported property clearing restores **current** native defaults, never
the first-mounted theme's captured values. Keep the live control identity: resolve
defaults through a detached, nonanimating native instance in the current themed
context, then update only changed native properties. UIKit clearing color uses
the current UIKit default. Detached reference instances are not registered views
and never start animations. Appearance/theme changes do not restart an unchanged
spinner just to reapply the same configuration.

No `ProgressIndicatorTheme`, `valueColor`, Flutter animation controller,
strokeAlign/strokeCap/year2023 emulation or `.adaptive` constructor is admitted.
No new public native-style wrapper or invented Flutter-looking parameter.
Intentional UIKit styling no-ops were considered: this decision selects explicit
platform-limited admission for track/thickness/gap because the activity control
has no corresponding track/stroke API. It does not accept those requests and
pretend they style a native component. This is independent of old-runtime policy:
the same UIKit activity/color mapping works across the full iOS16+ target; no
newer API cutoff is used to reject older systems.
The existing measurement context exposes `circularProgressVersion` and the
computed `supportsDeterminateCircularProgress` (version 1 and platform Android).
This follows existing `supportsAppBarSubtitle` capability ownership; it adds no
public capability service. Host protocol and OS version remain distinct.

## Existing abstractions inspected

- `NativeControl`/`NativeControlElement`, root native-ID allocation, readiness and
  measurement-context hooks; `Icon`'s separate typed intrinsic leaf pattern.
- `IntrinsicMeasurementService`, `MeasurementKey`, session LRU/deduplication,
  `ConfiguredButtonMeasurementContext`, existing platform resource/locale serial.
- `FfiMeasurementService`, `FfiMeasurementTransport`, bindings, canonical
  measurement encoder/decoder and both native measurement hosts.
- `NativeViewType`, immutable desired properties, canonical differ, typed
  property clears, native Phase A validation and existing disposal/reset paths.
- `_AppBarSlotElement`, `_HostedContentElement`, `_HostedRoot`,
  `_HostedLayoutNode`, existing native subtree slots and `hostedBounds` event.
- Existing native AppBar item registry, configured-button fitting, Android
  IF_ROOM menu capacity and UIKit `UIBarButtonItemGroup.menuRepresentation`.
- `Padding`, `ConstrainedBox`, ordinary keyed composition, Text semantic labels,
  native theme contexts and existing generated/source registration.

Reason a new abstraction is necessary:

- The new public widget/native leaf represents a component not owned by existing
  buttons, text or AppBar. Its typed metric request/key and small leaf layout
  node prevent text/button sentinels or fabricated dimensions. It uses the
  existing service/cache/transport; no new measurement service or controller.
- Passive trailing content needs a semantic overflow representation. Extend the
  existing private hosting adapter/item; do not expose a status-host widget.
- Replace slot-local widget/type allowlists with one internal native-content
  trait classification at the existing control/type-validation owners. Each
  registered native type declares passive-container, passive-leaf or interactive;
  hosting recursively checks traits and events. This is internal metadata, not
  a new wire property or user override. UIView is a passive container; UILabel
  and NativeCircularProgress are passive leaves. Existing interactive controls
  stay interactive. Unknown types fail. Future native passive controls extend
  their registration, not every AppBar slot's widget whitelist.

## Ownership analysis

- Dart owns: loading/progress application state, immutable widget fields, keys,
  composition, parent constraints, positions and explicit accessible strings.
- Natively owns: validated mapping, typed intrinsic queries/cache, retained native
  associations, semantic status projection, canonical mutations and teardown.
- Native platform owns: progress drawing/animation, visibility suspension,
  toolbar slot allocation, placement, focus, input feedback and overflow lifetime.

Platform requirement being satisfied: native leaf intrinsic sizing and lifecycle;
native toolbar capacity can move custom content into a text-only menu.
Why existing ownership is insufficient: current native types have no progress
leaf/metric query; ADR-0045 forbids passive trailing actions and supplies only
button activation overflow. Replaying frames/animation or pretending status is a
button would assign responsibility to the wrong owner. No queue, epoch, timer,
acknowledgement, navigation coordinator or second reconciliation path is needed.

Owning modules: `natively_widgets` for public composition/private adapters;
`natively_layout` for neutral request/key and leaf-query contracts;
`natively_native_model` for canonical native-type traits; existing `natively` and
`natively_ffi` adapters for context/transport; native hosts for the native factory,
measurement, validated properties, attachment, accessibility and cleanup.

## Sizing and lifecycle

Public composition is existing Padding outside ConstrainedBox around a private
native progress leaf. Both layout-only wrappers remain mounted across compatible
updates: absent/cleared padding is zero and absent/cleared constraints are
unconstrained. Adding, changing or clearing either override must not replace the
native leaf. Explicit widget key replacement retains normal reconciliation rules.
Padding resolves direction through existing rules;
constraints are enforced by the existing layout primitive. No synthetic default
constraints. The leaf synchronously obtains a valid native intrinsic size via the
existing service/cache even under tight constraints, then applies parent bounds.
UIKit uses intrinsic/sizeThatFits from the same configured medium activity
factory. Android uses the same themed circular factory and public View measure
specs; native internals own any adaptation to smaller bounds. There is no Dart
diameter guess, scaling transform, device-size fallback or text measurement.
Both widths/heights unbounded must still yield a finite native intrinsic result.
Native leaf baseline is absent. Explicit zero parent extent is valid.

Use ADR-0045's finite loose offer followed by final tight allocation without a
second host path. Initial roots remain unmaterialized until a positive native
offer. Preserve its accepted transient refit interval; settled positive bounds
must not leave content clipped. Compare tight/loose/asymmetric/zero/small extents
with independently constrained native controls. If the native component cannot
fit an essential nonzero request, report insufficient layout; do not hide a
failure behind zero or alter native stroke geometry to pass a screenshot.

Start native animation only when the retained view is live, visible and
indeterminate. Native visibility/attachment callbacks suspend hidden/off-window
content; returning visible resumes it without replacing Dart State/native ID.
Removal/reset/disposal stops activity and drops observers/references through
existing node retirement. Detached measurement never animates. Compatible mode,
style, theme and reload updates retain the platform object. Hot restart performs
existing full host reset. No public start/stop imperative API; loading/completed
content uses normal keyed replacement/removal.

## Exact capabilities and mutation properties

Add optional exports returning uint32_t:

- `natively_<platform>_circular_progress_abi_version()` = **1** on iOS/Android,
  0 on the macOS stub. Context field `circularProgressVersion`.
- `natively_<platform>_passive_app_bar_actions_abi_version()` = **1** on
  iOS/Android, 0 on the macOS stub. Context field `passiveAppBarActionsVersion`.

Missing/zero/unknown versions reject only requested new features before native
effects. Existing controls and ADR-0045 hosting continue working. Both values
travel as independently queried metadata in the existing immutable context,
not extra bytes in older kind-0 replies. Existing appBarSubtreeVersion stays 1.
Android static-AppBar capability becomes 5; 1–4 keep their existing meanings.
New clients recognize 5 for older records as well as the new v21 path.

Mutation header remains ABI 8, using existing CREATE_NODE/SET_PROPERTY/clear and
frame operations. Native semantic type **NativeCircularProgress** is a framed
view leaf, without children or registered events. Its property vocabulary is:

| Property | Canonical desired value; null mutation clears |
| --- | --- |
| progressMappingVersion | int 1, required |
| progressMetricContextSerial | positive signed-int64 current native metric serial, required |
| progressBrightness | int 0 dark / 1 light, required |
| progressDirection | int 0 RTL / 1 LTR, required |
| progressValue | finite double [0,1], Android only; absent means indeterminate |
| progressColor | existing ARGB color value, optional both platforms |
| progressTrackColor | ARGB color, optional Android only |
| progressStrokeWidth | finite positive logical double, optional Android only |
| progressTrackGap | finite nonnegative logical double, optional Android only |
| semanticsLabel, semanticsValue | optional existing UTF-8 string values |

Required stamps cannot be cleared on a retained desired leaf; removing the leaf
uses ordinary deletion. Phase A validates the complete final configuration before
any native application, including style combinations and unsupported iOS values.
Unknown properties/events/children fail. Desired snapshots omit absent values;
NativeNullValue remains mutation-only. Stale context uses existing refresh/error
ownership, without self-retrying work. The same neutral vocabulary applies to
FFI and a future Dev consumer; no executable Live Dev path currently exists.

## NATM/NATR v20: progress intrinsic fitting

Reuse existing measure_text exchange, 16-byte header, little endian, record
envelopes and measurement errors from ADR-0037 C. Header version is **20**,
homogeneous request kind **4**, flags zero, count 1..4096 (empty service batches
do not cross). Capability circularProgressVersion=1 is required. No kind-0 query
or mixed-kind batch in v20. All byte offsets below are relative to the record,
with no implicit alignment; R/L are UTF-8 byte counts and S=R+L.

| Offset | Type | Meaning |
| --- | --- | --- |
| 0 / 4 / 6 | u32 / u16 / u16 | recordByteLength=88+S / kind=4 / flags=0 |
| 8 | u32 | mapping=1 |
| 12 | u64 | current metricContextSerial |
| 20 | u16 + R bytes | nonempty resourceIdentity |
| 22+R | u16 + L bytes | nonempty locale |
| 24+S | f64 | actual positive native density |
| 32+S..35+S | four u8 | brightness, direction, mode (0 indeterminate/1 determinate), reserved=0 |
| 36+S | u32 | optional metric mask: bit0 strokeWidth, bit1 trackGap; other bits zero |
| 40+S / 48+S | f64 / f64 | strokeWidth / trackGap; exactly +0.0 when absent |
| 56+S / 64+S | f64 / f64 | minWidth / maxWidth |
| 72+S / 80+S | f64 / f64 | minHeight / maxHeight |

Bounds use existing finite/nonnegative minima and finite maxima >= minimum or
exactly -1.0 unbounded. NaN/infinity/other negative or noncanonical omitted fields
fail. Direction/brightness are 0/1; UIKit mode must be 0 and metric mask 0.
All strings <=65535 bytes, valid UTF-8. Validate platform pixel conversion and
30-bit Android MeasureSpec limits before allocating/configuring. Exchange <=16
MiB; records <=1 MiB; lengths consume their own bounded record exactly.

Success uses the existing **52-byte** result envelope/body: kind4/flags0/status0,
width and height at12/20, baselinePresent=0 at28, reserved29..35 zero, baseline0
at36, matching serial44. Error records are12 bytes with nonzero existing status.
Response version20/count/order/kind must match; finite nonnegative results must
satisfy requested bounds. Validate every response before caching any new miss.

Add `ProgressIndicatorMeasurementRequest extends MeasurementKey` and typed
single/batch methods to the existing service/cache. The key includes all v20
inputs plus platform and capability identity. Colors/semantics/actual determinate
value are excluded only after native comparisons prove their metric invariance;
mode is included. Existing serial/resource refresh captures current native
defaults. No new context event, leaf context query or live-view measurement.

## Amendment to ADR-0045: passive trailing content and status

Extend `_AppBarSlotElement`'s existing action path to noninteractive native-backed
subtrees. Retain the existing frameless AppBarIconButton semantic item carrier,
but `hostedSubtreeMode=0` now also permits a trailing item when the independent
passive-actions capability is exactly1. It is **not a native button**: no enabled,
selected, button-style or callback properties, no native control, touch target,
ripple/press handler, focus action or onPressed event. Mode1 remains the existing
configured button with its unchanged feedback/accessibility restrictions.

Add one scalar item property, `hostedStatusText`, existing NativeStringValue,
valid UTF-8 <=65535 bytes and non-whitespace for passive trailing items. It is
incompatible with mode1 and absent for passive leading. Null clears it only when
the final item no longer requires it (association removed/role changed). It is
not a new public widget parameter. The existing adapter derives it from the
ordered passive subtree's semantic text: Text uses semanticsLabel if non-null,
otherwise its plain content; progress uses nonempty semanticsLabel and
semanticsValue, joined by comma-space, or the rounded determinate percentage
when no explicit value is given. Join nonempty descendant entries by one space,
preserving application text and traversal order; do not invent a generic label.
Explicit empty Text/progress labels exclude their content from this summary.
Rich Text retains existing admission restrictions.

A raw passive action with no nonempty summary fails before publication. Explain
that callers must supply a meaningful semanticsLabel, compose a status Text, or
put wholly decorative content in the body/title. An unlabelled decorative spinner
inside a labelled title/action composition remains decorative and nonfocusable;
its accompanying text supplies meaning. Standalone null labels use native
accessibility defaults; explicit semanticsLabel='' excludes that leaf and its
value. Nonempty label/value configure current native accessibility. Android
determinate range/value uses the actual Dart value (not visual integer rounding),
with default round(value*100)% when no semanticsValue is specified. No automatic
spoken announcement per animation frame, forced focus or Dart announcement timer.

Android retains IF_ROOM for the existing item: its live actionView is the passive
slot; item title is hostedStatusText, checkable=false, enabled=false and no click
listener. Native overflow shows a **disabled text status row**, with no spinner
snapshot or activation. UIKit uses the passive slot as customView, no target/
action, no button traits/shared background; its existing menuRepresentation is
a disabled UIAction with hostedStatusText and an inert handler. Mode0 leading
keeps its existing no-overflow mapping. The visible passive slot retains ordinary
descendant accessibility; native menu rows supply the summary in overflow.

Native overflow remains responsible for capacity; no observation loop forces an
item back into the toolbar. Existing native-menu snapshots still apply: Android
updates current rows; UIKit status is a snapshot until reopen. Document this
alongside existing action snapshot behavior. Do not promise continuously live
status inside an already-open UIKit menu. Essential progress must remain available
outside temporarily hidden search/compact-title content, as ADR-0045 already
requires. The fixture mirrors meaningful status in its ordinary body.

Verify disabled rows are readable by native accessibility and never activate,
including pointer, keyboard and accessibility activation. If that platform cannot
provide a readable status representation, stop this admission and return with
the exact native evidence; do not silently drop status, enable a fake button or
add custom overflow. No permanent widget whitelist or progress-specific host.

## NATM/NATR v21: passive action whole-AppBar fitting

Android static-AppBar capability5 plus subtree1 and passive-actions1 select
**v21**, kind3, for a bar containing passive trailing content. Other bars may keep
v12–19, byte-identically; v20 is only progress-leaf fitting. v21 starts from the
v19 kind3 grammar, with exactly these changes:

1. An action entry's existing four-byte presentation header additionally admits
   presentation **3**, reserved bytes zero, meaning passive native slot. It is
   followed by **u32 zero**, in place of the complete nested button record. It
   has no fabricated title/profile/button; the corresponding subtree descriptor
   supplies its preferred size. Existing presentations0..2 still have exactly
   one complete v14 nested button record, unchanged. Action count/order includes
   passive items. A zero nested length is invalid in all other representations.
2. The final existing subtree extension has `format=2` instead of1, retaining
   length=4+20*count and the same role/mode/index/width/height descriptor bytes.
   It additionally permits role2/mode0 with a matching presentation3 action.
   Require a bijection between those passive entries and their descriptors.
   Existing role2/mode1 and all leading/title descriptors retain their rules.
   Sorted unique descriptors, bounded geometry, title restrictions and maximum
   count4098 are unchanged. v19 still rejects passive trailing descriptors.
3. No other fields change: retain v18 subtitle/search/placement/entry extensions,
   prefix fields, context validation, nested button prerequisites and envelope
   bounds. Status text/color/node IDs/events never enter metric records. No
   nested button means no button typography/icon capability requirement.

Detached fitting constructs the same native passive slots/menu items as mounted
projection. Results retain52-byte kind3 success/12-byte error records, echoing
version21. Cache identity includes ordered passive presentation and descriptor
geometry; failed batches populate no new entries. Independent native comparison
must prove that changing only status text does not change inline slot/bar fitting.
UIKit continues using its existing native chrome fitting; no Android whole-bar
measurement protocol is applied to UIKit.

## Implementation and acceptance gates

The [task plan](../tasks/native_circular_progress_2026-11-03/README.md) defines
fixture, comparisons and evidence. After approval: independent byte/rejection
fixtures first; typed leaf and native factories; lifecycle/style tests; generic
passive hosting/status; dedicated application/reference fixture; inspect actual
input/visuals; repeat the complete API audit. Then update normative documents
and SUPPORTED_SURFACE only for verified experimental mappings.

Supported native contract targets: iOS16+ indeterminate, Android24+ both modes
using bundled MDC1.14.0, including old-runtime native paths. Runtime availability
does not waive validation. Record exact executed OS versions and every unavailable
older-runtime or VoiceOver/TalkBack check. No inherited avatar visual/AX evidence
counts as progress acceptance. No physical-device operations, staging, commit or
push. Keep both protected Counter files and migration-owned files untouched.

Reversal: failure of native fitting, retained identity, lifecycle or accessible
status overflow requires a bounded amendment backed by evidence before adding
compensation. Approval of this proposal is not approval for a different wire,
custom drawing, silently ignored progress, synchronization machinery or full
AppBar/Phase15 completion.

## Implementation and acceptance status — 3 November 2026

The approved slice is implemented as an experimental candidate. See the
[implementation and acceptance report](../tasks/native_circular_progress_2026-11-03/README.md)
and repeated [complete API audit](../tasks/native_circular_progress_2026-11-03/api-audit.md).
The acceptance verdict remains conditional; physical VoiceOver and older-runtime
execution are not established. No Phase 15 completion is implied.

UIKit window visibility is consumed through its documented hidden/visible
notifications as well as existing attachment/layout boundaries. Hiding a window
does not imply detachment; no polling, ticker or animation replay is introduced.

## Proposed amendment: native circular variants — 3 November 2026

**Status: accepted by the owner on 3 November 2026.** The owner explicitly approved the exact API, capability, property and NATM/NATR v22 amendment below. Implementation and validation remain subject to the acceptance checks.

### Smallest explicit public API

Add two nullable parameters and corresponding fields to the existing unnamed
constructor; add no configuration wrapper, constructor, controller or host:

```dart
enum AndroidCircularProgressVariant { flat, wavy }
enum IOSActivityIndicatorStyle { medium, large }

// Additions to CircularProgressIndicator:
// AndroidCircularProgressVariant? androidVariant
// IOSActivityIndicatorStyle? iosStyle
```

These are **Natively-specific extensions**. Neither selector nor enum exists in
the pinned Flutter 3.47.2 CircularProgressIndicator API. They do not implement
Flutter's year2023, strokeCap, controller or adaptive constructor. The complete
[existing audit](../tasks/native_circular_progress_2026-11-03/api-audit.md) remains
the inventory for all 15 unnamed / 14 adaptive entries and relevant public
members; none changes classification through these additions. Its 34-entry
AppBar audit is unchanged. See the
[extension review](../tasks/native_circular_progress_options_2026-11-03/README.md)
for the source verification and pending acceptance record.

| Choice | Android | iOS |
| --- | --- | --- |
| androidVariant omitted/null | Current themed circular factory; current flat Expressive default stays unchanged | No effect on UIKit style |
| androidVariant.flat | Native flat circular geometry, no wave; determinate and indeterminate | Intentional platform-option no-op; never chooses medium or large |
| androidVariant.wavy | MDC's official Expressive circular Wavy resource configuration; both modes | Intentional platform-option no-op; never chooses medium or large |
| iosStyle omitted/null | No effect on Android variant | Existing native medium factory |
| iosStyle.medium | Intentional platform-option no-op; never selects flat or wavy | Actual UIActivityIndicatorView.Style.medium |
| iosStyle.large | Intentional platform-option no-op; never selects flat or wavy | Actual UIActivityIndicatorView.Style.large |

The no-ops are explicit per-platform appearance options, like existing Android
AppBar placement tuning. They preserve essential loading, values, accessible
status and explicit shared color; they are not equivalence or fallback claims.
Both selectors may be supplied together. Normalize the inactive option away
before metric/cache construction or native publication; it has no transport,
capability, geometry, identity or animation effect on the other platform. The
[accepted compatibility correction](#accepted-compatibility-correction--3-november-2026)
below supersedes the original iOS numeric/styling rejection: valid numeric input
displays activity and valid Android styling has no effect. macOS remains unsupported.

### Native configuration, updates and clearing

Android retains MDC 1.14.0 and the existing Expressive theme. Resolve the official
`Widget.Material3Expressive.CircularProgressIndicator.Wavy` resource in the
current themed context: its diameter, inset, amplitude and wavelength values
select the native wavy configuration. An Expressive theme alone is insufficient.
Use public native setters on the retained control, including both determinate
and indeterminate wavelengths. Do not copy library dimension constants into
Dart or add Natively wave drawing. Explicit flat uses the ordinary native
factory's geometry with wave amplitude/wavelength zero. Null/clear restores the
current ordinary factory, including its current wave defaults, rather than a
mount-time snapshot. Resolve defaults before effects; validate explicit thickness
against the selected native diameter. Apply supported explicit color, track,
thickness and gap after selecting the profile. Update order must avoid an
intermediate invalid thickness/diameter pair; validate the final pair first.
Leave native animation delegate/phase ownership unchanged.

UIKit uses the public mutable `style` property on the existing activity object.
Set .large or .medium only when it differs; clearing restores .medium, the
existing factory contract. Resolve omitted color through an independent control
of the selected style in current traits, then apply explicit color if present.
Never transform a medium spinner or invent a diameter. Preserve existing
attachment/visibility start/stop ownership and accessible label/value behavior.

Style changes are metric changes. Both native measurement factories must receive
exactly the same effective option as mounting, including under tight constraints.
Keep existing ordinary leaf fit and ADR-0045 preferred/final AppBar allocation;
no progress-specific host, synchronous refit, layout fallback or persistent-clipping
exception. Compatible option, theme, mode and reload changes retain the platform
object. Explicit removal/reinsertion retains only the existing reconciliation
guarantees. Detached references and measurement controls never animate.

### Exact proposed capability and mutation amendment

The existing optional circular-progress export returns **2** on the amended
Android/iOS hosts. Version2 is a declared superset of1; new clients recognize
exactly1 or2 for existing behavior, and exactly2 for an active explicit selector.
Zero/missing/unknown rejects requested progress; version1 plus an active selector
fails before measurement/publication with guidance to rebuild the host or omit
the named option. An inactive-platform selector does not require version2.
Old clients that accept only1 will reject progress on a version2 host; matching
framework/native distribution remains required. This is protocol compatibility,
not an OS availability failure.

No new export, mutation opcode/header/value tag, context reply or AppBar wire
shape is added. Keep mutation ABI8. Extend the existing leaf's property schema:

| Property | Canonical contract |
| --- | --- |
| progressMappingVersion | Existing1 with no active selector; 2 with one active selector |
| progressAndroidVariant | Existing string tag: flat or wavy; Android only, absent unless explicit; null clears |
| progressIOSStyle | Existing string tag: medium or large; iOS only, absent unless explicit; null clears |

Mapping2 requires exactly its platform's selector; mapping1 forbids both.
Opposite-platform native properties, unknown values/types, incompatible final
stamps and children/events reject atomically before effects. Valid public iOS
numeric/styling input is normalized before this boundary as specified by the
accepted compatibility correction below; noncanonical native records still reject.
Clearing is the ordinary desired-property omission plus null mutation,
with mapping1 in the same final configuration. No native animation state is
serialized. Passive-actions capability stays1; AppBar subtree stays1; Android
whole-AppBar fitting stays5/v21 because its existing descriptors already carry
the resulting preferred extent. No new action/accessibility or menu semantics.

### Exact proposed NATM/NATR v22 measurement amendment

Keep all legacy bytes, including progress v20 and AppBar v21. Choose v20/mapping1
whenever the active selector is absent, even on version2 hosts. Explicit active
options use homogeneous kind4 **v22** with the same16-byte header, envelopes,
limits, validation, errors and response body as v20. No kind0 or mixed-kind batch.
Request record length is **92+S**, S=resourceIdentity UTF-8 bytes + locale UTF-8
bytes. Its v20 prefix is unchanged except record length and mapping=2 at offset8;
append exactly four bytes after maxHeight:

| Record offset | Type | Value |
| --- | --- | --- |
| 88+S | u8 | Android variant: 0 absent, 1 flat, 2 wavy |
| 89+S | u8 | UIKit style: 0 absent, 1 medium, 2 large |
| 90+S | u16 | Reserved0 |

Android requires variant1/2 and UIKit style0. iOS requires variant0 and style1/2,
plus its existing mode0/metricMask0 restrictions. Unknown enums, both absent,
both present, reserved bits, wrong mapping, malformed lengths/UTF-8/context,
invalid bounds and stale serial reject before configuring controls. Success
remains exactly52 bytes, kind4, with existing absent-baseline canonical fields
and current serial. Error remains12 bytes. NATR echoes22. The decoder must
validate the complete batch before admitting any new cache entry.

Extend ProgressIndicatorMeasurementRequest and the existing cache key with the
active explicit selector; include it even when native extents happen to match.
Keep platform/capability/context/resource/brightness/direction/mode/stroke/gap/all
bounds in identity. Inactive options are not keys. Actual numeric value, colors
and semantic strings remain nonmetric only after independent comparisons confirm
this for both new profiles. No resource-identity string encoding, reserved-byte
repurposing in v20, extra query/cache/service or live-view measurement.

### Runtime policy and bounded acceptance

These native APIs need no newer runtime cutoff within existing targets: bundled
MDC1.14.0 supplies its wavy component on Android24+, and medium/large UIKit styles
are available since iOS13, below Natively's iOS16 floor. Thus no older-runtime
flat fallback, scaled spinner or OS-specific no-op is needed. Unsupported older
host protocol is handled separately above. Existing unexecuted older-runtime
coverage remains a validation gap; declarations alone are not execution evidence.

After boundary approval, require independent fixed-byte/malformed/capability/cache
tests, a separate runnable Dart entry point, and independently styled MDC/UIKit
controls. Cover defaults, both Android modes/variants and value updates; UIKit
style transitions/clear; explicit color/stroke/gap preservation and clear across
light→dark→light; standalone and AppBar constrained fitting/RTL/text scale;
identity/removal/visibility/disposal and affected reload paths; accessible passive
status and inert native overflow. Inspect real side-by-side captures and transition
samples on existing approved devices only. Reuse prior unchanged Flutter oracle,
menu snapshot and lifecycle evidence explicitly, with focused new checks where
the selector changes their inputs. Preserve prior VoiceOver/older-runtime gaps;
no complete progress-family or Phase15 acceptance claim.

Primary public APIs checked for this proposal:

- [MDC1.14.0 native Wavy style](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/progressindicator/res/values/styles.xml)
  and [native public wave setters](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/progressindicator/BaseProgressIndicator.java).
- [UIKit activity styles](https://developer.apple.com/documentation/uikit/uiactivityindicatorview/style-swift.enum)
  and [mutable activity appearance](https://developer.apple.com/documentation/uikit/uiactivityindicatorview).

## Accepted compatibility correction — 3 November 2026

The owner explicitly approved this amendment in the circular-progress follow-up.
It supersedes this ADR's earlier iOS numeric/backgroundColor/strokeWidth/trackGap
rejection clauses, including the variant amendment's references to those clauses.
All other approved API, transport and ownership boundaries remain unchanged.

Valid shared configurations are accepted on both mobile platforms. Android keeps
MDC determinate/indeterminate progress and admitted styling. UIKit always displays
native activity, even when `value` is numeric. This is a visual activity fallback,
not determinate circular support and not a track widget. Valid backgroundColor,
strokeWidth, trackGap and androidVariant are intentional iOS no-ops; iosStyle is an
intentional Android no-op. The independent variant/style options never imply each
other. Null or clearing supported overrides restores current native defaults.

Validate supplied numeric/styling arguments before normalization, including values
that will have no native effect. At the existing configuration/metric boundary,
normalize iOS numeric intent to activity mode and Android-only geometry to absent.
Metric getters, cache equality/hash, wire encoding and mounted properties use that
same effective configuration. This requires no additional ABI extension: canonical
iOS v20/v22 records still have mode0 and metricMask0, and native validators still
reject malformed noncanonical records. Active style continues to require circular
capability2/v22; inactive options require no new capability. Invalid arguments,
stale/malformed records, incompatible hosts and invariant violations still fail
before effects. There is no broad exception suppression.

Explicit semanticsLabel/semanticsValue remain native accessible strings. Android
may derive percentage from native determinate value when no explicit value exists.
iOS must not derive an accessible percentage or passive overflow percentage from
numeric intent: no numeric value is published to its native leaf. Explicit task
information such as `4 of 10 files` is preserved independently of visual activity.
Existing disabled native overflow rows and open-menu snapshot behavior are retained.

The complete field-by-field platform, default, update/clear, validity and runtime
contract is documented beside the public Dart declarations and in the
[public platform table](../CIRCULAR_PROGRESS.md). The complete Flutter baseline
inventory remains audited; these fallback/no-op semantics intentionally differ
from Flutter's determinate rendering. UIKit .medium/.large and bundled MDC1.14
are available throughout the existing iOS16+/Android24+ floors; absence of actual
older-runtime execution remains an evidence gap, not an invented runtime error.
