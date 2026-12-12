# ADR-0053 · Scaffold navigation shell and retained tab ownership

**Status:** Scoped implementation authorized by the project owner on
19 November 2026. Device acceptance and compatibility admission require
the checks below.

## Decision

Use the direct `Scaffold(body: shell, bottomNavigationBar: NavigationBar(...))`
configuration in the
[public API guide](../NAVIGATION_BAR.md).
The enclosing route and mounted shell register a single pair. Ordered
branch keys belong to the shell configuration. Destination labels and
icons belong to the bar. Retain ordinary branch Navigators under their
keys and reuse Phase 14 navigation and result lifetimes.

`NavigationBranch(routes: [...])` creates an ordinary Navigator backed by the
built-in Router. Its first route must be a concrete absolute page path and
supplies the default location. That path also identifies the branch unless
the application supplies an explicit local key. Keep branch order and
identity fixed while mounted. Existing `NavigationBranch(key: ..., body: ...)`
declarations are accepted and retain their existing scope. Supply exactly one
of `routes` and `body`, with a key required for `body`.

Path and name operations resolve in the selected Navigator's Router.
`Navigator.of(context)` inside a branch selects its local stack.
`Navigator.of(context, rootNavigator: true)` selects the enclosing app's root
stack. An incoming app link is still resolved by the root Router. Branch
routes are scoped independently. Equal default paths across branches require
distinct explicit keys. A declaration update with the same branch identity
uses the ordinary Navigator driver update policy and retains committed pages
and their results.

[ADR-0055](0055-grouped-navigation-and-compact-routing.md) extends one
route-first branch with a paired iPadOS 27 sidebar projection through
`NavigationBar.ios` and capability 9. Its section intents use the existing
Router and Navigator. Compact, standalone and earlier platform
presentations retain ordinary destinations and app-owned section links.

Dart owns the committed branch request and route stack. Natively owns
the canonical paired projection and effective Back eligibility. UIKit
and AndroidX own native presentation, transitions and accepted gestures.
No new Back dispatcher is introduced.

A selected tab can accept a reselect intent. It delivers one
`onDestinationSelected` callback and leaves its stack in place when
`goBranch` is called with the current branch. An accepted new branch
may be lazy. Programmatic selection never synthesizes a tap.

## AppBars in a paired shell

The paired Scaffold may use its ordinary `appBar` slot. A branch
Scaffold may independently declare its own AppBar. When both are
present, the shell's bar is above the selected branch's bar. Either
slot may be omitted, including in a branch with no bar at all. Branch
selection preserves the enclosing Scaffold and its native AppBar.

UIKit uses the enclosing route's existing navigation item for the shell
bar, and the selected branch Navigator's route item for the branch bar.
Android uses the existing measured Scaffold slot for the shell bar and
the branch Scaffold's slot or collapsing envelope for its own bar.
Each Scaffold reserves its own occupied geometry. The paired controller
continues to measure the selected pane in that remaining viewport,
including its local safe area. Route-local scroll selection, Back and
Search keep their existing owners. The branch's scrolling does not
supply a primary scroll view to the outer AppBar. Two Search
declarations have independent controllers and are presented by their
respective native routes under the platform's presentation rules.

Android's existing collapsing AppBar restriction with a bottom
navigation bar applies to the paired outer Scaffold. An ordinary
branch Scaffold can use its own eligible collapsing AppBar. The
existing paired restrictions on floating actions and explicit body
extension remain. This uses the existing AppBar, route and tab
projection without an additional transport field or host capability.

The ordinary iOS pane and its paired controller view use transparent
backings, exposing the enclosing Scaffold surface while its first route
prepares. Keep the UIKit-selected pane and the existing
viewport and publication timing. The branch paints its own surface when
published. The native Search pane retains its own backing.

The existing iOS route-publication guard still suppresses staged and held
events. A hosted AppBar allocation is remembered only when the existing
event dispatcher can deliver it. After publication acknowledgement, the
newly published hosted roots report their current native allocation once,
including when it was measured during staging and has not changed.

## Independent NavigationBar

The independent controlled selector for an ordinary Scaffold footer and
other finite-width layouts uses Material BottomNavigationView on Android.
The application owns selection and the sibling body. The ordinary Dart footer
measures the native bar under its offered width and reserves the result plus
the ambient bottom safe area. Material can grow the bar for large type and
adapt the destination layout in wider windows. The versioned Android
intrinsic query uses the same theme and destination configuration as the
mounted bar. Widget configuration and measurement-context updates invalidate
layout. For a standalone Android bar, Dart includes the effective local
bottom safe area once in the offered bar height. The native Material view
uses that portion as internal bottom padding, so its surface extends through
the gesture region and its destinations stay above it. An ancestor that has
consumed the safe area offers zero. Other safe-area handling follows the
existing platform contract.

