# Native host split — extraction and validation

2026-11-02. Starting revision: `3169472a8d474e36950071bd6f6a4166248908bb`,
branch `phase/15-android-page-transition`.

**Stage 1 is committed as `3286b2f`; Stage 2 extraction and final validation are complete.**
Three owner-approved prerequisite commits repaired verified baseline defects
separately: `3fc55c5` (ABI/Android assertions), `3664869` (non-UIKit compilation),
and `df63f67` (keyboard and root/environment assertions). No runtime behavior is
being redesigned by extraction.

The baseline sections below retain the failures and setup corrections in order;
use the stage result summaries for the current validation verdict.

## Checkout and protected work

The search/publication work is committed in `d8bf40b`; the reviewed Android
leading/overflow slice is committed in `3169472`. Both host files, relevant wire
code and tests were clean at the start. The test-only repair is committed as `3fc55c5`; the separately approved
non-UIKit compilation repair is committed as `3664869`. Stage 1 starts from prerequisite revision `df63f67`.

Existing owner changes, excluded from this task:

- `examples/counter/lib/icon_button.dart`
- `examples/counter/ios/Runner.xcodeproj/project.pbxproj` — existing source-entry
  reordering; no required registration was removed. A future extraction must add
  only its own registration hunks.
- `docs/reports/appbar-widget-composition-assessment-2026-11-02.md`
- `examples/counter/android/java_pid22472.hprof`
- `examples/counter/assets/sitting 1.png`
- `examples/counter/lib/form_page.dart`

Protected SHA-256 values, identical at initial inspection and final baseline
inspection:

```text
4b7085b5c632a0b33b5c03d454913562ba17889ba03e4cfe2fa2322405944384  examples/counter/lib/icon_button.dart
cd44e4a5524b9c12a4ee318c36577da3efa1efea2fb10227773ea8a2eabb5aa7  examples/counter/ios/Runner.xcodeproj/project.pbxproj
```

The owner's example already has trailing whitespace at line 110; the global
working-tree diff check reports it. It was not edited to satisfy a packaging
check.

## Responsibility and registration inventory

| Host | Starting/current lines | Responsibilities found |
| --- | ---: | --- |
| `native/ios/Sources/NativelyIos/NativelyIosHost.swift` | 9,426 | Insets/ensure-visible values; UIKit label/editors; frame scheduler; scroll animation/view; non-UIKit stubs; gesture/event/environment values; host registry, shadow validation/application, publication holds/releases, navigation/search association, properties, resources, events and teardown |
| `native/android/src/main/kotlin/com/natively/android/NativelyAndroidHost.kt` | 5,652 | Event/environment values; selectable text/editor; host registry and publication validation/application, navigation, recycling, environment observations, mutation application, AppBar/search association, properties, decoration/images, text/input and events |

Existing abstractions inspected:

- iOS: wire/measurement hosts, AppBar search, page navigation/navigation
  transaction, ingress store and text-style resolver.
- Android: wire decoder/measurement host, AppBar/envelope/search, page/navigation
  transaction, route/sheet/owner fragments, scroll view, decoration drawable,
  density and text-style resolver.
- Tooling: generated-project creation, fixture-selection metadata and native
  package/application runners.

Reason new files may be necessary: existing standalone editor, scrolling and
environment declarations currently live inside the host files. Coherent source
files could move those declarations without adding owners or runtime objects.
The completed baseline permits Stage 1 extraction; the Stage 2 state-access and
visibility plan below was written before method extraction. This inventory does
not authorize broad private-member exposure.

Source inclusion:

- SwiftPM discovers `Sources/NativelyIos` through `native/ios/Package.swift`.
- The example Xcode project explicitly lists native Swift file references and
  Sources build entries. New Swift files require narrow registrations there.
- Android's example source sets include the canonical native Kotlin directory
  and native resources; separate Kotlin-file entries are unnecessary.
- The existing create command copies the SDK/native source tree and rewrites
  the template's native paths for generated projects. Its Xcode project copy
  must include any new Swift registrations; successful SwiftPM compilation alone
  will not establish generated-project inclusion.

Ownership analysis:

- Dart owns widget configuration, reconciliation identity and structural layout.
- Natively owns the existing registry, translation, validated publication,
  transport and approved navigation responsibilities.
- UIKit/Android own native controls, editing, interaction and presentation.
- Platform requirement being satisfied: none is being changed; this task is
  source organization only.
