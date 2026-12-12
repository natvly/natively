# ADR-0024: iOS no-chrome interactive page pop

- **Status**: accepted by explicit project-owner approval on 2026-10-01
- **Date**: 2026-10-01
- **Phase**: 14A
- **Successor to**: [ADR-0023](0023-native-navigation-and-routing.md), for the iOS interactive page-pop ownership boundary only
- **Amendment**: content-area gesture admission accepted by explicit project-owner approval on 2026-10-01; production acceptance remains pending
- **Phase 15 amendment**: route-scoped controller-managed AppBar ownership approved on 2026-10-13; implementation is blocked on the preparation ordering described below.

## Context

ADR-0023 selects a contained `UINavigationController` for pages, hides its
navigation bar, keeps the committed logical stack in Dart, and settles native
interactions only at a terminal outcome. Phase 14A requires a working iOS
interactive back gesture without introducing Phase 15 navigation chrome.

In an isolated iOS 26 UIKit control, a visible navigation bar admitted a real
interactive pop. With `setNavigationBarHidden(true, animated: false)`, both
UIKit pop recognizers remained present, enabled and attached, but the tested
swipe did not begin an interactive transition. A public bar-present/no-visible-
chrome configuration also failed: the route-local top safe-area inset changed
from 62 to 116 points, and the tested swipe still did not begin. These are
results for the tested configuration, not a universal rule for every iOS
version. The control and its limitations are recorded in the [Phase 14A
investigation](../tasks/phase_14a_ios_no_chrome_interactive_back_decision.md).

