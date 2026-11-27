# Native Host Specification

## Purpose

The native host turns platform-neutral mutations into actual platform objects.

It must remain intentionally dumb about Natively framework semantics.

## Host responsibilities

The host owns:

- platform application lifecycle integration
- native object registry
- view/controller creation
- property application
- native frame application
- accessibility mapping
- native event capture
- intrinsic measurement
- native scrolling/list internals where specified
- navigation controller integration where specified

## Host non-responsibilities

The host does not own:

- Row/Column/Flex algorithms
- Padding semantics
- Element reconciliation
- StatefulWidget lifecycle
- BuildContext
- key matching
- widget compatibility
- Flutter-like constraint propagation

## Source organization

The host classes remain the owners of their existing registry and mutable state.
Supporting declarations are grouped by responsibility:

- iOS: `NativelyTextControls.swift`, `NativelyScrolling.swift`,
  `NativelyEnvironmentEvents.swift` and `NativelyPlatformStubs.swift` contain the
  existing standalone types and conditional compile stubs. Stateless validation
  and AppBar content projection are extensions in `NativelyIosHost+Validation.swift`
  and `NativelyIosHost+AppBarContent.swift`.
- Android: `NativelyTextControls.kt` and `NativelyEnvironment.kt` contain the
  existing standalone types. `NativelyHostValidation.kt` contains stateless
  type/event and serialized-value predicates. Context-dependent property
  validation remains in `NativelyAndroidHost`.

This file organization does not change ownership, public APIs, ABI, validation /
application ordering or native identity. See the
[extraction and validation record](tasks/native_host_split_2026-11/README.md).

## iOS

Typical mapping examples:

```text
Text       -> UILabel
Button     -> UIButton
TextField  -> UITextField
Switch     -> UISwitch
Image      -> UIImageView
Scroll     -> UIScrollView
Lazy list  -> UITableView / UICollectionView where appropriate
Navigation -> UINavigationController where specified
```

A mapping may vary by API design and platform version.

### Managed bundled image resources

The iOS managed-asset resolver uses UIKit's named-image resource cache, keyed by
full managed bundle path. Equal immutable asset keys can share image backing
across nodes and revisits; UIKit controls eviction under memory pressure. This
is not an unbounded Natively cache or a hard memory-budget guarantee. Per-node
fitting, clipping, scale, disposal and error reporting remain unchanged; mutable
file, memory and network providers retain their existing paths. No scrolling or
preparation policy is changed. [Measured evidence](tasks/stage_3_appbar_evidence/image_scroll_2026-10-26/README.md).

## Android Host Implementation

The canonical Android host consists of:

```text
NativelyAndroidBridge (Kotlin object / JNI bridge)
  ├── NativelyAndroidHost (View registry, two-phase commit, hierarchy state)
  ├── NativelyWireDecoder (canonical binary ABI v5 Little-Endian decoder)
  ├── NativelyDensity (deterministic logical-to-device coordinate conversion)
  └── NativelyViewGroup (Dart-owned geometry layout container)
```

Both hosts accept ABI-v5 publication records through their normal external
decoders. The iOS decoder sends all five PUBLICATION actions to its existing
production handler; its event dispatcher returns the accepted publication
evidence. The shared Dart recovery path retains one canonical published snapshot
while independent sibling boundaries progress separately. Matched
Dart-v5/iOS-v5 Gate E acceptance passed on the exercised iOS 26.0 Simulator,
including real application publication, lost-PUBLISHED recovery and
application-facing accessibility. The normal matched A/B navigation flow also
passed on the connected iPhone 14 Pro Max. Phase 14B completed with
project-owner approval on 2026-10-05; Phase 14C has not started.

### Component Mapping (Phase 5 Vertical Slice)

- `Text` → `android.widget.TextView`
  - Properties: `text` (String)
  - Preserves instance identity across compatible text updates without recreation.
