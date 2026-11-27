# Android branch-tab Back ownership

**19 November 2026 · Natively `9760e5d6` · Preimplementation evidence**

Follow-up evidence covers
[Back before readiness and after a preparation failure](phase_15_android_tab_preparation_back_probe.md).
The [proposed shell ADR](phase_15_navigation_shell_proposed_adr.md)
defines the paired API and canonical geometry for review.

System Back can stay on the existing Phase 14 AndroidX path. The host
needs the committed tab selection and the native full-screen coverage
relationship when it chooses the primary Fragment. The disposable
eligibility change fixed the settled-state cases on Android 17.

## Compared on the running Pixel 9 Pro Fold

The only device used was the already-running `emulator-5556` (Android 17,
API 37, build `CP41.260831.007/16416850`). It was on the launcher when
checked and there was no active instrumentation. The Counter fixture
used Flutter Zero generation `c61ae743ad8`, AndroidX Activity 1.10.1,
Fragment 1.9.1, MDC 1.14.0, target SDK 36 and display 0.

The fixture ran ordinary Dart `Navigator` and `NativePageRoute` for the
app stack and each keyed branch. A real Material `BottomNavigationView`
sat in the generic Scaffold bottom slot. Its item listener delivered an
intent to Dart. One scratch adapter sampled the committed Dart selection
and projected the checked item and pane visibility. First visit mounted
the selected branch from a fixture control outside the branch being
replaced and after the outer navigator's initial publication had settled.
The same fixture ran both configurations. Only the correction applied a
selection/coverage filter before the existing primary-fragment resolution.

Host observations included the real primary fragment, each child
`FragmentManager` back-stack count, its actual AndroidX callback's
`isEnabled` (read-only debug reflection), the activity dispatcher
`hasEnabledCallbacks()`, and the existing Phase 14 terminal Back guard.
System Back came from Android input on display 0. Every accepted pop went
through the existing FragmentManager listener and Phase 14 transaction
and settlement. There was no fixture Back callback or Dart pop button.
Dart counted completed push futures and retained counters and State
serials. Native button, bar, owner-fragment and child-manager identities
were taken from running objects.

Depths below are outer / Chats / Settings. Chats started with a retained
list and conversation, both with counter 1. Settings had its own retained
root and optional detail, each with a counter changed to 1.

| Case | Current host | Disposable filter |
| --- | --- | --- |
| Settings root, hidden Chats conversation, `1/2/1` | Chats was primary with its child callback enabled. Back silently popped hidden Chats to `1/1/1`. The Dart Chats future settled once while Settings stayed selected. | No primary candidate and no enabled dispatcher callback. Back left the fixture via the platform fallback with no branch settlement. The last app observation remained `1/2/1`. |
| Settings detail, both branch details retained, `1/2/2` | Primary was null and both child callbacks were disabled. Back left the foreground with neither branch popped. | Settings was primary and its callback alone was enabled. Back gave `1/2/1`. Settings settled once and recovered the same Settings root button and counter. Chats remained at depth 2 with zero settlements. |
| Full-screen app route over the shell, `2/2/2` | Primary was null and the dispatcher had no enabled callback. Back left the foreground with no root settlement. The same failure also reproduced at `2/2/1`. | Root was primary with its child callback enabled. Back gave `1/2/2`. The root future settled exactly once. The same native bar returned with Settings selected, the same Settings detail button and counter, and Settings primary again. |
| Back and switch after root pop | The current host could not reach this sequence through Back from the cover. | Back popped only Settings a second time. Switching to Chats restored the same conversation button, counter, owner and manager. Back then popped only Chats and restored the original Chats State and counter. Settings returned with its original root button and counter. Final settled futures were outer 1, Chats 1, Settings 2. |

