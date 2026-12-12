# Repository review and local commit preparation — 7 November 2026

Scope: review the actual working tree and initially empty index at
`ca5cc2a`, finish eligible existing work, and make logical local commits. No push,
cross-chat communication, simulator/emulator creation, physical-device operation
or application/signing change is authorized or performed by this review.

## Complete inventory and ownership

[`inventory.json`](inventory.json) records all **167** initially modified, deleted
or untracked files, their initial status, hash/size, logical group and disposition.
It includes eight deletions, each verified against its byte-identical `.dart.txt`
replacement using the original HEAD blob. These are intentional historical-source
migrations, not lost checks. Maintained Flutter oracles have independent package
contexts, locked dependencies and preserved original source/configuration copies.
The exact staged export also exposed four ignored, linked historical geometry
excerpts. They are listed separately in the inventory and included after verifying
their original `SHA256SUMS` identities; together they total 17,686 bytes.

| Group | Initial files | Disposition |
| --- | ---: | --- |
| Owner policy / sample ignore | 2 | Commit approved device/chat approval rules and sample exclusion. |
| CLI distribution | 12 | Commit App Bundle/IPA forwarding, tests, documentation and compact historical size reports/tool. |
| AppBar search planning | 5 | Commit planning/audit only; standalone SearchBar remains unapproved and unimplemented. |
| AppBar documentation | 2 | Correct subtitle wording and heading hierarchy; preserve accepted centerTitle semantics. |
| Analyzer/oracle repair | 64 | Commit 62; preserve the two already committed composition manifests after rejecting stale pending regressions. |
| Framework analyzer cleanup | 1 | Remove redundant assertions, use equivalent membership query, and add required braces; preserve publication rejection/control flow. |
| Progress hosted acceptance | 1, partial | Commit only the two task-owned tests plus opt-in guards. Leave the unrelated avatar-test blank line unstaged. |
| Android instruction-limit evidence | 64 | Commit compact records for the already committed handler extraction; no new native implementation. |
| Older-iOS menu evidence | 10 | Complete dependencies of the already committed negative probe record; no candidate integration. |
| Owner/application/artifact exclusions | 6 | Preserve unstaged, byte-for-byte. |

Additional review-owned files are this report, inventory, toolchain identity,
validation summary and document-audit result, plus the
[maintained progress setup](../native_circular_progress_2026-11-03/maintained-hosted-tests.md).
These do not add a framework abstraction or dependency. Generated dependencies,
build products, archives, APK/AAB/IPA files, heap dumps, signing material and
disposable outputs are excluded. The ignored `examples/sample/` application is
preserved locally, including its existing configuration; its binaries are not
release evidence committed by this review.

The two composition manifests retain committed provenance about the unavailable
original Python scripts, unknown exact source parity, composition commit and
historical artifact identities. The analyzer repair's supplementary provenance
records its observed uncommitted digests and the preserved committed digests.
No historical native capture or result log is rewritten as a fresh run.

## Fresh validation

The exact toolchain is recorded in [`sdk.json`](sdk.json): Flutter **3.47.2**,
Dart **3.13.2**, framework `d3b14c876900e553bc736ca19295fc09e3853e8e`, engine
`a804b261645ef8c13eb3d5c44a5c2fb0340c5539`. It was prepared outside the repository.
[`validation.json`](validation.json) records commands, results and scope.

- CLI: 104 passing tests, including all four build targets, unchanged argument
  forwarding, preparation, runtime environment, error status and early rejection.
- Widgets: 73 passing focused tests covering publication admission/replacement,
  progress and AppBar subtree retention. Readability and formatting checked.
- Pinned Flutter: three clean oracle analyses and seven passing tests (two
  progress, three avatar, two composition); wrong-SDK refusal verified separately.
- All seven archived Dart reproductions compile; eight source migrations preserve
  original bytes. Evidence tooling passes its 21 independent regression checks.
- Focused analysis of owned code/tools/oracles is clean. Wider `docs/tasks`
  analysis reports 20 diagnostics in unchanged later menu/button task material;
  those historical sources are outside this repair. No workspace-wide clean
  analysis claim is made.
- Hosted Swift syntax, existing test source registration and tracked progress
  fixture dependencies are checked. Both progress tests skip before waiting
  unless individually enabled in the XCTest process. Runtime execution was not
  performed by this review.
- Measurement tool checked with a synthetic ZIP and application directory:
  duplicate bytes, totals and symlink exclusion; arithmetic checked in five
  retained size reports. No fresh signed release build or new size claim.
- Android evidence: all 63 manifest entries checked for lengths and SHA-256;
  retained Ruby probes parse. Older-iOS record: 33 retained files, 28 local links
  and 27 text whitespace checks pass; reproduction shell parses.
- Complete pinned SearchBar constructor inventory rechecked against local public
  Flutter source: 31 entries, all classified by the planning audit. No API admitted.
