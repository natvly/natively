# Chat continuation — 8 November 2026

This supplements the single [original-goal checklist](REMAINING_WORK.md). It does
not supersede previous approvals, evidence or outstanding requirements. Historical
evidence ledgers and checksums must remain unchanged.

Current result: [Text/menu integration acceptance](TEXT_AND_MENU_ACCEPTANCE.md)
and [remaining-work checklist](REMAINING_WORK.md). The initial table and runs
below are historical: the full-page menu substitute has since been removed,
actual narrow native-bar fitting is verified, and genuine iOS Chinese composition
is recorded separately. Their original checksums and limits are preserved.

| Current correction | Owner / next acceptance |
| --- | --- |
| iOS 18 Back arrow smaller with decorative count | Existing route indicator-image owner. Owner confirms iPhone XS/iOS 18.x. No installed iOS 18 runtime; direct older-runtime verification is blocked. Modern semibold/large measurements are not evidence for iOS 18. No arbitrary sizing or version-specific guess will be called a fix. |
| Oldest/top-boundary overscroll during keyboard dismissal snaps messages upward | Exact owner-performed actual Chat reproduction traced: native frame assignment clamps current negative overscroll to zero while dragging. Plain UIKit short/long comparisons reproduce it. A same-call live-native-position probe avoids the reset, with native bounce after release. [Actual Chat evidence](OLDEST_BOUNDARY_SNAP.md); [bounded active-resize decision](../native_scroll_viewport_anchoring_2026-11-07/ACTIVE_OVERSCROLL_DECISION.md). Owner approved the active-resize contract; the existing native sizing owner now implements it. Nine native regressions and actual short/long repeated dismissal/reopening pass. The owner-held oldest/top-boundary reversal is now inspected and passes. Fresh history/newest opening/reopening drivers also pass; exact viewport-sized content is covered by native regressions. |
| ChatOptions inspects framework internals | Approved MenuAnchor.isSupported(context) implemented through the existing menu capability predicate; Chat uses the public query and retains its fallback/current phone/comments. 118 combined focused tests pass. [Exact contract and validation](../native_menu_capability_query_2026-11-08/README.md). |
| Broader native failure baseline | Two exact tests also fail on unchanged HEAD: circular-progress registry read and button event assertion. Current additional image assertion belongs to concurrent work and is not established as pre-existing. Baseline diagnostics collection timed out after tests; no clean run claimed. [Exact results](../interactive_keyboard_geometry_2026-11-07/INTEGRATION_FIXTURE_VALIDATION.md). |
| Visible keyboard, newest/history cancellation and Android reversal | Fresh owner-held oldest/top reversal passes with retained draft/selection/editor/focus; short/long full dismissal and separate newest/history opening/reopening recordings are inspected. Prior newest/history held cancellation remains reused only for unchanged paths, not claimed fresh for every content size. Android intentionally hides immediately on drag; no continuous held-reversal equivalence is claimed. |

Original remaining acceptance also includes older-runtime header/count transitions,
spoken accessibility, composing IME, true narrow native-bar fitting and mixed
direction text. Completed composer, suffix, keyboard handoff/focus, wallpaper,
title placement, bubble/trailing metadata, lazy identity and reader fixes remain
protected. N1 remains pending/unimplemented. No full reference parity is claimed.

## Consolidated execution result

The active-resize root cause is now demonstrated and corrected in
`native/ios/Sources/NativelyIos/NativelyScrolling.swift`: applying the changed
viewport height let UIKit clamp the finger's negative physical offset to zero.
The existing frame/bounds owner now preserves only the immediately current
eligible position through that same synchronous setter. It does not restore a
batch-start/Dart offset, retain a pending position or animate scrolling. UIKit
continues to own the gesture and bounce. The approved composer handoff,
post-acknowledgement focus, idle-history anchoring and all example styling remain
unchanged by this correction. ADR-0017 and NATIVE_HOSTS were amended before the
production edit, under the owner's explicit active-interaction approval.

Fresh evidence:

- Native red: 97 assertion failures across two of three new tests. Green: those
  three plus six existing native reader/mapping/interaction tests, nine passed.
- Actual iOS short/light and loaded-history/dark multiline drivers pass repeated
  oldest/top-boundary full dismissal, reopening and closed-keyboard bounce.
  Both full recordings and dense motion sheets were inspected. First observed
  resize writer pairs are −160→0→−160 and −159.67→0→−159.67 after correction,
  versus −48.67→0 before correction. Finger trajectories differ, so these are
  matched geometry/content comparisons rather than synchronized identical drags.
