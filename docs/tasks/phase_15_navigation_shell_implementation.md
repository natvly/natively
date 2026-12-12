# Phase 15 paired navigation shell

**19 November 2026. Experimental scope in [ADR-0053](../adr/0053-scaffold-navigation-shell.md).**

The public entry point is `NavigationShell.builder`. Its builder places the
shell in the direct Scaffold body and the controlled `NavigationBar` in the
direct bottom slot. The branch key retains the pane. Each direct branch
Navigator uses the existing Phase 14 transaction, route result and disposal
rules. The native tab control owns rendering, interaction and the measured
viewport.

## Ownership

- Dart owns the ordered branches, committed selection, route configurations
  and results.
- Natively owns pairing the Scaffold slots, canonical pane identity, local
  publication and Android primary Fragment eligibility.
- UIKit owns tab containment, attachment, tab geometry and native navigation
  transitions. Android owns Material tab interaction and sizing, and AndroidX
  owns accepted Back gestures and FragmentManager settlement.

The existing presentation root, environment packet, publication admission,
route transaction, Flutter Zero event dispatcher and Android primary Fragment
selection were inspected and reused. The native shell envelope is needed to
connect one set of canonical pane roots to UIKit child controllers or to
Android's measured Material footer. Ordinary Scaffold slot measurement alone
cannot determine actual UIKit attachment or the bounds offered by either native
tab container.

UIKit can report a new selected index before the selected child joins the
window. The shell observes real attachment and commits the pane geometry before
admitting the first Navigator candidate. Its first failed staged candidate is
abandoned against that exact publication. Bootstrap sends ABORT as a single
record, keeps ordinary work queued, and waits for the successor OPEN and
PUBLISHED proofs before restoring the verified tab. Retry uses a fresh candidate
under the same logical branch key. Attachment and route publication establish
different facts and use their existing owners.

On Android, an unbegun covering page does not displace the selected branch for
Back. The already prepared covering Fragment can take ownership when its real
entry reaches content-ready release. If its preparation fails in the admitted
one-page-over-one-page case, NAVIGATION action 7 correlates it by transaction,
presentation and layout generation. AndroidX removes that prepared entry.
The host proves the previous projection and returns the ordinary rollback,
acknowledgement and release evidence.

## Device evidence

| Environment | Observed outcome |
| --- | --- |
| iPhone 17e, iOS 26.4 | Cold launch displayed Chats without a tap. Real native tab taps switched and reselected. Returning to Chats restored its detail page and counter. Local and enclosing native navigation-bar Back restored the expected presenter. |
| Pixel 10 Pro, Android API 37 | Cold launch, first Settings selection, reselect and retained counters passed. OS Back popped only the visible Settings detail, then an app-wide cover, then the retained Chats detail after returning to Chats. |
| Pixel 10 Pro, Android API 37, automatic rollback | With Settings selected in the public shell, a deliberately failed outer push restored Settings at count 1 and reported one failure. A healthy outer push then opened and OS Back restored Settings. Chats still had count 1 when reselected. |
| iPhone 17e, iOS 26.4, first-visit failure | Three cold repetitions each restored Chats count 1, applied one ordinary update to its surviving native control and then showed Settings on retry. A single intentional layout failure occurred per run. |
| Both devices, public `NativeApp.router` route at `/home` | The fixture imported only `package:natively/natively.dart`. The first Settings tap was declined and Chats stayed visible. A programmatic selection displayed Settings without an extra native callback. Reselecting delivered one callback and retained the Settings detail. Native Back restored its root. |

The iOS failure fixture used the actual Flutter Zero and FFI path, with
diagnostic-only native evidence duplication. Each repetition recorded one
incoming ABORT record, one ABORTED duplicate, one stale replay after publishing
the replacement pane and one after publishing the retry. The failed candidate,
replacement and retry had publication generations 1, 2 and 3 on the same pane
boundary. Each repetition applied the survivor's title update exactly once to
the same registered node and could still interact with the retried branch.
The prior isolated UIKit probe recorded native controller identity directly.
The integrated evidence records retained Dart state and the native control ID.