- Current protected examples: 640 files other than the owned test file checked
  against initial fingerprints, including ignored sample source/configuration.
  An early check matched all 640. A subsequent check detected an external change
  to `icon_button.dart`; the other 639 still matched. Its initial and observed
  digests are recorded in
  [`concurrent-owner-changes.json`](concurrent-owner-changes.json). The latest
  owner contents are preserved without staging or overwriting them.
  The owned Swift file is checked by subtracting only the reviewed test insertion.
  The six explicit exclusions have separate initial fingerprints in the inventory.

The historical analyzer audit stops at the changed owner `icon_button.dart`
checkpoint hash. Its original owner hashes remain historical. The current scoped
audit verifies preserved evidence; current exclusion fingerprints are checked separately;
see [`document-audit.json`](document-audit.json). Repair checksums are refreshed
only for deliberately updated repair metadata/docs. Historic logs remain intact.
The document audit excludes mutable owner source; owner preservation is checked
separately so concurrent edits cannot be mistaken for an evidence regression.
Twenty-two original raw logs have captured trailing spaces/terminal line endings;
their exact original hashes are preserved. Source and documentation whitespace
checks exclude only those explicitly recorded historical logs.

The staged source was exported to a disposable directory. The first full CLI run
there exposed the existing source-distribution command's requirement for Git
metadata, rather than a source failure. After initializing the copy's Git context,
all 104 tests passed. The first staged documentation audit exposed the four ignored
excerpts above; after including them, the staged links and hashes pass. These
setup failures are not presented as passing initial runs.

## Reused evidence and acceptance limits

The existing progress native/device/VM captures, CLI sample archive/export/size
measurements, Android DEX/native/runtime observations and older-iOS native probe
results are reused, not rerun. The older-iOS candidate is negative evidence: P1
remains unresolved, including older-runtime and accessibility limits. Retaining
its missing files does not make its failed candidate commit-ready production.

Android's retained full before/after suites contain the same two recycling
failures; its focused handler checks and narrower runtime observation have their
own scopes. The supplied original warning and controlled remeasurement differ;
the task report preserves that distinction. No all-native-tests-green claim.

Progress acceptance remains bounded by the existing reports: VoiceOver/focus,
older-runtime coverage, Live Dev and broader motion/visual evidence are not
closed here. The hosted lifecycle test still requires real externally driven
reload/restart. N1 remains pending and unimplemented. Phase 15 remains open.

## Final exclusions and concurrent additions

After the eight reviewed commit groups, two new planning files appeared under
`docs/tasks/reusable_image_composition_2026-11-07/`: `api-audit.md` and
`proposal.md`. They were absent from the initial inventory and frozen staged
snapshot. They remain untouched and unstaged as concurrent work; the owner must
confirm when they are ready for a separate review/commit. Their proposed status
does not approve an architecture change or admit a public API.

Concurrent work then added the image proposal's oracle package and chat-example
task evidence. These additions remain excluded together while their work is
active.

`remaining-uncommitted.json` records all 17 nonignored files at closure, current
fingerprints and individual reasons. This is a checkpoint: concurrent work may
add later files. The index is empty after the review-record
amendment. The original six explicit exclusions and unrelated hosted-test blank
line remain local. The 640 protected non-owned example fingerprints were checked
again: 639 still match; the one previously observed external `icon_button.dart`
update is preserved exactly. No excluded file was deleted or overwritten.

## Required task report

Owning modules: CLI command orchestration; existing widget publication validation
(syntax/query cleanup only); native acceptance tests; documentation/evidence
tooling. No ABI, layout, reconciliation identity or ownership contract changes.

Existing abstractions inspected:
- BuildCommand, asset/link synchronization, RuntimeCache and managed build forwarding.
- Publication admission/rejection, existing bootstrap and same-slot replacement tests.
- RunnerTests target, NativeSequenceFrameObserver and tracked progress fixture.
- Existing isolated oracle packages, evidence command/SDK/audit helpers, archive
  conventions, packaging registration and native evidence manifests.

Reason a new abstraction is necessary:
- None in production framework code. Existing abstractions are reused; the
  isolated progress oracle and two task runners supply the missing execution
  contexts through existing evidence tooling.

Ownership analysis:
- Dart owns application configuration, widget identity and framework work marking.
- Natively owns existing admission validation, transport and lifecycle integration.
- Native platform owns native editing, presentation, gestures and animation.

Platform requirement being satisfied: preserve existing contracts while registering
bounded observers and recording the external setup they require.
Why existing ownership is insufficient: it is sufficient; no replay, queue, epoch,
new state machine or ownership transfer is introduced.

Flutter API verified: existing AppBar/progress contracts preserved; complete pinned
SearchBar planning inventory rechecked; no new public API admitted.
Flutter baseline: 3.47.2 / Dart 3.13.2, revisions above.
Intentional deviations: no new deviations; existing native subtitle no-op and
centerTitle mapping remain unchanged. Deferred/not-admitted SearchBar properties
remain planning classifications, not implementations.
