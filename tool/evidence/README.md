# Evidence tooling without Python

Run commands from the repository root. These tools replace the removed evidence
scripts; they do not change framework behavior. The complete 40-entry mapping,
including SHA-256 of each recoverable original, is in [migration.json](migration.json).
Dart uses only its SDK. Swift uses macOS AppKit/Foundation. Video processing uses
installed `ffmpeg`/`ffprobe`; capture uses installed Xcode/Android tools. The tools
add no repository dependencies. Oracle projects use the selected SDK's Flutter
and flutter_test dependencies in temporary projects. `FFMPEG`, `FFPROBE` and `ADB` environment variables can
select executable paths (see `common.dart`).

## Offline checks

```
dart run tool/evidence/self_test.dart
dart analyze tool/evidence tool/native_navigation_probe/summarize_page_transition_probe.dart
swiftc -typecheck tool/evidence/images.swift
swiftc -typecheck tool/evidence/trace.swift
```

The self-test uses archived inputs and synthetic media/processes, not devices.
Historical native acceptance is not rerun by these commands.

| Purpose | Command |
| --- | --- |
| Eight Scaffold/native-Flutter comparisons | `dart run tool/evidence/measurements.dart scaffold EVIDENCE_DIR OUTPUT.json` |
| Keyboard trace and transition summary | `dart run tool/evidence/measurements.dart keyboard LOG OUTPUT.json` |
| Image preparation timing distributions | `dart run tool/evidence/measurements.dart image-timings LOG_DIRECTORY OUTPUT.json` |
| Navigation probe summaries | `dart run tool/native_navigation_probe/summarize_page_transition_probe.dart LOG_DIR` |
| Sampled image-list blank candidates | `dart run tool/evidence/video.dart spine VIDEO OUTPUT.json` |
| White-row scan over a time interval | `dart run tool/evidence/video.dart white-rows VIDEO OUTPUT.csv START END` |
| Status-return blank-body candidates | `dart run tool/evidence/video.dart status-return VIDEO OUTPUT.json` |
| Range telemetry/video correlation | `dart run tool/evidence/range_video.dart CAPTURE_DIR OUTPUT.json` |
| Button-frame change windows | `dart run tool/evidence/button_video.dart VIDEO OUTPUT.json` |
| Animation Hitches XML export | `dart run tool/evidence/export_trace.dart CAPTURE_DIR` |
| Trace tables, references, phases and telemetry | `swift tool/evidence/trace.swift CAPTURE_DIR OUTPUT.json` |
| Region dominant colors and WCAG pairs | `swift tool/evidence/images.swift contrast CONFIG.json OUTPUT.json` |
| Contact sheet | `swift tool/evidence/images.swift sheet CONFIG.json OUTPUT.png` |
| Frame extraction and paired motion | `dart run tool/evidence/media.dart CONFIG.json` |
| Checksums, links, patch provenance, keyboard trace | `dart run tool/evidence/audit.dart CONFIG.json OUTPUT.json` |

Missing files, malformed input and failed child commands fail the operation. Blank
candidates and contrast measurements are observations, not whole-feature acceptance.
Outputs must be placed outside archived evidence unless deliberately refreshing it.
The button analyzer additionally includes a changed-frame run ending at the final
frame; the old script dropped that run.

## Capture and input

Capture operates a target only when explicitly invoked. Obtain task authorization
first. Recipe generation itself does not operate any target. Supply the actual
project, scheme, test selector and target; old machine-specific IDs are not defaults.

```
dart run tool/evidence/recipes.dart foreground PARAMETERS.json CAPTURE.json
dart run tool/evidence/capture.dart CAPTURE.json
```

Recipe kinds: `foreground`, `range`, `button`, `search`, `record`, `android`.
An iOS parameter file has `device`, `output`, `project`, `scheme`, `derivedData`,
optionally `configuration`, `test` (full Xcode selector), `buildAction` and `probeModes`. `search`
also requires `app`; `button` requires `driver` as a command argument array.
`range` accepts `collectionConfig`; physical range capture requires `physical:true`
and that configuration. Android parameters are `device` (emulator serial), `output`
and `theme` (`light`/`dark`). Restore prior device settings after a capture session.

