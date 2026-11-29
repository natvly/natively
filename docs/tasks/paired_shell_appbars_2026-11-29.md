# AppBars in a paired NavigationShell

A paired Scaffold used to reject its own AppBar. The outer route and the
tabs' Navigators already had independent native owners. The existing slot
now accepts the outer bar. On Android the normal Scaffold measures and
reserves it above the native tab viewport. On iOS the outer navigation
controller supplies its safe area to the contained tab viewport, and each
branch still provides its own route item.

The iOS 26.4 and Android API 37 foreground fixtures exercised an outer bar
only, a branch bar only, both, and neither by switching tabs and clearing
the outer slot. The outer action tally survived every switch until the slot
was removed. A pushed detail survived switching away and back. Native Back
returned to the branch, and its scrolled position survived the next tab
switch. A real editor in each route opened, accepted a distinct query and
showed that route's results. UIKit closed via each results view's controller
action. Android used system Back.

On the iPhone 17 Pro, the native navigation bars spanned y=62–116 pt and
y=126–180 pt. The first list row began at y=253.5 pt after two fixture
buttons. On the compact Pixel Fold, the outer and inner title bounds spanned
y=208–296 px and y=400–488 px at 3 px/dp. The first list row began at
y=876 px after the fixture buttons. These are the two titles on Android
and the full navigation bars on iOS.

The existing Android collapsing restriction remains for the outer Scaffold
because it has a bottom navigation bar. An independent branch can use the
existing Android collapsing mapping with its own eligible scroll body.
The tested stacked arrangements used standard-size toolbars.

## FreshLine first visits on iOS

The supplied iOS 27 recording showed the bell and body without the hosted
greeting and avatar until returning to Overview. Sampling all 887 source frames
also separated the longer blank interval at 7.172–7.672 s from short black
body flashes at 11.305–11.338, 13.105 and 16.078–16.095 s during initial
tab visits. The Inventory, Shipments and Account labels belong to the app's
own intentionally minimal screens.

The exact reported Overview reproduced on an iOS 27 iPhone 18 Pro Max.
The host measured valid visible allocations for both composed items while
their route was staged. It cached those values before the ordinary
dispatcher suppressed the events. The first selection change invalidated
the deduplication and exposed both items. The host now records an allocation
only when dispatch is eligible and rechecks the newly published hosted
roots after acknowledging publication. The uninstrumented dark and light
recordings both contained the avatar and title in the first recorded frame
with the Overview dashboard.

Changing just the ordinary UIKit pane backing to a diagnostic pink turned
the first-visit flashes pink while the native destination prepared. Making
only that pane transparent revealed the controller's contrasting backing.
Giving both container views transparent backings exposes the existing
Scaffold surface. The dedicated Search pane retains its native backing.

The final uninstrumented captures contained 795 dark and 757 light
frames. In each appearance the first recorded dashboard frame included
both hosted items. There were zero contrasting black or white body
samples after the dashboard appeared, across first visits to Inventory,
Shipments and Account and repeats of Inventory and Overview. The
separate pre-dashboard launch interval was visible and stayed outside
the tab-switch fix.

234 focused Dart tests and two UIKit tests for retained tab selection
and the dedicated Search pane passed. The app reproduction used the
reported direct workspace launch in a disposable copy. Its author
subsequently restored the authentication guard in the live app source.

## Ownership

The existing Scaffold slot, paired UIKit and Material tab owners, route
navigation owners, and hosted allocation dispatch are reused. Dart owns
authored placement and each route's content. The native controllers own
selection, chrome, safe-area sampling, search presentation and accepted
gestures. No wire fields, new public parameters or selection steps are needed.
