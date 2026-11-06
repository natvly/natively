# ADR-0047 MenuAnchor implementation and acceptance — 4 November 2026

**D1–D4 implemented; not commit-ready. Older-iOS admission and remaining interaction acceptance are open. Phase 15 remains open.**

Latest lifecycle correction: [approved R1 implementation, rapid input, native comparison and updated acceptance matrix](rapid-reopen-2026-11-04/README.md). Fresh normal application checks cover26.4/27.0 and the explicitly authorized iPhone XS18.7.11 release build; Android adds actual overflow, keyboard and reload/restart checks. Full assistive traversal and16–17.3 admission remain open.

Latest fitting correction: [content-only toolbar fitting and matched native/input evidence](content-only-fitting-2026-11-04/README.md).
Implicit default/semantic-filled iOS icons and live avatars now reuse contextual
toolbar fitting; ordinary simple icons remain system items. Direct opening and
callback/controller semantics are unchanged. Android's host selector, prominent
glyph contrast and doubled-background corrections are preserved. F1 is rejected
and closed; F2 is unapproved and unimplemented. Fresh26.4/27.0 application/native
checks supersede the earlier occupied-target limitation for their focused cases,
not older-runtime/accessibility/overflow/reload acceptance gates.

The owner approved the bounded MenuAnchor amendment, including native controller observations, configured UIButton hosting, the edit-menu wrapper fallback and callback-controlled automatic overflow. D5 public element size was not approved. Approval provenance is recorded in [ADR-0047](../../../adr/0047-appbar-application-native-menus.md). This report distinguishes implementation, fresh production-host input, independent native references and unverified acceptance.

Branch remained `phase/15-theme-adaptive-design`, inspected HEAD `f98b218b2deb5e50b9140cb88ce71763717ddd91`. No branch switching, staging, commits, pushes, Python, new devices or cross-chat messages were used in this implementation continuation. Existing Counter Dart, sample application, Xcode and concurrent work were preserved. The broader worktree contains unrelated changes; the inventory below describes task-owned files/hunks only.

## Current API and behavior

[Complete working icon/avatar example](../proposed-api.md) and [actual Dart application fixture](application/main.dart.txt). The example was analyzed successfully; it uses dedicated widget classes for the avatar and extracted action.

- **No ordinary button has nativeMenu**, including IconButton default/filled/filledTonal/outlined, TextButton/default/icon and Button. There is no deprecated, hidden or internal Dart button-configuration input for it. Null onPressed remains disabled. MenuAnchor owns declaration Elements, native association and current callback authority. Ordinary enabled callbacks may call controller.open(), close(), or deliberately decline.
- MenuAnchor/controller and MenuItemButton/CheckboxMenuButton are a bounded experimental AppBar facade. One terminal existing button is eligible through transparent component composition. No arbitrary structural wrapper, additional gesture layer, standalone row rendering or second navigation coordinator.
- Flat direct declarations only: nonempty plain Text labels, supported leading Icon resource/direction/color for MenuItemButton, nonnull application-owned bool for CheckboxMenuButton. Null row callback disables that row. Checkbox selection passes the inverse of the **current** bool to the current callback. closeOnActivate=true only. Grouping/application submenus, arbitrary leading controls, tristate, shortcuts, custom placement and full MenuStyle/ButtonStyle are not admitted in approved D1–D4.
- Existing trigger styling remains available. Explicit Icon.color projects supported native image tint. Omitted tint uses native defaults; rebuilding without color clears it. No invented size/style field or D5 exposure. Clearing menuChildren dismisses/prevents opening; later content does not replay an old open request.
- An open native menu may retain labels, ordering, icons, checks, theme or disabled decoration as a snapshot. Both native and Dart selection validation consult current owner, membership, publication and enabled state. Callback replacement remains current; removal/re-addition does not revive a retired token. Native interaction is not continuously overwritten by Dart.
- isOpen/onOpen/onClose are asynchronous native observations. Open requests do not optimistically set true. Duplicate live requests are harmless. Approved R1 permits a fresh explicit request on the same retained visible UIKit17.4+ button after matching native dismissal starts; UIKit may accept or refuse it, without queuing or retry. Older configuration completions cannot close an accepted replacement. Other-owner/search requests remain refused. Detached open is a development error, detached close harmless. closeChildren is an intentional attached-only no-op for the flat application hierarchy; close dismisses the entire UIKit wrapper too.
- External controllers attach once. Replacement/teardown retires authority and resets observations without calling disposed application callbacks. Compatible updates preserve controller/declaration/native button identity and composed avatar State. Trigger replacement publishes its detached false observation to builder dependents in the same ordinary inherited rebuild.

