# Initial menu availability — 5 November 2026

The owner explicitly approves initial iOS MenuAnchor/MenuController availability
at iOS 17.4+, without raising the framework minimum of iOS 16 or changing Android. Approval
source: attachment `3baed7b2-6d10-45c9-8cb1-afca9c0c67b2/Pasted text.txt`, beginning
“Proceed with a scoped menu availability decision”. The accepted ADR-0047 and
compatibility/capability contract were updated before production edits.

This supersedes P1 as an initial-scope blocker; it does not claim a compliant
16–17.3 mapping or actual execution there. Accepted P2/P3 repairs remain unchanged.
[Public behavior and complete capability/fallback example](../../../../NATIVE_MENUS.md).

## Tracked older-iOS follow-up (outside initial admission)

- [Prepared independent direct-root probe, commands and manifest](../older-ios-runtime-probe-2026-11-05/README.md).
- [Failed approved provisioning attempt](../older-ios-runtime-probe-2026-11-05/provisioning/README.md): installed Xcode download route returned “iOS17.2 is not available for download.” It proves that route failed, not universal runtime unavailability or a menu failure.
- Previous environment assessment in this chat: only Xcode27.1/27A9275; macOS27.0.1/26A434 arm64; installed runtimes26.4/27.0/27.1. No eligible16–17.3 execution target. Xcode15.2's official host range is macOS13.5–14.x, so obtaining it does not establish official compatibility with this Mac. These are reused findings, not fresh provisioning research.
- Independent UIKit eager/deferred direct-root findings on26.4 remain [negative modern-runtime probe evidence](../older-ios-deferred-2026-11-05/README.md), not production support or older-runtime acceptance.

Future admission requires both a compliant public-native mapping and actual
16–17.3 execution on an explicitly authorized compatible environment. Those are
separate requirements. No environment provisioning is requested or performed in
this continuation. F1 remains rejected, F2 unapproved and N1 pending/unimplemented.
Hardware-keyboard and deferred manual VoiceOver gaps remain explicit separately.

## Implemented correction

The defect was capability 3 being advertised on all iOS 16+ hosts while the
visible-trigger implementation below 17.4 required a second activation. The owner
approved a feature boundary, not that fallback. The existing capability export now
returns **0 below 17.4 and 3 at/above 17.4**. The framework deployment floor remains
16. Android and known-version 2/3 negotiation are unchanged.

MenuAnchor validates the existing root measurement-context snapshot before
attaching its controller or publishing native rows. An unavailable request uses
the existing unsupported-request policy; it cannot become an invisible no-op.
Native descriptor/command prevalidation also rejects unavailable requests. The
visible-button edit-wrapper branch is removed; the separately approved automatic
More source still uses its original edit-menu presentation. Automatic overflow
alone does not admit MenuAnchor on an older runtime.

The [complete executable example](examples/availability_fallback.dart) branches
before constructing MenuAnchor and offers the same Show Completed operation as an
ordinary direct action when menus are unavailable. It uses the actual public
NativeControlRootElement.measurementContext, not a proposed capability service.
Null callbacks disable either alternative. An unattached controller retains
isOpen=false, harmless close(), and StateError for open()/closeChildren().

Existing abstractions inspected:

- NativelyMeasurementHost capability export and bootstrap measurement context.
- MenuAnchor scope attachment/descriptor admission and current callback authority.
- NativelyIosHost property/command validation, setMenuActive and native completion
  ownership; automatic-More source remains separate from visible buttons.
- Existing configured-button, subtree, AppBar fitting and R1/R2 lifecycle paths.

Reason a new abstraction is necessary: **none**. No new capability record, public
menu member, transport, renderer or coordinator was introduced.

Ownership analysis:

- Dart owns application intent, declarations, checked values and the alternative UI.
- Natively owns capability admission, association and current callback validation.
- Native platform owns presentation, placement, focus, animation and dismissal.

Platform requirement being satisfied: use the admitted public primary-action path
on iOS 17.4+ without promising an unverified older implementation. Existing
ownership is sufficient; the correction changes admission and removes a rejected
branch rather than adding synchronization. No timer/retry/replay/hidden anchor or
synthetic touch was added. Ordinary button constructors remain menu-free.

## Fresh validation