- Why existing ownership is insufficient: no ownership deficiency was identified.
  Keep the existing owners and their state. Do not add collaborators to force a
  source split.

## Fresh baseline results

The original Dart/Android/macOS baseline below was collected before source edits
at the starting revision. iOS package results were collected after the separate
test-only prerequisite commit; native production sources were still unchanged.
Resource-heavy checks were sequential. No physical device or emulator was
operated. Logs/build products remain under
`/tmp/natively-host-split-20261102`; compact diagnostics are retained in
[baseline-failures.txt](baseline-failures.txt).

| Selection | Fresh result |
| --- | --- |
| Framework, package-local `dart test` | 55 passed |
| FFI, package-local `dart test` | 135 passed, 1 failed — stale ABI header expectation |
| Native model, package-local `dart test` | 48 passed |
| Runtime, package-local `dart test` | 7 passed |
| Widgets, package-local `dart test` | 1,096 passed |
| Scoped analysis of those five packages | Exit 2: 4 warnings, 26 infos; no analysis errors |
| Android `testDebugUnitTest` | 296 executed: 295 passed, 1 failed — stale post-update containment assertion |
| macOS `swift build` including non-UIKit stubs | Failed compilation; defects below |
| iOS package tests, 26.4 | 193 passed, 0 failures; one clipboard test explicitly deselected after its system-permission prompt blocked the initial run |
| iOS package tests, 27.0 | 193 passed, 0 failures; identical selection with the same clipboard test explicitly deselected |
| Per-fixture RunnerTests / Android application checks | Scene-backed native selection running; stale keyboard-policy assertion found, described below; Android applications pending |
| Generated-project builds | Fresh warm generated iOS build passed; Android pending |

No test skips were reported in the completed Dart/Android test summaries. The
Android build additionally reports normal `NO-SOURCE`, `UP-TO-DATE` and Kotlin
configuration-check `SKIPPED` tasks; those are not skipped test cases. There is
no post-refactor result or behavioral-equivalence claim.

An initial combined Dart invocation from the workspace root was unsuitable for
two package-relative widget fixtures. Their missing-file errors were invocation
errors, not production failures. Both cases passed when the complete widget
suite was rerun from its package directory. A first incorrect managed-runtime
executable path also failed before running tests and was corrected. Neither is
counted as a framework defect.

### Reproducible toolchain and selections

Verified managed runtime ID:
`0.1.0-c61ae743ad8c7cf5ebd3152dd62442708f9987c7-f98b486b54eb4fa6237be0c29842fd0ef5c76412`.
Use its `flutter-zero/bin/dart`, not an assumed runtime-root `bin/dart`.
Pinned Flutter Zero revision is `c61ae743ad8c7cf5ebd3152dd62442708f9987c7`;
Dart reports `3.15.0-37.0.dev`. The managed runtime integrity check passed.

Run `dart test` separately with each of the five package directories as working
directory, following `tool/verify.dart`. Scoped analysis was:

```text
dart analyze packages/natively_framework packages/natively_ffi packages/natively_native_model packages/natively_runtime packages/natively_widgets
```

Android, from `examples/counter/android`:

```sh
JAVA_HOME=/opt/homebrew/Cellar/openjdk@17/17.0.14/libexec/openjdk.jdk/Contents/Home \
  ./gradlew testDebugUnitTest --no-daemon --max-workers=2 \
  '-Dorg.gradle.jvmargs=-Xmx2G -XX:MaxMetaspaceSize=1G'
```

macOS, from repository root:

```sh
swift build --package-path native/ios \
  --scratch-path /tmp/natively-host-split-20261102/macos-package
```

Xcode reports `27.1`, build `27A9275`. Available target simulators were verified:
iOS 26.4 iPhone 17 Pro Max `21D1D23A-4F67-45D6-8002-4522F9BC3403` and
iOS 27.0 iPhone 18 Pro Max `394B2939-328F-412D-9199-74C45E9164E6`.
The package executions below used these exact destinations; no application-level
or generated-project execution is implied by their availability.

### iOS baseline selection and permission interruption

Both runtime runs use SwiftPM scheme `NativelyIos`, the verified destination
above, `-parallel-testing-enabled NO`, and
`-skip-testing:NativelyIosTests/NativelyIosTests/testClipboardCAbiFunctions`.
Each runtime executed **193 tests with zero failures**, including the search,
publication, navigation, editor, scrolling, resource and fitting package tests.

