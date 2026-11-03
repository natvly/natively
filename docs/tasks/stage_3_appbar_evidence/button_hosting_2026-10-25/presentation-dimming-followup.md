> Repository tooling update (2026-11-03): executable replacements are in `tool/evidence/`. See [tooling instructions](../../../../tool/evidence/README.md) and the complete old-to-new command inventory. Historical measurements remain unchanged. Capture recipes require explicit targets and fresh output paths.

# Hosted button presentation dimming — 2026-10-26

## Finding and correction

Starting source: `9a41329f109d0622723847ccfb87d5d07deb4d93`, with the existing uncommitted toolbar corrections preserved. The owner's recording was reviewed without modification. This follow-up changes only the shared iOS configured-button resolver and its regression coverage; it does not change hosting selection, bar groups, navigation, scrolling, Android, public API or ABI.

The prominent configured image already received an independently resolved foreground, rendered as `alwaysOriginal`. The title only received `baseForegroundColor`. During presentation dimming UIButton substituted a tint-derived title foreground: the default white title became dark green while the separately resolved image stayed pale. `alwaysOriginal` is not a blanket exemption from native presentation dimming; removing all native dimming would be an incorrect correction.

The existing title-attribute transformer now carries the resolved foreground for hosted, non-attributed labels. The existing state palette handler reruns that same configuration resolver for a hosted state foreground override, so the image and title receive the same requested input. Rich attributed labels retain their own attributes. The `hosted` field is immutable configuration context, not interaction tracking. Standalone configuration retains its previous path. No sheet observer, state machine, replay or global color override was added.

## Independent UIKit comparison and visible results

The retained independent references use public UIButton configurations and UIBarButtonItem hosting. The white reference compares a title-attribute foreground with the previous base-color-only title. The second reference uses a targeted system item with the same singleton grouping and navigation-controller sheet, plus shared-purple configured content and an independently attributed title.

- Default prominent content: after the correction the title no longer becomes the anomalous dark-green label beside a pale plus. Both slots track the independent white-input reference through sheet presentation and dismissal, including light → dark → light on the same mounted route. Native shading remains; this is not a claim of exact displayed image/text RGB equality.
- Inherited blue system prominence: the exact independent reference becomes grey during presentation on iOS 27.0, while the iOS 26.4 reference remains blue. Natively follows that runtime-specific native treatment. It was not normalized.
- Explicit green fill remains green on both runtimes. Its difference from inherited blue is legitimate native treatment, not evidence that every background must dim identically.
- Independent orange symbol/cyan label inputs remain distinct. Shared purple still has different composited title/image shading during presentation; independent UIKit reproduces this, including its direct attributed-title control. This is a native composition difference, not permission to promise pixel-identical dimming for every explicit color.
- Clearing the foreground override restores the default; plain hosted controls retain adaptive foreground. Held and disabled states were captured, then sheet dismissal restored appearance and enabled state. Native press feedback remains visible.

Close-ups (annotated, cropped from simulator captures):

- [iOS 26.4](presentation-dimming-ios264.jpg)
- [iOS 27.0](presentation-dimming-ios27.jpg)

The iOS 26.4 montage includes the pre-correction dark-green label for comparison. Each montage labels Natively phases and separate UIKit references; these are not a single combined app. Agent visual inspection establishes the stated correction, not owner visual acceptance.

## Focused validation actually run

| Check | iOS 26.4 | iOS 27.0 |
| --- | --- | --- |
| Five native configuration/state/hosting regressions | 5 passed, 0 failures | 5 passed, 0 failures |
| Same-mounted real-input Natively sheet flow | 1 passed, 251.678 s | 1 passed, 250.293 s |
| White-input independent UIKit reference | 1 passed, 24.822 s | 1 passed, 28.971 s |
| Exact system-item and explicit-color UIKit reference | 1 passed, 23.248 s | 1 passed, 26.792 s |

The added dimmed-title regression fails on the pre-correction resolver: one test, 270 assertion failures across the existing combinations. With the correction it passes. It checks the independently requested title input; rendered evidence above answers the separate presentation question.