Flutter API verified: MenuAnchor's complete 19-entry surface; MenuController's complete relevant public members; MenuItemButton's 17 parameters, enabled/state/diagnostic members and all 26 styleFrom parameters; CheckboxMenuButton's 15 parameters and relevant public members. Earlier complete IconButton/TextButton/PopupMenuButton audits are reused. Every baseline entry has an explicit admitted/deferred/not-admitted classification in [menu-anchor-surface.md](../api-compatibility-review-2026-11-04/menu-anchor-surface.md), with [baseline source inventory](../api-compatibility-review-2026-11-04/baseline-audit.md).

Flutter baseline: **3.47.2 / Dart 3.13.2**, framework `d3b14c876900e553bc736ca19295fc09e3853e8e`.

Intentional deviations: native asynchronous observations, native motion/placement/sizing and checked affordances, whole-trigger eligibility for programmatic opening, idempotent/occupied request rules, flat declarations rather than arbitrary rendered rows, real-bar anchoring in overflow and UIKit's extra wrapper activation. These are approved bounded semantics, not full Flutter menu compatibility. The pinned Flutter oracle separately verifies ordinary null-disabled behavior and checked/disabled row intent; it does not prove native lifecycle timing.

## Concrete platform mapping

| Source/runtime | Implemented mapping | Evidence/limitation |
| --- | --- | --- |
| Android visible, declared API24+ | Existing View → official Material3 DropdownMenuPopup, DropdownMenuGroup, DropdownMenuItem / CheckableDropdownMenuItem; public position provider and existing AppBar-owned passive ComposeView | Actual application input on API36. API24 floor not exercised here. Native components own fitting, insets, Back, focus, accessibility and motion. |
| Android overflow | Plain AppCompat trigger invokes current ordinary callback once; requested Expressive menu uses the actual attached Toolbar | D1–D4 regression coverage and reused independent native handoff input. Full replacement-facade overflow runtime matrix remains open. Parent overflow never reports application isOpen. AppCompat and Expressive visuals differ. |
| UIKit visible >=17.4 | Initially configured retained UIButton; public performPrimaryAction with temporary primary-menu flag during authorized request | Actual application icon/avatar input on26.4; latest final Dart observation correction rebuilt afterward, runtime rerun blocked by occupancy. Public menu configuration/willDisplay/willEnd call super. |
| UIKit visible16–17.3 | UIEditMenuInteraction on the actual button; one non-inline UIMenu wrapper | Implementation/build complete. **Actual older-runtime application execution remains a hard gate.** Executing the related overflow path on26.4 is not older-runtime acceptance. |
| UIKit More >=16 | Plain current native UIAction invokes callback once; authorized edit-menu wrapper uses actual UINavigationBar | Fresh application More → wrapper → application submenu → selection, plus callback decline, on26.4. Extra activation accepted. No hidden anchor/private More geometry. |
| UIKit <16 or old host | Capability0/1 does not admit this facade; caller must choose an explicit alternative | No exception solely for newer API absence and no silent action loss. Host capability2 is required; unsupported facade use fails clearly in development. |

Android native popup content entry/disposal is observed through public Compose lifecycle; rejected-before-entry requests have no fabricated callbacks. UIKit uses public willDisplay/willPresent and matching native configuration/dismissal completion. Source removal/reset disposes through existing owners. Native identity, rather than focus or a Dart timer, matches completions. UIEdit interruption before willPresent is not fully runtime-accepted; no speculative replay/retry mechanism was added.

