# Owner-performed VoiceOver observations — 2026-11-05

Device: iPhone XS, iOS 18.7.11 (22H384), live verified before installation.
Build: separate dev.natively.bodymenu app. See fixture-input-checksums.txt,
framework-source-verification.json, signed-build-files.json and build-unsigned-release.log.
Phone input is owner-performed. Agent phone operations were limited to approved
app installation/launch, device details and this app's log retrieval.

## First AppBar leading icon sequence

Owner said “I'm ready” after being asked to turn on VoiceOver. Exact original
VoiceOver and Full Keyboard Access settings are not yet confirmed; restoration pending.

Asked to find A leading icon and activate it, owner reported:
> A leading icon select button

Asked to double-tap that item, owner reported:
> After double tapping it just closes the menu and focuses on "Am opening push" which it says out loud

The fixture has an “Arm opening push” control. Preserve the owner's exact wording;
do not classify focus restoration as correct or defective without a matched reference.

xs-after-voiceover-leading-icon.log records two distinct leading-menu selections:
- 1793887176.783406: generation=0, callbackGeneration=0, count=1;
  close observation 1793887177.339916.
- Fresh open request 1793887190.938913, open observation 1793887190.997353;
  selection 1793887194.495379: generation=0, callbackGeneration=0, count=2;
  close observation 1793887195.049055.

Each recorded selection belongs to a separate opening, with no duplicate selection
within either opening. Earlier exploratory open/close cycles are not additional
owner-confirmed acceptance. Logs do not record speech/focus or accessibility settings.
Opening, selection and dismissal have owner testimony. Trigger spoken name/traits,
settings and focus-restoration classification remain incomplete.

## AppBar actions avatar discovery — unresolved

Owner reports:
> I only see "A top body avatar" button I don't see **“A action avatar”** on this screen

The built fixture declares A action avatar as the second AppBar action (after Push B),
and separately declares A top body avatar in body content. No actions-avatar discovery,
activation or duplicate-focus result is accepted yet. Need distinguish traversal,
layout/overflow placement and missing accessibility exposure before classifying a defect.

Owner's focused toolbar exploration:
> Search A button

Asked to swipe right once from Search A, owner reported:
> It says “Arm opening push, button”.

Thus the observed swipe order moves from the search entry into body content without
encountering A action avatar. This does not establish whether the action is visually
absent, in overflow or accessibility-only missing. No AppBar actions discovery pass.

Specific code boundary to verify: NativelyIosHost.swift builds trailingItemGroups for
custom-view toolbar content; NativelyAppBarSearch.applyPlacement then appends the search
entry by assigning rightBarButtonItems on older direct-presentation paths. Need a matched
public UIKit comparison of the two group/item properties before assigning root cause.
No production change or phone operation beyond app log retrieval has been made.

## Body avatar opening — owner-confirmed, selection pending

Owner reported after activation:
> It says “A top body avatar select, button”.

After a selection instruction, owner clarified:
> Yes it does open the menu and announce the selected item which is the first item "A top body avatar select"

xs-after-voiceover-body-avatar.log records callback A top body avatar open at
1793888221.945081 and open=true at 1793888222.039721. It contains no body-avatar
selection callback or subsequent close in that opening. Accept discovery, native
opening and first enabled row announcement; selection/dismissal are not yet proven.

The log also contains exploratory Arm/navigate inputs and a later Page A mount,
not requested acceptance steps. These are not counted as repeat overlap checks
or accepted navigation evidence. Preserve the raw log, without attributing inputs
not explicitly confirmed by the owner to any tested accessibility mode.

## Body avatar selection and dismissal — confirmed for this opening

Owner reported:
> The menu disappears and "Swap AppBar icon and avatar" is announced.

xs-after-voiceover-body-avatar-selection.log adds one selection at 1793888350.601043:
selected A top body avatar generation=0 callbackGeneration=0 count=1, followed by
open=false at 1793888351.150922. Page A had remounted at 1793887710.790325, so this
count=1 belongs to the current mount; it must not be combined with the earlier
leading selections' count=2 as one uninterrupted retained run. This opening shows
one current callback and dismissal, corroborated by owner observation. Focus lands
on a body control rather than the trigger; native focus comparison remains pending.

## Checked row announcement

Initial owner report while focusing the checkbox row:
> “A top body avatar checked” button