The first unrestricted 26.4 run stopped making progress inside
`testClipboardCAbiFunctions`. A simulator screenshot established the cause:
the system displayed **“xctest would like to paste from xctest”**, with Allow
Paste / Don't Allow Paste choices. This was a test-runner permission prompt,
not a failing clipboard assertion. That run was interrupted (exit 75), and its
log/result bundle and screenshot were retained under the temporary evidence
root. Available computer-use surfaces did not expose this Simulator window.
No test or production clipboard code was changed to obtain a pass.

The subsequent package selections explicitly exclude this one blocked case;
they must not be reported as a complete unrestricted package pass. Real-scene
clipboard coverage through the classified application runner remains pending.
Logs: `ios-26-4-baseline.log`,
`ios-26-4-baseline-without-clipboard.log`, and
`ios-27-0-baseline-without-clipboard.log`, with corresponding result bundles.

For subsequent application checks, reuse the repository's classified runners:

- `tool/test_generated_ios.dart --app <generated-app> --simulator <udid>
  [--results <dir>] [--only <selection>]...`; inspect `--list` and
  `tool/src/ios_acceptance_selection.dart` before selecting fixtures.
- `tool/test_generated_android.dart --app <generated-app> [--results <dir>]
  [--only <selection>]...`; inspect its selection metadata and verify the
  designated emulator's identity before any input.
- `tool/test_ios_navigation.sh` uses `IOS_SIMULATOR_ID` and forwards xcodebuild
  arguments to its deliberately selected navigation package.
- `tool/accept_generated.sh <android|ios> --warm` owns normal generated SDK
  source/build integration. Do not substitute a single demo entry point for all
  fixture-dependent RunnerTests.

Recent committed leading/overflow reports were inspected for selection context.
They cover focused native/application behavior, not the complete baseline above;
their historical passing results are not relabeled as fresh refactor evidence.

## Separate prerequisite repairs and pending proposal

### 1. FFI test contract drift

`packages/natively_ffi/test/wire_encoder_decoder_test.dart:554` expects header
ABI **7** in `CORRECT_SCROLL_OFFSET is a relative 17-byte record`; the encoder
emits **8**. This is established against the accepted contract, not inferred
solely from current output:

- `docs/FFI_ABI.md`, “ADR-0026 retained-exit OPEN manifest (mutation ABI 8)”
  requires exactly matching ABI 8 independently of search/measurement versions.
- ADR-0026 records the owner-approved ABI 8 change.
- Dart's protocol constant and both native decoder constants are 8.

Implemented in test-only commit `3fc55c5`: assert the independently specified header version 8;
retain the literal 17-byte record length, opcode, identity, relative delta and
round-trip checks. Preceding ABI 7, future ABI 9 and unknown ABI 99 explicitly
retain decoder rejection coverage. No production framing changed. The complete
FFI suite passes all 136 tests after the repair.

### 2. Android containment test contract drift

`examples/counter/android/app/src/test/kotlin/com/natively/android/NativelyAndroidHostTest.kt:1916`
expects the grandparent of Toolbar to be AppBarLayout after a medium/large
update. The same test's initial assertion already accounts for the persistent
row: Toolbar → row → CollapsingToolbarLayout → AppBarLayout. After updating the
size it uses the older, one-level-shorter hierarchy.

ADR-0041's accepted retained-native-leading-sibling amendment explicitly pins
the persistent row inside CollapsingToolbarLayout and retains Toolbar. The
observed grandparent is correctly CollapsingToolbarLayout; changing production
to satisfy this assertion would contradict that approved structure.

Implemented in test-only commit `3fc55c5`: verify the complete approved row/container/host
relationship after the update and the retained row/Toolbar/item identities,
without forbidding replacement of the medium/large container. The complete
Android native unit suite passes all 296 tests after the repair, with no test
skips. Existing row, Toolbar and bar-item identities are asserted independently.

### Committed prerequisite verification

Commit `3fc55c5` (`test: align ABI and AppBar baseline assertions with accepted
contracts`) contains exactly the two test files above, with 23 insertions and
16 deletions. Full staged diff inspection and scoped whitespace checks passed.
The protected example/project hashes remained identical. No production or
report files were included in this test-only commit.

