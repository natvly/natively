# IndexedStack branch AppBars and interactive Back

## Branch chrome

The [ADR-0014 amendment](../../adr/0014-stack-layout-and-parent-data.md#accepted-amendment--branch-scaffold-appbar-2026-11-19)
covers a standalone NavigationBar with an app-owned IndexedStack. The
IndexedStack and AppBar public signatures follow their existing baseline
audits. The constructor and properties gained no new parameters.

### Existing abstractions inspected

- IndexedStack's retained branch visibility and native-action filtering.
- Scaffold's AppBar slot, MediaQuery propagation, and primary-scroll selection.
- The iOS host's route-root AppBar validation and UINavigationItem projection.
- Android's branch-contained MaterialToolbar and native view visibility.

### Ownership analysis

- Dart owns the selected branch and each branch's retained application state.
- Natively validates the nearest native route owner and projects its active
  AppBar. It discards stale action delivery from inactive branches.
- On iOS UIKit owns the UINavigationItem, button presentation, visibility, and
  safe-area insets. The route reports the actual safe-area change even when its
  full-bleed view keeps the same size. On Android the toolbar follows native
  ancestor visibility and accessibility. [UIKit safe-area callback](https://developer.apple.com/documentation/uikit/uiviewcontroller/viewsafeareainsetsdidchange())

The existing platform ownership supports the requirement. It needs the
current branch's effective visibility when the route item is configured.
The implementation reuses the existing hidden property and AppBar node
registry. It adds no view type, opcode, route session, or extra Navigator.

### Checks

The standalone fixture used two Scaffold AppBars with different titles and
actions and a third branch with no header. On iPhone 17e iOS 26.4, XCTest
verified each title and its add and menu callbacks through distinct counters.
The first body began at 101 points with the native header. The headerless
branch began at 47 points, and the accessibility tree had zero navigation
bars and no stale actions. Returning to the first branch restored its
previously visible rows and both counters. Tapping its add button then
incremented only the first branch.

On the existing Android API 24 emulator, actual taps verified the same
distinct actions, a headerless accessibility tree, and retained row positions
and counters. The headerless content began at the 48-pixel system inset. The
headered body began at 176 pixels beneath its toolbar.

On both devices the unchanged ChatHome kept its outer `Local chat lab`
header on Calls. Options opened its actual menu and selecting Read all
closed it. Its existing Read all closure has no visible effect. The plus
action opened the sign-in sheet. The test built a scratch entry point using
the exact ChatHome file and its existing route targets because the working
example entry point was being edited concurrently.

The focused Dart regression checks stable action node IDs and dispatch to
only the selected branch, even when an event is delivered directly to an
inactive ID. The full widgets suite passed 1,431 checks, and macOS Swift
passed 80.

![First, second, headerless, and returned branches](../phase_15_navigation_bar_evidence/ios-26-indexed-stack-headers.jpg)

## Branch Search and Android large AppBars

A regression with an initially hidden Search branch reproduced
`NativeControlElement.mount` throwing during detached results
reconciliation. Only the direct AppBarSearch results slot is now admitted.
The widget tests verify the same detached root on branch switches, reject
edits and activation from the hidden branch, and allow the outgoing
editor's completed dismissal to release its own results. The general
presentation-root guard still rejects unrelated content.

On iPadOS 27.0, both branch editors rendered their own typed result. A tap
inside Feed results switched to Saved, removed the Feed editor, and
restored Saved's own header and action. A button calling
`AppBarSearchController.close()` restored Saved's header and removed the
keyboard. Both counters survived branch changes. An 80 ms Saved → Feed →
Saved switch initiated from the results finished on Saved with its editor
closed. A later explicit tap reopened it.

Android API 37.2 exercised the same independent standard-toolbar Search
owners, typed results, switching from results, Back, and an 80 ms reversal.
The earlier large-title guard reproduced separately with Search omitted.
The production large-title path retained each branch's Material envelope.
Feed collapsed from 443 to 292 pixels, Saved first appeared expanded at
443 pixels, and Feed returned to the same collapsed height and rows.

The production direct large-plus-Search fixture used an explicit field
and a real vertical list in both branches. Feed kept its collapsed
header and visible rows through a query, Close, and switching from
inside its results. Saved showed its own header and action, returned
its own query results, and closed through Android Back. Feed's scroll
position and counter survived. The wrapped AppBar fixture used the
static large toolbar and kept its title bounds while scrolling. It
passed the same Search, switch, and retained-state checks. Earlier
runtime and spoken accessibility acceptance remain open for these
combinations.

## Root push and interactive Back

The supplied phone capture shows the outgoing conversation header and back
affordance moving with its body while the chat list is revealed. The supplied
simulator capture shows a different relationship between the moving body and
the header. Both captures show cancellation returning to the conversation
and completion returning to the list. The original recordings used
different applications and devices, so they cannot establish controller
ownership on their own.

On the same iPhone 17e iOS 26.4 simulator, the reproduction pushed the same
ChatScreen onto the root Navigator from both a paired NavigationShell and
the standalone IndexedStack ChatHome. The paired trial confirmed the paired
tab selector and logged two distinct controller owners. Root Navigator 1
owned the visible conversation bar. Its list route had no bar of its own and
Navigator 7 owned the list header. In the standalone trial the same root
controller owned both route items. Separate stock UIKit fixtures reproduced
both controller shapes, including the visible-to-hidden root-bar transition
for the paired case and the same visible navigation bar for both routes in
the standalone case. Each used a held short drag followed by cancellation
and a held long drag followed by completion. UIKit reported an interactive
transition, and all four trials restored or completed the correct route.

At approximately 68 points of outgoing body travel, the paired Natively
back button was around x=105 and the standalone button around x=37. The
paired title and back button travelled with the departing body. The
standalone custom title shifted during the shared-bar transition while
the back and trailing controls remained near their screen anchors. Stock
UIKit reproduced that distinction. The paired stock sample placed Back
around x=98 at roughly 60 points of body travel, and the standalone stock
sample kept Back around x=37 with a similar body displacement.

![Held Back, paired on the left and standalone on the right. Natively above stock UIKit.](../phase_15_navigation_bar_evidence/ios-26-root-back-held.jpg)

The paired root-push reproduction followed the matched UIKit ownership and
motion. There was no reproducible framework defect in Back motion to change.
The distinct branch-header safe-area defect is covered by the preceding fix
and verification.