Instructions then caused confusion about which item was being toggled. Preserve
that ambiguity: “Done” was not proof of activation, and the label's word “checked”
was not itself a state announcement. After clarifying the exact checkbox row and
asking for its activation, owner reported:
> Its says selected "A top body avatar checked

Accept an actual selected-state announcement, separately from the unchanged label.
xs-after-voiceover-checked-item.log shows body-avatar opening at 1793888481.631346,
close at 1793888767.497778 and fresh opening at 1793888840.817128. This is consistent
with a toggle/dismiss/reopen sequence and owner testimony. The compact body fixture's
checkbox callback does not log its boolean, so the log alone does not prove checked
state; the owner's spoken-state observation is the relevant accessibility evidence.
No claim of toggling back off, other row states or all triggers follows from this.

## Disabled row — actual VoiceOver interaction

Owner reported on focusing Disabled export:
> Disabled export dimmed button

Asked to activate that row once, owner reported:
> It does nothing but announce "Disabled export dimmed button"

Accept disabled-state announcement and observed non-activation for this row in the
body-avatar menu. Do not infer that this also tests a disabled whole trigger.

## Submenu relationship and nested selection — owner-performed

Owner's focused More-row announcement:
> A top body avatar more button. Double tap to expand

After activation:
> A top body avatar more button. Double tap to collapse

After being asked to activate nested select (not nested navigate):
> The menu closes and it announces “A leading icon button”.

xs-after-voiceover-submenu-selection.log adds one current body-avatar selection at
1793889441.653709, generation=0, callbackGeneration=0, count=2, followed by close at
1793889442.203593. This is one additional callback since the previous top-level select.
The log shares the callback for top-level and nested select, so exact nested-row
attribution relies on the owner-performed checklist, not a distinct log action ID.
Accept expanded relationship hint, nested selection/current callback and dismissal.
Explicit collapse/return without selecting and focus-restoration classification are
still unverified. No claim that merely hearing “collapse” tests collapse activation.

## Swapped AppBar leading avatar — failed opening

After being asked to activate Swap AppBar icon and avatar and find the upper-left
trigger, owner reported:
> A leading avatar button

Asked to open its menu and select the first action, owner reported:
> Nothing opens

Record this as a failed physical VoiceOver opening check; do not ask for repeated
attempts without new diagnostic evidence. xs-after-voiceover-leading-avatar-failure.log
contains two subsequent `callback A leading icon open` entries at 1793889615.761705
and 1793889670.558603, without successful opening observations. The v1 fixture did
not log the swap or native focus/identity, so those callbacks cannot conclusively be
attributed to the reported avatar gesture. The owner-observed failure is real;
root cause and source/native attribution remain unresolved.

A separate Dart regression, retained-transition-diagnostic_test.dart, passes for a
compatible leading icon-to-avatar update: native ID retained, current callback used,
one current MenuActiveMutation queued. This does not replace physical UIKit input
or prove the complete fixture is correct. Earlier harness invocation and cleanup
failures are retained separately; corrected log is retained-transition-diagnostic-corrected.log.

Diagnostic build 2 is prepared in application-diagnostics/, preserving the v1 app
and sealed SDK sources. It observes public UIKit item/button configuration and
accessibility focus, plus records current Dart fixture slot state; no native
presentation, event dispatch or focus behavior is changed. See diagnostic-preparation-notes.md.

## Diagnostic build 2 — leading avatar opening failure confirmed

Owner's focused repeat:
> It doesn't open a menu

Fresh retrieval after that report is retained as
xs-diagnostics-leading-avatar-confirmed.log and
xs-diagnostics-leading-avatar-confirmed-intent.log. The native log still ends at
1793890986.011898: VoiceOver focus is NativelyConfiguredButton, A leading avatar.
The retained button is 0x14cf02300, enabled, attached, with the same frame as its
prior icon and five attached menu rows. Its host selector remains registered.
Dart logs the actual retained swap at 1793890976.187761 (state=1, enabled=true,
swapped=true, generation=0), but no subsequent avatar open callback or opening.
No event after the focus notification is present in this observer's log.

This corroborates the failed opening; it does NOT prove the precise failure is
native action generation, native dispatch validation or Dart delivery. Existing
observation does not cover each boundary. Do not ask the owner to repeat the same
unmodified test again. Public activation-point/hit-test and passive action-delivery
observations are prepared separately, without changing runtime behavior or input.

