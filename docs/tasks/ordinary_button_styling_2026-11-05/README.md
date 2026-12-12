# Ordinary-button content styling — 5 November 2026

The typography, icon-tint and larger-text fitting corrections are implemented through existing owners.
C1 was explicitly approved by the owner (“Approve C1”), before its implementation.
This report covers ordinary buttons and the requested
[MenuItemButton state-color follow-up](menu-state-colors/README.md), not completion
of the native-menu phase.
The [four IconButton variants continuation](variants-2026-11-06/README.md) fixes local foreground precedence and UIKit body-image tint. The approved [destructive-menu extension](destructive-action-2026-11-06/README.md) builds on these fixes. Each report separates fresh tests/native comparisons from reused evidence. N1 remains pending and unimplemented. Phase 15 remains open.

## Root causes and bounded correction

1. `_ButtonConfiguration.resolve` previously set both shared local and component
   theme styles to null whenever IOSButtonStyle was present. This implemented
   ADR-0038's earlier isolation rule and discarded `textStyle` before both native
   measurement and drawing. C1 narrowly changes that rule: shared `textStyle`,
   `foregroundColor` and `iconColor` remain content inputs. Separate style sources
   still isolate all other shared geometry/background/interaction fields.
   Owner: `packages/natively_widgets/lib/src/text_button.dart`, content-source
   selection around line 1324 and resolution around lines 1369–1474.
2. Traditional unconfigured UIButton image projection assigned
   `imageView.tintColor`. UIKit updates that owned image view during native
   layout/state changes, allowing inherited blue tint to replace red. Creation
   and retained updates now assign the public control's `tintColor`. Returning
   to a generic button clears it to native ancestor inheritance. Owner:
   `native/ios/Sources/NativelyIos/NativelyMeasurementHost.swift`, lines 279,
   482 and 565. No menu-title API is involved.
3. The larger-text application inspection then exposed a separate fitting defect:
   the detached measurement UIButton did not receive the live root's content-size
   category. Font points were correct, but UIKit chose different native insets and
   symbol metrics, producing undersized outer allocations and visibly clipped
   titles. The existing measurement context already includes that category.
   `fitButton`, around line 973, now supplies it to the temporary measurement
   control through public iOS17+ trait overrides and updates those traits before
   asking UIKit to fit. Live controls, parent constraints and AppBar mappings are
   unchanged. The glass reproduction requires iOS26; no older-runtime execution
   is claimed. Six independent fitting comparisons failed before this correction.

No new public property, ABI, capability, dependency, renderer, separate fitting path,
native presenter, coordinator or interaction replay was added. Android production
code is unchanged. Existing body/AppBar mappings, fitting, tonal/background and
contrast corrections remain in place. Composed avatar content keeps its explicit
descendant-styling grammar; C1 does not newly project whole-button typography or
foreground onto that subtree.

## Precedence and clearing

Within shared content sources, resolve current WidgetStates, local before component
theme; null resolution continues to the next applicable source.

| Content | Highest priority first |
|---|---|
| Title typography | Explicit child Text.style field; resolved shared textStyle; existing inherited/native metrics |
| Title color | Explicit IOSButtonStyle.foregroundColor; explicit child/run color; shared foregroundColor; textStyle/inherited/native color |
| Image color | Explicit iOS foregroundColor; Icon.color; shared iconColor; shared foregroundColor; native tint |

Existing native state-color overrides and UIKit/Material feedback transformations
retain their priority. Omitting an override preserves applicable defaults. Clearing
it recomputes the next source; clearing the entire shared style restores the
existing inherited/native content defaults. No saved default or replay queue is
introduced. IOSButtonStyle has no invented font property. Its appearance and
control-size choices continue to select native configuration/fitting.

## Public API fidelity

Flutter API verified: TextButton/TextButton.icon, styleFrom, ButtonStyle and relevant
Text/Icon content/state inheritance. Flutter baseline: 3.47.2 / Dart 3.13.2,
`d3b14c876900e553bc736ca19295fc09e3853e8e`.

See [complete bounded audit](api-audit.md), [approval](precedence-amendment.md),
and [fresh executable oracle](oracle/test/content_test.dart).
Intentional deviations: native typography defaults, native fitting/drawing and
feedback; C1's iOS configuration precedence is Natively-specific. There is no
claim of identical Flutter-painted Material output. The MenuItemButton follow-up
verifies the already-approved mapping and adds coverage/documentation; it changes
no menu styling behavior or compatibility boundary.

## Change inventory and ownership

Only task-owned hunks in these already concurrently modified files belong here:

- `text_button.dart`: documentation plus separate content style sources/resolution.
- `NativelyMeasurementHost.swift`: three tint assignment/clearing hunks and one measurement-trait correction.
- `text_button_projection_test.dart`: `_ContentStyleButton` and two retained
  plain/icon regressions, covering measurement/property projection, local/theme
  precedence, child overrides, disabling, clearing, State/native identity and
  current callbacks.
- `ConfiguredButtonFittingTests.swift`: four independent UIKit regressions for
  traditional tint/clearing, regular and accessibility-sized glass fitting/drawing,
  and generic restoration.
