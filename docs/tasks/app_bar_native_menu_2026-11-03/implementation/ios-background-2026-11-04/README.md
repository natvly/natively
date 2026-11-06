# MenuAnchor AppBar background correction — 4 November 2026

This is the focused follow-up to the owner's 09:30 recording and the existing
[outer-background correction](../../../stage_3_appbar_evidence/button_hosting_2026-10-25/outer-background-correction.md)
and [toolbar-context correction](../../../stage_3_appbar_evidence/button_hosting_2026-10-25/toolbar-context-followup.md).
It preserves the approved MenuAnchor migration and previous evidence. It does
not claim complete ADR-0047 or Phase15 acceptance.

## Cause and correction

The recording shows three distinct surfaces:

1. The purple BE disc is application-provided decorative avatar content.
2. The configured UIButton supplies its requested native glass and pressed feedback.
3. The enclosing toolbar capsule is redundant when that UIButton already owns glass.

MenuAnchor association routes an otherwise simple icon through the existing
configured-button host. The avatar uses that same UIButton inside the existing
NativelySubtreeSlot, with passive decorative content beside it. Neither menu
configuration nor avatar composition overwrites hidesSharedBackground. The
existing policy classified only effective appearances10/12 (prominentGlass and
prominentClearGlass) as background owners. Default configured IconButton resolves
appearance9 (glass); clearGlass is11. Those two factories therefore retained the
outer toolbar capsule and shared grouping despite owning native backgrounds.

The production correction is one existing condition in NativelyIosHost:
**prepared configured button AND effective appearance9...12**. The existing
singleton-group partition already isolates hidesSharedBackground items. No second
menu-specific styling path is added. Plain content still shares the toolbar
surface. Contextual IconButton.filled uses plain content plus prominent bar style
and keeps its bar-owned surface. Explicit glass factories keep native button
backgrounds. Avatar decoration is neither stripped nor used to classify ownership.

[Before/after, light/dark, iOS27](evidence/before-after27.png) shows the outer capsule
removed around the two glass-owning triggers while the ordinary plus/star pair
continues sharing its background. Native pressed transformations and menu motion
remain; the remaining avatar disc and button feedback are intentional.

