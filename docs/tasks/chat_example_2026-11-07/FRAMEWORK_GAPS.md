# Remaining chat design and native-behavior boundaries

These are current Natively mappings, not claims that UIKit or Android cannot
produce the reference. This report does not approve architecture, ABI or public
contracts. The owner approved bounded native control sizing and, separately,
shared suffix decoration with disjoint native allocations. Those corrections
are implemented; current evidence is linked below. Independent example corrections
were not blocked by the remaining gaps.

## G1 — iOS title placement and independent Back count/history

Chat supplies ContactHeader only through AppBar.title with centerTitle:false on
both platforms. The owner-approved amendment is implemented: public UIKit browser
style places the title region toward native Back; true/null restore navigator.
The former leading-slot solution and leadingOverflow remain rejected. Actual
light/dark/1.6×/RTL and native Back completion/cancellation runs are recorded in
[title placement](../app_bar_title_placement_2026-11-07/README.md). Native runtime
evidence covers iOS 27, not every deployment version or extreme native bar width.

Native Back remains separate. The approved IOSAppBarStyle.backIndicatorText is
implemented and enabled with 3 in the earlier accepted captured build. The latest
owner source edit currently comments the count out and is preserved. It decorates
the existing native indicator while
history retains the actual previous route title Local chat lab. Null restores the
ordinary appearance; empty text gives arrow-only. Native updates, clearing and
trait changes are covered. The first implementation's undersized arrow is fixed
by preserving UIKit's ordinary symbol configuration; independent native and final
arrow-only bounds both measure 16.33×23 on iOS 27. Counts 3/4/12 retain 44×44 touch
bounds; 128 naturally expands to about 48.67×44. No background is recreated/scaled.

The count is decorative and UIKit announces Back, not the number; this limitation
was explicitly accepted. Final actual Chat cancellation/completion, native history,
light/dark, larger text and RTL are inspected. The earlier failed probe's missing
title is retained as negative historical evidence, not claimed as current behavior.
[Framework correction](../app_bar_title_placement_2026-11-07/BACK_INDICATOR_IMPLEMENTATION.md)
and [actual Chat integration](BACK_INDICATOR_VALIDATION.md) record exact evidence.
Older-runtime/actual extreme native-bar fitting and spoken accessibility remain
unverified. They are acceptance limits, not claims of platform impossibility.

## G2 — explicit native call-icon composition: corrected

The owner separately approved explicitly sized and colored native Icon leaves
inside the existing composed button. ADR-0045 was amended before implementation.
`native_subtree_host.dart` now admits those leaves and still rejects unresolved
size/color inheritance. `IconButton` public documentation and SUPPORTED_SURFACE
record the boundary. No native type, transport, interaction owner or ABI changed.

The owner subsequently chose a single-phone icon. This continuation preserves
current owner/concurrent source and positioning without restoring an older icon
configuration; the fresh normal capture records the actual current composition.
The approved reusable explicit-icon composition remains available independently. Bold weight applies only to the
SF Symbol: the bundled Android Material font has only its regular face. Actual
menu/call-return checks, RTL/larger-text captures and retained leaf/button tests
are linked in CONTINUATION_VALIDATION.md.

Remaining bounded limitation: composed icons do not inherit the button's size,
foreground tint or projected-image disabled fade. Explicit values must be supplied;
the native button still owns enabled behavior, accessibility, feedback and menu.
The sticker uses the licensed rounded peeled-corner image within a native button.
The sticker remains inside the input. Call configuration is not altered by the
focus correction.

## G3 — compact paint and suffix composition: corrected

See [native control sizing](../native_control_sizing_2026-11-07/README.md) and
[fresh validation](../native_control_sizing_2026-11-07/VALIDATION.md).
Standalone explicit button sizes now fit visible content independently of the
native interaction allocation, including with IOSButtonStyle. Native background
insets preserve a 32-square paint area within a 48-square native button. Android
explicit insets replace, rather than add to, Material resource background insets.
Absent properties restore the existing defaults; AppBar geometry is unchanged.

The optional Natively extension TextField.tapTargetSize separates native fitting
from its touch allocation. A passive shared native decoration surrounds an editor
and suffix with disjoint allocations. The suffix remains inside the slim pill;
it does not enlarge the painted decoration to 48. The editor is retained through
updates/clearing. The withdrawn overlapping-hit-area proposal remains withdrawn.
No touch forwarding, synthetic gestures or recreated button backgrounds are used.