The Dart bootstrap suite includes rejecting and retrying a sole-record ABORT
with an unrelated pending mutation, delivery of that mutation once, stale
terminal rejection and successful subsequent publication. It also verifies
Android failure generation correlation and successful new push after release.
The pane readiness test verifies exact committed geometry and one-shot delivery.
The [public paired navigation shell bootstrap tests](../../packages/natively/test/bootstrap_test.dart)
exercise cold pane creation, declined and accepted native intents, reselect,
programmatic selection, and retained branch state and native identity. They also
verify that Scaffold rejects an indirect footer and the shell rejects duplicate
branch keys before creating State.
Validation also passed the full widgets suite (1,415 tests), bootstrap suite
(148), FFI suite (180), engine suite (113), and the scoped iOS and Android native
wire checks.

## Chat `/navbar` regression

The real Chat app reproduced a null lookup in `publicationCandidateSnapshot`.
An AppBar title reservation existed in the candidate, while the title's
logically mounted descendants were waiting for a native allocation. Candidate
membership now uses the ordinary projection's eligibility rule. The slot can
publish its descendants when the existing native bounds event arrives.

The next run exposed a separate iOS rejection. A queued viewport operation
entered STAGE with the route preparation records. The native validator allows
the route preparation controls there and reserves viewport operations for a
published view. The candidate now keeps the initial scroll queued through
publication and applies it in the first eligible ordinary commit. A disposed
scroll view drops its pending scroll operations.

The bootstrap regression failed first at the candidate snapshot lookup and
then at the staged scroll assertion. It now verifies the empty title
reservation, initial scroll after PUBLISHED, and title descendants after
native allocation. The unchanged Chat `main.dart` and `ChatScreen` passed an
XCTest on iPhone 17e, iOS 26.4. Cold `/navbar` launch showed Robin Oak and the
seeded message, the Settings branch opened and hid the Chat title, and
returning to Chats restored both. The passing app process logged neither
publication error.

## API fidelity and remaining scope

Flutter API verified for the NavigationBar and NavigationDestination subset in
the [complete proposed API audit](phase_15_navigation_shell_proposed_adr.md).
Flutter baseline 3.47.2 with Dart 3.13.2. Intentional deviations are native
appearance, two to five destinations, direct Scaffold pairing, and
`Icon.adaptive` as the cross-platform destination icon. NavigationShell and
NavigationBranch are Natively APIs.

Deferred compatibility checks include the pre-iOS 26 native bounds fallback,
older Android versions, regular-width UIKit, accessibility announcements and
device interaction beyond the exercised Back paths. Mounted branch-list
changes and router-controlled cross-branch switching remain deferred. Rapid
selection supersession while another pane's first preparation is still in
flight has no separate device acceptance.
Standalone NavigationBar, custom destination composition, custom bar styling
and additional paired Scaffold chrome are outside this admission.

## Route-first branch declarations

```dart
NavigationBranch(
  routes: [
    .new(path: '/chats', builder: (context, state) => const ChatsPage()),
    NativeRoute<String>(
      path: '/chat-detail',
      builder: (context, state) => const ChatDetailPage(),
    ),
  ],
)
```

Use this in the `branches` list of the paired Scaffold shell. The first route
must be a concrete absolute page path. It opens on first visit and its
location is the default branch identity. Dart infers `NativeRoute<dynamic>`
for `.new` from the list context. Use `NativeRoute<String>` to declare a typed
result, or spell out `NativeRoute(...)` when moving a declaration into a list
without that contextual type.

From `ChatsPage`, await
`Navigator.of(context).pushPath<String>('/chat-detail')`. The details page can
complete it with `Navigator.pop(context, 'saved')`. From the same Chats
context, use `Navigator.of(context, rootNavigator: true).pushPath<void>('/help')`
for an app-wide page declared by the root Router. Equal path or route-name
strings can appear in separate Routers. App link ingress and root requests
consult the app Router. Router-driven branch switching is deferred.

For an existing `NavigationBranch(key: ..., body: Navigator(...))`, move its
initial page builder into the first `NativeRoute` and declare local destinations
in the same list. The old constructor call continues to compile. Code that
reads the former always-present `key` and `body` fields must handle nullable
values. Use explicit keys to distinguish branches with the same starting path.
Keep mounted branch identities, declaration forms and order stable. Rebuilding
a shell with the same branch identities preserves its committed stacks and
the unresolved results of those pages. Later route resolutions use the
replacement definitions, following the ordinary Navigator driver update policy.