Apple's public [hidesSharedBackground](https://developer.apple.com/documentation/uikit/uibarbuttonitem/hidessharedbackground)
contract requires singleton isolation; its default is false. Public
[UIButton.Configuration.glass](https://developer.apple.com/documentation/uikit/uibutton/configuration-swift.struct/glass())
provides a button background. This applies the accepted ownership policy to all
its existing native factories, with no new public API or architecture decision.
Before iOS26 the existing factory fallbacks and absence of shared bar backgrounds
are unchanged.

## Ownership and inspected abstractions

Existing abstractions inspected:
- Shared button resolution and UIButton.Configuration factories in NativelyMeasurementHost.
- NativelyIosHost preparedItems, preparedButtons, existing item properties and singleton partition.
- NativelySubtreeSlot / AppBar subtree hosting, native eventView and retained UIButton.
- MenuAnchor menuAnchor descriptor association, configured-button menu lifecycle and current-selection validation.
- Existing NavigationPageTests foreground, grouped-action, overflow and retained identity coverage.

Reason a new abstraction is necessary: **none**. The existing classification was incomplete.

Ownership analysis:
- Dart owns ordinary enabled callbacks, menu declarations and decorative avatar composition.
- Natively owns resolving the button factory, association, native item/control retention,
  background ownership flags and existing group partition.
- Native platform owns glass drawing, pressed feedback, menu presentation, placement,
  dismissal, animation, focus and accessibility interaction.
Platform requirement being satisfied: isolate a background-owning configured button
so UIKit honors suppression of the redundant shared toolbar surface.
Why existing ownership is insufficient: ownership itself is sufficient; only its
factory classification omitted glass/clearGlass. No synchronization, renderer,
navigation coordinator, timer or production color workaround was introduced.

## Regression coverage

`testMenuAnchorBackgroundOwnershipRetainsIconAvatarAndOrdinaryGroups` fails before
the production condition change: **1 test /48 assertions fail**, all for missing
appearance9/11 suppression or singleton grouping. The same test passes afterward.
It covers icon/avatar, constructor default, plain, contextual filled, all four
explicit glass factories, association absent/add/update/remove, updated native
row title, unchanged button/item/slot/content identity, ordinary neighboring
shared groups, retained callback registration, disabled transition and fill clearing.
The avatar's decorative color remains intact independently of button ownership.

Existing NavigationPageTests expectations are corrected only where they encoded
the incomplete9/11 classification, including restored constructor defaults.
Foreground/pressed-state assertions remain. Their first immediate trait inspection
failed after regrouping because UIKit had not processed the light/dark override.
The fixture now yields its main run loop for20ms after that override; the same RGB,
alpha and pressed-state assertions pass. This is test-only native trait processing,
not a production delay or an assertion removed to allow a regression.

Fresh application input uses a task-owned generated project, not Counter or the
sample. A real Dart MenuAnchor builds existing IconButtons and a passive
ClipOval/DecoratedBox/Text avatar. Native XCTest presses both triggers, checks
native enabled/disabled rows, dismisses outside, cycles appearances, removes and
restores association, replaces callbacks, selects the checked row once and verifies
`Calls1 generation1 checkedtrue`. Null onPressed disables both triggers. Explicit
green prominent-glass fill and clearing are exercised. The avatar State logs its
lifecycle; native tests separately assert compatible control/slot/content retention.

The seven appearances are default, plain, contextual filled, glass, clearGlass,
prominentGlass and prominentClearGlass. Every appearance is exercised with both
triggers in light and dark mode, with idle, menu-open and dismissed attachments.
Continuous native recordings additionally contain pressed feedback and transitions.
These are actual application input and inspected native visuals, not acceptance
inferred from property assertions.

## Native reference and evidence

The independent UIKit reference uses the same public configuration factories,
48-point buttons,32-point purple decorative content, native menu rows and matching
background flags/groups. Its avatar uses passive content as a **sibling** of the
UIButton in a clipping slot, with a transparent32-point native image reserving the
content allocation, matching production hosting. Its button calls the same public
performPrimaryAction entry after an ordinary callback. It imports no Natively code.
It is a reference/probe, not another production implementation.

The narrow allocation-matched reference also reproduces the rectangular portion
of the avatar's transient pressed feedback within the existing slot bounds. It is
not the removed enclosing toolbar capsule. That feedback is preserved; the fix
does not mask it with another surface or remove the avatar's purple decoration.
Earlier reference captures without the image allocation/clipping are superseded
for pressed-state comparison. Native geometry and timing differences remain visible;
the videos do not claim pixel equality or synchronized animation durations.

The archived sources, logs, comparisons, transition trims and manifest below are
reproducible evidence. Contact sheets have columns Natively-light, UIKit-light,
Natively-dark, UIKit-dark and rows in the seven-appearance order above. Differences
in body content, native fitting and menu geometry are not normalized away.

- iOS26.4: [idle](evidence/comparison-264-idle.png), [menu-open](evidence/comparison-264-menu.png), [dismissed](evidence/comparison-264-dismissed.png).
- iOS27.0: [idle](evidence/comparison-27-idle.png), [menu-open](evidence/comparison-27-menu.png), [dismissed](evidence/comparison-27-dismissed.png).
- Allocation-matched native pressed/open/dismissed transitions: [iOS26.4 video](evidence/motion-comparison264.mp4), [frames](evidence/motion-contact264.png); [iOS27.0 video](evidence/motion-comparison27.mp4), [frames](evidence/motion-contact27.png). Each video has Natively/reference light above Natively/reference dark. These are short native recordings around avatar activation; full icon/avatar recordings remain in the raw root.
- [Native input source](sources/SurfaceInputTests.swift.txt), [Dart fixture](sources/application-main.dart.txt), [independent UIKit reference](sources/UIKitReference.swift.txt).
- [Evidence/source SHA256 manifest](evidence/manifest.json); [per-window appearance override](sources/SceneDelegate.swift.txt), [reference project](sources/reference-project.pbxproj.txt) and [scheme](sources/Control.xcscheme.txt).
- [Explicit fill, clearing, disabled triggers and association removal](evidence/state-clearing-comparison.png), with the actual current callback/check result visible.
- [Exact bounded production patch](sources/background-condition.patch.txt) and [production source hashes](evidence/production-source-hashes.json). The generated application's host source is byte-identical to the tested repository host.

## Fresh versus reused validation

Fresh here: managed generated iOS application build; actual application matrix on
both authorized existing runtimes; matched independent UIKit matrix; the focused
background test and selected native menu/navigation/search/overflow regressions;
protected-file hashes and whitespace checks. The raw result inventory records
counts and failures separately. No device was created or cloned, no physical
device operated, and no other task's automation was contacted or interrupted.
App-only appearance overrides leave simulator settings unchanged.

| Fresh check | iOS26.4 | iOS27.0 |
| --- | --- | --- |
| Focused native menu/background/navigation/search/overflow suite |34 passed,0 failed|34 passed,0 failed|
| Real Dart application7-style,2-theme icon/avatar matrix plus callbacks/disabled/clearing |1 passed|1 passed|
| Independent UIKit7-style,2-theme matrix |1 passed|1 passed|
| Narrow allocation-matched UIKit default/pressed probe,2 themes |1 passed|1 passed|

The native suite comprises29 NavigationPageTests,3 NativeMenuTests and2 focused
NativelyIosTests. [26.4 native log](evidence/native-final264.log),
[27.0 native log](evidence/native-final27.log), [26.4 application log](evidence/after264-retry.log),
[27.0 application log](evidence/after27.log). Application runs produce114 attachments
each; reference matrices84 each. Counts are executed tests, not zero-test build successes.
The final allocation-matched full reference runs are
[26.4](evidence/reference-final264.log) and [27.0](evidence/reference-final27.log).
Earlier sibling-only references were superseded for all comparison contact sheets;
the narrow default probe remains the source for the short pressed-state videos.

Reused, with provenance: the accepted ADR-0047 MenuAnchor/API-fidelity audits and
previous Dart, FFI, Android, Flutter-oracle, measurement and release-cost evidence
linked from the [parent implementation report](../README.md). No shared Dart,
Android, ABI, measurement or public signature changes were made for this correction;
Android runtime tests were therefore not repeated. This follow-up does not convert
older evidence into a fresh pass or replace the original failed logs.

Flutter API verified: existing MenuAnchor/MenuController and ordinary-button
contracts; no public surface added or changed in this correction.
Flutter baseline: **3.47.2**, as audited in the approved amendment.
Intentional deviations: unchanged bounded native MenuAnchor semantics and native
snapshot behavior recorded in ADR-0047. Ordinary null-callback disabling remains.
`nativeMenu` remains absent from ordinary button APIs/configuration.

## Failures and limits

The authoritative failing-before run is `before264-final.log`; earlier setup
attempts failed for working-directory, UInt32 fixture compilation or duplicated
fixture registrations and are not counted as production failures. The initial
26.4 input matrix made an immediate post-tap disappearance assertion before native
dismissal completed, then hit a stale on-screen row. It is retained as a failed
fixture run. The corrected test waits for native disappearance (bounded8s), and
the entire matrix passes; production dismissal was not changed.

[Failing-before production regression](evidence/before264-final.log),
[initial26.4 input fixture failure](evidence/after264.log) and
[native foreground inspection before the trait-processing correction](evidence/final-native27.log)
are retained alongside passing runs. The foreground attempt executed34 tests with27
assertion failures; no color or pressed-state assertion was deleted. Its
[old-background baseline comparison](evidence/baseline-foreground27.log) failed18
obsolete background expectations and did not reproduce those foreground failures.
The final fixture yield and both complete34-test reruns are therefore recorded
explicitly, rather than relabeling the intermediate failure as a pre-existing defect.

An earlier reference placed decorative content directly inside UIButton; UIKit27
modified that content, unlike production's passive sibling slot. It is superseded
for comparison by the matched sibling reference. The first sibling fixture then
crashed because changing UIBarButtonItem.customView removed its former button
from the slot before constraints were activated. The corrected reference assigns
the slot first, then attaches its children. Both failed references remain in the
raw evidence root; neither is represented as production behavior or accepted proof.

This is scoped modern-iOS background/feedback acceptance. It does not establish
full VoiceOver traversal/focus restoration, older iOS16–17.3 runtime acceptance,
all retained-open snapshot/update combinations, reload/restart runtime acceptance,
or complete Phase15 acceptance. Native keyboard/accessibility ownership is
unchanged; no new accessibility behavior is claimed from these screenshots.

**Verdict:** the focused background correction is validated on the two authorized
modern runtimes by failing-before tests, actual Dart input and inspected independent
UIKit comparisons. The complete ADR-0047 slice remains **not commit-ready** for the
separate remaining gates in the parent report. Phase15 remains open.

## Reproduction and inventory

Raw working evidence: `/tmp/natively-menu-background-20261104/`. It contains full
xcresult bundles,114 application attachments per runtime, full recordings and
failed intermediate logs. Only compact evidence is archived here. Use only an
owner-authorized, unoccupied existing simulator; disable parallel test cloning.

1. Generate an isolated app using the existing CLI and managed runtime; replace
   lib/main.dart with the archived fixture. Its SceneDelegate uses a per-window
   light/dark override selected by `-menu-light` / `-menu-dark` launch arguments.
   Copy current native host sources normally and run `natively build ios --simulator`.
2. Build the archived independent UIKit reference project with build-for-testing.
   Run SurfaceInputTests `testProductionMatrix` against bundle
   dev.natively.menuacceptance or `testReferenceMatrix` against com.natively.uikitcontrol.
3. Native package: exact existing simulator destination, `-parallel-testing-enabled NO`,
   scheme NativelyIos, selected NavigationPageTests, NativeMenuTests and the two
   NativelyIosTests menu/background cases named in the result inventory.
4. Export xcresult attachments. The contact helper uses manifest names, not assumed
   screenshot ordering. Transition trims preserve native frames; they are not mockups.

Production inventory: the existing `NativelyIosHost.swift` background-owner
condition. Test inventory: the new retained icon/avatar/background matrix in
`NativelyIosTests.swift`; corrected background expectations and native-trait yield
in `NavigationPageTests.swift`. Documentation: ADR0038, ADR0047,
SUPPORTED_SURFACE, parent implementation report and this task-owned evidence.
This chat did not edit Counter Dart, the Counter Xcode project or RunnerTests.
The final protection check detected a concurrent Counter Dart change at10:24:54:
the starting SHA256 was `165640b1ae6bb37dfc2b6c8eb96bd2ff6e1501fe3d43bf8769e09f31814d9a55`,
and the final snapshot is `b9419acf7b832ace77f589eec7a69786182333bd78d4f0d5ae8f4548cdf3990b`.
It was left untouched; no rollback, coordination message or owner-app operation
was performed. Counter Xcode project and RunnerTests hashes still match the start.
[Before](evidence/protected-before.json) / [after](evidence/protected-after.json)
retain that provenance. No sample application, ordinary-button contract or
concurrent centerTitle work was modified by this chat.
