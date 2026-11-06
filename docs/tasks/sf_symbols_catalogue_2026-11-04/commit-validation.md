# Scoped local commit validation — 6 November 2026

This follow-up packages the reviewed catalogue amendment. It changes no renderer,
availability policy, menu behavior or navigation. The parent revision is
`832d5dba3f9a4d787f16850f6e18004d089d1444`. Validation runs from an export of the
Git index, with offline workspace dependency resolution inside that export.
Shared documents and tests are selected by reviewed hunks; the concurrent
SearchBar audit and MenuAnchor heading change remain outside the index.

The current report and included normative documents now say **supported iOS
releases before iOS 26**, avoiding an implied uninterrupted sequence of releases.
The original checkmark investigation/proposal and raw native evidence retain
their historical wording and bytes.

## Fresh checks for this commit

- All **8 catalogue tests** and **233 adaptive-icon / IconButton / AppBar tests**
  pass from their owning directories in the exported snapshot.
- Focused analysis passes for the generator, catalogue test, symbol model,
  adaptive-icon test, runnable example and native-record verifier. Dart formatting
  checks these six files without changes; Ruby and shell syntax checks pass.
- Generator `--check` passes. Running the real generator preserves the snapshot,
  Dart catalogue, native table and exclusion ledger byte for byte. Recorded-fact
  importer round trips and shuffled-input determinism are covered by the tests.
- An independent comparison with the parent generated file confirms all **6,171**
  existing declarations retain their identifiers and full constructor arguments:
  resource names, introduction versions and existing fixed direction behavior.
- The public inventory reconciles to **9,524 admitted names**, with **53** additional
  legacy-only candidates individually explained in the exclusion ledger. Alias,
  localization, naming collision, usage-condition and version cases pass.
- Local documentation destinations/heading fragments resolve in the included
  normative documents, catalogue guides and both task reports. Whitespace and
  evidence checksum checks pass. All 17 reviewed native source/configuration
  hashes match the exported snapshot.
- The saved 768-comparison and 112-comparison JSON records pass their verifiers.
  This is a fresh integrity/assertion check of **reused** observations.

[Compact results](commit-validation/results.log.txt) and
[retained content hashes](commit-validation/contents.sha256) identify the checked
inputs and evidence. The hash list excludes itself. The existing
[evidence manifest](evidence/artifacts.sha256) remains unchanged.

Validation SDK: **Dart 3.13.5 stable, macos_arm64** (29 September 2026), with the
export's locked dependencies resolved offline. This is distinct from the public
API audit's pinned Flutter **3.47.2 / Dart 3.13.2**, revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`; no fresh Flutter oracle is claimed.
The currently selected Xcode is **27.1 (27A9275)**, Simulator SDK **27.1**; it is
not used for a native build or device run in this commit step.

## Reused native evidence and provenance

The [reviewed report](README.md#native-evidence), four JSON reports/screenshots,
source manifest and binary digest retain the completed 6 November runs:

- iOS **26.4 (23E244)**, English/LTR and Arabic/RTL: 9,184 resolved, 340 rejected
  by their newer minimum OS, zero unexpected failures in each launch.
- iOS **27.0 (24A434)**, English/LTR and Arabic/RTL: all 9,524 resolved, zero
  unexpected failures in each launch.
- **768 representative comparisons** across the actual Natively attachment,
  configured-button and bar-image paths against direct UIKit, including retained
  direction updates. Source hashes match the packaged implementation. Bar-image
  comparison reparents the actual produced items into small native reference
  bars; it is not a full navigation-interaction acceptance claim.
- The original **112 checkmark-bubble comparisons** and **48 fixed-arrow
  comparisons** retain their linked provenance and scope. Historical evidence
  is not relabeled as a new native run.

Read-only inspection of the retained, hash-matching probe executable reports
`LC_BUILD_VERSION`: platform `IOSSIMULATOR`, minimum **17.0**, embedded SDK
**27.0**, linker **27037.1**. That SDK record belongs to the reused binary, rather
than today's selected 27.1 SDK. The original build log includes a macOS 27.0
sysroot/target warning and deprecated UIKit property warnings. The original
compiler version was not separately recorded; runtime OS builds and compiled
source/binary hashes are retained. The binary, app bundle, downloaded Apple
package, extracted app and build outputs are excluded from this commit.

No simulator or physical-device checks are rerun for packaging. No device is
created, booted, installed to or otherwise operated in this step.

## Reproduce the source checks

From the exported repository root, with Dart and Ruby available:

```sh
# Obtain this file from the parent repository before exporting the index:
git show 832d5dba3f9a4d787f16850f6e18004d089d1444:packages/natively_widgets/lib/src/sf_symbols.g.dart > /tmp/sf-previous.dart
# In the exported snapshot:
dart pub get --offline
dart test test/tool/sf_symbols_availability_test.dart
(cd packages/natively_widgets && dart test test/adaptive_icon_test.dart test/icon_button_app_bar_test.dart)
dart run tool/generate_sf_symbols.dart --check
dart run tool/generate_sf_symbols.dart
ruby docs/tasks/sf_symbols_catalogue_2026-11-04/verify_snapshot.rb /tmp/sf-previous.dart
(cd docs/tasks/sf_symbols_catalogue_2026-11-04/evidence && shasum -a 256 -c artifacts.sha256)
shasum -a 256 -c docs/tasks/sf_symbols_catalogue_2026-11-04/commit-validation/contents.sha256
dart run docs/tasks/sf_symbols_catalogue_2026-11-04/verify_probe.dart docs/tasks/sf_symbols_catalogue_2026-11-04/evidence/*.json
dart run docs/tasks/checkmark_bubble_2026-11-04/verify_probe.dart docs/tasks/checkmark_bubble_2026-11-04/evidence/*.json
```

The [main report](README.md#verification) records focused analysis commands and
the [public guide](../../../tool/icon_catalogues/README.md) records deliberate
Apple re-import. Actual Apple-app re-import was verified in the reviewed work;
this packaging step reuses that result and freshly checks the recorded facts.

## Remaining limitations and preserved work

Completeness applies to the identified Apple **SF Symbols 27.0 (140) public
release inventory**, not every historical spelling, future release or device.
Rendering on supported iOS releases before iOS 26 remains unverified. The 53
legacy spellings still lack public release/availability evidence. Representative
comparisons do not establish universal appearance or geometry equivalence; native
container differences remain documented. No new runtime fallback is introduced.
The surface remains experimental and **Phase 15 remains open**.

Counter and the sample app, Xcode changes, concurrent menu/SearchBar work,
CLI/tooling changes and unrelated reports/evidence remain uncommitted. Their
file bytes are checked against the pre-packaging snapshot. No cross-chat messages,
Python or push is used. Existing abstractions, ownership and the complete pinned
Icon/IconData audit are recorded in the [scope audit](README.md#ownership-and-scope-audit);
this packaging step adds no production abstraction or public API.
