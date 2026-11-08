# AppBar title-region placement

7 November 2026. **Bounded amendment approved and implemented; integrated title checks pass within the recorded scope.** The owner's
shared-title correction rejects Chat's former supplementary-leading mapping.
`leadingOverflow` remains withdrawn. Existing supplementary capabilities are not
reverted. [Chat integration](../chat_example_2026-11-07/REMAINING_WORK.md) remains
recorded in the [current consolidated checklist](../chat_example_2026-11-07/REMAINING_WORK.md).
[Fresh viewport anchoring and held reversal](../chat_example_2026-11-07/VIEWPORT_ANCHORING_VALIDATION.md)
are recorded in Chat. The separately approved Back indicator is now implemented,
with retained updates, native-size arrow and actual navigation acceptance:
[implementation](BACK_INDICATOR_IMPLEMENTATION.md). Earlier failed mappings and
all historical hashes remain evidence of those earlier candidates.

Current integration: 188 Dart checks and 11 native tests pass; actual iOS light/dark,
1.6× text, RTL, plain/composed retained updates and native Back completion/cancellation
are recorded in [the integrated ledger](evidence/integrated-title/PROVENANCE.json).
The body-narrow case is 280 logical units, not a 280-unit native bar. No header
relocation, custom Back, leadingOverflow or continuous frame forcing is used.
Actual supported-runtime evidence is iOS 27; other deployment versions are not
newly runtime-verified. Native narrow-bar and broader accessibility checks remain
explicit acceptance limits.

## Exact contract decision

Amend the accepted compact `centerTitle` section of ADR-0042, whose former contract
intentionally preserved UIKit placement for true, false and null:

- Keep the existing nullable `AppBar.centerTitle` signature and null default.
- On iOS, explicit false selects public `UINavigationItem.style = .browser` for
  native leading title-region placement. It does not merely align a child inside
  a still-centred fitted title view. Keep both projected plain text and composed
  content in the existing `title` / `titleView` owner.
- True and null select the existing `.navigator` representation. True expresses
  the ordinary compact native preference, not forced geometric centering when
  native fitting shifts it. Clearing false restores navigator without replacing
  the item, title slot, compatible State or native descendants.
- Do not change the previous item's title, native Back action, bar height,
  leading/action semantics, descendant text alignment or Android mapping.
- Expanded title placement remains UIKit-owned; true does not center a large
  title. Existing composed-title restrictions remain: standard/compact only,
  status inside title composition, no external subtitle/expanded title intent.
- The API is available from iOS 16, the current deployment minimum. No newer
  titleAlignment API or older-runtime fallback is needed. Actual runtime evidence
  currently covers iOS 27.0 only; supported-runtime acceptance remains explicit.
- Existing native search/subtitle/large-title composition is preserved by its
  current owners. Their interaction with explicit false must pass regressions;
  this proposal does not admit another search/title composition.
- Native allocation may narrow/truncate. Larger-text fitting must be measured
  against this title mapping, not inferred from the rejected leading-slot probe.
  No automatic below-bar relocation or new overflow slot is approved here.

Shared application usage stays:

```dart
AppBar(
  centerTitle: false,

  title: const ContactHeader(),

  actions: [
    // The existing native call/menu control.
  ],
)
```

**Internal representation:** reuse the existing `appBarTitleAlignment` integer
property (start=1, center=2; absence=native default), validation, retained property
removal and native item configuration. On iOS derive it from shared centerTitle
only; an Android-specific style must not influence iOS. Native item clearing must
also restore navigator. Increment the existing AppBar-content capability from 2
to 3 so the new opt-in cannot silently run against an old host's documented no-op.
Older compatible hosts retain existing behavior for null/true; false requires the
new mapping capability. Update context/wire fixtures consistently; no new opcode,
transport, native view type, route coordinator or ownership boundary.

