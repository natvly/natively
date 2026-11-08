# Independent native Back indicator text — approved implementation

7 November 2026. **Owner approved the bounded contract; implementation is applied
and actual Chat navigation is verified within the recorded scope.** See the
[implementation and native-size arrow correction](BACK_INDICATOR_IMPLEMENTATION.md).

The proposal and probe findings below are historical decision evidence. Their
roughly 45-point wide-count result and negative cancellation capture describe the
probe, not the final actual Chat result. Do not rewrite their historical hashes.
The following admission language records the proposal as it was reviewed.
[Historical failed mappings](BACK_COUNT_ASSESSMENT.md) and their hashes remain.

## Established native mapping and remaining limits

UIKit's public back-indicator image can carry a chevron plus short text inside the
existing native Back button while its history keeps the predecessor's actual title.
The prior candidate changed the appearance but left UIKit's retained Back image
cached. The new bounded comparison locates the invalidation in the existing
navigation-item owner: configuring the image, then synchronously changing the
predecessor's public backButtonDisplayMode from .default to .minimal refreshes that
image. setNeedsLayout/layoutIfNeeded and predecessor appearance changes do not.
This is one synchronous configuration operation, not a scheduled retry, frame
forcing, gesture replay or custom Back action. The prior title is never renamed.

Fresh independent UIKit evidence on the approved iOS 27 simulator:

- Retained 3→4→12→128→null→3 updates/clearing paint correctly after this invalidation.
  Configured/displayed image equality matches after native updates; one transition
  sample can still show the preceding image. UIImage.hashValue is only a run-local
  equality observation, not a provenance checksum.
- Native long-press history contains Local chat lab (27 and 29 held trace samples
  in the corrected accessibility runs). Real count-side taps activate native pop.
  A release may select that history entry; after-release screenshots are not
  mislabeled as held menu evidence.
- One native Back accessibility control remains, labelled Back by UIKit. Supplying
  a label on the UIImage or predecessor UIBarButtonItem does **not** make UIKit
  announce the count. This mapping supplies decorative text, not an independently
  accessible native text label. Spoken VoiceOver acceptance is unverified.
- Counts 3/4/12 keep the native 44-point allocation in the ordinary layout; 128
  expands it by native fitting (about 45 points). Contact starts at x76 for the
  compact cases. No native Back background is recreated, scaled or clipped.
- Correct RTL is explicitly directional native chevron + text; the early mirrored
  bitmap run was incorrect and is retained as negative evidence.
- Preferred body font changes 17→28→17 with the controller's current trait owner.
  Earlier probes read the navigation bar's not-yet-updated trait and painted one
  change late. The final trait-owner screenshot and matching image trace correct
  that probe defect. Larger counts/text are not forcibly confined to 44 points.
- Native push/pop/re-entry, Back tap and partial edge-drag drivers execute. However,
  an after-cancellation screenshot lacks the contact title although its retained
  labels remain attached in the trace. Sampling is sparse during active navigation.
  Therefore complete cancellation/transition visual acceptance is **not established**
  by those passing callbacks. That acceptance remains mandatory before completion.
- A real 280-point navigation container and 1.6× contact captures are recorded;
  they are not blanket proof of larger-text/narrow/RTL transition fitting. Wider
  text may legitimately leave less title room. No overflow relocation is approved.

[Probe source versions, negative checks, logs, traces, screenshots and movie](evidence/indicator-owner/PROVENANCE.json).
These are independent native evidence, not actual Natively Chat acceptance.

## Exact smallest public amendment proposed

Add nullable `String? IOSAppBarStyle.backIndicatorText`, default null, as a clearly
labelled **Natively iOS extension** on the destination AppBar. It changes the visible
native Back indicator on that route, not the route title or the predecessor title.
The existing `backButtonTitle` keeps its existing predecessor/history semantics;
it is not silently redefined. No generic image widget, custom Back slot, transport
or public navigation command is proposed.

Concrete destination usage (once this proposal is approved and implemented):

```dart
AppBar(
  centerTitle: false,
  ios: const IOSAppBarStyle(backIndicatorText: '3'),

  title: const ContactHeader(),

  actions: [
    ChatOptions(
      onOpen: _conversation.openMenu,
      onCall: () => _explain('Voice calls'),
      onDetails: () => Navigator.of(context).push(
        NativePageRoute<void>(builder: (_) => const LocalDetails()),
      ),
      onDevelopment: _development,
    ),
  ],
)
```

The existing previous-page AppBar stays `title: const Text('Local chat lab')`.
This proposed property is not admitted API yet; the existing ChatOptions constructor
and dependencies remain unchanged when applying it. No wrapper hides platform checks.

Defaults and precedence:

- Null leaves ordinary native Back appearance and existing title/history rules
  unchanged. Null after a nonnull value removes only this owned indicator override
  and restores the existing item appearance/display-mode configuration.
- Nonempty text replaces the native indicator image with native-rendered chevron
  plus that text. An empty string requests the native arrow-only indicator using
  the same minimal-label presentation; clearing is null, not an empty string.
- It does not mutate predecessor title/backButtonTitle. If an application explicitly
  overrides the predecessor's backButtonTitle, its existing UIKit history behavior
  remains; this property cannot promise to undo that independent explicit override.
  Chat never enables its commented count-title substitution; owner comments remain
  preserved. Local chat lab remains the actual predecessor name.
