# Stage 2 — first TextButton implementation evidence

Date: 2026-10-11. Branch: `phase/15-theme-adaptive-design`. Unchanged HEAD:
`f4b632bbb8a37bf8331cd4c0690ff579116c078f`; no staging or commit.

**COMPLETE for the owner-approved experimental direct-plain-Text subset.**
[ADR-0037](../../adr/0037-button-content-projection-and-native-fitting.md) A–F and
its narrow UIKit fitting amendment are Accepted. Approval is separate from
G1–G7 passing evidence. The [implementation record](../stage_2_text_button_implementation.md)
contains owners, source mapping, public limitations and stopping rules;
[ledger](checks/test-and-gate-ledger.json) separates final selections, overlapping
regressions, original failures and unverified later capabilities.

## Final passing selections

| Layer | Distinct passes | Evidence / counting boundary |
|---|---:|---|
| Deterministic affected Dart | 70 | 30 new + 40 legacy; overlapping service cases counted once, no whole-repository claim. |
| iOS native unit, genuine UIKit simulator | 18 methods | Ten new + eight legacy. Fourteen-method core plus four disjoint new methods; final eight legacy rerun after shared source change counted once. |
| Android native unit, existing Robolectric SDK 34 harness | 20 methods | Eight new + 12 legacy; genuine API 36 public-runtime evidence below is separate. |
| Pinned Flutter oracle | 1 test | Constructor/key/Widget? child/disable/current callback semantics; does not compare native geometry or Material painting. |
| iOS shared public runtime | 1 flow / 2 cooperating methods | Hosted native observer + external XCUI driver, each final selection passes; 16 observations / 15 input screenshots. |
| Android shared public runtime, API 36 | 1 test | Zero failures, 12.694 seconds; entered method, genuine uncovered measured input, all 16 phases / 12 native observations. |

Dart final selections:

- [Wire/cache](checks/dart-button-wire-cache-corrected.txt): 14 cases = six v3
  golden/validation + five configured-cache + three legacy service.
- [Service mapping](checks/dart-button-service-mapping-3.txt): four cases = one
  new + those same three service regressions. Add only one distinct case.
- [Projection/order/failure](checks/dart-projection-6.txt): 12 cases, running the
  actual unchanged engine/dirty queue with independent measurement values.
- [Bootstrap context/recovery/lifecycle](checks/dart-context-3.txt): four cases.
- [Public API](checks/dart-public-api.txt): two cases, including 11 compilation
  fixtures inside one case; fixtures are not 11 additional tests.
- [Classic cache/intrinsic](checks/dart-legacy-cache-intrinsic.txt): 22 cases;
  [standalone Text/generic controls](checks/dart-legacy-native-controls.txt): nine;
  [legacy measurement wire](checks/dart-legacy-measurement-wire.txt): six.

iOS final native selections:

- [Core fit/allocation/foreground](checks/ios-fitting-foreground-corrected.txt):
  14 methods, zero failures ([summary](checks/ios-fitting-corrected-summary.json));
  six new plus the eight precise legacy Text regressions in ADR-0037.
- [v3 native wire](checks/ios-button-wire-2.txt): one new method
  ([summary](checks/ios-button-wire-2-summary.json));
  [native contrast/focus eligibility](checks/ios-contrast-focus-first.txt): one
  ([summary](checks/ios-contrast-focus-first-summary.json)).
- [Context ingress](checks/ios-admission-4.txt): one method passes in a mixed run
  whose admission method crashes; [summary](checks/ios-admission-4-summary.json)
  remains Failed overall. This is context evidence only. The later
  [admission/preparation](checks/ios-admission-6.txt) method passes independently
  ([summary](checks/ios-admission-6-summary.json)).
- After the final shared measurement change, [eight legacy Text methods](checks/ios-legacy-text-final.txt)
  pass again ([summary](checks/ios-legacy-final-summary.json)), counted once.

Android final native selections:

- [Independent fit/density/state/bounds](checks/android-fitting-first.txt): three
  new methods; [wire and ten legacy Text methods](checks/android-button-wire-first.txt):
  11 ([XML](checks/android-button-wire-tests.xml)).