- `Button` → `android.widget.Button`
  - Properties: `title` (String)
  - Events: `onPressed` / `onTap` via `View.OnClickListener`
- `Container` / Root → `NativelyViewGroup`

### Structural Layout Ownership

Android native layout systems (`LinearLayout`, `ConstraintLayout`, Compose, `RelativeLayout`) are strictly prohibited from determining Natively structural layout.
`NativelyViewGroup` overrides `onMeasure` and `onLayout` to directly apply `LayoutParams(x, y, width, height)` derived deterministically from Dart-owned layout:

```kotlin
child.layout(lp.x, lp.y, lp.x + lp.width, lp.y + lp.height)
```

## Frame Application & Density Conversion

Natively layout produces logical `Rect` geometry in device-independent units.
The host converts that geometry to platform coordinates at the host boundary.

### iOS
Logical units map to points (`CGFloat`), which the display pipeline scales to native pixels.

### Android
Logical units must be converted to physical device pixels using the display metrics density:

```kotlin
fun toDevicePixels(logical: Double, density: Float): Int {
    if (!logical.isFinite() || logical < 0.0) {
        throw IllegalArgumentException("Invalid logical coordinate: $logical")
    }
    return (logical * density).roundToInt()
}
```

Rounding is explicit and deterministic at this boundary (`Math.round`). Frame dimensions cannot be negative or non-finite (`NATIVELY_ERROR_INVALID_GEOMETRY`, -13).

## Android Threading & Startup Readiness

1. **Threading Invariant**: All mutations and event dispatches occur strictly on the Android UI thread (`Looper.getMainLooper()`). Off-thread mutation commits are rejected with `NATIVELY_ERROR_THREAD_VIOLATION` (-14).
2. **Startup Readiness**: The Android host requires an explicit root view (`set_root_view`) before content mounting or mutations. Attempts to mount content or apply mutations without an attached host return `NATIVELY_ERROR_HOST_NOT_READY` (-19).
3. **Event Dispatching**: Button click listeners post events to the registered C ABI dispatcher `NativelyEventDispatcher` via JNI, which Dart handles synchronously through its isolate-local event bridge.

## Intrinsic measurement

The host provides intrinsic metrics for native leaves.

Measurement must use the same effective native styling used during rendering.

If the displayed label uses:

- font size 17
- weight 400
- max lines 2

the measurement request must represent those same values.

Do not measure one style and render another.

[ADR-0037](adr/0037-button-content-projection-and-native-fitting.md) additionally
approves synchronous detached fitting of one configured TextButton, sharing font
and resource inputs with its live native control. Predictable configuration and
stale-context failures must be prepared/rejected in existing Phase A, before live
mutation; this adds no general rollback guarantee for Phase B. The verified
experimental profile is admitted through those existing owners; see the
[implementation record](tasks/stage_2_text_button_implementation.md).

## Environment snapshot

At frame/layout boundaries, the host supplies environment state including:

- viewport logical size
- safe/system insets
- density
- text scale
- keyboard insets
- layout direction
- locale where needed
- platform capability/version flags

Changes to environment state invalidate only the affected framework domains.

ADR-0037's approved delivery extension refreshes configured-button measurement
context before Dart's media-equality return. Locale/resource changes may deliver
equal NATE through the existing callback; refresh failure blocks stale configured
content and recovery uses named existing ingress/reassembly points. It requires
no second channel, per-layout query or recursive flush. The bounded implementation
and failure/recovery checks are complete;
root NATE v3/192 and route NATE v2/176 bytes are unchanged.

## Accessibility

Accessibility is a first-class native-host concern.

Native controls should retain native accessibility behaviour by default.

Natively may add platform-neutral semantic properties, but should avoid replacing native accessibility unless necessary.

## Native navigation

When Natively chooses native navigation controllers, the host owns platform transitions and container mechanics.

Dart still owns declarative application navigation state.

