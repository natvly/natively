# Native control sizing: implementation and evidence

Status: approved sizing and suffix composition implemented and applied to Chat.
This is not a claim that every reference-screen difference or continuous keyboard
motion issue is resolved. See the [remaining inventory](../chat_example_2026-11-07/FRAMEWORK_GAPS.md).

## Owners, causes and corrections

- `natively_widgets` resolves standalone local ButtonStyle geometry separately
  from its padded native interaction allocation. Explicit visible sizes work
  without tapTargetSize and with IOSButtonStyle. AppBar hosting keeps its previous
  contract. Clearing restores native/default fitting.
- `natively_layout` retains native fitted size separately from the parent-constrained
  interaction minimum. Native intrinsic measurement remains the measurement source;
  successful output still satisfies parent constraints.
- UIKit uses native background/content insets. Zero insets leave an ordinary
  configuration untouched: assigning zero through a newly materialized background
  configuration changed native glass fitting in the independent comparison.
- Android treats explicit visual insets as the total managed background inset.
  Adding them to Material's resource horizontal insets produced the visible oval.
  Omitting the properties restores the original resource defaults.
- TextField's optional **Natively extension** tapTargetSize separates decoration
  paint from native interaction allocation. Null preserves prior behavior. The
  approved suffixIcon composition uses a passive shared native decoration and
  disjoint editor/accessory allocations, not overlapping targets or event replay.
- Native editor fitting now receives the local MediaQuery text scale used to
  configure the editor font. Root-scale fitting caused the narrow/large-text clip.

The ADR amendments were recorded before production implementation: ADR-0038 C2
and ADR-0022's approved shared suffix decoration amendment. Optional existing
SET_PROPERTY values `buttonVisualInsetX`, `buttonVisualInsetY`, and
`editorVisualHeight` carry retained geometry. No opcode, ABI version, measurement
record, event, native view type, coordinator or native editing owner was added.

## Chat acceptance changes

The example explicitly requests 32-point solid native mic/send paint and padded
48-point targets. Following the owner's height clarification, vertical editor
padding increased from 4 to 5 points per side. The initial input now paints
approximately 29 points high on Android / 30 on iOS, and grows from native
multiline measurement. The sticker uses the approved suffix slot.
Plus, camera and sticker are plain native buttons. Symbol-cell sizes are tuned
independently from ink bounds and platform glyph differences. Directional positive
camera content padding adjusts content inside its existing target; allocations do
not move or overlap. Horizontal outer insets were removed to widen the input.

The peeled-corner sticker is a licensed Phosphor passive image on both platforms;
Android delivery keeps its native Material double tick. The sampled theme palette,
clipped quote rail/corners, quote padding/hierarchy and full-bubble footer alignment
are example changes. A footer remains on its own line (documented G5).

## Fresh checks, 7 November 2026

| Evidence | Result and scope |
| --- | --- |
| Chat tests | 26 tests: draft transitions, consume-once sends, retained native identity/selection/composition, theme/scroll, row projection and boundaries. Repeated after final proportion edits. |
| Widgets | 161 focused button/editor tests, including three new native-editor sizing cases; explicit/absent/cleared geometry, platform styling, RTL disjoint suffix, tight constraints, local larger text. |
| Layout | 28 intrinsic measurement, constraints and flex invariant/property tests. |
| Wire | 24 configured-control measurement wire tests. |
| Android native | Two Robolectric native tests: explicit inset paint, pressed state, clearing and omitted-property default restoration. |
| iOS native | 26 independent configured-button fitting cases plus native sizing/adjacent hit-boundary test: 27 passed. The comparison caught the zero-inset glass regression before correction. |
| Pinned Flutter oracle | One test with padded/shrink-wrapped fixed-size cases passed on Flutter 3.47.2 / Dart 3.13.2. This establishes Flutter public geometry only, not native visual parity. |
| Builds | Managed Android debug APK and explicit-existing-destination iOS simulator builds passed. |
| Analysis/readability | Focused analysis: no issues. Dart formatting followed by visual source review. |
| Packaging | Source/APK/.app hashes checked for managed wallpapers, local avatar, icons, licenses and provenance. See asset-packaging.json. |

After the final height-only edit, Chat's 26 regressions, focused analysis, both
managed builds, asset hashes and the application checks below were rerun. The
161 widget, 28 layout, 24 wire, two Android native, 27 iOS native and pinned-oracle
results precede that padding-only edit and are reused for the unchanged framework.

