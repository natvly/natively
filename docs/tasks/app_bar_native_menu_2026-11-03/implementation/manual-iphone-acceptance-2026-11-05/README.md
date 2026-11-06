# Supplemental iPhone acceptance — in progress

This supplements the sealed candidate; it does not replace historical reports or patches.
No full menu acceptance or production correction is claimed. Phase 15 remains open;
N1 remains pending and unimplemented.

## Build and provenance

- Separate application/lib/manual_acceptance.dart derives from the existing navigation
  fixture. prepare.rb followed by dart format reproduces fixture-only slot switching
  and callback-generation logging; no production behavior was changed.
- framework-source-verification.json verifies 202 runtime Dart/UIKit source files
  against the sealed candidate. Input hashes: fixture-input-checksums.txt.
  Signed output hashes: signed-build-files.json.
- Offline dependency resolution, fixture formatting/analysis and normal physical release
  build passed: pub-get.log, format.log, analyze.log, build-unsigned-release.log.
  Existing local signing assets were reused, without Xcode project configuration changes.
  Signature verification, approved installation/launch and initial Dart mount passed.
  These are not proof of VoiceOver behavior.
- The first signing inspection's zero matches were a helper parsing failure (profile
  Data could not convert to JSON). Corrected XML parsing found existing valid matches.
- Actual phone: iPhone XS, iOS 18.7.11 (22H384). Owner performs all phone gestures.

## Coverage matrix

| Check | Status |
| --- | --- |
| AppBar leading icon opening / selection / dismissal | Owner speech report plus callbacks; see owner-observations.md |
| Leading trigger name, role and enabled announcement | Not yet recorded |
| Focus after selection | Leading: Arm opening push. Body avatar: Swap AppBar icon and avatar. Native comparison pending |
| AppBar actions avatar / duplicate decorative focus stops | Failed: native trace confirms search entry removes trailing groups on iOS18; correction pending |
| Body icon and live avatar | Body avatar discovery/open/one current selection/dismissal confirmed; body icon pending |
| Swapped AppBar leading avatar / actions icon | Leading avatar announced as button, but activation opens nothing; failed, diagnosis in progress |
| Checked announcement / toggle persistence | Body avatar: owner reports selected after activation; log shows close/reopen. Reverse toggle untested |
| Disabled row announcement / no activation | Body-avatar menu: dimmed button announced; owner double-tap has no action |
| Submenu entry / return / selection | Expand/collapse hints and nested selection/dismissal confirmed; explicit collapse/return pending |
| Dismiss without selection / reopen / focus | Pending |
| Callback replacement / single delivery | Generation 0 matches for two separate selections; replacement pending |
| Whole-trigger disabled announcement / no opening | Pending |
| Original settings / restoration | Not yet confirmed |
| Hardware keyboard / Full Keyboard Access | Outstanding; owner chose VoiceOver-only continuation |
| Five eligible cross-page overlaps | Reused completed evidence; not repeated |
| Android keyboard comparisons | Reused accepted evidence; not rerun |
| Other iOS versions / availability boundary | Unchanged; this phone does not verify all runtimes |

Historical provenance:
docs/tasks/app_bar_native_menu_2026-11-03/implementation/remaining-acceptance-2026-11-05/eligible-overlap-keyboard.md.
Candidate validation: ../dependency-validation-20261105/collection-completion/README.md.

## Scope and verdict

Raw device/app inventories, profile identifiers, entitlements, signed apps and build
outputs remain external/private and are excluded from proposed compact commit evidence.
Counter, sample, production framework, owner Xcode/signing changes and concurrent work
are untouched. Sealed candidate patches/manifest/archive remain unchanged.
VoiceOver is in progress; hardware keyboard and other recorded limitations remain open.
No full acceptance is claimed. New physical VoiceOver failures in AppBar discovery and swapped-avatar opening remain unresolved; current acceptance cannot be declared complete or ready on this evidence. Prior sealed validation remains historical evidence.

## Diagnostic continuation

App-only build 2 was installed; its SDK remains byte-identical to the sealed candidate.
See diagnostic-preparation-notes.md, diagnostics-fixture-input-checksums.txt,
diagnostics-framework-source-verification.json and signed-diagnostics-build-files.json.
The matched detached UIKit property probe plus actual Page A snapshot confirm the
missing-actions cause: rightBarButtonItems does not project trailingItemGroups; search
assignment discards the groups. No production fix yet. Leading-avatar opening failed again in the instrumented repeat; the registered
selector and retained identity do not establish action delivery. Further passive
activation-point/hit-test observations are prepared separately. VoiceOver settings are only
observed by the app (running=true); original settings and FKA remain unconfirmed.