ADR-0023 defines route transactions; ADR-0025 defines removal of one mounted
Navigator scope. The navigation ABI's `retireNavigator` request names one
`(sessionEpoch, navigatorNodeId)` lifetime and a fresh request ID without
changing the committed route revision. The terminal `navigatorReleased` event
certifies release of that scope's remaining presentations and deregistration
of its native owner. Per-route `released` events remain transaction evidence.
The host must not interpret disappearance from a Dart snapshot as authority to
remove a Navigator or its route content.

iOS contains each scope in a `UINavigationController`; retirement waits for
accepted UIKit interactions and dismissals to finish before removing only that
controller and its presented chain. Android contains each scope in an owner
Fragment with a child `FragmentManager` for pages and full-screen modals. The
Activity's primary-navigation Fragment is derived from committed presentation
ownership. Material `BottomSheetBehavior` remains the sheet movement and
terminal-hidden owner. A saved FragmentManager state defers scoped removal;
`commitAllowingStateLoss` is not part of this protocol. Native release proof
precedes deletion of leased Dart route-content roots and `Route.dispose()`.

## Native lazy lists

Lazy lists are allowed to delegate cell/view reuse and viewport mechanics to native list containers.

Dart still owns:

- logical item identity
- data changes
- event handlers
- declarative item construction contract

The design must avoid building an unbounded Dart layout tree for off-screen items.


## Reload/restart host lifecycle

The native host participates differently in hot reload and hot restart.

### Hot reload

The host remains alive.

Existing native controls should remain registered and mounted unless the canonical mutation stream removes or replaces them.

The host must not rebuild the native hierarchy merely because Dart code was reloaded.

### Hot restart

The host must provide a deterministic Natively reset operation that:

- removes or resets the Natively-owned root native hierarchy
- clears NodeId/native-object registry entries
- unregisters Natively callbacks
- clears pending host-side Natively state
- leaves the host application/runtime in a condition where a new Dart root can mount cleanly

This reset operation is part of the runtime/native-host lifecycle contract, not widget semantics.

Native code changes themselves are outside Dart hot reload and require rebuilding/restarting the native application.


## Host parity

iOS and Android need semantic parity, not implementation parity.

Do not force identical native implementation techniques when the platforms differ.

The shared contract is the mutation/native-model semantics.

## Debugging

Native hosts should expose debug-only introspection:

- NodeId
- native class
- parent NodeId
- current logical frame
- applied properties
- registered events

This makes cross-layer bugs diagnosable without leaking these internals into the public API.


### Phase 15A root appearance contract (approved 2026-10-09)

The existing root environment owner samples appearance/contrast/motion and emits
NATE v3 through the same initial query/event. UIKit traits and accessibility
notifications, Android configuration/contrast/animator-setting callbacks use
existing lifecycle disposal and deduplication. Unsupported native observations
retain availability provenance and documented public fallbacks. Only admitted
unoverridden properties re-resolve current native defaults; explicit colours stay
fixed. Restore semantic UIKit colours and current Android ColorStateList, without
resetting font metrics, active interaction state or compatible platform objects.
The exact mappings/versions and linear-scaling limitations are specified in the
[approved Phase 15A record](tasks/phase_15a_theme_foundation_preimplementation.md).

## AppBar title mapping — ADR-0042

UIKit's existing navigation controller enables large titles and each route
selects `.always` (medium/large) or `.never` (standard). Sheet controllers use
the same mapping. Native title appearance and content-scroll association own
collapse; no scroll offset replay or custom title positioning is introduced.
On iOS 17+ an explicitly directed AppBar applies that direction at the existing
navigation-controller trait boundary for compact and expanded bars. Semantic
placement alone can leave compact toolbar hit regions in the opposite direction
after retained updates. Expanded titles can also live in the content scroll view.
Clearing the directed AppBar removes the override and restores native inheritance.
The [MenuAnchor fitting follow-up](tasks/app_bar_native_menu_2026-11-03/implementation/content-only-fitting-2026-11-04/README.md)
records failed-before pointer input and matched native geometry. Runtime evidence
covers iOS 26.4 and 27.0, not older versions.

