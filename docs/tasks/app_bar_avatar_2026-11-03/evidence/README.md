# AppBar avatar evidence and sizing follow-up

2026-11-03. The follow-up supersedes the original report's interpretation of the
32×22 iOS allocation. That result was a Natively bug. Captures were inspected;
callback success alone did not establish visual acceptance.

## Fresh inspected follow-up

- [Before / after / independent UIKit](ios-sizing-before-after.jpg): the same
  requested32×32 image became32×22 before the correction and stays32×32 afterward
  in both actual56×36 native controls. The third row is an independent configured
  native image button beside an empty-image reservation/passive-view button.
  Native fitting compresses nominal vertical margins, not these32-point images.
- [Compact titles and supported style clearing](ios-title-and-style-followup.jpg):
  initial name/status, usable short name without status at2×, separate long-name
  wrapping/clipping stress cases, internal RTL, explicit styling and clearing.
- [Independent custom-title limits](ios-title-reference-followup.jpg): native
  UIStackView/UILabel in260pt width at1×/2×, compared with the hosted long/large
  stress case at440pt. These are different widths, explicitly labelled. Native
  UILabel truncation is not a new Natively Text API; the hosted existing Text
  wraps/clips. Normal440pt fitting is in the first comparison.
- [Android API36 and API24](android-runtime-followup.jpg): fresh application crops
  show asserted native light/dark modes, image update, clearing, narrow viewport, large text and
  RTL. API24 captures are external adb screenshots of the emulated display:
  UiAutomation.takeScreenshot is unavailable there. Black letterboxing/unequal
  screenshot scales are preserved; these are not pixel-parity comparisons.
- [UIKit already-open overflow](ios-overflow-followup.jpg): hosted and independent
  UIKit menu after reopen, with current generation2 labels/checkmarks. Real input
  first established that visible rows remain a snapshot while open, disabled or
  removed stale rows cannot activate, and reopening refreshes current state.
  Android updates visible rows in the same popup; its input test passes separately.

Fresh geometry: [iOS application run5](ios-sizing-correction-geometry.json),
[matched UIKit fitting](ios-matched-fitting.json),
[Android API36](android-api36-followup-geometry.json), and
[Android API24](android-api24-geometry.json). iOS uses points; Android records
physical pixels (API36 density3, API24 density2). Identity addresses/hashes are
per-run observations, not stable protocol identifiers. The iOS observer records
only changed geometry and checks mounted allocation agreement. Repeated unchanged
native fitting yields the same result; no preferred/allocation feedback shrinkage
or doubled insets is observed. Explicit20×24 insufficient native bounds remain a
separate finite-clipping case.

[sizing-followup-validation.txt](sizing-followup-validation.txt) contains compact
red/green and final-run outcomes; [validation.json](validation.json) preserves the
initial results and adds the scoped follow-up. [android-talkback.txt](android-talkback.txt)
records actual service traversal/activation/disabled/search restoration.
[Native VM lifecycle](native-vm-lifecycle.txt) records retained weak root/control
objects after source hot reload and release after restart, on both applications.
The earlier [Android](android-lifecycle.txt) and [iOS](ios-lifecycle.txt) traces
establish Dart State behavior in separate actual VM sessions. No local VM-service
URLs or authentication tokens are retained.

## Reproduction and source provenance

The parent [report](../README.md#reproduction-and-protected-work) contains build,
selection and instrumentation commands. Final iOS paired selection is
`/tmp/avatar-ios-sizing-acceptance5`, Android API36 final input is
`/tmp/avatar-android36-nightmode-final.log`, API24 is
`/tmp/avatar-android24-nightmode-final.log`. Generated SDK/native/test copies must
be refreshed before building. Both runs use the final fixture and production sources. The harness asserts the
active light/dark configuration: API24 uses public UiModeManager because its
`cmd uimode` shell command is absent; API36 uses the shell command. Both restore
night mode and display size in a finally block. Earlier API24 captures incorrectly
used that absent shell command and do not establish theme acceptance.

Retained sources: `reference/ios/fitting.swift`, `reference/ios/overflow.swift`,
independent MDC project, pinned Flutter oracle, dedicated avatar fixture,
RunnerTests observer, ControlTests input driver and Android acceptance class.
No reference imports Natively fitting or factories. To reproduce open-menu checks,
build the driver with `NATIVELY_ACCEPTANCE_BUNDLE_ID` set to the avatar application's
bundle, then select `ControlTests/testNativelyAppBarAvatarOpenOverflow()`; repeat
with `dev.natively.avatarreference` and the separately built overflow reference.
Do not run the reference app concurrently with the avatar application's input.
The fixture/reference arm12/24/36-second changes; timing belongs only to tests.

Export XCUITest attachments with `xcrun xcresulttool export attachments --path
<result.xcresult> --output-path <directory>`. Suggested names identify each phase.
iOS bar crops use source rectangle(0,150,1320,365) in3× screenshots, resized to880px.
Android API36 bar crops use(0,165,1280,350); API24 uses(110,0,970,140) in its
letterboxed1080×1920 external capture (narrow uses y=0…170 to retain its complete
bar). Overflow evidence retains complete frames,
scaled to440px wide. No avatar pixels or control frames were altered.

## Retained initial evidence, not current iOS sizing acceptance

[ios-bars.jpg](ios-bars.jpg), [android-bars.jpg](android-bars.jpg),
[search-overflow.jpg](search-overflow.jpg), and
[native-reference-comparison.jpg](native-reference-comparison.jpg) retain the
original implementation snapshots. The old iOS crops show the oval bug and must
not be presented as successful avatar fitting. Search/overflow and unrelated
native ownership observations remain useful within their original scope.
Original geometry is retained in `ios-reference-geometry.json`,
`android-reference-geometry.json`, `ios-application-geometry.json` and
`android-application-geometry.json`.

Full VoiceOver and iOS16–25 execution remain open. No executable Live Dev consumer
exists; shared bytes and production FFI have separate passing evidence. The slice
remains experimental. The owner authorized scoped local packaging with these
acceptance gaps open; this does not establish full acceptance. Phase15 remains open.

## Authorized local packaging

[Snapshot checks and scope](packaging-validation.md), [fresh test excerpts](packaging-checks.txt),
[source/protected-file hashes](source-manifest.json) and [artifact hashes](artifact-manifest.json)
record the separate commit-validation pass. Application runs above are reused
with their original provenance; no additional application-level Dev or older-iOS
execution is claimed.
