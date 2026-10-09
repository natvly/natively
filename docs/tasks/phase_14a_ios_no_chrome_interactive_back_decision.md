# Phase 14A iOS no-chrome interactive-back decision

**Status:** Historical decision record. The production no-chrome fallback was
subsequently implemented and verified under accepted ADR-0024. Phase 14A was
marked **COMPLETE on 2 October 2026**; see the
[final acceptance record](phase_14a_ios_interactive_fallback_acceptance.md).
Open-state statements below describe their dated investigation points, not
current Phase 14A blockers.

## Question and evidence

The iOS adapter uses a contained `UINavigationController`, hides its bar, and
enables UIKit's edge and (on iOS 26) content pop recognizers. An isolated iOS 26
UIKit control with two pages reproduced the relevant difference without Natively:
the visible-bar case admitted a real interactive pop, while the hidden-bar case
did not, although both recognizers were present, enabled and attached. The control
ran two XCTest cases with zero failures; its trace and test log remain at
`/tmp/natively_uikit_control/state_trace.txt` and
`/tmp/natively_uikit_control/test3.log`. This is evidence of the tested iOS 26
configuration, not a claim about every UIKit version or an undocumented admission
rule. Do not repeat the hidden-versus-visible investigation to resolve this issue.

The proposed refinement was to let Natively's iOS adapter recognize a native
back gesture and drive `UIPercentDrivenInteractiveTransition` around
`popViewController(animated: true)`, while UIKit supplied its **standard** page
animation. Dart would receive no progress and keep the committed logical stack
until the existing terminal settlement.