Android retains one Toolbar and its MenuItems inside a native AppBar leaf.
Expanded mode wraps it in MDC 1.14 Expressive medium/large
CollapsingToolbarLayout style, with MDC's native compact-row resource as the
pinned action-row constraint. Dart obtains that reservation through intrinsic
presentation 3 rather than choosing a height independently.
Standalone, a detached instance supplies content-only intrinsic height at Dart's
allocated width through the existing measurement service; Dart constrains that
height and allocates the body. Body scroll never collapses this static mode. Standard mode removes the
expanded wrapper and measures the natural themed MaterialToolbar height.
Each unspecified title typography field retains the native style; explicit fields
alone override it. Native toolbar margins remain in effect.

ADR-0042 stage 2 (amendment C): a Scaffold with a medium/large AppBar emits an
`AppBarEnvelope` container (CoordinatorLayout) as ordinary route content, so route
fragments and publication are unchanged. The envelope moves the AppBar's
CollapsingToolbarLayout and Toolbar into its own AppBarLayout (identity retained;
removal returns them) and gives the body ScrollingViewBehavior with Dart's size.
The AppBarLayout does not consume insets. After each layout the envelope compares
Dart's body height with MDC's allocation (envelope minus collapsed bar) and emits
`__natively_diagnostic__` on a difference above one pixel. `NativelyScrollView`
implements `NestedScrollingChild3`; nested scrolling is enabled only by
`contentScrollView`, which Dart sets on the envelope body's primary scroll view.
Flings offer pre-fling and fling to the touch-phase parent before sharing the
remainder as non-touch scroll.

### Active iOS scroll mapping (2026-10-24)

During tracking, dragging, or deceleration, UIKit owns the physical scroll
position and adjusted content insets, including large-title collapse/expansion.
A host-owned frame change in an idle geometry batch uses the existing
mapping guard. An intermediate clamp may reflect the previous content
extent or inset, so the final geometry settles the position once.
A host geometry or prepared-window batch reads the current physical position
and derives its logical position; it must not replay the previously stored
logical position through the new insets. This applies to vertical, reverse,
and horizontal/RTL mappings. When idle, content/mapping changes still remap
the retained logical position. ADR-0017's owner-approved 2026-11-07 exception
preserves the physical reading position for height-only viewport changes in a
vertical reverse host away from logical zero; logical zero follows the new end.
Unchanged content, width, mapping, adjusted insets and keyboard reveal range are
required. The existing geometry batch/standalone size owner captures the prior
geometry and publishes the resulting logical offset through existing observation.
Explicit scroll commands and ADR-0018's
prepared-window touch protection retain their existing contracts.

For active top overscroll in a vertical host (forward or reverse), ADR-0017’s owner-approved
2026-11-08 clarification preserves the immediately current native physical offset
within a height-only size setter while both tracking and dragging. The existing
native sizing owner suppresses incidental intermediate clamp callbacks and restores
only that same-call position if needed, with unchanged width/content/insets/mapping/
keyboard range. No retained Dart or batch-start offset is written. UIKit still
owns release, bounce and deceleration; commands/content corrections retain precedence.

During the ADR-0018 status-bar scroll-to-top interaction, the same native-position
ownership also applies without tracking/dragging/deceleration. The exception
starts at `scrollViewShouldScrollToTop` only when the physical position is below
the adjusted physical top (also for reversed lists). It ends at any content
`touchesBegan`, `scrollViewDidScrollToTop`, `scrollViewWillBeginDragging`, or
cleanup/reset. A tap at the top must not borrow this lifetime. Prepared clamping and pending
prepared-offset release do not write during it. Ending discards old pending
offsets and adopts UIKit's settlement. Ordinary coalesced preparation continues;
transient unprepared rows are admitted only during this animation, and settled
content must be complete. Touch prepared-window protection is unchanged.