Standalone iOS uses UIKit's UITabBar with ordinary items. The owner approved
its immediate UIKit selection after the stock behavior and glass comparison.
UIKit moves the indicator and accessibility selection for each enabled tap.
The app receives the intent and can update its independent body. Ignoring or
deferring that update can leave the body on the previous destination. Only a
changed `selectedIndex` supplies a new explicit programmatic selection.
Compatible rebuilds preserve the current native selection. The paired shell
keeps UIKit's preselection veto with real child content.

An enabled user tap or reselect emits one intent with the destination index.
On Android the selected styling and accessibility selection follow the app's
committed index, including when the app delays or declines a tap. A standalone
destination's `enabled: false` disables activation. A null standalone
callback disables activation for the whole bar while leaving the current
selection visible. Programmatic selection is silent and may select a
disabled destination.

The independent native view has no native body children or navigation
ownership. It uses a distinct validated property and the existing tab
intent event. Keep controls for selection and enablement changes at the
same destination positions. The standalone Android adapter uses the effective
Dart inset in place of Material's window-wide listener because this control
can sit below an ancestor that already consumed that inset. The paired
Android bar continues using Material's native window inset listener.

UIKit measures its own bar content and applies its bottom safe-area
treatment in its footer position. A pre-iOS 26 standalone footer adds
the effective bottom inset to the detached content measurement. The
mounted UIKit view lays out its tab items, badge and standard appearance
inside that full frame. Paired sizing remains with the native controller.
NATM v27 supports both sets of platform resources.

### Standalone floating-bar scroll viewport