## Diagnostic build 3 — initial leading avatar opens

Owner's response to the single initial-avatar VoiceOver activation:
> Menu opens

Fresh app-only retrieval: xs-activation-open-confirmed.log and
xs-activation-open-confirmed-intent.log. Build 3 starts with swappedSlots=true;
this is initial avatar composition, not the failed retained icon-to-avatar update.
Phone remains iPhone XS / iOS 18.7.11 (22H384). App observes VoiceOver=true;
original settings and Full Keyboard Access remain unconfirmed.

Native trace: touch starts 1793891955.432060 and ends 1793891955.459478;
passive touch-up observer 1793891955.466486 and primary-action observer
1793891955.4672642 both identify A leading avatar, button 0x107741500.
Dart callback arrives at 1793891955.466857, followed by observed open=true
at 1793891955.542289. VoiceOver focuses A leading avatar select at
1793891956.1848679. Accept initial leading-avatar opening via actual owner input.
Selection, dismissal and the failed retained update are not established by this check.

The later retrieval also contains previously unavailable build-2 actions at
1793891735.516890, 1793891736.015865, 1793891737.867453 and
1793891738.322454: each logs callback A leading avatar open, with no matching
observed opening before the next mount. This supplements, rather than rewrites,
the earlier retrieval which ended before these events. It rules out a blanket
claim that every failed attempt stopped before Dart callback delivery. It does
not yet locate rejection between controller intent, mutation delivery and UIKit
presentation. The exact cause remains unresolved. No production fix is claimed.

## Supplemental correction prepared — focused physical retest pending

The failed discovery and retained opening checks now have separately reproduced
causes and corrected tests. See retained-correction/README.md. Historical failures
above remain valid; the initial-avatar pass does not replace the retained case.

The corrected normal application build (diagnostic version4) uses the two corrected
Swift owners and all other 200 runtime files unchanged. It starts in the ordinary
leading-icon/actions-avatar arrangement. Signature verification and owner-approved
XS install/launch passed. Corrected initial mount: 1793895079.283003.
The AppBar now actually contains A action avatar and Search A together; the avatar
is enabled, attached and its public activation point hits that configured button.
This is attachment evidence, not owner speech/input evidence.

Owner was asked for only these two correction-verification sequences:
1. Discover/open A action avatar; activate A action avatar select; report focus.
2. Swap AppBar icon and avatar; discover/open A leading avatar; activate
   A leading avatar select; report focus.

No response to this corrected-build batch has yet been accepted. Do not mark
either physical check passed until the owner's observation and available app log
are recorded. No previously completed unchanged check or navigation overlap was
requested again. Simulator input does pass both sequences, current callbacks and
disabled behavior; classify that evidence separately from physical VoiceOver.

## Corrected build4 physical retest — owner reports pass

Owner's exact response to the two focused corrected sequences:
> Everything worked fine

Accept actions-avatar discovery/open/selection and retained leading-avatar
opening/selection as owner-reported passes on the same XS/iOS18.7.11.
Exact speech/focus and decorative duplicate stops were not reported; do not
claim them. No unchanged checked/disabled-row sequence was requested again.

Fresh app-only retrieval:
retained-correction/corrected-xs-owner-retest-navigation-intent.log.
Latest mount remains 1793895079.283003. Leading avatar opens at
1793896393.161225; selection at 1793896398.871377 has matching generation0/
callbackGeneration0, count1, and closes at 1793896399.42158. A separate later
opening selects once at 1793896419.753607 (count2), then closes.
Actions avatar opens at 1793896464.784891 and closes at 1793896467.98681.
No actions-selection callback appears in this retrieval, so its selection is
owner-observed rather than independently corroborated callback delivery.
Do not interpret this evidence gap alone as a new implementation failure.

Unrequested Arm/push/pop inputs appear between these events. They are excluded
from this batch and from eligible-overlap acceptance; the five completed
overlap sequences remain reused. Settings/restoration remain unconfirmed.

## Body icon and whole-trigger disabled check — owner reports pass

Owner's exact response:
> It works fine

Accept requested body-icon opening/selection/dismissal and whole-trigger disabled
non-opening as owner-performed passes on corrected build4 / XS iOS18.7.11.
Exact disabled speech was not supplied; do not invent a dimmed announcement.
Fresh app-only retrieval is corrected-xs-body-disabled-navigation-intent.log.