Apple's public [percent-driven transition documentation](https://developer.apple.com/documentation/uikit/uipercentdriveninteractivetransition)
says that this controller relies on a **custom** object conforming to
`UIViewControllerAnimatedTransitioning` to set up and perform the animations.
The [navigation-controller interaction delegate](https://developer.apple.com/documentation/uikit/uinavigationcontrollerdelegate/navigationcontroller(_:interactioncontrollerfor:))
receives the noninteractive animator supplied by the delegate's
`animationControllerFor` method and describes this hook as a way to provide a
custom interactive transition. The [animation delegate](https://developer.apple.com/documentation/uikit/uinavigationcontrollerdelegate/navigationcontroller(_:animationcontrollerfor:from:to:))
returns `nil` to select the standard navigation-controller transition; it says
an interactive custom transition also implements the interaction delegate.
These public contracts do not expose UIKit's standard navigation animator as an
object for a separate Natively recognizer to drive.

Narrow precedent: [React Native Screens' current native-stack implementation](https://github.com/software-mansion/react-native-screens/blob/42c349b4c21f463e21fcaddc6759fe5712c55dad/ios/legacy/RNSScreenStack.mm)
starts `popViewControllerAnimated:YES` and drives a percent-based controller for
its custom recognizer. It also returns **its own** `RNSScreenStackAnimator` for
that swipe path. Its source explicitly says the full-width swipe would pop
immediately without that animator. The transferable principle is native gesture
input driving a native transition. It is not evidence that UIKit's standard
animator remains in charge, and Natively must not copy React Native's animator,
gesture policy or state model.

## Decision for the current scope

**Do not adopt the gesture-only refinement as satisfying Phase 14A's no-chrome
interactive-back requirement.** A native edge recognizer would be the smallest
gesture candidate if the transition boundary were approved, but recognizer shape
does not solve the animator dependency. Full-screen recognition is not justified
by the present evidence. No recognizer type is selected for production.

The existing `NativelyPageNavigation` already owns the route-controller mapping,
eligibility, UIKit `willShow`/`didShow` observation and terminal reconciliation.
Its existing settlement path should remain intact. The visual transition is
currently UIKit-owned, and Dart owns only the committed logical stack and route
results. A proposed custom recognizer would move recognition, progress sampling
and the finish/cancel decision to Natively's native adapter, while leaving
terminal settlement in the existing adapter and Dart transaction model. However,
the proposed public UIKit mechanism additionally requires a custom animator;
that would move default page-animation responsibility beyond the approved
ownership boundary. Calling such an animator "UIKit-owned" merely because UIKit
executes its transition context would obscure who defines the route visuals.

This is consistent with **do not fight the platform**: retain real
`UIViewController` navigation and UIKit lifecycle, do not take over UIKit's
built-in recognizers, and do not add gesture machinery whose required animation
owner contradicts the accepted design. No Dart progress channel, custom route
transform, private API, second navigation model, or new transaction state is
introduced.

## Architecture consequence and next decision

[ADR-0023](../adr/0023-native-navigation-and-routing.md) is the accepted
decision that would need a new, approved ADR under `docs/adr/README.md` before
iOS gesture or transition ownership changed. The Phase 14A roadmap's simplified
ownership wording would then need to be updated. No ADR amendment is drafted
as an approvable implementation decision here because the specifically proposed
gesture-only design is not supported by the public UIKit contract. Drafting an
amendment that silently permits a custom animator would broaden the requested
boundary.

The remaining explicit choices are to revise the no-chrome requirement, approve
a separate review of a native custom animator and its visual-fidelity obligation,
or obtain a documented public UIKit mechanism that exposes the standard animator
for external interaction control. The current task authorizes none of those
changes. If a different public API is identified, test that exact contract in a
narrow disposable control before proposing an ADR.

## Acceptance state before the bar-presence follow-up

No production files or public APIs changed. No new tests were run: the two-case
UIKit control and prior Phase 14A checks are preserved as existing evidence.
There is no no-chrome production cancellation or commit result, no new
exactly-once evidence, and no claim that the public fixture passes native swipe
back. Prior programmatic page, modal, sheet and Android results were unchanged by
this decision and were not rerun. Phase 14A remained open at that point;
Phase 14B had not started.

## Public UIKit bar-presence experiment (1 October 2026)

The follow-up tested whether the bar could remain technically present, lose all
visible chrome, preserve hidden-bar geometry, and retain UIKit's own interactive
pop. This was a **disposable pure UIKit control**, not a Natively adapter change.
The control project, five-case XCTest log, and result bundle are at
`/tmp/natively_uikit_control/Control.xcodeproj`,
`/tmp/natively_uikit_control/presence3.log`, and
`/tmp/natively_uikit_control/presence3.xcresult`. The simulator was iPhone 17 Pro
Max on iOS 26.0 (`BE4D4887-638A-4E77-953C-390C16B6131A`).

The new no-chrome candidate kept `UINavigationBar` present, set both navigation
items' titles to `nil` and `hidesBackButton` to `true`, applied
`UINavigationBarAppearance.configureWithTransparentBackground()` to the
standard, scroll-edge, compact, and compact-scroll-edge appearances, and set
`isTranslucent = true`. The extension variant additionally used
`edgesForExtendedLayout = .all` and
`extendedLayoutIncludesOpaqueBars = true`. No bar frame, bounds, alpha,
recognizer, animator, or page transform was manipulated. The captured candidate
screenshots show no title, back button, bar background, separator, or obvious
strip, but visual similarity alone is insufficient. The retained image evidence
is [hidden-bar baseline](phase_14_evidence/ios-hidden-bar-baseline.png) and
[bar-present no-chrome candidate](phase_14_evidence/ios-no-chrome-bar-present.png).

At the settled detail page, the measured geometry (points) was:

| Configuration | `nav.view.bounds` | `navigationBar.frame` | detail `view.frame`/`bounds` | detail safe area (top, bottom) | additional safe area | first child frame in window |
| --- | --- | --- | --- | --- | --- | --- |
| Hidden bar | `(0, 0, 440, 956)` | `(0, -106, 440, 44)` | `(0, 0, 440, 956)` | `(62, 34)` | `(0, 0, 0, 0)` | `(80, 350, 260, 80)` |
| Present, transparent, no title/back item | `(0, 0, 440, 956)` | `(0, 62, 440, 54)` | `(0, 0, 440, 956)` | **`(116, 34)`** | `(0, 0, 0, 0)` | `(80, 350, 260, 80)` |
| Same with content-extension settings | `(0, 0, 440, 956)` | `(0, 62, 440, 54)` | `(0, 0, 440, 956)` | **`(116, 34)`** | `(0, 0, 0, 0)` | `(80, 350, 260, 80)` |

The child's fixed absolute frame was intentionally independent of safe-area
layout. Its matching frame does **not** cancel the 54-point change in the
route-local top inset. The usable safe-area rect therefore changes from
`(0, 62, 440, 860)` to `(0, 116, 440, 806)`: content origin moves down by 54
points and usable height shrinks by 54 points. Content that honors the safe area
would move. The tested
public content-extension settings did not restore hidden-bar geometry. A
negative inset or manually compensating Natively layout would be a manual offset,
which this experiment explicitly forbids.

The same XCTest gesture (edge x = 0.06 to x = 0.85 at y = 0.55) gave these
results:

| Configuration | UIKit pop recognizers | Swipe result | Interactive transition observed |
| --- | --- | --- | --- |
| Hidden-bar control | Present, enabled, attached | Remained on detail | No |
| Normal visible-bar control | Present, enabled, attached | Popped to root | `transitionCoordinator.isInteractive == true` in `willShow` |
| Present, no-chrome candidate | Present, enabled, attached | Remained on detail | No |
| Present, no-chrome plus extension | Present, enabled, attached | Remained on detail | No |

The visible control passed; the hidden control and hidden geometry baseline
passed; both no-chrome acceptance assertions failed. The five-case suite reports
three passes and two expected candidate failures. This establishes the tested
configuration's outcome, not a universal claim about every UIKit version or an
undocumented reason for gesture rejection. Hiding the back item may be relevant,
but the public appearance/layout configuration is already disqualified by the
measured safe-area difference, so further gesture variants cannot satisfy this
task's simultaneous geometry requirement without a new supported mechanism.

**Decision:** the tested public UIKit bar-presence route is not viable for
Phase 14A. The pure UIKit three-part gate failed, so the production adapter,
ADR-0023, Dart navigation, and Phase 14A completion state remain unchanged. A
pure UIKit no-chrome cancellation was not reachable; no pure UIKit no-chrome
commit, production cancellation/commit, or new exactly-once claim is made. The
normal visible-bar control did commit through UIKit. Earlier Android, modal,
sheet, programmatic page and native transaction results were not rerun.

The unresolved architecture options remain separate: (A) relax no-chrome;
(B) explicitly review Natively native ownership of both gesture and custom
animator; (C) defer interactive swipe; or (D) identify and prove another
supported public UIKit mechanism. None was selected by this experiment. Phase
14A remained open then, and Phase 14B remained out of scope.

## Successor ADR (1 October 2026)

[ADR-0024](../adr/0024-ios-no-chrome-interactive-page-pop.md) accepts the narrow
native gesture **and** custom animator ownership in option B for the interactive
edge-pop fallback only. Its selection requires configuration-specific evidence;
the tested iOS 26 result is not a version-wide rule. This investigation's failed
UIKit controls remain evidence, and Phase 14A was still open at approval. The ADR approval
did not itself change production code or begin Phase 14B.

## Accepted content-area admission amendment (1 October 2026)

After the edge-only decision above, the project owner reported observing several
native iOS applications where interactive back begins away from the leading
edge. An owner-supplied iPhone 17 Pro Simulator recording of Settings shows the
pop, while its touch start location comes from the owner's observation because
the recording has no touch indicator. This is the desired Natively UX, not a
claim that every iOS app or release provides it.

Apple separately documents
[`interactiveContentPopGestureRecognizer`](https://developer.apple.com/documentation/uikit/uinavigationcontroller/interactivecontentpopgesturerecognizer)
for leading-to-trailing pans in the navigation controller content area outside
the edge recognizer's coverage. An isolated UIKit control in
`tool/ios_navigation_control` made a slow pan from approximately 35% to 95% of
screen width at 55% of height on the iOS 26.0 iPhone 17 Pro Max Simulator.
The visible-bar control popped; the hidden-bar control did not. Those separate
XCUITest expectations passed. This is reproducible evidence for that
configuration, not proof of universal gesture admission. The React Native
Screens precedent described above only clarifies that a native recognizer can
drive a native custom interactive transition; it does not set Natively's
gesture policy or permit copying its implementation.

The production fallback at this amendment's approval remained **edge-only**;
its public-example test deliberately rejected a mid-screen swipe. That is the
implementation baseline, not the current architectural limit. By explicit
project-owner approval, [ADR-0024](../adr/0024-ios-no-chrome-interactive-page-pop.md)
now admits selective content-area leading-to-trailing interaction as an
additional native gesture admission surface on verified configurations. Edge and
content-area admission must feed one interaction controller, custom animator,
route/transaction identity and ADR-0023 terminal settlement. Native scrolling,
controls, text editing/selection, overlays, system and accessibility gestures
retain proper priority; RTL reverses the direction. Programmatic pushes and
pops remain UIKit-standard. The accepted amendment authorizes the architecture,
but no production content-area implementation or acceptance is claimed here.
At this amendment point Phase 14A remained open; Phase 14B had not started.