## G4 — bubble tails: implemented, combined acceptance remains

The approved [stretchable decoration](../stretchable_image_decoration_2026-11-07/README.md)
uses native stretchable image mapping and original directional Chat artwork. Natural
short/long/quoted bubbles retain native cap minimum 38×32. Normal-text actual iOS
light/dark/sent captures and fresh final narrow/larger-text captures on both
platforms were inspected. Comprehensive bidirectional-text and older-runtime
acceptance remain separate; arbitrary paths/clipping are not added.

## G5 — inline footer: implemented, local scale corrected

The approved [trailing text layout](../trailing_text_layout_2026-11-07/README.md)
uses native final-line metrics and retained read-only text display, with timestamps
and double ticks fitted to the final line. It does not admit general WidgetSpan.
The integrated root/local text-scale disagreement is corrected in the paragraph
owner with a failing-before/passing-after retained three-line regression. Rebuilt
narrow 280-unit, 1.6× Android light/dark captures and iOS checks are recorded in the
current consolidated report. Full combined acceptance remains open.

## G6 — native keyboard presentation: approved correction validated within scope

The approved [interactive geometry work](../interactive_keyboard_geometry_2026-11-07/INTEGRATED_FINDINGS.md)
traced model endpoint geometry arriving before native presentation. The approved
idle-only existing-frame handoff runs after environment callbacks return and lets
retained frames participate in UIKit's active transaction. No timer, keyboard
animator, presentation polling, retry or replay mechanism is implemented.

The separately approved synchronous acknowledged-focus correction moves only a
current ordinary focus effect after successful configuration acknowledgement,
idle and deferred observations. It fixes the historical commit-initiated jump.
Fresh actual newest/history dismissal/reopen checks and the 72.904-second combined
application run pass. Each iOS run retains one editor address; sampled presentation
gaps stay 2 points. Android native key dismissal/reopen and theme/draft retention
pass. [Current evidence](ACKNOWLEDGED_FOCUS_VALIDATION.md). No failed microtask,
new queue, timer, retry or replay is used. The owner-performed newest-message held
reversal/cancellation now passes inspected recording/trace checks with retained
editor, draft, selection and focus. Owner-performed older-history held reversal
also passes inspected actual recording/trace checks: 1,599 samples, retained
editor/draft/selection/focus and exact 2-point gaps. The list intentionally scrolls
with the gesture; arrival/prepend anchors are separately verified. [Manual actual-app evidence](MANUAL_KEYBOARD_ACCEPTANCE.md).
Independent native probes are not actual application acceptance. No additional
framework mechanism is inferred from the earlier automation limitation.

Fresh viewport follow-up is separately [validated](VIEWPORT_ANCHORING_VALIDATION.md):
matched 313-point idle displacement is removed, and a new owner-held history
reversal preserves editor/draft/selection and two-point edges while native finger
scrolling remains authoritative. Five native tests per platform and 50 Dart tests
pass. Android held reversal and fresh newest-end held cancellation remain distinct
unverified/reused scopes; broader iOS failures are explicitly recorded.

## G7 — wallpaper density corrected; native-bar fitting acceptance limits remain

### Wallpaper: corrected in the owning Android drawable

Both unchanged 1254-pixel artwork variants at scale 2.4 now produce 522.5 logical
unit tiles. The Android decoration destination previously divided source pixels by
asset scale but passed that value into a physical-pixel Canvas without device
density. At density 3 it painted 174.2 logical-unit tiles, three times too dense.
`NativelyBoxDecorationDrawable.kt::calculateImageDestRect` now converts to device
pixels once. iOS already uses points. No app-specific multiplier was introduced.

Independent BitmapDrawable/Canvas tests cover densities 1/2/3, repetition, fit and
alignment, with failing-before/passing-after XML retained. Actual cold light/dark
captures show the corrected scale. This bounded owner correction leaves the
concurrent Image widget/composition work untouched.

Minimal reproduction: 1254-square DecorationImage, scale 2.4, fit.none, repeat in a
430-logical-unit box on density-3 Android and 3× iOS. The distinctive tile now has
the same logical dimensions; different theme opacity remains intentional.

### Narrow/large editor text: corrected; header fitting boundaries remain