### Status-bar visible-range preparation (ADR-0043)

Optional lazy-range capability v1 adds synchronous content preparation from the
scroll view's layout pass during the existing status-top lifetime only. The host
passes current physical bounds, including the area behind translucent chrome,
mapped to the existing logical axis. It never writes the offset or changes cache
retention. Registration is platform-thread-only and viewport closures are weak.

An idle, live Dart session may commit and acknowledge the confined visible range
through the existing mutation pipeline. Unsafe, failed or unavailable requests
retain the existing asynchronous path and transient-unprepared-row exception;
they are not readiness. UIKit remains owner of animation, insets and settlement.
Touch drag/fling protection and active-gesture mapping remain unchanged. Runtime
integration evidence is iOS 26.4 and 27.0 only; release performance is still open.

## Scroll offset corrections (ADR-0018, 24 October 2026)

`CORRECT_SCROLL_OFFSET` is applied by `NativelyScrollView` at the end of the
batch that carries it, after the batch's geometry:

- **Target.** The host captures the live logical offset when the command
  arrives, adds `delta`, and maps it to a physical offset with the batch's final
  extents. Reversed lists therefore keep their logical meaning.
- **iOS.** It assigns `contentOffset` inside `applyHostMapping`, so UIKit
  deceleration continues and no user-scroll event or prepared-window clamp
  results. During status-bar scroll-to-top it applies no offset shift.
- **Android.** It shifts `scrollX`/`scrollY` and adds the same shift to the
  running fling's origin (`flingShiftX/Y`), so the `OverScroller` curve
  continues unchanged. Nested flings are delta-based and need no origin shift.

## Shared AppBar button hosting (ADR-0038, 25 October 2026)

The existing AppBarIconButton platform item supports system and configured-control
modes in leading and actions. Optional native AppBar button capability v1 gates
configured hosting before transport; it is independent of button measurement ABI.
The existing native factory/configuration/fitting/event paths are reused, including
generic Button, TextButton and IconButton families. Constructor additions that fit
the same configuration do not alone require another capability version.

Dart owns button composition, supported constraints and retained semantic identity.
Natively validates and projects configuration, connects current events and provides
constrained native intrinsic bounds. Item nodes have no Dart structural frame or
label children. UIKit/Toolbar own slot placement and visible native interaction;
the existing native button owns internal label/image layout. No navigation owner
or body layout change is introduced. Explicit leading callbacks never perform an
automatic pop; removing leading restores existing implied navigation rules.

iOS uses UIBarButtonItem.customView for configured UIButton controls and explicit
UIBarButtonItemGroup.menuRepresentation for semantic overflow. Groups refresh from
current configuration/events. A custom item has no bar-item activation target, so
visible control and menu routes do not double-dispatch. Native menus represent only
the primary action, label/image and enabled/selected state; custom background, rich
label arrangement, focus/hover/pressed transitions and long press do not transfer.
UIKit decides visibility/overflow; no combined-width admission is performed.

Android uses existing configured buttons with finite measured Toolbar LayoutParams:
a MenuItem actionView in actions, or START/CENTER_VERTICAL Toolbar child for
explicit leading. This avoids the observed zero-width action view. System-icon
MenuItems/navigationIcon retain their construction and navigation behavior. Actions
use Toolbar IF_ROOM: its presenter decides which entries move to native overflow.
Natural-size leading uses WRAP_CONTENT, allowing Toolbar to constrain it beside
the measured menu; action views and explicit leading dimensions use finite native
fitting. No combined-width allocation is added. Overflow preserves primary
semantic label/image, enabled state and current callback; configured visuals and
secondary control interactions do not transfer to the native menu. See
[focused acceptance](tasks/stage_3_appbar_evidence/button_hosting_2026-10-25/shared-styling-followup.md).


### Android Expressive migration checkpoint — 26 October 2026

