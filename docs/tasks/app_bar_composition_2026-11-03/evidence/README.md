> Repository tooling update (2026-11-03): executable replacements are in `tool/evidence/`. See [tooling instructions](../../../../tool/evidence/README.md) and the complete old-to-new command inventory. Historical measurements remain unchanged. Capture recipes require explicit targets and fresh output paths.

# Composition evidence — 3 November 2026

Experimental client of ADR-0045 at `aa6ea17`. This record covers logo, status-dot
and count compositions, not the broader AppBar roadmap. Read the parent
[implementation report](../README.md) for the verdict and inherited gaps.

## Inspected captures

- [iOS compositions](ios-compositions.jpg): native light/dark, count 9/10/100,
  removal/restoration, decorative status leading, disabled/selected, explicit
  styling and clearing, composed title/status/count, 2× text and internal RTL.
- [Android compositions](android-compositions.jpg): the corresponding API36
  application captures, using the native Material 3 Expressive theme.
- [Narrow and ordinary titles](narrow-and-collapse.jpg): iPhone SE375pt,
  Android300dp and original-fixture expanded/collapsed titles. The missing iOS
  title is retained **before** evidence, superseded by the viewport correction.
- [Search and overflow](search-overflow.jpg): full frames scaled for inspection.
  Real input establishes restoration and the semantic overflow callback. A badge
  is represented by its action name/count in overflow, not custom row pixels.
- [Transient and settled frames](refit-frames.jpg): native slot layer captures,
  including the preceding tight layout during an allocation change. Temporary
  clipping is owner-approved under [the recorded clarification](../allocation-boundary-proposal.md).
  The following settled frame refits. No synthetic native/Dart synchronization.
- [Ordinary-title comparison](ordinary-title-comparison.jpg): independent UIKit,
  original Natively and committed-source baseline. Historical chronology only:
  that earlier reference differs in size/appearance/content extent.
- [Matched viewport comparison](title-viewport-review.jpg): Natively before/after
  and equivalent direct UIKit safe-area/under-bar viewport variants,440pt,dark,
  content1052pt. Both safe-area cases lose the ordinary compact title; both
  under-bar cases preserve it. This resolves the finding as a fixture defect.
- [Final review input and transition frames](review-input-and-transitions.jpg):
  corrected narrow/wide iOS title transitions and Android native collapse,
  with final refit frames and full-input capture crops.

Crops and scale changes only; content pixels and control geometry are unaltered.
The native Swift [assembly tool](assemble_review.swift) and retained review recipes
reproduce the new review sheets from exported attachments and adb captures.
[crop-manifest.json](crop-manifest.json) records original-sheet hashes, original
pixels, crop rectangles and displayed dimensions. Temporary source paths identify
the local runs; the retained sheets and geometry are the compact evidence.
Original crop manifests use left/top/right/bottom; the new recipes explicitly use
left/top/width/height. Original Python assembly is historical provenance only;
there is no Python dependency in the active reproduction instructions.
Circular avatar/dot pixels do not change the surrounding native button's shape.
The badge explicitly supplies a white background/black text (purple/white when
styled); composed foreground does not inherit native button tint or fading.
Refit images render the slot layer, not its entire ancestor clipping chain.
Use their paired geometry/timestamps to identify the transient allocation
boundary; these crops alone do not establish exactly which pixels UIKit clipped.

## Input, geometry and provenance

[Validation excerpts](validation-excerpts.txt) retain focused red/green, oracle,
analysis and application results. [Source manifest](source-manifest.json) and
[artifact manifest](artifact-manifest.json) identify the retained files.

- **Fresh review Android input4**: API36 emulator5554, density3, full1280×2856,
  narrow900×2000;1 PASS,59.151s. Corrected fixture and input driver (native chrome /
  system-bar exclusion, native fling settlement).25 phases and current callbacks42.
  [Final geometry](review-android-geometry.json),
  [transient observations](review-android-transient-frames.json).
- **Fresh review narrow iOS**: `/tmp/composition-review-se-final`, iOS26.4 SE3,
  375pt; observer1 PASS/driver1 PASS,271 changed observations,5991 settled samples,
  3 transient refits, distinct settled native title heights54/106pt. Expanded and
  collapsed Workspace pixels inspected and visible. Model UILabel alpha remains
  diagnostic only. [Final geometry](review-ios-narrow-geometry.json) and
  [refits](review-ios-narrow-transient-frames.json).
- **Fresh review wide iOS**: `/tmp/composition-review-wide-green`,440pt, corrected
  fixture and observer: observer1 PASS/driver1 PASS,159 changed observations,5944
  settled samples,2 transient refits, native settled title heights54/106pt,
  callbacks42 and retained root/control. [Final geometry](review-ios-wide-geometry.json),
  [refits](review-ios-wide-transient-frames.json). Title capture pixels inspected.