TextField fitting now receives the local MediaQuery text scale used by the native
editor. Real 280-unit body checks at 1.6× show native multiline growth with disjoint
editor/accessory allocations. Earlier captures labelled narrow while the width
wrapper was absent are not evidence of a 280-unit layout; fresh measured checks
replace that claim. The restored ConstrainedBox does not restore the owner's
removed SafeArea wrapper.

The compliant title mapping and retained measurement invalidation are implemented.
Actual 1.6× light/dark and RTL captures fit name/status on the approved viewport.
A narrow body does not prove a narrow native bar. Extreme native-bar width, older
runtime and broader accessibility acceptance remain unverified; earlier leading
probe clipping is not a limitation of the new mapping. No leadingOverflow, reduced
text scale or arbitrary bar-height fallback is authorized.

## G8 — reader anchor: genuine integrated defect corrected

[READER_POSITION.md](READER_POSITION.md) preserves the original 58-point trace and
its corrected end-following precondition. It separately records the genuine fresh
+49-point older-reader movement and duplicate date key, its LazyViewport clamp/
reconciliation root cause, failing-before/passing-after regression and actual rebuilt
iOS replay. Eighteen Chat identity and thirty list/overlap tests pass; the 75.574-second
iOS application sequence retains the 251.33 anchor through incoming/prepend/theme.
No compensation or N1 change was introduced. Final-correction Android validation
and remaining keyboard cancellation checks are reported separately, with no FPS claim.

A second, viewport-only reader issue is now corrected in existing native owners,
plus a fractional false correction in LazyViewport. Matched actual content1062 /
width440 / physical57 stays at row525.33 when viewport869 becomes556, replacing
the former −313 displacement. This is separate from the original 58-point end
movement and +49-point keyed/clamp defect. [Current validation](VIEWPORT_ANCHORING_VALIDATION.md).

## G9 — Android first-layout text clipping: corrected in frame commitment

Cold light captures reproducibly omitted the sprout emoji, final outgoing word and
mixed-direction final word while accessibility exposed the complete text. A theme
relayout made the missing text appear. Temporary native layout/draw observations
showed TextView recording its previous narrow wrapping before measurement at the
new committed allocation; a later measurement at unchanged bounds did not reliably
invalidate that display list.

`NativelyViewGroup.kt::setChildFrame` now performs native EXACTLY measurement at
the Dart-allocated width/height before calling layout. Dart still owns the frame;
Android owns native text wrapping/drawing. This is the normal Android
[measure-before-layout contract](https://developer.android.com/guide/topics/ui/how-android-draws),
not a new layout owner or text algorithm. No timer, forced extra line, arbitrary
height or app reflow loop was added. Independent TextView comparison across four
width changes fails before and passes after. Inspected actual before/after cold
captures retain complete final words and emoji after the correction.

Separately, StaticLayout intrinsic measurement now enables fallback-font line
spacing on API 28+, matching the native TextView setting. An independent Android
probe measured mixed Arabic height 38/76/114 before versus native 46/92/138 at
1×/2×/3×; enabled fallback spacing matches native while Latin is unchanged. This
corrects intrinsic height and is not substituted for the frame-ordering root cause.
Evidence, reproduction tests and actual captures are in CONTINUATION_VALIDATION.md.

## G10 — oldest/top-boundary active-resize snap: corrected and inspected

The exact owner-performed keyboard-open downward overscroll exposed UIKit's
incidental frame-setter clamp, not a Dart command or detached composer. The
approved correction belongs to the existing native scroll sizing owner; it
preserves the immediately current finger-owned position within that same setter
call. No offset survives the call, and release/bounce remain native.

Actual short/light and long/dark dismissal/reopening pass. The subsequent owner-held
oldest/top reversal is inspected: three down/up sequences, retained editor, draft,
selection and focus, with keyboard open after release. All 164 observed incidental
resize clamps have immediate same-call restoration. Fresh separate history/newest
checks retain screen anchor y=164 and editor-to-message gap 19 during idle opening.
Nine native tests pass, including exact viewport-sized content. These results do
not claim fresh held cancellation for every content length or Android's distinct
immediate-hide behavior. [Actual before/after and scope](OLDEST_BOUNDARY_SNAP.md)
links the recordings, source provenance and the responsibility-owned framework
contract. The older iOS 18 Back-arrow resource prerequisite remains open.