The passing iOS native run is preserved in
[native-ios-test-summary.json](evidence/native-ios-test-summary.json), exported
from `/tmp/native-sizing-native-ios/Logs/Test/Test-NativelyIos-2026.11.07_12-48-25-+0100.xcresult`.
It reports 27 passed and zero failed. `/tmp/native-sizing-native-ios.log` contains
interleaved output from this run and an earlier failing process, including that
older process's late failure trailer. The result bundle, not the mixed log's last
line, establishes the passing run. The earlier six fitting failures remain
diagnostic evidence of the zero-inset background regression corrected above.

Actual application evidence uses only existing approved emulator-5554 (Pixel 9 Pro)
and iOS 27 `394B2939-328F-412D-9199-74C45E9164E6`. The Android AVD was restarted
without wiping/creating/cloning it. Other running targets and physical devices
were not operated. No simulator auto-cloning or runtime download was used.

The final height-correction iOS four-test UI run passed in 127.250 seconds, zero
failures (`/tmp/chat-height-ios-visible.xcresult`). It passed draft transitions, native keyboard taps,
three immediate sends with one message each, immediate further typing, multiline
publication, native selection across themes, 48-point target assertions and actual
near-boundary taps. The editor's right edge focuses editing; the sticker's left
edge activates its own button. Interactive partial release, completed dismissal
and reopen preserve the draft. These endpoint checks do not prove continuous
keyboard tracking or reversal/cancellation throughout a drag.

Earlier height-correction runs failed because the simulator's software keyboard
was hidden: an accessibility keyboard node existed below the screen. An independent
UIKit editor reproduced the hidden keyboard. Device Hub → Device → Keyboard →
Toggle Software Keyboard made the keyboard visibly appear. The final run adds
onscreen-frame assertions and real keyboard-key taps; it is not accepted merely
because a keyboard node exists. The same existing simulator was restarted during
investigation without wiping its data. Failed result bundles retain their original
scope (`/tmp/chat-height-ios.xcresult`, `chat-height-ios-retry.xcresult`, and native
keyboard probe bundles); they are superseded for final app checks, not erased.

Android's external driver captures both themes with keyboard hidden/shown, empty,
populated, native-keyboard prefix/commit, selection/replacement, multiline,
delete/send/immediate continuation/rapid sends, edge taps and 280-point/1.6× text.
Its original empty-value fixture accepted only a placeholder; it now correctly
accepts both an empty value and a placeholder. This was a driver correction,
not an application delay or behavior change.

The completed final Android run is `evidence/height/android/android-checks.json`:
three unique rapid sends, immediate continuation, retained selection and native
keyboard typing, deletion/send clearing, 48-point camera-space reclaim and real
edge taps all passed. Its `android-progress.json` is an intermediate progress
snapshot (the driver does not mark it complete); the final checks file is the
completion record. This run also captured both palettes at 280 points / 1.6× text.

## Matched composer evidence and logical measurements

[Light before/after comparison](evidence/composer-comparison.png) and
[dark comparison](evidence/composer-comparison-dark.png) were generated with
ComposerComparison.swift and visually inspected. Each raster pixel in these
comparison sheets represents one logical point. Full-width captures are cropped,
not horizontally stretched to conceal the different 430 / 440 / 426.7-point
viewports. Source captures remain unchanged with exported per-test manifests.
The measured bounds and native frame observations are retained in
[composer-measurements.json](evidence/composer-measurements.json).

| Painted region | Reference | Final iOS | Final Android |
| --- | --- | --- | --- |
| Input, initial height | About 27 | About 30 | About 29 |
| Microphone/Send background | 32 square | 32 square | 32 square |
| Plus ink | 20 square | 20.3 × 20.7 | 20.3 square |
| Camera ink | 23 × 18 | 23.7 × 18.7 | 22.7 × 20.3 |
| Sticker ink | About 18.3 square | 18 square | 18 square |

Measurements are logical units; antialiasing adds roughly ±1 point to painted-edge
estimates. Input height is native-fitted, not fixed. The 2-point height increase
responds to the latest owner clarification. Android retains its native Material
camera/plus glyph: its camera silhouette and stroke weight differ from SF Symbols;
this visible native glyph treatment is not claimed to be an identical outline or
a missing framework capability.

Actual empty iOS native targets: attachment x=0..48, editor x=48..296, sticker
x=296..344, camera x=344..392, microphone x=392..440; every button y=872..920.
Android button targets are 144 physical pixels / 48 logical units each; the
editor and suffix are adjacent, with no overlapping frame. Near-edge editor and
sticker taps were separately exercised. Native sizing tests additionally cover
the adjacent hit boundary; screenshots alone cannot prove accessible touch areas.

