# Supplemental retained AppBar correction — 2026-11-05

Status: corrections and focused simulator input verified in isolation. Corrected
iPhone VoiceOver retest reported passed by the owner. This is not full menu acceptance or an amended
sealed candidate. N1 remains pending and unimplemented; Phase 15 remains open.

## Source identity and boundary

Parent: ../../candidate-manifest.json, snapshot
2c108f27c461edc5f317121ac51244bc0e68074bb19bbd40b0442fb3422cf051.
Virtual four-file overlay: correction-candidate-manifest.json, snapshot
622332fc09130bdf482319f86a1a22dd3d8df81a20e348d024a758a4a8b74040.
The identity includes both source owners and both regression files, not this
external application fixture or build outputs. finalize-report.rb reproduces it.

supplemental-correction.patch contains exactly:
- native/ios/Sources/NativelyIos/NativelyAppBarSearch.swift
- native/ios/Sources/NativelyIos/NativelyIosHost.swift
- native/ios/Tests/NativelyIosTests/NativelyAppBarSearchTests.swift
- native/ios/Tests/NativelyIosTests/NavigationPageTests.swift

The patch was checked against the sealed candidate without applying it.
corrected-source-verification.json compares all 202 runtime files in the corrected
application: only the two named Swift owners differ; all Dart runtime sources match.
The copied native test package and application use the same corrected owner files.
The real checkout, Git index, sealed patches/archive/manifest and owner applications
were not changed. No Android extraction or styling work was incorporated from the
mutable checkout. A future adoption must review concurrent changes before merging.

## Confirmed defects and smallest corrections

### Missing actions beside search

On the XS/iOS18, search's direct-entry path assigned rightBarButtonItems after
the AppBar installed trailingItemGroups. UIKit does not project those groups
through the legacy item list; assigning that list discarded the grouped actions.
The action avatar was missing, rather than merely skipped by VoiceOver.

