# Chat viewport anchoring — integrated validation

7 November 2026. The owner-approved correction is implemented and the supplied
held history reversal has been inspected. This completes this correction within
the recorded runtime/input scope, not the whole reference-design goal.
[Framework implementation](../native_scroll_viewport_anchoring_2026-11-07/IMPLEMENTATION.md)
owns the reusable contract, code, regression failures and Flutter deviation.

## Matched actual before/after

The supplied 21:25 recording and existing before trace were watched before the
correction. Short-content bounce was compared against plain UIKit, separately
from the idle long-history displacement. The fresh after replay uses the same
actual Chat driver, 1062-point content and 440-point logical width. At the final
reopening, both runs start with viewport 869 and physical offset 57.

| Actual Chat state | Before | After |
| --- | --- | --- |
| Hidden viewport / offset / garden-beds row y | 869 / 57 / 525.33 | 869 / 57 / 525.33 |
| Reopened viewport / offset / same row y | 556 / 370 / 212.33 | 556 / 57 / 525.33 |
| Unrequested reader displacement | -313 | 0 |

Before trace settled times: 24.410–26.027 hidden, 26.544–48.594 shown.
After trace: 25.673–27.323 hidden, 27.839–126.160 shown.
The after editor remains 0x104bd0e00. A tap legitimately moves its selection to
{0,0}; no programmatic selection reset or dismiss/refocus was added.
The row sits close to the shown viewport's bottom because that is the preserved
reading position, not because a scroll-to-bottom command ran.

[Historical before movie](evidence/remaining/keyboard-reader-motion/chat-reader-long-before.mov),
[fresh matched after movie](evidence/remaining/viewport-anchoring/ios-matched-after.mp4),
[matched after reopened capture](evidence/remaining/viewport-anchoring/ios-matched-reopened.png).
[Inspected side-by-side reopened captures](evidence/remaining/viewport-anchoring/ios-matched-before-after.png)
show before on the left and after on the right, each at 440 pixels for the same
440-point logical viewport. Themes/header configuration differ; this is a matched
content-position comparison, not a color/style parity claim. The before capture
has the garden-beds row at y212.33; the after retains it at y525.33.
The before ledger and hashes are unchanged. Fresh traces are losslessly compressed;
derived movie/capture provenance is explicit in the new ledger.

## Owner-performed held reversal

[Inspected recording](evidence/remaining/viewport-anchoring/ios-held-history-reversal.mp4)
and [contact sheet](evidence/remaining/viewport-anchoring/ios-held-history-reversal-sheet.png).
This is actual normal Natively Chat, not a plain UIKit probe. The launch-only
observer reads geometry and native editing state; it does not move views or scroll.

A held reversal at trace t133.827–137.109 moves the keyboard-guide top from 609 to
824.33, then back to 706.33 **before release**, returning to 609 afterward. During
this interaction both guide-to-editor and editor-to-viewport presentation gaps
remain exactly 2 points. Across 7,581 focused samples with the exact draft
`History reversal draft`, one editor address 0x103fdce00 and selection {22,0}
remain. No marked composition occurred in this Latin-input run.

The user's finger also scrolls content: physical offset moves 0→117 and Archive
note 1 moves y164→47. This is legitimate native scrolling, not a failed idle-anchor
assertion. Earlier downward bounce reaches -43.67. Subsequent full dismissals and
reopenings are distinguished from the continuous held reversal. Idle history at
physical zero retains Archive note 1 at y164 through viewport 869↔556. No expanding
unrequested wallpaper gap or counter-motion from an idle Dart offset is observed.

## Fresh actual application checks

- iOS normal source build, combined history/newest driver: two tests pass in
  63.220 seconds (68.036 elapsed). History anchor y164→164 through opening,
  multiline draft, slow full dismissal/reopening and light→dark; continued typing
  retains the native caret's tap-selected position. Newest-message bottom gap is
  19→19 on opening with a three-line draft. A later deliberate drag scrolls history;
  reopening preserves that resulting position rather than forcing the end.
- Matched long-history replay: testReaderLongCurrent passes; the exact 313-point
  before/after comparison above is freshly established and recordings inspected.
- Fresh held-reversal preparation passes; owner performed the gesture, and the
  resulting recording/trace were inspected as described above.
- Android normal APK rebuilt/reinstalled after diagnostic trace removal. Native
  Back-key keyboard hide/reopen, multiline draft, themes, incoming and send/immediate
  further typing were exercised. Archive note 1 bounds stay [102,489]–[831,603]
  through hidden/shown/dismissed/reopened states. Visible hierarchy has one Thursday
  separator, not an assertion about all offscreen dates. Send/follow-up captures
  retain history position; unit regressions establish send-once, not a fresh
  application message-count assertion. [Android recording](evidence/remaining/viewport-anchoring/android-motion.mp4)
  and its sheet were inspected. Native encoder fell back to 720×1280; do not read
  those encoded pixels as logical control sizes.

All evidence, exact normal build logs, attachment manifests, observer/driver source,
source/APK hashes and derivations are in
[evidence/remaining/viewport-anchoring/PROVENANCE.json](evidence/remaining/viewport-anchoring/PROVENANCE.json).
The combined trace belongs only to the newest launch; the separate held trace
belongs to the history launch. They are not stitched into a single identity run.

## Reused and unavailable checks

Reused: prior short-content plain UIKit comparison and pinned Flutter resize
oracle; original reader incoming/prepend/theme correction; focused regression
coverage for commands/content/forward/horizontal paths; prior newer-end manual
cancellations within unchanged editor/composer geometry scope. The fresh manual
history run verifies the changed native mapping during a real held reversal.
Prior light/dark composer crops, disjoint targeting, licensed sticker, asset
packaging, suffix clearing, rapid-send, larger-text/RTL/narrow-body and title/menu
checks remain scoped evidence for unchanged presentation source. The current
owner call configuration was preserved, even where it differs from older captures.

Not freshly established: Android held keyboard reversal (Back-key hide is different),
a new newest-end held cancellation after this mapping change, real composing IME,
VoiceOver/TalkBack, older runtimes, extreme native-bar widths or a measured FPS
improvement. Native regressions cover active gestures and end/history policies;
they are not substitutes for those unavailable application checks. The broader
iOS run historically had five failing tests. Three superseded fixtures are now
corrected and pass; the fresh run has three assertions across two failing tests.
[Exact refresh and remaining failures](../interactive_keyboard_geometry_2026-11-07/INTEGRATION_FIXTURE_VALIDATION.md)
retain the original log and its provenance.

The original 58-point report is explicitly retained in [READER_POSITION.md](READER_POSITION.md):
its precondition was at the followed end. The separate real +49-point keyed/clamp
jump and duplicate date failure were corrected earlier and are not conflated with
this 313-point viewport-only defect. Existing incoming/prepend application evidence
is reused, with fresh Android incoming validation above.

## Readiness and remaining original goal

This viewport correction has fresh actual before/after and held-reversal evidence.
The original full-reference goal is not declared complete. The independent Back
indicator contract was subsequently approved, implemented and verified in actual
Chat, including retained updates, clearing, native-size arrow and navigation
transitions; see [BACK_INDICATOR_VALIDATION.md](BACK_INDICATOR_VALIDATION.md).
Its accessibility is explicitly decorative. Remaining unavailable acceptance and
the five broader native-test failures are tracked in [REMAINING_WORK.md](REMAINING_WORK.md).
N1 remains pending. Protected examples, owner Xcode/signing changes and concurrent
source were not modified. This follow-up does not rewrite the earlier motion data.
