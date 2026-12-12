# Proposed ADR · Scaffold navigation shell and retained tab ownership

**Status: Proposed for owner review · 19 November 2026 · Base `9760e5d6`**

The same Dart shell should work with a real UIKit tab controller and an
Android Material bottom navigation view. Both platforms keep their
existing Phase 14 route owners. The explicit shell supplies the missing
relationship between a destination, a retained branch and the Scaffold
bottom slot.

## Proposed Dart API

This is the proposed call site for the existing router's home page.
Application widgets `ChatsPage` and `SettingsPage` supply the branch
screens. The proposal adds the shell and Material-style declarations
shown here.

```dart
final homeRoute = NativeRoute<void>(
  path: '/home',
  builder: (context, state) {
    return NavigationShell.builder(
      branches: [
        NavigationBranch(
          key: const ValueKey('chats'),

          body: Navigator(
            onGenerateInitialRoutes: (_, _) => [
              NativePageRoute<void>(builder: (_) => const ChatsPage()),
            ],
          ),
        ),

        NavigationBranch(
          key: const ValueKey('settings'),

          body: Navigator(
            onGenerateInitialRoutes: (_, _) => [
              NativePageRoute<void>(builder: (_) => const SettingsPage()),
            ],
          ),
        ),
      ],

      builder: (context, shell) {
        return Scaffold(
          body: shell,

          bottomNavigationBar: NavigationBar(
            selectedIndex: shell.currentIndex,
            onDestinationSelected: shell.goBranch,

            destinations: const [
              NavigationDestination(
                icon: Icon.adaptive(
                  material: Icons.chat_bubble,
                  sfSymbol: SFSymbols.bubbleLeft,
                ),
                label: 'Chats',
              ),

              NavigationDestination(
                icon: Icon.adaptive(
                  material: Icons.settings,
                  sfSymbol: SFSymbols.gearshape,
                ),
                label: 'Settings',
              ),
            ],
          ),
        );
      },
    );
  },
);
```

The existing `Router` can include `homeRoute` in `routes` and use
`/home` as `defaultLocation`. The shell configuration supplies the
ordered, keyed branch Navigator bodies. The bar declares labels and
icons once. `NavigationShell.builder` proposes an internal mounted
owner which hands the builder a `NavigationShell` body widget. The
body exposes `int currentIndex` and `void goBranch(int index)`. A
`NavigationBranch` takes a required `LocalKey key` and `Widget body`.
Selection starts at the first configured branch. A local push uses
`Navigator.of(context)`. An app-wide push uses
`Navigator.of(context, rootNavigator: true)`.

