# Chat integration: native paragraphs and menu fallback

8 November 2026. This is the current continuation result, supplementing the
[original-goal checklist](REMAINING_WORK.md). No complete reference parity or
repository-wide readiness is claimed. Framework contracts and probes remain in
[native text](../native_text_line_limits_2026-11-08/README.md) and
[native menu fallback](../native_menu_capability_query_2026-11-08/FALLBACK_DECISION.md).

## What changed and why

The narrow native header previously let the contact name wrap and push status
out of the bar. Existing Text had no public line cap, inherited defaults or
complete admitted overflow behavior. The approved reusable Text/Text.rich
implementation now resolves defaults/scaling/wrapping, caps native lines and
supports clip, ellipsis, fade and visible through a retained passive paragraph.
ContactHeader keeps one line each for name/status, full accessibility labels and
its existing AppBar.title composition with centerTitle:false. Native Back and the
owner's single-phone call configuration remain separate and unchanged.
Both labels explicitly request ellipsis. The name also explicitly uses the
theme foreground: the actual Android light capture exposed an inherited pale
foreground that made it unreadable against the light bar.

The approved native menu owner now presents flat actions through an action sheet
on iOS16–17.3. Chat's full-page substitute is removed. Newer iOS and Android retain
their existing native menu mapping. The public capability query and menu owner
share the support predicate. Actual execution of the older fallback is still
blocked by the lack of an approved available older target.

Trailing pasted terminal output is absent from ChatScreen; the file was formatted
and reviewed, preserving current owner header/call edits. The owner's current
source comments out backIndicatorText; it remains commented. Earlier enabled-count
captures therefore establish framework behavior, not the current example source.
Protected Counter/sample/Xcode/signing and concurrent image work were not edited.

## Matched inspected visuals

The evidence/paragraph-integration ledger records exact original filenames,
logical widths, capture provenance and checksums. Before/after native-bar images
use 280 logical points and 1.6× RTL; the physical capture is 1320×2868 at 3×, with the
narrow native container centered inside the existing 440-point simulator. The
keyboard itself remains device-wide. The before image also has an extra owner
AppBar action later removed by the owner, so its entire width improvement cannot
be attributed solely to maxLines.
The additive [final ledger](evidence/paragraph-integration/FINAL_PROVENANCE.json)
records final source/build/test/capture provenance; the earlier ledger remains
byte-for-byte unchanged. All 353 retained records passed independent byte-count
and SHA-256 verification across the four scoped ledgers.

Matched iOS native-bar crops, before on the left and final on the right:

![280-point native header before and after](evidence/paragraph-integration/final-comparison/ios-280-header-before-after.png)

Matched Android light-header crops, before on the left and final on the right:

![Android theme foreground before and after](evidence/paragraph-integration/final-comparison/android-header-color-before-after.png)

Each panel is rendered at one raster pixel per logical point. Crop commands and
original source hashes are retained in the comparison record. The final iOS
280-point/1.6× RTL capture displays “Robi…” and “Online”; full accessibility text
remains “Robin Oak” and “Online”. Android uses an actual 280dp viewport at system
font scale 1.6 for the final color checks. These are actual Chat captures, not
framework-probe images.

The earlier [light composer comparison](evidence/continuation/comparison/composer-light.png)
and [dark composer comparison](evidence/continuation/comparison/composer-dark.png)
remain reused evidence for unchanged sizing: reference input approximately 27
points, owner-adjusted current input 30 on iOS/29 on Android; microphone/send
32×32, plus approximately 20, sticker 18 and separate 48×48 touch allocations.
Exact measurement provenance remains in [continuation validation](CONTINUATION_VALIDATION.md).

The line-cap implementation retains both rows; in its initial tightest-width
capture Robin clips and Online remains visible. The final example explicitly
requests ellipsis on both labels rather than accepting abrupt clipping. It does
not promise the complete visual name at that extreme. Native
Back and phone stay separate. Normal light/dark bubbles, quote hierarchy, double
ticks and compact composer remain. RTL puts the quote accent rail at directional
start and preserves native bidi ordering; an English sentence in an RTL base
paragraph can place punctuation differently from its LTR rendering.

Actual all-mode Text fixture images are kept with the reusable framework evidence,
not relabeled Chat screenshots. Clip/fade/ellipsis/visible are visibly distinct,
rich font/color runs survive layout, clearing restores clipping, and restoring
options retains the same paragraph owner. The iOS intrusive glyph-inspection run
is excluded: that intrusive run contained black capture artifacts, and does not
establish a production paint defect. The original full-resolution capture contains all quote lines;
no speculative production paint workaround was added.

## Fresh versus reused validation

Fresh:

