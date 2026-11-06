# Current physical VoiceOver acceptance — 2026-11-05

This consolidates owner-performed results; historical observations/failures remain
in owner-observations.md. All coordination occurred in this chat. The agent only
performed separately approved app installation/launch and app-only log retrieval.

Device: iPhone XS, iOS18.7.11 (22H384).
Current build: corrected supplemental version4, ordinary initial leading icon /
actions avatar. Overlay snapshot:
622332fc09130bdf482319f86a1a22dd3d8df81a20e348d024a758a4a8b74040.
See retained-correction/README.md, corrected-source-verification.json,
correction-candidate-manifest.json and signed-corrected-build-files.json.
Only two Swift runtime owners differ from the sealed parent; 200 other runtime
files match. The four-file overlay includes two test files. The fixture is separate.
No real checkout, sealed input, Counter, sample, Xcode/signing or concurrent work changed.

## Results

| Requirement | Current classification | Evidence |
| --- | --- | --- |
| Leading icon discovery/open/select/dismiss | Owner-confirmed; current callback corroborated | Initial owner observations and build1 logs; corrected build4 simulator/current phone opens also retained |
| Actions live-avatar discovery/open/select | Owner reports corrected sequence passed | Corrected build4; log corroborates opening/closing, not its selection callback |
| Retained leading live-avatar after swap | Owner confirms corrected sequence passed | Corrected build4; current generation0 selection and close corroborated |
| Actions icon after swap | Owner confirms passed | Corrected build4; generation1 selection count6 and close corroborated |
| Body icon open/select/dismiss | Owner confirms passed | Corrected build4; one current selection count5 and close corroborated |
| Body live-avatar open/select/dismiss | Owner confirms passed | Earlier unchanged native path, current callback/close; corrected build4 opening/dismissal/reopening also recorded |
| Checked row both directions | Owner confirms selected announcement changes and returns to original | Corrected build4; fixture does not log boolean, no invented callback proof |
| Disabled row announcement and non-activation | Owner reports “Disabled export dimmed button” and no action | Earlier body-avatar check; unchanged row mapping |
| Whole trigger disabled cannot open | Owner reports pass; disabled state logged | Corrected build4; exact dimmed announcement not supplied; restoration later logged |
| Submenu expand / collapse / parent return | Owner confirms parent stays open and expand hint returns | Corrected build4 owner observation; no callback expected for expand/collapse |
| Nested selection / dismissal | Owner confirms pass; one shared current selection callback | Earlier body-avatar check; exact nested attribution relies on checklist because callbacks are shared |
| Non-selection dismissal / reopening | Owner confirms two-finger scrub and reopening | Corrected build4 close/open corroborated with no selection between |
| Callback replacement and one current delivery | Passed on selected action-icon opening | Generation1/callbackGeneration1 at1793900454.299584, one entry, close1793900454.85819 |
| Body-avatar decorative accessibility stops | Passed: one button, next swipe reaches another control | Explicit owner clarification; corrected-xs-body-avatar-traversal-result.json |
| AppBar-avatar decorative accessibility stops | Not separately confirmed | Do not extrapolate the body observation to leading/actions |
| Focus restoration / announcement | Partially observed; no general equivalence classification | Earlier focus lands on Arm opening push / Swap / leading icon; exact later speech not supplied; native comparison not performed |
| Original VoiceOver/FKA state and restoration | Unconfirmed | App observes VoiceOver active; no assumption that original settings were off |
| Physical hardware keyboard / FKA / combined mode | Outstanding by owner choice | No keyboard input was supplied; VoiceOver gestures do not validate keyboard |

“Works” responses accept only their requested interaction scope. They do not
supply exact speech or close unrelated matrix rows. The first actions-avatar
selection remains owner-only; the later actions-icon callback proof must not be
retroactively attributed to it.

## Corrections and automated evidence

Two physical failures led to bounded corrections through existing owners:
1. Search entry legacy-list assignment discarded grouped actions on iOS18.
2. Avatar content removal cleared a compatible configured button and partially
   failed the mutation batch, blocking later menu intent.

Both have failing-before regressions. Focused corrected package:60 UIKit tests,
zero failures. Normal simulator/debug and device/release builds pass. Public
XCTest application input covers eight current selections, both AppBar slots,
body icon, replacement callbacks and disabled/re-enabled controls.
These are fresh simulator checks, distinct from owner-performed VoiceOver.

The independently built two-change Android extraction/menu candidate and existing
five eligible overlap sequences/Android keyboard comparisons remain reused, not
rerun. Unrequested owner Arm/navigation input in raw app logs is excluded from
this manual checklist and does not add overlap acceptance.

## Verdict and limits

The two reproduced physical failures are corrected in the supplemental snapshot
and their functional VoiceOver retests are owner-reported passes. Current callbacks,
non-selection dismissal and re-opening have the specifically bounded corroboration
above. Body-avatar decorative traversal is explicitly confirmed as one focus stop.
This closes substantial physical VoiceOver gaps on this XS/iOS18 only.

Full VoiceOver acceptance is not claimed: AppBar decorative traversal and general native
focus-restoration comparison remain open; exact disabled-trigger speech and
original/restored settings are not recorded. Hardware keyboard remains outstanding.
iOS16–17.3 runtime execution remains unavailable and is not implied by this phone.
The accepted availability boundary stays iOS17.4+ capability3; older capability0
requires an explicit application alternative. No compatibility change is proposed.

The sealed candidate does not include these corrections. A reviewed corrected
source inventory and required revalidation must accompany future commit
preparation. This is not a full acceptance or final commit-readiness declaration.
N1 remains pending/unimplemented. Phase15 remains open. No staging, commit or push.

Compact report/source/evidence checksums: retained-correction/compact-evidence-checksums.txt.
Raw device inventories, signing material, signed apps, derived builds, intermediate
diagnostic copies and excessive raw captures remain external and excluded.
