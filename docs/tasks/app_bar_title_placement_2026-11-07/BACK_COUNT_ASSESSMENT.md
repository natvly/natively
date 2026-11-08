# Independent Back count: bounded public native assessment

7 November 2026. Historical bounded assessment. The owner subsequently approved
the independent decorative indicator contract, now [implemented and integrated](BACK_INDICATOR_IMPLEMENTATION.md).
The original failed candidates and their evidence below remain unchanged. Native history must keep the actual previous route title,
`Local chat lab`. The reference's `Chats` is never an application rename target.
ContactHeader remains AppBar.title with centerTitle:false; no leadingOverflow.

The [earlier five comparisons](README.md#back-count-and-history-are-a-separate-requirement)
are reused rather than repeated. Title substitutions display 3 in history too;
the image-only back item omits the count, and menuRepresentation does not rename
native Back history. These are evidence about tested public mappings, not a claim
that all public UIKit options are impossible.

## Current follow-up — retained native indicator updates

The earlier indicator cache failure below is historical, not the latest result.
A bounded native follow-up identifies the existing navigation-item invalidation
and now paints retained count updates/clearing while preserving history. The exact
[public contract proposal](BACK_INDICATOR_DECISION.md) was subsequently approved.
Its native-size arrow and final actual Chat cancellation/transition evidence are
recorded separately in the implementation report; no historical result is
retroactively changed. All original hashes remain.

## Separate passive supplementary content

The sixth comparison uses the existing public native supplementary-item owner:

```swift
previous.navigationItem.title = "Local chat lab"

let count = UILabel()
count.text = "3"
count.font = .preferredFont(forTextStyle: .body)
count.adjustsFontForContentSizeCategory = true
count.isUserInteractionEnabled = false
count.isAccessibilityElement = false
count.accessibilityElementsHidden = true

let item = UIBarButtonItem(customView: count)
current.navigationItem.leftItemsSupplementBackButton = true
current.navigationItem.leftBarButtonItem = item
```

A second variant uses iOS 26+ hidesSharedBackground=true and sharesBackground=false
on that supplementary item. Native Back, its destination and its action are never
replaced. This is a disposable independent native probe, not Chat production code.

Expected: a compact count beside the native arrow, correct history and one native
Back interaction region. Observed on iOS 27:

| Variant | Native Back allocation | Contact x | Result |
| --- | --- | --- | --- |
| Ordinary Back, no count | 44×44 at x20 | 76 | Correct native history; count absent |
| Passive supplementary count | 44×44 at x20 | 132 | Separate glass item; wrong shape/spacing |
| Passive count, shared background hidden | 44×44 at x20 | 132 | Plain count, separate 44-point allocation; wrong combined interaction |

The passive UILabel is expanded by UIKit's item host (36 points in the default
variant, 44 in the plain variant), despite its small intrinsic glyph. No arbitrary
frame, scaling, clipping or custom background is applied. Hiding the item background
does not remove its native allocation. The count shifts the contact 56 points.

Live held observations independently show `Local chat lab` in history for all three
variants (134/137/136 samples). The actual native Back remains the single accessible
navigation button. Real tap and hold at the plain count's center do not navigate
or open history; tapping the native arrow still pops. The read-only public hitTest
observation confirms that the count belongs to its supplementary item host, not
Back. It is therefore not accepted as a reference-equivalent correction.

The comparison driver passes in 39.490 seconds and the targeting driver passes in
12.468 seconds. A driver pass means the recorded assertions ran; it does not mean
this candidate satisfies the design. [Exact source, captures, logs and traces](evidence/passive-back-count/PROVENANCE.json).
In-process menu PNGs were captured during initial menu appearance; history labels
are established by the held trace, not represented as settled menu screenshots.

Existing abstractions inspected:
- UINavigationItem native Back title/item/display mode, browser title and supplementary items.
- UIBarButtonItem customView and public iOS 26 shared-background controls.
- Existing Natively AppBar leading/title owners and IOSAppBarStyle.leadingSupplementsBackButton.

Reason a new abstraction is necessary:
- None is implemented for this negative native comparison. Adding a count property
  over this mapping would not correct its distinct allocation/interaction.

Ownership analysis:
- Dart owns application titles and count data.
- Natively owns native item configuration and retained hosted content.
- UIKit owns Back sizing, history presentation, navigation and transitions.