Example simulator parameters (replace placeholders):

```json
{"device":"SIMULATOR-UDID","output":"/tmp/foreground-run","project":"/tmp/probe/Control.xcodeproj","scheme":"Control","derivedData":"/tmp/probe-build","test":"ControlTests/ControlTests/testForeground"}
```

The capture configuration is reviewable JSON:

- `before`, `beforeStop`, `after`: lists of command argument arrays.
- `background`: objects with `command` and relative `log`.
- `test`: argument array; `timeoutSeconds` defaults to 1200.
- `requiredPatterns`, `forbiddenPatterns`: regular expressions checked in test output.
- `triggers`: `pattern`, `command`, optional `once`, `required`, `delayMs`,
  `background`, `log`, `timestamp`. `{1}` substitutes regex capture group 1.
- `requiredFiles`: nonempty artifacts required after successful collection.

Background capture is stopped even after test failure. `run.json` records actual
commands, exit status, timestamps and observed triggers. Do not treat an empty
capture or an instrumentation command's zero exit alone as successful acceptance.
Foreground recipes preserve theme/capture/pressed markers. Range recipes preserve
RANGE_READY start timing; button recipes preserve BUTTON_COMPARISON_READY ordering.
For mode matrices, generate a fresh output/config per mode and run each explicitly.

```
dart run tool/evidence/native_capture.dart trace COLLECTION.json
dart run tool/evidence/native_capture.dart collect COLLECTION.json
dart run tool/evidence/talkback.dart EMULATOR OUTPUT avatar
dart run tool/evidence/android.dart scaffold EMULATOR OUTPUT
dart run tool/evidence/appearance.dart SIMULATOR-UDID
```

TalkBack profiles are `avatar`, `dart`, `search`, `entry`; entry adds reference,
entry and placement arguments as reported by the command's usage. Android driver
profiles are `scaffold`, `entries`, `extra`, `policy`. They reject physical-device
serials. The appearance server handles explicit light/dark requests for the named
simulator. Native collection requires `device`, `output`, `bundle` and `files`;
physical capture also requires `physical:true`. Inspect `native_capture.dart` for
its trace duration and process-association checks before physical capture.

## Media configuration

A sheet configuration uses `width`, `height`, and `cells`. Each cell has `image`,
`box:[x,y,maxWidth,maxHeight]`, optional `crop:[x,y,width,height]` and `label`.
Coordinates refer to source pixels; no geometry is silently inferred.

```json
{"width":640,"height":360,"cells":[{"image":"/tmp/before.png","box":[0,20,320,340],"label":"Before"},{"image":"/tmp/after.png","box":[320,20,320,340],"label":"After"}]}
```

Contrast configuration: `pairs` contains `foreground` and `surface` RGB arrays;
`regions` contains `image` and `rect:[left,top,right,bottom]` (check the native tool's
schema for region naming). The tool reports the two dominant colors and counts.

Media configuration contains `output`, `frames` and/or `motions`, optional `sheet`.
Frames specify `name`, `video`, `time`, optional ffmpeg `filter`, `box`, `crop`,
`label`. Motions specify `name`, `duration`, and exactly two `inputs` with `video`,
`start`, `duration`, `filter`. Each input preserves real-time playback at 20 fps;
shorter inputs hold their final frame. Paired clips are illustrative comparisons,
not synchronized performance measurements. The generated recipe is retained.

## Audit configuration

All fields are optional, but at least one check must execute:

- `head`, `branch`, `emptyIndex`, `changedPaths`, `diffCheck` enforce packaging state.
- `protected` maps file paths to SHA-256 values.
- `manifests`: `path`, optional `exclude`, `revision`, `workingPaths`. Historical
  entries are read from Git without modifying the checkout.