This preserves the familiar composition of a branch body plus a
controlled bar. The existing Natively `RouterDriver` returns one
hierarchy for a location. The first slice places the shell in one
ordinary route and uses the existing local Navigators. Routing an
incoming URI into a particular branch, publishing branch URLs, and
restoring a branch by location would require a separate extension to
the router contract.
[go_router stateful nested navigation precedent](https://pub.dev/documentation/go_router/latest/topics/Configuration-topic.html#stateful-nested-navigation).

### Association through direct Scaffold slots

One mounted Scaffold recognises a direct `NavigationShell` body
and a direct `NavigationBar` footer from the shell builder. The body
carries a private identity for its mounted owner and the enclosing route.
The two declarations together are the opt-in to a paired native shell.
Scaffold validates that the body belongs to the live owner in that route,
there is only one paired Scaffold for that shell, the destination count
matches the configured branch count, and the bar's `selectedIndex`
agrees with `shell.currentIndex` for the same update. The ordered branch
key at each position is the destination's routing association. Matching
that order to the intended labels and icons is the caller's responsibility.

The footer needs no public shell handle and the framework never
interprets `onDestinationSelected` to find a router. A custom handler
can decline, defer, or forward the intent. When it calls
`shell.goBranch(index)`, the shell resolves the index against its
configured branch keys and preserves the other stacks. A different
committed key updates the body and selection together through the
host. Direct pairing only applies to these typed slots. Arbitrary
wrappers, multiple bars and independent destination ordering would need
new evidence for an explicit binding. No public binding is proposed
for the direct case.

An ordinary bar over an arbitrary body remains a separate
composition candidate, with `IndexedStack` optional for ordinary
bodies. `IndexedStack` excludes native route presentations.
`Scaffold` and `Navigator` constructor signatures stay as they are.

### Selection, reselect and first visit

For a tap on another destination, the native listener emits one intent
and vetoes direct selection. A later committed change updates the
highlight and visible body. Declining leaves both at the prior
destination. Programmatic selection emits no intent. A null callback
leaves selection app-driven.

The pinned Flutter bar invokes `onDestinationSelected` on an enabled
destination even if it is already selected. Propose one reselect
intent on each platform and verify the actual paired native callbacks,
including Android's item-reselected path and UIKit's selected-tab
path. Calling `shell.goBranch(shell.currentIndex)` keeps the existing
stack. Pop-to-root, scroll-to-top, and an API to reset the current
branch are outside this proposal. Do not admit the reselect contract
until it can deliver one callback and preserve the stack.

Previously visited branches retain their real content and native
identity. On first visit, UIKit must attach the selected child before
its Navigator can mount. The selection and pane reservation can be
committed together. The native background might show until the first
route is ready. Approve that behavior and define first-route failure
before admitting it. Eager off-window preparation and an instantly
ready first body have no verified mapping.

### Flutter API fidelity for the proposed bar

Verified against Flutter **3.47.2** / Dart **3.13.2**, framework revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`, using its local
`packages/flutter/lib/src/material/navigation_bar.dart`. The shell
API is Natively-specific. The following classifies the Flutter bar
and destination constructor parameters and corresponding properties
for review. Proposed admission remains conditional on native evidence.

| Baseline surface | Classification for this slice |
| --- | --- |
| `NavigationBar.key`, `selectedIndex = 0`, nullable `onDestinationSelected` | Proposed now. Verify controlled selection, reselect, and native retention. |
| `NavigationBar.destinations` | Proposed now with baseline `List<Widget>` surface and validation for two to five `NavigationDestination` widgets. Arbitrary destination composition and additional items have no approved cross-platform mapping in this slice. |
| `NavigationBar.animationDuration`, `elevation`, `shadowColor`, `surfaceTintColor`, `indicatorShape`, `height`, `overlayColor`, `labelTextStyle`, `labelPadding` | Not proposed for admission. The owner-controlled chrome has no demonstrated common mapping for those Flutter controls. |
| `NavigationBar.backgroundColor`, `indicatorColor`, `labelBehavior` | Deferred to native bar appearance and item availability research. Candidate platform styling must preserve native rendering and item behavior. |
| `NavigationBar.maintainBottomViewPadding = false` | Deferred to paired keyboard/inset policy. The default constructor does not claim Flutter keyboard placement behavior. |
| `NavigationDestination.key`, `label`, required `icon` | Proposed now. The Flutter-shaped `Widget` input is validated as an existing `Icon.adaptive` with both platform resources and default presentation options. Arbitrary composition and explicit icon appearance options have no approved paired mapping in this slice. |
| `NavigationDestination.selectedIcon`, `tooltip`, `enabled = true` | Deferred to destination appearance and availability. Native selected image, tooltip and enablement paths need cross-platform evidence, including accessibility and programmatic selection. |

Intentional deviations include native appearance, bounded destination
counts and content, and the paired bar's authority under this shell.
[Flutter NavigationBar API](https://api.flutter.dev/flutter/material/NavigationBar-class.html),
[Flutter NavigationDestination API](https://api.flutter.dev/flutter/material/NavigationDestination-class.html).

The bounded first slice uses one shell in a full-screen page, two to
five branches in fixed mounted order, and page routes inside each branch.
Validate the two- and five-item limits on both platforms. Allow compatible
label, icon and body changes. Insertion, removal or reorder of retained
branches, nested shells, drawers, sheet or modal routes within the shell,
custom or independently sized paired footers, `extendBody`,
`extendBodyBehindAppBar`, floating actions, collapsing parent AppBars
and keyboard-visible shell layout remain outside first-slice acceptance.
Older runtimes require a native geometry fallback with evidence or a
separately approved capability contract before public admission.

## Canonical registration and attachment

The mounted Scaffold owns pair registration. The direct shell body
supplies its private mounted identity, which stays stable across
compatible rebuilds. The direct bar supplies appearance and the
selection callback. Scaffold binds the pair to the enclosing route
presentation and consumes the declarations once. The mounted owner and
ordered branch keys are authoritative. View references, labels,
callback identity and the current index supply no ownership evidence.
On iOS the pair projects one host for the whole tab controller.
On Android it projects one branch host and one ordinary Material bar
leaf as siblings. Menu-item tags map to branch keys within that shell.

Use the existing engine and one native registry. Each visited iOS branch
uses a keyed `NativePresentationRoot`-style reservation. The
`NativeControlRootElement` materialises it with no ordinary visual parent
and local origin zero. Publish a validated shell-to-branch association with
the registered root ID. The host allocates the UIKit tab children,
registers the association to the actual route's controller, then binds
the root initially with no competing parent. Dart descendants use the
ordinary frame, property and child mutations beneath the root. A
branch's own Phase 14 navigator container is an ordinary descendant;
its page roots remain owned by Phase 14 and are installed by the
navigation adapter. Android can use ordinary canonical pane children
because the bar does not own their structural attachment. Both platforms
use native visibility/input eligibility for the selected branch alone.

Stage associations and owned roots with their enclosing publication.
Validate that each branch root belongs to the matching route and shell,
is registered, has a unique owner, and has no competing ordinary
parent. A staged root cannot take input or Back. For an already visited
tab, publish selection with its matching retained body ready. On first
visit, publish selection and the canonical pane reservation together.
Wait until UIKit attaches that child to the actual window, measure its
viewport, then mount the Dart body and its initial Phase 14 route.
The child may show its native background during this preparation. A
first-time Navigator cannot be required to be drawable before UIKit
attaches its tab, and this draft does not promise instant first content.
Approval of that first-visit behavior and a test for clean failure are
required. A late or superseded body cannot reveal another tab. Keep the
controller and root while the route
is covered or the tab is inactive. Initial attach, restoration and detach
use the platform containment API. On retirement, wait for Phase 14
descendants to reach their existing release boundaries, then detach and
clear the shell association before the ordinary registry release. Abort
frees only the staged association and leaves any previously published
shell attached. No view is moved after ordinary insertion. Reuse the
detached root, association, native measurement and publication patterns
from ADRs 0025–0028 and 0045. Audit whether existing transport forms can
validate the required IDs, role and generation before choosing an ABI
extension. No new wire form is approved by this draft.

## Geometry and inset ownership

The bounded iOS geometry is a compact portrait controller with a
bottom bar and no keyboard. Dart Scaffold places one tab-controller
envelope `E` at the union of its body and bottom roles, below the
existing top allocation and through the Scaffold bottom. Work from
actual route-local bounds after any enclosing navigation chrome. The
first acceptance case has no shell-wide Scaffold AppBar. The branch
pages can use their existing standard AppBars, within their local
viewport. A later combination with a shell-wide standard AppBar must
use its established managed route geometry and count its occupied area
once.

On iOS 26+, use the public `UITabBarController.contentLayoutGuide`
after the controller is attached and laid out. Convert the guide
rectangle and the selected child's effective bounds to the shell
coordinate space. Offer their intersection with `E` as the body
viewport `V`. Assign a native pane host exactly `V` in child-local
coordinates and lay out its Dart presentation root tightly at
`V.size` with local origin zero. The controller owns the tab bar and its
bottom safe segment. There is no separately sized Dart footer on iOS.
Do not subtract a tab-bar height from `V` again. Rebase the enclosing
residual safe-area intervals into `V`, accounting for only the overlap
with each edge. Intersect with the child's actual safe area for any
additional exclusions, with no double-counting across either source.
If the viewport already ends above the bar and bottom system strip,
body `padding.bottom` and `viewPadding.bottom` for those strips are zero.
Preserve unconsumed top and side insets. All rectangles must be converted
through their owning views, with a real window attachment. An empty,
detached or changing offer is a deferral and cannot establish drawable
publication. Geometry changes use ordinary relayout, not pane or
controller replacement.

The installed UIKit header declares `contentLayoutGuide` from iOS 26.
For older iOS the candidate is the actual child viewport clipped by the
measured occluding real tab bar in compact portrait, with residual safe
area rebased in the same coordinates. The contract needs device evidence
that an already-short child body does not reserve the bar again and a
full-height child cannot place content underneath it. No hard-coded
height or unrelated selector can replace essential tab content.
[UIKit tab controller](https://developer.apple.com/documentation/uikit/uitabbarcontroller),
[UIKit safe-area insets](https://developer.apple.com/documentation/uikit/uiview/safeareainsets).

On Android the actual Material bar's occupied height, including any
bottom system strip it consumes, supplies `D` to ordinary measured
Scaffold slot layout. With no keyboard, the bar starts at `H - D` and
the branch pocket ends there. The branch consumes the corresponding
bottom insets once. Qualify bar fitting and native insets at the actual
width before admission. Natively owns the structural branch pocket.
Material owns item layout and rendering.

## Back and failure boundaries

Dart owns the selected key and requested route. Natively owns canonical
pane eligibility. UIKit and AndroidX own accepted gestures and native
transitions. The Android filter limits the existing primary Fragment
choice to the active, effectively presented branch and its enclosing
visible navigator. At a branch root, use the visible outer owner if it
can pop, then the platform fallback. Never use an inactive branch as
history. Keep the existing terminal guard for its original purpose.
Make it eligible for fresh input only while its owner is eligible and
preserve a gesture it has already admitted until its terminal callback.

Before a covering destination is ready, its prepared native entry must
not establish authority. The previous visible tab remains eligible
until actual presentation release. A successful covering route takes
authority at the existing content-laid-out and begin boundary,
immediately before releasing its postponed entrance. A settled root
pop restores the same selected branch, bar and normal Back authority.
The [Android Back probe](phase_15_android_branch_tab_back_probe.md)
establishes the ready and settled handoff on the tested emulator.

Failed preparation must prove restoration of the prior native
projection or fault explicitly. Keep the previous committed selection,
branch identities, results and eligibility until restoration is proven.
The failed outer push completes with one failure, with no successful
settlement or synthetic Back. An owned gesture keeps its accepted
native terminal boundary. The
[preparation probe](phase_15_android_tab_preparation_back_probe.md)
verified that an unready Fragment faults when it receives Back, and
that Android recovery works with the existing `rolledBack`
settlement, command-only acknowledgement and release once the
matching Android failure is recorded in Dart. The tested rollback
removed only the unready outer entry and verified the prior projection.
It recovered both before and after a real Back on Settings.

The production proposal is to extend existing destination-failure
correlation for the bounded Android page case and add one
transaction-scoped preparation-failure control if needed. Run the
control before attempting failed layout again and keep the previous
committed snapshot. Correlate epoch, navigator ID, transaction ID,
base revision, failed presentation ID, current metrics generation
and a numeric failure code. Host admission checks the same
preparing transaction, generation and one unbegun incoming page.
An identical retry is idempotent. Stale or superseded requests cannot
affect the current native stack. The platform verifies prior
presentation order, attachment and eligibility before emitting
`rolledBack`; an unprovable prior projection faults explicitly.
Do not infer failure from timeout, focus or a hidden view. The current
wire has no dedicated request. The test-only failure trigger proves the
recovery, while automatic transport and admission require owner approval
and integration tests.

## Review and acceptance

- Approve direct `Scaffold(body: shell, bottomNavigationBar: NavigationBar(...))`
  pairing, stable branch keys, and caller-owned destination order.
  Review standalone bar admission separately.
- Approve the native ownership and geometry contract, including the
  existing Back and lease cleanup boundaries, before changing code.
- Verify normal registry projection, two and five destinations,
  controlled selection and reselect, branch identity, first attached
  visit, cover and restore, staged abort, and actual body guide/insets
  versus safe-area consumption.
  Older-runtime availability and keyboard-visible behavior are
  specific acceptance gates. The earlier UIKit harness manually
  attached real Dart panes. It did not test canonical association or
  the proposed viewport algorithm.
- Compare the actual Android root transaction at pre-readiness, failed
  preparation, release and native Back settlement. Reserve admission
  for behavior backed by real native evidence and scoped independent
  tests. Record deferred behavior separately from behavior with no
  approved mapping.

Relevant accepted contracts are
[ADR-0023](../adr/0023-native-navigation-and-routing.md),
[ADR-0025](../adr/0025-scoped-navigator-retirement.md),
[ADR-0026](../adr/0026-coherent-native-replacement-publication.md),
[ADR-0027](../adr/0027-native-staging-and-publication-abi.md),
[ADR-0028](../adr/0028-platform-native-terminal-outcomes-during-publication.md),
and [ADR-0045](../adr/0045-native-subtree-hosting-for-appbar-composition.md).
