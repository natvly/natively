# AppBar supplementary content

7 November 2026. **Approved for bounded implementation.** The owner approved
the concrete H/B/T/K contracts, including T’s read-only native text view and the
responsive Chat header. Relocation changes neither approval nor scope.
Implementation and integrated acceptance remain in progress.

This folder owns the reusable framework contract and its evidence. Chat-specific
composition and reference acceptance remain in [the Chat checklist](../chat_example_2026-11-07/REMAINING_WORK.md).
See [approval provenance](../app_bar_supplementary_content_2026-11-07/APPROVALS.md),
[reproduction](REPRODUCTION.md), [historical proposal](CONTRACT_ORIGIN.md) and
[evidence inventory](EVIDENCE_FILES.txt). Historical “proposed” / “before approval”
wording below records the investigated contract; the approval above supersedes its
status, without broadening its boundaries.

**Exact proposed API:** optional `IOSAppBarStyle.leadingSupplementsBackButton`
and `IOSAppBarStyle.backButtonTitle`, as illustrated in CONTRACT_ORIGIN.md.
Both are Natively's iOS-specific style extensions. No change to centerTitle,
ordinary bar sizing, native back/menu actions or gesture ownership.

**Representation:** nullable `iosLeadingSupplementsBackButton` bool on the current
AppBar and nullable `iosBackButtonTitle` string on the predecessor AppBar, through
existing native node properties/validation. Gate the additional properties with
the existing AppBar-content capability, incremented from 1 to 2; old hosts reject
the opt-in clearly. Null removes the property and restores native defaults.
Android deliberately ignores these iOS-only members; this is documented/tested.
No new mutation opcode, native view kind, route coordinator or structural host.

**Ownership/mapping:** existing AppBar/subtree owners configure the current and
predecessor UINavigationItem. UIKit owns back navigation, placement, overflow and
bar geometry. Reuse `leftItemsSupplementBackButton`, `backButtonTitle`, existing
NativelySubtreeSlot and its actual-bounds callback. Amend ADR-0041/0045 and their
capability/property tables before implementation, after approval.

**Observed:** at 440 logical width, native back/count and passive contact coexist.
The contact is x=113.33, y=64, 180×40; the native bar is y=62, 440×54. Back tapping
returns to the predecessor. Clearing removes the contact and predecessor count.
The final capture has no glass background around the passive contact.

**Measured fitting boundary (responsive option approved):** this fixed-width probe is not a
responsive Chat implementation. At 1.6× its two label line heights total 53.4625,
but UIKit allocates 44 high. The probe does not clip its own view, so some text
paints outside that allocation; NativelySubtreeSlot does clip. At 280 width UIKit
detaches the fixed 180-wide item into overflow (`attached:false`). The narrow RTL
capture therefore cannot establish retained visible RTL contact placement.
Neither forced height nor accepting hidden status/overflow is approved as a fix.

The follow-up repeats this with the **verbatim existing NativelySubtreeSlot class**
in an independent UIKit host, not an invented substitute. The extracted source is
`../app_bar_supplementary_content_2026-11-07/probes/shared/ExistingSubtreeSlot.swift.txt`; only the native-value type is stubbed for
its double-valued property lookup. `--existing-slot` reuses its real clipping,
intrinsic sizing, sizeThatFits and bounds callbacks. The UI run passes its driver
in `/tmp/chat-native-contracts-existing-slot.xcresult`; JSON/captures/log are in
`evidence/native-contracts/ios/existing-slot/`. That is evidence of the undesirable result, not acceptance.
The slot allocates 180×44 for the 53.4625-high contact and detaches at 280 width.

A final bounded native constraint probe (`testNativeHeaderFitting`,
`/tmp/chat-native-header-bounded.xcresult`) reduces preferred width to 120,
uses low horizontal compression resistance and requests the measured 53.4625
height on the native slot. It leaves the navigation bar's height unchanged.
The item remains attached at 280 width; **the slot remains 120×44 and clips the
status**. Both resulting captures were inspected. These disposable constraints
are not proposed production code. Thus width can be corrected in example fitting;
the observed two-line height is a separate boundary. This does not establish that
every possible UIKit header design has the same limit.

**Acceptance:** working native back/count/menu/gesture; retained updates/clearing;
contact genuinely beside back in both directions; no hidden/clipped status or
reduced accessibility scale at accepted widths/text sizes. The simple mapping is
established. Responsive example acceptance remains pending in [Chat integration](../chat_example_2026-11-07/FRAMEWORK_WORK.md#responsive-header-acceptance).
The native properties are approved; the probe does not establish larger-text or
narrow-width integration acceptance.

Public mappings: [supplementary items](https://developer.apple.com/documentation/uikit/uinavigationitem/leftitemssupplementbackbutton),
[predecessor back title](https://developer.apple.com/documentation/uikit/uinavigationitem/backbuttontitle).

## Evidence ownership and limits

Evidence is under `evidence/native-contracts/`. Original captures, JSON and logs were moved
byte-for-byte. The combined native harness is retained once in
[AppBar probe support](../app_bar_supplementary_content_2026-11-07/probes/shared/); its text/stretch outputs are partitioned into
their respective task folders. Harness bundle identifiers and historical temporary
paths remain unchanged to preserve provenance. They are not framework feature names.
The shared [relocation ledger](../app_bar_supplementary_content_2026-11-07/RELOCATION.json) maps
every old path to its current location and records the unchanged SHA-256.

## Existing abstractions and ownership

Existing abstractions inspected:
- AppBar/IOSAppBarStyle and the existing AppBar-content capability.
- UINavigationItem, NativelySubtreeSlot and its fitting/bounds callbacks.
- Existing page-navigation AppBar property updates and clearing.

Reason a new abstraction is necessary:
- None. Extend the existing style, property validation and navigation-item owner.

Ownership analysis:
- Dart owns immutable style and constrained content composition.
- Natively owns retained subtree identity, measurement and native property adaptation.
- UIKit owns navigation-bar placement, back interaction, overflow and allocation.

Platform requirement being satisfied: supplementary content must coexist with native
back navigation. Existing ownership is sufficient; the missing mapping is the two
UINavigationItem properties. The responsive acceptance example is documented in
[Chat integration](../chat_example_2026-11-07/FRAMEWORK_WORK.md#responsive-header-acceptance).

Flutter API verified: these two IOSAppBarStyle members are Natively extensions, not
Flutter AppBar parameters. The existing complete AppBar audit remains applicable.
Flutter baseline: 3.47.2, pinned commit
`d3b14c876900e553bc736ca19295fc09e3853e8e`.
Intentional deviations: Android ignores iOS-only style members. This admission
does not redefine centerTitle or promise a taller native navigation bar.
