# Android mutation host compiler limit

The correction consists of six private methods in the existing `NativelyAndroidHost`. The extraction is now present in commit `d786d1e` (committed by concurrent owner work, not by this task). This report completes validation against the current menu implementation without changing that implementation or Counter.

## Cause and correction

Ordinary scrolling updates the lazy-list ranges and invokes the same mutation method; it therefore triggers the compiler warning without menu interaction or hot reload. The fresh baseline logs show warnings interleaved with those range updates.

The transaction method combined publication admission, detached preparation, the ordered commit loop, item representations, AppBar representations and search association. Kotlin's generated collection operations and the large live-local scope enlarged DEX instructions/register movement. Disassembly counts show 13,531 instructions in the baseline main method versus 6,547 after extraction; `move-object/from16` falls from 3,653 to 960 ([opcode inventory](evidence/main-opcodes.json)). Together with the register reduction, this supports the diagnosis that one large generated scope amplifies the transaction's size. The seven methods together use 20,743 DEX units, below the original 25,472, rather than merely relocating an equally oversized method. The warning concerns generated method size, not Kotlin lines or the DEX method-count limit. ART's [compiler source](https://android.googlesource.com/platform/art/+/master/compiler/compiler.cc) treats `InsnsSizeInCodeUnits() >= UINT16_MAX / 4` as pathological and skips compilation.

The controlled baseline uses today's host with only the six helper extractions reversed, preserving today's menu changes. [The inverse script](evidence/inline.rb.txt) and [source manifest](evidence/source-manifest.json) record this setup. The baseline is not a historical checkout or the owner's old APK. The [supplied attachment](evidence/user-supplied-warning.txt) reports 23,454; the current controlled baseline measures 25,472. The literal 23,454 count was not reproduced in this fresh matched run; the same compiler warning recurs at 25,472 with current sources. Source/dependency changes mean literal sizes cannot be equated across those artifacts.

| Existing host responsibility extracted | DEX units | Preserved boundary |
| --- | ---: | --- |
| `validatePublicationAdmission` | 1,042 | Admission/held-root/boundary rejection before shadow mutation or native effects; immediate error return |
| `prepareDetachedControls` | 1,915 | Resource/menu/button/item preparation and original catches before validate-only exit and commit |
| `applyCommittedCommands` | 3,342 | Original single ordered command loop, branches, early failures and continue behavior |
| `applyPreparedItemControls` | 701 | Representation replacement, event rebinding and hosted sizing |
| `applyPreparedAppBars` | 1,127 | Ordered native menu items, current event authority, composed leading/title controls and hosted bounds |
| `associateSearchControls` | 414 | Owner/viewport/results/editor association before one-shot SearchActive operations |

`applyDecodedMutations` falls from **25,472 units / 137 registers to 12,202 / 88**, a 52.1% reduction. All 2,737 Natively Android methods were inspected; none reaches the 16,383-unit cutoff after extraction. The main method remains the largest. [DEX measurements](evidence/dex-metrics.json) and [measurement tool](evidence/method-sizes.rb.txt) provide compiler-level evidence, independently of runtime observations.

## Behavior and ownership

The extraction retains the original statement bodies, collection instances, existing catch scopes and phase order. The three status-returning helpers return the existing error immediately to the caller; no later phase runs after failure. Successful helper completion returns OK at the same continuation point. The command loop is extracted whole, preserving command ordering and its loop-local continue statements.

The main method still owns shadow validation, validate-only handling, actual commit, final hosted associations, button configuration, menu lifecycle, scroll/editor and pool finalization. Publication entry points, admission, acknowledgement and publication terminal/replay ownership remain with the same host. There is no new context allocation, coordinator, pipeline, lifecycle state or public API.

Existing abstractions inspected:
- `NativelyAndroidHost`: registry, mutations, publication, associations and event authority.
- `NativelyMeasurementHost`, button/item configuration and existing detached resource preparation.
- `NativelyAppBar`, `NativelyAppBarSearch`, page navigation/transaction/route owners and `NativelyNativeMenu`.
- CLI native-source generation and the earlier native-host extraction evidence.

Reason a new abstraction is necessary: none. Coupled registry/publication/navigation/search authority remains private in its existing owner. No production source file was added, so generated-project source inclusion remains the existing host copy; the manifest records the copied bytes.

Ownership analysis:
- Dart owns immutable configuration, mutation intent and current application closures.
- Natively owns validation, publication admission/acknowledgement, registry/native identity and current event registration.
- Android owns controls, focus, scrolling, navigation/presentation and active native interaction.
- Platform requirement being satisfied: keep the generated method below ART's pathological compilation cutoff.
- Why existing ownership is insufficient: it is sufficient; only private method boundaries change.

Flutter API verified: no Flutter-like public surface changed. Pinned baseline remains Flutter 3.47.2 / Dart 3.13.2. Intentional deviations introduced: none. No ABI, threading, package direction or ownership contract changed; no ADR amendment is needed.

