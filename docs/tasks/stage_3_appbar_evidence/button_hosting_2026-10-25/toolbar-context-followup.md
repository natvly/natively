# Native toolbar prominence and interaction — 2026-10-25

## Finding and correction

The previous correction removed the second capsule by hiding the bar background,
but semantic `IOSBarItemStyle.prominent` text controls still used a standalone
prominent-glass UIButton. That representation retained standalone press behavior.
The owner rejected it. This follow-up changes that semantic request to a content-only
configured UIButton inside a prominent UIBarButtonItem. UIKit now draws the bar
background and supplies its press deformation and neighboring-item interaction.
The requested fill is the bar item's tint. No custom glass or gesture animation is added.

Independent public UIKit probes on both runtimes confirmed the representation and
one callback for a tap and one for a hold. A nil foreground in the iOS 27 probe left
the custom label blue while the image was white. Semantic prominent content therefore
receives the observed white contrast default; explicit foreground/symbol overrides
remain effective. Ordinary unstyled toolbar content keeps adaptive `.label`, including
its pressed state. This does not change standalone TextButton defaults.

Explicit `IOSButtonStyle` glass/prominentGlass appearances remain deliberate configured
control requests with their existing factories and outer-background suppression.
System icon-only prominent items are unchanged. Clearing the semantic prominence
restores ordinary bar presentation without replacing the item or control.

## Scope and source

Starting HEAD: `c437785`. The working tree already contained the broader approved
hosting/shared-style work. [Source hashes](toolbar-context-source.sha256) identify
the complete dirty files used, not a claim that their entire diffs belong here.
This correction changes only:

- `text_button.dart`: project semantic bar prominence separately from a plain content configuration.
- `NativelyMeasurementHost.swift`: admit that existing property in hosted configuration and select the appropriate default foreground.
- `NativelyIosHost.swift`: apply the fill/style to the enclosing bar item; suppress the outer background only for explicit configured prominent factories.
- Existing Dart/native hosting tests: prominence, explicit styling, clearing, state and identity assertions.
- ADR-0038, API_FIDELITY, SUPPORTED_SURFACE and the task checkpoint: corrected mapping and evidence.

No new public API, wire version, state, navigation or scrolling behavior. Android
production code and the owner's example were not changed by this correction.

## Fresh validation

| Check | iOS 27.0 | iOS 26.4 |
| --- | --- | --- |
| Full NativelyIos suite | 158 tests, 1 skipped, 0 failures; 29.472 s | 158 tests, 1 skipped, 0 failures; 29.089 s |
| Independent UIKit probe | 1 test, 0 failures; 13.060 s | 1 test, 0 failures; 16.773 s |
| Hosted press foreground input | pass; 17.086 s | pass; 16.449 s |
| Mixed toolbar input | pass; 37.868 s | pass; 27.970 s |
| Prominent text/image input, both slots | pass; 103.729 s | pass; 104.216 s |

Input checks used the pinned Flutter Zero debug simulator build of the existing
`app_bar_button_hosting_acceptance.dart` fixture and the existing ControlTests drivers.
They exercised default/fill/foreground, plain/restored prominence, disabled and pressed
states, RTL/image order, mixed system/custom neighbors, callback counts, and removing
and restoring the last custom item. These are focused checks, not an exhaustive matrix.
The owner's current `icon_button.dart` was then rebuilt and captured on both runtimes.
This task did not write that file. It changed during the work outside this task
(initial SHA-1 `bdea940959b2d2198148345ca60019cd7714159f`, final
`394086e4133ec8dc139bc3bf6b627435bf2b08c9`); the current version is preserved and
its SHA-256 is included in the source manifest.

Dart: natively_widgets **990 passed**, natively **110 passed**, root test/tool **34 passed**.
Analysis of the two changed Dart packages: no errors or warnings; six existing
compatibility-alias deprecation infos. Known unrelated mutation golden/native-library
issues were not repaired or represented as passing by these scoped runs.

Retained excerpts: [native 27](toolbar-context-native27.excerpt.log),
[native 26.4](toolbar-context-native264.excerpt.log),
[input 27](toolbar-context-input27.excerpt.log),
[input 26.4](toolbar-context-input264.excerpt.log),
[UIKit 27](toolbar-context-uikit27.excerpt.log),
[UIKit 26.4](toolbar-context-uikit264.excerpt.log).
The [disposable UIKit source](toolbar-context-probe.swift.txt) records the independent
construction and input check, including the foreground difference between probe runs.

## Visual evidence and limits

[Owner example, iOS 27](toolbar-context-owner27.jpg) and
[owner example, iOS 26.4](toolbar-context-owner264.jpg) show a single prominent Add
pill beside the camera and green system prominent item, with no nested capsule.
[Press sequence, iOS 27](toolbar-context-press27.jpg) and
[press sequence, iOS 26.4](toolbar-context-press264.jpg) show the native bar deformation
and neighboring-item bridge during a hold. Tiles sample at one-second intervals;
labels are offsets within excerpts starting at 117 s and 109 s respectively in the
acceptance recordings. They are representative visual checks, not frame pacing or
latency measurements, exhaustive transient ink coverage, or owner visual acceptance.
Glass appearance can modulate the displayed contrast during feedback.

Raw recordings/results remain **local only**, outside Git:
`/tmp/natively-toolbar-context-20261025/` (`accept27.mov`, `accept26.mov`, corresponding
xcresults and exported attachments). They may be removed by OS temporary-file cleanup.
The small crops, excerpts and source above are the retained repository evidence.

The previous iOS 26.4 disable/re-enable failure in
[outer-background-correction.md](outer-background-correction.md) remains historical
and unexplained. Fresh complete passing input runs do not establish its cause or
prove all intermittent input failures eliminated. Overflow semantics are unchanged;
no new open-menu mutation guarantee is claimed.

## Ownership and abstractions

Existing abstractions inspected:
- Shared button configuration, native construction/fitting and state resolution.
- Hosted bar-item projection, singleton groups and menu representations.
- Existing event registration/routing and retained item/control identity.

Reason a new abstraction is necessary: none; the existing bar prominence property
and configured-content paths express this mapping.

Ownership analysis:
- Dart owns composition, explicit configuration, constraints and semantic identity.
- Natively owns translation, native fitting requests and current event routing.
- UIKit owns toolbar placement, background, native press interaction and overflow.

Platform requirement being satisfied: the semantic prominent request must participate
in native toolbar appearance/interaction while preserving explicit developer choices.
Why existing ownership was insufficient: ownership was already correct; the previous
standalone prominent factory selected the wrong native representation for this request.
No additional coordination or layout ownership is introduced.

Flutter API verified: reused the existing complete button/AppBar audit; no new public API.
Flutter baseline: pinned 3.47.2.
Intentional deviations: accepted iOS-specific bar/configured appearances and native
menu representation remain Natively extensions; overflow does not preserve custom
button backgrounds, composed visual layout or secondary interactions.

## Restoration

Disposable Control sources were restored byte-for-byte, including pre-existing driver
edits. Build-only project ordering changes were restored. The current owner example is preserved; its concurrent change is recorded above. No physical-device operations, staging,
commits or pushes; no XCTestDevices clones remain. Existing unrelated changes are
preserved. Phase 15 and owner visual acceptance remain open.
