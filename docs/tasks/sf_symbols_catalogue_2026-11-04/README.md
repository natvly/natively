# Public SF Symbols catalogue — 2026-11-04

The owner approved a catalogue-wide policy replacing the proposed checkmark-only
exception: public UIKit-usable symbols must not be excluded because Natively
cannot force their direction. The accepted change is in
[ADR-0038](../../adr/0038-adaptive-native-icons.md#accepted-amendment--complete-public-catalogue-and-uikit-direction-2026-11-04).
The surface remains experimental. **Phase 15 remains open.**
The later [scoped commit validation](commit-validation.md) separates fresh staged-snapshot checks from reused native evidence.

## Cause and correction

The old importer screened out aliases, localized forms, usage-conditioned names,
legacy-flippable names, forward/backward names and bases with `.rtl` companions.
That enforced the former uniform fixed-pair direction promise and yielded 6,171
constants. The exclusion was not evidence that UIKit could not render a name.
The original checkmark investigation established that the base and `.rtl` names
resolve natively but adapt differently by container; it did not justify a custom
mirror or a new renderer.

The existing importer now admits the identified public Apple release inventory
without these filters. It records alias identity, each name's own minimum OS and
usage conditions. The existing generator produces Dart constants, the shared
native availability table and the exclusion/reconciliation ledger. No generated
constant is hand-edited. `SFSymbol` and the native resolver retain their behavior;
comments now distinguish native-owned adaptation from the existing curated pair.
No ABI, renderer, fallback, custom drawing or native trait override is added.
The owning modules remain the existing catalogue tooling for inventory policy,
`natively_widgets` for public constants, and the iOS host's generated table for
native availability validation.

## Baseline and reconciliation

Public source: [Apple SF Symbols 27](https://developer.apple.com/sf-symbols/),
app **27.0 (140)**, from the
[public Apple download](https://devimages-cdn.apple.com/design/resources/download/SF-Symbols-27.dmg).
The downloaded disk image has SHA-256
`f8270edb890e66959382d8432c38469af35f0b1b4e6af96b4f8d5b845957d7a2`.
It was mounted read-only and expanded with `pkgutil --expand-full`, without
installing the app or copying artwork. App input and system annotation hashes are
in [the existing snapshot](../../../tool/icon_catalogues/sf_symbols.json).

| Inventory disposition | Count |
| --- | ---: |
| Public app release-inventory names | 9,524 |
| Admitted generated names | 9,524 |
| Public release names omitted | 0 |
| Previously admitted names/versions preserved | 6,171 |
| Newly admitted names | 3,353 |
| Admitted public aliases (overlaps inventory) | 998 |
| Explicit `.rtl` names (overlaps inventory) | 156 |
| Direct usage-conditioned names | 663 |
| Conditioned names including alias inheritance | 779 |
| Additional legacy-only alias candidates | 53 |
| Total distinct metadata candidates reconciled | 9,577 |

The app's `name_availability.plist` and `year_to_release` establish the release
inventory and each name's own introduction version. `name_aliases.strings` and
`legacy_aliases.strings` supply alias facts, not a blanket admission or exclusion.
The CoreGlyphs name/year map was independently compared with the public app and
matched all 9,524 names before its restriction annotations were used. System
metadata alone is not treated as proof of public API status.

The 53 [individual exclusions](../../../tool/icon_catalogues/SF_SYMBOL_EXCLUSIONS.md)
are legacy-only spellings absent from the public release inventory, with no
published iOS introduction. Their public-release provenance remains unresolved;
we do not call them private or assume they fail UIKit lookup. Assigning their
alias target's version would invent availability. Public aliases with release
facts are admitted even when their target has a different introduction version.
Completeness is established **for the identified public release inventory**, not
for every historical/internal spelling, future Apple release or device OS.

Technical availability and permission to use artwork are separate. Generated API
comments preserve the unmodified/only-for-the-specified-referent conditions with
Apple attribution, including through aliases. Apple's
[SF Symbols guidance](https://developer.apple.com/design/human-interface-guidelines/sf-symbols)
and app licence remain applicable (including app-icon/logo/trademark limits).
Admission grants no additional rights. Only names, availability and condition
facts are retained; UIKit provides the native images.

## Public direction and availability contract

- `arrowBackward` retains Dart selection of `arrow.left` / `arrow.right` using
  `Icon.textDirection ?? Directionality`, with existing per-icon override behavior.
- Every other name is sent unchanged. UIKit owns rendering, automatic localization
  and direction adaptation. Explicit `.rtl`, language/script and fixed forms
  retain native meaning; aliases retain the selected spelling.
- `SFSymbol.directional` continues to mean “has a Dart-selected fixed pair”.
  False does not assert that UIKit cannot adapt that symbol.
- Dart direction cannot uniformly force native-owned forms. Configured button
  images and bar-item images can follow native container traits. Standalone
  `Icon` uses a UILabel text attachment; the checkmark base followed initial
  app/window direction even when local label traits/semantics changed. This
  does not admit a new inline icon/TextSpan API.
- `introducedIn` is minimum OS metadata, not a runtime capability query. The
  existing resolver checks the actual version then UIKit lookup. Unavailable
  selections reject the measurement/mutation request, with the existing status
  and native diagnostic. A rejected batch retains committed UI atomically; this
  is an error, not a fallback to an unrelated or previous glyph. Applications
  choose an available symbol explicitly. No new fallback/capability API is added.

Native behavior is documented by Apple in
[Configuring and displaying symbol images](https://developer.apple.com/documentation/uikit/configuring-and-displaying-symbol-images-in-your-ui)
and [WWDC22: SF Symbols in UIKit](https://developer.apple.com/videos/play/wwdc2022/10107/).
The container-specific findings below are empirical evidence, scoped to their
recorded OS builds, not universal conclusions from symbol names or flip flags.

## Verification

The inventory tests independently reconcile the source-name union against
admission/exclusion, compare every generated name/version, protect the frozen
6,171-name identifier/version digest, verify aliases/conditions/directional and
localized names, exercise reserved/numeric/colliding identifiers, shuffle inputs
for deterministic generation, and round-trip importer facts. Re-importing the
actual Apple app produced a byte-identical snapshot and generated outputs.

Dart checks:

```sh
dart test test/tool/sf_symbols_availability_test.dart
(cd packages/natively_widgets && dart test test/adaptive_icon_test.dart test/icon_button_app_bar_test.dart)
dart run tool/generate_sf_symbols.dart --check
dart analyze tool/generate_sf_symbols.dart test/tool/sf_symbols_availability_test.dart \
  packages/natively_widgets/lib/src/icon.dart \
  packages/natively_widgets/test/adaptive_icon_test.dart \
  docs/tasks/sf_symbols_catalogue_2026-11-04/example.dart \
  docs/tasks/sf_symbols_catalogue_2026-11-04/verify_probe.dart
```

Results: **8 catalogue tests, 233 adaptive-icon/AppBar tests pass; targeted
analysis reports no issues.** The tests, analysis and generator check were rerun
on 6 November after the simulator wait; compact [catalogue](evidence/catalogue-tests.log.txt)
and [widget](evidence/widget-tests.log.txt) logs preserve the fresh test results.
An initial widget invocation from the repository
root could not locate its package-relative fixture; rerunning from the owning
package passed. No unrelated test expectation was changed.

### Native evidence

The disposable [probe](NativeProbe.swift) compiles the actual production iOS host
sources and applies ordinary mutation batches. It creates standalone icon labels
(the actual text-attachment path), configured IconButtons, and AppBarIconButtons
associated with an existing native page/AppBar owner. For visible side-by-side
comparisons, the resulting bar items are placed in small ordinary UINavigationBars;
this isolates image behavior rather than claiming full navigation interaction
coverage. The independent reference uses direct public UIKit construction.

Catalogue sweeps use the production resolver and independent direct UIKit lookup,
classifying failures by recorded minimum OS before comparing successful native
image geometry. Representative comparisons exercise native-owned base/explicit
RTL, native backward/fixed names, Arabic-localized numeric names, a public alias
and a usage-conditioned iCloud identity. The iCloud row names Apple's iCloud
service. Retained updates assert native label/button/item identity.

The first direction pass changes only production wire direction and equivalent
reference semantics. A second, explicitly experimental pass applies native trait
controls to both sides. These controls are probe-only, never production behavior.
Ink comparisons and screenshots cover those classes, not every symbol's artwork.
Each comparison extracts dark foreground ink, crops its bounding box and compares
a 64×64 binary mask. The declared threshold is less than 3% differing pixels;
independent opposite-arrow controls must differ by more than 10%. This removes
NativelyLabel's existing top alignment and native control padding/glass from
direction analysis; it does not test pixel-identical control fitting or color.
Empty captures fail. This image analysis exists only in the disposable probe.

**Fresh runs completed 6 November 2026**, after the owner released the simulator
window. Only the two existing approved, already booted devices were used:

| Runtime / app language | Natively resolved | Direct UIKit resolved | Rejected by minimum OS | Unexpected failures | Representative comparisons |
| --- | ---: | ---: | ---: | ---: | ---: |
| iOS 26.4 (23E244), English / LTR | 9,184 | 9,184 | 340 | 0 | 192 passed |
| iOS 26.4 (23E244), Arabic / RTL | 9,184 | 9,184 | 340 | 0 | 192 passed |
| iOS 27.0 (24A434), English / LTR | 9,524 | 9,524 | 0 | 0 | 192 passed |
| iOS 27.0 (24A434), Arabic / RTL | 9,524 | 9,524 | 0 | 0 | 192 passed |

The 340 entries rejected on iOS 26.4 are the entries introduced in iOS 27.0;
direct UIKit lookup also returned nil for them. Thus baseline completeness is
independent of what the older runtime supplies. Window traits recorded LTR (`0`)
and RTL (`1`) for the respective language launches. All **768 comparisons** had
zero differing normalized ink pixels, with nonempty captures and the independent
opposite-arrow negative controls passing. Native label/button/item identity was
retained through all eight direction updates in each launch. This proves the
sampled image/direction behavior, not every glyph's appearance or control geometry.

All four final screenshots were visually inspected. In each row the six columns
are Natively/direct attachment, Natively/direct configured button, then
Natively/direct bar image. The final screenshot uses local native RTL trait
controls. English-launch checkmark/chevron attachments retain the LTR form while
buttons and bars show the RTL form; Arabic-launch attachments also show RTL.
Explicit `.rtl` and fixed arrows retain their native meaning. The attachment's
existing top alignment differs from plain UILabel centering and is deliberately
outside this direction comparison. The public alias also exhibits native Arabic
question-mark localization. No Natively rendering or trait workaround was added.

- iOS 26.4: [LTR screenshot](evidence/ios26.4-ltr.png),
  [RTL screenshot](evidence/ios26.4-rtl.png),
  [LTR records](evidence/ios26.4-ltr.json), [RTL records](evidence/ios26.4-rtl.json).
- iOS 27.0: [LTR screenshot](evidence/ios27.0-ltr.png),
  [RTL screenshot](evidence/ios27.0-rtl.png),
  [LTR records](evidence/ios27.0-ltr.json), [RTL records](evidence/ios27.0-rtl.json).
- [Compiled source snapshot hashes](evidence/source-manifest.sha256) and
  [probe binary hash](evidence/probe-binary.sha256). The same compiled binary
  was used for all four runs; the app bundle itself is not retained in the repo.
- [Evidence file hashes](evidence/artifacts.sha256) cover the retained reports,
  screenshots and test logs.

Earlier fixture iterations are not accepted visual evidence: they exposed
top-alignment assumptions and dual bar-item ownership in the test setup. The
corrected fixture was initially backgrounded by concurrent menu validation;
operations stopped at the owner's wait request and resumed only on “Continue”.
The four final runs above completed without interference. They compile a source
snapshot of the shared working tree, including existing concurrent native work,
rather than a clean committed checkout.

Reused evidence (unchanged provenance):

- [Checkmark-bubble investigation](../checkmark_bubble_2026-11-04/README.md):
  **112 label/button comparisons** across iOS 26.4/27.0, native English/Arabic
  launches, base/filled base/explicit RTL/filled explicit RTL. Its four screenshots
  include bar images (visual evidence, not counted pixel assertions). It establishes
  the tail change preserving checkmark handedness, fixed explicit RTL forms and
  the label/button distinction; `flipsForRightToLeftLayoutDirection == false`
  alone did not predict adaptation.
- [Prior fixed-arrow acceptance](../stage_3_appbar_evidence/directional_symbols_2026-10-23/README.md):
  **48 comparisons** in the real leaf, configured button and managed AppBar
  action with native LTR/RTL windows, ambient directions and explicit overrides.
  This remains evidence for the retained curated pair, not for all new symbols.

No runtime for supported iOS releases before iOS 26 was available for this work.
Their availability dates and
pure boundary validation are metadata/logic evidence only. iOS 27.1 was not an
approved runtime for this task. No older-runtime visual acceptance, physical-device
coverage or universal glyph-appearance equivalence is claimed. Existing native
compilation emits SDK sysroot and deprecated UIKit property warnings; runtime
reports record the OS actually used.

### Reproduce on existing approved simulators

Requires Dart and Xcode tools on PATH. The runner permits only these two recorded
UUIDs and requires the selected device already be booted; it never creates,
clones or boots devices. It uses a separate disposable application and no Xcode
project. Build artifacts stay outside the repository.

```sh
docs/tasks/sf_symbols_catalogue_2026-11-04/run_probe.sh \
  21D1D23A-4F67-45D6-8002-4522F9BC3403 en /tmp/sf-26-en
docs/tasks/sf_symbols_catalogue_2026-11-04/run_probe.sh \
  21D1D23A-4F67-45D6-8002-4522F9BC3403 ar /tmp/sf-26-ar /tmp/sf-26-en/Probe.app
docs/tasks/sf_symbols_catalogue_2026-11-04/run_probe.sh \
  394B2939-328F-412D-9199-74C45E9164E6 en /tmp/sf-27-en /tmp/sf-26-en/Probe.app
docs/tasks/sf_symbols_catalogue_2026-11-04/run_probe.sh \
  394B2939-328F-412D-9199-74C45E9164E6 ar /tmp/sf-27-ar /tmp/sf-26-en/Probe.app
dart run docs/tasks/sf_symbols_catalogue_2026-11-04/verify_probe.dart \
  docs/tasks/sf_symbols_catalogue_2026-11-04/evidence/*.json
```

The optional fourth argument reuses the exact compiled probe app for additional
language/runtime launches. Recompile when any source changes. The source manifest
records a temporary snapshot of the actual shared working-tree sources, including
pre-existing concurrent native work; it is not evidence from a clean committed
checkout. Snapshotting keeps unrelated edits during compilation from changing
the build inputs.

## Runnable Natively example

[example.dart](example.dart) uses the verified public API in a standalone leaf,
IconButton and AppBar action. It toggles Dart direction and selection between the
base and explicit `.rtl` resource while retaining the same controls. The example
requires **iOS 17+** because the explicit RTL variant was introduced in 17.0;
the base and filled base were introduced in 15.0. Android uses the independently
selected Material check icon. The example is analyzed against the current API.

To run without changing Counter, generate a disposable application and replace
only its generated main file. From the repository root (choose a fresh path):

```sh
repo="$PWD"
dart run packages/natively_cli/bin/natively.dart create sf_symbols_example \
  --output /tmp --org dev.natively
cp "$repo/docs/tasks/sf_symbols_catalogue_2026-11-04/example.dart" \
  /tmp/sf_symbols_example/lib/main.dart
cd /tmp/sf_symbols_example
dart run "$repo/packages/natively_cli/bin/natively.dart" pub get
dart run "$repo/packages/natively_cli/bin/natively.dart" run \
  -d 21D1D23A-4F67-45D6-8002-4522F9BC3403
```

Changing Dart direction intentionally does not promise a different native-owned
image. Run under the device's native LTR/RTL environment to observe UIKit's own
adaptation; select `.rtl` explicitly when that is the intended native resource.
See the [catalogue API guide](../../../tool/icon_catalogues/README.md) for usage
conditions, availability and reproducible imports.

## Ownership and scope audit

Existing abstractions inspected:
- `SFSymbol`, `Icon.resolveResource`, `Directionality`, existing icon/button/AppBar
  projection and system-symbol measurement records.
- Existing Apple snapshot/importer/generator and generated exclusion/native tables.
- `NativelyTextStyleResolver.systemSymbol`, UILabel attachment, configured button
  factory and native AppBar item projection, plus their existing regressions.

Reason a new abstraction is necessary:
- None. The same catalogue, immutable symbol model and native rendering paths
  serve the expanded inventory. Disposable probes are evidence only.

Ownership analysis:
- Dart owns: developer selection, explicit platform pairing, the existing curated
  fixed-pair selection, declarative configuration and structural layout.
- Natively owns: catalogue/provenance, deterministic identifiers, availability
  validation, transport and projection through existing native paths.
- Native platform owns: SF Symbol artwork, lookup, native metrics, localization
  and container-dependent automatic direction adaptation.

Platform requirement being satisfied:
- Public UIKit symbols remain accessible without forcing unsupported uniform
  per-icon native direction or reproducing the platform's renderer.

Why existing ownership is insufficient:
- The former admission promise required fixed variants for every directional
  symbol. The owner approved replacing that gate with native direction ownership;
  no additional synchronization or rendering mechanism is necessary.

Flutter API verified:
- Reused ADR-0038/API_FIDELITY's complete pinned 14-entry Icon and IconData audit.
  No Flutter-like constructor/property changed; existing admitted, deferred and
  not-admitted classifications remain. `SFSymbols` is a Natively-only extension.

Flutter baseline:
- Flutter 3.47.2 / Dart 3.13.2, revision
  `d3b14c876900e553bc736ca19295fc09e3853e8e`.

Intentional deviations:
- Existing explicit adaptive pairing, iOS SF-only native rendering and natural
  native symbol sizing remain. Owner-approved addition: native-owned direction
  for catalogue names without an existing curated pair, rather than uniform
  Flutter-style per-icon directional forcing. No Flutter rendering match claimed.

Deferred / remaining gaps:
- Older-runtime visual acceptance; future catalogue baselines; public-release and
  availability evidence for the 53 legacy-only spellings; broader symbol appearance
  sampling and device-specific presentation. No automatic fallback is approved.

Not admitted:
- Private/unestablished symbol names outside the identified public release
  inventory, custom icon artwork/rendering, synthetic mirroring and a new inline
  symbol span API. Public usage-conditioned names are admitted subject to conditions.

At the implementation checkpoint, Counter, Xcode project/test files, concurrent
menu implementation and unrelated edits were not changed. No cross-chat messages,
device creation/booting, physical devices, Python, staging, commits or pushes were
used at that checkpoint. The owner subsequently authorized one scoped local
commit; its source-only validation and preserved evidence are recorded in the
[commit follow-up](commit-validation.md).