Platform requirement being satisfied: preserve native Back while distinguishing
visible supplementary information from history destination naming.
Why existing ownership is insufficient: supplementary content is a separate native
item; it cannot be assumed to become part of Back's native touch/pressed region.

Primary public API references: [leftItemsSupplementBackButton](https://developer.apple.com/documentation/uikit/uinavigationitem/leftitemssupplementbackbutton),
[hidesSharedBackground](https://developer.apple.com/documentation/uikit/uibarbuttonitem/hidessharedbackground).
Installed public SDK declarations confirm the same mapping. No private APIs are
called or native navigation descendants modified.

## Native back-indicator appearance

The seventh comparison uses public UINavigationBarAppearance.setBackIndicatorImage
with its transition mask. A disposable native image contains a public SF backward
chevron and a count rendered with UIFont's preferred body font. It changes only
the native indicator appearance; it does not replace Back, its action, its history
or its touch region. This is an image assessment, not an admitted native-text API.

```swift
let appearance = UINavigationBarAppearance()
appearance.configureWithDefaultBackground()
appearance.setBackIndicatorImage(image, transitionMaskImage: image)
current.navigationItem.standardAppearance = appearance
current.navigationItem.scrollEdgeAppearance = appearance
current.navigationItem.compactAppearance = appearance
```

Initially the native Back displays arrow + 3 inside its existing 44×44 allocation,
and contact x stays 76 rather than shifting to 132. The held native menu retains
Local chat lab in 137 read-only samples. Real targeting on the count side activates
native pop. These establish that a public appearance can distinguish the initial
visual image from the history title. They do not establish a complete count contract.

Retained updates fail acceptance. Native callbacks change the configured value
3→4→nil→3, but the existing Back image remains the original 3. The observed-item
run has 504 samples; the observed-bar run has 509. In each run, public image-data
hash observations show the configured image changing while the displayed UIButton
image stays unchanged. These are run-local equality observations, not provenance
checksums. The source and retained screenshots independently corroborate them.
The bar-owner comparison sets the public navigationBar standard/scroll-edge/compact
appearances and direct backIndicatorImage/mask properties as well; it does not
correct the retained paint. Clearing also captures the contact temporarily absent;
the retained contact is still attached in the trace, so this is not evidence of
widget disposal. No forced frame, synthetic navigation or view replacement is tried.

The initial driver passes in 13.072 seconds, the observed-item driver in 15.082 and
the observed-bar driver in 14.960. Those passes assert the preparation callbacks,
not correct retained paint. The earlier update driver passes likewise are not
visual acceptance. A failed first attempt used an unavailable SF name; a later
failed assertion omitted the probe's report assignment. Both failures are retained
explicitly, excluded from acceptance and corrected in the disposable probe.
[Source variants, logs, inspected captures, traces and provenance](evidence/indicator-back-count/PROVENANCE.json).

The image has further contract differences: it is not an independently accessible
text label, does not inherently update for Dynamic Type, and the tested mirrored
image does not establish correct native RTL indicator behavior. Narrow/large/RTL
driver captures are negative/incomplete evidence, not supported-platform acceptance.
No production API is proposed over this failed retained mapping. The independent
count remains visibly absent in Chat; it is neither complete nor owner-approved
deferral. Native history continues to retain the actual predecessor title.

Additional public API inspected: [setBackIndicatorImage](https://developer.apple.com/documentation/uikit/uinavigationbarappearance/setbackindicatorimage(_:transitionmaskimage:)),
UINavigationBar.backIndicatorImage/backIndicatorTransitionMaskImage and the public
appearance declarations in the installed SDK. No private API is called.

## Exact remaining boundary and decision

Owner: existing iOS navigation/AppBar appearance and item projection. No missing
Dart count parameter can fix the tested native behavior by itself. Native title
inputs couple count/history; supplementary content separates the native target;
indicator appearance separates initial paint/history but fails retained updates
and has image/text semantics. This bounded assessment has answered those mapping
questions and stops here. It is not a universal claim that UIKit cannot do more.

There is no compliant production amendment ready for approval from these results.
Proceeding requires either a concrete additional public native mapping with evidence,
or an explicit owner decision changing a requirement (for example, a separate
passive supplementary count rather than count content inside native Back). Neither
is presumed approved. Replacing Back/history or renaming the destination remains
outside scope. All independent approved Chat corrections continue to stand.