- **Fresh collapse motion**: `/tmp/composition-review-title-motion`,440pt,dark;
  the retained short baseline driver on the corrected fixture passes12.546s.
  A simulator recording sampled at4fps shows the native large title at12.50s,
  its transition fade at13.00s and the compact title appearing at13.25s. These
  are successive real-input frames, not staged settled screenshots. The final
  paired-run screenshot independently shows the settled compact title. The
  [review recipe](review-input-recipe.json) and
  [crop manifest](review-input-crop-manifest.json) identify each sampled frame.
- **Fresh direct UIKit reference**:1 PASS per safe/under variant in
  `/tmp/composition-reference-viewport-{safe,under}`; actual pixels inspected.
  [Safe geometry](ios-uikit-safe-viewport.json),
  [under-bar geometry](ios-uikit-under-viewport.json),
  [source/reproduction](../reference/ios/README.md). AX queries pass both cases.
- **Reused implementation Android input14**: API36 emulator5554, density3, full1280×2856;
  narrow900×2000 physical pixels =300dp. One instrumentation test passes49.05s.
  [Geometry](android-api36-geometry.json) records25 settled phases, with
  [the pre-draw transition](android-api36-transient-frames.json). Natural unread
  widths135/156/174/72/135px =45/52/58/24/45dp. Real pointer input reaches callback
  totals1,2,12,22,32,42 exactly, including replacement and native overflow. Disabled
  input is silent. Selected state is read from MaterialButton. Native light/dark
  configuration, direction, larger text and search restoration are asserted.
- **Reused original-fixture iOS wide paired11**: iPhone17 Pro Max iOS26.4,440pt; observer1 PASS and driver1 PASS.
  [Geometry](ios26-wide-geometry.json) has161 changed observations and5973 settled
  display-link samples, with3 [transient observations](ios26-wide-transient-frames.json),
  no persistent inbox bounds violation and retained root/control identity.
  Unread preferred/final widths46/52/59/24/46pt; 2× uses79×33pt, returning to59×24.
  Callback totals match Android. The collapsed-title screenshot fails visual
  acceptance despite the successful accessibility query; the automated result
  does not override that observation.
- **Reused original-fixture iOS narrow**: SE3 iOS26.4,375pt; observer1 PASS and driver1 PASS on the
  earlier fixture. [Geometry](ios26-narrow-geometry.json) has157
  observations,6009 settled samples and3 [transient observations](ios26-narrow-transient-frames.json).
  The driver predates the added3-second collapse wait; paired11 separately checks
  that wait. The ordinary-title visual failure also appears here.
- Ordinary-title baseline: short real-input driver, wide iOS26.4, no count/scale/
  direction/appearance changes or search opening. All215 corresponding SDK
  sources match `aa6ea17` ([check](ios-title-baseline-source-check.json)).
  The input test passes its accessibility existence query, while its inspected
  collapsed screenshot fails. The [independent source and reproduction](../reference/ios/README.md)
  now document the decisive equivalent viewport A/B. Avoiding repeated setters in
  a separate generated-native probe did not fix the failure; that change was discarded.

Observers inspect the actual mounted native descendants; independent fake glyph
metrics in Dart test preferred layout, and the pinned Flutter oracle tests public
State/constraints/directional semantics. These answer different questions.
No-op Dart flushes remain empty after each settled count update. Native preferred
and final allocations agree after refit; no sustained oscillation or repeated
inset subtraction was observed. Initial empty/hidden reservations retain the
existing contract and never invent child geometry. The application frame observer
checks inbox descendants for persistent overflow; finite title text clipping is
an existing compact-title limit, not a badge fitting success claim.
At2× the compact title's status can be clipped to `Inbox ·` while its `100` pill
remains intact. This is disclosed rather than represented as all status pixels fitting.

Earlier strict Android input10 rejected intermediate clipping before the owner
clarified the contract. It is preserved as failure provenance. Earlier input
harness attempts with offscreen controls, wrong popup-window input, an unsupported
XCUITest appearance reset, stale generated source and premature observer teardown
are excluded from final-source acceptance. The corrected harness uses real input,
explicit native appearance, a separate search-results widget and a teardown grace
period; none introduced production scheduling. Raw oversized recordings/builds,
heap dumps and full xcresults are not part of the retained evidence.

Review harness failures are also disclosed: first corrected-wide run used model
UILabel alpha as a false visibility oracle despite visible title pixels; the
second incorrectly treated UINavigationBar.sizeThatFits (current expanded height)
as constant compact height. The final observer requires distinct settled native
heights and retains actual transition pixels. Android review input1 hit a system
bar, input2 retained a nonintersecting Rect, input3 raced native fling motion.
The corrected driver finds unobscured settled targets; input4 completes. These
are harness corrections, not production title/input fixes or waived requirements.