Apple documents both the leading-edge
[`interactivePopGestureRecognizer`](https://developer.apple.com/documentation/uikit/uinavigationcontroller/interactivepopgesturerecognizer)
and [`interactiveContentPopGestureRecognizer`](https://developer.apple.com/documentation/uikit/uinavigationcontroller/interactivecontentpopgesturerecognizer),
which admits a leading-to-trailing pan in the navigation controller's content
area where the edge recognizer does not cover it. In a separate isolated iOS
26.0 iPhone 17 Pro Max Simulator control, a slow pan beginning at approximately
35% of screen width and ending at 95% popped the visible-bar navigation stack;
the same pan did not pop the hidden-bar stack. This proves a content-area UIKit
capability for that tested configuration, not a universal release or hierarchy
rule. Separately, the project owner observed that multiple native iOS apps
allow interactive back to begin away from the leading edge. That observation
sets Natively's intended native-feeling UX; it is not an Apple API guarantee.

A gesture-only fallback cannot publicly drive UIKit's private standard pop
animator. Apple's [interactive-transition contract](https://developer.apple.com/documentation/uikit/uiviewcontrollerinteractivetransitioning)
requires an interactive transition to be paired with a custom object conforming
to `UIViewControllerAnimatedTransitioning`. The
[navigation-controller interaction delegate](https://developer.apple.com/documentation/uikit/uinavigationcontrollerdelegate/navigationcontroller(_:interactioncontrollerfor:))
receives an animator through the navigation delegate's transition hooks. The
standard animator is not supplied as a public object to a separate recognizer.

As a narrow architectural precedent, the [current React Native Screens native
stack source](https://github.com/software-mansion/react-native-screens/blob/42c349b4c21f463e21fcaddc6759fe5712c55dad/ios/legacy/RNSScreenStack.mm)
uses a native recognizer, percent-driven interaction and its own animator for a
custom swipe path while retaining `UINavigationController`. This establishes a
possible ownership structure, not Natively's gesture policy, animation design,
state model or implementation. Natively must develop its implementation
independently under [ADR-0004](0004-clean-room-development.md).

Existing abstractions inspected: `NativelyPageNavigation` and its
`UINavigationControllerDelegate` observations, the route-controller mapping,
ADR-0023's navigation transaction and terminal acknowledgement path, the
native-model/FFI protocol, and the existing application root. The iOS adapter
already has the controller identities and terminal `willShow`/`didShow`
correlation required for this decision. A narrowly scoped native gesture,
interaction controller and animator are necessary only because the tested
no-chrome UIKit configuration did not admit the built-in gesture and UIKit does
not expose its standard animator for external interactive control. No new
logical router, Dart progress protocol, renderer or layout traversal is needed.

## Decision

For an eligible pushed **page pop** in Natively's supported no-navigation-
chrome configuration, permit the existing iOS native navigation adapter to own
native gesture admission, interactive progress mapping, finish/cancel decision,
interaction-controller lifecycle, and a custom **native** page-pop animator.
Preserve leading-edge back admission. Where configuration-specific evidence
supports the intended content-area interaction and native gesture competition
passes validation, additionally admit a leading-to-trailing horizontal pan
beginning away from the leading edge. The two admission areas represent the
same logical back action and drive the **same** interaction controller,
custom animator, route and transaction identities, UIKit navigation-controller
transition, and ADR-0023 terminal settlement path. This amendment expands only
gesture admission, not logical navigation or animation ownership.

The custom animator is used **only** for an admitted interactive page-pop
fallback, whether it begins at the edge or in the content area. Programmatic
pushes and pops continue to use UIKit's standard non-interactive
navigation-controller transitions unless a separate ADR changes that contract.

Content-area admission is selective, not unconditional capture of horizontal
touches. Native horizontally and vertically scrolling `UIScrollView` content,
carousels, sliders, buttons and other controls, text focus/editing/selection,
nested recognizers, presented modals and sheets, system and accessibility
gestures, and other platform-native interactions retain their appropriate
priority. The iOS adapter must use supported UIKit recognizer delegate and
relationship mechanisms, including begin eligibility, simultaneous recognition
and failure requirements where appropriate. It must establish horizontal and
directionally consistent **back intent** without treating every horizontal
movement as navigation. Native scroll capability and recognizer relationships
resolve competition; Dart does not arbitrate touches or mirror child-scroll
state for this purpose. No threshold or tuning constant is fixed by this ADR.
Back is semantically leading-to-trailing: left-to-right in LTR and right-to-left
in RTL. An eligible edge gesture must continue to work; content-area admission
must not displace it.

The adapter uses public UIKit navigation and transition extension points,
including `UIViewControllerContextTransitioning` and documented interactive-
transition infrastructure. UIKit still owns real `UIViewController` containment,
`UINavigationController` stack changes, transition contexts, controller
lifecycle and animation execution. **Natively owns the custom animator's visual
definition.** Saying UIKit executes it does not make its appearance UIKit-owned.
The animator remains an internal iOS adapter detail, never a public animation
primitive or a second navigation rendering path.

Dart continues to own the committed logical route stack, keys, route lifetimes,
results, revisions and navigation policy. It receives no per-frame gesture
progress, transform or threshold decisions. The adapter correlates a terminal
native result with the existing transaction identity and actual controller
projection; ADR-0023's stale-event protection and exactly-once settlement remain
authoritative. This decision does not change the ABI, transaction model,
preparation handshake, release-before-disposal ordering or route-result rules.

Conceptually, while a gesture is active on `[A, B]`, Dart remains `[A, B]`.
On cancellation, the interaction controller cancels, UIKit restores B, and
Dart remains `[A, B]` with no route settlement. On completion, UIKit completes
the native pop; only the existing terminal reconciliation can commit Dart to
`[A]`, once. Partial visibility, gesture begin and arbitrary progress percentages
never represent committed navigation. Any native cancellation observation needed
by ADR-0023's acknowledgement protocol is not a logical route settlement.

Either admission path may start only when the existing adapter can prove an
eligible top page and current route identity, with no active navigation transaction,
presented modal/sheet, reset, teardown or conflicting native transition. At the
root, or whenever eligibility cannot be proven, the adapter does not begin a
pop and emits no settlement. If an interaction has begun and cannot complete
safely, it must cancel and restore the original projection, or use ADR-0023's
existing fault path when restoration cannot be proven. This is an admission
invariant, not permission to add another Dart-side lifecycle state machine.

Only public UIKit APIs are allowed. Private classes/selectors/resources,
reflection, swizzling, undocumented animation objects, private snapshots,
polling, Dart-driven frames, custom Dart page transforms and Flutter-style
rendering are prohibited. No general route animator API, per-frame callback,
new native logical stack or cross-platform animation abstraction follows from
this decision. Modal and sheet dismissal, tabs, Router policy and Android
predictive back keep their existing owners. Phase 15 remains responsible for
navigation chrome and visual components; this ADR permits no bar, title, back
button, Material/Cupertino chrome or Liquid Glass API.

## Native ownership and platform fit

This decision partly departs from the ideal that UIKit supplies the entire
default page-pop interaction. It still follows *do not fight the platform* in
the limited sense that UIKit retains the real navigation controller, lifecycle,
stack operation, transition context and animation execution, while all gesture
and animation work stays native. Natively uses documented extension points
instead of replaying Dart state over a native interaction. The departure is
material: Natively defines the fallback pop visual and must maintain its
quality as iOS evolves. This exception must not grow into general navigation
rendering or undermine UIKit's other native presentation behavior.

The current failure evidence concerns the tested iOS 26 configuration, not
every iOS 26 device or every iOS release. On a supported OS/configuration
where a public UIKit no-chrome setup is **demonstrated** to preserve route-local
geometry and admit the built-in interactive pop, prefer UIKit's built-in gesture
and standard transition. Do not select the fallback solely from an OS version
number, including "iOS 26." Use it only for supported configurations where
evidence demonstrates that the built-in UIKit path does not satisfy Natively's
no-chrome geometry and gesture contract **and** the native-adapter fallback has
passed the corresponding acceptance matrix. Recognizer presence or enabled state
alone is not evidence of gesture admission. Both paths must satisfy the same
logical cancellation/commit contract; if their visual or semantic differences
cannot be kept within that contract, revisit the decision rather than silently
diverging by OS version. Content-area admission also requires positive evidence
for the claimed configuration and competing native interactions; neither an OS
version number nor the mere presence of
`interactiveContentPopGestureRecognizer` selects it. This decision does not
admit unverified OS-version branching.

## Visual-fidelity obligation

Natively must provide a native-feeling default iOS page-pop interaction for the
fallback, judged against a current standard UIKit interactive-pop control on
each claimed iOS range. This is an observable quality obligation, **not** a
promise of pixel identity with Apple's private animator or automatic inheritance
of future UIKit changes. Before implementation is accepted, define and record
reproducible comparison criteria for outgoing/incoming page motion, progress
tracking, completion and cancellation continuity, velocity-sensitive finish,
and shadow/dimming where applicable. Verify edge and content-area direction and
motion in RTL,
reduced-motion and accessibility behavior, gesture competition, resizing and
rotation during interaction, and changes on newly supported iOS versions. Do
not freeze pixel transforms, timing constants or thresholds in this ADR; those
belong to a later, independently developed implementation and its tests. If a
claimed platform range cannot meet the quality and correctness bar, report the
capability gap rather than substituting an unverified gesture or animation.

## Alternatives considered

| Alternative | Disposition |
| --- | --- |
| Show the standard UIKit navigation bar | Would change the current no-chrome Navigator contract and introduce Phase 15 visual UI during Phase 14A. |
| Hide the bar and use UIKit's built-in pop gesture | Did not admit the tested isolated iOS 26 interaction, despite attached/enabled recognizers. |
| Keep the bar technically present but visually transparent | In the tested public configuration, changed the top safe-area inset by 54 points and did not admit the gesture. Frame/alpha/inset offsets are not an acceptable repair. |
| Natively recognizer with UIKit's standard animator | The required standard animator is not publicly supplied for external interactive control. |
| Natively native recognizer plus Natively native animator | Selected narrowly here for the interactive fallback; retains UIKit transition infrastructure but transfers visual-fidelity responsibility to Natively. |
| Defer interactive swipe-back | Feasible, but fails the expected iOS back interaction in Phase 14A; remains the honest fallback if the selected path cannot pass acceptance. |
| Private UIKit mechanism | Rejected by clean-room and public-API requirements. |

## Consequences

When implemented and verified, the decision could preserve no-chrome route
geometry and real UIKit navigation while supporting native interactive cancel
and commit without Dart frame traffic or private API. The existing logical
navigation and terminal settlement architecture remains single-source.

The costs are an iOS native animator to design, review and maintain; a
continuing visual-comparison burden across OS releases and accessibility
settings; risk of subtly diverging from UIKit's current feel; and greater native
adapter complexity. UIKit will not automatically update Natively's custom
visuals when its private standard transition changes. These costs are part of
the accepted ownership decision, not deferred implementation trivia.

## Validation before Phase 14A completion

This accepted ADR does not itself satisfy Phase 14A. In a separate implementation
task, verify the production no-chrome path with
real interactive gestures, not only direct callback invocation:

- Begin/progress/cancel from `[A, B]`: native projection returns to `[A, B]`,
  Dart stays `[A, B]`, route result and editing/focus state survive, and logical
  route-settlement count is zero.
- Begin/progress/finish from `[A, B]`: UIKit completes one native pop, the
  existing terminal path commits Dart to `[A]` once, result settles once, and
  no duplicate native pop or Dart feedback loop occurs.
- Assert no Dart progress events, no second route authority, and correct
  transaction identity/revision checks for stale, duplicate and reentrant
  observations.
- Verify content-area begin, progress, cancel and commit, unchanged Dart stack
  during progress, no logical settlement on cancel and exactly-once settlement
  on commit. Repeat begin/cancel/commit from the edge using the same animator
  and terminal path.
- Verify root rejection, modal and sheet precedence, actual horizontal scroll
  ownership, stable vertical scrolling, buttons at the leading edge and in the
  content area, sliders or comparable horizontal controls, nested recognizers,
  focused text editing and selection, and preservation of editing state on
  cancellation.
- Verify LTR and RTL back direction, reduced motion, accessibility interaction
  and focus, rotation/resizing, active-interaction reset/disposal, route-local
  geometry and the visual-fidelity comparison on each claimed configuration.
- Keep existing programmatic page, modal, sheet and Android controls valid;
  do not infer these from a page-gesture-only test.

The existing `NativelyPageNavigation`, route-controller mapping,
`willShow`/`didShow` observation and ADR-0023 transaction settlement should be
extended rather than duplicated. Tests must distinguish platform behavior from
Natively's policy and not derive expected outcomes from the implementation.
No new public content-swipe switch, gesture distance/threshold, generic gesture
system, cross-platform pan abstraction, Dart progress protocol or new rendering
path is approved. Public gesture customization requires separate API-fidelity
and architecture review.

## Reversal conditions and approval

Revisit this decision if a public UIKit no-chrome configuration passes geometry
and gesture acceptance on the supported OS range; if the custom path cannot
meet lifecycle, cancellation, settlement or visual-fidelity obligations; or if
it requires private APIs, Dart-driven frames, a second navigation model or a
custom rendering pipeline. In those cases, do not expand ownership silently.

The project owner initially approved this ADR with the custom animator limited
to the interactive edge-pop fallback and evidence-based fallback selection. On
2026-10-01 the owner explicitly approved the amendment admitting eligible
content-area interactive page pop through the same native fallback. The original
edge-only restriction is superseded; the ownership and acceptance constraints
above apply to both admission areas. ADR-0023 remains authoritative in all
other respects. Approval does not itself prove production content-area support,
complete Phase 14A or start Phase 14B. Production implementation and its
acceptance tests are separate work.

## Phase 15 controller-managed chrome — approved ownership, 2026-10-13

The owner has rejected the separate Scaffold-local iOS navigation bar. An eligible
route declaring `AppBar` must configure its own `NativelyRouteViewController`
`navigationItem` and use the existing `NativelyPageNavigation` navigation
controller's bar. UIKit owns its geometry, safe-area contribution, transitions
and appearance. The historical hidden-bar policy applies to routes without
AppBar, rather than to every page. This supersedes only that blanket policy;
the no-chrome interaction decision above remains authoritative.

Bar visibility follows the actual destination controller in the existing
`willShow`/`didShow` and cancellation/restoration lifecycle. It must not follow a
global mounted-AppBar flag, the latest Dart build, or an unrelated controller.
Keep per-route configuration while a controller is offscreen and release it
through existing scoped retirement. Native back-button actions and interactive
completion still use ADR-0023's transaction correlation, acknowledgement and
terminal settlement. They must not independently commit the Dart stack.

For visible-bar pages, verify UIKit's built-in edge and eligible content-area pop
in the actual Natively hierarchy before selecting that path. The independent
visible-bar evidence above is reusable platform evidence, not completed
integration acceptance. Do not use the no-chrome custom animator to imitate
visible-bar navigation. Routes without AppBar retain the accepted fallback and
its native gesture-competition rules. Mixed-route push/pop, replacement and
cancelled interactive transitions must restore both the correct bar visibility
and the existing interaction eligibility.

This amendment does not authorise another navigation controller, changes to bare
modal/sheet presentation, a new readiness protocol, or weakened first-frame
geometry checks. The implementation investigation found that initial AppBar
configuration is unavailable until after the first route metrics; body mutations,
content-ready and begin currently share one synchronous preparation batch.
Showing the managed bar can change those measured safe areas. Resolving that
ordering requires review before production changes, as detailed in
[ADR-0037's ownership correction](0037-button-content-projection-and-native-fitting.md#controller-managed-ios-appbar--approved-direction-and-preparation-blocker)
and the [AppBar record](../tasks/stage_2_native_app_bar_api_preimplementation.md#controller-managed-ios-ownership-correction--2026-10-13).

Apple documents the navigation controller's ownership of its bar and the route's
[`navigationItem`](https://developer.apple.com/documentation/uikit/uiviewcontroller/navigationitem).
The [navigation controller contract](https://developer.apple.com/documentation/uikit/uinavigationcontroller)
does not permit clients to change the managed bar's frame, bounds or alpha.
The supported ownership correction is route configuration and native visibility,
not manual bar positioning or transparent substitute chrome.


### Approved controller-managed chrome preparation handoff — 2026-10-13

The owner approved this narrow lifecycle extension and its implementation. The
previous preparation blocker is resolved by this approval; the historical failure
and proposed alternatives above remain evidence, not the current stop condition.

`NativelyRouteViewController.viewIsAppearing` publishes a provisional first route
measurement. One ordinary runtime frame mounts/reconciles the route and commits
its AppBar configuration. `NativelyIosHost` validates the entire shadow tree and
associates each frameless AppBar with exactly one eligible page root before any
native mutation. The existing `NativelyPageNavigation` configures that route's
`navigationItem` and destination-based managed-bar visibility. Bare presentations
and duplicate or missing route associations fail validation.

After that frame returns, UIKit completes layout of the existing navigation
controller and route. The route controller publishes a distinct authoritative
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


### Delegate selector isolation — 2026-10-13

The owner-approved correction keeps the ordinary page-navigation delegate free
of `animationControllerFor` and `interactionControllerFor` callbacks. On iOS 26,
merely exposing the animator selector (even returning nil) prevents UIKit's
built-in visible-bar pop gesture. A retained, weak-owner `NoChromeDelegate`
provides those callbacks only for the hidden-bar path and forwards the existing
`willShow`/`didShow` lifecycle. Existing chrome application points select the
delegate; no new recognizer, eligibility rule or transition lifecycle is added.

The independent reference verified that replacing the delegate takes effect for
the next gesture: direct assignment and swaps at `willShow` and `didShow` all
restore the built-in swipe when the replacement omits the selector. The reverse
swaps reproduce the blocked built-in swipe. `testNativelyNotesSwipe` covers the
visible-bar public sample; `testNativelyMixedChromeSwipes` covers both mixed-stack
directions and cancellation using the existing no-chrome fallback. These runtime
checks do not constitute the owner's visual or manual acceptance.