## Diagnostic build 3 — current installed fixture

application-activation-diagnostics/ and signed-activation-diagnostics/ preserve
earlier builds. activation-framework-source-verification.json confirms all 202
runtime source files match sealed snapshot
2c108f27c461edc5f317121ac51244bc0e68074bb19bbd40b0442fb3422cf051.
Only the fixture initial slot and passive application observer differ. No framework
presenter, event handler, accessibility activation or focus behavior was changed.
Build, offline resolution, format, analysis, signature, approved install and launch
passed; see activation-*.log and signed-activation-diagnostics-build-files.json.
Initial leading avatar now opens with owner VoiceOver input, native action delivery,
current Dart callback and open observation. Retained icon-to-avatar update remains
failed and unresolved. The initial pass does not replace the failed retained case.
Fresh evidence also shows earlier failed build-2 attempts reached Dart, without
observed opening; see owner-observations.md for exact timestamps and attribution.

## Corrected supplemental build 4 — supersedes diagnostic status above

The historical diagnostic entries above are preserved. Both confirmed causes now
have bounded corrections in retained-correction/, not in the sealed candidate or
real checkout. See retained-correction/README.md for the four-file patch, source
identity, failing-before evidence, fresh tests, excluded harness failures and
current limitations.

- Search entry now preserves the AppBar's existing grouped actions.
- Removing avatar content now preserves/rebinds its compatible configured button.
- Fresh fixed-target iOS26.4 tests: 60 pass. Normal simulator and device builds pass.
- Public XCTest application flow: eight current selections, opening/closing and
  both AppBar slot transitions, callback replacement, whole-trigger disabling.
- Corrected app installed/launched on the authorized XS; focused VoiceOver retest
  for actions-avatar discovery/open/select and retained leading-avatar opening
  is pending. No pass inferred from the app-only attachment snapshot.
- Virtual corrected overlay identity:
  622332fc09130bdf482319f86a1a22dd3d8df81a20e348d024a758a4a8b74040.
  The immutable parent snapshot and all 4912 files were reverified unchanged.

The coverage table above records the historical physical observations; it does
not imply that a later simulator correction passed physical VoiceOver. Hardware
keyboard, untested accessibility combinations and settings restoration remain
open. The sealed candidate does not include these corrections. N1 remains pending
and unimplemented; Phase 15 remains open. No staging, commit or push.

## Corrected physical retest — owner-reported pass

The owner answered “Everything worked fine” for the two corrected failure
sequences. Actions-avatar discovery/open/select and retained leading-avatar
open/select are now owner-reported passes. The app log corroborates both
openings and leading current selections; it does not independently corroborate
an actions-selection callback. Exact spoken focus remains unrecorded.
See retained-correction/corrected-xs-owner-retest-result.json and
owner-observations.md. Other keyboard/VoiceOver gaps and Phase15 remain open.

## Additional physical VoiceOver pass

Owner reports “It works fine” for body-icon menu selection/dismissal and disabled
whole-trigger non-opening. One current body selection is corroborated; exact
disabled speech and re-enabling are not recorded. See
retained-correction/corrected-xs-body-disabled-result.json. Explicit submenu
return, non-selection dismissal/reopen, remaining traversal/focus/settings and
hardware keyboard coverage remain open.

## Explicit submenu return closed

Owner confirms expand/collapse returns to the parent menu and restores More's
expand announcement. See retained-correction/corrected-xs-submenu-return-result.json.
No-selection dismissal/reopening remains the next separate check.

## Non-selection dismissal and reopening closed

Owner confirms the scrub-dismiss/reopen batch. Controller log confirms close and
fresh body-avatar opening with no selection callback in between; enabled state
was restored. Exact focus speech remains unrecorded. See
retained-correction/corrected-xs-dismiss-reopen-result.json.

## Reverse checked toggle closed

Owner confirms selected state changes in both directions and returns to its
original announcement. Evidence is owner-performed VoiceOver, not a logged
checkbox boolean. See retained-correction/corrected-xs-check-both-directions-result.json.

## Body-avatar single focus stop confirmed

Owner explicitly confirms the next swipe from A top body avatar goes to another
control. No separate decorative-text focus stop. This is body-specific; AppBar
decorative traversal and native focus-restoration comparison remain unverified.
The current consolidated result is current-voiceover-matrix.md.