## Reproduction

From the repository root, run the focused Dart files listed in the parent report.
The exact focused commands are:

```sh
cd packages/natively_widgets
dart test test/app_bar_subtree_test.dart test/app_bar_composition_test.dart \
  test/icon_button_app_bar_test.dart test/text_button_projection_test.dart \
  test/button_state_test.dart test/app_bar_envelope_test.dart test/app_bar_search_test.dart
cd ../..
dart test test/tool/ios_acceptance_selection_test.dart
```

Run `flutter test --reporter expanded` in `../oracle` with pinned Flutter3.47.2.
Use `../../bin/natively run -t lib/app_bar_composition_main.dart` from
`examples/counter`, explicitly selecting an emulator/simulator. The dedicated
widget classes are runnable API examples. Native appearance changes are separate
from the fixture's MediaQuery brightness control.

For isolated application acceptance, use the existing CLI `create` flow to make
a disposable application, refresh its `natively_sdk` from this repository and copy
only `app_bar_composition_main.dart`, the two composition PNG assets, RunnerTests
and the Android acceptance class. Keep generated MainActivity imports/package
names aligned with that application's generated identity. Do not copy personal
assets, the developer's icon_button.dart or edit the protected Xcode project.
The standard generated source inclusion mechanism already covers these files.

Build the app with `bin/natively build apk --debug -t lib/app_bar_composition_main.dart`
using the applicable repository CLI path. Run its instrumentation class
`com.natively.android.AppBarCompositionAcceptanceTest` with AndroidJUnitRunner.
Pull `files/composition` from the application's sandbox (run-as on the emulator).
The fixture restores night mode and display size in finally.

For iOS use the existing paired registration:

```sh
dart tool/test_generated_ios.dart --app /tmp/natively_composition_app \
  --simulator SIMULATOR_UDID --only testAppBarCompositionInspection \
  --results /tmp/composition-results
```

The registered Runner observer launches the fixture; the separate ControlTests
class supplies application input. Do not run the reference app on that simulator
at the same time. Export screenshots with `xcrun xcresulttool export attachments
--path DRIVER.xcresult --output-path EXPORT_DIR`. Copy observer files from
`/tmp/natively-composition-ios` before running another simulator. Reassemble:

```sh
swift docs/tasks/app_bar_composition_2026-11-03/evidence/assemble_review.swift \
  docs/tasks/app_bar_composition_2026-11-03/evidence/title-viewport-recipe.json \
  /tmp/title-viewport-review.jpg /tmp/title-viewport-manifest.json
```

Use the recorded attachment export paths, or change only `source` paths in a
recipe to the equivalent newly exported named screenshots. The crop manifest
records SHA256, original pixels, crop and scale. Labels are outside captured
pixels; no appearance edits are applied. The second review recipe records the
final input/transition crops. Full xcresults and temporary originals stay outside
the repository.

For the short collapse recording, use the retained baseline_title_driver.swift
against a fresh launch of the corrected Natively fixture on the wide simulator.
Set native appearance to dark, start `xcrun simctl io SIMULATOR_UDID recordVideo
--codec=h264 --force /tmp/title-motion.mp4`, run that single driver test, and stop
recording after it completes. Restore native appearance to light. Export samples
with `ffmpeg -i /tmp/title-motion.mp4 -vf fps=4 /tmp/frame-%04d.png`; frame numbers
will depend on recording start time. Inspect successive expanded/fading/compact
frames and update only their source paths/labels in review-input-recipe.json.
Assemble it using the same Swift tool. Do not retain the raw recording or claim
that the short AX-query driver alone verifies painted title visibility.

## Reused independent evidence and inherited gaps

The committed [avatar fitting/reference evidence](../../app_bar_avatar_2026-11-03/evidence/README.md)
establishes UIKit image allocation, MDC native fitting, native leading placement,
More snapshot/current stale-action guards, explicit style clearing, actual VM
reload/restart, image-provider races and TalkBack. It does not establish pixel
parity for these new badge layouts. Existing v19/48-byte fixtures and capability
rejection tests remain applicable; no ABI changed. No unrelated suite was rerun.

Full VoiceOver traversal/activation/focus restoration, actual iOS16–25 execution
and executable application-level Live Dev acceptance remain unavailable. The
[unchanged bootstrap baseline](../../app_bar_avatar_2026-11-03/evidence/bootstrap-baseline.txt)
identifies both unrelated failures exactly. Those gaps are separate from the
resolved ordinary-title fixture finding. Phase15 remains open.