## Fresh validation

The existing managed runtime was used, with Java 17 and the existing approved `emulator-5554` (Pixel_10_Pro, arm64 API 37). No emulator/simulator was created, no physical device used and no cross-chat coordination sent.

Both managed debug builds passed: [before](evidence/before-build.log.txt), [after](evidence/after-build.log.txt). The isolated generated application copied **all current Counter lib/assets bytes unchanged**, including `icon_button.dart`, and uses that same entrypoint. This avoids editing or building inside the owner's example/Xcode project. The manifest checks every copied file. The test observer operates real native input and inspects native owners on the UI thread; it does not inject mutations.

Native tests: baseline 317 tests, 315 passed, two failures; baseline focused NativeMenu tests additionally 10 passed. After extraction 327 tests, 325 passed, the same two failures. See [baseline results](evidence/before-unit-results.json), [after results](evidence/after-unit-results.json), [baseline test log](evidence/before-tests.log.txt), [focused menu log](evidence/before-menu-probe-build.log.txt), [after test log](evidence/after-tests.log.txt). The full test task therefore fails on both sides; it is not reported green.

The unchanged failures are `NativelyNativeRecyclingTest.canonicalRangeReplacementReusesAndScrubsCompatibleViews` (expected reused button differs) and `repeatedCompatibleRangeReplacementDoesNotAllocateAfterWarmup` (expected zero creations, actual one). They are outside this extraction and were not repaired.

Existing focused coverage runs through every responsibility: publication admission/staging/abort/terminal replay and whole-batch rejection in `NativelyAndroidHostTest` (123), detached preparation/measurement (23), committed mutations/decoder (31), item/control identity and events in the host tests, AppBar hosted subtree (5), search (11 plus 2 submit), native menu (10), navigation (45 page + 3 transaction + 6 fragment), nested scrolling (14). All these suites pass. Current callback authority is explicitly checked by `hostedButtonsShareConstructionRetainControlsAndRouteOnlyOneActivation`: it changes callback state from old to current, updates/reorders native items, verifies dispatch reaches the current callback, and asserts the same native controls remain. The [complete fresh case inventory](evidence/native-test-cases.json) records each case. The recycling limitations above remain explicit.

Dart: **180 passed** across [publication/mutation wire](evidence/ffi-tests.log.txt) (49), [engine/diff/flush](evidence/engine-tests.log.txt) (76), [native model](evidence/native-model-tests.log.txt) (48) and [runtime](evidence/runtime-tests.log.txt) (7). [Analysis](evidence/analysis.log.txt): no errors or warnings, five existing style infos. Production Kotlin follows existing formatting. The task report/source whitespace checks pass. Global diff checks identify two existing trailing-space lines in the concurrent `packages/natively_widgets/lib/src/app_bar.dart` (94–95); they were preserved. See [diff check](evidence/diff-check.txt).

## Runtime acceptance

The **same observer passes before and after**, using fresh launches and real touch input on the unchanged Counter copy:

| Observation | Before, PID 6671 | After, PID 7789 |
| --- | ---: | ---: |
| Ordinary scrolling gestures before callback/menu/reload interaction | 32 | 32 |
| Furthest consecutive row reached | Item 46 | Item 46 |
| Retained-node identity comparisons during scrolling | 1,220 | 1,224 |
| Loaded visible images / ordered labels | pass at every step | pass at every step |
| Original scroll/AppBar/toolbar/MenuItem/action-control object identity | retained | retained |
| Camera callback increases native route count; real back restores original route/owners | pass | pass |
| Instruction-limit warning, any method in fresh process | **42** | **0** |

Fresh retained process logs: [before](evidence/before-process.log.txt), [after](evidence/after-process.log.txt). Instrumentation outcomes: [before](evidence/before-scroll.log.txt), [after](evidence/after-scroll.log.txt). [Machine-readable summary](evidence/runtime-summary.json) preserves PIDs, counts and markers. All 32 scrolling steps occur before the first camera action; neither menu interaction nor hot reload occurs during them. Both runs return to the initial range, then execute camera/back callbacks and recheck retained identity. Scroll offsets after navigation differ slightly under actual Android input; this is not a pixel/scroll-performance comparison. [Before](evidence/before-scroll.png) and [after](evidence/after-scroll.png) screenshots show loaded list imagery/content at different scroll positions; they are not matched-position fidelity oracles.

Runtime disappearance is established for this exercised debug workload on this approved emulator, with independent DEX evidence that no Natively method reproduces the oversized-method condition. It is not a claim about every device/runtime. Actual hot reload was verified separately using the existing `counter_acceptance_main.dart` fixture in the external generated project, after the unchanged-Counter scrolling comparison finished. Forty real native Increment presses produced `Count: 40`. Changing only the copied fixture's label and sending the managed runtime's `r` command reloaded **1 of 210 libraries in 146 ms**. The same PID **8958** then displayed `Reloaded count: 40`; another real press produced `Reloaded count: 41`. No restart or application reset was substituted for reload. The native host DEX bytes are identical to the refactored scrolling APK ([provenance](evidence/hot-reload-native-provenance.json)).

