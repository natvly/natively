# NavigationDestination artwork on iPadOS 27

On 27 November 2026, Debug builds at `6572fb83` passed XCUITest on the
existing iPad Pro 13-inch (M5) simulator running iPadOS 27.0 (24A434).
The two public-API fixtures used `IOSTabPresentation.tabSidebar`.
The standalone fixture used an app-owned `IndexedStack`. The paired
fixture used `NavigationShell.builder`.

| Composition | Regular width | Compact width | Restored regular width |
| --- | ---: | ---: | ---: |
| Standalone | 1,032 pt | 360.77 pt | 1,032 pt |
| Paired | 1,032 pt | 364.79 pt | 1,032 pt |

The driver dragged the system bottom-right window resize handle in both
directions. It measured the window frame and checked the actual UIKit
presentation at each width. At regular width it used native sidebar
cells. At compact width it used the native bottom tab buttons. The
restored regular window measured 1,032 × 1,376 pt in both runs.
[Apple window resize instructions](https://support.apple.com/en-us/125309).

The app supplied a passive avatar and status dot through the existing
`NavigationDestination.icon` and `selectedIcon` fields. The driver changed
the status dot to green once and sampled the actual sidebar row and
tab button screenshots. Both compositions produced these pixel counts
using the same saturated-color thresholds.

| Presentation | Unselected red pixels | Selected magenta pixels | Green status pixels in either state |
| --- | ---: | ---: | ---: |
| Regular sidebar | 1,605 | 1,611 | 151 |
| Compact tab strip | 1,611 | 1,611 | 151 |
| Restored regular sidebar | 1,605 | 1,611 | 151 |

Artwork began selected. Tapping Saved in the regular sidebar switched
the pane and incremented the intent count to one. Narrowing kept Saved
selected. Tapping Artwork in the compact strip raised the count to two.
Widening kept Artwork selected. Tapping Saved in the restored sidebar
raised the count to three. The Artwork cell or button reported the
matching native selected state at each sample.

Each Dart runtime logged one artwork state mount. The status update and
all three selection changes continued to build with that same state
identity. The window drags produced no extra selection intents.