- Each after run retains one native editor and its complete draft. No full-hide
  result is presented as a held-reversal result.
- Android native menu, keyboard hide/reopen, retained text, theme change,
  send-once and immediate further typing were exercised and inspected. Android
  retains its existing immediate-hide-on-drag contract; no Android scrolling
  source changed in the active-resize correction. Its screen recorder's fallback
  dimensions are explicitly excluded from matched-scale visual acceptance.
- 118 focused Dart tests pass, covering lazy rows/projection, stable identity,
  draft/send/theme and menu admission. Five touched Dart files are formatted and
  visually reviewed. Analysis reports one preserved owner unused import beside
  the commented call-icon alternative; it is not called clean.

The [actual before/after record](OLDEST_BOUNDARY_SNAP.md) links full movies,
lossless geometry/writer traces, native versus application provenance and the
focused test logs. The [exact continuation inventory](CONTINUATION_FILES_2026-11-08.txt)
separates these edits/evidence from unrelated dirty files. Framework contracts and
native probe evidence remain in the framework task folders.

Reused evidence stays scoped: prior composer paint/touch targets, narrow-body
and larger-text fitting, reader incoming/prepend anchors, title/navigation and
held history/newest cancellation protect unchanged owners. They do not prove the
new eligible active-top-resize path. The previously recorded 58-point result and
separate duplicate-date/49-point correction remain accounted for in
[reader-position evidence](READER_POSITION.md).

## Latest actual motion completion

The owner replied Done to the prepared oldest/top-boundary held reversal. The
recording and native traces were saved before relaunching. Its three held down/up
sequences retain one editor, Snap trace draft, selection {16,0} and focus. All 164
resize clamps have same-call live-position restoration; after release UIKit settles
to y=0 with keyboard open. The inspected 45-second excerpt and full original hash,
complete traces and dense sheets are in the [new integration ledger](evidence/oldest-boundary-reversal/PROVENANCE.json).

Fresh history/newest actual drivers then pass in 34.726/28.354 seconds. History
anchor y=164 is unchanged through opening/reopening; newest gap 19 is unchanged
through opening/multiline growth. Both full recordings and dense sheets were
inspected. Nine native tests pass again in 0.078 seconds with exact viewport-sized 557
content added; native test evidence stays with the [framework owner](../native_scroll_viewport_anchoring_2026-11-07/evidence/active-resize-equal-viewport/PROVENANCE.json).
This latest continuation changes only that test matrix and evidence/documentation;
the production correction is the same source already built for these recordings.
The iOS original title-placement probe and Android Home/night mode are restored.

## Exact remaining prerequisites

The reported older Back arrow comes from an iPhone XS running iOS 18.x. No
installed simulator has that runtime. Modern-runtime equality does not establish
the older correction. The exact prerequisite is an existing approved/free iOS 18
target or separately authorized access to suitable native evidence; physical
operation and runtime downloads remain unauthorized. No guessed version branch,
custom Back or arbitrary scaling was introduced to hide this gap.

The broader original checklist additionally retains true narrow native-bar
allocation, spoken accessibility and actual composing-IME acceptance. A 280-unit
body test does not establish a 280-unit native bar. The approved current bar is
440 units wide; other sessions/devices have not been disturbed. Deterministic
State/composition tests are not substituted for those actual interaction checks.
The current count-comment source edit and single-phone configuration are preserved
and distinguished from earlier count-enabled captures. Full parity and repository
readiness remain withheld; unrelated broader native failures are separately
baselined above. No staging, commit, push or protected-example change was made.

## Subsequent approved Text and native-menu work

The [current consolidated acceptance](TEXT_AND_MENU_ACCEPTANCE.md) records the
approved Text A/C implementation and flat-action fallback. The native bar itself
was checked at320/280 points; both contact rows remain visible at1.6×/RTL, with
explicit one-line native ellipsis in the final example. The earlier body-only
limitation above is historical. Genuine iOS marked Chinese input is separately
established in retained actual evidence; Android marked-IME and spoken acceptance
remain open. Full-page menu substitution is removed, while actual older-runtime
action-sheet execution remains unavailable. Prior scroll/focus/handoff ownership
and owner-held reversal evidence are preserved and explicitly reused.