Retained reload evidence: [CLI session](evidence/hot-reload-cli.log.txt), [fresh process log](evidence/hot-reload-process.log.txt), [summary](evidence/hot-reload-summary.json), [before-reload UI](evidence/hot-reload-count40.xml), [after-reload UI](evidence/hot-reload-after.xml), [subsequent callback UI](evidence/hot-reload-callback-after.xml), [before fixture](evidence/hot-reload-counter-before.dart.txt) and [after fixture](evidence/hot-reload-counter-after.dart.txt). There are **zero instruction-limit warnings for any method** in that fresh process. Only the external fixture copy changes for reload; owner Counter and Xcode hashes remain unchanged ([source checks](evidence/source-checks.txt)). Native object identity is observed directly during matched scrolling/navigation; the separate reload check observes state, callbacks and process continuity.

Observer setup failures are retained separately under `evidence/excluded`: detached AppBar wrapper selection, composed-title assertion and instrumentation idle-launch timing. These are not counted as product passes. An intermediate asynchronous-launch observer also retained the pre-activity placeholder host; the final observer waits for publication before capturing the live host. The final same-observer before/after runs both pass. The observer was corrected to inspect the mounted toolbar/native title and use an explicit launch/publication wait. Concurrent menu code and owner Counter were not changed to make the observer pass.

The leading-menu tap issue is separate and is not claimed fixed. These checks establish instruction-size reduction and the exercised behavior on this emulator, not all runtime/platform acceptance or an overall navigation/menu completion claim.

## Reproduction commands and scope

Run from the isolated generated project with managed Dart on PATH:

```sh
/Users/binemmanuel/Projects/natively\ \(antigravity\)/bin/natively build apk --debug -t lib/icon_button.dart
cd android
JAVA_HOME=/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home ./gradlew testDebugUnitTest -Ptarget=lib/icon_button.dart
JAVA_HOME=/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home ./gradlew assembleDebugAndroidTest -Ptarget=lib/icon_button.dart
adb -s emulator-5554 install -r path/to/matched/app-debug.apk
adb -s emulator-5554 install -r build/app/outputs/apk/androidTest/debug/app-debug-androidTest.apk
adb -s emulator-5554 shell am force-stop com.example.hostprobe
adb -s emulator-5554 logcat --uid=10236 -v threadtime -T 1 > process.log.txt
# In another terminal after install finishes:
adb -s emulator-5554 shell am instrument -w -r -e class com.natively.android.HostInstructionLimitAcceptanceTest com.example.hostprobe.test/androidx.test.runner.AndroidJUnitRunner
```

The observer is retained as [source text](evidence/HostInstructionLimitAcceptanceTest.kt.txt), outside production/generated source inclusion. The existing native-menu unit fixture was copied into the isolated generated unit-test folder for its focused execution. No permanent test dependency or production source was added.

Focused Dart command inputs (from the respective package directories):

- `natively_ffi`: publication_open_wire_test, publication_stage_wire_test, publication_publish_wire_test, publication_recovery_wire_test, menu_active_wire_test, navigation_wire_test, wire_encoder_decoder_test.
- `natively_engine`: diff_test, diff_equivalence_test, fake_host_test, native_item_diff_test, presentation_diff_test, engine_flush_test.
- `natively_native_model` and `natively_runtime`: full package test directories.

The required architecture/native-host/mutation/publication/runtime/testing specifications and relevant accepted ADRs were read before implementation. The earlier extraction review established that registry, publication and interaction authority should stay with their existing owner. The Flutter Zero gate remains `GATE: PASSED WITH ACCEPTED LIMITATIONS`. The task adds no public surface, layout semantics or reconciliation algorithm, so no new API admission/conformance assertion is made.

## Remaining limits

- Two pre-existing recycling assertions fail on both sides; the complete native suite is not green.
- The supplied historical count 23,454 was not reproduced literally in the fresh controlled baseline; today's same warning measures 25,472.
- Runtime coverage is the existing API 37 arm64 emulator and the exercised debug flows. Older Android runtimes and physical devices were not tested.
- Search/menu/hosted-subtree cases have fresh focused native regression coverage; no separate manual search/menu acceptance is claimed. The leading-menu tap investigation remains separate.
- Global diff checks report two concurrent AppBar documentation whitespace lines, preserved untouched. No staging, commits or pushes were performed by this task.

The original six-helper production correction is already in the current history via owner work. This final continuation adds evidence/reporting only and preserves all current concurrent menu/host edits. Temporary build/probe files live under `/Users/binemmanuel/.codex/tmp/natively-host-limit-20261106`; retained compact evidence is in this task directory. No Python scripts were added.