The owner approved this exact bounded mapping and representation. The accepted
ADR-0042 amendment records it before production implementation. Public surface
status and acceptance are updated after checks; approval does not establish runtime
or visual acceptance.

## Implementation-relevant native evidence

The independent public-UIKit probe uses one UINavigationController, ordinary
UINavigationItems, a retained titleView and a native trailing phone/menu item.
It does not import production Natively, replace Back or force navigation frames.
At width 440, the retained contact's measured intrinsic size is 125.33×40:

| Native style | Contact x / y | Native Back allocation with count |
| --- | --- | --- |
| navigator | 157.33 / 64 | x20, y62, 81.33×44 |
| browser | 113.33 / 64 | x20, y62, 81.33×44 |

The same titleView identity survives style/title updates. Plain text also moves
to the native leading region. The intrinsic driver covers push/pop and an
interactive Back completion. It does not establish cancellation, VoiceOver,
larger-text acceptance or actual Natively integration. The old bounded driver's
hold/release selects a history item and pops; its later missing-control failure
is a driver precondition failure, not evidence that UIKit cannot show history.

Original logs, captures, recording and trace files are copied byte-for-byte under
[evidence](evidence/PROVENANCE.json). The ledger records original temporary paths
and hashes; historical checksums elsewhere are unchanged. The current probe adds
read-only window-label observation after the intrinsic run. Its current source
must not be represented as the exact historical intrinsic source. A prior executed
source/binary pair is retained separately with its provenance.

