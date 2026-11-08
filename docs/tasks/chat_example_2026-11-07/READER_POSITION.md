# Reader position: recovered 58-point trace and fresh checks

7 November 2026. The earlier 58-point result is explained by recovered native
frames, rather than erased by a newer passing test. No offset compensation was
added to make that assertion pass.

## Original failure and its actual precondition

`/tmp/chat-visual-ios-final2-test.log:6409` compared the same message at y=327
before incoming and y=269 afterwards, a 58-point movement. The sequence sent a
multiline draft, typed again, dismissed the keyboard, swiped downward three times,
then loaded older messages and simulated incoming. Those swipes did not establish
an older-history reader while the initial conversation fitted the viewport.

The native hierarchy in that run records:

| Stage | Viewport y / height | Content y / height | Physical offset |
| --- | --- | --- | --- |
| Before older history | 116 / 754 | 116 / 754 | 0 |
| After older history, before incoming | 116 / 754 | -156 / 1026 | 272 |

272 equals 1026−754: the reader was exactly at the newest-message end. The new
58-point row therefore correctly moved the existing anchor 327→269 while following
the incoming message. Treating this as an older-history preservation failure was
an incorrect test precondition. `/tmp/chat-visual-ios-top-test.log:1068` similarly
records 501→443. These historical observations remain evidence, with this corrected
interpretation.

A fresh replay of the original interaction reports 164→238 after pagination and
238→167 after incoming (`/tmp/chat-reader-preconditions.log`). Short-history spare
space disappears when history becomes scrollable; the app remains at the end and
the incoming row is visible. Keeping the former absolute y would require adding
spare scroll space or leaving the end. That is not the older-reader policy.

## Fresh genuine history-reading check

The iOS test enables 1.6× text, scrolls to older content and explicitly verifies
that the latest message is not hittable. It records an exact message label, rather
than retaining an accessibility-list index that changes when rows are prepended.

Before pagination the viewport is y=0, height=870, and content is y=0, height=1104.
After pagination content is y=−826, height=1930. The reverse logical offset remains
234: 1104−870−0 = 1930−870−826. The same message stays at y=274 before pagination,
after pagination, after incoming and after a light-theme change (tolerance 1 point).

`testReaderPaginationAtLargerText` passed in 39.303 seconds in
`/tmp/chat-reader-stable-label.xcresult`. Exported captures and their manifest are
under `evidence/remaining/ios-reader/stable-label/`; all four captures were
visually inspected and preserve the same content position. These are actual app
captures. They do not establish continuous keyboard-motion correctness.

An earlier attempt bound the anchor to an accessibility index. That assertion
failed after pagination even though the same message's captured frame remained
y=274. The regression now queries by the recorded message label. The failed
selector is not evidence of a scrolling defect. The interrupted intermediate
result bundle is not counted as a successful complete test run.

Android's fresh `--reader-only` run explicitly verifies the newest row is outside
the visible reader viewport. At 1.6×, the same fully visible message stays at
`[84,516][879,696]` through prepend and incoming. Light/dark switching preserves it;
returning to the end and inserting another message follows the new row. The run
exited successfully and `evidence/remaining/android-reader/android-checks.json`
records `completed:true`, the precondition and exact bounds. Before, after incoming
and both theme captures were inspected. No scrolling-speed claim follows.

The first attempt lost the emulator to a graphics-process failure, before a reader
assertion completed; it is not a passing app check. Only an existing approved AVD
was restarted, preserving its data.

## Fresh integrated failure — traced and corrected

After the paragraph scale correction, `testIntegratedKeyboardAndHistory` in
`/tmp/chat-reader-alone.xcresult` freshly reproduces a different, genuine older-reader
failure. The sequence opens, edits and interactively dismisses/reopens the keyboard,
visits the native Attachments route, returns, enables 1.6× text, loads older history
and scrolls to the oldest content. The newest message is explicitly not hittable.
The exact “Archive note 2: sounds good! 🌱” anchor moves 251.33→300.33 on incoming
(+49 points). A second Thursday separator becomes visible. Native read-only sampling
records physical offset 0 at both endpoints, viewport height 816, and content height
1717→1681.67. This is not the recovered 58-point end-following case above.

The failure repeats in `/tmp/chat-reader-trace2.xcresult`. Both matched screenshots
were inspected. A focused Dart regression using the real Chat widgets, multiline
draft, older history and an oldest-reader position passes: the retained message and
date key survive and the committed native snapshot contains one Thursday label.
That narrower pass did not establish actual-host correctness.

A disposable read-only observer of the actual application's element tree and exact
materialization result then established the source: MessageRows still contained one
Thursday, but the lazy viewport retained the old keyed element at its former index
and mounted the same key at its shifted index. Before the fix, 182 observed commits
include two Thursday elements/native labels. After the fix, 267 observed commits
contain at most one. The observer returned the original materialization result and
forwarded its pending-work probe and commit hooks unchanged.

The existing LazyViewport owner clamped a newly shortened content extent through
jumpTo and returned early. That range-only virtualization pass dropped the caller's
keyed-reconciliation request. The correction queues the same existing native clamp
and continues the caller's reconciliation mode before materialization. There is no
extra offset compensation, scroll service, synchronization mechanism or N1 change.

The focused regression prepends a keyed row while shrinking its measured extent at
the old maximum offset. Before the fix it mounts two row-9 labels; after, it retains
one native ID and all keys remain unique. All 30 list/overlap regressions and 18 Chat
identity regressions pass; focused analysis reports no issues. The previous real-Chat
Dart test also remains, with its narrower evidence scope explicitly distinguished.

The exact failing actual-app sequence was rebuilt and rerun on the approved iOS 27
target. testIntegratedKeyboardAndHistory passed in 75.574 seconds: the recorded older
anchor stays at 251.33 through incoming, a further history page and dark-mode change;
draft text survives keyboard opening, full interactive dismissal and reopening at
both newest and older positions. Matched before/after-incoming captures were inspected
and contain one date separator with unchanged visible reader position. This does not
establish cancellation/reversal or every keyboard interaction.

[Fresh evidence/provenance](evidence/remaining/reader-keyed-clamp/PROVENANCE.json)
retains original traces, exact driver/observer source snapshots, failure/pass logs
and captures. The probe is not production architecture. A fresh managed Android APK containing the final clamp correction was built and
installed on emulator-5554. The reader-only driver completes with the newest message
outside the viewport. The retained “Have you seen the new garden beds? 🌱” message
keeps bounds [102,516]–[879,696] through pagination and incoming insertion. Actual XML,
captures and completed checks are archived under android/ in the same ledger.
No scrolling-performance claim follows from the tests.

## Ownership and limits (current)

Existing abstractions inspected:
- ChatController and its retained MessageRows revision/projection.
- MessageList's lazy keyed ListView.builder and findChildIndexCallback.
- LazyViewport's measured keyed extents and existing native relative correction.
- Native scroll views and the Development pagination/incoming actions.

Reason a new abstraction is necessary: none. No new scroll mechanism was added.

Ownership analysis:
- Dart owns conversation changes, row identity and structural list constraints.
- Natively owns virtualization, measured extents and canonical native frames.
- Native platform owns scrolling physics and the active keyboard interaction.

Platform requirement being satisfied: retain a history reader while content changes;
follow new content when already at the end. Existing ownership is sufficient for
the recovered case and the fresh scoped checks. This does not claim measured FPS,
all native scroll interactions or interactive-keyboard acceptance from unit tests.
