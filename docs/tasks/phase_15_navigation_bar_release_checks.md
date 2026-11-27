# NavigationBar implementation and release checks

The surface remains experimental. The pinned Flutter 3.47.2 / Dart
3.13.2 audit covers `NavigationBar`, `NavigationDestination` and the
theme types. The sole iOS configuration is `NavigationBar.ios`.
UIKit selection and appearance, Search and destination badges remain
intentional platform extensions. [Flutter API audit](phase_15_navigation_bar_production.md#complete-pinned-flutter-api-audit)

## UIKit ownership and appearance

The comparison uses Home, Settings and Profile with the same SF Symbols.
All four panels were captured on the iPhone 17e simulator with iOS 27.0,
UDID `3F2A0902-E6BC-4E38-815D-EAFB7B16A32A`. The binaries link the
iOS Simulator 27.1 SDK with Xcode 27.1 (`27A9275`). From left to right,
the panels show stock standalone UITabBar, stock UITabBarController,
Natively's paired shell and the withdrawn button-row prototype. Profile
is disabled in the historical button-row fixture.

![Historical iOS 27 comparison including the withdrawn button row](phase_15_navigation_bar_evidence/ios-27-bottom-bars.png)

The first three use UIKit's floating glass capsule and selected-item
treatment. The paired shell registers real native child content. The
standalone stock control keeps its ordinary sibling body independent.
Apple describes the iPhone treatment as floating glass over content
and the iPad placement as adaptive native navigation.
[Apple HIG Tab Bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars)
[Apple HIG Materials](https://developer.apple.com/design/human-interface-guidelines/materials)
[UIKit adoption session](https://developer.apple.com/videos/play/wwdc2025/284/)

### Standalone initial tab highlight

The owner's iPhone 18 Pro Max recording showed three returns from black
where the glass highlight travelled from Updates through Calls and
Communities to Chats. The first Updates tint and the first Chats-only tint
were 213, 218 and 227 ms apart. The Chats body was already visible.
The recording did not identify the launch or restart mechanism.

Unchanged Chat reproduced the sweep on an iPhone 17e simulator with
iOS 27.0 in Debug, both on a cold process launch and on a Flutter hot
restart. The sampled sweeps took 208 and 242 ms respectively. UIKit
initially selected index 0 when the route-local controller installed its
tabs, then selected the declared index 3 while still off-window. There
were zero app selection intents and no native selection of indices 1 or 2.

Natively now sets the controller's initial selection immediately after
installing its tab list, before applying appearance and behavior options.
This follows the order that drew the intended item directly in the stock
UIKit control. Patched Chat showed only the Chats highlight from its
first visible tab-bar sample after cold launch and hot restart. A minimal
host fixture showed the declared index 0 or 3 on its first visible bar
with neither detached Search nor an accessory and with both in place.
Index 3 also passed with each option separately. Programmatic selection
and a real tab tap still animated in UIKit, with zero and one app intent
respectively. The native reattachment test retained the exact controller
and selected tab and emitted no app intent. A repeat cold launch with
the selection logging and fixture code removed showed the same first
paint. The patched visual runs were on the simulator.

### Pre-iOS 26 standalone footer

The owner's 18.125-second iPhone XS recording matches Counter's
`icon_button.dart` HomePage. Its colored history, Updates badge, and
destination labels identify the direct Scaffold footer and application-owned
IndexedStack. The video does not identify the exact Natively revision or
iOS point release. The device is eligible for iOS 18 and absent from Apple's
iOS 26 compatibility list. [iOS 18 devices](https://support.apple.com/en-ie/104985) · [iOS 26 devices](https://support.apple.com/guide/iphone/iphone-models-compatible-with-ios-26-iphe3fa5df43/26)

At 4 seconds in the 886 × 1920 video, the pale strip begins at pixel
y=1805. Its 115-pixel extent corresponds to about 49 logical points on
the 375-point screen. The red badge spans x=110–150 and y=1812–1853 at
4 seconds on Chats and at 13 seconds on the plain Updates branch.

![The physical iPhone XS and three stock UIKit tab-bar frames](phase_15_navigation_bar_evidence/ios-legacy-footer-comparison.jpg)

The panels show the physical recording, stock independent UIKit offered
only its detached 49-point fit, stock independent UIKit offered that fit
plus the 34-point bottom inset, and stock controller-owned UIKit. The
stock comparisons used an iPhone 17e on iOS 26.4. The scratch executable
used SDK 27.1 sources and the public compatibility setting with a test-only
26.4 SDK build marker. Both correctly sized stock controls measured 83
points and placed the badge beside the icon. At 49 points, the stock
independent frame reproduced the out-of-frame glyphs and badge at label
height. The correctly sized paired stock tab bar can show scroll content
through its native material. UIKit uses the standard appearance for
the independent bar. [UIKit scroll-edge appearance](https://developer.apple.com/documentation/uikit/uitabbar/scrolledgeappearance) · [Compatibility setting](https://developer.apple.com/documentation/bundleresources/information-property-list/uidesignrequirescompatibility)

The pre-iOS 26 standalone footer now adds the effective bottom safe area
once to the detached native fit. The full native frame consumes the
ordinary Scaffold footer exclusion. UIKit lays out its icons and badge.
The modeled iOS 25 layout verifies body exclusion and the bootstrap
fixtures verify the mounted 64 + 34-point frame, measured from the bottom
edge. The paired controller keeps native sizing.

On 20 November, the normal `natively run --profile -t lib/icon_button.dart`
path launched Counter `com.natively.example.counter`, build 1, on the
physical iPhone XS (iOS 18.7.11, build 22H384). Xcode was 27.1
(`27A9275`) and the managed runtime was
`0.1.0-c61ae743ad8c7cf5ebd3152dd62442708f9987c7-bcaa7a6fdb8b4cf18ea6b935e1db6a70fd3945ac`.
The working tree was based on `9760e5d69fe8` with the uncommitted
footer correction. The executable and Dart app image SHA-256 were
`22660cb79b3e40feb244ebf2eb9ecbd8e2ab7883d32f88a5ded384780108c1e7`
and `5309b97cd5f7fcf0ceeecf1afc74dde3bf7c564ab6ecdf6b53f7cc580026ff63`.

The 1125 × 2436 Chats capture placed the footer boundary at y=2187, or
83 points from the screen bottom. The Updates badge sat beside its
glyph (red pixels y=2196–2249, glyph y=2209–2277) and above its label
(y=2300–2326). The pale footer continued through the home indicator
(black pixels y=2397–2411). The five destinations retained their
expanded UIKit placement with sidebar mode and scroll-down minimization
declared. The capture establishes the older-iOS visual fallback in Chats.
XCTest requested on-device passcode approval before driving taps. The
post-fix Updates page, Search activation, last-row reachability, and
spoken VoiceOver were outside this capture. VoiceOver was off and stayed
off. On 25 November, the XS was listed as paired without an active
connection. The prior test session and device reservation were closed.

On iOS 27, tapping Settings in the independent stock control advanced both
the indicator and accessibility selection even as the app kept its body
on Home. Reselect produced a second intent. In stock UITabBarController,
the first Settings request was vetoed, leaving Home selected and visible.
The next request was accepted and showed its real Settings child. Natively's
paired bar exposed Home as selected. The iOS 27 synchronous-reassignment
arm produced no observed intent after its tap and is inconclusive.

On iOS 26.4, the stock independent delegate entered with the old selection,
then UIKit committed the tapped item after the delegate returned. A separate
run synchronously reassigned the old item inside the delegate. UIKit still
committed the tapped item. Both the independent stock control and the
controller-managed stock control rendered floating glass on that runtime.
[UITabBar delegate](https://developer.apple.com/documentation/uikit/uitabbardelegate)
[UITabBarController pre-selection delegate](https://developer.apple.com/documentation/uikit/uitabbarcontrollerdelegate/tabbarcontroller(_:shouldselect:))

The owner approved the genuine standalone UITabBar with immediate UIKit
selection. This second crop shows four enabled Home, Settings and Profile
bars on the same iOS 27 simulator. From left to right it shows stock
standalone, production standalone, stock paired and production paired.

![Matched stock and production iOS 27 navigation bars](phase_15_navigation_bar_evidence/ios-27-production-bottom-bars.png)

In the production iOS 27 fixture, declining the app's part of a
Settings intent left the Home body mounted while UIKit selected Settings.
The selected trait survived an unrelated body rebuild. A reselect raised
the count once. Accepting a new tap advanced the app index. A programmatic
selection of disabled Profile did not emit an intent, and a direct disabled
tap made no change. A null callback blocked activation across the bar.
XCTest reported Profile's generated accessibility button
as enabled on this runtime even though UIKit disabled its interaction and
displayed the dimmed symbol. The paired shell keeps its native preselection
delegate and real child controllers.

## Paired release checks

| Environment | Verified through the public entry point |
| --- | --- |
| iPhone 17e, iOS 26.4 | Native taps, declined selection, retained route and state, branch and outer native Back. A separate run delayed the first Settings route, declined and then accepted a competing tab intent, kept the newer selection through failure, and opened Settings on retry. |
| iPad Pro 11-inch (M5), iOS 26.4 | A cold regular-width shell used UIKit's top tab treatment. Native selection, retained local route and local/root Back passed. |
| iPhone 17e, iOS 27.0 | The cold paired shell exposed the genuine glass bar and selected Home. XCTest verified a declined Settings tap, an accepted Settings tap, Home state retention, and local and app-wide native Back. |
| NativelyAvatarApi24, Android API 24, emulator-5582 | Actual Material clicks, declined selection, branch state retention, local and app-wide system Back. |
| Pixel 9 Pro Fold, Android API 37, emulator-5556 | The same routed shell exercised native selection, route retention and both system Back scopes. |

The [earlier scroll comparison](phase_15_navigation_shell_implementation.md#ios-tab-scroll-viewport-correction)
records drawing behind both chrome bands, once-only app padding and exact
matching scroll endpoints. This pass did not change paired scroll ownership.
The retained public test also delivers a late first viewport for a superseded
branch and confirms that its body has not mounted. An earlier provisional
standalone prototype produced an empty pane when pushing the shell.
The current footer declaration opened Browse from both a cold route and
a pushed standalone entry on iPadOS 26.4. Both entries switched to Saved,
returned to the retained Browse detail and exercised local Back. The
Android API 37 pushed entry also exercised system Back to its outer route.

### Pushed paired shell on iOS

The branch detail's native Back button worked, but a swipe on the
headerless paired route could leave the app stuck inside the shell
after the branch returned to its root. The outer route's eligible pan
was rejected while walking the real touch ancestry. The branch
navigation controller had three disabled recognizers. Farther up,
the paired tab controller had two enabled tap recognizers on its root
view.

The existing no-chrome gesture admission treats disabled recognizers
as inactive and lets the UIKit tab container's taps fail naturally when
the contact becomes a horizontal pan. Enabled branch Back, controls
and competing gestures elsewhere in the contacted subtree retain their
priority under the existing walk. UIKit still owns its tab actions,
navigation-controller containment and native transition execution.
Dart continues to own the committed routes. The iOS host reuses the
Phase 14 admission and settlement path. [ADR-0024](../adr/0024-ios-no-chrome-interactive-page-pop.md)

On iOS 26.4 iPhone Air and iOS 27.0 iPhone 17e, the pushed shell
retained Browse detail through Saved → Browse, used branch Back, cancelled
a short outer swipe and completed the longer one. Cold entry passed on
both. At Accessibility Large on iPad mini, the paired shell retained the
same detail and passed both scopes in a full-width window. At 375 points
in Windowed Apps, the shell retained the detail and a swipe from the
content area completed outer Back.

The follow-up hosted stock `UINavigationController` and the paired
shell in two launches of the same app at the same window geometry,
`(185, 32, 375, 958.5)`, on iPadOS 26.4. Both stayed on the pushed
page for swipes starting about 7, 17 and 28 points from the window's
leading edge. Both returned from an otherwise matching swipe starting
about 71 points inside. The Natively delegate admitted the three
near-edge starts and saw horizontal intent. Its recognizer never entered
the began state for them. The content swipe delivered both began and
ended. In a separate wider stock window, the near-edge drag changed the
window width from 744 to 689 points instead of popping the page.

The system window boundary takes priority in the tested configuration.
The framework continues to use its existing Back path for app-owned
content gestures. [Apple window management](https://support.apple.com/en-gb/125309) ·
[UIKit content pop gesture](https://developer.apple.com/documentation/uikit/uinavigationcontroller/interactivecontentpopgesturerecognizer)

The focused verification passed 38 native iOS tests for scroll geometry,
Search environment and route behavior, and 202 Dart tests for bootstrap,
the widget contract and measurement transport. The user-interface fixtures
used debug builds on existing devices.

### Swift fixture coverage

The image composition tests retain their independent mutation payloads and
now use the current decoder ABI for the packet header. The literal v8
header caused the v9 decoder to reject otherwise valid fixtures.

Two bounded runs reproduced the clipboard stall. The XCTest process was
waiting inside the direct UIKit pasteboard read in its own preflight.
The package runner has no foreground application. Its tests now exercise
ABI argument errors before pasteboard access and the macOS in-memory
round trip. The existing Counter foreground test owns the real UIKit
round trip and was outside this rerun. Clipboard permissions were
preserved.

The isolated image and clipboard run passed all six cases. The full
iOS 26.4 Swift package run recorded **318 passed, two existing
foreground-scene skips and zero failures**. All **81 macOS Swift
package tests** passed. Temporary runner installs, result bundles,
process samples and probe builds were removed after review.

## Accessibility evidence

XCTest observed genuine tab labels and selected traits. Android hierarchy
queries observed labels, selected traits, disabled items, and exclusion of
hidden IndexedStack bodies. A Fold TalkBack run started touch exploration
and produced TTS synthesis requests. The audible wording and actual spoken
focus traversal remain unverified. iOS VoiceOver requires a physical device
and was outside this simulator-only run.
[Apple accessibility testing guidance](https://developer.apple.com/documentation/accessibility/performing-accessibility-testing-for-your-app)

The oldest installed iOS runtime was 26.4. The pre-iOS 26 fallback still
requires device acceptance.

### Android follow-up

The API 24 emulator ran the public standalone footer with a retained
reverse history list and an ordinary fallback Search body. History row 29
kept the bounds `[40,1032][1040,1136]` through History → Calls → History.
Only the selected body appeared in the accessibility hierarchy. Search
selected its app-supplied results page and showed no text editor. At
system font scale 1.6, the tab remained usable and selected Calls.
The paired API 24 run opened the shell from an ordinary route, pushed a
Browse detail, retained it through Saved → Browse, and used Android Back
at both stack levels.

A second API 24 fixture placed a focusable draft field above the same
reverse list. After returning to History, the field acquired input focus
and row 29 was replaced on screen by the first rows. The otherwise
matching fixture without the draft field retained row 29. A stock
Android `ScrollView` with an offscreen draft retained its 2,076-pixel
offset after the same touch switch. The Natively focus trace showed
`View.setVisibility` notifying Android that a focusable view had become
available. On API 24, the window immediately selected the retained draft.
The normal focus-to-editor visibility path then scrolled to it.

The Android host now suspends the retained branch parent's descendant
focus admission for the synchronous reveal when Android is below API 28
and the window is in touch mode. It restores the exact prior setting
before leaving the visibility mutation. Dart still owns the selected
branch and the logical focus request. Android still chooses and reveals
the editor for actual focus actions. This reuses the existing visibility
and focus paths without a new widget, wire field or deferred focus
operation. [IndexedStack ownership](../adr/0014-stack-layout-and-parent-data.md#accepted-amendment--standalone-indexedstack-2026-11-19)

Without the correction, the new Counter instrumentation test failed
because the editor took focus on reveal. With the correction on API 24,
the same draft text and viewport remained visible on return, and the
editor focused on a deliberate tap. On the same API 24 emulator, a
D-pad event entered keyboard focus mode. D-pad Center revealed the
branch and left focus on the activated button. Tab advanced native
focus. The separate public NavigationBar fixture retained row 29 at
`[0,1060][1080,1164]`. The API 37
IndexedStack test also passed native keyboard dismissal, retained
selection and scroll offset, hidden-branch accessibility and outside
editor focus.

The Pixel 10 Pro on API 37 retained reverse History row 29 at
`[60,1596][1220,1752]` through Calls and back, and opened the ordinary
Search body. The Search item also fitted at system font scale 1.6.
The pushed paired shell retained Browse detail through Saved and back,
and passed local and outer Android Back.
The device exercised Material focus and activation with injected
keyboard events. Its hierarchy showed Communities both focused and
selected after directional input and activation. TalkBack's display-speech
overlay exposed selected-state wording. App tab labels, full screen-reader
traversal and audible announcements require a separate verified run.
[Android accessibility testing](https://developer.android.com/guide/topics/ui/accessibility/testing)

## Initial Apple-first native API sequence

The initial slice covered flat paired UIKit presentation and scroll
minimization. App-authored tab IDs are reserved for a feature that
actually requires persistent identity. Subsequent review covers grouped
tabs and compact routing, user customization and its selection rules,
accessory hosting and fallback, route-scoped visibility, Search
activation variants, scoped styling and iOS 27 prominence. The
[Apple-first gap matrix](phase_15_ios_navigation_bar_api_proposal_2026-11-20.md)
records the open design decisions and test boundaries.

In the flat public API fixture on iPhone 17e, iOS 26.4, omission, explicit
`.automatic` and `.never` kept the bar expanded during the tested list
gestures. Stock UIKit showed the same default on that runtime. Opt-in
`.onScrollDown` on an ordinary list and `.onScrollUp` on a bottom-anchored
list both collapsed the selected item from 94 × 54 to 48 × 48 points.
Tapping that item restored the bar and preserved each scrolled position.
The paired Search default, paired scroll-down Search and standalone Search
passed query entry, result scrolling and Close. Native Back returned a
paired branch to its origin under `.onScrollDown`. Android API 37 kept its
Material bar while scrolling and preserved the Browse offset when leaving
and returning from an ordinary Search branch.

iPad mini on iPadOS 26.4 exercised both orientations with flat keyed bodies.
`.tabBar`, `.automatic` and omission used the top strip. `.tabSidebar`
offered the native toggle. A declined sidebar request retained Browse,
and a subsequent accepted request showed Saved and kept it through
rotation. A separately forced compact trait used UIKit's bottom strip
with both destinations. This checks compact trait adaptation. A real
narrow iPad window and pre-iOS 26 device behavior remain pending.

A separate route-first iPad list fixture reproduced a cold blank branch with
both `.tabSidebar` and the old expanded policy (`.never` with mode omitted).
The staged viewport frame stayed 744 × 1133 points. Between drawable evidence
and PUBLISH, UIKit changed the top safe area from 96 to 32 points and the
publication was rejected as stale (`-30`). In a matched rootless launch the
selected pane also reported 32 points through the normal viewport callback.
That update alone left the last staging revision in place.

The initial paired iOS tab publication now invalidates the rejected proof
and asks for one fresh stage revision under the original identity. In the
rootless iPad fixture, both the expanded policy and `.tabSidebar` with
`.onScrollDown` proved revision 4 at 96 points, rejected revision 4 at
PUBLISH, and proved revision 5 at 32 points. In a repeat of each policy,
UIKit reached 32 points before revision 4, which published without
restaging. The successful runs emitted no application-facing `-30`.
The bootstrap regression exercises
a zero-mutation refresh, duplicate old evidence, promotion only after the
matching PUBLISHED, and a second rejection that reports the failure
without new retries.

Both iPadOS 26.4 UI runs cold-launched into visible list content and
scrolled it. A feed row moved from y=1047 to y=738.5 under the expanded
policy and to y=715.5 under `.onScrollDown`. UIKit kept the regular-width
top strip visible during these scrolls. Both runs pushed a Browse detail
route, selected Saved, rotated from 744 × 1133 to 1133 × 744, and returned
to the same Browse detail route. The sidebar run selected Saved and
Browse through native sidebar cells.

The paired flat options have iPhone collapse and restore evidence and
routed regular-width iPad acceptance. On iPadOS 26.4 the system Windowed
Apps resize handle narrowed a live paired shell from 744 to about 366
points. UIKit switched from a top strip to a bottom strip. Saved and
Browse remained tappable and returning to Browse restored its detail.
The pre-iOS 26 runtime range and spoken VoiceOver remain unverified.
The paired `NavigationBar(ios: …)` declaration forwards mode and scroll
policies to UIKit. Bootstrap tests check the footer declaration on iOS 17,
18 and 26 and Android API 37. The ordinary Scaffold
regression verifies that a shared standalone declaration keeps its body,
tab callbacks and legacy metadata on Android, on iOS 17 for both policies,
and on iOS 18 and 25 for minimization and flat mode. These fallback
checks use modeled host versions. The earliest installed iOS device
runtime is 26.4.
[API proposal](phase_15_ios_navigation_bar_api_proposal_2026-11-20.md#forwarding-and-migration)
On iPadOS 26.4 the paired footer spelling cold-launched a routed list,
opened the native sidebar, and activated Saved through its native cell.
The [standalone containment probe](phase_15_ios_standalone_tab_containment_2026-11-20.md)
records a separate stock UIKit mapping and its limits.

### Standalone production controller and sidebar

The production implementation uses the direct Scaffold footer to nominate
the visible body scroll. UIKit associates that exact scroll with the active
placeholder pane and binds only when the pane or scroll identity changes.
A UIKit layout callback handles the initial attachment ordering. The body
stays in the route and keeps its existing inset owner. No-AppBar scroll
minimization was verified with its existing inset behavior.

On iPhone 17e, `.automatic` and `.never` kept the expanded control
in these gestures. With `.onScrollDown`, the native selected item
changed from 82 to 48 points without Search and from 74 to 48 points with
detached Search. A bottom-anchored scroll using `.onScrollUp` reached
the same collapsed widths. The fixture exercised ordinary and programmatic
selection, a declined body change while UIKit selected the item, and
cancelled and completed native edge-swipe Back. Search entry, query,
results and Close were exercised separately. Clearing and re-enabling
the policy after a declined body change preserved UIKit's selected
item and the app's retained body without another callback.

The [reverse anchor](phase_15_ios_standalone_viewport_followups.md#reverse-anchor-after-a-branch-switch)
and [Search viewport](phase_15_ios_standalone_viewport_followups.md#intermittent-viewport-position-after-search-close)
corrections cover separate native geometry paths. Both failures reproduced
with iOS options omitted.

The iPadOS 26.4 sidebar changed the left-to-right Chat action's physical
x from 20 to 300 points. In RTL UIKit placed the sidebar on the right and
the action stayed at x=20. The nested native AppBar remained usable as part
of the retained route. Both directions kept Calls visible after rotation to
1133 × 744 points and restored the bottom strip after a controlled compact
trait change. A subsequent standalone Windowed Apps run used the system
resize handle to narrow the iPad mini window from 744 to 375 points.
The tab bar occupied the bottom 72 points and Calls → Chats restored
the retained list. Spoken VoiceOver acceptance remains open.

On iOS 18–25 standalone `.automatic` matches omission for ungrouped
destinations and `.tabBar` requests the existing expanded flat UIKit
selector. `.tabSidebar` uses the approved flat fallback while sidebar
geometry on those releases is unverified. Bootstrap tests at iOS 18 and
25 compare the complete native configuration against omission and
exercise clearing, programmatic selection and user callbacks. Separate
iOS 26 cases still require modern host capabilities. The matching
legacy native flat selector passed ordinary selection on iOS 26.4.
Actual iOS 18–25 fallback and geometry acceptance remain open.

The [standalone viewport record](phase_15_ios_standalone_tab_overlay.md)
contains the matched stock and Counter evidence for the separate floating
bar clipping correction.

## Native sizing

The independent Android footer uses the Material view's measured intrinsic
height at its offered width and applies the ambient safe area once.
On API 24, stock and Natively both measured 64dp at 540dp width and
normal font scale, 70dp at the same width after font scale settled at 1.6,
and 64dp at 700dp width with normal font scale. Material also widened and
repositioned the items at the wider offer. The detached stock view receives
its existing indicator height after item widths become available, matching
the mounted Material measurement pass. The foreground compact fixture
separately showed the bottom inset preserved with a 48dp system area.
[Material BottomNavigationView](https://github.com/material-components/material-components-android/blob/1.14.0/docs/components/BottomNavigation.md)

## UIKit Search role probe

The stock standalone and controller-managed fixtures shared the same
iPhone 17e simulator and SDK. Standalone UIKit's system Search item used
an ordinary 95-point slot and delivered an immediate selection with no
search field. The native controller-managed Search tab showed a detached
magnifier. With a ready UINavigationController and UISearchController,
the first tap focused the field, displayed the system keyboard, accepted
`tea` and updated the app results. The native Close button restored Home
and UIKit reported one completed Search-to-Home transition. Deferring
programmatic selection after a preselection rejection still focused an
already prepared search controller. Adding a nested child navigator
after the Search selection made the field appear without autofocus.
[UIKit UISearchTab](https://developer.apple.com/documentation/uikit/uisearchtab)
[UIKit automatic Search activation](https://developer.apple.com/documentation/uikit/uisearchtab/automaticallyactivatessearch)

![Stock iOS 27 Search roles](phase_15_navigation_bar_evidence/ios-27-stock-search-roles.png)

## Paired Search implementation checks

The paired role reuses the existing AppBarSearch editor and results lifecycle.
On compact iOS 27 the UIKit role supplied the separate magnifier, editor and
Close control. Typing `tea` in the native field produced the Dart
`Catalog results: tea` view. The stock and Natively examples below use
different numbers of ordinary tabs. The active Natively capture includes the
keyboard.

![Stock and Natively's paired iOS 27 Search](phase_15_navigation_bar_evidence/ios-27-paired-search-prototype.png)

The app can decline or defer the Search intent. With a deferred intent the
fixture set two queries before accepting. Results mounted once against the
measured native viewport and first received the latest query. The earlier
query did not appear. The accepted Close returned to the retained Home pane
and disposed that one results instance.

Stock UIKit sent the same prior-tab request for native Close and a direct
tap on the visible collapsed prior tab. Both requests arrived while the
editor was active. Vetoing either dismissed the editor and keyboard and
kept Search selected. The paired implementation uses the existing
`onDestinationSelected` for both. Accepting Close selected Home with
exactly two total callbacks for opening and returning.

An injected first-visit route failure originally left native publication
release pending after the old stage aborted. The inner Navigator reported
the outer Search pane and editor as its inherited transition endpoints.
The scoped staged-page check now identifies that ancestor-owned transition.
The iOS 27 retry test restored Home and its retained counter, dismissed the
editor and keyboard, retried the same branch, entered `tea`, showed its Dart
results and returned through Close.
[UIKit transition coordinator](https://developer.apple.com/documentation/uikit/uiviewcontroller/transitioncoordinator)
[UIKit presented controller](https://developer.apple.com/documentation/uikit/uiviewcontroller/presentedviewcontroller)

On compact iOS 27, a cold failure exposed a native search field with the
keyboard closed. Its inner Navigator obtained authoritative metrics before
UIKit's editor presentation began. A covered first staging attempt could
also delay the retained Home branch's redraw and actions when the app
accepted the return. The paired host now offers the Search branch viewport
after UIKit dismisses the editor and Search remains selected. Results
still use their separate native viewport while the editor is active.
The visible branch can then follow ordinary route preparation and
appearance, without staging behind the editor.

A second finding concerned the visible collapsed prior-tab control. XCTest
first confirmed that this control and the active search field occupied the
same native row, then tapped the real control. On both compact iOS versions
the callback sequence was Search followed by the prior destination. Some
veto trials left the underlying Search controller active after UIKit
removed the field. When this happens the host asks UIKit to dismiss that
same controller through its public activation property. An already
running UIKit transition needs no request. The app continues to own the
selection decision.

The final compact iPhone 17e runs on iOS 26.4 and 27 each passed four
cold first entries with a genuine software keyboard and a typed query
rendered in Dart results. On each runtime the actual collapsed prior-tab tap
passed both acceptance and veto with callbacks `[2, 0]`. Acceptance
restored Home and its retained counter. Veto kept Search selected and
revealed its real branch. Declining native Close also revealed the Search
body with the same callback sequence after the editor and keyboard
dismissed. The fixture used UIKit's public responder action to fold the
software keyboard when preparing the direct tap, then tapped the real
visible prior-tab control.

![Collapsed prior tab, accepted return to Home, and veto revealing Search](phase_15_navigation_bar_evidence/ios-27-paired-search-returns.jpg)

[UIKit Search activation](https://developer.apple.com/documentation/uikit/uisearchtab/automaticallyactivatessearch)
[UIKit tab selection delegate](https://developer.apple.com/documentation/uikit/uitabbarcontrollerdelegate/tabbarcontroller(_:shouldselecttab:))
[UIKit route appearance](https://developer.apple.com/documentation/uikit/uiviewcontroller/viewisappearing(_:))

## Chat startup and inactive UIKit scenes

The current five-destination Chat launched in Debug on iOS 27 with
Garden plans and the real paired footer. Profile builds are unavailable on
these Flutter Zero simulators. The reported physical iPhone run remains
separate.

A scratch copy of the current Chat launcher started Dart while a real system
permission alert held its attached scene foreground inactive. The unpatched
iOS 27 host rejected the first `PublicationOpenMutation` in the native
callback flush and subsequent timer flushes with error `-28`. The selected
pane was boundary 5, the prior root was zero and the first Navigator
candidate was 10. UIKit supplied a window and 390 × 844 points of bounds.
The failed requirement was the window scene's foreground-active state.

The paired UIKit shell now delivers the selected pane's viewport only while
its own window scene is foreground active. That scene's activation
notification resamples the viewport. The initial publication still uses
the existing native window, scene and geometry checks.

The patched ordinary cold launch in iOS 26.4 Debug recorded one successful
initial OPEN and one Dart State mount for the first branch. The controlled
iOS 26.4 run showed the alert after the native scene's first activation, then
cold-started Dart at state 1. It opened zero branch publications while
inactive. After dismissal, the scene sent its activation notification and the
shell opened publication 1 for pane 5 and candidate 10 once. The first Dart
branch mounted once. XCTest switched to Calls and back to Garden plans.
The traced process produced zero `-28` errors.
[UIKit scene activation notification](https://developer.apple.com/documentation/uikit/uiscene/didactivatenotification)

An ordinary iOS 27 cold launch after a simulator restart independently
exercised the same transition. The attached pane first reported state 1.
The same scene activated, the shell resampled, and one OPEN for pane 5 and
candidate 10 completed. The Dart first branch mounted once and Garden plans
rendered with all five destinations. The process produced zero `-28` errors.

![Chat body and footer after scene activation on iOS 26.4](phase_15_navigation_bar_evidence/chat-after-scene-activation-ios-26.png)

## iOS 27 prominent destinations

The sole declaration is `NavigationBar.ios.prominentDestinationIndex`.
The coordinated review approved paired metadata v5 and standalone
metadata v6. The existing Dart projections, UIKit tab controllers,
retained pane roots and standalone Search overlay provide the mapping.
No new host or route abstraction was introduced. Dart owns the authored
destination and body selection. The paired projection commits branch
selection through the existing app callback. UIKit owns the tab chrome,
standalone native selection, and its collapsed presentation.

A stock iPhone 17e on iOS 27.0 exposed no ordinary IDs in the legacy
controller's `tabs` array. A modern ordinary tab with an ID moved into the
trailing slot while the Library tab stayed selected. Paired shells now
keep the same modern tab path with the option omitted, set, changed, and
cleared on iOS 27 and later. Native Search on iOS 26 keeps its existing
modern path. Earlier ordinary shells keep their native legacy path.

| Run | Observed result |
| --- | --- |
| Paired, iPhone 17e, iOS 27.0 | Untouched Library stayed selected when Scores moved to the native trailing 62 × 62 pt frame. Emphasis moved to Library and clearing returned to the original geometry. Disabled tap was silent, Scores veto kept Library, and accepting Scores retained its detail through a branch switch. Branch Back, outer swipe Back, and collapse passed. In collapse, Library and prominent Scores measured 48 × 48 pt each. |
| Paired Search, same device | Default Search was trailing. Explicit Scores and Library each took the prominent position. Clearing restored Search; native entry opened the editor and Close returned to Library. |
| Standalone, same device | Prominence alone attached the route-local controller. An app-body button remained clickable. A Scores tap immediately highlighted the native item and emitted exactly one callback while the app kept the Library body. Changing and clearing prominence preserved that selection. Programmatic selection and outer Back passed. |
| Standalone Search and scroll, same device | Clearing restored default Search and exit restored the origin. Prominence alone stayed expanded during a swipe. Adding scroll-down minimization collapsed Library and Scores to 48 × 48 pt. |

The Dart bootstrap and widget suites cover the host capability gates,
wire versions, ordinary destination validation, clearing and earlier-iOS
and Android fallback. Focused native tests exercise retained controllers,
veto, default restoration, display metadata and malformed payloads.
Flutter 3.47.2 / Dart 3.13.2 at `d3b14c876900e553bc736ca19295fc09e3853e8e`
is the pinned public baseline. Indexed prominence is a Natively extension.
The constructor/property classifications stay in the complete pinned
audit. [API fidelity](../API_FIDELITY.md#navigationbar--adr-0053)

On iPad Pro 11-inch with iPadOS 27.0, the real resize handle narrowed the
window from 834 to about 364 points. The native tabs moved from y=90
to the bottom of the window and the prominent tab reached about 62 ×
62 points. A declined Scores tap preserved the native Scores selection
and the app's Library body. After moving emphasis to Library with Scores
still selected, widening back to 834 points returned the tabs to y=90.
Clearing the option then preserved Scores.

## Paired persistent Search

`NavigationBar.ios.automaticallyActivatesSearch: false` uses the existing
Search editor and retained Shell/Router viewport. It asks UIKit to defer
editor activation. The browser can publish its own route immediately.
Dart still owns branch selection and browse state. UIKit owns its compact
field, editor activity, keyboard, results presentation and dismissal.
There is no new editor, focus coordinator or route object.

Public-entry runs passed on iPhone 17e with iOS 26.4 and 27.0. A declined
tap kept Home visible. A programmatic switch revealed Browse with no
keyboard. A browse action requested the editor, and explicitly focusing
its field allowed the software keyboard to enter `sun`. The native
results view showed `Results for sun`. Closing returned to the same
Search branch and the existing browse mark. Pushing a detail and tapping
its native Back returned to Browse. Switching to Home and tapping Search
again preserved the mark and kept the keyboard closed. Omission kept
the automatic launcher: tapping Search opened its editor and keyboard,
and Close returned to Home. On iOS 26.4, selected idle Search may expose
a compact SearchField in the accessibility tree instead of a selected
Search button. The field's presence alone does not indicate activation.
[Native Search activation](https://developer.apple.com/documentation/uikit/uisearchtab/automaticallyactivatessearch)

The earlier-runtime contract retains an ordinary browse destination and
uses the app's own entry to functional search. The Android fixture supplies
a normal Navigator route and TextField. Standalone iOS Search keeps its
current launcher. Supporting a persistent detached role would require a
separate decision about the body hit region, ordinary selection intent,
and who supplies the visible Search browse content.

Android API 37 on Pixel 9 Pro Fold used the actual Material tab. It kept
Home on veto, opened Browse without a native Search editor and used the
app's ordinary Catalogue search route. The active IME composed `すｎ`,
which the fallback TextField received and displayed as the query in its
results. Android Back returned to the same Browse mark. Switching away
and back also preserved the mark.

## Paired bottom accessory

This uses the existing detached `NativePresentationRoot`, canonical
native registry, route environment and configured native buttons.
UIKit owns the `UITabAccessory` outside rectangle, clipping, trait,
transition and interaction. Natively publishes the measured bounds and
layout direction through the existing controller event path. Dart owns
the builder, the app playback controller and descendant layout. No
custom tab strip, second renderer or navigation owner is involved.
[Slot contract](../adr/0045-native-subtree-hosting-for-appbar-composition.md#paired-uikit-bottom-accessory)

Stock UIKit on iOS 27 placed the same interactive accessory in a
348 × 48 pt regular frame and a 272 × 48 pt inline frame. Taps before
and after collapse advanced the control's own count once each. A reverse
gesture returned to the regular frame with the same count.

Through the Natively public footer on iPhone 17e with iOS 27.0, the
control's own state changed from Regular to Inline through real scroll
collapse. The regular button was reachable at (149, 714.5) with a
92 × 29 pt frame, and the inline button was reachable at (182, 777.5)
with an 88 × 29 pt frame. Each native tap changed the shared playback
state and advanced the local count once. The fixture returned the
content to the top, then used UIKit's collapsed Feed button to expand
when chrome stayed collapsed. The restored accessory kept the count.
Switching branches retained it. Explicit removal left the body playback
control usable, and adding it back created fresh local state with the
same shared playback state.

On iPad Pro 11-inch with iPadOS 27.0, the system resize handle changed
the window from 834 to 375 points and back. The accessory's regular
button moved with UIKit, retained its count and accepted a tap in the
narrow window. The widened window exposed the same state and a hittable
button. Android API 37 omitted the accessory and the ordinary playback
button accepted a native tap. Its state survived switching to Saved
and back. The earlier-iOS fallback and old-host rejection are covered
by the Dart projection fixtures.

The public hosted accessory also passed the same collapse, re-expand,
interaction and removal test on iOS 26.4 using its ordinary paired
controller. XCTest reported native button names and hit regions in
regular and inline placement. A Full Keyboard Access run on iPadOS 27
enabled the setting and restored it afterwards. The accessory did not
report focus from the injected Tab events. The simulator host keyboard
connection was off, and a stock parity attempt could not enable Full
Keyboard Access for that run. External keyboard activation and spoken
VoiceOver remain open.

## Standalone bottom accessory

Capability 10 reuses the route-local controller and the paired accessory's
UIKit host. Dart keeps the app's retained body, selection and route
stack. Natively reports the UIKit allocation to the existing detached
root and applies the resting clearance to the Scaffold's footer and
eligible scroll content.

Unmodified Chat launched from its normal entry point on iPhone 17e. In
iOS 26.4, its accessory label moved from y=720.5 to y=783.5 points on a
real Chats list swipe. Calls and Chats switched through the app-owned
IndexedStack. Detached Search opened the keyboard, showed the result of
a typed query, and returned to the accessory on Close. An iOS 27 run
used a disposable test entry to open Chat's existing conversation route.
The native Back button returned to the Chats list and accessory.

An interactive standalone fixture exercised both placements and native
button taps on iOS 26.4 and 27.0, with and without detached Search.
Each accepted tap advanced the count once. Reverse scroll, Search Close
and route Back returned the same state. Removing and adding the builder
created a fresh accessory subtree while keeping the footer and body.
At rest, the final row's 68-point frame ended at y=705, where UIKit's
48-point accessory began in the 844-point viewport. The row accepted
a tap and the subsequent native Back returned to the same list.

Regular iPadOS 27 accepted the accessory button. A host reporting
capability 9 kept the app-owned controls and Back on iPhone and iPad.
Android API 37 kept ordinary selection, a body control and system Back.
Earlier iOS is covered by modeled Dart projection. External keyboard
focus and spoken VoiceOver remain open.

### Standalone accessory at cold scene activation

The supplied iPhone 14 Pro Max Profile recording shows the regular accessory
shell empty over the loading indicator and again after contacts arrive. Its
content first appears in regular placement as scrolling starts, then moves
inline. The physical recording establishes that sequence. The following
Debug simulator runs isolate one cause of that symptom.

On iOS 27.0, a system permission alert held the attached scene inactive while
Dart started. The host had registered the viewport event and UIKit had sized
the regular accessory and its empty root to 348 × 48 points. The sample was
correctly withheld while inactive. The former standalone controller had no
activation trigger. Dismissing the system alert sent no viewport at rest,
so the Dart accessory builder never ran. An ordinary cold launch in the
same build sampled after activation, dispatched the regular viewport on the
registered bar and painted Now Playing and both controls.

The standalone controller now samples on its own window scene's activation,
through the same coalesced path as UIKit layout and placement changes. The
observer follows the current window. The existing foreground gate and
payload deduplication still apply. [UIKit scene activation](https://developer.apple.com/documentation/uikit/uiscene/didactivatenotification)

With the correction, the controlled iOS 26.4 and 27.0 Debug runs delivered
the regular viewport about 6 ms after sampling was requested by activation.
Dart built it and the title, Play and Forward were visible before a Chat
gesture while contact delivery was held. Normal cold runs also passed on
both simulators. An arm64 iPhoneOS Profile build of the authored Chat source
compiled. A patched Profile launch on the physical device needs separate
verification.

The foreground native regression withheld the first allocation environment
after layout and then posted the owning scene's activation notification.
The old controller emitted zero viewports. The corrected controller emitted
one regular viewport and a duplicate notification emitted no additional
event. On iOS 27 Debug, a counted accessory retained one tap through collapse,
advanced once on its inline tap, and retained both taps through Search Close.
A separate conversation Back run retained the play count and regular y=720.5
position.

### Accessory rebuilds during allocation changes

A matched Chat scroll and reverse on iOS 27.0 Debug counted UIKit allocation
samples, emitted viewports, detached Dart root layouts, app builder calls and
`MiniPlayer.build` calls separately. Before the correction there were 69 samples,
6 emitted viewports, 2 accessory root layouts, 70 builder calls and 70 MiniPlayer
builds. The corrected run had 67 samples, 7 emitted viewports, 2 root layouts,
and 2 calls at each build layer. The two calls corresponded to inline and
regular placement. Both runs laid out the root at 348 → 210 → 348 points wide
and displayed the label at 215 → 123.7 → 215 points wide.

A separate diagnostic scroll saw six viewport events and 56 standalone
projection updates carrying the same app declaration. The projection's own
inherited dependencies did not invalidate it during that interval. The
repeated projection updates now leave the accessory content widget alone.

Standalone and paired projections reuse the accessory content widget for the
same app declaration and placement. The detached root still consumes every
distinct allocation. Standalone also uses the latest resting clearance.
Tests exercise width and clearance changes, a new app builder, retained
button identity and state, and independent MediaQuery and Theme changes with
the same declaration. The instrumented Chat runner also passed first paint,
keyboard and Search Close, and conversation Back.

### Standalone late scroll association

On the same iPhone 17e with iOS 27.0, a 386.7-point drag began at the
top of Chat and the interactive fixture in the same 390 × 844-point
viewport. In both apps, the pointer identity of the scroll view receiving
the pan matched the selected pane's `.bottom` content scroll view. Chat
also used that scroll view for its large title. It moved 334.7 logical
points as the title collapsed. The accessory remained regular. In the
fixture, UIKit moved the accessory to inline during the drag and restored
regular placement on the reverse drag. Reporting host capability 9 in
Chat omitted the accessory and reproduced the lack of minimization. The
Chats tab stayed 76.6 points wide.

The fixture reproduced the difference with four ordinary tabs, the
last ordinary tab selected, detached Search, and a managed large title.
With the list present during the first tab presentation, the accessory
button moved from y=714.5 to y=777.5 points and back. Delaying the list
by 850 ms kept the button at y=714.5 through both drags, on a cold root
and on a pushed route. On iOS 26.4, a cold delayed mount also kept
regular placement, while actual Chat completed the transition after
switching to Calls and back. The same switch on iOS 27 kept Chat regular.

The stock UIKit control reproduced the timing difference on both
runtimes. It used a large-title navigation route and a sibling scroll,
four ordinary tabs with the last selected, and Search. Attaching the
scroll during the initial presentation moved the accessory from y=705
to y=768 points and back. Attaching the scroll 850 ms after appearance
left the accessory at y=705 for both drags. The selected pane's bottom
observation and pan target matched. Reordering the native AppBar and
tab scroll associations, setting the observation on the tab controller,
and waiting to request minimization until the scroll was available each
left Chat's accessory regular. The mapping
continues to use UIKit's native minimization policy and preserves Chat's
app-owned body and Navigator.
[UIKit content scroll view](https://developer.apple.com/documentation/uikit/uiviewcontroller/setcontentscrollview(_:for:)) ·
[UIKit scroll minimization](https://developer.apple.com/documentation/uikit/uitabbarcontroller/minimizebehavior/onscrolldown)

The November 25 recording also showed recovery after Search Close. On
iOS 27.0, both Chat drags started at logical zero, travelled 395 points
and ended at logical 343. The cold pane appeared before its bottom
observation was set. Opening Search made the pane disappear. Closing
Search selected the same pane and associated the same scroll before its
next `viewDidAppear`. The ensuing drag moved the accessory from regular
to inline and reversing restored it. Stock UIKit with the same late
sibling scroll, integrated Search and Close reproduced the difference
between the cold and post-Close drags. The framework keeps the existing
native selection and scroll association.

#### Cold Chat data readiness

The 15:29 recording on November 25 showed the same split between the
first cold drag and the first drag after Search Close. Chat's initial
build had the progress indicator in its body while the remote request
was pending. In two instrumented iOS 27.0 runs, UIKit's pane appeared
without a primary scroll. The request returned 100 rows 145 ms and
230 ms after appearance, and the native list associated 50 ms and
58 ms after the row-bearing Dart builds. Moving the existing native
association before the overlay entered the visible route left Chat's
cold behavior unchanged.

The stock control kept a real empty scroll in place from the first
appearance and populated it 850 ms later. On iOS 26.4 and 27.0 the
first drag moved the accessory from y=705 to y=768 points and reverse
returned it to y=705. Search Close preserved the same behavior. This
isolates the presence of the scroll view from the availability of data.
UIKit also minimized for a late list inserted directly into the selected
pane on iOS 27.0 and restored it on reverse, before and after Search.
The late sibling still stayed expanded with a `contentScrollView(for:)`
override that returned the observed list. The approved standalone
composition keeps that sibling in its existing route.

In a separate disposable app arm, keeping Chat's existing empty list
mounted during the same remote request let the current framework associate
it before the pane appeared. The first eligible drag and reverse worked
on iOS 26.4 and 27.0, followed by the same result after Search Close.
The unmodified loading indicator-to-list flow still needed the late
scroll solution below.

#### Hosted primary scroll probe

The native prototype moved just Chat's nominated, already mounted scroll
subtree into the selected ordinary UIKit pane after the rows arrived.
Chat's original loading indicator-to-list transition ran in both the
hosted and sibling arms. The iOS 27.0 sibling arm stayed at the regular
label y=720.5 on the first drag. The hosted arm moved y=720.5 → 775 → 720.5,
both before and after Search. The same sequence passed on iOS 26.4. Both
arms had a 390 × 844-point scroll viewport, a large AppBar at y=47 with
106-point height, and a first row label at y=175 when resting. Hosted
Chat's AppBar menu, native Search results, and Close remained reachable.

The insets measurement found 34 points of adjusted bottom inset in the
sibling route and 139 points inside the hosted pane. Both originally
retained 9,105 points of Dart scroll content for 9,000 points of rows.
The geometry control removed the 105-point sibling supplement while
the hosted pane provided its own inset. The combined native bottom inset
and scroll extent returned to 9,139 points on both tested runtimes.
The corrected iOS 27.0 geometry arm also passed the cold, reverse and
post-Search drags.

A pushed test route reused the same Chat loading and body. Native Play
and Forward each advanced their fixture count once with the keyboard
offscreen in Search. Close and Calls → Chats preserved the counters,
the Dart state and the native scroll identity. Calls and Chats each
emitted one selection callback. An actual enclosing edge Back cancelled
at 13.3% and preserved the same Chat. A second gesture completed at
65.6% and returned to the launcher. UIKit reported both interaction
outcomes. The disposable probe leaves ABI, rotation, additional body
compositions, and earlier iOS runtime admission for review.
[Approved placement boundary](../adr/0056-standalone-hosted-primary-scroll.md)

#### Hosted primary scroll production

Unchanged Chat launched through its normal Dart entry on the iOS 27.0
iPhone 17e simulator. Now Playing moved from y=720.5 to y=775 on the first
drag after its remote list arrived, then to y=720.5 on the reverse. The
scroll viewport stayed at 390 × 844 points. The AppBar menu, keyboard, typed
query, result state, Search Close and Calls → Chats worked. The drag and
reverse passed again after Search. In the rotation test, the viewport
changed to 844 × 390 and returned to 390 × 844. The returned portrait route
minimized, expanded and opened Search again.

The same iPhone also ran Chat's newly authored Plus → Continue with Email →
conversation path. The cold drag and reverse repeated y=720.5 → 775 → 720.5.
Native conversation Back restored the list and Now Playing at y=720.5.

Dart tests cover capability 11, old-host and earlier-OS encoding, A → B
replacement, stale positive acknowledgement, explicit release, policy
clear/re-enable and removal. UIKit tests exercise restoration of A's index
and frame, A → B within one run-loop turn without a stale zero, a genuine
release, re-registering the same B and bar retirement. An uncommitted
candidate is rejected at the existing publication gate. Native dispatch
samples the physical attachment and calls Dart synchronously through the
existing FFI callback.

A foreground Runner test exercised the native publication host. Validation
left A in its native pane. Opening the hold restored the same A at its
canonical sibling index. The host staged the replacement under its hidden
compartment, rejected placement, then released it on abort. The observed
reports were `[2, 0]`, with A still registered and no report for the
candidate.

On the same iOS 27.0 phone, the explicitly selected hosted and sibling
16-row routes measured the last row button at y=656.5 with a 29-point
height. The accessory button started at y=714.5, giving the same 29-point gap.
The last row opened the conversation in both. Initially the hosted row
returned at y=896.5 after Back. The native trace showed that the route left
the window twice during the push. Each detach replaced the pane's 139-point
bottom inset with the sibling's 34-point inset. Keeping the UIKit pane
through temporary coverage made both routes return at y=656.5 with the
same row still hittable.

The counted accessory advanced once per tap in regular, inline and
keyboard-dismissed Search. Search Close, Calls → Messages, and the
conversation Back action preserved the count. Each Calls selection
advanced the app's selection count once. A short enclosing edge drag
left the route and its counter in place. The longer edge drag returned
to the launcher in both routes.

Removing and re-adding the footer left the body interactive and installed
a fresh accessory. In a route with two retained list branches, Messages →
Calls moved the active association to the Calls list. That list minimized
and expanded on its first drag and reverse. Returning to Messages restored
its list.

A direct keyed `ListView` replacement inside an
`IndexedStack` reached the existing Dart publication error in both the
iOS 27 hosted and iOS 26.4 sibling runs. This replacement reaches the
ordinary-refill gate with a published `UIScrollView` child where that gate
requires a `UIView` root. The native replacement and revocation checks
above exercise the admitted association independently of that restriction.

The unchanged iOS 26.4 Chat kept sibling observation. It remained at
y=720.5 on its first cold drag, and native Search, the keyboard, query,
result state and Close worked. The first post-Search drag reached y=775.
The single observed reverse in that replay stayed inline. Capability 11
placement remains scoped to iOS 27+ compact iPhone.

### Standalone accessory during detached Search

Starting inline on iOS 27, UIKit moved the accessory into the regular
334 × 48-point Search allocation at x=28, y=712. Before the correction,
the counted Chat fixture kept its 67-point inline label width. Once
the keyboard was dismissed by dragging results, a tap on its visible
Play control reached the accessory subtree in UIKit but failed to
advance the count. The standalone overlay had excluded accessory hits
throughout the Search selection.

The same stock sequence dismissed the keyboard while keeping the editor
and accessory visible. UIKit delivered the tap to the accessory button
and advanced its counter once. The framework now projects the current
native allocation during Search and accepts the descendant that UIKit
hit testing selects. It keeps the origin route's last ordinary resting
clearance. The counted fixture measured a 191-point label after the
correction and advanced Play and Forward once each with the keyboard
down. Keyboard occlusion made the accessory controls non-hittable.
Close and reopen preserved the same counts. The Search results list
remained scrollable and dismissed the keyboard through its own gesture.

#### Regular accessory motion on Search open and Close

The 25 November owner recording contained six open-and-close cycles.
The music-note sample moved from approximately (79, 80) to (86, 87)
in the 506 × 218 recording. The capsule top moved from y=55 to y=62
and its right edge moved inward from x=453 to x=446. The note stayed
25 pixels below the capsule top and visible through the dark interval
behind the footer. Close reversed the same motion.

On the iOS 27.0 iPhone 17e simulator, Chat and a stock UIKit control
with an automatic Search tab, matching accessory insets and SF Symbols
showed the same motion in both directions. The native allocation moved
from (21, 705, 348, 48) to (28, 712, 334, 48) points. The music-note
sample moved (7, 7) points and remained 24 points below the capsule top.
Chat's native glyph frame stayed at x=15 and y=10.17 within the accessory.
The native placement remained regular. Three Search/Close cycles each
passed with the same editor geometry. The Chat capture used the source
snapshot at the start of the investigation, before a concurrent edit
added a SafeArea to the app's results rows.

The result area briefly lost visible row detail on open in both Chat
and stock UIKit. In the owner recording that interval was 117–172 ms.
A traced Chat run measured 327 ms on first open and 112–122 ms on
reopen. Stock measured 297 ms and 108–115 ms respectively. One earlier
Chat cold run took 600 ms. In the traced cold run, UIKit's first
measured results viewport arrived 255 ms after the accessory moved.
The music note and both actions remained present while the results
surface appeared.

The trailing actions have a separate layout artifact. In a matched
open, Chat's Forward glyph first moved from x=339.4 to x=342.4 and
then jumped to x=331.0 in the next sample. On Close it jumped 13.1
points outward in one sample and then returned toward its settled
position. The stock control moved its Forward glyph with the changing
capsule edge. Chat's retained content receives the new width after the
UIKit container has started moving, so its trailing child frames can
change during that motion.

A disposable probe published the measured allocation from the native
layout callback itself. This advanced the event by 14–19 ms on open
and 42–49 ms on Close in the traced comparison. It still produced an
11–13-point Forward jump on open and could report the ordinary geometry
while Search was still selected on Close. That probe was discarded.

The accessory layout callbacks exposed no public UIKit transition
coordinator or inherited UIView animation duration. The accessory's
public presentation layer did expose intermediate bounds. The first
display-link callback arrived 62–78 ms after allocation on Close and
194–544 ms after allocation on open in the measured run. Sampling at
that point missed most or all of the opening movement. A synchronized
framework layout for the trailing controls remains open.

## Paired grouped sidebar

The public capability-9 declaration passed on iPadOS 27. A cold URL
injected at the native scene boundary went through the existing ingress,
Router and Library branch to Artist sunset. A declined Albums tap kept
the detail and selected Artists row. The window resized from 834 points
to about 375 and back with the active detail and changed state intact.
Local Back passed in the compact pane, after modal sidebar dismissal,
and while the landscape sidebar stayed docked. In the docked window,
Back was hittable at x=290. After unwinding to Overview, the public
implementation kept the group on an enclosing Back cancellation and
returned to the launcher on completion. The earlier matching probe
measured cancellation at 6.5% and completion at 52.5%. Stock UIKit
cancelled and completed from the same pane region.

From inactive Library, a permitted section tap committed the branch
and Artists route once. A refused branch request kept Home selected.
A deferred ordinary branch change opened the landing page without
replaying the section tap. Tests also covered malformed and stale
intents, a Router policy failure, deep detail and Back reflection,
and capability-8 and capability-0 ordinary payloads. With prominence
and the accessory present, iPad resize retained the grouped route.
Persistent Search opened without a keyboard, accepted explicit editor
activation, returned a typed query result, and closed to the same
browse route. Selecting Library again retained Artists and the
accessory's changed state.

On iPadOS 26.4 and Android API 37, the same app kept its ordinary
Library destination, opened an artist from the app-owned fallback
action, and returned through Artists and Overview with native Back.
The native iPhone test verified ordinary tabs with group metadata.
External universal-link association and delivery, external keyboard
traversal and spoken accessibility remain open.
[ADR-0055](../adr/0055-grouped-navigation-and-compact-routing.md)

The final shared-tree check passed 1,671 Dart tests across the bootstrap,
widget and navigation-bar measurement suites. The full iOS 27 native
suite reported 328 tests, two skipped and zero failures. The focused
Android native suite passed three tests.

## Android scoped badge palette

On Android API 37, two retained Material badges rendered the explicit
light, dark and increased-contrast pairs and then returned to the
native default when the app cleared the scheme. Exact-color badge
pixel counts were 2011 blue, 2022 green, 2013 purple and 2011 default
Material red in those states. Library kept badge text 8 and Search
kept 4. The native accessibility tree still exposed `Library, 8` and
`Search, 4`. The Android native test also checked badge identity,
selected item and clearing. Spoken output remains open.

Modern UIKit `UITab` continues to use its native badge colors. On a retained iOS 26.4
strip, the higher-contrast scope retained the previous green. A direct
standalone bar kept its initial blue through all changes. The retained
iOS 27 stock comparison reproduced stale color. No UIKit badge color
mapping met the live update and reset requirement on the modern paths.
[Badge appearance evidence](phase_15_ios_navigation_bar_api_proposal_2026-11-20.md#scoped-badge-tint-probe)
[Apple Full Keyboard Access](https://support.apple.com/guide/ipad/control-ipad-with-an-external-keyboard-ipad5f765d6f/27/ipados/27)

On iOS 26.4, a disposable mapping verified badge-specific paint
on retained `UITabBarItem` backings in both modes. Three backgrounds and
three distinct foregrounds rendered in order. Clearing returned the
badge to native red and white. The badge still displayed 8. The
accessibility tree kept Feed's name, selection and activation throughout.
It exposed no badge value in this stock-backed tree, and spoken output
was unverified. The implicit palette mapping was withdrawn during
design review. On the modern iOS 27 stock `UITab` control,
`performBatchUpdates` again failed to apply each live color to the
retained badge.

## Scoped Android appearance

A public API fixture on API 37 exercised both compositions with
asymmetric rounded indicators, distinct label presets, selected icon
and label colors, native elevation shadow, and a pressed ripple color.
Both restored the stock appearance on clearing, kept the selected
branch and badge, and recovered the same Feed counter after visiting
Saved. Optional mirroring reversed the asymmetric corners in RTL.
The selected indicator crop contained 3,972 green pixels during a
held touch and zero before the touch. Android kept focus on Saved,
selection on Feed, and the native accessibility name `Feed, 5`
through a light/dark change. A landscape run at system font scale 1.6
retained the same focus and selection. The older API 24 runtime
selected Saved and cleared the appearance in both compositions.

Focused Dart tests cover v2 encoding, old-host fallback, RTL and
clearing. Android native tests cover packet rejection, partial
fallback against stock state colors, both label layouts, retained
control and badge identity, and API 28 outline shadow restoration.
Spoken TalkBack, real mouse hover, and an extended large-label
localization pass remain release checks.
[Public scope](../NAVIGATION_BAR.md) · [Native API audit](phase_15_navigation_bar_native_api_audit.md)

The stock iPadOS 27 customization probe exercised Edit, a group drag,
hiding the active tab, relaunch, Reset and selection veto. Standalone
and paired public fixtures both exercised Edit, Reset, hiding the active
tab, retained body state, programmatic selection without an app intent
and preference restoration on relaunch. The paired fixture also rejected
a user selection and kept Home active. The stock modal sidebar scrim
intercepted body taps until dismissal, after which the retained body
accepted input. Focused Dart tests checked older-host option encoding.

The paired route-first fixture moved Songs before Albums through
UIKit's reorder handle. After relaunch, Songs remained at y259 and
Albums at y303. Tapping Songs opened its authored route, and Reset
restored Albums to y259 and Songs to y303. With Songs selected, moving
the system resize handle changed the app window from 820 to 375 points
and back to 820. The Songs route stayed visible through both transitions.
The standalone fixture retained the active Saved pane and its counter
through the same real resize after Saved was hidden in the regular
sidebar. The authored Saved button was visible and hittable in the
compact strip.

Combinations with Search, prominence and accessory have separate checks
below. Earlier iPadOS native UI and spoken acceptance remain release
checks.
[UIKit feasibility scope](../adr/0059-native-navigation-bar-appearance-and-customization.md)

Public iPadOS 27.0 fixtures applied three explicit app `error/onError`
pairs and cleared the palette. Both modes kept the native red badge and
white numeral 8 through all four stages, retained selection and allowed
switching away and back. The paired strip's captured crop was
pixel-identical across stages. The standalone accessibility value
remained `8 items`; spoken acceptance remains open. A native regression
also checks retained item identity and stock badge properties on theme
application. Earlier iOS 26.4 override pixels came from a disposable
feasibility build. Android continues to apply its Material badge roles.

On the iPad Pro 11-inch (M5) simulator running iPadOS 27.0 (24A434), the
same paired route-first fixture ran with and without customization. Its
group, persistent Search, prominent Home destination, and bottom accessory
were declared in both runs. Search opened the browse pane without a
keyboard. A tap on the editor allowed typing and rendered results. The
app controller's Close action and UIKit's `Activate to dismiss` backdrop
each returned to the selected Search pane with its browse count intact.
The native backdrop also worked in the 375-point window.

Both runs exercised actual 834 → 375 → 834 point window resizing.
At 375 points, the prominent Home control occupied its own 62 × 62 point
button. UIKit allocated the accessory 794 × 64 points in the initial wide
window, 355 × 48 in compact regular placement, and 231 × 48 inline after
scrolling. One tap in each placement took its counter from 0 to 2. After
Search, a third tap took it to 3 and the count stayed visible at the same
button frame in both widened runs. The final native container samples
were taken during the widening transition and differed in width. Each run
retained one native accessory root throughout. Earlier-runtime UI and
spoken accessibility remain open.

## Additional Material geometry and UIKit appearance

Android capability 3 was verified through both public bar modes on
API 24 and API 37. On the current compact emulator at density 2.4375,
the Material indicator was 137 × 78 px by default, 127 × 96 px with
the supplied fractional lengths, and 137 × 78 px after clearing.
The two-line and one-line limits changed the measured bar height while
retaining the native menu items, selection, app counter, and badge.
At 852 dp, Material used its separate icon-start indicator. The
stock API 24 control confirmed that after changing an ellipsized
one-line label to multiline, restoring the numeric limit can leave the
ellipsis absent.

The explicit, independent UIKit badge opt-in was verified through
both public bar modes on an iOS 26.4 iPhone 17e simulator. Separate
background and text updates, both together, and clearing preserved
the numeric badge 8, dot and selection. On iOS 27 the independent
strip behaved the same, and the paired modern strip kept its stock
paint. Both runtimes dropped the custom paint when the standalone
bar presented modern UIKit tabs and reapplied it on return. The
numeric badge remained visible. Spoken output and live rendering
before iOS 26 remain open.

Stock UIKit on iOS 26.4 kept native surface paint after live standard
and scroll-edge background and separator updates. The check covered
a bare bar and both legacy and modern controller-backed bars, using
copies of their native settings as well as an explicit opaque variant.
Older stock UIKit appearance is still under investigation.

## iPad placement and section visibility

On an iPad Pro 11-inch (M5) simulator with iPadOS 27, both public
bar modes exercised a real 834 → 375 → 834 pt window resize. The
regular strip exposed the trailing Pinned control, and the sidebar
exposed Vault. Compact UIKit exposed both as ordinary tabs. A Vault
selection veto retained Home. Accepting Vault once in compact width
delivered one intent and the returning regular window retained Vault
and the app counter. UIKit allocated the 355 × 48 pt regular
accessory in the compact window in each mode.

The public paired fixture vetoed and accepted a section while Library
was inactive, hid the selected Stack row through UIKit Edit and Done,
and verified that the Stack route and intent count remained unchanged.
Native Back returned to Library. Relaunch restored the hidden row and
Reset restored its visible default. A Grid section seeded hidden was
still reachable by its ordinary app link, without a tab or section
intent. A separate capability-14 build kept the ordinary Vault
destination and made Grid reachable through the native sidebar. A mixed
fixture combined capability 16, the independently negotiated badge,
prominent Home, Search and an interactive accessory. On returning from
Search, one tap advanced the retained accessory from 1 to 2 in each
composition. Detached Search returned to Home. Persistent Search first
opened its browse pane without a keyboard and returned to that pane
with its counter intact after editing and closing.
Earlier native UI, spoken output and keyboard traversal remain open.
[Public configuration](../NAVIGATION_BAR.md)
