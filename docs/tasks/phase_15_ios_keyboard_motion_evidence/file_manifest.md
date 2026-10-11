# ADR-0036 investigation file manifest

Base: `4c1bd71a77f4fc4eaf2feadda4fd818e56b0150f`. All current investigation
changes remain **unstaged/uncommitted**. Pending Phase 15E is unchanged.

## Authored records

- [Proposed ADR-0036](../../adr/0036-ios-keyboard-following-geometry.md): observed
  show/hide sequence, native focus-commit blocker and scoped cleanup proposal.
- [Current investigation record](../phase_15_ios_keyboard_motion_investigation.md):
  exact checkpoints, timing evidence, owners, finite checks and approval boundary.
- [Spacing review](../phase_15_scaffold_bottom_spacing_keyboard_motion_review.md):
  appended checkpoint/investigation link; historical accepted evidence preserved.
- [Evidence index](README.md), this manifest, analyzer and validation/checksum
  records: reproducibility and scope. No supported-surface/API-fidelity status is
  changed by a blocked motion investigation.

## Disposable source map

The [patch](disposable-probe.patch.txt) changes only the separate probe archive:

- `native/ios/Sources/NativelyIos/NativelyIosHost.swift`: trace keyboard observers,
  environment delivery, mutation entry/return, action frames and scroll state.
- `native/ios/Sources/NativelyIos/NativelyPageNavigation.swift`: trace measured
  route callbacks/publication and existing handoff.
- `packages/natively/lib/src/bootstrap.dart`: trace native callback entry.
- `packages/natively_engine/lib/src/engine.dart`: trace materialisation/commit.
- `packages/natively_runtime/lib/src/runtime_adapter.dart`: trace existing idle
  guard/pending state and flush entry.
- `example/counter/ios/RunnerTests/RunnerTests.swift`: mounted public observer,
  shared clock and focused existing-scroll characterization.
- `tool/ios_navigation_control/ControlTests.swift`: genuine public-demo input
  and full-keyboard XCTest attachments.

No scheduling guard, ABI, native interaction, structural layout or production
public API is modified. Patch text is test evidence; it is not an accepted new
production implementation.

## Integrity and affected checks

[documentation-check.log](documentation-check.log) records relative-link/heading,
authored-whitespace, patch application/reproduction, timeline regeneration and
scope checks. [SHA256SUMS](SHA256SUMS) records authored/new evidence content.
Raw logs and patch text preserve original diagnostic/source whitespace.

Historical spacing checksums remain untouched. Their committed entries are
verified against the spacing checkpoint's blobs. Its pending 15E entry is checked
against the unchanged working-tree file. Updating Proposed ADR-0036 and appending
the review here intentionally change those live documents; the historical
snapshot is not regenerated to conceal that difference.

No completed iOS/Android, Phase 15A–15D or spacing acceptance was rerun. No new
keyboard production code, Stage 15E code, staging, further commit or push.