The iOS 26+ UIKit bar overlays an eligible vertical scroll body
when directly supplied to the Scaffold footer in the bottom presentation.
This includes an ordinary destination of a detached Search controller.
The measured slot retains
its normal keyboard and floating-action exclusions. It offers the full
body viewport only along the active, single-body composition path to an
outer primary scroll candidate. Nested Scaffolds without their own bottom
chrome and the selected child of an IndexedStack can carry that path.
When a managed standard AppBar gives a grouped tab body its full
viewport, that same retained body can keep the viewport while inactive
under the same standalone clearance owner, obstruction and window
geometry. The visible branch's AppBar measures its own body only.
Replacing the selected scroll or changing the scope restores normal
layout. The inactive table releases the route's native top nomination;
the existing retained-clearance rule still independently checks the
viewport and footer obstruction. UIKit retains its scroll position
through the shared viewport.
Non-scroll bodies and generic footers retain ordinary slot geometry.
Explicit `extendBody` retains its existing generic slot behavior.
The negotiated grouped UIKit table can use this ordinary viewport through
[ADR-0069](0069-native-list-tiles-and-sections.md#ordinary-standalone-grouped-viewport).
The table's automatic system insets and measured footer supplement are
independent of native tab and AppBar scroll nomination.

The ordinary bar measures the resting obstruction. Dart translates it
into bottom scroll content padding. UIKit retains scroll interaction and
its existing automatic safe-area adjustment for an AppBar-owned scroll.
Only the part of the footer above the system bottom inset is added when
that native adjustment already includes the inset. A nested Scaffold
without a footer passes this clearance to its primary scroll even when
its managed AppBar owns top geometry. Authored scroll padding is
additive to the measured clearance. The independent
selector retains its app-controlled body, native tab interaction and
transparent touch-through outside interactive tab controls.

An eligible standalone primary scroll without native automatic insets adds
the remaining top, left and right body safe-area padding to its authored
content padding. It consumes those edges for descendants so an inner
`SafeArea` does not add them again. This uses the residual Scaffold
`MediaQuery`, including any edges consumed by an outer `SafeArea` or
managed chrome. The resting bottom obstruction keeps its existing owner.
Scroll views outside this viewport retain their ordinary padding rules.

When another eligible branch uses the same extended viewport, an inactive
nonautomatic branch retains the clearance it already applied. Retention
requires the same footer owner, measured bottom obstruction, viewport
constraints and physical side insets. The outgoing branch keeps its already
applied top padding while hidden because the shared route can publish the
incoming branch's AppBar in its top inset. The current top inset is applied
when the branch becomes visible. A change to the shared footer or viewport
withdraws retained clearance. The inactive scroll never becomes the primary
candidate. UIKit remains responsible for its scroll offset.

The detached controller owns active Search and its results viewport.
A measured top presentation keeps the existing top-slot obstruction.
The paired viewport keeps its native policy. The standalone minimization
amendment below describes its native scroll association.

### Residual safe area for ordinary page content

The Scaffold's measured body outlet consumes the residual safe area for
ordinary iOS and Android bodies. The Navigator's existing route-content
outlet provides the same policy for a bare ordinary page. A nested Scaffold,
detached presentation or native automatic-inset scroll keeps ownership of its
own viewport. For a static body, the outlet insets the content without moving
the route or Scaffold background. A directly owned nonautomatic scroll adds
the residual edges to authored content padding, preserving the scrolling
viewport. Both paths remove only the edges they consume from descendant
`MediaQuery`; a nested `SafeArea` therefore contributes its own minimum or
authored padding once. Existing bar, keyboard and accessory reservations are
measured first. Explicit Scaffold body extension and separate sheet and
overlay policies retain their existing geometry.

## Native label policy, tooltips and paired availability

The owner approved this amendment on 19 November 2026. The existing Material
bar maps `alwaysShow`, `onlyShowSelected` and `alwaysHide` to its native label
visibility modes. Null uses the theme's original Material label policy.
UIKit retains its native label behavior and accessibility names for each
value, including null. The label still names the destination in every mode.

Android destinations use the native item tooltip. Null keeps the Material
title fallback, a nonempty string supplies the tooltip, and an empty string
clears the native tooltip even when Material applies its title fallback.
UIKit has no equivalent public per-tab tooltip. It keeps its existing titles
and native accessibility behavior for all tooltip configurations.

Both bar modes accept enabled or disabled destinations. The host exposes
disabled semantics through Material's menu item or UIKit's tab item and
rejects disabled user intents before Dart calls the application. Disabling
the active destination preserves its selection and route. Programmatic
selection still accepts disabled destinations and emits no user intent.
Both rules apply to Search, including its ordinary fallback destination.

The mutation and intrinsic measurement continue using their existing
operations. A host may advertise version 1 of the optional navigation-bar
options configuration. New readers accept the previous arrays and validate
the versioned options only when supplied. Dart sends the existing form when
an older reader can preserve the requested behavior and reports unsupported
host options before transport otherwise. Omission restores the platform
default on a retained control.

The owner approved paired direction projection on 19 November 2026.
Version 1 carries the local Dart Directionality when present. The native
selector mirrors its physical order while Dart branch indices, identities
and callback payloads stay in declaration order. Omission restores the
platform direction. Older readers retain their existing native direction.

## Scoped Material appearance and standalone sizing

The owner approved the native Material mappings on 19 November 2026.
`NavigationBarTheme` scopes the admitted fields to descendant bars. Per-bar
input wins, then the bar theme, then the current app palette where it
supplies that role, then the active native default. Background tint,
elevation and indicator color configure the existing Material view in
either mode. Clearing an override recalculates the current base palette
before resolving the next override.

The standalone Android `height` offers at least this much content height
before applying local safe area. The measured Material height remains
the minimum where the parent permits it. Material still arranges its
native controls. Standalone Android `maintainBottomViewPadding` preserves
the local view padding when keyboard obstruction removes ordinary
padding. Paired sizing and keyboard behavior remain container-owned.
UIKit continues using its native height, glass or system appearance,
indicator and padding policies. The approved app accent tint remains
independent from these Android options.

## Native destination badges

The owner approved `NavigationDestination.badge` for ordinary native
destinations in both modes on 19 November 2026. It is a Natively extension
to the pinned Flutter constructor. Null removes the badge. The empty
string shows a native dot. Other strings display as supplied, including
leading zeros, subject to each platform's native display limits.

UIKit uses UITabBarItem or UITab badgeValue. Android uses BadgeDrawable's
numberless or text mode so the supplied string stays intact. Both use their
native item accessibility. Badge changes preserve native selection, item
identity and callback order. The existing negotiated metadata carries
an exact-length array of nullable badge strings. The old Search fallback
is an ordinary destination and supports these badges. The owner also
approved UIKit's special Search role after a stock iOS 26.4 probe showed
its native dot, text and removal. UIKit retains control of clipping and
the native Search accessibility title.

### Scoped badge colors

The coordinating review approved the existing scoped `ColorScheme.error`
and `onError` roles for native navigation badges. Android applies the pair
through `BadgeDrawable` and restores the native appearance when the scheme
is absent or cleared. The accent and primary roles continue to select
destination paint independently. The existing theme payload carries the
pair. Native views retain the badge value, shape, placement and
accessibility treatment.

UIKit keeps native badge paint. The docked sidebar kept its native
appearance under the public strip styling APIs. The retained compact
strip and its Search badge did not reliably update across live palette
changes on the tested UIKit releases. Admission of a UIKit color
mapping stays open. [Appearance evidence](../tasks/phase_15_ios_navigation_bar_api_proposal_2026-11-20.md#scoped-badge-tint-probe)

## First visit and failure

For an unvisited tab, commit selection with a canonical empty pane
reservation. On UIKit, install the whole tab controller and wait for
the selected child to be attached and laid out in the actual window.
The initial Navigator's publication also requires that window's scene to
be foreground active. If the pane attaches during an inactive scene,
sample it again on that scene's activation. Then offer the native viewport
to Dart and mount the initial Navigator. Setting
`selectedIndex` synchronously is insufficient evidence of attachment.
The platform's normal pane background may be visible during this
short initial preparation.

### Initial branch during an incoming UIKit page transition

The coordinating review approved this amendment on 29 November 2026
after the unchanged FreshLine sign-in flow and an independent UIKit
control reproduced the gap. UIKit deferred the first route of an
already-attached empty child navigation controller until after the
outer animation. Populating the child's first stack before containment
let UIKit attach that route and call its own appearance callback during
the outer page's first appearance.

For a newly appearing ordinary page with a prior committed page, the
initial ordinary selected pane can use its real, attached viewport in
the enclosing route's existing `viewIsAppearing` preparation. A resolved
initial request can be admitted after the actual pane and staged
Navigator frame commit. Populate the empty child navigation controller
before containment, then use the ordinary route metrics, content-ready,
publication and hosted AppBar geometry handshakes. UIKit still provides
the first route's appearance and animates the outer transition.

An unresolved branch guard still resolves on its existing schedule. No
branch route is installed ahead of policy, and a redirect still uses
its accepted destination. This amendment does not change later tab
visits, initial application startup without a prior page, existing
multi-page preparation, the dedicated Search pane or Android. The
change uses existing event and mutation shapes.

Retain the previous verified branch during first preparation. If the
new branch's initial mount fails, cancel its unpublished preparation
through existing publication or route recovery. Return the committed
selection to the previous verified branch after failure, retain its
content, report the original failure, and permit a new attempt after
the failed attempt's resources are released. Where no branch in the
shell has successfully mounted, recover through the enclosing route's
existing preparation or publication failure contract. Explicitly fault
if the prior projection cannot be proven. A late initial result cannot
restore or replace the selected key after a newer selection supersedes
it.

For a route-first branch, staged recovery uses the same exact failed
single-page replacement as a direct imperative branch. The replacement must
identify the failed Navigator. Failures before a staged page exists and
multi-page initial projections are outside that recovery contract.

The UIKit lifecycle probe on iPhone 17e, iOS 26.4, observed a real tab
controller's index change before the requested child attached. Actual
window attachment made its guide and safe-area rectangle agree.
Restoring Chats after an injected rejection preserved its original
native child and counter. The same Settings child attached on retry.
This probe checked UIKit containment, timing and geometry with injected
rejection. It did not exercise the framework's failure recovery.

## Paired native Search amendment

The owner approved a paired `UISearchTab` on iOS 26 and later. The last
paired destination can declare an `AppBarSearch` configuration with
`NavigationDestination.search`. UIKit supplies the Search role, label,
symbol, adaptive placement, editor activation and Close transition.
The application supplies the branch and its query/results behavior through
the existing search configuration. The app's selection callback still
decides whether and when to call `goBranch`.

The paired host prepares the declared search editor and results association
on the real Search pane's navigation item before accepting selection. It
retains the branch's measured viewport and route publication. The existing
search results lifecycle waits for the measured native result viewport.
The editor and its results have their own UIKit viewport. The paired host
hands off the Search branch viewport after the editor has dismissed and
UIKit still selects Search. The initial Dart route then prepares, appears
and publishes through the ordinary Navigator path. Leaving the editor for
another tab keeps an unvisited Search branch lazy. This avoids opening a
route publication while UIKit covers the pane. The selection callback and
results lifecycle keep their existing owners.
While Search is selected, UIKit owns keyboard avoidance
for the tab container and its results. The enclosing paired Scaffold keeps its
full offer so a keyboard appearance cannot resize the branch's publication
boundary during the same first-visit transaction. Ordinary branches keep
their lazy content and usual Scaffold sizing. Close and the collapsed
origin control both ask to select the originating tab while Search is
active. That request goes through the ordinary app callback and veto.
If UIKit has already begun dismissal, its transition completes normally.
On compact iOS 26.4 and 27, a collapsed prior-tab tap can remove the field
while leaving the Search controller active when the application keeps the
Search tab selected. After UIKit processes the original intent, the host
asks that same controller to dismiss through `isActive` if it is still
active and UIKit has started no transition. Accepting with `goBranch`
selects the origin. A decline leaves the Search branch visible.

During first-visit failure UIKit may report the Search pane's ancestor
presentation and transition to the staged branch Navigator. The existing
single-page discard checks still require an unbegun transaction, an
unattached page root and no owned transition or presentation. A Search
transition counts as pane-owned only when its controller and both transition
endpoints match the actual ancestor pane and its attached editor. This lets
release finish before the empty recovery candidate opens.

The declared label and adaptive icon remain an ordinary destination on
Android and iOS before 26. On those runtimes the app supplies its Search
experience when that destination is selected.

Existing abstractions inspected include the paired shell's viewport and
recovery, `AppBarSearch` and its results root, the native tab delegate, and
Phase 14 branch navigation. The native Search role needs a search owner
available at tab selection because UIKit checks that owner's navigation item
before the ordinary lazy branch appears. The prepared editor reuses
`AppBarSearch` rather than adding a second query or results lifecycle.

## Standalone detached Search amendment

The owner approved the same final `NavigationDestination.search` declaration
for a standalone bar on iOS 26 and later. A standalone native bar associates
its final destination with one canonical AppBarSearch child. Android and
older UIKit keep the ordinary item and selection callback and do not attach
this editor. The tab declaration uses the default Search entry and placement.

Dart owns the ordinary destination index and its own retained body. The bar
is the direct bottom slot of the route Scaffold. On a detached Search host,
`selectedIndex` identifies an ordinary tab and the controller opens Search
programmatically. On a fallback host, selecting the final index uses the
ordinary destination callback.

UIKit
owns launcher activation, the native editor, Close, and restoration of its
previous tab. Activating the native launcher leaves the Dart destination and
its body unchanged. The existing AppBarSearch controller, edit events, and
detached measured results root provide input, application content, activity
and disposal. The app supplies a supported semantic theme to this content.

The UIKit host contains the entire native tab controller inside the route
that owns the bar. Ordinary tabs have transparent placeholder controllers.
Search has a dedicated UIKit navigation item inside the local controller.
The Home and conversation routes continue to share the existing root
navigation controller. Ordinary route input outside native tab chrome
passes to the original body. Mount and removal follow the lifetime of the
published bar. The existing route removal path dismisses the editor when its
owning route is removed. The controller uses the app's existing brightness
and accent projection, with native keyboard and material appearance left to
UIKit. Detached results consume measured keyboard obstructions once. The
existing primary vertical scroll designation lets UIKit manage rest insets
and scroll-edge treatment in the full results viewport. Explicit Dart list
padding remains distinct content padding. Other results use the local
MediaQuery for any additional safe-area layout.

On regular iPad the native controller places its strip above the body.
The native content layout guide gives the finite top obstruction to the
Scaffold's measured slots. It reserves that obstruction once instead of
the ordinary bottom slot's height. Compact UIKit continues to use the
bottom slot. Both paths preserve the same mounted body and retain UIKit's
chrome and input.

A direct selection of the collapsed origin can remove UIKit's editor view
while leaving the controller active. Once UIKit selects an ordinary tab,
an offscreen editor with no active transition finishes dismissal through
the existing AppBarSearch lifecycle. The route-local overlay yields body
touches to the selected ordinary pane immediately.

The selected detached Search tab temporarily owns the route's chrome.
The existing route navigation owner hides the origin's actual native
AppBar and releases its safe-area reservation. Returning to an ordinary
tab or removing the local tab controller restores the origin's declared
AppBar through that owner. The same root navigation controller and item
remain retained, including for native Back after Search.

This reuses standalone bar configuration, paired native Search, and the
existing results presentation. An independent UITabBar cannot host
UISearchTab. The route-local controller gives UIKit the containment that its
Search contract requires without introducing another route or query model.
[UIKit tab and Search behavior](https://developer.apple.com/videos/play/wwdc2025/284/)

## Paired iOS presentation and minimization

The owner authorized the flat-shell slice on 20 November 2026.
`NavigationBar(ios: ...)` accepts optional `mode` and
`minimizeBehavior` as Natively-specific native composition options
(capability class B). Branch keys, callback indices, the existing paired
viewport and Search associations retain their roles. Flat presentation and
minimization require no persistent tab identifier.

`mode` supplies UIKit's `automatic`, `tabBar` or `tabSidebar` policy
from iOS 18. UIKit resolves the available presentation for the window.
`minimizeBehavior` supplies UIKit's `automatic`, `never`,
`onScrollDown` or `onScrollUp` policy from iOS 26. UIKit observes the
selected pane's eligible native primary scroll view. It drives the
transition, viewport and safe-area changes. Dart owns the declared policy
and app selection. Natively translates the policy on the existing
controller without interpreting drag state or introducing tab-selection
commands.

Omission inherits the UIKit default on a new controller. Clearing an
explicit policy restores UIKit's automatic policy on that same controller.
The previous paired implementation forced `.never`. Apps that require
the paired bar to stay expanded can explicitly request `.never`.
Pre-iOS 18 uses existing flat presentation, and iOS 18–25 uses an expanded
bar. Android continues to use its native Material bar with all destinations.
An applicable explicit option requires iOS host metadata version 2.
The independent selector and its detached Search controller keep their
existing presentation and scrolling contracts.

This amendment covers flat paired tabs. The following amendments set out
the standalone policies and paired prominence. Groups, customization and
hosted accessories require separate decisions.

### Paired footer declaration

The owner approved `NavigationBar.ios` as the sole public declaration on
20 November 2026. The direct Scaffold pairing reads the footer's
`IOSNavigationBarOptions` and forwards the value to the existing paired
projection and metadata. To migrate a previous shell declaration, pass
its `mode` and `minimizeBehavior` to the paired footer.

Android uses its existing Material presentation. Paired mode uses the
flat fallback before iOS 18. Standalone mode and minimization use the
expanded flat fallback before iOS 26. Empty options apply no policy.

### Approved standalone minimization

The owner approved production standalone minimization on 20 November
2026 as capability class B. An explicit minimization policy on iOS 26+
uses a route-local UIKit tab controller. Ordinary panes are placeholders
and the existing native Search pane is optional. The body, IndexedStack
and root Navigator remain in the route. The independent selector without
an applicable request retains its original path. Clearing the policy
restores that path, or the existing expanded detached Search presentation.

The direct Scaffold footer names the first eligible outer vertical
primary scroll in its visible body. Discovery skips hidden IndexedStack
branches, nested scrolls and separate presentation roots, and supports
the same body with or without a managed AppBar. The host uses the scroll
only for observation on the visible ordinary pane. Existing AppBar,
scroll insets, native selection, app callbacks, Search and outer Back keep
their owners. The association clears when there is no eligible scroll or
the pane or route loses ownership.

[ADR-0056](0056-standalone-hosted-primary-scroll.md) extends this mapping
for one already-nominated automatic-inset scroll in a direct compact iPhone
route using `.onScrollDown` on iOS 27 with capability 11. The selected pane
may physically host that scroll once the route is published. Dart retains
the body and its Navigator. All other cases keep the sibling observation.

The iOS navigation bar options capability is version 3. Standalone
metadata version 3 adds `iosMinimizeBehavior` and optionally the positive
canonical scroll node ID `iosPrimaryScroll`. Host validation requires
the existing scroll type under the same route and refuses nested-scroll
references. Paired metadata stays at version 2. Android and earlier iOS
use the documented fallback and send no standalone iOS metadata.
An applicable request on an older host reports a capability error.

### Approved standalone obstruction on iOS 26 and later

The independent bar may use UIKit's controller mode on iOS 26+ with
navigation bar options capability 4. The route-local overlay converts
UIKit's content guide into the route viewport and intersects the two
rectangles before deriving physical edge distances. Native points are
logical points. UIKit owns hit routing and the transition. Dart consumes
one obstruction source with the ordinary route and Scaffold layout.
The versioned event and reset are specified in the ABI. Before iOS 18
mode keeps the flat fallback. On iOS 18–25 standalone mode uses the
existing expanded native flat bar with these per-option meanings:

- Omission retains the ordinary standalone selector.
- `.automatic` matches omission for the current ungrouped destinations.
  UIKit's automatic presentation can choose a sidebar for grouped tabs.
  The standalone declaration has only a flat list.
- `.tabBar` requests a flat bar. The independent UIKit bar supplies that
  presentation using the legacy standalone placement.
- `.tabSidebar` uses the owner-approved expanded flat fallback while
  standalone sidebar geometry is unverified on these releases.

Every case retains destinations, immediate UIKit selection, app callbacks
and the standalone body. Minimization retains its own availability rule.
Native acceptance on iOS 18–25 remains open. These mappings apply to the
standalone bar. [UIKit automatic mode](https://developer.apple.com/documentation/uikit/uitabbarcontroller/mode-swift.enum/automatic) · [UIKit tab bar mode](https://developer.apple.com/documentation/uikit/uitabbarcontroller/mode-swift.enum/tabbar)

### Standalone containment evidence

The proposed standalone mapping keeps the canonical body and IndexedStack
in the route. The route's Navigator remains the owner of interactive Back.
UIKit owns the visible tab, collapse, sidebar and Search presentation.
The existing standalone selection contract keeps the app's body index and
its callback distinct from UIKit's immediate visual selection.

The stock probe established a public cross-containment association on
iOS 26.4. An active ordinary tab pane can observe the route's real sibling
scroll via `setContentScrollView(_:for: .bottom)`. A first framework
proof uses the existing primary-scroll projection and detached controller.
For an ordinary bar with an applicable policy, it tries the same
route-local controller with only ordinary placeholder panes. The
association is removed on pane or route release and follows the app's
visible body after an accepted selection. No body reparenting is proposed.
[Stock containment evidence](../tasks/phase_15_ios_standalone_tab_containment_2026-11-20.md)

The approved amendments above define how the direct Scaffold nominates
the sibling scroll and consumes UIKit's route-local obstruction. The
controller mode API begins at iOS 18. The layout guide used by this
mapping and the minimization API begin at iOS 26. The standalone flat
fallback on earlier releases has a separate runtime acceptance check.

## Projection and acceptance

Reuse canonical native roots and publication ownership from ADR-0025,
ADR-0026, ADR-0027, ADR-0028 and ADR-0045. On iOS the controller occupies
the paired Scaffold area. On iOS 26 and later, offer the selected UIKit
child's actual bounds as the drawable viewport. Its safe area and content
layout guide describe the unobscured area for resting content. A direct
branch Navigator's page can designate its vertical primary scroll through
the existing ADR-0042 mapping. UIKit adjusts this
scroll for its safe area and owns the scroll edges. Dart passes the app's
declared content padding to the designated scroll. Non-scroll routes receive
measured safe-area data for ordinary layout. Pre-iOS 26 keeps the existing measured tab-overlap
geometry pending device acceptance. Android keeps the ordinary Material
footer and bounds the branch viewport to its measured occupied height.

Before a covering Android route is released to presentation, Back
belongs to the previously eligible visible presenter or the platform.
A covering route gains authority at content-ready begin, before
releasing postponed entry. Restrict fresh Back guard admission to the
current effective owner. Preserve a gesture already accepted by that
guard until its own terminal callback.

For an Android page preparation that fails with one previously
committed visible page and one unbegun incoming page, Dart correlates
the failure with the active transaction, presentation and measured
generation. Extend NAVIGATION with a versioned preparation-failure
control carrying the existing transaction identity and the failed
presentation and generation. The command-only failure path is permitted
ahead of the layout barrier, with the last committed native snapshot as
its base. The host validates the exact pending page and removes only its
prepared native entry. It emits the existing rolled-back result after
proving the prior projection and restoring its input. Existing command-only
acknowledgement and release complete the transaction. Stale commands
cannot affect a later presentation. This failure control does not
broaden the scope to an unverified sheet or multi-page rollback.

Admit the public surface only after the paired selection, first-mount
failure, canonical attachment, branch and outer Back, geometry and
availability are exercised through the normal framework entry points.
See the [Android Back evidence](../tasks/phase_15_android_branch_tab_back_probe.md)
and [preparation evidence](../tasks/phase_15_android_tab_preparation_back_probe.md).

### Approved paired iOS 27 tab prominence

The coordinating Navigation API review approved the paired flat-shell mapping
and capability version 5 before implementation. The direct footer declares
`IOSNavigationBarOptions.prominentDestinationIndex`, using the existing
zero-based destination order. The index must address an ordinary tab. A
negative or out-of-range index and the native Search declaration are invalid
on every platform. Earlier iOS and Android retain the ordinary
destination. The standalone amendment below defines the independent
selector's ownership.

On iOS 27 and later, paired shells initialize modern UIKit tabs for every
pane, including configurations without Search or explicit prominence. Natively
reuses the pane's session-local root identifier for the tab. Programmatic
selection and the native preselection delegate continue to use canonical
branch indices. A change to prominence updates the controller property in
place. Clearing the value restores the native default, including automatic
emphasis of an eligible Search tab. The request itself emits no selection
intent. UIKit owns geometry, interaction, and where prominence takes effect.
Persistent identifiers, groups, customization and viewport ownership are
outside this amendment. [UIKit prominence](https://developer.apple.com/videos/play/wwdc2026/278/?time=653)

### Approved standalone iOS 27 tab prominence

The coordinating Navigation API review approved standalone prominence
through the existing route-local controller and capability version 6.
An applicable request on the direct Scaffold footer can create that
controller by itself. Its ordinary placeholders carry the existing
destination indices. The app retains its sibling body and root route,
and UIKit selects enabled tabs immediately. Updating prominence does
not request a different selection or report a destination intent.

With the last applicable controller policy cleared and no active
Search association, the ordinary native bar resumes using its last
remembered native selection. If mode, minimization or Search still
requires the controller, clearing restores UIKit's default on that
controller. Default Search emphasis remains available. Prominence by
itself does not request scroll minimization or sidebar mode. The
existing mode and scroll observations still own their respective
geometry. Android and pre-27 iOS keep their existing native selector,
and apply the same ordinary-destination validation.

### Approved paired persistent Search

The coordinating Navigation API review approved an optional
`IOSNavigationBarOptions.automaticallyActivatesSearch` on the direct
Scaffold footer. Omission or `true` preserves the current launcher.
Explicit `false` on iOS 26 and later requires the paired final
`NavigationDestination.search` and projects UIKit's
`UISearchTab.automaticallyActivatesSearch = false`.

The existing app selection callback and `goBranch` own acceptance.
Selecting the Search branch by a native tap or programmatically
displays its ordinary browse route through the existing pane viewport.
The host skips the launcher-only wait for editor dismissal before mounting
that route. UIKit still owns editor presentation and the keyboard while
Search is selected. An explicit native search entry or the attached
`AppBarSearchController` opens the editor. The existing search results
viewport and query lifecycle apply. Dismissal leaves the Search branch
selected, and Back in the browse route uses its existing Navigator.
A compatible update applies the policy on the existing tab without
initiating selection or synthesizing a search interaction.

Older iOS and Android keep the authored ordinary destination. The app
provides a usable search entry on that browse route. Applicable paired
requests require host capability version 7.

### Approved standalone persistent Search

The coordinating review approves the same explicit `false` for the final
Search destination of a direct standalone Scaffold footer. The final index
is an authored selection and uses the existing standalone app intent and
`selectedIndex` contract. The app's body, branch state and enclosing
Navigator remain owned by the route. Passive Search browse allows hits to
the same app body and AppBar. This mode uses the same route-local UIKit
controller and editor/results owner as detached Search.

The attached AppBarSearchController opens the editor when the Search
destination is selected. A caller at another destination first selects
the authored browse index. Only editor presentation takes over top chrome
and input. Native dismissal restores the same browse index, app AppBar
and input without a selection callback. When the app commits a different
branch during editing, the host waits for UIKit's completed dismissal
before selecting the latest authored index in the tab controller. Dart
still owns that index and its browse state. Existing route retirement
owns editor and results teardown. There is no separate browse Navigator or
copy of the app body. The UIKit accessory keeps its existing allocation
and content owner. The bounded hosted-scroll placement applies to
ordinary panes only. Passive Search browse retains its app scroll.

The standalone persistent Search capability is independent of both the
main navigation options tier and the paired Search capability. Explicit
false on older hosts, earlier iOS and Android projects Search as an
ordinary authored tab. Apps provide a usable authored search entry on
that path. Omission and true keep the detached launcher contract. When
changing back to launcher policy, the app commits an ordinary index.
Paired selection, ownership and wire behavior stay under the paired
decision above.

### Approved paired bottom accessory

The coordinated review approved one retained `UITabAccessory` through the
paired footer on iOS 26 and later. The [slot contract in
ADR-0045](0045-native-subtree-hosting-for-appbar-composition.md#paired-uikit-bottom-accessory)
defines placement, allocation, retention and fallback. The accessory is
independent of the selected branch, Search, prominence and minimization
policy. Native absence and temporarily hidden placement do not create a
different body layout owner. The native host reports the UIKit allocation
and placement to the same detached root. Removing the builder detaches
the accessory before releasing its native root and its event association.

The coordinating review approved the same builder and accessory root
for the direct standalone Scaffold footer on iOS 26 and later with host
capability 10. The existing route-local tab controller installs UIKit's
slot with or without a detached Search launcher. The Scaffold retains
its body, selection owner and Navigator. The overlay forwards accessory
hits only within the hosted content. UIKit supplies the additional
resting clearance from its actual allocation. Standalone uses the last
ordinary regular allocation for resting bottom clearance through inline,
hidden and Search placement. When UIKit changes the allocation in Search,
the same root lays out at the new bounds. The overlay accepts the hosted
descendant only if UIKit hit testing reaches it. Removing the builder
clears the allocation and detaches the root. Hosts below 10 omit this
standalone UIKit slot and preserve the ordinary footer.

[ADR-0058](0058-legacy-ios-bottom-accessory.md) adds a legacy regular
placement with host capability 12. Standalone reserves it within the
ordinary footer. Paired reserves it in the selected pane viewport. Both
reuse the existing detached root and retain the stock bottom selector.
The iOS 18 capability-13 amendment in ADR-0058 separates the drawable
viewport from the resting clearance for an eligible primary scroll.
