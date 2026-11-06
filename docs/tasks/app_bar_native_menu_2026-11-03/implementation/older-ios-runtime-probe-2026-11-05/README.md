# Actual older-iOS direct-root test preparation — 5 November 2026

**Blocked: approved iOS17.2 provisioning is unavailable; NOT COMMIT-READY.** No actual
16–17.3 test was run. No simulator was launched, booted, created or cloned, and no
physical device was inspected or operated. No production code or accepted report
was changed. This is a prepared independent native assessment, not implemented
Natively support or an architecture/compatibility amendment.

Owner explicitly approved the runtime and one simulator after this preparation.
The [authorized attempt](provisioning/README.md) returned exit70: `iOS 17.2 is not
available for download.` No runtime was installed or simulator created; no menu
test was executed. The fixture and earlier compile-only evidence remain unchanged.

## Environment and approved provisioning scope

[Read-only inventory](environment.json): selected and only discovered Xcode app
is `/Applications/Xcode.app`, Xcode27.1/27A9275, SDK27.1, host macOS27.0.1/26A434.
The installed available runtimes are26.4/23E244,27.0/24A434 and27.1/24A94425.
All existing simulator devices belong to these runtimes. None is eligible.
Discovery inspected `/Applications` and `~/Applications` for Xcode apps and queried
xcode-select, xcodebuild and simctl; it did not change the selected developer path.
The two already-booted modern simulators and their applications/settings were left
alone. Existing phone authorization is not reused.

The approved bounded environment was **Apple's official iOS17.2 simulator runtime
and one iPhone15 simulator under the installed Xcode27.1**. The owner granted permission
to download/install that runtime, create that one simulator, and run this independent
probe on it. No Xcode installation, physical device or second simulator was included.
If Apple does not supply a compatible runtime for this host/Xcode, stop and report
the concrete import/availability error; do not install another Xcode or work around
compatibility without separate approval. The fixture does not provision resources.

Apple's [current Xcode support table](https://developer.apple.com/xcode/system-requirements)
lists Xcode27.1 simulator support as iOS17 or later. This broad support range does
**not** establish that the17.2 runtime package is currently obtainable/importable on
this host. Xcode15.2 lists iOS17.2 and macOS13.5–14.x; it is not a verified local
alternative on this macOS27 host. The approved download attempt found no available
17.2 asset; no runtime image was obtained or imported. Current XCTest dylibs
link against17.0, so this build cannot qualify16.x execution. A successful17.2 run
would prove **17.2 only**, not the entire16–17.3 boundary.

Explicit approval was obtained in this chat after preparation, as required by the
owner's latest attachment and [AGENTS.md](../../../../../AGENTS.md)'s simulator-creation
rule. No broader environment permission is inferred. Provisioning stopped when
the installed download tool reported the approved runtime unavailable.

## Candidate and comparison

The candidate is exactly an eager `UIMenu(children: rows)` returned from the
`UIEditMenuInteraction` delegate on the **visible, actual UIButton**, explicitly
presented by its ordinary callback. There is no wrapper, deferred provider,
secondary activation, primary-action emulation, hidden anchor, timer or retry.
This reuses the earlier probe's native project and eager candidate; no alternatives
survey or deferred-loading experiment is repeated.

The independent automatic comparison uses `UIButton.menu` and
`showsMenuAsPrimaryAction=true`. Both modes use the same native button configuration,
44-point probe allocation, source slot, live content and menu factory. This test-only
allocation is not a change to ordinary Natively mapping/fitting. The reference owns
automatic activation; it is **not** proposed as a replacement for callback authority.
Its explicit-open command deliberately refuses instead of synthesizing activation.

Identical declarations: Completed (`checkmark.circle`, checked `.on` then `.off`),
Unchecked (`circle`, `.off`), disabled Export (`square.and.arrow.up`), and the declared
Account (`person.crop.circle`) / Profile (`person`) submenu. No checks are encoded
into labels. No supplied icon/state is replaced with custom drawing.

[Probe app](probe/AppDelegate.swift.txt) and [UI tests](probe/ControlTests.swift.txt)
are independent UIKit code. No Natively library, Dart runtime, menu presenter,
transport or navigation coordinator is linked. AppBar positions use a native
UINavigationController and UIBarButtonItem(customView: actualButton). Live content
is an updating, retained UILabel avatar subtree inside that button, with input left
on UIButton. It demonstrates a native composition boundary only; it cannot establish
Natively State retention or application integration acceptance.

Native observations record configuration identity, willPresent, completion,
willDismiss and dismissal completion separately from open/close requests. Status
`open` changes at entry and matching dismissal completion; requesting presentation
alone does not set it. Automatic observation subclasses UIButton only to call public
super hooks and observe native completions. This is disposable instrumentation,
not a new production controller. Callback revision is replaced as an actual closure;
row actions resolve the current closure and enabled/attached authority when invoked.
These local checks are not evidence that Natively's validators were executed.