At Settings root, the intended ordinary policy is to defer to the enclosing
visible navigator if it can go Back, then to the platform if no eligible
navigator can pop. Hidden tabs never provide fallback history and Back does
not implicitly select another tab. In this shell-launched key-event test,
the platform fallback left the fixture's foreground and the window-manager
log reported an Activity finish. Android documents moving a root launcher
task to the background on Android 12 or newer under ordinary launcher
conditions. This run establishes the absence of a hidden route pop. It
does not promise that every entry path or Back modality finishes or keeps
the task warm.
[Android task Back behavior](https://developer.android.com/guide/components/activities/tasks-and-back-stack#back-tap).

## Smallest tested change

Start with the existing `NativelyAndroidHost.refreshPrimaryNavigationOwner`
candidate path. The scratch filter excluded Navigators descended from the
inactive pane and Navigators on lower committed pages covered by a
full-screen outer page. All prior committed-depth, staged-publication and
publication-hold eligibility checks remained. It used registered pane node
IDs and canonical ancestry. For a presented route root, the traversal
could follow its known Phase 14 owner when the ordinary parent edge was
absent. The scratch hook applied only to the opt-in fixture.

The existing host could still choose the eligible Fragment through
`FragmentManager.setPrimaryNavigationFragment`. This delegates real Back
execution to AndroidX. One underlying branch can retain a native back
stack entry while its actual AndroidX callback is disabled. Choosing the
last tapped view, using `View.isShown`, or selecting the single nonempty
stack would all miss cases here. Visual retention and authority to handle
Back are separate.
[AndroidX primary navigation Fragment](https://developer.android.com/guide/fragments/fragmentmanager#special-considerations).

## Transition boundaries

- **App-wide entry.** Waiting for the committed Phase 14 depth is too
  late for demoting the covered branch. While the outer child manager
  already had one native Back entry and the cover was entering, outer
  Dart/host depth was still 1. Settings remained primary. A System Back
  popped Settings under the cover. The final depths were `2/2/1` and only
  Settings settled. The narrower successful correction refreshed
  primary ownership at `NativelyRouteFragment.releaseWhenLaidOut`,
  after Phase 14 begin and the layout/readiness checks, immediately
  before releasing postponed entry. It selected root only with the
  expected real AndroidX entry. A fast key event and a separate edge
  gesture were triggered while the outer committed depth was still 1.
  AndroidX began the actual root pop after the app push had settled.
  Both runs ended at `1/2/2`, with one outer result and zero branch
  results. The timing fixture used a longer entrance animator to
  widen the native transition window. This tests the handoff at the
  chosen boundary and leaves Back before content readiness and
  failed preparation open.
- **Repeated Back while a branch pop settles.** A second key event was
  delivered while Settings' native stack entry was gone and its existing
  Phase 14 terminal guard was enabled. The task stayed foreground.
  Settings settled once, Chats stayed at depth 2, and the guard released.
- **Tab change with an outstanding guard.** During the same window, a
  programmatic Dart change selected Chats, without a Material tap
  callback. Chats became primary and its child callback was enabled, but
  the still-enabled Settings guard consumed the next fresh Back.
  Chats stayed at depth 2. A second disposable change scoped the existing
  guard's eligibility for fresh input to the same active presentation.
  Settings was still settling and its guard stopped being eligible.
  The next OS Back reached the actual Chats fragment callback. The
  two native pops settled once each, at `1/1/1`, without changing tab
  selection or adding a tap intent.
- **Predictive input, settled active tab.** On the same emulator, a real
  edge drag followed by Android's injected touch cancellation reached
  `onBackStackChangeCancelled` for Settings. Its detail button identity
  and depth 2 were preserved, with no Dart result. A longer committed edge
  drag then popped only Settings and settled it once. Hidden Chats stayed
  at depth 2 in both cases.

The route coverage handoff should use the existing native presentation
and content-readiness boundaries. A prepared, unready route should not
gain input merely by allocating a fragment. Any activity-level guard
needs the same effective scope as fresh Back, while preserving ownership
already accepted at `handleOnBackStarted` through that interaction's
terminal callback. The existing guard should keep its narrow settlement
purpose. The host must resolve coverage and committed selection without
changing the owner of a predictive gesture already in progress.
[AndroidX callback ordering and predictive Back](https://developer.android.com/guide/navigation/custom-back/predictive-back-gesture).

## Shared Scaffold and tab-shell projection

The owner should approve a single explicit relationship between the body
host and the independently declared bottom slot. A scoped candidate is
one immutable shell configuration referenced explicitly by both roles,
with one set of keyed destinations, one committed index and one intent
callback. Two direct Scaffold slots referring to the same shell is a
bounded first slice. The Scaffold can validate that the pair belongs to
the same mounted route, with one declaration per role, rather than
discovering ownership by walking arbitrary descendants. Reconciliation
identity comes from mounted shell and destination keys. Rebuilding the
configuration with the same keys must not reset an owner or retarget an
unrelated footer. Generic bottom-slot widgets can continue through the
existing Scaffold layout and projection.

- **Dart owns** the committed selected key/index and route intent.
  `Navigator.of(context)` inside a branch targets its usual local
  Navigator. `Navigator.of(context, rootNavigator: true)` targets the
  app stack.
- **Natively owns** the association of declared slot roles and their
  layout pockets, canonical pane identity and attachment, effective
  active/covered input and accessibility, and supplying native eligibility
  when tab/route state commits. The shell does not infer identity from
  a menu item's index or turn an inactive branch into a new Navigator.
- **The platforms own** native tab appearance, touch, focus and accepted
  Back interactions. AndroidX and Phase 14 keep the existing page
  transitions and settlement. UIKit keeps the whole tab controller
  and its real child containers.

On Android the ordinary native pane wrapper can be an attached child of
the published shell body. The Navigator projects its local `UIView`
container normally and Phase 14 owns its distinct presentation roots.
The probe used that attachment path for all three Navigators. The
Material footer insertion and visibility updates were fixture shims.
Production should project a real footer node through the ordinary slot
and carry effective eligibility in the same native publication as the
selection and visibility change. `IndexedStack` is precedent for retaining
keyed children and projecting visibility for ordinary content. Its
contract explicitly excludes native presentations.

On iOS the [controller probe](phase_15_ios_controller_owned_tab_content_probe.md)
requires the whole `UITabBarController` in the selected enclosing route and
real tab bodies in its child containers. The public bottom declaration
would configure the controller's owned bar; the two physical roles
cannot be independently mounted views if they use that mapping.
`NativePresentationRoot` is existing precedent for declaring a retained
root with no ordinary visual parent and laying it out from a real
container-local offer. `NativeControlRootElement` excludes those roots
from ordinary parent insertion; `NativelyRouteFragment` attaches a
registry-owned root when there is a real viewport. Specify the shell's
equivalent canonical association and detach/release lifetime before
implementation. Reuse existing binding and publication concepts where
they fit. A tab pane should not be submitted as a fake page command to
get attachment. The earlier iOS shims adopted ordinary views after
publication, so they cannot establish this production attachment path.

The unresolved shared layout choice is how the paired Scaffold's body and
bottom geometry are reconciled with UIKit's measured managed container
and child viewport. Account for the bottom inset once. Specify how
managed top chrome limits the shell envelope, and whether `extendBody`,
keyboard resizing and other existing Scaffold options are admitted.
The basic slice can use fixed destination ordering with one published
shell and settled page transitions on the probed runtimes. The shared
projection, reuse across a rebuild, staged abort/removal, geometry/focus,
and older runtime matrix still need implementation verification.

The implementation can reuse the ordinary Navigator and result paths,
the Android primary-Fragment selection path and terminal guard, the
Scaffold slot layout, and registry-owned presentation-root attachment.
The approval decisions are the paired public API, the canonical slot
and pane attachment contract, how UIKit's viewport participates in
Scaffold geometry, and the scope of the Android handoff and guard
across publication. The next native integration tests need to cover
rebuild/key retention, first mount, removal/rollback, competing
gestures, sheets and nested shells whenever those cases are admitted.
Review the candidate ADR against
[ADR-0023](../adr/0023-native-navigation-and-routing.md),
[ADR-0025](../adr/0025-scoped-navigator-retirement.md), and
[ADR-0026](../adr/0026-coherent-native-replacement-publication.md).
No public API, ABI, or accepted ADR changed in this work.

The disposable fixture and APK were removed after the runs. The
emulator stayed running. No simulator or additional emulator was used.