The native checks cover state palettes, clearing retained foreground/font, held style updates, system tint inheritance and the shared hosted leading/actions path. The live flow covers four color phases (default, independent colors, shared override, cleared) × light/dark/light, each with enabled and disabled sheet presentation/dismissal. It presses each slot 12 times, changing the callback generation partway through. The final weighted totals are 18/18, with the plain control at zero; these are not 18 physical activations. Identity retention is asserted by the native regression, and the live route remains mounted through the sequence.

[Retained test excerpts](presentation-dimming-validation.excerpt.log). Existing earlier full native, Dart and tool results are reused where unchanged; this task does not claim a newly green full repository. No fresh overflow, RTL, Android or physical-device acceptance is claimed. These are debug simulator results, not release-performance measurements.

## Reproduction and retained sources

- [Separate Dart fixture patch](presentation-dimming-fixture.patch); it does not replace the owner's example.
- [Two XCUITest methods](presentation-dimming-driver.swift.txt); insert in the existing ControlTests class rather than duplicating the class.
- [Independent white UIKit reference patch](presentation-dimming-reference-white.patch).
- [Independent explicit/system UIKit reference patch](presentation-dimming-reference-explicit.patch). Apply the reference patches separately against the original Control AppDelegate; they are alternative fixtures.
- Generate the capture configuration with `dart run tool/evidence/recipes.dart foreground PARAMETERS.json CAPTURE.json`, then execute `dart run tool/evidence/capture.dart CAPTURE.json`. Parameters explicitly name the simulator, project, test selector and new output directory; test markers trigger appearance changes and screenshots. See the tooling README for the JSON schema.

Build the separate fixture with the pinned Flutter Zero runtime and `build ios --simulator --debug -t lib/presentation_dimming_probe.dart` from examples/counter, then install its Runner.app on the selected simulator. Run `testNativelyPresentationDimming` using the existing Control project. For UIKit references use `testPresentationDimmingReference` with each disposable reference patch. The helper records held states 1.2 seconds into each 1.5-second press. Capture timing is approximate and used for visual inspection only.

Full local screenshots, build logs and test outputs remain at `/tmp/natively-presentation-dimming/{after264,after27,title264,title27,exact-reference264,exact-reference27}`. These are local disposable artifacts, not files included in Git; they may expire. Only annotated images, compact excerpts and reproducible sources are retained here.

## Ownership and abstraction report

Existing abstractions inspected:
- ButtonConfiguration and hostedButtonConfiguration: configuration context and bar-specific defaults.
- iconConfiguration and titleTextAttributesTransformer: shared native content resolution.
- installStateColors: existing UIKit configuration-state updates.
- Existing hosted item/group reconciliation, system prominent items and event routing.

Reason a new abstraction is necessary:
- None. The correction extends the existing configuration transformer and state resolver.

Ownership analysis:
- Dart owns composition, requested colors/styles, semantic identity and current callbacks.
- Natively owns translating those requests consistently into native configuration and preserving identity.
- Native platform owns presentation dimming, press feedback, toolbar placement, compositing and interaction.
Platform requirement being satisfied: requested foreground inputs must not accidentally split between an explicit image and a separately substituted title before native presentation treatment.
Why existing ownership is insufficient: ownership itself is sufficient; the old configuration supplied incomplete title attributes. No boundary or synchronization mechanism changes.

Flutter API verified: existing TextButton, IconButton and AppBar audit reused; no new public surface.
Flutter baseline: pinned Flutter 3.47.2.
Intentional deviations: accepted Natively iOS configuration/bar-item extensions and native toolbar appearance remain unchanged; exact Flutter rendering is not claimed.

## Restoration and limits

Disposable Control sources restored byte-for-byte, the separate Dart fixture removed, and the owner example/Xcode project preserved byte-for-byte relative to task start. No physical-device operation, staging, commit or push. Phase 15 and owner visual acceptance remain open. Exact composited color parity for arbitrary explicit colors is not promised; the independently reproduced native differences above remain visible.