After committing, the affected wire file passed all **23** tests again, and
`NativelyAndroidHostTest.appBarEnvelopeMountsCollapsingLayoutAndKeepsIdentity`
passed again through `testDebugUnitTest --tests <fully-qualified-method>`.
The preceding complete repaired suites passed 136 FFI and 296 Android tests.
Logs: `ffi-prerequisite.log`, `android-prerequisite.log`,
`ffi-prerequisite-committed.log`, `android-prerequisite-committed.log` under
the temporary evidence root specified above.

### 3. Approved macOS non-UIKit compile prerequisite

The clean scratch build fails in the unmodified host:

- `SearchResultsReleaseProof` at 2888–2890 names UIKit-only
  `NativelyAppBarSearch` outside a UIKit guard.
- The child-insertion path at 6635 also names that UIKit-only type outside a
  guard. The closure diagnostic at 6658 may be secondary; confirm after fixing
  the type errors rather than changing closure ownership speculatively.
- The bundled-image path at 4818 uses `UIImage(named:in:compatibleWith:)`, but
  the non-UIKit image stub exposes only `init(named:)`.
- Reset at 9185 writes `UIView.accessibilityElementsHidden`, absent from the
  non-UIKit stub.

Owner approval: repair only UIKit guards and existing compile stubs, verify both
macOS and iOS compilation, and commit separately before extraction.

Implemented separate repair: restore conditional-compilation coverage of existing
UIKit-only search declarations/branches, supply only the missing stub surface
required by existing calls, then rebuild macOS and check UIKit compilation.
Do not add a working search implementation on macOS or alter iOS behavior.
This is not a pure file move and must not be concealed in either refactor commit.

### Analysis debt

Warnings are three redundant non-null assertions in
`packages/natively_widgets/lib/src/native_control.dart` (1017, 1018, 1041) and an
unused import in `test/unopened_same_slot_replacement_test.dart:1`. The 26 infos
are style lints. They are existing debt, not a reason to reformat unrelated
files during the extraction. The strict repository-wide verification pipeline
uses fatal infos; no claim that this checkout is analysis-clean is made.

## Exit status

No files have moved; line counts and visibility remain unchanged. ABI, public
semantics and ownership were not changed. Neither stage is validated or
committed. The remaining baseline/application/generated checks must still run
after the macOS prerequisite verification; passing historical evidence alone
cannot establish equivalence of a future extracted snapshot. No push, PR,
physical-device operation or Phase 15 completion occurred.

The repaired macOS scratch build passed (42.72 seconds). The proof type and its
hold property are UIKit-only; the search insertion branch is guarded and returns
after the same operations. Common scroll/general insertion remains unchanged.
The non-UIKit stubs add only the existing bundled-image initializer signature
and accessibilityElementsHidden (initially false). No validator was bypassed.

The corresponding iOS Simulator package build also passed (`ios-macos-repair-build.log`).
Commit `3664869` contains only this prerequisite: two UIKit guards (proof storage
and the search insertion branch), the missing image-initializer stub, and the
existing view stub's accessibility-hidden property. The guarded insertion branch
returns after the same search operations; the ordinary insertion path is unchanged.
No macOS search implementation was added.

The fresh warm generated iOS baseline build passed through `tool/accept_generated.sh
ios --warm` (68.8-second Xcode build), with self-contained copied SDK sources and
no source-checkout path dependency.

### 4. Scene-backed keyboard-policy baseline assertion

The fresh generated `main.dart` native Runner selection reaches
`testEnsureVisibleUsesRealUIKitOffsetAndTemporaryRange`. It sends literal
`keyboardDismissBehavior = 1`, but asserts `.interactive`. The observed
`.onDrag` is the accepted behavior: ADR-0017's owner-approved explicit-interactive
amendment specifies 0=manual, 1=onDrag and 2=interactive. This is a stale
expectation, not evidence of a native scrolling defect. The test also protects
ensure-visible offset/temporary-range behavior; that coverage must remain.

Proposed separate test-only prerequisite: assert `.onDrag` for the existing
request, apply literal 2 to the same node and assert `.interactive` with retained
identity, then keep the existing reveal assertions. Owner approval was received and the separate repair is committed as `df63f67`;
its focused checks passed before extraction.


## Stage 2 extraction plan (written before method extraction)

Keep the existing host classes, all stored state and all mutation-pass ordering.
The following groups need no stored host state and have coherent responsibility
boundaries:

