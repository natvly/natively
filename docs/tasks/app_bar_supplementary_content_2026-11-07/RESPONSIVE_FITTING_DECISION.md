# Measured supplementary-content fallback — withdrawn

The owner rejected this proposal on 7 November 2026. **Do not implement it.**
ContactHeader must remain AppBar.title with centerTitle:false in shared application
code. The leading-slot mapping and leadingOverflow are not the Chat solution.
The text below preserves the rejected proposal and its provenance; it is not an
active approval request. Reusable supplementary-leading/back-title capabilities
remain separate from the replacement title-placement assessment.

The supplementary-item/back-title mapping is implemented. The approved Chat
responsive presentation still needs a bounded contract addition: the existing
host knows the preferred content size and UIKit's actual allocation, but Scaffold
cannot consume that fit result. This is separate from the already-approved H
properties. No implementation of this addition has been made.

## Exact proposed surface and ownership

Add optional `AppBar.leadingOverflow: Widget?`, explicitly a **Natively extension**,
for passive iOS supplementary leading content only. It requires a non-null passive
`leading` and `IOSAppBarStyle.leadingSupplementsBackButton == true`, and a containing
Scaffold. Unsupported combinations fail clearly. Null preserves current behavior.
Android ignores this iOS fallback configuration and continues its current title
composition; it does not silently move ordinary Android leading controls.

Scaffold reserves an ordinary expanding row immediately below the native bar for
`leadingOverflow` only when the complete leading content cannot fit. The Chat
example supplies the same ContactHeader presentation in that slot. Native back,
call/menu, bar height, keyboard and scroll ownership do not change.

Reuse `_HostedContentElement` / `_HostedLayoutNode`, the existing `hostedBounds`
offer/allocation/visibility report and Scaffold's measured body boundary. Measure
the candidate at the native offered width with an intentionally unbounded height
to obtain its complete natural height; then honor the native tight allocation for
its canonical frame. Compare those quantities before the constrained layout can
hide overflow. Record visibility even when an invisible report carries the same
offer as the previous visible report (currently that transition returns early).

The retained native item remains the fitting candidate when the below-bar row is
active. Suppress only that candidate's content paint and accessibility, not native
back or the bar item allocation. This prevents removing the measurement source and
oscillating between two different available widths. UIKit still owns whether the
candidate item is attached/overflowed. Exactly one contact presentation is visible
and accessible. Changes to allocation, text scale, direction, content and clearing
use the current invalidation path; no polling, synthetic sizing threshold or second
measurement service.

The internal fit report is not a public callback. Scaffold and the current AppBar
host exchange it through their existing retained elements and scheduler. Amend
ADR-0045 and the supported-surface entry before implementation. This does not add
a mutation opcode, native view type, transport or navigation coordinator. A bounded
optional property on the existing hosted root conveys candidate-content suppression
to the current native slot; old hosts must reject this opt-in through an independent
capability increment rather than silently showing both copies.

## Supporting evidence / minimal reproduction

- `_HostedLayoutNode.performLayout` currently measures against offered max height,
  publishes preferred size, then imposes the actual allocation. Its parent cannot
  observe a complete natural-height fit failure.
- `_HostedContentElement.bounds` retains the last allocation when flags report
  invisible. The same-offer early return can discard that visibility transition.
- Existing native-slot probes in README.md allocate 44 points to contact text
  requiring 53.4625 at 1.6×. At 280 width, the fixed 180-wide candidate overflows.
  Those are independent UIKit results, not integrated acceptance.
- Reproduce with a supplementary leading Row containing avatar and a two-line
  contact Column, font sizes 16/11 at scale 1.6. Keep native bar sizing. Observe the
  full preferred height versus hosted 44-point allocation; do not estimate glyphs.

## Acceptance before completion

Normal-width/default text preserves the reference inline contact beside native
back. Narrow/large text shows the full row below with no clipped status, duplicate
accessibility or blank body reservation. Test both directions, retained updates,
clearing, rotation/width changes, native back/menu and ordinary AppBar defaults.
Verify native paint/accessibility suppression independently, then inspect actual
Chat captures. The inactive retained bar candidate still reserves its native item
allocation; that explicit bounded behavior must be accepted, not hidden as parity.

Existing abstractions inspected:
- AppBar/IOSAppBarStyle; `_HostedContentElement` and `_HostedLayoutNode`.
- NativelySubtreeSlot preferred fitting, native allocation and visibility callbacks.
- Scaffold measured slots/body boundary, ContactHeader and LayoutBuilder.

Reason a new abstraction is necessary:
- A new service or layout primitive is unnecessary. The optional fallback slot and
  existing-owner fit communication are needed because LayoutBuilder sees the tight
  child allocation and cannot select a sibling outside the native slot reliably.

Ownership analysis:
- Dart owns structural fallback layout and immutable presentation configuration.
- Natively owns fit adaptation, retained slot identity and canonical publication.
- UIKit owns bar geometry, placement, back interaction and item overflow.

Platform requirement being satisfied: a finite native bar allocation must not clip
the complete accessible contact row. Existing ownership is insufficient only in
its missing cross-slot fit communication, not because UIKit cannot lay out contacts.

Flutter API verified: `leadingOverflow` is a proposed Natively extension, not a
Flutter AppBar member. The existing complete pinned AppBar audit remains applicable.
Flutter baseline: 3.47.2, d3b14c876900e553bc736ca19295fc09e3853e8e.
Intentional deviations: bounded passive supplementary iOS use; inactive native
candidate allocation remains reserved; no taller native bar or scale reduction.
