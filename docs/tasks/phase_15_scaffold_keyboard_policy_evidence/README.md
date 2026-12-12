> Repository tooling update (2026-11-03): executable replacements are in `tool/evidence/`. See [tooling instructions](../../../tool/evidence/README.md) and the complete old-to-new command inventory. Historical measurements remain unchanged. Capture recipes require explicit targets and fresh output paths.

# Bottom-navigation keyboard policy correction — final evidence

2026-10-11; branch `phase/15-theme-adaptive-design`; task-entry HEAD
`4c1bd71a77f4fc4eaf2feadda4fd818e56b0150f`. **COMPLETE for the approved
experimental keyboard-policy correction.** Required Android acceptance and the
extended public comparison pass; earlier deterministic/iOS evidence is retained.
See the [final task record](../phase_15_scaffold_bottom_bar_keyboard_policy_preimplementation.md#10-final-acceptance--2026-10-11)
and [changed-file manifest](file_manifest.md).

## Contract and existing owners

For incoming finite H, actual measured bottom height D and
K=`resize ? localMedia.viewInsets.bottom : 0`, the body end is
`max(0,H-max(K,D))`. A fitting bottom bar stays at [H−D,H], covered by the real
keyboard. The generic action keeps its existing residual-SafeArea/16-pixel pocket.
The outer Padding ancestor remains, with zero padding. Full media reaches bars;
body applies presence-based padding removal before resize-dependent viewInset
removal. Resize false/nonzero bottom I restores bar bottom P from V. Explicit
SafeArea alone contributes its padding to D.

Existing abstractions inspected: `Scaffold` and its private body/bar/slot classes;
`MultiChildLayoutElement`/`LayoutElement`, existing measured-slot node, MediaQuery,
SafeArea, inherited aspect dependencies, LayoutOwner, dirty queue/engine,
presentation roots, native projection and native scroll visibility.
Reason a new abstraction is necessary: **none**. The existing measured-node
adapter receives a current numeric obstruction callback; no new production class.

Ownership analysis: Dart owns structural geometry and derived media; Natively
owns compatible reconciliation and the canonical transaction. UIKit/Android own
native measurement, views, keyboard, touch/scroll, presentation and animation.
The mapping corrects public bottom-placement policy; existing ownership is
sufficient. Rebuild → Layout → Materialise → Commit, ADR-0035 dependency/failure/
retry rules, native hosts, root NATE v3/192 bytes, route v2/176 bytes and mutation
v5 remain unchanged.

## Deterministic and reference evidence

- [Affected four-suite run](dart-tests.log): **92 passed**.
- [Visibility run with the newly added resize-false case](visibility-tests.log):
  **6 passed**, five already included above: **93 distinct tests**, not 98.
- Tests ran with standalone Dart **3.13.5**, within the admitted SDK range.
  Final formatter uses canonical Dart **3.13.2**.
- Approved preflight's independent Flutter **3.47.2 / Dart 3.13.2** reference is
  copied unchanged: [16-case JSON](pinned_flutter/bottom-keyboard-policy.json),
  [exact oracle source](pinned_flutter/oracle_test.dart.txt), [1-test log](pinned_flutter/oracle.log).
  No oracle rerun. Twelve applicable rows have focused Natively expectations;
  four bottom-extension-only rows remain deferred 15E reference. The prior
  six-case spacing fixture is reused unchanged.
- Flutter API verified: full Scaffold constructor/property audit in task
  Section 6; no public constructor member/default/export added.
  Intentional deviations retained: generic top/side-SafeArea appBar, native
  typography/theme, stateless Scaffold and fixed generic-action residual-padding
  policy. In null/short and zero-height-bar cases the latter differs from
  Material endFloat; this task does not broaden that admission.

The prior [Flutter shared-demo comparison](../phase_15_scaffold_spacing_evidence/README.md)
remains historical evidence. The new eight-state public comparison below closes
the pending resize-false extension independently of the preserved widget oracle.

## iOS genuine public-runtime flow — passed

Device: iPhone 17 Pro/iOS **26.0**, UDID
`A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B`, root 402×874 logical pixels.
Actual public target `example/counter/lib/scaffold_demo.dart`; managed Flutter Zero
0.1.0/revision `851a7be53b09c99a7ca52a5f32e5b627592ba1de`, engine
`b2ff00e7c9`, runtime Dart `3.14.0-95.1.beta`. This is distinct from the pinned
Flutter oracle and standalone deterministic SDK.

One paired root→smaller native sheet→root flow, not two independent programmes:

- `ControlTests/testNativelyScaffoldBodyExtension`: **1 passed**, 93.026 s;
  [genuine touch/input log](ios/public-ui.log).
- `RunnerTests/testScaffoldBodyExtensionMountedInspection`: **1 passed**,
  106.894 s; [native inspection log](ios/public-mounted.log) and
  [actual converted frames/media/identity observations](ios/extension-native-observations.json).

Both use current measured target/scroll viewport intersections and bounded
native touch scrolling. Full software keyboard, real typing/selection, final
editor reveal/input, native drag, top extension, explicit bar SafeArea, resize
false, hide propagation, smaller route and dismissal/restored root are checked.
Compatible registry-selected editor/scroll/action/parent objects are retained.
The existing inspection's registry selection is preserved; it is not a claim
about every UIKit presentation wrapper or intentional subtree replacement.

Independent native text height is 20 (UIFont line metrics). Settled measurements:

| Checkpoint | H / T / K / D | Body [y,end] | Bar Text [y,end] | Action bottom |
|---|---|---|---|---|
| Root, bare hidden | 874 / 118 / 0 / 20 | [118,854] | [854,874] | 838 |
| Root, full keyboard | 874 / 118 / 345 / 20 | [118,529] | [854,874] | 513 |
| Root, explicit bar SafeArea, resize false | 874 / 118 / 345 / 54 | [118,820] | [820,840], wrapper ends 874 | 804 |
| Sheet, full keyboard, local coordinates | 812 / 56 / 345 / 20 | [56,467] | [792,812] | 451 |
| Sheet, hidden, local coordinates | 469.667 / 56 / 0 / 20 | [56,449.667] | [449.667,469.667] | 433.667 |

Native UIKit owns the sheet's viewport change; layout uses its actual local H.
[Root full-keyboard image](ios/extension-root-keyboard.png) and
[sheet full-keyboard image](ios/extension-sheet-keyboard.png) supplement numerical
assertions. All 13 UI screenshots and native JSON are mapped by the
[UI export manifest](ios/ui-attachments-manifest.json) and
[mounted export manifest](ios/mounted-attachments-manifest.json).
Raw result bundles remain outside the repository at
`/tmp/natively-keyboard-policy-ios-ui.xcresult` and
`/tmp/natively-keyboard-policy-ios-mounted.xcresult`.
Passing settled frames do not resolve ADR-0036 keyboard timing/actual-hidden
cleanup or focus/commit sequencing.

## Historical Android environment blocker — before instrumentation

[Bounded control checks](android/health.json) and
[fresh identification / later independent ANR](android/final-identification.json):
`emulator-5558`, AVD `Natively_Phase15D_Pixel9Pro_API36`, API 36/arm64,
boot-completed=1, emulator 37.2.12.0/build 16428233. Image fingerprint:
`google/sdk_gphone16k_arm64/emu64a16k:16/BE2A.250530.026.F3/13894323:user/dev-keys`.
Automatic graphics; observed ANGLE/Vulkan SwiftShader/GLES 3.1. Configuration:
four cores/3072 MiB RAM. Host 32 GiB RAM, 63 GiB free disk, final memory-pressure
free percentage 40%. These observations do not establish the instability's cause.

First independently proven failure is unrelated Settings responsiveness: launch
waits timed out at 12,340 and 12,979 ms; UI inspection returned null root, then
exceeded a bounded 15-second deadline. Settings input dispatch timed out for
5,109 ms and produced an ANR; later Google Play services also ANRed.
The previously accepted target is therefore not currently a healthy control.

[Public APK build](android/public-build.log) and
[instrumentation APK build](android/test-build.log) succeed.
[Public APK install](android/install.log) succeeds; the following test-APK install
remained blocked over three minutes, so only its task-owned host adb process was
terminated (exit 143). Its guest install outcome is unknown. **No test method,
EXTEND_NATIVE checkpoint or Android feature pass is claimed.** No global adb
restart, AVD wipe/reboot/graphics change or production/native-host workaround.

## Android resumed public-runtime acceptance — passed

Independent [control health](android/resumed/control-ready-health.json),
[boot](android/resumed/control-boot.json), [services](android/resumed/control-services.json)
and [configuration](android/resumed/control-config.ini) establish a separate
Pixel 9 Pro/API 36 control: `emulator-5560`,
`Natively_KeyboardPolicy_Pixel9Pro_API36_Control`; Google APIs Play Store
16-KiB-page ARM64 image revision 7, fingerprint
`google/sdk_gphone16k_arm64/emu64a16k:16/BE2A.250530.026.F3/13894323:user/dev-keys`.
Emulator 37.2.12.0/build 16428233, HVF, four cores/4096 MiB, automatic graphics
(actual ANGLE/Vulkan SwiftShader/GLES 3.1), no snapshot load/save. Host: 32 GiB
RAM, 62 GiB free disk and 38% reported free memory at entry. Boot=1, unrelated
Settings/launcher input, ADB/install/instrumentation and no active system ANR
were checked before Natively. Existing AVDs/data were preserved.

`CounterAcceptanceTest#scaffoldBodyExtensionPublicDemo` genuinely enters and
reports **OK (1 test)**, **24.286 s**, in [the final instrumentation log](android/resumed/instrumentation-viewport-corrected.log).
[Result](android/resumed/instrumentation-viewport-corrected-result.json),
[13 native checkpoints plus input/viewport measurements](android/resumed/acceptance-observations.json)
and [no post-flow system ANR](android/resumed/accepted-lastanr.txt) are separate
from build/shell success. Actual public Counter target/runtime is the same as iOS.
Public APK SHA-256:
`c4f8e9540f202a1798ca06b549f12802fe309321356c96c464c270240c310e12`;
accepted-flow test APK:
`4487437677c54cec2668885c337bd339dbb576bb96ad216ebc73c85a278d6761`.

The initial resumed run failed only its raw-view-height smaller-sheet assertion.
An [independent public-input diagnostic](android/resumed/sheet-diagnostic-input.json)
confirmed ADR-0023's existing clipped viewport mapping: raw route
[0,720,1280,3576], visible route [0,720,1280,2856], root [0,0,1280,2856].
The test now measures `getGlobalVisibleRect` in screen/root-window space; every
remaining requirement is retained. The failed attempt/logs remain archived.

Independent density-3 measurements, in logical pixels:

| Checkpoint | Local H / T / K / D | Body [y,end] | Bar Text [y,end] | Action bottom |
|---|---|---|---|---|
| Root, bare hidden | 952 / 108 / 0 / 19 | [108,933] | [933,952] | 917 |
| Root, full keyboard | 952 / 108 / 336 / 19 | [108,616] | [933,952] | 600 |
| Root, explicit bar SafeArea, resize false | 952 / 108 / 336 / 43 | [108,909] | [909,928], wrapper ends 952 | 893 |
| Sheet, full keyboard | 712 / 56 / 336 / 19 | [56,376] | [693,712] | 360 |
| Sheet, hidden | 712 / 56 / 0 / 19 | [56,693] | [693,712] | 677 |

[Root full keyboard](android/resumed/root-keyboard.png) and
[sheet full keyboard](android/resumed/sheet-keyboard.png) supplement genuine
editing, bounded native touch/scroll/hide, measured route geometry, compatible
editor/scroll/action/parent identity and dismissal/restored root assertions.

## Paired public-runtime comparison — eight states

The same API 36 control runs pinned Flutter **3.47.2 / Dart 3.13.2**, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`, engine
`a804b261645ef8c13eb3d5c44a5c2fb0340c5539`, Scaffold blob
`efe8ff9d1a32c8ddc97303605a39d84104f4b1cf`.
The [existing public adapter with observation-only probes](pinned_flutter/public_runtime/comparison_main.dart.txt)
uses the same relevant widget configuration; Flutter platform/type adapters and
native typography/top safe handling remain intentional differences. Its fixed
generic action is 112×48; this does not test Material FAB animation.
[Reference/build identity](pinned_flutter/public_runtime/reference.json),
genuine input driver (`dart run tool/evidence/android.dart scaffold EMULATOR OUTPUT`),
[interaction bounds](pinned_flutter/public_runtime/interactions.json) and
[eight actual Flutter rectangles/media](pinned_flutter/public_runtime/measurements.json)
are retained. Earlier in-progress keyboard sampling/formula corrections were
observer issues, preserved as such; final observations all use the full keyboard.

The existing `scaffoldBottomSpacingPublicDemo` now covers these eight previously
unverified keyboard-policy combinations using real measured-viewport input.
It reports **OK (1 test)**, **18.125 s**:
[test log](android/resumed/comparison-final-instrumentation.log),
[native rectangles/root media](android/resumed/comparison-native-measurements.json),
[actual Dart bar media](android/resumed/comparison-dart-bar-media.log).
All eight [paired comparisons](checks/public-comparison.json) pass against
independent literal endpoints; comparison checker (`dart run tool/evidence/measurements.dart scaffold EVIDENCE_DIR OUTPUT.json`).
Root H=952, V.bottom=24, I.bottom=0/336; root P.bottom=24 hidden and 0 with IME.
Bar P.bottom is 24 when hidden or resize=false, otherwise 0. Bar V/I retain
their local values. Natively body media is covered by retained deterministic
tests; it is not claimed as a public-runtime body-lookup measurement here.

| Bottom / resize / keyboard | Natively D / body end / action bottom | Flutter D / body end / action bottom | Added safe padding, both |
|---|---|---|---|
| Bare / true / hidden | 19 / 933 / 917 | 23 / 929 / 912 | 0 |
| SafeArea / true / hidden | 43 / 909 / 893 | 47 / 905 / 889 | 24 |
| SafeArea / true / full | 19 / 616 / 600 | 23 / 616 / 600 | 0 |
| Bare / true / full | 19 / 616 / 600 | 23 / 616 / 600 | 0 |
| Bare / false / full | 19 / 933 / 917 | 23 / 929 / 912 | 0 |
| SafeArea / false / full | 43 / 909 / 893 | 47 / 905 / 889 | 24 |
| SafeArea / false / hidden | 43 / 909 / 893 | 47 / 905 / 889 | 24 |
| Bare / false / hidden | 19 / 933 / 917 | 23 / 929 / 912 | 0 |

Both bar wrappers end at H, and both bodies end at H−max(K,D). Independent
Android TextView measurement gives Natively Text=19; Flutter RenderBox Text=23.
Compare D−TextHeight, not font pixels. Flutter Material endFloat's minimum
view-padding rule gives gap=17 for its short bare bar; Natively's already
admitted generic action retains gap=16. Their safe-bar/full-resize gap is 16.
Natively top occupied height is 108; Flutter PreferredSize adapter's is 56.
These differences are recorded, not treated as shared-semantic failures.
[Natively full keyboard, resize false](android/resumed/comparison-safe-noresize-keyboard.png)
and [Flutter counterpart](pinned_flutter/public_runtime/safe-noresize-keyboard.png)
show the complete software keyboard covering the bar.

After the required flow and Flutter matrix passed, the first extra Natively
comparison lost its emulator connection before a measurement checkpoint:
[result](android/resumed/comparison-result.json),
[host QEMU hang-detector crash](android/resumed/comparison-emulator-crash.json).
No feature discrepancy was established. One same-configuration recovery passed
[independent system health](android/resumed/control-recovery-health.json).
The first recovery instrumentation attempt reported missing registration without
entering the method; [APK restoration and runner verification](android/resumed/comparison-recovery-install.json)
preceded the final pass. [Final result/APK hash](android/resumed/comparison-final-result.json)
and [no post-comparison system ANR](android/resumed/comparison-final-lastanr.txt)
are recorded. No additional reboot/graphics loop or original AVD modification.

## Final checks, preservation and stopping boundary

[Analysis](checks/analysis.log), [canonical format](checks/format.log),
[architecture](checks/architecture.log) (12 packages/zero violations),
[hygiene](checks/hygiene.log) (six suites/zero violations),
[authored links/whitespace](checks/documentation.log) and
[19 protected task-entry file hashes](checks/preservation.json) pass.
[SHA256SUMS](SHA256SUMS) covers this checkpoint's authored source/documentation
and retained evidence; raw logs retain tool-generated whitespace and are ignored
by the existing `*.log` rule. Nothing is staged or committed.

Resumed [format](checks/resumed-format.log), [analysis](checks/resumed-analysis.log),
[architecture](checks/resumed-architecture.log), [hygiene](checks/resumed-hygiene.log)
and [Swift syntax](checks/resumed-swift-parse.log) pass. Earlier affected native
test geometry/media expectations are aligned before future reuse; older
programmes and completed deterministic/iOS flows were not rerun. Final
API-fidelity/supported-surface and 15B–15D cross-references now record this
accepted correction while retaining historical results. Final authored links,
whitespace, manifest and protected-file hashes are checked in
[completion checks](checks/completion-documentation.json).
The live recovery emulator log is excluded from hashes; its frozen snapshot is
included. Generated APK/build/cache metadata is excluded. No production source
was changed in this continuation. **Stop after this accepted experimental scope.**
ADR-0036 remains Proposed/BLOCKED; Phase 15E needs separate owner review, and
historical API 37 ANR remains unresolved. No later-stage work or staging/commit/push.

## Local keyboard-policy checkpoint review — 2026-10-11

The completion sections above describe the pre-checkpoint acceptance state.
The owner subsequently authorised local commits, separating implementation/tests
from documentation/evidence. The accepted Android flow and eight-state Flutter
comparison are retained; no completed acceptance programme was rerun.

A final consistency review corrected the deterministic test's fixture path from
`flutter/bottom-keyboard-policy.json` to the existing
`pinned_flutter/bottom-keyboard-policy.json`, and replaced the task header's
obsolete Android-blocked status with its recorded experimental completion.
One affected hidden-keyboard oracle test passed; that test file's format and
analysis checks passed. This small path repair is additional hygiene evidence,
not a replacement for the 93-test, iOS, Android or Flutter acceptance results.

[Checkpoint review](checks/checkpoint-review.json) records entry hash verification,
these changes, local documentation checks and protected-file hashes. The
[entry manifest](checks/checkpoint-entry-sha256.txt) preserves the original 145
accepted hashes; [current SHA256SUMS](SHA256SUMS) includes the two review artifacts
and revised checkpoint documentation. All other accepted files retain their
entry bytes. ADR-0036 and its motion investigation/evidence remain uncommitted;
the Phase 15E proposal is revised separately and remains uncommitted. Live logs,
generated build metadata and unrelated artifacts are excluded. No push or history
rewrite is authorised. Commit identities are recorded in the separate 15E record.