- [Actual attached focus + remaining two Text regressions](checks/android-focus-and-text-regressions.txt):
  three ([XML](checks/android-focus-and-text-regressions-tests.xml)).
- [Retained resource/foreground parity](checks/android-retained-parity-5.txt): one
  ([XML](checks/android-retained-parity-5-tests.xml));
  [Phase A admission/preparation](checks/android-admission-5.txt): one;
  [native context ingress](checks/android-context-ingress-4.txt): one.
  Each selected final Gradle test task executes and succeeds; absent XML captures
  are not fabricated. Intermediate failed XML/logs are retained separately.

## Native fitting and foreground findings

[Allocation comparison](checks/ios-allocation-comparison-3.txt) preserves the
original compressed-target/self-constraint observation and the actual-target /
required-priority alternative. Both yield configured UIButton preferred size,
not restrictive allocation. At font 14: 82.33333333333333 × 31; at 28:
134 × 47.666666666666664. The owner-authorised amendment uses that valid native
information with existing Dart constraint application. Independently configured
controls verify natural, 180 × 60, 20 × 12 and 24 × 16 actual bounds, native title
viewport/truncation, label and hit bounds. Tiny controls may have zero-width title
viewports; readability/adequate touch-target size is not asserted. Detached queries
remain synchronous/pure and do not allocate registered views.

[Foreground diagnosis](checks/ios-foreground-diagnosis.txt) separates initial base
input from UIKit's real scheduled update and resolved title representation. The
corrected configuration supplies enabled foreground immediately and then follows
`setNeedsUpdateConfiguration`/`configurationUpdateHandler`, without manual handler
invocation. Highlight keeps native alpha, disabled drops the override, and clear
restores native tint. Independent reference controls follow the same approved
policy. Final core/native/public selections verify retained identity and parity.
Synthetic high contrast cannot create a palette. UIKit's plain controls are not
focus-eligible in this fixture, matching reference; Android proves real attached
focus, without adding a public FocusNode contract.

## Shared public-runtime evidence and environments

The same [Dart entry point](../../../example/counter/lib/text_button_demo.dart)
uses private widget classes, actual Theme/MediaQuery, Router/NativeApp and Scaffold.
[Public API audit](checks/flutter-api-audit.json),
[oracle template](../../../tool/flutter_button_oracle/text_button_test.dart.template),
[oracle dependency resolution](checks/flutter-oracle-pub.txt) and
[oracle pass](checks/flutter-public-oracle.txt) use Flutter 3.47.2 / Dart 3.13.2,
revision `d3b14c876900e553bc736ca19295fc09e3853e8e`.

One iPhone 17 Pro simulator, iOS 26.0 / 23A343, arm64,
`A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B`; Xcode 27.0 / 27A266a,
iPhoneSimulator27.0 SDK. [Native environment](checks/native-test-environment.json)
retains initial run metadata; [public build](checks/ios-public-build.txt),
[hosted observer final](checks/ios-mounted-test-2.txt)
([summary](checks/ios-mounted-final-summary.json)) and
[XCUI driver final](checks/ios-ui-test-2.txt)
([summary](checks/ios-ui-final-summary.json)) pass.
[Native attachment manifest](ios-public/native/manifest.json) preserves 16 records;
[input attachment manifest](ios-public/input/manifest.json) preserves 15 screenshots.
The driver taps current measured uncovered native bounds, including disabled and
covered-page positions. Compatible native button ID 7/parent/sibling identities
remain; removal clears handler/event and detaches the native object.

One responsive existing API 36 control:
`Natively_Phase15E_Pixel9Pro_API36_Control_20261011`, serial `emulator-5562`,
arm64-v8a Google Play ps16k image; automatic graphics, actual ANGLE/Vulkan
SwiftShader renderer. Before Counter, boot completes and unrelated Settings
responds ([hierarchy](checks/android-settings-control.xml)).
[Environment record](checks/android-test-environment.json) distinguishes session
pre-run health observations from the later snapshot where the emulator is no
longer available. No AVD data/settings, snapshots or graphics configuration were
changed. [App build](checks/android-public-build-2.txt),
[instrumentation build](checks/android-instrumentation-build.txt),
[complete test](checks/android-public-test.txt),
[logcat](checks/android-public-logcat.txt),
[observations](android-public/observations.json) and
[removed screenshot](android-public/removed.png) preserve the real JNI/Dart flow.
Instrumentation status 1 enters the method, status 0 completes it; final Android
instrumentation code -1 accompanies `OK (1 test)` and is normal success.