| Platform / target | Group and state access | Required visibility |
| --- | --- | --- |
| iOS `NativelyIosHost+Validation.swift` | Existing property-type validation and its transform/gradient/blur/action-group helpers; values and native measurement/search validators only; no registry or mutable host state | `validatePropertyType` and `appBarGroupLengths` become internal because existing callers remain in the host; helpers used only inside the group remain private |
| iOS `NativelyIosHost+AppBarContent.swift` | Existing compact/expanded subtitle projection, partial subtitle attributes and title-attribute construction; no stored state | `applyAppBarTitle` becomes internal for its existing host call; existing internal static subtitle entry remains internal; private subtitle helper stays private |
| Android `NativelyHostValidation.kt` | Existing type/event predicates and serialized transform/gradient/blur predicates; no host state | Existing private member functions become internal top-level functions; no host member visibility changes |

Deliberately retain registry/shadow validation, publication, native mutation
application, event dispatch, navigation, search association, resource lifetime,
text-input state and scrolling coordination in the hosts. Their private coupling
is valuable; this task does not justify exposing that state or manufacturing
collaborator objects. Android property validation remains in the host: its font
symbol validation uses the host context. Do not turn that dependency into a new
parameter or widen the context merely to move the method.

New iOS files require SwiftPM discovery plus narrow example PBX reference/group/
Sources entries. The generator already copies those canonical sources and source
registrations. Kotlin source sets discover the new file without registration.
No wire, public API, ownership, scheduler, event order or mutation order changes.

Validation: compare moved method bodies mechanically; review each import,
visibility, conditional-compilation and registration change. Run the same package,
macOS, generated-project and selected application checks used for Stage 1, then
the task's broader Dart/analysis baseline on the final snapshot. Keep clipboard
permission exclusions and external-input skips explicit and consistent. Any
baseline repair must remain separate from extraction commits.


### 5. Scene-backed environment-direction assertion

The selected publication test correctly retains an RTL route but incorrectly
expects environment byte 132 to become RTL too. `d848a292` explicitly fixed that
feedback on 2026-10-24: direction comes from the host root, not route chrome.
`testRouteEnvironmentDirectionIgnoresChromeForcedOnItsContainer` independently
protects the same distinction. The proposed test-only correction establishes
LTR at the host root, asserts LTR environment input and separately keeps the RTL
route assertion. The owner approved this test-only correction and an RTL-root counterpart. Commit `df63f67` makes the root explicitly LTR, checks the RTL route separately, then checks RTL and restored-LTR root inputs. Production has not changed.

The native Runner selection was interrupted at the clipboard test without a
completion. Six cases explicitly skipped for absent external gesture input; no
skip is a pass. The search interrupted-opening scene regression passed. Full
per-fixture application and clipboard coverage remain separate from this partial
run. Temporary native.log preserves the complete selected test output.

## Additional test-only prerequisite completed

Owner approval on 2026-11-02 covered the stale keyboard-policy and route/environment
assertions. Commit `df63f67` changes only RunnerTests and the focused Dart keyboard
suite. Fresh validation: 14 Dart keyboard/capability cases passed; both scene-backed
Runner regressions passed on iOS 26.4 (2 tests, no skips). The keyboard case now
checks literal 1=onDrag, literal 2=interactive, retained scroll identity and the
host capability export. The Dart suite proves manual/onDrag need no interactive
capability and interactive rejects absent/unknown capability. The RTL case checks
explicit LTR and RTL host roots without changing route chrome direction.

The fresh generated Android warm build also passed: debug APK, unit tests and
androidTest APK assembly. Its isolated project has no source-checkout dependency.
The complete 70-case Runner native selection is being rerun with the known
clipboard-permission blocker explicitly excluded; that exclusion is not a pass.


## Scene-backed baseline selection and input setup

The 70-case native `main.dart` selection (clipboard excluded) produced 63 passes,
six explicit external-gesture skips and one theme-driver failure. That theme
case requires settings changes after its readiness marker; running it without
those inputs is not a product regression. A focused driven run changed light →
dark → light, then contrast and content-size category at the declared markers.
It passed on iOS 26.4 and restored the initial dark/normal-contrast/large settings.
The larger selection's finished test summary was retained; its lingering
xcodebuild process was terminated after completion, so that invocation is not
reported as a clean command success.

The correct per-fixture application selection passed route presentation and
withheld-PUBLISHED recovery. The first managed-AppBar input driver stopped before
input because its historical screenshot directory did not exist. The missing
`/tmp/natively-ios-managed-appbar-20261013` directory was created as test setup;
no test assertion or production source was changed. That failed run is retained
separately from the corrected rerun.