| Check | Result / provenance |
| --- | --- |
| Availability regression before correction | [Fails before](evidence/dart-red.log): an iOS 16/17.3 host with stale capability 2/3 incorrectly constructed an anchor instead of rejecting before attachment. |
| Dart menu and AppBar regressions | [217 passed](evidence/dart-final.log); includes complete example branching, stale/unknown capabilities, known 2/3 behavior, callback control, disabled rows, State/identity, teardown, body/hierarchy and fitting. |
| Ordinary button / navigation root | [7 passed](evidence/ordinary-authority-tests.log); no authority or ordinary-button production change. |
| Dart analysis / format | [No issues](evidence/dart-analyze-clean.log); [three files, zero formatting changes](evidence/format.log). Execution SDK is Dart 3.13.5; compatibility oracle baseline remains 3.47.2 / Dart 3.13.2. |
| Transport / measurement | [4 passed](evidence/ffi-tests.log), MENU_ACTIVE and body-subtree v23. No wire change in this correction. |
| UIKit native tests, iOS 26.4 | 12 distinct tests: [3 availability](evidence/ios-availability-final.log), [4 existing NativeMenu tests](evidence/ios-native.log), [5 R1/R2, appearance/background/tonal tests](evidence/ios-regressions.log). Earlier availability runs are not counted twice. Numeric boundary tests are not older-runtime execution. |
| Android native tests | [137 passed](evidence/android-native.log): 7 menu, 4 icon metrics, 4 subtree and 122 host tests against the current extracted host snapshot. |
| Generated-project registration | [6 passed](evidence/generated-project-tests.log); no new dependency or registration change in this continuation. |
| Normal application builds | [iOS simulator build passed](evidence/application-ios-build-final.log); [Android APK build passed](evidence/application-android-build-final-cached.log), using current production hosts in a separate generated fixture. |
| Actual iOS application input | Body positioning/accessibility driver passed; corrected callback/navigation driver passed. Leading/actions/body icon and live-avatar menus, disabled/checked rows, submenus, scrolling/RTL, callback replacement, dismissal/reopening, push/pop and retained A State were exercised. [First run](evidence/application-ios-input-first.log), [final run](evidence/application-ios-input-final.log), [application callbacks/observations](evidence/ios-intent.log). |
| Actual Android application input | Direct leading and action-avatar opening; body text/live avatar; disabled row and whole-trigger taps; checked-state persistence; native submenu selection; generation-1 callbacks once; Back dismissal/reopening. [Input log](evidence/android-input.jsonl), [application observations](evidence/android-intent.log). This was adb input, not a UiAutomation session or simulated host lifecycle. |

38 copied production Swift/Kotlin/menu sources were compared by SHA-256 to the
current working tree; [all match](evidence/application-sources.json). These include
the concurrent Android extraction. This proves the tested application source
snapshot, not an isolated hypothetical commit. Runtime libraries were already
cached; no toolchain/runtime was downloaded and no device was created. iOS 26.4
and emulator-5554 were reused; iOS 27 and the physical phone were not operated.

### Preserved failures and fixture corrections

- Running Swift package tests as a macOS target encounters existing UIKit-only
  AppBarSubtitleTests compilation: [failure retained](evidence/swift-availability.log).
  Tests were run with the existing iOS simulator scheme instead.
- The separate application's first iOS build depended on an old fixture-only
  diagnosticTrace helper. A local NSLog helper was restored **only in its copied
  SceneDelegate**, not in production: [failure](evidence/application-ios-build.log),
  [fixture source](evidence/SceneDelegate.swift.txt).
- The first iOS application driver expected B's global fixture identity to be
  literally 3, while its own hierarchy reported 6 after earlier mounts. The
  corrected driver captures B's actual identity and asserts it survives callback
  replacement; it keeps generation/count assertions. No production fix or
  weakened identity assertion was needed. [Exact driver delta](evidence/driver-changes.diff),
  [current source](evidence/ControlTests.swift.txt). Its old opening-push section was
  excluded so the five completed strict-overlap checks were **not repeated**.
- The copied Android SDK initially retained Counter's JNI package prefix and
  failed nativeIngressBeginHost lookup. The normal generated-project replacement
  from create.dart was applied to the **disposable copied C++ file**:
  Java_com_natively_counter_MainActivity_ → Java_dev_natively_bodymenu_MainActivity_.
  The rebuilt application then ran the input checks. No production signing or
  configuration change was needed. Earlier wrapper/package-config failures and
  full builds/xcresults remain in the external raw manifest, not claimed passes.

### Inspected visuals