MDC 1.14.0 and the Expressive DayNight theme replace the old MDC 1.13 construction,
fitting and maintained project themes. The host uses MaterialToolbar and official
Expressive text/icon button style attributes. Android API 24 minimum is unchanged
(MDC requires 23). The example and generated source share these declarations.

Android configured buttons retain the stateful shape installed by MDC throughout
their lifetime. Never copy a template's static shape model on an ordinary resource,
theme or border update: that public setter replaces native stateful shape motion.
Explicit Android button-shape overrides are rejected, per the owner-approved
ADR-0042 compatibility correction. Colors, border side and native variants remain
independently configurable; iOS and decoration shapes are unchanged.

The flexible AppBar resources are minimums (112/120 dp), not complete static
fitting sizes. Every default static size uses independent Android capability 2 and
NATM/NATR v12 through the existing synchronous intrinsic-query abstraction.
The detached fitter reuses themed AppBar/button construction, excludes system
insets, attaches no views and dispatches no events. Dart owns structural layout
and rejects an insufficient parent maximum. Nested button constraints reuse the
mounted sizing resolver; preferred fitting is not final Toolbar allocation.
Presentation 0 fits the standard Toolbar; 1/2 fit medium/large and 3 returns the
native pinned-row reservation. Legacy capability 1 admits only 1/2. An explicit
standard toolbarHeight remains a developer constraint rather than a default
metric query. The existing collapsing envelope retains its approved geometry ownership.
API 37 emulator and generated-project acceptance are scoped evidence, not full
Expressive migration completion.

## Reusable AppBar subtree slots — ADR-0045

Private slot wrappers attach existing registered native roots to UIKit titleView/
bar-item customView and Android's corrected leading sibling/Toolbar custom title/
native IF_ROOM actionView. Dart owns content composition/internal layout. Native
owns outside fitting, control appearance, pointer tracking, placement and overflow.
No toolbar replacement, structural native layout algorithm or new navigation
coordinator is introduced. Existing native configured buttons and event IDs own
primary activation; passive content never receives another recognizer.

Decorative leading has no invented control/accessibility stop. Button descendants
are excluded from accessibility in favor of the one nonempty tooltip-named native
button/menu action. Title text retains its existing native accessibility. Overflow
is semantic name/enabled/selected/primary activation, not subtree pixels. Multiple
essential actions, long press and unnamed composed actions reject. Background
feedback remains native; composed foreground does not automatically inherit native
image/title fading or tint. Explicit unsupported button foreground requests reject
before effects; supported background/bounds/border/inset clearing restores native
defaults. Descendant Text/decoration can be explicitly styled.

Custom title replaces plain title/subtitle, standard/compact only. External subtitle
and expanded/collapsing custom-title intent reject; ordinary native title collapse
with leading/action avatars retains the existing mapping. Search hides/restores
slots without changing State ownership. Teardown uses normal root/event release.

These APIs use existing iOS 16+ / Android API 24+ native facilities and existing button
fallbacks; no image/action-dropping no-op is introduced. Execution is verified only
on the runtimes in the [task report](tasks/app_bar_avatar_2026-11-03/README.md).
Android API24 execution is verified; iOS16–25 remains open. Old host protocol
rejection is separate. UIKit's nominal configuration insets are not the compressed
content rectangle. The existing configured button reserves preferred extent with
an empty native image; the slot uses its public imageView frame intersected with
control bounds. Matched56×36 toolbar controls retain32×32 content in leading and
actions. Insufficient parent bounds still constrain content. No offsets or
foreground effects are synthesized. Android keeps native inset/alignment fitting.
Already-open Android overflow updates its visible rows. UIKit More keeps a native
snapshot until dismissal; reopening refreshes it. Both route through current
existence/enabled/callback checks, so stale disabled/removed actions cannot fire.

### Circular progress and passive status actions (ADR-0046)

