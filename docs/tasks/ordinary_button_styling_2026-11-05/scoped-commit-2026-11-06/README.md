# Scoped experimental menu commits — 6 November 2026

Verdict: ready for the dependency-ordered **scoped experimental** commits below.
This is not full menu or Phase15 acceptance. No push is authorized.

## Dependency boundary and exact scope

Base HEAD: `f98b218b2deb5e50b9140cb88ce71763717ddd91`; existing branch retained.
The styling changes cannot compile independently of the uncommitted MenuAnchor
declarations/native descriptors. These prerequisites are explicit, separate commits:

1. Android host extraction: six private helper extractions with unchanged bodies;
   no menu dependencies. [Exact inventory](inventory-00.json). Its completed
   original-graph tests/build and DEX provenance are retained in
   [prerequisite validation](../../app_bar_native_menu_2026-11-03/implementation/extraction-validation-2026-11-05/README.md).
   Reused result:130 tests, offline APK,11,245 DEX instruction units/87 registers.
2. Experimental base menus: MenuAnchor/MenuController, AppBar/body icon and live
   avatar anchors, native submenus, capability3/recursive descriptor3, source/build
   registration, accepted fitting/tonal/background/contrast/positioning and R1/R2,
   availability17.4+ and retained avatar/search-group corrections.
   [Exact inventory](inventory-01.json). Compose Material3 1.5.0-beta02,
   compileSdk37, Kotlin/Compose2.4.0 are approved dependencies. Counter Android
   changes are limited to shared-source compilation and the host test encoder.
   Automatic overflow stays AppCompat; UIKit17.4+ uses direct native button menus.
3. Reviewed styling: MenuItemButton.style (descriptor/capability4), destructive
   intent (5), C1 ordinary-button foreground precedence and UIKit body icon tint,
   regressions/API classifications and compact native evidence.
   [Source/evidence inventory before adding this report](inventory-02.json).
   Updated Dart/native hosts ship together; no new dependency or presenter.

All three inventories record selected bytes, not whole dirty-file attribution.
The final report/checks are additional documentation only. Historical selected
evidence totals approximately134MB uncompressed across the sequence; the largest
individual selected capture is3.1MB. Raw build/result bundles, binaries, caches,
signing material, broad disposable outputs and large recordings are excluded.

## Exact staged-snapshot verification

A private index per step exported immutable candidate files. Behavioral validation
used final source tree `24bae4f31ca0bc0857af83e1eaf57f77162c6ec2`; later additions
are documentation/checks only. Final source hashes are compared before commit.
Isolated exports retain HEAD's unrelated symbol/analyzer/CLI sources rather than
copying the dirty checkout. The Android extraction is included explicitly.

| Fresh check | Result |
| --- | --- |
| Final widgets/button/menu suites |380 pass |
| Final capability/measurement/menu transport |27 pass |
| Measurement cache |6 pass |
| Generated-project packaging/source/dependency registration |6 pass |
| Base-menu intermediate export |208 widget/AppBar +27 transport pass |
| Pinned Flutter oracle |7 pass; includes the four reviewed icon-variant cases |
| Formatting |26 selected Dart files plus oracle source, zero changes |
| Focused analysis |No issues |
| UIKit native |96 pass on existing iOS26.4, including menu/style/role, fitting/subtree, search grouping and retained navigation controls |
| Android offline native + APK |140 tests pass, zero failures/errors; assembleDebug succeeds |
| Evidence |465 ordinary/style artifact hashes verified, one historical README revision documented; 36 menu-style capture hashes verified |
| Links/whitespace |Relative Markdown links pass; production/public-doc whitespace clean. Historical logs/diffs retain their original whitespace diagnostics |

[Fresh logs and summaries](checks/) preserve tool output. Android/iOS sources
are compared byte-for-byte with the index export in
[built-source verification](checks/built-source-verification.json). The only SDK
exception is the fixture's four JNI package substitutions. Generated app signing
remains disposable debug signing and is not committed.

Reproduction from a clean checkout: `dart pub get --offline`; from the widgets
package run the five suites named in dart-widgets.log; from FFI run configured
measurement, menu-active and body-subtree suites; from layout run configured cache;
from CLI run create_test.dart. [Exact native commands](reproduce.md) use existing
approved environments, never authorize new device creation or phone operations.

## Reused evidence and remaining acceptance gaps

Reuse the [accepted styling/role application and native-reference evidence](../destructive-action-2026-11-06/README.md)
and [ordinary-button matrix](../variants-2026-11-06/README.md). Those reports distinguish
test-first failures, driver/fixture failures, corrected application input and
inspected light/dark visuals. The six matched role comparison sheets were inspected;
no fresh UI capture is claimed by this commit validation. Independent native title
colors on UIKit remain native; arbitrary title foreground is a documented no-op.
The five eligible cross-page overlap sequences and accepted Android keyboard
comparisons were reused, **not repeated**. Previous compact manifests/history are
retained, including the original checksum of the subsequently revised parent
README in [provenance exceptions](checks/provenance-exceptions.json).

Remaining: fresh iOS27 execution for these styling/destructive additions; physical
accessibility/VoiceOver and hardware-keyboard verification for the additions;
previously recorded UIKit keyboard/focus-restoration limitations unless an exact
owner-confirmed case supplies evidence. Historical general manual observations
do not become fresh role/styling passes. No physical device operated in this run.
iOS16–17.3 menu execution is unverified and outside the accepted initial admission
(capability0); meaningful application alternatives remain required. Framework OS
floor is unchanged. N1 pending/unimplemented; F1 rejected; F2 unapproved. Phase15 open.

Existing abstractions inspected: MenuAnchor declaration/association/controller,
ordinary button configuration/measurement, existing native menu row parsers and
presenters, capability/descriptor transport, retained button/subtree owners.
Reason a new abstraction is necessary: none; this continuation packages reviewed
changes and documents limits. Dart owns intent/current callbacks; Natively owns
association/validation; UIKit/Android own drawing, placement and interaction.
Flutter API verified: complete retained MenuAnchor/menu row and ButtonStyle audits.
Flutter baseline:3.47.2/Dart3.13.2, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`. Intentional deviations remain documented
beside the API; destructive is explicitly a Natively extension.

Excluded: AGENTS, Counter Dart example/assets, sample application, Counter Xcode
project/RunnerTests, symbol catalogue/direction changes, analyzer cleanup, CLI
appbundle/ipa work, search/navigation planning including N1, progress and evidence
tooling migration, unrelated owner files. Only owned shared-document hunks are selected.
No physical operations, downloads, new devices, cross-chat messages or push.

A concurrent edit to the protected Counter Dart example was observed during
preparation. It was neither copied into the candidate nor modified/reverted by
this work. The eight selected files with differing live content retain only
concurrent symbol/analyzer/search-planning hunks; the filtered index is authoritative.

Final packaging audit recovered the reviewed four-case icon-variant oracle source
from outside the older parent artifact manifest. It is included explicitly, and
all seven pinned Flutter cases passed freshly. The parent SHA256SUMS is retained
unchanged: its README entry is the same documented historical revision exception.
An initial oracle invocation could not start because its working directory did
not yet exist; no test ran then. The isolated directory was created before the
successful offline run. No implementation or native source changed.
