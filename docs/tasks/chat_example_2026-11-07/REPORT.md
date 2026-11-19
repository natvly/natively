# Standalone chat: current corrections and validation

Application: `examples/chat/`, identifier `dev.natively.example.chat` on both
platforms. This report supersedes the earlier current report. The archived
`PRE_CORRECTION_REPORT.md` describes an earlier screen and must not be read as
current acceptance. No complete reference-design acceptance is claimed; remaining differences are identified below and in
[FRAMEWORK_GAPS.md](FRAMEWORK_GAPS.md).

## Current acceptance checklist

The message timestamp and delivery indicator still use an interim private
layout node in `message_paragraph.dart`. It reads the framework's paragraph
geometry directly. The owner feedback calls for application composition through
the public widget surface. Remove this private layout and Chat's layout-package
dependency when the approved plain `Text` trailing child passes native fitting,
retained identity and accessibility checks. [Design and measurement status](INLINE_WIDGET_COMPOSITION_PROPOSAL.md#terminal-placement)

The owner paused `Text(trailing:)` before implementation. The mounted
reservation-overlay comparison identified same-layout size dependencies and
baseline and wrapped-spacing differences. The current app continues its
existing inline and wrapped placement while both public designs are reviewed.
[Owner comparison](INLINE_WIDGET_COMPOSITION_PROPOSAL.md#owner-review--empty-inline-reservation-and-bottom-end-overlay)

[Original Chat and navigation acceptance](REMAINING_WORK.md) records the current
status, exact fresh evidence, reused results and open device checks.

## Historical consolidated result — 8 November

[Text and menu integration acceptance](TEXT_AND_MENU_ACCEPTANCE.md) is the latest
continuation report, with the complete API audit, exact scoped file inventory,
actual before/after captures and fresh versus reused validation. It supersedes
older current-status statements below about unavailable native-bar fitting and
full-page menu substitution; their historical evidence/checksums remain unchanged.
The original goal remains open for iOS18 Back-arrow and iOS16–17.3 fallback runtime
acceptance, spoken accessibility and the specifically identified remaining checks.
N1 remains pending.

## Latest continuation — historical before Text/menu completion

**8 November continuation: full Chat acceptance remains open.** The owner has
confirmed that IMG_4147/IMG_4148 were captured on an iPhone XS running iOS 18.x.
The installed simulators run 26.4/27.0/27.1; none establishes iOS 18 behavior.
The modern-runtime correction below must not be read as verification or resolution
of the reported older-runtime defect. No physical-device operation is authorized.
The exact oldest/top-boundary gesture is now reproduced and traced: a viewport
frame assignment resets native negative overscroll to zero during the drag. No
Dart scroll command causes that reset. A separate native live-position probe
avoids it; the [active-resize correction decision](../native_scroll_viewport_anchoring_2026-11-07/ACTIVE_OVERSCROLL_DECISION.md)
is approved and implemented. Nine focused native regressions pass; rebuilt Chat
short/long full-dismissal and reopening checks pass. The owner-held oldest/top
reversal now passes inspected actual recording/trace acceptance. Fresh separate
history/newest drivers pass; the nine-test native matrix also covers exact
viewport-sized content. [Actual Chat before evidence](OLDEST_BOUNDARY_SNAP.md)
is explicitly separate from that probe. The approved public MenuAnchor query is
implemented, removing ChatOptions' internal traversal and numeric checks; 118
combined focused regressions pass. See the [consolidated continuation result](CONTINUATION_2026-11-08.md)
and [exact changed-file inventory](CONTINUATION_FILES_2026-11-08.txt).

Fresh application after evidence includes short/light and loaded-history/dark
multiline sequences: repeated exact oldest/top-boundary dismissal/reopening and
ordinary closed-keyboard bounce. The inspected native writer pairs now preserve
the immediately current overscroll through each synchronous resize. Android
native menu, hide/reopen, retained draft/theme, send and immediate further typing
were also exercised and inspected. [Actual before/after motion and provenance](OLDEST_BOUNDARY_SNAP.md)
separate these checks from the independent native probes. The final owner-held
reversal records three down/up sequences with retained editor/draft/selection/focus;
all 164 resize clamps are paired with live-position restoration. After release UIKit
settles the bounce, with keyboard still open. Fresh history/newest drivers retain
y=164/gap 19 through opening/reopening. Their recordings and dense sheets were
inspected. [Final motion evidence](evidence/oldest-boundary-reversal/PROVENANCE.json)
records extraction, source hashes and fresh/reused scopes. The original foreground
apps are restored; iOS 18 and the remaining original-goal prerequisites are still open.

**Modern-runtime Back-count arrow parity is verified in the captured build.**
The current owner-edited source comments out the count; that latest edit is
preserved and must not be confused with the earlier captured count-enabled build.
The old raster omitted UIKit’s ordinary semibold/large symbol configuration. The
existing item owner now preserves the natural native arrow: independent UIKit and
corrected arrow-only both measure 16.33×23 points on the tested runtime. Counts
3/4/12 retain the native 44×44 target. Previous-page history stays Local chat lab.
No custom Back, forced frame, clipping or global default change is used.

Fresh 58 Dart and 10 iOS native tests pass; analysis is clean. The actual retained
fixture passes 38.194 seconds; final normal Chat navigation passes 75.219 seconds,
including light/dark, larger text, RTL, native history, count-side taps and
interactive Back cancellation/completion. Matched before/after and ordinary native
images, recordings, fresh keyboard/Android checks, reused motion evidence and
limits are consolidated in [Back integration validation](BACK_INDICATOR_VALIDATION.md).


**The viewport correction now has matched actual before/after and held-reversal evidence.**
With the same 1062-point conversation, 440-point width and starting physical offset
57, reopening changes the viewport 869→556. Before, the retained message moved
525.33→212.33 (−313); after, it stays at 525.33. The native reverse resize owner now
preserves idle history physical position while logical zero follows the end and
active gestures retain ownership. A second false producer in LazyViewport emitted
−2.842e−14 corrections for unchanged fractional extents; its existing geometric
tolerance now prevents those commands. No timer, replay or keyboard animator was
introduced. [Fresh integrated motion validation](VIEWPORT_ANCHORING_VALIDATION.md)
and [framework implementation](../native_scroll_viewport_anchoring_2026-11-07/IMPLEMENTATION.md)
record exact source/evidence and the intentional Flutter deviation.

Fresh validation: five iOS native tests, five Android native tests and 50 focused
Dart tests pass; focused analysis is clean. Actual iOS combined/newest/history,
matched replay and owner-held reversal recordings were inspected. Android native
keyboard hide/reopen, multiline, themes, incoming and immediate post-send typing
were exercised and inspected. Three native fixtures were subsequently refreshed
for the approved geometry/content owners and pass. The fresh broader run remains
not green: 105 tests, one skip, three assertions across two tests. An isolated
unchanged-HEAD baseline also fails the circular-progress registry and button-event
assertions. The current additional image assertion is concurrent work absent from
HEAD, not established as pre-existing. Baseline diagnostics collection timed out
after the two tests finished. [Exact fixture changes and remaining failures](../interactive_keyboard_geometry_2026-11-07/INTEGRATION_FIXTURE_VALIDATION.md)
are recorded separately. Full repository readiness and full reference parity are withheld.

The [single remaining-work checklist](REMAINING_WORK.md) preserves the complete
Chat goal. Approved reusable sizing, suffix, bubble, trailing-text, title-placement
and keyboard corrections are implemented. This is not full reference parity.

ContactHeader remains AppBar.title with centerTitle:false in shared application
code. The approved public UIKit browser-style mapping places that title region
beside native Back. True/null clear back to native navigator style. Fresh actual
iOS light/dark, 1.6× text, RTL, native Back completion and interactive Back cancellation
checks pass; exact scope and hashes are in the [title ledger](../app_bar_title_placement_2026-11-07/evidence/integrated-title/PROVENANCE.json).
No leading-slot workaround, leadingOverflow, custom Back or overlay is used.
The hosted-subtree stale preferred-size defect is corrected in its existing owner.

Stretchable native bubble artwork supplies tails with a 38×32 cap minimum. Native
final-line metrics place timestamps/ticks inline. The local text-scale mismatch
(root measurement versus local paint) is corrected; narrow-body/1.6× captures on
both platforms show the integrated result. These tests are not evidence of a
280-unit native navigation-bar allocation.

The approved synchronous acknowledged-focus boundary fixes the remaining
commit-initiated keyboard jump. Configuration is acknowledged, the engine becomes
idle, deferred observations are delivered, then the original current focus effect
runs once through the existing consumer. No microtask candidate, timer, retry,
second queue/transport or native interaction replay is used. Final relevant tests:
181 pass, focused analysis clean. Earlier broader 206-test validation overlaps.
Fresh actual newest/history runs pass commit dismissal/reopening and continued
typing; the 72.904-second integrated run passes opening, full interactive hide,
reopening and reader checks. Each iOS trace retains one editor address and 2-point
presentation gaps. Android passes native key-driven dismissal/reopening, multiline
and theme retention. Normal builds on both platforms were reinstalled afterward.
[Full validation and inspected recordings](ACKNOWLEDGED_FOCUS_VALIDATION.md).

The original 58-point movement was exactly end-following. A separate real +49-point
older-reader jump and duplicate date arose from LazyViewport's extent-clamp early
return dropping keyed reconciliation. That existing owner is corrected. Fresh iOS
integrated acceptance retains the 251.33 anchor through incoming/prepend/theme;
Android retains [102,516]–[879,696] in the recorded reader run.
[Reader evidence and historical explanation](READER_POSITION.md).

Fresh final normal-build narrow acceptance passes on both platforms: iOS 280-unit
body/1.6×/RTL multiline/send and Android 280-unit/1.6× light/dark keyboard/draft
checks. [Exact fresh evidence](evidence/remaining/final-narrow/PROVENANCE.json).
The owner-performed newest-message held keyboard reversal is now inspected: four
clear cancellations retain editor identity, draft, selection and focus, with
2-point composer/viewport presentation gaps.
[Actual gesture recording and trace](MANUAL_KEYBOARD_ACCEPTANCE.md).

The fresh owner-held history reversal retains one editor, draft and selection;
keyboard and viewport edges remain two points from the editor while the native
finger gesture legitimately scrolls messages. It is not an idle-anchor test.
Earlier newest-end held cancellation evidence is reused only within unchanged
editor/composer scope; Android held reversal is not freshly established.

Visible Back count is no longer approval-blocked. The separately approved optional
Natively iOS extension is implemented, retained updates and clearing pass, and
actual Chat preserves the contact title during final navigation cancellation.
The count is decorative: native accessibility announces Back, not the number,
as explicitly accepted. Native press/hold expansion also occurs in the reference.
Earlier failed probes remain historical evidence, not the final application result.

Older-runtime motion, real composing IME, spoken accessibility, full bidirectional
text conformance, extreme actual native-bar width and held Android reversal are
not claimed. No new framework approval is pending for implemented H/B/T/K/count
work. The active oldest/top-boundary resize decision is separate. The current
broader iOS run has two failing tests; the unchanged-HEAD comparison and additional
concurrent image assertion are distinguished above. Full
repository readiness and complete reference parity are withheld. N1 remains pending.
Fresh/reused evidence and exact prerequisites are in the single remaining checklist.

This focus continuation leaves the current owner/concurrent call configuration,
Counter/sample, Xcode/signing and unrelated image work untouched. N1 remains pending.
Earlier evidence is reused only within its recorded scope; historical hashes are
preserved. [Framework responsibility links](FRAMEWORK_WORK.md).

## Message preparation correction

Owning module: the example's existing conversation repository and ChatController.
`MessageList.build` formerly copied/reversed the message history into message/date
records and then traversed those records to build the key-index map. Lazy widget
construction did not remove either data pass.

The repository mutates its private list **in place**; `messages` returns a new
immutable snapshot on every read. ChatMessage fields are immutable, and delivery
changes replace a message with the same ID. Consequently neither list identity
nor length is a correct cache invalidator.

The existing repository now exposes `messageRevision`, incremented after a
successful message mutation. The existing ChatController retains one immutable
`MessageRows` value for the last observed revision. Rows and index lookup are
accumulated in one pass and frozen together. A widget rebuild reads only the
revision and retained value. There is no deep comparison, listener/service,
secondary state owner, timer or synchronization mechanism. Multiple changes before
a read prepare only the latest revision. A real change still costs O(history),
including snapshot creation and freezing; this correction removes repeated work
on unrelated updates rather than promising incremental updates for every edit.

`MessageList` receives that value. Its delegate remains lazy, reverse-scrolling,
variable-height and keyed. Message keys remain `ValueKey<String>(id)`; date keys
remain `ValueKey<(String, String)>(('day', oldestMessageId))`. The lookup callback
retains those types. A date header moves to the new oldest message when pagination
extends that day. Presentation colors, text scale and direction are resolved by
widgets, not stored in the projection.

### Observed rebuilds, not assumed rebuilds

Mounted instrumentation compares the MessageList child configuration before/after
each action, counts repository snapshot reads and checks projection identity.
The baseline was captured before the cache edit; the current run additionally
checks accessibility scaling.

| Action | MessageList rebuilt | Before snapshot reads / preparations | After snapshot reads / preparations |
| --- | --- | --- | --- |
| First character | No | 0 / 0 | 0 / 0 |
| Continued typing | No | 0 / 0 | 0 / 0 |
| Delete back to empty | No | 0 / 0 | 0 / 0 |
| Keyboard show | Yes | 1 / 1 | 0 / 0 |
| Keyboard hide | Yes | 1 / 1 | 0 / 0 |
| Theme | Yes | 1 / 1 | 0 / 0 |
| Unrelated parent update | Yes | 1 / 1 | 0 / 0 |
| Accessibility text scale | Yes | Not captured | 0 / 0 |
| Delivery change | Yes | 1 / 1 | 1 / 1 |
| Incoming message | Yes | 2 / 1 | 2 / 1 |
| Load older history | Yes | 1 / 1 | 1 / 1 |

The incoming action's second snapshot read comes from its existing message-count
notice, not a second projection. This is a mounted model trace, not an instrumented
native CPU profile. Native editing can update native controls without rebuilding
MessageList, as the typing rows demonstrate.

For 1,000 variable-height messages / 1,050 projected rows, initial widget construction
was 17 builds with 8 mounted message rows. Repeated draft, keyboard, theme, text-scale,
parent and scroll updates reused one preparation and one snapshot read. After an
in-place same-length delivery edit, preparation/read counts became two. The retained
message Element and its existing native IDs survived. Five scroll jumps and the
other operations produced 154 cumulative message builds, never 1,000 at once;
mounted rows stayed below 100. These numbers establish bounded construction and
preparation frequency, **not improved scrolling speed or frame rate**.

Tests also cover independently specified row/index results, immutable values,
same-day pagination, date-boundary insertion/removal, content/day/time/quote edits,
removal, reorder, empty history, unchanged/no-op actions and retained keys. Theme
and accessibility tests verify updated native text configuration while row data is
retained. Future repository mutation paths must advance the same revision contract.

## Double-check correction

Android again uses the native `Icons.done` / `Icons.done_all` paths at 14 logical
points. The earlier circled marks and two separately typeset check characters are
removed. iOS keeps a native SF checkmark for sent status and uses the same licensed
Material `done_all` glyph for delivered/read status as a transparent 14-point image.
Four 3× managed images cover muted/read colors in light/dark themes. Attribution,
the supplied CC BY 4.0 license and a reproducible CoreText rasterizer are included;
no dependency installation was needed because the licensed source font already
exists in the repository. Android was not changed to an iOS approximation.

The glyph correction is separate from the subsequently approved trailing-text
layout. Status now fits inline at the native final line, using the existing dedicated
metadata component. General inline native widget spans remain outside that contract.

## Visual comparison inventory

Primary sources inspected: `IMG_4480.PNG` (supplied implementation) and
`Screenshot 2026-11-07 at 10.34.47.png` (reference). Both are 1290 × 2796; the
reference is compared as approximately 430 × 932 logical points at 3×. Current
iOS is 440 × 956; Android is approximately 426.7 × 952 at density 3. Raw raster
pixels were not used as layout constants. Different message content/count and
scroll positions are not by themselves evidence of a scrolling defect.

| Visible area | Classification and current result |
| --- | --- |
| Avatar/name/status beside back | Shared title with centerTitle:false; approved iOS browser-style title-region placement and Android leading placement. No application platform slot switching. |
| Photo and ring | Intentional CC0 sunflower substitution, fictional Robin Oak. Local photo, circular crop and 40-point outer ring replace initials; dark green / light grey ring treatment is applied. |
| Back count | Approved Natively iOS indicator extension is implemented with 3 enabled, independently preserving Local chat lab in native history. Original native arrow size retained; count updates/clearing, tap/hold and interactive navigation inspected. Count is decorative, not announced, as accepted. |
| Call control | Approved explicit native icon composition remains reusable. Current owner/concurrent phone configuration and positioning are preserved; this continuation makes no call-icon edits. |
| Composer layout and plain controls | Explicit `.plain` controls with independent measured symbol sizes. Plus/input+sticker/camera/mic order preserved; camera's entire 48-point allocation is reclaimed for Send. No glass backgrounds. Directional native camera content padding adjusts its gap without moving its touch frame. |
| Input border/fill/height | 0.5 border, explicit theme fill, 16-point input; approximately 29-point Android / 30-point iOS initial paint inside a 48-point native touch allocation. The owner's latest height clarification increased vertical padding from 4 to 5 per side. Native multiline/larger-text fitting grows intentionally. Shared decoration includes the sticker while editor/accessory touch allocations remain disjoint. |
| Mic/Send | Solid native green circle, 32-point paint in a 48-point target on both platforms. Android resource insets no longer turn the explicit square paint into an oval. |
| Sticker | Both platforms now use the same licensed rounded, peeled-corner Phosphor sticker image, with approximately 18-point ink. Native button interaction remains. This is an example correction, not a platform limitation. |
| Bubble width/padding/colors | Natural widths, 40-point opposing gutter, 4/4/4/5 outer padding with body inset 8, 18-point corners, 6-point gaps. Sampled light D8FCD2 and dark 154D38 outgoing colors, white/232626 incoming. Body alignment is independent of bubble placement. |
| Bubble tails/corners | Approved native stretchable directional image decoration supplies tails/corners with natural fitting and cap minimum 38×32. No rotated/clipped surrogate pieces. |
| Time/delivery | 11-point time and compact double ticks, read blue versus muted delivered state; approved native final-line metrics fit metadata inline, moving to a new line when needed. |
| Reply preview | Rounded 14-point clipped quote, 4-point rail clipped with it, 15/12/10/12 padding, 14-point semibold author/14-point quote and distinct text tone. Contact/own quote colors differ. Complete fictional content retained. |
| Date separator | Small 12-point semibold pill, 3-point vertical inner padding and 10-point outer spacing. Dates correctly precede the oldest message in each day visually. |
| Wallpaper | Intentional original garden artwork, both source rasters unchanged. Shared 522.5-point tile/2.4 scale, top-left repeat, no stretching; light opacity .18, dark .28. Android physical/logical density conversion is now corrected and independently tested (G7). Both platforms use the same logical tile size. |
| Short history | Starts near the top and grows downward. Reverse scrolling and chronological visual display are retained; history is not padded to force short conversations to the bottom. |

The table deliberately distinguishes corrected example code, established mapping
gaps, candidates still requiring validation and intentional artwork/content.
The sticker and approved reusable composition are implemented. The screen retains the other mapping
differences explicitly listed here; no complete reference parity is claimed.

## Functional behavior retained

One composer State owns one TextEditingController and FocusNode. Trimmed nonempty
text selects Send and removes Camera, including its full 48-point slot; whitespace
uses the empty state and is ineligible to send. Successful synchronous controller
send clears once; queued duplicate activation sees an empty draft. No debounce,
refocus, controller replacement, replayed keyboard or per-keystroke list scrolling
was added. Native editing, multiline growth, draft/selection retention, menus,
image loading, navigation and lifecycle ownership remain.

The list remains ListView.builder, not an eager scroll view. Earlier task work in
`lazy_viewport.dart` retains measured keyed extents and uses the existing relative
scroll-correction path for keyed edits; it is separate from this example-only
preparation correction. Model regressions and a fresh iOS native check with an established scrollable-history
precondition pass. The earlier 58-point movement is now conclusively identified as
end-following, using the recovered content/viewport frames (G8); no scroll-offset
workaround was added. Fresh prepend/incoming checks cover actual older readers on
both platforms. Keyboard opening, full interactive hide and reopening now pass actual integrated
checks; owner-performed held cancellation/reversal at newest and history positions also
passes inspected actual recording/trace checks (G6).

## Verification and evidence

Current bounded sizing, native suffix composition and visual correction evidence
is consolidated in [native control sizing validation](../native_control_sizing_2026-11-07/VALIDATION.md).
That record separates fresh native/app checks from reused evidence and unverified
motion/accessibility. The following projection-era record retains its original
provenance:

- Dart format and visual source review; focused analysis: no issues.
- 30 chat/projection/identity/boundary/constraint tests passed.
- 33 existing lazy-list, geometry, hot-reload-position, reverse-overlap and mutation
  tests passed. No new public semantics or framework API was admitted by caching.
- Managed Android debug APK build and explicit existing-destination iOS simulator
  build passed. [Packaging hashes](evidence/preparation/asset-packaging.json) match
  source/APK/.app for both wallpapers, avatar and all icon/license/attribution files.
- Current screenshots are under `evidence/preparation/`, including both palettes,
  hidden/visible keyboard, draft transitions, rapid sends, multiline and 280-point
  /1.6× text cases. They are actual application captures, not unit-test renders.
- Native run details and final results are in [VALIDATION.md](VALIDATION.md).

Previously executed checks are explicitly reused only where noted in VALIDATION.
The reference recordings and current recordings were inspected, including the
owner-performed held keyboard-drag cancellation/reversal. Real CJK marked-text IME,
VoiceOver/TalkBack, native pointer instrumentation, older OS versions, reload,
physical devices and native large-history performance are not newly established.
Earlier narrow/large iOS captures clipped composer text. The correction now fits
against the same local text scale that configures the native font; fresh captures
show the larger text growing instead of being vertically clipped. The native
header now uses the approved title mapping; extreme native-bar widths and other
runtimes remain separate unverified acceptance boundaries (G7).

## Existing abstractions and ownership

Existing abstractions inspected:
- ConversationRepository/InMemoryConversation/ChatController and immutable ChatMessage.
- MessageList, existing keys/index callback, ListView builder/delegate and retained
  extent/anchor behavior; existing ScrollController.
- Native TextField/editing/focus, IconButton variants, IOSButtonStyle sizing,
  ButtonStyle, native Icon/adaptive Icon, Image.asset and managed directory assets.
- Theme/brightness, ChatColors, native text/rich text, quote/status components,
  AppBar title/leading/actions, composed-content hosting and MenuAnchor.

Reason a new abstraction is necessary:
- MessageRows is a small immutable presentation value, retaining both outputs that
  were previously local to build. The existing controller owns its lifetime.
- DeliveryIndicator isolates platform-specific display of one semantic status;
  MessageStatus remains the dedicated metadata widget. ChatCallIcon is a dedicated
  passive composition using existing Stack/Icon/button owners. Native text/density
  corrections extend existing owners; no service, transport or interaction owner
  was added.

Ownership analysis:
- Dart owns conversation data/revision, prepared row data and immutable widget
  configuration; existing composer State owns editing/focus controller references.
- Natively owns reconciliation, native identity, structural layout, native-backed
  lazy realization and canonical mutation publication.
- Native platform owns editing/composition/selection, keyboard, actual scroll
  gestures, menus, pressed feedback and navigation transitions.

Platform requirement being satisfied: none newly imposed by caching. Existing
native interaction must remain retained across unrelated configuration changes.
Why existing ownership is insufficient: it is sufficient; computation was in build
rather than retained by the existing data/application owner. No ownership boundary,
ABI, architecture, public compatibility contract or native hosting default changed
by caching. The separately approved sizing/suffix amendments, representation and
native ownership analysis are documented in the native sizing validation record.

Flutter API verified: existing admitted APIs inspected for caching; the subsequent
approved sizing/suffix audit is recorded in the native sizing report. Its nullable
TextField.tapTargetSize is explicitly a Natively extension.
Flutter baseline: pinned Flutter 3.47.2 / Dart 3.13.2.
Intentional deviations: fictional conversation, CC0 sample photo, original garden
wallpaper, native control treatment within admitted contracts and the visible
limitations documented above. A substitution is not a claim that an omitted
framework capability is complete.

## Scope and file inventory

[CHANGED_FILES.txt](CHANGED_FILES.txt) identifies the cumulative task-owned source,
asset, test and documentation files; retained evidence is listed separately.
The continuation adds the approved explicit call-icon admission, Android frame/text
fitting and decoration-density owner corrections, the retained narrow-width check,
focused regressions and evidence. See the inventory for exact task-owned paths.
Earlier standalone app and private lazy-list work remain local. Concurrent Image
framework files, Counter/sample, owner Xcode/signing and AGENTS changes were not
edited by this work. Counter's test/icon files and workspace state have concurrent
changes relative to the earlier protected snapshot; those changes were left in
place, not restored or attributed to this task. Only the existing approved
emulator-5554 and iOS 27 simulator were operated. No devices were created/cloned,
no physical device or other chat was used, and nothing was staged, committed or
pushed. Device appearance/settings restoration is recorded in VALIDATION.