Primary APIs: [browser item style](https://developer.apple.com/documentation/uikit/uinavigationitem/itemstyle/browser),
[titleView](https://developer.apple.com/documentation/uikit/uinavigationitem/titleview).
The installed SDK's UINavigationItem.h explicitly describes browser titles as
leading aligned. This establishes a public mapping; it is not an assertion of
reference parity on every supported runtime.

## Back count and history are a separate requirement

The predecessor's actual title remains **Local chat lab**. “Chats” appears only
in the owner's reference and is not an application configuration target.

Fresh independent hold traces show that both `backButtonTitle = "3"` and
`backBarButtonItem(title: "3", ...)` produce a visible 3 **and history entry 3**.
Without either override, the menu uses Local chat lab. These are independently
observed menu labels during the hold, not after-release screenshots. Native hold
release can select the first menu entry; the after-release screen can already be
the predecessor. Apple explains that history titles consider customized Back
buttons in [its UIKit menu presentation](https://developer.apple.com/videos/play/wwdc2020/10052/).

Therefore the approved backButtonTitle extension does **not** establish an
independent visible count/history-title contract. No independent-history public
property or custom Back/menu implementation is admitted here. The bounded native image-item comparison is complete: supplying backBarButtonItem
with an SF “3” image and no title leaves the native arrow visible and the history
entry Local chat lab, but UIKit does not display that image as a count. It therefore
does not satisfy the requirement. All four configurations preserve the predecessor's
actual navigationItem.title; the difference is UIKit's history-label derivation.

| Public UIKit input on previous item | Visible Back | History destination label |
| --- | --- | --- |
| backButtonTitle = “3” | arrow + 3 | 3 — fails independence |
| backBarButtonItem(title: “3”) | arrow + 3 | 3 — fails independence |
| backBarButtonItem(image: SF “3”, title: nil) | arrow only | Local chat lab — missing count |
| neither override | arrow/native fitting | Local chat lab |
| backBarButtonItem(title: “3”) + menuRepresentation titled Local chat lab | arrow + 3 | 3 — representation ignored |

The 48.293-second hold driver passed as an execution check, not semantic acceptance.
Read-only scene-window labels record the actual menu while the finger is down
(194-point-wide menu title at y82.67); release may immediately select/pop. The
in-process image capture occurred before the menu's settled paint, so those PNGs
show pressed Back, **not** a verified settled history-menu screenshot. The JSON
observations establish the labels independently of that capture limitation.
See evidence/back-image-comparison and the provenance ledger for exact source,
logs and traces. No historical checksums were rewritten.

A fifth bounded comparison checks public UIBarButtonItem.menuRepresentation (iOS 16+):
a back item titled 3 with a UIAction representation titled Local chat lab. The actual
menu still reads 3, and the supplied action is not invoked; release performs UIKit’s
native pop to Local chat lab. Thus this API does not establish independent Back-history
naming. The 14.881-second driver pass is execution evidence only. Its 228 read-only
window samples retain the actual destination title; the menu label has width 194 at
y82.67. See evidence/back-menu-representation and the provenance ledger.

The installed public UIKit interfaces inspected include UINavigationItem title,
backButtonTitle, backBarButtonItem, backButtonDisplayMode, style and titleView;
UINavigationBar/appearance back indicator and UIBarButtonItem image/title/customView;
backAction, titleMenuProvider and UIBarButtonItem.menuRepresentation. No distinct public Back-history destination-title
property has been established. titleMenuProvider belongs to title interaction;
backAction/customView would change the native Back contract and are not approved
count styling. Rendering a count into an indicator image now has a bounded independent assessment:
initial appearance/history succeeds, retained updates fail, and it is not an
accessible-text mapping. It is not proposed as a production workaround.

Consequently there is no implementable new count property proposed here: merely
adding one would misrepresent the tested UIKit mapping. The current Chat source
already leaves its former count override commented out, preserving Local chat lab
in native history while the count remains visibly absent. It is not full reference
parity. The owner explicitly rejected deferring that count. The current bounded
[additional native assessment](BACK_COUNT_ASSESSMENT.md) records a passive
supplementary-label comparison: history stays correct, but the count owns a
separate native allocation and does not activate Back. It is not applied to Chat.
The historical indicator-appearance comparison initially failed retained updates.
The follow-up now locates its native item invalidation and updates/clears correctly.
The [exact optional contract](BACK_INDICATOR_DECISION.md) awaits approval, with
decorative accessibility and transition-title limitations explicitly recorded.
It is not an implemented mapping or an accepted deferral. Historical negative
evidence and checksums remain in the assessment.
Replacing Back/history interaction remains outside the requirement.

## Acceptance and recorded scope

Verify shared Chat title-only configuration, plain/live titles, native Back with
and without a visible label, retained false→true→null and title clearing; call/menu
callbacks; normal/pressed/history states; push/pop and interactive completion and
cancellation without predecessor/contact overlap; LTR/RTL, narrow, larger text and
light/dark. Compare Back paint to a matched native control, preserving its target.
Run ordinary AppBar, Android, search/subtitle/expanded-title regressions. Record
the independent-count limitation separately until a compliant mapping is proven.

Existing abstractions inspected:
- AppBar/IOSAppBarStyle, the complete existing AppBar API audit and projection.
- Existing AppBar-content capability, retained property removal and title slot.
- UINavigationItem styles/titleView/back titles/history; existing navigation owner.

Reason a new abstraction is necessary: none; reuse the existing owners.

Ownership analysis:
- Dart owns shared intent and immutable title composition.
- Natively owns projection, retained title identity and native property adaptation.
- UIKit owns title-region allocation, Back/menu interaction and navigation motion.

Platform requirement being satisfied: honor logical-start title intent through a
public native representation. Existing ownership is sufficient; the former
documented no-op was a missing mapping, not a UIKit impossibility.

Flutter API verified: reuse the [complete 34-entry pinned AppBar audit](../app_bar_center_title_2026-11-03/api-audit.md);
centerTitle is bool?, default null, and controls whole-title placement.
Flutter baseline: 3.47.2, `d3b14c876900e553bc736ca19295fc09e3853e8e`.
Intentional deviations: native fitting/defaults rather than Flutter's theme/action
heuristic or exact pixel placement; no change to expanded-title compatibility.