- 119 focused Dart text/projection/wire tests and 611 layout/cache/FFI/menu/Chat tests
pass. Focused analysis has no errors/warnings and three pre-existing informational
lints. Formatting and human readability review completed.
- 8 iOS paragraph/options/host tests, 1 additional RTL line-bound diagnostic and 11
Android paragraph/line-limit tests pass. 3 independent pinned Flutter tests pass.
Native tests and Flutter semantics are separate from actual rendering acceptance.
- The actual iOS 320/280 native-bar driver passes draft retention across theme/scale/
RTL changes, real key taps, mixed-script input, send-once and open keyboard after
send. The normal Chat build and rendered captures are inspected. The original
recording and extracted frames are retained; no held reversal is claimed from it.
- Actual Android 280dp acceptance passes empty/typed/multiline, 1.6× RTL, light/dark,
camera-space restore, native taps/send/editing, disjoint 48dp target allocations and
reader anchoring. Archive note 3 stays [222,469]–[753,640] through incoming/pagination.
The fallback 720×1280 recording is motion evidence; full 840×2856 screenshots, not
that recording, establish logical-scale appearance.
- The approved menu fallback has 12 native tests and 158 overlapping Dart tests;
a public UIKit probe on iOS27 checks native presentation/selection/cancellation
ordering. These do not validate iOS16–17.3 execution.
- After the final example-only ellipsis/foreground correction, 30 focused tests
pass, final focused analysis reports no issues, and both managed builds pass.
The final iOS header-only application check passes at 320/280 points in light and
1.6× RTL/dark. The final Android appearance/menu-return check passes at 280dp,
system font scale 1.6, in light/dark. All final captures above were inspected.

Two attempts to repeat the full iOS typing driver after the example-only change
failed before typing: XCTest reported the keyboard's G key below the visible
screen and failed to scroll it into view. The captured screen has an input cursor
but no visible keyboard. The cause is not established; these are failed checks,
not acceptance. Final header-only checks establish rendering only. Earlier passing
actual typing/send/theme checks use the same framework implementation before the
example-only ellipsis/foreground declarations and are reused for that boundary.
No synthetic input, timing workaround or production focus change was added.

Reused unchanged-path evidence:

- The exact oldest/top overscroll fix and owner-held reversal: three down/up held
sequences, retained editor/draft/selection, 164 paired synchronous live-offset
restorations; UIKit bounce remains authoritative. The paragraph/menu work changes
no keyboard/scroll/focus owner. See[oldest-boundary acceptance](OLDEST_BOUNDARY_SNAP.md).
- Newest/history keyboard opening, full dismissal/reopening, prior owner-held
cancellation and genuine iOS marked Chinese composition. Fresh endpoint checks
are not substituted for held cancellation.
- Reader correction: the original 58-point result was at the newest end; a real
49-point history jump/duplicate-date defect came from LazyViewport's extent-clamp
early return skipping keyed reconciliation. That correction preserves 251.33 on
actual iOS through incoming/prepend/theme. Fresh Android anchor above supplements,
rather than renames, that evidence.
- Modern Back count/history: original-size 16.33×23 symbol, native 44×44 target,
retained count updates/clearing, Local chat lab history and native interaction.
Count is decorative and VoiceOver does not announce it. Current owner source
comments it out; the captured enabled-count build remains historical acceptance.

## Remaining concrete acceptance limits

| Item | Implemented status / remaining prerequisite |
| --- | --- |
| iOS18.x/iPhoneXS smaller Back arrow | Unresolved on the reported runtime. Installed26.4/27.0/27.1 cannot establish18.x behavior. Need an approved available matching target; no phone/runtime/device operation performed. |
| iOS16–17.3 native action sheet | Approved and implemented, but not runtime-accepted. Need an approved available target to exercise actual presentation, updates, dismissal/retirement, narrow/RTL/larger text and themes. |
| 280-point header at 1.6× RTL | Both rows remain visible and full AX labels are retained; the final example explicitly requests native ellipsis. No leading-slot/overflow/header replacement. Native finite title space is not a promise to display an unbounded name. |
| Full Text/Text.rich baseline | Complete audit delivered; approved surface implemented. Named deferred locale, typography/strut/height, additional attributed styles and accessibility work remain; selection and arbitrary Paint/WidgetSpan require their own native contracts. Do not call the entire Flutter surface complete. |
| Spoken VoiceOver/TalkBack | Native node/full-label checks pass; spoken user acceptance remains unverified. |
| Android gesture / marked IME boundary | Existing Android drag dismissal hides immediately; continuous UIKit-style held reversal is not claimed. Keyboard hide/reopen and native tap/typing pass. Genuine Android marked IME is not established by adb text input. |
| Final iOS full typing-driver repetition | Two attempts fail at offscreen keyboard-key targeting. Final header rendering passes separately; earlier actual typing/composition checks are reused. A fresh successful repetition requires a working visible native keyboard/input driver. |
| Global repository health | Earlier broad native failures remain separately recorded; no whole-repository green claim. Concurrent image assertions are not attributed to this task. N1 stays pending/unimplemented. |

Original artwork, fictional conversation and the local sample avatar remain
intentional substitutions. Native font metrics and native ellipsis placement
are explicit differences. There is no silent design substitution, fixed keyboard
height, guessed animation, scroll replay or eager message-list replacement.

[Exact changed-file inventory](TEXT_AND_MENU_FILES_2026-11-08.txt) separates this
continuation from earlier/protected/concurrent changes. Framework ownership/API
fidelity details are in the linked framework reports and ADR-0012/ADR-0047.