- `documents`: Markdown paths; checks local targets, headings and whitespace.
- `patches`: `path`, `revision`, `fileCount`, `executedRoot`. Applies the retained
  patch in a temporary directory and compares each result to executed sources.
- `keyboard`: `log`, `trace`, `records`, `samples`, `notifications`; re-derives the
  trace, verifies exact semantic equality and retained sample state.
- `writeManifest`: `output`, `paths`; refuses an existing manifest.

Frozen historical HEAD, branch, source hashes and required capture counts remain
inputs to the audit. Never substitute the current checkout values merely to make
an old checkpoint pass. Missing historical temporary sources must be reported as
unavailable, not skipped. JSON key ordering is not a semantic difference.

## Migration provenance

38 originals were recovered from Git and compared during migration. Two untracked
composition contact-sheet scripts were already deleted and could not be recovered;
their extraction/contact-sheet capabilities are replaced by `media.dart` and
`images.swift`, but exact script parity cannot be established. Historical screenshots
and measurements are preserved. Native/device capture flows require their archived
fixtures and authorized targets; offline tooling validation does not claim new
UIKit/MDC or accessibility acceptance.

## Packaging selected evidence

`dart run tool/evidence/package.dart PACKAGE.json` copies selected files and
XCResult attachments and extracts matching log lines. Configuration:

```json
{"output":"/tmp/compact-evidence","copies":[{"source":"/tmp/run.log","name":"run.log"}],"attachments":[{"manifest":"/tmp/export/manifest.json","names":{"idle":"idle.png"}}],"excerpts":[{"source":"/tmp/run.log","name":"input.txt","patterns":["callback|AssertionFailure"],"tail":32}]}
```

Missing or ambiguous attachments, empty excerpts and overwrites fail explicitly.
Historical sampling inputs are in [historical-sampling.md](historical-sampling.md).

## Migration verification (2026-11-03)

Read [the verification report](verification.md) for the 40-entry audit, device
coverage and input availability; [MIGRATION.md](MIGRATION.md) gives the verdict.
Run the focused independent tests with:

```sh
dart run tool/evidence/self_test.dart
dart run tool/evidence/analysis_test.dart
dart run tool/evidence/verification_test.dart
dart run tool/evidence/protocol_test.dart
dart run tool/evidence/native_paths_test.dart
dart run tool/evidence/recipe_test.dart
dart run tool/evidence/contrast_test.dart
dart run tool/evidence/android_support_test.dart --include-timeout
dart test test/tool/android_acceptance_selection_test.dart
```

`native_paths_test.dart` substitutes a fake `xcrun` and performs no physical-device
operation. The fake checks process association, all seven XML exports, collection,
nonzero exits and missing outputs; native XML interpretation is tested separately.
`recipe_test.dart` checks remedy marker offsets and actually builds a paired clip,
checks its frame count/duration and verifies the shorter input holds its last frame.
`contrast_test.dart` uses retained screenshot pixels and archived ratios, without
converting them to the Mac's device color space. Contrast inputs must be 8-bit RGB
screenshots; other formats fail explicitly rather than silently changing samples.

Run each oracle with the SDK specified in its existing
[Flex](../flutter_flex_oracle/README.md) or [Stack](../flutter_stack_oracle/README.md)
README, then independently check the new candidates:

```sh
dart run tool/evidence/oracle.dart flex --flutter FLEX_FLUTTER /tmp/new-flex-candidates
dart run tool/evidence/oracle_check.dart flex /tmp/new-flex-candidates
dart run tool/evidence/oracle.dart stack --flutter STACK_FLUTTER /tmp/new-stack-candidates
dart run tool/evidence/oracle_check.dart stack /tmp/new-stack-candidates
```

For native smoke reproduction, supply an explicitly authorized **simulator or
emulator**, and a new output directory. These verify tooling, not Natively feature
acceptance. They do not create, boot, shut down or delete targets themselves.