These are actual production-host application captures, not independent reference
probes. Inspected: native menu bounds/placement, legible disabled/check states,
live avatar content and preserved single contextual background. They do not
replace the earlier matched native shape/transition comparisons.

| UIKit leading after scroll | UIKit checked avatar | Android body avatar reopened |
| --- | --- | --- |
| ![UIKit leading](evidence/ios-leading-after-scroll.png) | ![UIKit checked avatar](evidence/ios-checked-avatar.png) | ![Android checked avatar](evidence/android-body-avatar-reopened.png) |

Also retained: [Android AppBar avatar](evidence/android-appbar-avatar.png),
[native submenu](evidence/android-submenu.png), [disabled whole triggers](evidence/android-disabled.png),
[UIKit retained A callback result](evidence/ios-current-callback.png).
XCTest attachment manifests retain original test/device/timestamps. Initial blank
or in-transition Android captures are excluded as settled-appearance evidence;
their external originals remain indexed. No new appearance mapping was introduced.

## Reused acceptance and remaining limits

- **Reuse only:** all five completed eligible overlap sequences and accepted
  Android native keyboard comparisons in [eligible-overlap-keyboard.md](../remaining-acceptance-2026-11-05/eligible-overlap-keyboard.md).
  Earlier matched light/dark, native references, pressed/transition recordings,
  contrast, fitting, T1, R1/R2, reload/restart and TalkBack results remain valid for
  unchanged paths. [Read-only provenance verification](evidence/provenance-verifier-final.json)
  confirms 91 retained/447 raw artifacts, 55 unchanged probe entries and historical
  link/manifest repairs. Its old P1 verdict is historical, superseded by this approval.
- **Still unverified:** actual UIKit hardware-keyboard acceptance and deferred
  manual VoiceOver speech/rotor/focus restoration. Accessibility descriptions and
  matched delivery failures are not substitutes. These limitations are public.
- **Outside initial availability:** iOS 16–17.3 menu execution and a compliant
  direct native mapping. Numeric branching and a modern simulator do not establish
  either. No further environment access is requested.
- **Separate pending decision:** N1 is unimplemented. No navigation preparation
  or search authority correction was included.
- **Costs reused with limits:** the earlier matched release integration delta is
  770,420 APK bytes and predates body/submenus; 831,146 bytes is probe-only. Neither
  is a fresh final accumulated-release result. Prior bounded startup/memory limits
  remain in the implementation report. This admission correction adds no dependency;
  debug build/test durations are not startup measurements.

## Exact scope and commit verdict

[inventory.json](inventory.json) lists every continuation path, current hashes,
required dependencies, partial-file boundaries and exclusions. The historical
[accumulated inventory](../commit-review-resolution-2026-11-05/accumulated-commit-boundary.json)
remains a candidate map, not permission to take current files wholesale. P2/P3
accepted repairs and historical evidence were preserved.

**Availability correction: implemented and validated for the approved experimental
scope. Accumulated standalone menu commit: NOT READY until its concurrent Android
dependency boundary is resolved and the resulting exact isolated tree is validated.**
There is no remaining P1 older-iOS blocker for initial availability. Deferred
VoiceOver/keyboard checks permit only an explicitly experimental scope; they do
not establish full admission or Phase 15 completion.

Current menu changes depend textually on six same-host helpers extracted by the
concurrent Android task. [The accepted inventory](../commit-review-resolution-2026-11-05/android-dependency-inventory.json)
records the exact snapshot and seven mixed hunks. Separately accept/land that
reviewed dependency, or authorize isolation of menu hunks against the accepted
host; validate the resulting exported tree before a scoped commit. Whole-worktree
success does not prove a hypothetical extraction-free tree. Ongoing MenuItemButton
styling likewise requires partial selection or separate ownership approval.

No staging, commits, pushes, cross-chat messages or protected-file edits were
performed. Counter's Dart example, sample application, Xcode/signing, owner files
and concurrent host/style changes are excluded. Branch unchanged. Phase 15 open.

Reproduction: [commands.md](commands.md). Compact retained checksums and external
raw-output manifest: [manifest.json](manifest.json).

Flutter API verified: unchanged bounded MenuAnchor/MenuController and row API,
using the retained complete audit. Flutter baseline: 3.47.2 / Dart 3.13.2, framework
d3b14c876900e553bc736ca19295fc09e3853e8e. Intentional deviations: admitted native
runtime boundary, native presentation/layout and asynchronous observations;
existing bounded declaration/control semantics remain classified in the audit.