Apple [menus HIG](https://developer.apple.com/design/human-interface-guidelines/menus), Material [menu guidance](https://m3.material.io/components/menus/overview), public UIKit and pinned MDC/Compose evidence informed this mapping. Guidance is distinct from availability: pinned MDC Views lacks the new Expressive component; an Expressive theme on ordinary DropdownMenu is insufficient. Flat UIKit edit-menu probes did not preserve needed checks/icons, whereas the native wrapper submenu did on26.4. The [official-source Compose assessment](../../app_bar_native_menu_compose_assessment_2026-11-03/README.md) and [two-decision native probes](../api-compatibility-review-2026-11-04/two-decisions-probe/README.md) remain the exact reference ledger. Their earlier direct-submenu overflow proposal is superseded by approved callback-controlled D4.

## Existing abstractions and ownership

Existing abstractions inspected:
- `_ConfiguredButtonElement`, `_ButtonConfiguration`, hosted content projection and AppBar envelope/slots in text_button.dart, icon_button.dart, native_subtree_host.dart and app_bar.dart.
- Ordinary Element.updateChildren, inherited dependencies, compatible widget/State identity and existing root queueMutation/isCurrent/event invalidation.
- Native publication/action gates, NativelyAndroidHost/NativelyAppBar and NativelyIosHost native menu descriptors/presenters, image resolution and teardown/reset.
- Canonical MutationBatch codecs, Dev/FFI dispatch, existing capability query/measurement and runtime event deferral.

Reason a new abstraction is necessary:
- Existing ordinary buttons cannot own menu declarations or become enabled through a null callback. The approved MenuAnchor/controller provides declarative association and imperative native intent. Restricted row Elements reuse ordinary reconciliation and existing descriptor/token validation. They create no native row Views or structural LayoutNodes.

Ownership analysis:
- Dart owns: application content, checked state, current callbacks, ordinary button enabled state and whether to request opening.
- Natively owns: one association, declaration continuity/token validation, current publication/eligibility, capability negotiation and delivery through existing commit/event paths.
- Native platform owns: presentation source fitting, drawing, size, placement/insets/edge avoidance, selection visuals, motion, focus, keyboard/accessibility behavior and dismissal.

Platform requirement being satisfied: public native menu opening requires a real attached native source; lifecycle comes from actual presentation and matching dismissal. UIKit button configuration must be present from initial hosting without replacing the native button at opening.

Why existing ownership is insufficient: existing presenters already own interaction, but the rejected ordinary-button extension could not express callback-controlled composition, programmatic requests or observed lifecycle independently. The additions connect those existing owners; no second renderer, navigation coordinator, command acknowledgement/retry queue, focus inference or desired-state replay was introduced.

## Exact implementation inventory

Paths below are relative to the repository root. New files are marked **new**. Existing concurrent changes outside the listed purpose are excluded.

| Files | Task-owned responsibility |
| --- | --- |
| packages/natively_widgets/lib/src/native_menu.dart **new** | Approved facade, declaration Elements, association/controller lifetime, validation/projection, current selection/lifecycle authority and inherited observation. |
| packages/natively_widgets/lib/src/text_button.dart | Part registration; associated scope lookup on existing button Element, initial configured hosting, MenuAnchor-owned menuAnchor wire projection and existing event delegation/teardown. No menu property on ordinary configuration inputs. |
| packages/natively_widgets/lib/src/icon_button.dart; native_control.dart | Eligible initial hosting and existing native event authority/lifecycle delivery. |
| packages/natively/lib/natively.dart | Export only approved facade names, without old NativeMenu/NativeMenuItem/element-size API. |
| packages/natively_widgets/test/app_bar_native_menu_test.dart **new** | Two-platform mapping regressions for disabled ordinary controls, current callbacks/keys/removal, controller observations/teardown/replacement, native identity/avatar State and invalid/unadmitted usage. |
| packages/natively_native_model/lib/src/mutation.dart; lib/natively_native_model.dart | Add/export MenuActiveMutation as a one-shot existing-button request. |
| packages/natively_ffi/lib/src/wire/{protocol,encoder,decoder,measurement_decoder}.dart; src/transport/{bindings,ffi_measurement_transport}.dart | Canonical command/event/capability negotiation; same transport semantics. |
| packages/natively_layout/lib/src/intrinsic_measurement.dart; packages/natively/lib/src/ffi_measurement_service.dart | Additive existing host capability value, no layout dependency on native presentation. |
| packages/natively_ffi/test/menu_active_wire_test.dart **new**; configured_button_measurement_wire_test.dart | Literal wire validation, malformed payload and capability framing. |
| packages/natively_engine/test/support/fake_native_host.dart | Exhaustive command support in existing test fake. |
| native/android/src/main/kotlin/com/natively/android/NativelyNativeMenu.kt **new** | Reused descriptor parser/projection and AppBar-owned official Compose presenter, actual View/bar source and public composition disposal. |
| native/android/src/main/kotlin/com/natively/android/{NativelyAndroidHost,NativelyAppBar,NativelyHostValidation,NativelyWireDecoder}.kt | Existing owner/event validation, plain overflow activation and approved command/lifecycle/selection path. |
| native/android/include/natively_android.h; src/main/cpp/natively_android_jni.cpp | Additive existing event/capability/command registration; no new transport entry point. |
| native/android/tests/NativeMenuTest.kt **new** | Descriptor, authority/validation and host contract tests. |
| native/ios/Sources/NativelyIos/{NativelyIosHost,NativelyIosHost+Validation,NativelyMeasurementHost,NativelyWire}.swift | Retained UIButton/menu hooks, actual bar edit fallback, native completion identity, validation, command/events and capability. |
| native/ios/include/natively_ios.h | Additive existing boundary constants/capability. |
| native/ios/Tests/NativelyIosTests/NativeMenuTests.swift **new**; NativelyIosTests.swift | Native descriptor/measurement/validation regressions and existing host behavior. |
| examples/counter/android/{settings.gradle.kts,app/build.gradle.kts} | Only Compose compiler/plugin, build feature, dependency and compileSDK37 required by shared-host compilation. |
| examples/counter/android/app/src/test/kotlin/com/natively/android/NativelyAndroidHostTest.kt | Exhaustive command encoder branch only. Counter Dart and Xcode untouched. |
| packages/natively_cli/test/create_test.dart | Generated-project dependency/configuration/source registration assertions. Existing create copies Counter templates and shared native sources; no second dependency-registration mechanism. |
| docs/adr/0047-appbar-application-native-menus.md; docs/{SUPPORTED_SURFACE,API_FIDELITY,PLATFORM_CAPABILITIES,FFI_ABI,ROADMAP}.md | Scoped approval/experimental behavior, complete API audit links, runtime boundaries and open Phase15 evidence. Existing unrelated sections preserved. |
| docs/tasks/app_bar_native_menu_2026-11-03/{README,proposed-api,api-audit}.md; api-compatibility-review-2026-11-04/{README,menu-anchor-surface,menu-anchor-adr-proposal,two-decisions}.md; implementation/ | Current examples/classifications, historical labeling, source/evidence/report. Historical proposals remain provenance only. |

The current native framing is **ABI8**, not the ABI5 typo in the historical proposal. Opcode0x10 has exactly17 payload bytes: existing buttonID u64LE, owner u64LE and active u8(0/1). Internal version2 menuAnchor JSON carries positive signed-64-range owner as16 lowercase hex digits. Selection remains8token bytes; lifecycle9owner+bool bytes. Capability appBarMenuVersion2 is required. There is no new native view type, FFI entry point or measurement record. Ordinary-button menu configuration/validation paths are removed; native descriptor validation remains MenuAnchor-owned.

### Dependencies and generated builds

Android-host-only `androidx.compose.material3:material3:1.5.0-beta02` resolves Compose1.12.0. Official menu API status/experimental annotations are recorded in the completed assessment; the beta artifact is not called stable. CompileSDK37, AGP9.1.1 built-in Kotlin and Compose compiler plugin2.4.0, Gradle9.3.1/JDK17; retain min24/target36. No Kotlin Android plugin replacement, application signing change, Dart Compose dependency or Compose Navigation.

The normal generator copies Counter Android build templates and all registered native sources. Generated APK and iOS simulator builds passed through the managed Natively runtime, including final Dart observation fix. Counter shared-source Android native checks passed. No Counter/sample Dart or Xcode project edits were required for this slice. Managed tool warnings recommending later Gradle/AGP/Kotlin versions are preserved; they are not build failures and no unrelated upgrade was made.

## Validation ledger: fresh versus reused

Logs are under [evidence/](evidence/); [artifact hashes and original source paths](evidence/artifact-manifest.json). Counts overlap and must not be summed as independent tests.

| Check | Result and scope |
| --- | --- |
| Full widgets | **1,163 passed**, final source, including ordinary controls/search/composition coverage. |
| Focused MenuAnchor | **14 passed**, both declared platform mappings; current callbacks/checked/disabled/clear, async observations, inherited lookup, terminal-key replacement, controller replacement, invalid requests/capabilities and compatible avatar State/native identity. |
| FFI; engine+FFI | **151 passed** focused package regression run; earlier combined **254 passed**. Canonical literal command checks **2 passed**. |
| CLI create/command runner | **13 passed**. Only create dependency/source assertions are menu-task changes; CLI build.dart, command_runner/asset tests contain concurrent work and are not claimed here. |
| Pinned Flutter oracle | **1 passed** using pinned3.47.2, independent ordinary disabled and checked/disabled row semantics; [retained source](application/flutter_menu_oracle.dart.txt). |
| Android native | **3 passed**, generated fixture using production native host sources. |
| UIKit native | **4 passed**, selected package tests on authorized26.4 before occupancy. |
| Generated projects | Managed final debug APK, iOS simulator build and release APK passed. iOS deployment target15 compile proves guarded API availability, not16–17.3 runtime behavior. |
| Analysis | Public examples clean. Focused production analysis has **five informational lints** in existing text_button.dart import ordering/unbraced hosting loop; no errors/warnings. Surrounding concurrent/unrelated formatting left intact. Earlier no-issue log is point-in-time only. |
| Actual Android app | Existing approved emulator5554/API36; Dart/production hosts: pointer icon/avatar, disabled Export/whole trigger, D-pad/Enter, checked action, replacement current callback while menu open, Back, repeated opening and owner removal. Final event log shows generation0 then generation1 callback exactly once and owner=false/avatar disposal. No UiAutomation endpoint touched. |
| Actual UIKit app | Authorized26.4: **three separate tests passed** (native menu flow, controller/overflow, appearance). Icon/avatar selection/check/disabled state, callback replacement, action removal/clear, decline, More wrapper/submenu, visible programmatic close, owner removal/restore, search entry, RTL, light/dark and AccessibilityXXXL. |
| UIKit accessibility | XCTest elementDetection/trait audit in appearance test completed without recorded audit limitation; disabled native row/button assertions. This is not full VoiceOver traversal/speech/focus restoration acceptance. |
| Reused independent native references | Compose/AppCompat assessment screenshots/movies/input and UIKit public-controller/edit-wrapper probes establish component behavior. They are **probes**, not replacement-API implementation acceptance. |

Runtime UIKit captures precede the final private inherited-observation correction; final code builds and Dart tests passed afterward, but a fresh UIKit runtime rerun is blocked by the occupied target. No runtime acceptance is inferred solely from those builds.

### Inspected visuals and motion

[Android icon](evidence/android-icon.png), [avatar](evidence/android-avatar.png), [RTL](evidence/android-rtl.png), [larger text/320dp app window](evidence/android-large-narrow.png), [menu dark brightness](evidence/android-dark.png) and [owner removed](evidence/android-owner-removed.png) were inspected. Native rows fit the app window; the narrow AppBar truncates its title/avatar content through existing native hosting. The Android brightness fixture changes only process resources: its menu is dark while the Dart app background stays light, so this is not claimed as full-app dark-theme transition acceptance. No global emulator density/font/theme setting changed.

[UIKit light/avatar](evidence/ios-light-avatar.png), [dark](evidence/ios-dark.png) and [AccessibilityXXXL](evidence/ios-large.png) were inspected. UIKit owns glass, icon/check arrangement, disabled tint, wrapping and large native text. No forced equal geometry or sizing adjustment was introduced. Controller attachments preserve More parent, wrapper and application submenu states.

Fresh actual production-host [Android opening/Back/avatar motion](evidence/android-motion.mp4), [contact sheet](evidence/android-motion-contact.png), and [UIKit final-mapping More/wrapper/submenu/selection motion](evidence/ios-fallback-motion.mp4), [contact sheet](evidence/ios-fallback-motion-contact.png) were inspected. The latter is a51s–65s trim of the final implementation recording `/tmp/natively-menu-anchor-ios-final-fallback.mov`; it replaces the earlier pre-adjustment probe movie as application fallback motion evidence. It shows parent handoff, extra activation, native submenu appearance and selection/dismissal. It does **not** establish programmatic wrapper/submenu close or older-runtime acceptance.

Independent native comparisons: [AppCompat versus official Expressive](../../app_bar_native_menu_compose_assessment_2026-11-03/evidence/comparison.png), [Expressive motion](../../app_bar_native_menu_compose_assessment_2026-11-03/evidence/expressive-motion.mp4), [AppCompat motion](../../app_bar_native_menu_compose_assessment_2026-11-03/evidence/baseline-motion.mp4), and [UIKit native probe evidence](../api-compatibility-review-2026-11-04/two-decisions-probe/README.md). Matching checks, disabled rows and icons have distinct native treatments. These references establish appearance/interaction precedent, not pixel equality across platforms. Settled screenshots do not substitute for motion/input.

## Measured integration costs

Matched generated Android release APKs, identical default Dart fixture hash `d4311f6ac558b20b204b919c4efc469b7e05c0101e571eae6357682fffaeb44c`, same release settings/signing/applicationID, baseline host versus final integrated host/build configuration:

| Measurement | Before | After | Difference |
| --- | ---: | ---: | ---: |
| APK bytes | 21,133,163 | 21,903,583 | **+770,420 bytes (+3.65%)** |
| Cold am-start TotalTime median |246ms (5 valid)|203.5ms (4 valid)| Small unpaired sample; no speedup claim |
| Idle total PSS median |36,600KiB (5)|37,949KiB (5)|+1,349KiB |

[Final size/hashes](evidence/release-cost.json), [managed release build](evidence/release-build.log), [startup/memory raw samples](evidence/startup-memory.txt). Before APK SHA `0ffd688e711942ec56283ce75830e085e655bfb091422c24eb9adcf81bcdc674`; after final SHA `9b43945e57a537151c1add3a3192874ee06e4b8646d32a0fbd98f5d74311216b`.

The size includes the required SDK/build integration, not an isolated pure-library estimate. It is distinct from the assessment's **831,146-byte probe delta**. Startup uses own-package force-stop then am-start-W and process meminfo after2s, existing API36 emulator, no cache/system reset. One after launch reported UNKNOWN/0 because its activity was already running; it is excluded from cold timing. The PSS table retains all five and therefore is a bounded idle observation, not a paired regression proof. Timing is not first-frame/first-interactive, and the default fixture does not open a menu: lazy Compose opening allocation, sustained memory/leaks and iOS performance remain unmeasured. Measurements precede the final private Dart observation-only correction; the final APK was rebuilt and its measured byte size is unchanged. No unrelated optimization was attempted.

## Failures retained and corrections

- **Confirmed in-scope defect:** terminal trigger-key replacement reset controller.isOpen but left builder-dependent observation stale. The added two-platform regression failed first. Scheduling ancestor setState during child reconciliation violated framework dirty-build rules; replacing the inherited widget during update violated widget identity. Those failed attempts were discarded. Final fix reads the controller through existing inherited dependency and publishes terminal retirement in the same scope rebuild. All14 focused and1,163 widget tests now pass. Failed/corrected logs are retained with explicit names; no assertions were removed to allow incompatible button behavior.
- Android callback-update fixture initially asserted a particular D-pad-focused row. Native focus can select either enabled row. Events show the **current generation1 callback once**, including successful checked selection. Failed focus assertions remain; they are fixture assumptions, not stale-action failures. A scroll helper omitted native scroll offset and refused an offscreen coordinate; the subsequently inspected own-app screenshot provided the actual owner-control location, and owner-removal input passed.
- First Android large/narrow screenshot had no popup because the fixture omitted the native window origin. It is excluded; corrected actual popup/input capture is retained. Earlier process-resource override crashed before presentation; its original fixture log remains under `/tmp/natively-menu-integration-20261103/`. No production platform workaround was added.
- UIKit fallback-close fixture's5s timer expired before slow XCTest wrapper lookup. The subsequent attempt reached another task's UIKit probe and stalled on its accessibility session. This chat interrupted only its own xcodebuild process, then stopped simulator operations. [Occupied target capture](evidence/occupied-ios.png), failed log and zero-tests run are retained. A `TEST SUCCEEDED` run executing0tests is **not counted as a pass**. Wrapper/submenu programmatic close and retained-update portions remain unaccepted.
- An accidental direct stock-Flutter release build failed because PlatformDispatcher lacks FlutterZero hot-restart hooks. Preserved as unmanaged-tool fixture failure; normal managed Natively release build passes. No runtime ownership/API workaround was introduced.

## Reproduction and remaining acceptance

Task-owned generated fixture root: `/tmp/natively-menu-integration-20261103/menu_acceptance`. Copy [main.dart.txt](application/main.dart.txt) as its lib/main.dart after normal `natively create`; build using the repository CLI **managed runtime**, not stock Flutter. Its timers only schedule test application updates; there are no production presentation timers. [UIKit UI tests](application/MenuInputTests.swift), Android [input](application/android_final_input.rb), [owner input](application/android_owner_input.rb), [motion](application/android_motion_input.rb) and [configuration fixture](application/android-configuration-fixture.patch.txt) preserve reproduction. Read script comments/viewport assumptions before rerunning; the final-input script retains failed focus assertions for provenance, not a claim that it exits successfully. Authoritative passing event/output files are linked above. Do not launch tests on an occupied device or let tooling create/clone one.

Local checks: from respective packages run `dart test` for natively_widgets and natively_ffi; engine/CLI selected suites as logged. The oracle uses pinned Flutter3.47.2. Native Android test source is copied into the disposable generated test source set; use its Gradle `testDebugUnitTest --tests com.natively.android.NativeMenuTest`. UIKit package selected tests used the already-approved26.4 destination with parallel testing disabled. Normal `natively build apk` and `natively build ios --simulator` produce the final generated builds; the release comparison uses `natively build apk --release`. Never run device commands from this recipe without checking current authorization/occupancy.

Remaining gates:
1. **Actual Natively application on iOS16–17.3**: visible and More wrapper/checks/icons/disabled rows, decline, programmatic wrapper/submenu close and teardown. No installed authorized runtime exists. Deployment target compilation,18+, and fallback execution on26.4 do not satisfy this.
2. Complete wrapper/submenu programmatic dismissal, retained callback/removal/disable while open, interrupted-before-entry presentation and focus restoration. The owner subsequently authorized both existing modern simulators for this chat; the [focused background follow-up](ios-background-2026-11-04/README.md) adds fresh production-host input and native regressions on26.4/27.0. It does not complete this separate controller/fallback matrix. The earlier occupied-target failure remains historical evidence.
3. Android TalkBack and full UIKit VoiceOver traversal/activation/focus restoration; D-pad/Enter and bounded XCTest accessibility audit are partial input evidence. Do not alter another task's accessibility settings/session.
4. Full facade automatic-overflow/visible transition matrix on Android, theme changes while open, production reload/restart runtime input and older Android floor. Unit/native lifecycle/canonical transport checks and existing broader search/overflow tests do not replace these application acceptance cases.
5. Any separate Phase15 completion requirements remain independent. No stable/full Flutter menu admission, full accessibility acceptance or commit-readiness claim follows from this report.

**Commit-readiness verdict: NOT READY.** Independent implementation/checks are complete to the extent above, with confirmed in-scope observation defect corrected. The owner-required older-iOS gate and remaining runtime interaction matrix must be resolved first. An actual iOS16–17.3 runtime/device prerequisite still requires authorization. The modern targets were subsequently made available by the owner. No architecture or public API change beyond D1–D4 is proposed to bypass the remaining gates.

The [4 November background correction](ios-background-2026-11-04/README.md) extends the existing toolbar-background ownership classification to default glass and clearGlass, preserving native feedback, avatar decoration and ordinary neighboring shared groups. It includes failing-before coverage, fresh34-test native runs on each modern runtime, actual Dart application input and independent UIKit visual/transition comparisons. No public API, Dart, Android or ABI change is introduced by that correction.