## Fresh checks and retained limitations

| Requirement | Result in this continuation | Exact remaining proof |
| --- | --- | --- |
| App and UI-test fixture compiles | **Demonstrated**, generic simulator build-for-testing with Xcode27.1/SDK27.1. | Runtime execution on authorized17.2; compile is not older-runtime evidence. |
| Runner cannot silently use modern iOS | **Demonstrated**: [guard check](modern-refusal.json) rejects26.4 before creating output or invoking tests. XCTest also skips outside16–17.3. | No actual older target currently exists. |
| Direct opening / callback decline / later explicit request / disabled trigger | **Unverified on older iOS**; fixture has separate assertions and native logs. | Actual input, one activation, no provider/presentation after decline; later visible explicit-open command. |
| Root icons / checked and unchecked rendering | **Unverified on older iOS**. Native declarations compile; screenshots must be inspected. | Matched direct/automatic checked and post-toggle roots on same runtime/input/theme. |
| Disabled row input versus reported AX state | **Unverified on older iOS**; separate actual-tap and failed-if-enabled AX assertions retained. | Export must ignore activation; report its XCUI enabled state independently, including any native-reference discrepancy. |
| Submenu entry / selection / native return | **Unverified on older iOS**. Entry/selection automated; native return is an explicit recorded manual-input step. | Observe native Back/return affordance, focus and accessible row description; no invented Back control. |
| Current callbacks once / retained live content / updates | **Unverified on older iOS**; explicit closure replacement, counts and object identities logged. | Actual selections after update; no stale handler/count, same button/live objects. |
| Dismiss / reopen / explicit close / owner removal | **Unverified on older iOS**. | Entry/exit completion traces and actual input; removal while menu owns focus must be demonstrated, not inferred from removal afterward. |
| Body / leading / actions with icons/live content | **Unverified on older iOS**; all12 matched variants prepared. | Broaden only if the root gate passes; inspect source placement and retained identities. |
| VoiceOver and full hardware-keyboard acceptance | **Not performed**. XCUI attributes are diagnostic only. | Manual assistive interaction remains separate/deferred; key-command delivery must be observed, never assumed. |

[Build summary](build-summary.json) retains all linker/AppIntents warnings, source
hashes and raw external build/result locations. App/UI tests compiled for both
simulator architectures; XCTest's17.0 linkage warnings are not suppressed. The
legacy UIWindow AppDelegate follows the existing probe, not production scene
hosting. Its actual17.2 launch is still unverified. One shell-wrapper failure
occurred before xcodebuild (bash3.2 empty array under `set -u`), then was corrected.
No native test assertions ran, passed or failed this turn. No fresh visuals or
recordings exist. Prior26.4 missing-check/icon and AX failures remain in the
[unchanged negative assessment](../older-ios-deferred-2026-11-05/README.md); they
are reused context, not substituted older-runtime results.

## Exact execution plan after resource approval

Use one confirmed unoccupied, owner-authorized, already-booted17.2 simulator. No
automatic latest destination, parallel testing, clone or provisioning flags are
used. [Runner](reproduce.sh) requires an exact ID, refuses unbooted/unavailable or
out-of-range targets, writes outside the checkout and never overwrites evidence.
Only the operator's separate approved provisioning step may create/boot the target.

```sh
# Run from this task directory. These are future commands, not executed UI tests.
task_device='EXISTING_AUTHORIZED_IOS_17_2_UDID'
task_outputs='/ABSOLUTE/NEW/EXTERNAL/OUTPUT/PARENT'
bash reproduce.sh run "$task_outputs/direct-root" "$task_device" testDirectRootGate
bash reproduce.sh run "$task_outputs/automatic-root" "$task_device" testAutomaticRootComparison
```

Inspect those two results **before running further equivalent cases**. Export
attachments with the installed tool's public command:

```sh
xcrun xcresulttool export attachments \
  --path "$task_outputs/direct-root/result.xcresult" \
  --output-path "$task_outputs/direct-root/attachments"
xcrun xcresulttool export attachments \
  --path "$task_outputs/automatic-root/result.xcresult" \
  --output-path "$task_outputs/automatic-root/attachments"
```

Compare root checks/icons, disabled appearance and input, root/submenu form and
return affordance. If direct presentation lacks an essential semantic while the
same automatic reference supplies it, retain the exact images/trace and stop
repeating this candidate across placements/deferred variants. Record the concrete
failure on17.2; do not claim every UIKit alternative is impossible.

If this gate passes, run these named methods individually into new external
folders with the same runner syntax, preserving failed results:

1. `testDeclineAndLaterExplicitOpen` — one callback, no presentation after decline,
   subsequent visible explicit-open request, selection, matching exit observation.
2. `testDisabledTriggers` — direct and automatic enabled appearance/AX false,
   real tap ignored, no callback/presentation. A driver refusal to tap a disabled
   element must be distinguished from native input behavior, not counted as a pass.
