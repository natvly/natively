# Phase 15B authorized continuation — 2026-10-09

**The approved first Scaffold slice is COMPLETE and experimental.** The
[approved clipped-viewport correction](android_viewport/README.md) closes the
Android visible-sheet placement and post-hide propagation failures: the final
affected unit selection passed seven tests, and the selected public-demo native
method passed overall with a full docked keyboard. The historical results below
and the [earlier blocked follow-up](android_final/README.md) remain unchanged.
Historical API 37 ANR attribution remains unresolved. See
[the current result and stopping condition](../../phase_15b_scaffold_preimplementation.md#14-approved-android-clipped-viewport-correction).
See [current contract and ownership record](../../phase_15b_scaffold_preimplementation.md#12-authorized-continuation--generation-keyboard-refresh-and-manual-range).
The [continuation manifest](changed_files.json) compares against this continuation's
SHA256 snapshot; the [original manifest](../changed_files.json) is preserved.
The [current correction manifest](android_viewport/changed_files.json) preserves
both older manifests. Nothing was staged, committed or pushed. All Stage 2 and
Phase 15 are not complete.

## Entrypoints, targets and generation

The actual shared public Dart target is `example/counter/lib/scaffold_demo.dart`,
built/installed through `bin/natively run -t lib/scaffold_demo.dart`. Native tests
inspect these Dart-mounted controls and inject genuine native input; they do not
replace the demo with fixtures. Current names: Theme, ThemeData, appBar and
bottomNavigationBar. Counter is still the current generator source; this task
makes no final starter-app design decision.

- iPhone 17 Pro / iOS 26.0, simulator
  `A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B`.
- Owner-selected **second emulator**: Pixel 10 Pro / API 37,
  `emulator-5554`, density 3. [Initial real-CLI build](natively-15b-second-emulator-build.log)
  and [corrected build](natively-15b-second-after-build.log).
- Earlier Pixel 9 Pro / API 36 used `emulator-5556`, independently reproducing
  the range cap with a smaller represented keyboard region. This is not full
  API 36 keyboard acceptance. Its temporary `show_ime_with_hard_keyboard=1` was
  restored to original **0** ([read-back](natively-15b-restored-ime-setting.log)).
  The second emulator's setting was not changed. Only the cleanup-owned hidden
  first emulator was closed; the user's second emulator was not rebooted/killed.

[Real creation](natively-15b-generated.log) emitted
`/tmp/phase15_bootstrap_delivery`; its [iOS simulator debug build](natively-15b-generated-build.log)
succeeded. Emitted/current AppDelegate SHA256:
`d1a63569e412a9a6b4d8eb747dbe155b8bf2b8fce126fe074c4ed10939f4bbd0`.
The existing creation test verifies complete source equality in paths with spaces:
[package cwd](natively-15b-create-test.log), [root cwd](natively-15b-create-root-test.log),
**1 passed each**. Generation/build evidence is distinct from runtime evidence.

## Genuine iOS evidence

| Exact selected check | Outcome / durable evidence |
|---|---|
| Fully-prepared keyboard range + inspection companion | **2 passed**, [summary](range-after-native-summary.json), [log](natively-15b-range-after-native.log). [Before](native-range-before-summary.json) failed. |
| Public manual mounted inspection | **1 passed**, [summary](ios-manual-selection-summary.json), [log](natively-15b-ios-manual-selection.log). |
| External genuine manual drags | **1 passed**, [summary](ios-manual-selection-ui-summary.json), [log](natively-15b-ios-manual-selection-ui.log). |
| Full external public Scaffold root/sheet sequence | **1 passed**, [summary](full-ios-residual-padding-summary.json), [log](natively-15b-full-ios-residual-padding.log). |
| Public root/sheet actual keyboard geometry and identity | **1 passed**, [summary](route-sheet-measured-summary.json), [log](natively-15b-route-sheet-measured.log). |
| Focused existing theme rotation after shared iOS changes | **1 passed**, four rotations, [summary](rotation-regression-summary.json), [log](natively-15b-rotation-regression.log). |

Manual settled offsets: before **521 → 0 → 156**, after **521 → 0 → 521**.
Extra range 365 remains during user input and is removed on hide; actual editor,
scroll view, focus, `manual` text and selection 6/6 retained.
[Native samples](ios-manual-native-samples.json),
[before movie](natively-15b-manual-route-fixed-before-range.mov),
[after movie](natively-15b-manual-selection-after.mov).
The public sheet's actual post-keyboard container is `(0,62,402,812)`;
keyboard overlap 345, viewport `(0,118,402,363)`, bottom slot ends at 529.
Native sheet expansion is accepted rather than freezing its pre-keyboard height.
Eligibility/retirement guards were source-reviewed; no new native retirement
coverage is claimed. Existing accepted session ownership evidence is reused.

`theme_demo.dart` remained SHA256
`976dea435acaf357ec6ced2f2f960083a986deb976ec2a3cca69a26b02a293cf`.
The separate landscape overflow remains outside this task.

## Genuine Android evidence and precise remaining gap

[Before manual check](natively-15b-second-before.log): **1 executed, 1 failure**.
[After](natively-15b-second-after.log): **1 passed**. Actual full Gboard keyboard:
1008 physical pixels / 336 logical. Base content 968, viewport 772, prepared/base
maximum 196, extra 308. Before **504 → 0 → 196**; after **504 → 0 → 504**.
The returned field `[0,1644][1280,1788]` ends above keyboard top 1848.
Exact editor/scroll objects, focus, text, native selection 6/6, remain-away interval
and hide range cleanup pass. Native logs:
[before](natively-15b-second-before-native.log),
[after](natively-15b-second-after-native.log). Movies:
[before](natively-15b-second-before.mp4), [after](natively-15b-second-after.mp4).

Full-sequence root assertions measured resize=false viewport
`[0,396][1280,2712]`, resize=true `[0,396][1280,1704]`, bottom slot ending at
keyboard top 1848, theme editing retention and resized final reveal 532 with
zero extra range. These assertions are inside failed full tests and do not
constitute a passing full sequence.

| Full-sequence attempt | Exact limitation |
|---|---|
| [Initial](natively-15b-second-full.log), [native log](natively-15b-second-full-native.log) | 1 executed, 1 failure: raw pre-keyboard sheet height was assumed smaller than parent; no full acceptance. |
| [Settled sheet](natively-15b-second-sheet-settled.log), [native log](natively-15b-second-sheet-settled-native.log) | 1 executed, 1 failure: independent expected safe inset used distance 792 instead of actual bar-region intersection 72. Harness arithmetic corrected. |
| [Corrected intersection](natively-15b-second-sheet-intersection.log), [partial native log](natively-15b-second-sheet-intersection-native.log) | Interrupted device command; no test verdict, no pass. Partial root samples only. |
| [Reconnect retry](natively-15b-second-sheet-intersection-reconnected.log) | 1 executed, 1 failure: Activity launch timed out after 45 seconds; no sheet geometry verdict. |
| [Final retry after app restart](natively-15b-second-sheet-final-check.log) | 1 executed, 1 failure, 47.663 seconds overall: same launch/idle timeout. Cause unclassified; no sheet verdict. |

Settled native sheet before keyboard is route `[0,720][1280,3576]` in window
`[0,0][1280,2856]`, with bottom slot ending at 3504, below the visible window.
This establishes a raw full-height translated container; it does not establish
correct sheet keyboard overlap, an environment-source defect, or an approved
navigation fix. The current test retains actual window-fit/smaller viewport,
keyboard/hide, exact editing/identity and retained-parent return requirements.
No sheet/dialog/navigation production code was modified. Additional
[timeout-attempt recording](natively-15b-second-sheet-final.mp4) records no accepted
sheet sequence; the passing focused before/after movies remain the manual proof.

The final [real-CLI public launch attempt](natively-15b-second-final-public-launch.log)
built and installed successfully on the second emulator. It did not report a
ready runtime before stopping; a bounded screenshot request also timed out.
Final on-screen restoration at that stop was therefore unverified. The owner's
subsequent screenshot confirms the demo displayed, followed by a native ANR
dialog. The [responsiveness follow-up](android_anr.md) records the actual focus
delivery timeout, scheduler contention and emulator faults independently of
sheet geometry acceptance. A later data-preserving guest restart checks recovery;
no wipe or settings change was performed. No ANR resolution is yet claimed.

## Focused deterministic evidence and gates

Counts are separate invocations, not additive coverage totals.

- [Affected widget files](natively-15b-dart-range-after-ack.log): **66 passed**.
- [Scaffold + visibility](natively-15b-renamed-scaffold-tests.log): **40 passed**,
  including reassembly and [colour-only work-count](natively-15b-work-count.log).
- Android existing range test: [before](natively-15b-android-range-unit-before.log)
  **1 failed**, [after](natively-15b-android-range-unit-after.log) **1 passed**;
  independent full/partial/reverse range endpoints and hide cleanup.
- [Android gesture/replay/reverse regressions](natively-15b-android-range-regressions.log):
  **3 passed**.
- [Non-UIKit iOS stub](natively-15b-ios-range-stub-executed.log): **3 passed**.
  [Initial bad filter](natively-15b-ios-range-stub.log) ran **zero tests**, no pass.
- [Analysis](natively-15b-continuation-analysis.log): no issues.
  [Format](natively-15b-continuation-format.log): 352 files, 0 changes;
  existing oracle include warning retained.
  [Architecture](natively-15b-continuation-architecture.log): 12 packages, 0 violations.
  [Hygiene](natively-15b-continuation-hygiene.log): 6 suites, 0 violations.
- Kotlin harness/source builds are recorded separately. The initial
  [harness compile failure](natively-15b-second-full-harness-build.log) was corrected
  ([build](natively-15b-second-full-harness-corrected.log)); it is not a product test.

Earlier failed iOS observer/query/arithmetic attempts remain in this directory
and the original index: route-local-after, route-sheet-attached, full-ios-after,
full-ios-scoped, manual-route-fixed-before-range and manual-settled logs.
No failed/zero-test/interrupted attempt was relabelled as passing. Raw xcresult
bundles retain their distinct `/tmp/natively-15b-*.xcresult` paths. No broad
completed Phase 14 or Stage 1 acceptance programme was repeated.

Stop after documenting the remaining public Android sheet checkpoint. Reuse
valid passing evidence. Resolve the actual-container/visible-viewport ownership
question before any correction exceeding existing authorized keyboard/range
owners; no global fallback or new channel. Promote only the experimental first
slice after every applicable finite row passes. No whole Stage 2/Phase 15 claim.