Corrected iOS application setup: both managed-AppBar observer/driver outcomes
passed. The IconButton observer/driver passed, as did the two route/publication
fixtures: six intended outcomes in total, no skipped outcomes in the corrected
per-fixture baseline.

Android baseline: canonical main 14/14, rich leading 1/1 and environment 1/1
passed. IconButton's visual driver rejected its animation-disabled precondition
before exercising the flow. The corrected setup explicitly enables native
animations, retaining the original global setting for restoration. This is a
fixture precondition; no assertion, native animation or production setting was
changed. The failed precondition evidence remains in the baseline logs.


## Stage 1 extraction and review

Files group existing standalone responsibilities; no new owner or runtime object
was introduced:

- Swift: `NativelyTextControls.swift`, `NativelyScrolling.swift`,
  `NativelyPlatformStubs.swift`, `NativelyEnvironmentEvents.swift`.
- Kotlin: `NativelyTextControls.kt`, `NativelyEnvironment.kt`.

Mechanical body comparison against `df63f67` passes for every moved group and
both remaining host bodies. New wrappers/imports preserve the original UIKit /
non-UIKit branches. Kotlin imports are the existing imports needed by the moved
editors; the original host imports are retained. SwiftPM and Kotlin source-set
discovery need no changes. The example needs four Swift source registrations;
the generator copies the same registered canonical sources.

Complete Stage 1 visibility inventory:

- Both mutually exclusive `NativelyRuntimeFrameScheduler` declarations change
  from file-private (`private`) to module-internal; the host still owns their use.
- `NativelyScrollView.endStatusBarScrollToTop` changes `fileprivate` to internal
  for its existing host call across the file boundary. The first iOS extraction
  build caught this access error before any tests; the failed build is retained.
- `finishAnimation` remains `fileprivate` alongside its animator. No other
  visibility, method body, ordering, ABI or public declaration changes.

Host line counts after Stage 1: iOS 6,898; Android 5,216. The prerequisite macOS
repair accounts for the difference between the initial iOS count and the
pre-extraction 9,434 lines.

Corrected Android baseline application setup completed all 21 intended outcomes:
17 canonical AppBar/main outcomes, two route preparation cases, one results
lifetime case and one page/sheet removal case. Original animation scale (`null`),
dark appearance and font scale 1.0 were restored. Setup failures remain recorded,
not counted as product failures or successful checks.


Fresh Stage 1 native/package/generated results: macOS build passed, iOS package
193/193 on each of 26.4 and 27.0 (the same clipboard exclusion), Android 296/296,
and fresh isolated generated iOS and Android builds passed. Generated Android
also ran its native unit suite and assembled instrumentation tests. Three new
files had their extracted separator blank line at EOF removed; no type body was
formatted or changed. This is the only whitespace difference beyond new file
wrappers. Compact results and mechanical equivalence checks are adjacent JSON.

The example SHA-256 is unchanged. Removing only our four new registration lines
per Swift file from the working project reproduces the original protected project
bytes/hash exactly. Only those additions are staged; owner reorderings remain
unstaged. Application checks are still pending at this point in the record.

### Stage 1 application validation and driver diagnosis

All six iOS application outcomes passed through the correct per-fixture runner.
Android's 17 canonical AppBar/main outcomes and two route-preparation outcomes
passed. The first results-lifecycle invocation reached generation six and
controller replacement, then failed in the input driver at
`SearchResultsLifecycleAcceptanceTest.kt:64`: it waits for an accessibility node,
performs a second independent lookup and force-unwraps a null result. The stack
points to the final `tap("Close search")` at line 203. Correlated logcat ends with
`RESULTS_LIFETIME_TAP Replace controller` and the lookup exception, with no final
Close tap event. This failed invocation is not a successful lifecycle check.

The unchanged focused results-lifecycle rerun passed. This is an explained driver
lookup race, not an assertion failure or evidence that a delivered Close action
was lost. No test expectation, production source or delay was changed. The
original log, XML and logcat remain under the task's temporary evidence directory;
the final application result summary identifies the successful selected outcomes.

Stage 1 application selection is now complete: six iOS outcomes and all 21
Android outcomes passed, with the explained first driver failure retained
separately. Android page/sheet removal passed after the results-lifecycle rerun.
No selected outcome was skipped. Native animations, appearance and font settings
were restored. Stage 1 is ready for its local extraction commit.