3. `testDisabledAccessibilityComparison` — Export's enabled attribute asserted
   separately in both modes; retain failure even when the actual tap was ignored.
4. `testMatchedSlotsAndLiveContent` — all body/leading/actions × icon/live ×
   direct/automatic, matched settings, callback revision2, idle/open/dismissed
   screenshots, retained object identities. Do not infer painted geometry from frames.
5. `testUpdatesCloseAndRemovalDuringNativePresentation` — public test-driver
   hardware-key input `u`, `x`, `r`, observed command delivery, closure revision2,
   explicit close completion, reopening, owner removal and no extra selection.
6. `testRowDisabledWhileSnapshotOpen` — real `d` key changes authority while native
   snapshot remains open; an obsolete Completed activation cannot invoke its action.

The key-command tests deliberately contain no timer, injected native invocation or
fallback if the platform consumes the key. If the test driver cannot deliver keys
or UIKit does not route them to the owner during presentation, retain that exact
failure, compare the automatic reference, and use real authorized keyboard input
only if available. An undelivered command leaves that requirement **unverified**;
it is not automatically a candidate failure or proof of teardown correctness.
Do not manufacture a pass by invoking handlers from the test process.

For recorded native return and transitions, launch the already-installed independent
app with `xcrun simctl launch --terminate-running-process "$task_device"
com.natively.probe.p1older mode=direct slot=actions content=live` (one shell line),
then repeat with `mode=automatic` and identical settings. Record with
`xcrun simctl io "$task_device" recordVideo "$task_outputs/direct-transition.mov"`
in its own process, stop **that recording** with Ctrl-C. Use public actual-input
tooling: trigger, Account, actual native return, Account, Profile; then fresh open,
outside dismissal and reopen. Capture native checked/disabled/submenu descriptions
and actual activation separately. Do not alter global keyboard/VoiceOver settings
without authorization. Record light/dark and input conditions exactly; matched
comparison does not require adding a new appearance matrix to this bounded gate.

Each test result retains screenshots and AX trees. The runner captures command,
SDK/Xcode, installed inventory, exit status and native trace even when testing
fails and a container exists. Retain per-run raw xcresult/recording/log externally;
copy only inspected decisive images, short traces, result summary and hashes into
a task-owned evidence folder. Record exact model, OS build and ID from inventory
and runtime OS from the native launch trace. Never label build or request logs as
actual interaction/presentation evidence.

## Decision and ownership boundary

The precise production defect remains the16–17.3 delegate's non-inline wrapper,
which requires another activation. This eager-root probe asks whether the actual
older runtime preserves essential root icons/check state without that wrapper.
No new public API is proposed. MenuAnchor/MenuController, callback decline,
null-callback disabling, body/AppBar ownership and live composition remain binding.

If the independent native candidate succeeds, the **next proposed implementation**
is a minimal change in the existing iOS menu delegate to supply direct root rows,
plus native regression coverage for the older branch and production application
input on that exact runtime. Existing presentation/configuration identity,
selection validation, dismissal, fitting, background, contrast and R1/R2 owners
remain responsible. Review the exact ADR mapping amendment and obtain required
approval before a production change; probe success alone is not approval or full
integration acceptance. If root semantics fail, record their exact boundary and
stop equivalent probes. P1 and overall commit readiness remain unresolved now.

Existing abstractions inspected:
- Existing eager UIEditMenuInteraction probe, shared native Xcode template and tests.
- UIButton native automatic menu/public lifecycle hooks; edit-menu delegate/completions.
- Natively configured button, menu descriptor, selection and presentation owners
  (read-only source identities in the preservation inventory).

Reason a new abstraction is necessary:
- No production abstraction is added. A task-owned matched reference/fixture is
  needed to answer actual older-runtime behavior independently of Natively.

Ownership analysis:
- Dart owns: no Dart code in this independent probe; production intent unchanged.
- Natively owns: existing association/validation/lifecycle paths, untouched.
- Native platform owns: menu rendering, source fitting, motion, focus, dismissal,
  checks/icons, accessibility exposure and submenu navigation.
Platform requirement being satisfied:
- Establish whether public eager edit-menu presentation preserves admitted root
  semantics on the actual older runtime, while honoring explicit opening intent.
Why existing ownership is insufficient:
- No ownership change established. Existing evidence executed only26.4; it cannot
  answer17.2 behavior. The automatic reference supplies a matched native comparison.

P2/P3 verifiers were rerun successfully; no accepted evidence was rewritten.
Concurrent Android host extraction is preserved, not revalidated by a UIKit-only
probe. [Preservation check](preservation.json) records its exact SHA and all
pre-existing file/index comparisons. No production/Dart changes require fresh Dart
formatting, analysis, transport or Android suites; their earlier valid evidence is
not presented as a fresh run here. Five completed overlap checks were not repeated.
F1 stays rejected, F2 unapproved, N1 pending/unimplemented, VoiceOver deferred and
Phase15 open. Protected Counter/example/sample/Xcode/style work remains excluded.