- ADR-0038, SUPPORTED_SURFACE and API_FIDELITY: narrow C1 contract/proof updates.
- This task directory: approved amendment, audit, isolated fixture/reference,
  oracle, compact visual evidence and checks/provenance.

The task's exact production delta against its pre-task snapshot is retained in
`checks/owned-dart.diff` and `checks/owned-native.diff`; do not use the entire dirty
working-tree diff as this correction's inventory. Protected Counter example,
sample application, Xcode/signing and unrelated changes were not written. The
MenuItemButton follow-up adds one regression each to existing Dart/Android/UIKit
menu suites, public documentation and task-owned references/evidence. The index
and protected Counter example changed concurrently;
their changes were detected and left untouched. No staging, commits or pushes.

Existing abstractions inspected:
- TextButton.styleFrom, WidgetStateProperty resolution and button component themes.
- Projected Text/Icon Elements and `_ButtonConfiguration.resolve`.
- Configured measurement request/cache and shared UIKit configure/updateButton.
- Native title attributes/image configuration and existing AppBar hosting/fitting.

Reason a new abstraction is necessary: none; existing owners suffice. Task-only
widget classes extract fixture composition in accordance with AGENTS.md.

Ownership analysis:
- Dart owns explicit content intent, callbacks, State and outer constraints.
- Natively owns validated resolution into the same measurement/drawing input.
- Native platform owns leaf fitting, drawing, states, input and feedback.

Platform requirement being satisfied: UIKit control tint must own template-image
inheritance; explicit admitted font requests and native content-size traits must
reach both fitting and drawing.
Why existing ownership is insufficient: ownership itself was sufficient; one
approved precedence boundary, incorrect tint target and missing native measurement traits needed correction.

## Fresh evidence and historical failures

Isolated validation root:
`/Users/binemmanuel/.codex/tmp/natively-ordinary-button-styling-20261105`.
Only this separate application's generated configuration was adjusted for fixtures.
No Counter/sample/Xcode project modification was used for validation.

| Check | Result / scope |
|---|---|
| Before Dart regression | Both plain/icon cases fail: expected font20, actual14. `dart-before-valid.log`. |
| Before UIKit regressions | Five tint assertions fail against independent UIButton; `native-before-test.log`. Six scaled-fitting assertions also fail; `native-scaled-before.log`. |
| Focused Dart | 279 passed after the menu-color regression: projection, state, IconButton AppBar and native-menu tests. Earlier 278-pass log retained. |
| Pinned Flutter oracle | 3 passed: actual rendered plain/icon content, input, styleFrom/state resolution and retained clearing. |
| Native iOS26.4 | 33 passed: ConfiguredButtonFitting + AppBarSubtree. Independent glass fit/font/title bounds match at14/20/26, including six accessibilityXXXL fitting comparisons; traditional tint matches through light/dark, enabled/disabled, color removal and identity retention. |
| Measurement transport | 23 passed; unchanged wire/capability. |
| Android offline build/native units | APK built; typography4 + icon-metrics4 tests passed. No production Android change. |
| iOS26.4 actual app | Light/dark/larger text, five body + leading/actions, 8 callbacks per run, style update/clearing/disabled/RTL. Four final cases passed (light/dark/larger text and a separate disabled-center-input case); current callback count checked after each input. |
| iOS27 actual app + independent UIKit | Four application and four reference cases passed: light/dark/larger text, update/clearing/disabled/RTL, actual input and callback counts. Final scene-based reference and inspected original attachments retained. |
| Android actual app | Light/dark/fontScale1.8; five body + leading/actions, 8 callbacks per run. Disabled center input produces no callback. |

Native reference fixtures use public UIKit UIButton/Configuration and independent
MDC MaterialButton construction; no Natively button factories or measurement
helpers. Android reference constructs only its icon asset from the admitted font;
MDC owns button rendering/fitting/input. Theme/text-scale changes are local to the
fixture window/activity, leaving device settings unchanged.

Full historical logs remain in the isolated root. Early test fixture setup errors
(invalid inherited context/color literals, an invalid zero SF-symbol weight,
CGFloat/Double assertion typing and wrong working directories) were corrected in
the fixtures; they are not production defect evidence. The first Flutter retained
oracle hit the pinned TextStyle inherit interpolation assertion; zero oracle-only
animation duration isolates settled semantics. No native animation was changed.
The initial independent UIKit reference incorrectly zeroed native glass insets;
those visuals are excluded. A subsequent disabled-input assertion exposed that
the reference's UIBarButtonItem needed its enabled state set as well as its
custom UIButton; its older toolbar-disabled captures are excluded. Production
application disabled-input checks passed. Android's initial reference put the
first button under the status bar; reference insets were corrected. The first
Ruby driver accidentally shadowed Object.tap, failing before input; it was
corrected to press_control. These failures remain labelled in checks.