Both flows assert all 16 shared phases: old callback once/current twice, disable/
re-enable, rename, font 14 → 26, red → native-default clear, local scale 1.5,
local dark appearance, native page cover/return, removal and final completion.
Each compares independent native fitting with the actual constrained rectangle.
One accessible button has the projected semantics label and no separately
registered accessible label. The public scale is local MediaQuery configuration;
no OS text setting was changed. Reuse unchanged accepted system-scale provenance
from Phase 15A. No physical-device/all-version coverage is claimed.

## Historical failures

The initial gate failure is preserved exactly, not relabelled:
[first ledger](historical/first-gate-ledger.json),
[original candidate source](historical/NativelyMeasurementHost-first-candidate.swift.txt),
[original test assertions](historical/ConfiguredButtonFittingTests-original-assertions.swift.txt).
The [first run](checks/ios-fitting-first.txt)
([summary](checks/ios-fitting-first-summary.json)) has three methods, one pass,
two failures/seven failed assertions. The
[independent UIView constraint control + eight legacy methods](checks/ios-constraint-control-and-text-regressions.txt)
([summary](checks/ios-constraint-control-summary.json)) has nine methods/eight
passes/one failure/one failed assertion. Together: **12 distinct methods, nine
passes, three failures, eight failed assertions**, zero unexpected failures.
The original ignored log is copied byte-for-byte into the first `.txt`; no
`.gitignore` edit was made. The first Xcode run also spent its 600-second diagnostic
collection interval after the methods completed; compilation alone was not a pass.

All later intermediate compile, fixture, candidate and assertion failures remain
in `checks/`. In particular the mixed iOS context/admission run stays Failed,
Android retained-resource/foreground failed XML stays Failed, and the
[first hosted observer](checks/ios-mounted-test.txt)
([summary](checks/ios-mounted-first-summary.json)) stays Failed with two startup
accessibility assertions. UIKit initializes that state lazily when the actual
XCUI accessibility session starts; the final fixture waits within its existing
bounded deadline for native readiness, retains both assertions and passes with
the real driver. No production accessibility emulation was added. Repeat runs
are not added to distinct counts.

## Final checks, integrity and stopping boundary

- [Final formatting](checks/dart-final-format-2.txt): 28 changed Dart files,
  zero changes. [Affected analysis](checks/dart-final-analysis-3.txt): no issues.
- [Final architecture](checks/architecture-final.txt): all 12 packages, zero
  violations; [final hygiene](checks/hygiene-final.txt): six suites, zero violations.
  Canonical checks use pinned Dart 3.13.2. Earlier PATH-Dart 3.13.5 checks are retained
  as supplemental evidence only.
- [Documentation/whitespace](checks/documentation-and-whitespace.json): local
  Markdown paths/anchors, authored whitespace and Git whitespace checks.
- [Preservation](checks/preservation.json): baseline hashes, HEAD/index, excluded
  `.gitignore`/navigation, historical failed evidence and ADR-0036. The older
  Phase 15E emulator log's concurrent append is explicitly reported; its original
  accepted bytes remain intact and it is excluded from authored hashes.
- [Exact changed-file manifest](changed_files.json) and [SHA256SUMS](SHA256SUMS)
  identify reviewed implementation/tests/demo/contracts/evidence. Manifest,
  checksum ledger and [verification output](checks/checksum-verification.txt)
  exclude their own hashes to avoid circularity. Temporary build metadata,
  caches, derived data and xcresult bundles remain excluded.

Mutation v5 and root/route NATE formats, existing engine/layout/native ownership,
SDK floors/dependencies, generic Button and standalone Text are preserved.
Measurement v3 is explicitly approved; no further ABI expansion occurred.
ADR-0036 remains Proposed/BLOCKED; AppBar is not completed by this evidence.
Stop after the first experimental TextButton slice; no Git checkpoint, next
variant, new architecture investigation or implementation is authorised.