## Stage 2 extraction inventory

The prewritten plan above was implemented after Stage 1 commit `3286b2f`.
Swift validation and AppBar title/subtitle attribute projection moved into
`NativelyIosHost+Validation.swift` and `NativelyIosHost+AppBarContent.swift`.
Android type/event and serialized-value predicates moved into
`NativelyHostValidation.kt`. Mechanical comparison matches all moved method
bodies and both remaining hosts, allowing wrappers, visibility, Kotlin dedenting
and removal of the terminal separator blank lines only.

No stored state moved. Swift's `appBarGroupLengths`, `validatePropertyType` and
`applyAppBarTitle` become module-internal for existing cross-file host calls.
Their private local helpers stay private. Android's twelve existing private
member predicates become internal top-level functions: `isScrollType`,
`isSupportedViewType`, `isEditableTextType`, `isSelectableTextType`, `isTextType`,
`isAnyTextType`, `isButtonType`, `isContainerType`, `isValidEventForType`,
`isSupported2dTransform`, `isSupportedGradientDescriptor` and
`hasOnlyNormalBlurStyles`. All have remaining host callers; no state or host
member was exposed. No new public declarations, API, ABI, collaborators,
scheduling, event or mutation-pass ordering was introduced.

Source registration adds the two Swift extension files through the existing
PBX mechanism; Kotlin and SwiftPM continue normal source discovery. Final host
sizes are iOS 6,304 and Android 5,144 lines. Keeping the stateful remainder together
is intentional: publication, navigation, search association, registry and mutation
application have private coupling; moving them would require exposure or new
objects outside this task.

## Final validation and packaging (2026-11-03)

The final native snapshot passed the same selected package/build checks as Stage 1:
macOS non-UIKit build; 193 iOS package tests on each of 26.4 and 27.0; 296 Android
unit tests; isolated generated iOS simulator build; generated Android debug build,
unit suite and instrumentation-test assembly. The clipboard package exclusion is
unchanged. See [Stage 2 native commands/results](stage2-native-results.json).

All five package-local Dart suites passed on the final snapshot: framework 55,
FFI 136, native model 48, runtime 7 and widgets 1,100. The four additional widget
cases compared with the initial 1,096 belong to the separately committed
keyboard-capability prerequisite. Analysis exits 2 with the **identical** four
warnings and 26 infos, zero errors; it is not reported as clean analysis. See
[Stage 2 Dart results](stage2-dart-results.json).

Both generated projects contain byte-identical copies of the final host and
extracted support sources. All six new Swift files have normal project source
registrations; Kotlin source-set discovery includes all three new Kotlin files.
No generator change or source-checkout dependency was needed. See
[generated-source proof](stage2-generated-source-proof.json). These builds use
normal generated-project integration, not a SwiftPM-only substitute.

Mechanical comparison against Stage 1 `3286b2f` matches each extracted method
body and both remaining hosts after only the documented wrappers, visibility,
Kotlin indentation and terminal separator normalization. See
[Stage 2 equivalence](stage2-equivalence.json). Complete source diffs were reviewed
with move-aware Git output. No declaration body or host state was redesigned.

### Public semantics and ownership

Existing abstractions inspected and reused: native host classes/registries,
existing editor and scroll types, property validators, AppBar projection helpers,
SwiftPM/source sets, Xcode source registration and generated-project runners.
Reason for new files: group existing declarations/methods by responsibility; no
new runtime abstraction or owner was necessary.

Dart still owns configuration, reconciliation and structural layout. The existing
Natively host classes still own registry state, validated mutations, publication,
resource lifetime and approved navigation responsibilities. Native platforms
retain editing, focus, scrolling, presentation and interaction. No state moved,
no validate/apply/associate pass changed order, and no ABI, event or threading
contract changed.

Flutter API verified: no Flutter-like public class, constructor or parameter was
changed by extraction. The existing pinned Flutter 3.47.2 API audits remain the
applicable evidence; this refactor adds no Flutter-equivalence claim.
Flutter baseline: 3.47.2 (unchanged).
Intentional deviations: no new deviation; all existing experimental, unsupported
and runtime-limited mappings remain unchanged. Phase 15 remains open.