The first iOS27 independent reference failed at launch because that runtime
requires a scene lifecycle. Only the disposable reference was corrected to use
UIScene. Its first corrected build also needed its explicit iOS26 deployment
target for the glass/trait APIs. The initial result bundle contains four passing
application cases and four failed reference launches; the final separate reference
run passes all four. Logs preserve both outcomes. No production change was made
to obtain this reference pass.

A build was initially launched after a source-copy command failed because of its working directory; `app-scaled-build.log` is excluded as mixed-source provenance. The corrected copy was hash-verified, rebuilt (`app-scaled-build-verified.log`) and used by the four passing final application cases.

The first larger-text reference used preferred-body scaling rather than the
framework's declared UIFontMetrics reference-font14 scalar. That superseded
capture is excluded. The final reference uses the same scalar and exposed the
real production clipping defect; the failed capture and six failing assertions
are retained. Android's initial larger-text reference used nonlinear SP; the
final reference explicitly uses the admitted scalar pixel input instead.

Existing valid native-menu acceptance evidence is reused without repeating the
five overlap sequences. It establishes unchanged menu paths, not new ordinary
button visual acceptance. Hardware-keyboard/older-runtime menu limitations remain
as recorded by that task; no new phone operations were performed.

## Inspected visuals and measurement

See [visual index and comparison limits](evidence/README.md). The inspected
[before/after](evidence/comparison-ios-before-after.png) shows explicit font20
reaching glass text/image buttons and red foreground reaching the traditional
plus. The [larger-text comparison](evidence/comparison-ios-large-fitting.png)
shows the subsequent clipping defect, final application and matched independent
UIKit body controls. The final larger-text state sheet also covers retained green,
clearing, disabled and RTL. Light/dark body content remains legible and unclipped.

Painted red content bounds, independently scanned from native screenshots, match
at regular scale: Font20 180×43, Plus20 258×52, Red plus304×57, Override220×44 pixels.
At accessibilityXXXL: Font20 496×122 and Plus20 694×163 match; Override599×122
matches. Legacy Red plus is680×146 versus681×146 in the reference (one raster
pixel), with different structural x allocation. Full results are retained in
`checks/paint-bounds*.jsonl`; these are content bounds, not glass/background or
whole-AppBar pixel-equivalence claims. Native fit regressions independently verify
exact intrinsic sizes at14/20/26 for plain and icon glass controls.

Android light/dark/large state sheets show matching explicit typography/tint,
independent icon/child overrides, updates, clearing, disabling and RTL. The final
linear-scale reference is used for larger text. Application and reference canvas
colors differ because their inherited themes differ; that is excluded from an
explicit-content comparison. No Android production source changed.

Fresh iOS27 light/dark and larger-text/state sheets are also inspected. The
explicit body typography/image colors match independent UIKit content, larger
text remains unclipped, and updates/clearing/disabled/RTL remain readable. This
adds visual/input execution on27; exact pixel measurements above remain the
recorded26.4 measurements, not newly claimed27 measurements. Independent reference
toolbar grouping is not used as a whole-AppBar appearance oracle.

The detached measurement-control fix uses public
[UIView traitOverrides](https://developer.apple.com/documentation/uikit/uiview/traitoverrides-2tqxk?language=objc)
and [UITraitOverrides](https://developer.apple.com/documentation/uikit/uitraitoverrides-swift.struct?language=objc),
then `updateTraitsIfNeeded()` before the existing fitting query. Installed public
SDK UIView.h declares these APIs from iOS17. This supplies an already-owned
measurement-context trait; it does not introduce a new platform-dependent layout
algorithm or make native views authoritative over parent constraints.

## Acceptance limits and verdict

The two reported defects and the larger-text clipping defect are corrected, with
failing-before/passing-after regressions and fresh real application input on
iOS26.4, iOS27 and Android. This bounded correction is reviewable. The requested
MenuItemButton state colors already worked; new tests, actual input and independent
native comparisons verify Android label/image styling and UIKit image styling
while retaining native title colors. No menu production behavior patch was needed.
No new older-iOS or physical-device execution is claimed. Existing native-menu
hardware-keyboard and other recorded limitations are unchanged; no overlap test
was repeated. N1 remains pending and unimplemented; Phase15 remains open.

`checks/source-final.json` verifies production/test snapshots used by the runs.
`checks/android-snapshot-comparison-final.json` records all22 Kotlin files matching
the concurrently extracted Android host snapshot. Unrelated whole-tree changes
are not covered by this validation. `artifact-manifest.json` and `SHA256SUMS`
identify retained evidence; generated oracle caches/build output, result bundles,
binaries and signing material are excluded from the proposed source/evidence set.
Historical failed/excluded captures remain clearly labelled; do not delete them
to make the record appear uniformly passing.

## Reproduction

See [commands](reproduce.md) and retained manifests. Before binaries were built
from exactly the saved two-file pre-task source snapshot; after binaries use the
current task sources, with matching hashes against the isolated SDK. The Android
host source comparison records all Kotlin files: the copied extraction/menu host
snapshot equals the current checkout at comparison time. This is an accounted
snapshot, not a claim that arbitrary later concurrent changes were tested.

No full Phase 15/menu acceptance or repository-wide commit readiness is claimed.
