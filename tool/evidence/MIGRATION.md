# Python tooling replacement — verified 2026-11-03

**Ready for a separate scoped tooling commit. No missing checking capability remains
identified.** All 40 entries are audited in [verification.md](verification.md), with
per-entry commands and recovered source hashes in [migration.json](migration.json).
Runnable commands/configuration are in [README.md](README.md).

This verdict concerns the ability to run checks with their required inputs. It does
not certify that every old temporary input survives, exact source parity for two
lost untracked scripts, or renewed application feature acceptance. This review made
no production framework change, staged nothing, committed nothing and did not push.
Subsequent local-commit packaging is recorded separately in
[commit-validation.md](commit-validation.md).
The concurrent AppBar/progress work and protected example/Xcode edits are separate.

Fresh verification includes both pinned Flutter generators (46 Flex / 35 Stack
candidates), independent geometry/error/provenance checks, archived keyboard and
Scaffold comparisons, six screenshot regions/seven contrast pairs, native XML/media
and failure-path regressions, actual iOS 26.4 UIKit tap/text/capture/collection, and
Android 17 / API 37 emulator input/recording/pull/console transport. Compact logs,
source hashes and inspected captures are in [verification/](verification/README.md).
Accepted oracle fixtures and historical feature captures remain unchanged.

Defects corrected: stale-output acceptance, auxiliary process timeout/cleanup result
handling, Android recorder process ownership and encoder failure propagation, cold
SDK version parsing/exact pins, original keyboard text output, recursive source
packaging, historical sampling recipe completeness, Release recipe input, continuous
fps sample selection, trace/missing-output validation, and encoded screenshot RGB
preservation. No expected value was replaced with current generated output.

Remaining historical replay blockers are precise: the two Scaffold temporary
manifests, the keyboard checkpoint's executed source root, and some external source
projects/movies are absent. Two untracked composition assembly sources were already
lost; retained recipes/media plus the composition commit's successful Swift
reproduction demonstrate the required capabilities without claiming exact source
parity. AppKit resampling is not byte-identical to Pillow; sample selection and
observable comparison purpose are preserved. Native API 24 screenrecord failed and
was correctly reported, rather than treated as a successful empty recording.

Physical tracing/collection branches were tested with fake native commands only;
no physical device was operated. Shared native paths were exercised on simulators
and emulators instead of rerunning every historical suite. VoiceOver, older-iOS,
absent Live Dev consumer and baseline bootstrap gaps remain in their feature reports.
Phase 15 remains open. See the detailed report for fresh versus reused evidence,
intentional tooling deviations, all 40 statuses and exact missing inputs.
