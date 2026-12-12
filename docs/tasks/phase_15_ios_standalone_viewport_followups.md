# Standalone iOS viewport follow-ups

The 20 November 2026 runs used the public Scaffold, IndexedStack and
Navigator entry points in a disposable Chat fixture. The legacy controls
omitted iOS options. The explicit controls requested `.onScrollUp` with
the same retained reverse list.

## Reverse anchor after a branch switch

With a managed AppBar and a bottom-anchored reverse scroll in Chats,
scroll away from the initial anchor, select the non-scrolling Calls
branch, then return to Chats. The same row moved from y=216.3 to
y=270.3 logical points with both explicit `.onScrollUp` and the legacy
standalone selector. The branch and native scroll were retained.

The no-AppBar `.onScrollUp` control retained its row at y=237.3 over the
tab switch. When the AppBar returned, UIKit increased the adjusted top
inset from 47 to 101 points and reduced the idle physical offset from
709.7 to 655.7. In a bottom-anchored list, a change confined to the top
inset leaves the logical-to-physical mapping for this reading position
unchanged. Accepting that incidental offset moved the visible row.

On iOS 26.4 UIKit delivered the scroll callback first in the observed
transition. On iOS 27.0 it reported adjusted insets first. The
`NativelyScrollView` mapping checks the old insets and already-applied
physical displacement at either callback. It restores the bottom-relative
coordinate only for an idle vertical reverse scroll with an exact
top-only compensation inside the prepared range. The native regression
exercises both orders, an active gesture and a displacement unrelated to
the inset change. [UIKit adjusted insets](https://developer.apple.com/documentation/uikit/uiscrollview/adjustedcontentinset)

On both runtimes the explicit and omitted policy runs kept History row 16
at y=216.3. The no-AppBar control kept row 19 at y=237.3.

## Intermittent viewport position after Search Close

With a bottom-anchored Chats body and no managed AppBar, scroll away
from the initial anchor, open detached Search, enter a query, then
close Search and inspect the same row. With legacy options omitted,
Search returned to Chats, but the earlier row did not return to its
visible position within the test window. The same check had failed
in an earlier `.onScrollUp` run.

The baseline lost History row 19 after the first Close in both
configurations and settled six rows away. With body keyboard resizing
disabled, all three control cycles retained y=237.3. The detached editor has
a separate measured results viewport, but the ordinary route environment
also carried its keyboard occlusion. The ordinary Scaffold shrank and
expanded behind Search and a reverse scroll could adopt a different
reading position.

The existing iOS route environment reports the keyboard to the detached
results while the editor owns the route's chrome or is still dismissing.
The retained origin is sampled without that editor's obstruction. The
existing route publication checks use the same environment projection.
Ordinary page editors continue consuming their own keyboard geometry.
[UIKit keyboard layout guide](https://developer.apple.com/documentation/uikit/adjusting-your-layout-with-keyboard-layout-guide)

With the route environment correction, each of three open, type `tea` and
Close cycles in the default-resize fixtures retained row 19 at y=237.3
with either option declaration. The additional draft tests typed
`shelf` with the ordinary page's software keyboard, opened the detached
editor, typed `tea`, and closed it after Dart results appeared. The same
row coordinate and the draft text returned in all three variants, including
with a managed AppBar, on iOS 26.4 and 27.0.

Each runtime passed all nine standalone UI tests. These included nine
Search-and-return cycles per runtime, three retained-draft variants and
three ordinary tab-switch variants.

## Ownership

- Dart owns the selected ordinary destination, the retained body, its draft
  and result content, and structural layout for the environment it receives.
- The iOS host owns the route-local keyboard projection and physical-to-logical
  scroll mapping. It reuses the route sampler, Search association and native
  scroll mapping. It can distinguish the editor's occlusion from an ordinary
  page editor and a top-only inset translation from a user-owned scroll.
- UIKit owns Search presentation and dismissal, the software keyboard,
  adjusted insets, and active touch, deceleration and navigation motion.