- Native tint/pressed/disabled appearance remains UIKit-owned. No new foreground,
  font, padding or frame API. Native preferred body font and layout direction
  determine glyph geometry; current traits rebuild the owned image once.
- Other IOSAppBarStyle properties retain their current contract: actionGroups,
  largeTitleDisplayMode, leadingSupplementsBackButton and backButtonTitle are all
  inspected; none is repurposed. centerTitle and title hosting remain separate.
- No Back exists on a root route; this decoration does not manufacture one.
  Android intentionally ignores this iOS-only property and retains ordinary Up.

Native mapping and representation:

- Existing Dart AppBar configuration projects an optional string through the
  existing property model. No ABI opcode/layout measurement service is added.
- Existing iOS route/AppBar chrome owner composes the public native chevron/text
  image and transition mask into a **copy** of its current appearance; it must
  preserve backgrounds, fonts, action groups and other appearance inputs.
- The existing navigation owner applies/removes the predecessor's minimal display
  representation while this override is active, restores its ordinary configured
  display mode when clearing/leaving, and performs the demonstrated synchronous
  native invalidation only when indicator inputs change. It must not continuously
  reconfigure an item during a native transition or add a parallel coordinator.
- Existing native trait invalidation handles text-size, direction and tint changes.
  Images use current owner traits, not delayed measurements or cached OS defaults.
- UIKit still owns the actual Back UIButton, target, menu/history, touch allocation,
  accessibility, navigation and transition. No private view lookup is used for
  production; the probe's recursive public observations are diagnostic only.

Availability: public appearance image APIs predate the repository's iOS 16 minimum;
backButtonDisplayMode is available from iOS 14. Proposed mapping supports the
existing iOS deployment range without a newer-only API. Only iOS 27 is freshly
runtime-probed. Older-runtime retained/transition checks remain required evidence,
not claimed results. The accepted title-placement fallback remains independent.

## Exact architectural amendment and acceptance

If approved, amend ADR-0041's native Back presentation contract and the AppBar
supported-surface/API documentation before production code. Admit decorative
indicator text independently from native destination naming. Record that this is
not a Flutter AppBar parameter and does not announce a numeric count separately.
No change to navigation ownership, acknowledgement or lifecycle transport is
approved by this proposal. If correct item restoration requires a new coordinator,
stop and present that concrete additional boundary.

Required acceptance before completion:

- Independent configured/displayed count and actual previous title, mounted
  updates/clearing/wider counts, push/pop/re-entry and ordinary no-count bars.
- One native target and correct count-side/edge targeting; native tap/hold/history,
  Back pressed shape and accessibility; no duplicated or misleading destination.
- Actual Chat and matched native recordings for push/pop and interactive completion/
  cancellation with retained contact identity and no title overlap/disappearance.
- Light/dark, LTR/RTL, native narrow allocation, larger text and retained traits.
- Defaults/clearing restore previous appearance without changing current sizing,
  native touch target, action/menu callbacks or Android semantics.

Existing abstractions inspected:
- IOSAppBarStyle/AppBar configuration, shadow properties and retained item projection.
- NativelyPageNavigation route item/chrome ownership and restoration.
- Public UINavigationItem title/back item/display mode, UINavigationBarAppearance,
  native preferred UIFont, public SF Symbols and native image renderer.

Reason a new abstraction is necessary: no new service/class/transport is proposed.
One new optional configuration is required because backButtonTitle changes history
semantics and existing leading content becomes a separate native target.

Ownership analysis:
- Dart owns requested visible indicator text and actual route titles.
- Natively owns reversible item/appearance configuration and native image inputs.
- UIKit owns Back interaction, native fitting, history and navigation transitions.

Platform requirement being satisfied: visibly distinct information must not rename
the previous route or replace its native navigation control.
Why existing ownership is insufficient: there is currently no admitted property
for independent indicator appearance, and retained UIKit appearance alone does not
refresh its native Back representation.

Flutter API verified: this proposed IOSAppBarStyle property is a Natively extension,
not a pinned Flutter parameter. Existing AppBar/centerTitle fidelity is unchanged;
Flutter baseline remains 3.47.2. Intentional deviation proposed: decorative native
indicator text with no separate spoken numeric label; Android intentional no-op.

## Reproduce the bounded native evidence

Copy the archived IndicatorOwnerProbe-trait-owner.swift.txt into the disposable
probe source. Compile against the installed iPhoneSimulator SDK as module
TitleProbe, retain its existing scene/plist and sign ad hoc. Install only on the
approved 394B2939-328F-412D-9199-74C45E9164E6. Launch with
`--browser --indicator-count --invalidate-back-mode`. Never clone a simulator.
Run the archived testIndicatorOwnerInvalidation, testIndicatorOwnerBoundaries,
testIndicatorAccessibleContract and testIndicatorNativeTransitions through the
existing Control XCUITest project with parallel testing disabled and the approved
explicit destination. Preserve Documents/title-motion-*.json before another run.
The source records direct observations; do not promote the probe as architecture.

Public API references: [setBackIndicatorImage](https://developer.apple.com/documentation/uikit/uinavigationbarappearance/setbackindicatorimage(_:transitionmaskimage:)),
[backButtonDisplayMode](https://developer.apple.com/documentation/uikit/uinavigationitem/backbuttondisplaymode-swift.property).
Installed public SDK declarations were inspected; the web pages' Markdown export
failed to load, so observed retained behavior is established by the probe, not
inferred from web availability annotations.