Scene-backed final validation on iOS 26.4 completed the same 70-case selection:
63 regular passes plus the separately system-settings-driven theme pass; six
external-gesture cases explicitly skip. No failures. The exact selection,
clipboard exclusion and skip names are recorded in
[runner-selection.json](runner-selection.json), with counts in
[Stage 2 scene results](stage2-scene-results.json). The theme driver changed
light/dark, increased contrast and larger text after the test's readiness signal,
then restored the captured original settings. The long managed-results comparison
passed after exercising its UIKit/Natively combinations; a progress screenshot
showed no system prompt. It was not a hung or skipped test.

### Complete non-move production inventory

- Stage 1 file headers reuse Foundation and conditional UIKit imports for text
  controls/environment declarations. Scrolling and non-UIKit stubs use Foundation,
  CoreGraphics and conditional CoreText/QuartzCore imports. Existing UIKit versus
  non-UIKit declaration guards remain mutually exclusive. Kotlin headers repeat
  the package and imports required by the moved editor/environment declarations.
- Stage 2 adds Foundation/CoreGraphics/conditional UIKit imports and extension
  wrappers around the existing Swift host methods; the AppBar extension is UIKit
  only. Kotlin adds its package declaration and removes the old class indentation.
- Visibility changes are exactly the Stage 1 and Stage 2 lists above. Existing
  public declarations retain their names and access. No new public declaration is
  introduced. Separator blank lines at extracted file endings were trimmed.
- Xcode receives four registration lines per new Swift file (24 total across six
  files). SwiftPM and Kotlin retain source discovery without generator changes.
- Original host imports remain. There are no other production changes beyond
  these wrappers, access adjustments, indentation and source registrations.

The extracted files were visually reviewed for coherent grouping. Existing bodies
were not reformatted; their semantic whitespace remains intact. The small
AppBar-content extension is separate because its UIKit availability and title /
subtitle projection form one existing responsibility. No host state is exposed
merely to move the remaining coupled methods.

Final iOS application validation passed all six intended outcomes through the
per-fixture runner: router presentation, withheld-publication recovery, managed
AppBar inspection/input and icon-button AppBar inspection/input. There were no
skips or failed invocations in this final application run. Android validation
uses only the reverified `Pixel_9_Pro`, API 36, `emulator-5554`; no physical device
is authorized or used by this task.

### Final application results and commit boundary

All 21 selected Android application outcomes passed on the final snapshot:
17 canonical AppBar/main outcomes, two route-preparation cases, results
close/reopen with disposal, and page/sheet search removal. Unlike Stage 1, the
final results-lifecycle invocation passed first time; the explained Stage 1 driver
failure remains preserved separately. No final application outcome was skipped.
See [Stage 2 application results](stage2-application-results.json).

The fixture import closure contains 13 committed, unchanged application files;
it does not import the protected owner example, untracked form page or personal
asset. Generated projects use copied native sources and normal registrations.
The staged native sources are byte-identical to those used in final validation.
The staged Xcode project contains only the required registration additions; the
owner's unrelated entry reorderings remain outside the index.

Final protected-content checks reproduce the original example hash. Removing
only the 24 added registration lines for our six Swift files reproduces the
original Xcode-project hash byte-for-byte. No wholesale restore occurred. All
other initially unrelated files remain uncommitted and unchanged by this task.
Android motion scale returned to its original absent (`null`) setting, font scale
1.0 and dark appearance. iOS system-settings changes were restored by the scene
driver. No simulator clones were created, no physical devices operated and no GPU
configuration changed. Rebuildable outputs and full logs remain under the task's
named temporary directory; no shared caches or owner recordings were deleted.

Only explicit native source/registration, concise source-layout documentation,
task-report and compact JSON selection/results files belong to the Stage 2 commit.
No generated binaries, builds, caches, recordings or owner assets belong in it.
The three prerequisite repairs are separate commits, not hidden in extraction.
Stage 1 and Stage 2 both preserve ownership, ABI 8, public semantics, event order,
threading, retained native identity and existing guards.

### Limits of this validation

This is a behavior-preserving extraction verdict, not complete platform or
Phase 15 acceptance. The package clipboard test and scene clipboard test were
excluded for the documented system permission issue. Six external-gesture scene
cases explicitly skipped with the same baseline selection; they are not passes.
The analysis warnings/infos remain pre-existing. Historical feature acceptance
and pinned API audits are reused only for unchanged contracts; no new universal
visual, accessibility, physical-device, older-runtime or Flutter compatibility
claim is made. No push or PR is part of this task. Phase 15 remains open.