`NativeCircularProgress` maps to MDC1.14 Expressive `CircularProgressIndicator`
on Android (flat/wavy, including the explicit MDC Wavy style configuration) and
UIKit `.medium`/`.large` `UIActivityIndicatorView` on iOS16+. The native
control owns drawing/animation; Dart supplies current declarative mode/style and
structural constraints. Android accepts clamped finite determinate values and
native track/thickness/gap. Public numeric input on UIKit displays indeterminate
activity; valid Android track/thickness/gap/variant options normalize to no-ops.
UIKit style is an Android no-op. Invalid raw arguments still reject before
normalization. Canonical native UIKit records contain no numeric progress or
Android-only properties. Explicit AX task text is preserved; UIKit never infers a
percentage. Style changes mutate the retained native control and refit its
style-specific native metrics. Clearing explicit style resolves
current themed defaults on the retained control, rather than restoring mount-time
snapshots. Detached intrinsic measurement instances never start animation.

MDC owns attachment/window/View visibility. UIKit consumes attachment, layout,
existing host geometry refresh and documented UIWindow visible/hidden notifications;
there is no timer, animation replay or route-specific progress scheduler. Native
navigation coverage alone is not necessarily a visibility change: an attached,
natively shown presenter may remain animating under a covering page. A disabled
native menu row is text, not an animated replacement control.

Existing generic AppBar subtree slots host passive leading, compact title and
presentation3 action content. Passive slots have no backing button/recognizer;
menu rows use disabled native items and no callback/target/action. Their required
summary is derived generically from passive semantic descendants. Android's native
AX row can still advertise ACTION_CLICK/isClickable despite being disabled; input
must not invoke application actions. Actual TalkBack traversal is recorded in the
[acceptance report](tasks/native_circular_progress_2026-11-03/README.md).
UIKit exposes disabled rows in the simulator AX tree; full physical VoiceOver
acceptance remains open. If readable disabled status fails there, admission requires
a bounded owner decision rather than an enabled fake item or custom menu.

## Body MenuAnchor and native submenus — ADR-0047 E1–E4

The existing menu owner now accepts actual registered body controls as well as
retained bar items. No surrogate anchor, synthetic click, second presenter or
navigation coordinator is introduced. Android reuses NativelyAppBarMenu under the
root ViewGroup/lifecycle; official Material3 beta02 DropdownMenuPopup and nested
native popups own geometry, edge avoidance, animation, focus and dismissal. Child
popups are focusable, matching the approved independent keyboard probe. Automatic
overflow remains AppCompat. UIKit reuses NativelyMenuPresentation, the retained
UIButton/UIMenu association and public primary-action path with R1 authority.
Modern iOS17.4+ hosts advertise capability5. The owner-approved 8 November
amendment advertises distinct capability6 on iOS16–17.3 for flat unstyled text
actions through native UIAlertController action sheets. It reuses the retained
visible trigger and menu presentation owner; checked/icon/submenu/styled requests
reject before effects. Ordinary callback authority, native cancellation and
current-action validation remain unchanged. Actual older-runtime execution is
still open. The rejected visible edit-wrapper fallback is not restored. Automatic
overflow and its separately approved More path are unchanged. Applications use
MenuAnchor.isSupported(context) for the base admission decision. See
[the public boundary](NATIVE_MENUS.md).

Live body avatars reuse NativelySubtreeSlot and current configured-button fitting.
Dart owns the finite outer allocation and descendant frames; native image/content
allocation supplies the local offer. Preferred content changes cannot resize the
body outer frame behind Dart. The passive overlay does not intercept input or
enumerate its ancestor button as an accessibility child. AppBar contextual fitting
and redundant-background suppression/grouping stay in their existing owners.
Recursive descriptors are validated before effects. Open native snapshots may
persist; current leaf/ancestor authority rejects removed or disabled actions.
Root lifecycle observations do not expose child navigation. Native scroll/clip,
attachment, route publication and reset owners handle availability/teardown.