The owning module is `natively_widgets`. Existing abstractions inspected and
reused are the paired Scaffold shell, the keyed presentation pane, Navigator,
Router, and the branch activity used by first-visit recovery. A private key
type keeps derived location identities distinct from application-supplied keys.
Dart owns route definitions and committed stack state. Natively owns pane
identity, exact staged admission and effective Back eligibility. UIKit and
Android own the existing native presentation and accepted Back interactions.
The route-first form requires no new transport or native presenter.

The bootstrap test mounts the public declaration with contextual `.new`, opens
the same path in both Router scopes and checks the selected Navigator for each
request. It verifies that a local typed result resolves after returning to a
retained tab, and checks duplicate identity, explicit key overrides, empty
routes and invalid first pages. Both full Dart suites passed, with 186
`natively` tests and 1,415 `natively_widgets` tests.

The real iOS 26.4 iPhone 17e and Android API 37 Pixel 10 Pro flows used the
public route declarations and the production native hosts. Each opened a local
page, switched to Settings and back to the retained detail, returned a typed
result to Chats, then used native Back on a second local push and on a root
push of the same path. iOS used the actual navigation-bar Back button.
Android used system Back. Separate iOS runs injected deterministic build and
layout exceptions in the first routed Settings page. Each restored the
verified Chats pane and successfully retried Settings. An earlier
environment-triggered build-failure run did not establish recovery. The
passing run baked the fault into the test fixture at build time. Older
runtimes remain unverified.

## iOS tab scroll viewport correction

The owner's iPhone 18 Pro Max recording showed repeatable blank bands above
and below the scrolling rows. The same `/navbar` branch from the user-edited
Chat source was compared with a stock UIKit tab controller and scroll view
on the iPhone 17e simulator, iOS 26.4. The layouts used 200 rows of 100 pt
and 20 pt of app content padding at each edge. All table coordinates are in
window points.

| Measurement | Chat before | Stock UIKit | Chat after |
| --- | --- | --- | --- |
| Physical scroll frame and actual clipping range | y 47–761 | y 0–844 | y 0–844 |
| Unobscured guide | y 47–761 | y 47–761 | y 47–761 |
| Adjusted top / bottom insets | 0 / 0 | 47 / 83 | 47 / 83 |
| Content extent with the app padding | 20,040 | 20,040 | 20,040 |
| Physical offset at first rest | 0 | −47 | −47 |
| First row starts at rest | y 67 | y 67 | y 67 |
| Physical offset at end rest | — | 19,279 | 19,279 |
| Last row starts at end rest | — | y 641 | y 641 |

The original clipping range came from using the unobscured guide for the
UIKit child viewport. The 20 pt travelled with the rows. The old clip stayed
fixed throughout the drag. After correction, scroll content intersected both
chrome bands within the actual clip during the real drag. Sampled recording
frames showed the row text in both bands. At end rest the
last 100 pt row ends at y 741, with its 20 pt of content spacing above the
unobscured bottom edge. For the end check, test-only instrumentation sought
UIKit's maximum physical offset after the drag. XCTest observed Item 199
hittable, opened the non-scroll Settings tab, and found Item 199 still
hittable after returning to Chats. Stock UIKit and Chat both passed this
sequence.

UIKit owns the tab pane bounds, safe-area adjustment and scroll-edge
appearance. Natively reuses the existing route primary-scroll association and
validates that the Navigator directly belongs to the pane, including during
its staged first mount. Dart supplies the same app padding and consumes no
additional ambient top or bottom padding for that primary scroll. Other
views still receive the route's measured safe-area data. The widget
regression covers explicit and implicit padding on iOS 26 and the earlier
iOS primary-scroll selection rule. The full Dart suites passed with 186
`natively` tests and 1,416 `natively_widgets` tests.

Apple documents the unobscured guide separately from the automatically
adjusted scroll insets.
[UIKit contentLayoutGuide](https://developer.apple.com/documentation/uikit/uitabbarcontroller/contentlayoutguide)
[UIKit adjustedContentInset](https://developer.apple.com/documentation/uikit/uiscrollview/adjustedcontentinset)
