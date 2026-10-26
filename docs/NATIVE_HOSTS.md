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

## AppBar large-title mapping — ADR-0042 stage 1

UIKit's existing navigation controller enables large titles and each route
selects `.always` (medium/large) or `.never` (standard). Sheet controllers use
the same mapping. Native title appearance and content-scroll association own
collapse; no scroll offset replay or custom title positioning is introduced.
On iOS 17+ an expanded route's direction is applied at its navigation-controller
trait boundary because UIKit can place the expanded title in the content scroll
view. Standard routes remove that override and retain their existing semantic
behavior. Runtime evidence covers iOS 26.4 and 27.0, not older versions.

Android retains one Toolbar and its MenuItems inside a native AppBar leaf.
Expanded mode wraps it in MDC 1.13's medium/large CollapsingToolbarLayout style,
with MDC's compact 64 dp action row pinned. Standalone, Dart supplies the complete
fixed 112/152 dp slot and body scroll never collapses it. Standard mode removes the
expanded wrapper and uses the existing Toolbar behavior.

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
A host geometry or prepared-window batch reads the current physical position
and derives its logical position; it must not replay the previously stored
logical position through the new insets. This applies to vertical, reverse,
and horizontal/RTL mappings. When idle, content/viewport changes still remap
the retained logical position. Explicit scroll commands and ADR-0018's
prepared-window touch protection retain their existing contracts.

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