ADR-0047 S1–S3 extends the existing immutable menu row to descriptor4, advertised
as capability4 on Android24+/UIKit17.4+. Android supplies validated current-state
colors, text attributes, padding and icon size to official Expressive command-row
slots; omitted fields inherit native defaults. UIKit validates the same payload,
projects existing image tint and intentionally leaves unsupported row properties
native. Checked/branch component calls and all presentation/lifecycle/fitting
owners are unchanged. No new dependency, renderer or synchronization mechanism.
See [the public contract](NATIVE_MENUS.md#menuitembutton-styling--approved-experimental-subset).

The approved destructive-action extension advances current hosts to capability5,
accepting descriptors2/3/4/5. UIKit uses UIAction.destructive; Android uses the
enabled Material error color fallback with explicit style precedence. This adds
no presenter or lifecycle owner. See the [destructive-action report](tasks/ordinary_button_styling_2026-11-05/destructive-action-2026-11-06/README.md).

### Reusable images (ADR-0048)

Image capability 1 reuses the decoration loaders and managed asset resolution. An
ordinary private source container retains the decoded native image independently
of the optional passive UIImageView/ImageView pixels leaf. UIKit/Android own decoding,
orientation, first-still presentation, filtering and native caching. Natively owns
request identity and canonical structural frames; Dart owns builder composition.
The leaf uses existing BoxFit destination geometry, with resolved alignment and
optional RTL mirroring. Source views do not paint or add accessibility stops.
Meaningful image semantics belong to the pixels leaf; ordinary enclosing native
buttons suppress descendant traversal and retain sole interaction ownership.
No new minimum runtime or dependency is introduced (iOS16 / Android24). Current
runtime evidence and unavailable acceptance are recorded in the image task report.

## Approved supplementary content and observed keyboard geometry (7 November 2026)

The [supplementary AppBar contract](tasks/app_bar_supplementary_content_2026-11-07/README.md)
uses the existing passive subtree slot and UINavigationItem. AppBar-content
capability 2 admits nullable `iosLeadingSupplementsBackButton` (boolean) and
`iosBackButtonTitle` (string). Clearing restores native defaults; Android ignores
these explicitly iOS-only style members. Native navigation and bar geometry remain
platform-owned.

The [interactive keyboard contract](tasks/interactive_keyboard_geometry_2026-11-07/README.md)
observes UIKeyboardLayoutGuide through a private, noninteractive environment view.
It constrains no Dart structural descendant. Android API 30+ observes actual IME
insets in WindowInsetsAnimation.Callback.onProgress; older Android retains endpoint
updates. Existing environment deduplication and normal runtime frame scheduling
consume observations after callbacks/commits return. No endpoint interpolation,
reentrant commit, gesture replay or second animator is admitted.

### Passive paragraph allocation and paint (approved 8 November 2026)

The existing text host materializes ordinary Text/Text.rich as one NativeParagraph
allocation root plus a retained passive UITextView/TextView child. Native TextKit
and Android paragraph layout supply shaping, explicit-line fragments, metrics
and truncation; the same configuration path serves measurement and mounted paint.
The child may be wider/taller than the allocation for unwrapped/visible paint.
Clip/ellipsis/fade bound paint to the allocation; visible still obeys ancestor
clips. A text-only CAGradientLayer or Canvas DST_IN mask implements fade using
native root-font ellipsis metrics. No decoration background is masked.

The root alone exposes full text or the explicit semanticsLabel within bounded
accessibility geometry. Both root and child remain passive, noneditable and
nonselectable; overflowing glyphs add no touch region. Compatible content, style,
mode and clearing updates retain both native objects. Existing native button/plain
title projections, TextWithTrailing, SelectableText and editors keep their owners.
Capability text_paragraph_options_version=2 admits nonclip; clip remains compatible
with1. All mappings use public iOS16+/Android24+ APIs; older-runtime execution and
spoken accessibility remain separate acceptance requirements.

[Contract, complete API audit and evidence](tasks/native_text_line_limits_2026-11-08/README.md).