Latest requested body opening is 1793898067.534572. Its current selection at
1793898073.181974 has generation0/callbackGeneration0, count5, and closes at
1793898073.739941. The log records enabled=false at 1793898114.059046, with no
subsequent opening/callback. The disabled attempt itself relies on owner testimony.
No re-enable is recorded yet; the next batch must begin by restoring enabled state.

Other earlier Arm/navigation input in the raw file is outside the requested batch
and is excluded. See retained-correction/corrected-xs-body-disabled-result.json.

## Explicit submenu collapse/parent return — passed by owner

Owner's exact response to the collapse/parent-menu/expand-hint question:
> It does and it works

Accept explicit More expand then collapse with the parent menu remaining open and
the expand hint restored. This closes the earlier explicit-collapse gap; merely
hearing the collapse hint was not previously counted as collapse activation.
No selection was requested. The native submenu transient state has no dedicated
Dart callback log, so this is actual owner VoiceOver evidence, not a simulated
or log-derived result. Same corrected build4, XS/iOS18.7.11.
The body menu opening also establishes that this trigger is enabled again.

## Non-selection dismissal and reopening — passed

Owner's exact response:
> It works

Accept requested two-finger-scrub dismissal and reopening of A top body avatar on
corrected build4 / XS iOS18.7.11. Exact focus speech was not supplied.
Fresh app-only log confirms enabled restored at 1793898279.676446; initial
body-avatar open at 1793898283.70556; close at 1793899703.158327; fresh callback
at 1793899727.309598 and open at 1793899727.343417. No selection callback occurs
in that interval. This corroborates non-selection dismissal and reopening; it
does not prove any specific focus destination or native-reference equivalence.
See retained-correction/corrected-xs-dismiss-reopen-result.json and compact log.

## Checked state in both directions — owner-confirmed

Owner's exact response to the two-toggle/original-announcement batch:
> Works

Accept selected-state announcement changing after the first activation/reopen,
then returning to its original state after the second activation/reopen.
Same corrected build4 / XS iOS18.7.11. This closes the reverse-toggle gap.
Exact spoken text was not quoted. The fixture does not log the checkbox boolean,
so this result is owner-observed accessibility state, not an independently
corroborated boolean callback trace. See
retained-correction/corrected-xs-check-both-directions-result.json.

## Actions icon after callback replacement — owner report, callback proof pending

Owner's exact response:
> Works

Requested sequence: dismiss, Swap AppBar icon and avatar, Replace callbacks,
open A action icon and activate A action icon select once. Accept the concise
answer as an owner-reported pass; preserve the narrower independent log result.

Fresh app-only retrieval confirms swapped=true at 1793900127.53857 and generation1
at 1793900136.078561. Action-icon callback arrives 1793900155.080495 and menu open
is observed 1793900155.111781. No selection or close entry follows in this retrieval.
Thus exactly-one replacement selection delivery remains unverified on this phone;
do not claim it passed from opening alone or classify a defect from this gap.
The requested clarification concerns the remaining selection, not a full rerun.
See retained-correction/corrected-xs-action-replacement-result.json.

## Actions icon / replacement callback — now corroborated

Owner's exact confirmation:
> It works

Fresh app-only retrieval now includes the actual selected opening:
callback A action icon at 1793900446.754389; open at 1793900446.779683;
one selected A action entry at 1793900454.299584 with generation1,
callbackGeneration1, count6; close at 1793900454.85819.
Accept current replacement callback delivered once in this opening, separately
from the earlier owner-only selection report. Earlier incomplete retrieval stays
preserved. A subsequent fresh opening is not another selection. Unrequested
intervening navigation is excluded and does not repeat/replace the five accepted
overlap sequences. Exact focus speech was not supplied.
See retained-correction/corrected-xs-action-confirmed-result.json and compact log.

## Body-avatar decorative traversal — explicitly confirmed

Owner's exact clarification:
> It announced A top body avatar” then when I swiped from left to right to moved to the next control.

Accept A top body avatar as one accessible button with the next forward swipe
moving to another control, without a separate stop on its decorative text.
The earlier “Yes it did” answer to a compound question was ambiguous and was not
counted. This explicit clarification closes the body-avatar decoration gap.
Do not extrapolate this observation to AppBar avatar traversal.
No repeated physical test was requested. Same corrected build4 / XS iOS18.7.11.
See retained-correction/corrected-xs-body-avatar-traversal-result.json.