```sh
dart run tool/evidence/device_smoke.dart simulator SIMULATOR /tmp/new-sim-smoke
dart run tool/evidence/simulator_test.dart SIMULATOR /tmp/new-native-input
dart run tool/evidence/appearance_test.dart SIMULATOR
dart run tool/evidence/device_smoke.dart android EMULATOR /tmp/new-android-smoke
dart run tool/evidence/talkback.dart EMULATOR /tmp/new-console-smoke console-smoke
```

The iOS test copies the existing Control project into its disposable output and
builds the dedicated UIKit fixtures under `fixtures/`; it never edits the original
project. The Android smoke uses Settings, verifies the typed query in the UI tree,
and restores Home. Both restore prior appearance and terminate only processes they
start. Console smoke verifies gesture transport/acknowledgements; it does **not**
assert TalkBack focus, traversal or activation. The other TalkBack profiles retain
their original fixture selectors; install those fixtures before running them.
Some Android runtimes lack a working native screen recorder: failure is an error,
not an empty successful capture. Failed Android pulls retain their unique remote
movie for explicit recovery; successful pulls remove that movie.

### Retained media and historical recipes

```sh
dart run tool/evidence/historical_recipes.dart subtitle INPUT_DIRECTORY /tmp/new-configs /tmp/new-media
for config in /tmp/new-configs/*.json; do
  dart run tool/evidence/media.dart "$config" || exit
done
```

Kinds are `subtitle`, `remedy`, `strips`, `motion`. Input filenames and all sampling
settings are in [historical-sampling.md](historical-sampling.md). The generator
preserves those selections and never invents missing movies/markers. Remedy inputs
are `remedies264.mov`, `remedies270.mov`, corresponding `run264.log`/`run270.log`, and
`video264-start.txt`/`video270-start.txt`. Subtitle filenames are
`final-transition264.mov` and `final-transition270.mov`.

For continuous sampling, use `sampleFps` and zero-based `frameIndex` on a frame
entry. This decodes from the start through the fps filter and selects that exact
sample. `time` may remain as descriptive provenance; direct `-ss` extraction is
used only when no `frameIndex` is supplied. These modes are intentionally distinct.

```json
{"output":"/tmp/new-samples","frames":[{"name":"sample-50","video":"/tmp/source.mp4","sampleFps":4,"frameIndex":50,"time":12.5}]}
```

```sh
dart run tool/evidence/media_test.dart /tmp/new-retained-media
```

That retained-input test uses the two composition recipes and their stated source
paths, plus `/tmp/composition-review-title-motion.mp4`. It fails if these external
historical inputs are absent. The report records the fresh successful run and
hashes; this dependency is not a claim that raw movies are committed. To reproduce
elsewhere, restore those inputs at the paths specified by the retained recipes.
Do not substitute a new feature capture and call it historical parity.

Capture configs also accept `cleanup` (always run after stopping owned processes)
and `commandTimeoutSeconds` (default 1200 for auxiliary commands). Cleanup failures
fail the run and are included in `run.json`. Output directories must be new;
leftover files cannot satisfy `requiredFiles`. iOS recipe parameters additionally
accept `configuration`, e.g. `Release`, preserving historical release-vs-debug
selection. For physical range records, explicitly supply the original build action,
selector, collection file list and configuration; physical execution was not part
of migration verification. `export_trace.dart` requires fresh XML output paths,
exports the table of contents and six schemas, and rejects missing outputs. Copy
an archived trace to a new directory before exporting it again.

Audit `keyboard` also accepts `timelineText` and/or `timeline` (JSON), which are
compared exactly/semantically in addition to the complete event trace. Packaging
also accepts `trees:[{"source":"/tmp/source/Control.xcodeproj","name":"sources/Control.xcodeproj"}]`;
recursive copies reject symlinks and overwrites. Use `native_capture.dart collect`
for the optional original native callback logs before packaging filtered excerpts.