`evidence/final/` preserves the earlier sizing acceptance captures.
`evidence/proportions/` contains the subsequent measured plus/camera/input-width
correction. iOS appearance captures wait for the system transition in the external
driver; earlier captures whose filenames did not match the transient appearance
are not used as matched-theme acceptance evidence.

`evidence/height/` contains final captures after increasing input height. The
`proportions/android-latest/` attempt captured the launcher and failed to find an
editor; those files are not Chat acceptance evidence. Android's earlier systemwide
input stall was resolved by restarting the same approved AVD, preserving its data.

## Fresh versus reused and unavailable checks

Native fitting probes in evidence/native-fit and the complete pinned API audit in
evidence/pinned-api.json are reused investigation evidence. Earlier lazy-list
geometry/reload/anchor tests and the earlier reader-anchor failure retain their
original provenance. Mounted 1,000-message tests freshly demonstrate bounded
construction and one preparation during unrelated updates; they are not a native
scrolling-performance measurement.

Recordings of the actual running apps were inspected via extracted frames, in
addition to still captures. They show keyboard/draft/theme/selection transitions,
not exhaustive continuous-motion acceptance. Real CJK marked-text IME, screen-reader
exploration, older OS versions, physical-device input and native large-history
frame profiling are not newly verified. Native composing state retention is
covered by focused model tests, not represented as a real CJK typing check.

Earlier full-screen evidence exposed Android initial text reflow clipping; the
latest cold light capture did not reproduce it. Different wallpaper density and
the earlier iOS larger-text header fitting boundary remain recorded in the gap
inventory; passing composer tests does not waive independent observations.

The final iOS recording `/tmp/chat-height-ios-visible.mp4` was inspected through
the retained [contact sheet](evidence/height/ios/recording-contact.png); it shows
actual native keyboard, send, theme and selection transitions. The full recording
remains at that temporary path. Earlier Android/iOS recordings retain their
pre-height-change scope. After testing, iOS appearance was restored to light and
the original Counter app was returned to the foreground. Android retained its
original night=yes setting and absent stylus-handwriting preference. Counter's
installation/data and owner/concurrent source changes were preserved.

## Existing abstractions inspected

- IconButton variants, TextButton configured fitting, ButtonStyle/IOSButtonStyle,
  existing measurement service and IntrinsicLeafLayoutNode.
- TextField native editor, InputDecoration, existing UIView decoration mapping,
  Row/Flex, directional padding and retained Element/controller/focus identity.
- UIKit UIButton configuration/backgroundInsets and native editor fitting;
  MaterialButton managed insets and Android EditText fitting.
- Existing ChatController/repository, MessageRows revision cache, ComposerControl,
  managed image assets, theme owner and lazy ListView delegate.

Reason a new abstraction is necessary:
- A private decoration widget/layout node keeps an optional suffix around a stable
  editor path using existing native decoration and Flex owners. It adds no service,
  transport or interaction owner. ComposerControl remains the example's reusable
  per-file component; no widget-returning helper was introduced.

Ownership analysis:
- Dart owns immutable configuration, message/draft application behavior and layout.
- Natively owns reconciliation, constrained allocations, native intrinsic requests
  and retained property publication.
- Native platform owns actual control paint/feedback/hit testing, accessibility,
  editing, selection/composition and keyboard/scroll interactions.

Platform requirement being satisfied: native editing and adjacent controls must
keep separate real hit allocations while compact visible content is fitted.
Why existing ownership was insufficient: the prior geometry conflated fitting
with the interaction floor; ownership itself is preserved, not replayed or replaced.

Flutter API verified: complete pinned ButtonStyle/constructor inventories and
TextField's 72 parameters, InputDecoration suffixIcon baseline. Existing deferred
and not-admitted parameters retain their explicit classifications.
Flutter baseline: 3.47.2 / Dart 3.13.2, revision d3b14c876900e553bc736ca19295fc09e3853e8e.
Intentional deviations: TextField.tapTargetSize is Natively-specific; shared native
suffix decoration is bounded (no implicit Flutter IconTheme, unsupported prefix or
suffix text/constraints admission). Native rendering is not a Flutter paint claim.

## Subsequent Chat continuation

The later [continuation validation](../chat_example_2026-11-07/CONTINUATION_VALIDATION.md) supersedes current-status claims above for call composition, Android cold text clipping, wallpaper density, actual narrow-width checks and reader-anchor checks. It retains the earlier results as scoped evidence. The original sizing representation and pinned oracle are reused; fresh focused native/model/app checks cover the later corrections. The earlier full-width captures labelled narrow are explicitly excluded from 280-unit acceptance and replaced by measured native UI checks.