Independent detached UIKit property observations in the fixture reproduce this.
The relevant public contracts are Apple's
[trailingItemGroups](https://developer.apple.com/documentation/uikit/uinavigationitem/trailingitemgroups)
and [menuRepresentation](https://developer.apple.com/documentation/uikit/uibarbuttonitemgroup/menurepresentation).
menuRepresentation copies its value; identity assertions capture the installed
value before later updates, rather than comparing the pre-copy UIAction.

NativelyAppBarSearch.swift:185 now adds/removes its own retained search group
when the existing AppBar projection uses groups. The legacy path continues to
add/remove only its search item. Repeated updates do not replace existing action
groups, items, configured buttons or menu representations. Availability is guarded
for application targets below iOS16. No global toolbar styling is changed.

### Retained avatar removal breaks the mutation batch

A retained slot swap removes the old actions-avatar content while installing the
leading avatar. The host prepared the retained configured UIButton, then removed
its subtree wrapper and set the native item's customView to nil. The subsequent
prepared-button commit could no longer find that UIButton and returned
invalidPropertyType (-12) after partial native work. A retry could then encounter
unknownNodeId (-7). A valid Dart callback and menu-open intent therefore did not
guarantee delivery to the menu presenter.

NativelyIosHost.swift:4519 now removes only the obsolete content wrapper and
restores its existing button when preparedButtons still contains that control.
Existing rebindHostedEvents owns the event rebinding. Other teardown paths retain
their established nil behavior. This is a retained-control/association cleanup
correction, not a presentation or accessibility activation workaround.

## Existing abstractions inspected

- NativelyAppBarSearch entry placement/removal and native search ownership.
- NativelyIosHost preparedButtons, subtree association removal, nativeItem,
  eventView and rebindHostedEvents.
- NativelySubtreeSlot and retained NativelyConfiguredButton.
- Existing AppBar groups, fitting, menu configuration and callback validation.

Reason a new abstraction is necessary:
- None. Both changes extend their existing owners.

Ownership analysis:
- Dart owns application content, enabled intent, checked state and current callbacks.
- Natively owns association, retained control identity and validated event delivery.
- Native platform owns toolbar projection, native menu presentation and accessibility.

Platform requirement being satisfied:
- Search must coexist with the AppBar's installed native projection; removing
  composed content must not retire an otherwise compatible native button.

Why existing ownership is insufficient:
- Ownership is already sufficient. Two cleanup/projection operations violated it.
  No new coordinator, state machine, queue, timer, retry, synthetic activation,
  hidden anchor, renderer, API, descriptor or ABI was added.

## Fresh evidence

Target: existing authorized iPhone17 Pro Max simulator, iOS26.4 (23E244),
21D1D23A-4F67-45D6-8002-4522F9BC3403. Tooling: installed Xcode27.1.
Parallel testing was disabled and a fixed existing target specified. No new device.

| Check | Result and retained evidence |
| --- | --- |
| Search regression before correction | search-before-corrected.log/.xcresult: two tests, five grouped-action assertion failures; legacy case passes |
| Search regression after | search-after-valid.log/.xcresult: 20 tests, zero failures |
| Identical retained regression against baseline host | retained-before-identical-test.log/.xcresult: one test, fails at avatar-removal apply with invalidPropertyType; XCTest summary completed, xcodebuild later hung during cleanup and was terminated |
| Final corrected native suites | focused-restored-final.log/.xcresult: 60 tests, zero failures; 8 subtree, 21 fitting, 3 availability, 4 menu, 20 search, 4 selected navigation/identity/R1/R2 |
| Actual Dart/production-host application input | retained-expanded-actual.log/.xcresult: one XCTest flow passes, eight selections, eight observed openings and closings |
| Normal simulator debug application build | corrected-application-build-final.log: pass, 46.5s |
| Normal unsigned device release build | corrected-iphone-build.log: pass, 65.6s, reported 9.8MB app; not a comparative size measurement |
| Fixture format / analysis / offline resolution | corrected-format.log: zero changes; corrected-analyze.log: no issues; corrected-pub-get.log: pass |
| Patch whitespace / applicability | patch-check.log: git apply --check --whitespace=error-all against sealed candidate passes |
| Corrected XS app preparation | Signature verification, authorized install and launch pass; private logs excluded from compact evidence |
| Corrected XS VoiceOver input | Owner reports both corrected sequences pass; log corroborates leading selection and actions opening, but not an actions-selection callback |

The application flow uses real public XCTest input, not simulated lifecycle calls:
leading icon, actions avatar, swap, leading avatar, actions icon, replace callbacks,
body icon, restore slots, leading icon, actions avatar, disable/re-enable, actions
avatar. Each selection checks the exact expected visible count/current generation.
All four trigger enabled states are checked; an actual tap on the disabled leading
button produces no menu. actual-input-compact.log and actual-input-summary.json
retain the latest mount only, excluding earlier app launches.

The unit test uses direct control event delivery to isolate retained binding.
That simulated event check is not substituted for application input or VoiceOver.
Both native buttons/items are retained in the unit test, with valid current menu
events after both transitions; the unchanged body avatar State remains retained in
application observations. Changing icon content to a newly created avatar subtree
does not promise preservation of State that was actually removed.

## Inspected visuals

visuals-expanded/manifest.json maps attachments to actual input and timestamps:
- D9BFE4E1-20A3-4690-B16B-198841814A08.png: initial icon/actions-avatar idle.
- E0B0CD18-4D6A-42CA-8CEF-445FE56D931B.png: retained leading avatar idle.
- AA1C1564-14B9-4294-AA74-7B5073600301.png: retained leading-avatar menu open.
- ECDB35A1-9D5C-4FF0-A347-BFDEDF8759D0.png: restored slots, after disabled/re-enabled selection.

The retained-avatar idle, menu-open and final dismissed images were inspected.
The live avatar decoration remains inside the native button; existing single
native toolbar surfaces remain visible. This dark simulator evidence is not a new
full light/dark/pressed-motion matrix or proof of physical accessibility behavior.
Earlier matched fitting/background evidence is reused; no styling owner changed.

## Reproduction

Use absolute paths; all commands below operate only on this external area.
Set R to this directory and B to its grandparent.

    cd "$R/native"
    xcodebuild test -scheme NativelyIos       -destination 'platform=iOS Simulator,id=21D1D23A-4F67-45D6-8002-4522F9BC3403'       -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1       -derivedDataPath "$R/native-build"       -only-testing:NativelyIosTests/NavigationPageTests/testAvatarRemovalRetainsConfiguredButtonsAndMenuEventsInBothAppBarSlots       -only-testing:NativelyIosTests/NavigationPageTests/testMenuSwitchingKeepsEachOwnersConfigurationAndCompletionAuthority       -only-testing:NativelyIosTests/NavigationPageTests/testMenuReopeningKeepsCurrentConfigurationAndCompletionAuthority       -only-testing:NativelyIosTests/NavigationPageTests/testHostedButtonsUseSharedConfigurationRetainControlsAndRefreshMenus       -only-testing:NativelyIosTests/NativeMenuTests       -only-testing:NativelyIosTests/MenuAvailabilityTests       -only-testing:NativelyIosTests/AppBarSubtreeTests       -only-testing:NativelyIosTests/ConfiguredButtonFittingTests       -only-testing:NativelyIosTests/NativelyAppBarSearchTests

After installing the corrected simulator app and building the independent driver,
use its exact built xctestrun file; do not rely on an older cached test runner:

    xcodebuild test-without-building       -xctestrun "$R/driver-build/Build/Products/Control_iphonesimulator27.1-arm64.xctestrun"       -destination 'platform=iOS Simulator,id=21D1D23A-4F67-45D6-8002-4522F9BC3403'       -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1       -only-testing:ControlTests/ControlTests/testRetainedIconAvatarMenu

    cd "$B/candidate"
    git apply --check --whitespace=error-all "$R/supplemental-correction.patch"
    ruby "$R/finalize-report.rb"

The exact executed invocations and build details are retained at the start of each
test log and in corrected-*build*.log. Fixture format/analysis run from
application-corrected. Reproduction that operates a device still needs current
owner availability/authorization; this report does not grant it.

## Preserved failures and excluded evidence

Do not delete historical logs or reinterpret them as passes:
- Earlier search-before-valid had incorrect pre-copy UIAction identity assertions;
  search-before-corrected is the independent failing-before result.
- Early retained unit attempts omitted required restored icon fields, failed to
  acknowledge route eligibility, or used touchUpInside instead of the registered
  primaryActionTriggered event. These fixture/oracle failures are not final proof.
- retained-unit-before's zero-test result and wrong-working-directory/scheme
  attempts do not validate production.
- retained-app-after did not install the intended app; exclude it.
- retained-all-slots-after unexpectedly used an older cached driver: its two
  selections do not prove the expanded flow. Only retained-expanded-actual with
  explicit xctestrun proves the eight-selection sequence.
- corrected-application-build initially exposed a missing iOS16 availability
  guard in the proposed correction. It was fixed, then both normal builds passed.
- Native baseline regression cleanup hung after its real failing test summary.
  Final corrected test execution completed normally.
- Xcode reports DVTBuildVersion invalidDigitCount and the simulator reports an
  accessibility duplicate-class warning. They did not fail the final test runs.

Raw passive logs, intermediate diagnostic SDK copies, derived data, signed apps,
profiles, private inventories and old xcresults are disposable/excessive for a
commit. Retain locally; exclude them from any proposed commit. Compact evidence:
this report, four-file patch, source/overlay manifests, actual-input summary,
final logs, failing-before summaries, driver and selected visual attachments.
compact-evidence-checksums.txt records those inputs.

## Reused and remaining acceptance

Reused unchanged evidence: five completed eligible cross-page overlaps, accepted
Android keyboard comparisons, original Android extraction validation and menu
Dart/FFI/measurement/CLI/Android suites. No automated overlap or Android device sequence
was repeated; unsolicited owner Arm/push/pop inputs in the latest log are excluded; these two corrections are UIKit-only and do not change presenters,
navigation authority, capability or transport.

Hardware keyboard remains outstanding by owner choice. Corrected action-avatar
discovery/open/select and retained leading-avatar open/select are owner-reported
passes. Body-icon opening/selection/dismissal and disabled whole-trigger non-opening are
now owner-reported passes, with current body selection corroborated by the log.
Non-selection dismissal/reopening now passes owner input plus controller logs.
Action-icon opening after callback replacement is owner-reported and logged.
A later retrieval corroborates exactly one replacement selection in a distinct opening.
Physical VoiceOver still needs
AppBar decorative duplicate-focus (body avatar now explicitly passes),
disabled-trigger announcement and focus-restoration classification. Original
VoiceOver/FKA settings and restoration remain unconfirmed. Existing owner-observed
passes remain recorded in ../owner-observations.md; do not repeat them needlessly.

The phone is XS/iOS18.7.11 (22H384). Initial corrected attachment confirms the
actions avatar exists with a valid activation point, but does not prove speech,
traversal or successful VoiceOver input. The owner reports both corrected failure sequences worked. Exact focus speech
was not supplied. The retrieved log confirms both openings and leading selections;
it contains no action-avatar selection callback. That part is owner observation,
not independently verified single callback delivery.

Flutter API verified: reused pinned MenuAnchor/MenuController/menu-item audit;
no public API additions or changes.
Flutter baseline: 3.47.2 / Dart3.13.2, framework
d3b14c876900e553bc736ca19295fc09e3853e8e.
Intentional deviations: unchanged native presentation/snapshot behavior and
approved iOS availability (17.4+ capability3; 16–17.3 capability0 with an explicit
application alternative). Actual builds use the existing managed runtime
(Flutter3.50.1-pre/Dart3.15-dev); this is not a new Flutter conformance result.
The absence of older-runtime execution remains recorded; no fallback pass claimed.

Verdict: the two corrections pass their focused automated checks and normal
application builds in this supplemental snapshot. The sealed candidate does not
contain them. Full acceptance and a final updated commit-readiness verdict remain
open pending explicit treatment of remaining accessibility/keyboard gaps and
adoption/revalidation of this supplemental source snapshot. No staging, commit or push was performed.

## Corrected physical retest result

Owner's exact response: “Everything worked fine.” Accept the two requested
corrected discovery/open/selection sequences as owner-reported passes. Do not
infer exact speech, decorative traversal or focus restoration from that answer.
corrected-xs-owner-retest-result.json and corrected-xs-owner-retest-compact.log
retain provenance and the specific callback-evidence limitation. Both historical
failures remain preserved. No repeated test is required merely because the owner
gave a concise response.

## Body icon and disabled whole trigger — owner reports pass

Owner answered “It works fine” for the requested body-icon selection and disabled
whole-trigger batch. corrected-xs-body-disabled-result.json records exact scope,
timestamps and limits. The log corroborates one current body selection/close and
disabled state, but exact disabled speech and restoration are not recorded.
No previously accepted disabled menu row was repeated.

## Explicit submenu return — owner-confirmed

Owner reports “It does and it works” after explicitly expanding and collapsing
More. Parent menu remains open and More announces expand again. See
corrected-xs-submenu-return-result.json. This closes the explicit submenu-return
gap independently of earlier nested selection. No application callback is
expected merely for expanding/collapsing; do not invent one as corroboration.
Non-selection dismissal/reopening and other stated remaining gaps stay open.

## Non-selection dismissal/reopening — passed

Owner reports “It works” for the scrub-dismiss/reopen batch. The application log
corroborates close and fresh opening without selection callbacks. Enabled state
restoration is also confirmed. corrected-xs-dismiss-reopen-result.json records
timestamps and remaining focus-speech limitations.

## Checked state both directions — owner-confirmed

Owner reports “Works” for toggle/reopen/toggle/reopen, including restoration of
the original selected announcement. This closes reverse-toggle acceptance for
the body-avatar row on this phone. See
corrected-xs-check-both-directions-result.json for evidence classification.

## Action icon / replacement callback batch

Owner reports “Works”. Current generation1 and action-icon opening are logged;
selection/close is absent from the fresh retrieval. Exactly-one replacement
selection remains unverified by the physical log. See
corrected-xs-action-replacement-result.json. Prior simulator replacement passes
remain separate, and this gap alone does not establish a native defect.

## Replacement callback proof completed

After the owner's “It works” confirmation, a fresh log includes one generation1
action-icon selection with callbackGeneration1 and subsequent close.
corrected-xs-action-confirmed-result.json and compact log bound that opening.
The earlier missing entry was incomplete evidence, not an established defect.
Current consolidated manual coverage: ../current-voiceover-matrix.md.

## Body-avatar decoration traversal — passed

Owner explicitly reports A top body avatar is announced as a button and the next
forward swipe moves to another control. No separate stop on its internal text.
See corrected-xs-body-avatar-traversal-result.json. This closes the body-specific
traversal check; AppBar decorative traversal and native focus-restoration comparison
remain separately unverified. No extrapolation or repeated gesture test.
