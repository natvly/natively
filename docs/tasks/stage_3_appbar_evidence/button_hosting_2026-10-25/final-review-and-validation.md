# Final packaging review and validation — 2026-10-26

This checkpoint packages the completed button-hosting and styling corrections,
their capability/wire support, tests, documentation and compact evidence. Earlier
probe failures and acceptance limits remain in this folder; this checkpoint does
not turn those observations into universal visual acceptance.

## Scope and isolation

The existing seven constructors remain the validation inventory, not a permanent
hosting whitelist. The shared configuration, construction, fitting and event paths
serve both AppBar slots. UIKit owns placement and group overflow; Android uses
native IF_ROOM overflow. Menu representations retain current labels, enabled state
and primary callbacks, but do not preserve custom visual composition/backgrounds
or secondary interactions. Leading and automatic navigation retain their separate
contracts. Explicit iOS configuration, system prominence and native toolbar-context
foreground/press behavior are covered by the linked implementation checkpoints.

The proposed index was exported without a Git worktree or `.git` directory to
validate independently of excluded working changes. Its source/evidence tree
before this documentation-only checkpoint was
`f8ab9f8a060c43846c4a83dadc88f70e7614614d`.
The owner's `examples/counter/lib/icon_button.dart` was excluded and preserved
byte-for-byte. No physical device was operated. No new production fix was needed
during packaging; stale status wording and evidence whitespace were corrected.

The separate status-bar layout correction is already committed and pushed as
`4573b7eb74ba5c0300c01bec78403c866534e51c`; it is not duplicated in the hosting
commit. Its [report](status-return-layout-boundary.md) records **owner testing on
the physical iPhone in profile mode: scroll-to-top worked correctly**. This is
owner verification, not an instrumented release-performance measurement.

## Fresh checks on the exported proposed tree

| Check | Actual result |
| --- | --- |
| `dart test`, natively_widgets | 999 passed |
| `dart test`, natively | 110 passed |
| `dart test`, natively_ffi | 110 passed |
| `dart test`, natively_layout | 293 passed |
| `dart test test/tool` | 34 passed |
| `dart test test/architecture/module_boundaries_test.dart` | 17 passed |
| Analysis of changed Dart packages and hosting acceptance fixture | No errors or warnings; six informational deprecated-alias notices from compatibility exports/tests |
| Full NativelyIos scheme, iOS 27.0 simulator | 158 executed, 1 skipped, 0 failures |
| Full NativelyIos scheme, iOS 26.4 simulator | 158 executed, 1 skipped, 0 failures |
| Android `:app:testDebugUnitTest` | 235 passed after normal asset synchronization |
| Staged whitespace check | Passed |

The initial exported Android run had 234 passes and one failure:
`appBarNavigationSlotKeepsTrailingItemsAndRoutesNativeClicks` rejected its Material
glyph because the ignored, generated native asset bundle was absent. Running the
existing `syncNativelyAssets` implementation in the exported example generated
the bundle from staged/committed inputs; the full rerun passed without source
changes. Generated assets, build output and local properties are not committed.

Local-only fresh logs/results are `/tmp/natively-final-*.log` and
`/tmp/natively-final-ios27.xcresult` / `natively-final-ios264.xcresult`. They are
not Git artifacts and may expire. Existing retained native-input and visual
evidence is reused because packaging did not change production behavior:
[implementation](implementation.md), [shared styling](shared-styling-followup.md),
[two-button follow-up](two-button-followup.md),
[native toolbar context](toolbar-context-followup.md), and
[variant follow-up](icon-variants-scroll-return-followup.md).

## Ownership, API audit and remaining limits

Existing abstractions inspected: shared button configuration/content projection,
native factories/fitting, hosted item identity/event routing, group/menu
projection, measurement transport/capability negotiation and existing acceptance
drivers. No additional production abstraction was introduced during review.

- Dart owns composition, explicit constraints, identity and current callbacks.
- Natively owns validated translation, native configuration and menu metadata.
- UIKit/Android own placement, interaction and native overflow presentation.
- The approved hosting capability and fitting extend those existing boundaries;
  no aggregate capacity allocator or scrolling-ownership change is added.

Flutter API verified: reuse the complete existing button/AppBar audit against
the pinned Flutter 3.47.2 baseline in API_FIDELITY and ADR-0038. Native hosting,
iOS-specific styles and menu appearance are the documented intentional mappings;
this checkpoint admits no new API.

Owner final visual acceptance, broad accessibility acceptance, arbitrary crowded
label-ink/hit-region coverage, and all changes while an overflow menu is already
open remain bounded by the existing reports. The historical failed input attempts
remain recorded alongside their repeats. No repository-wide green claim is made:
the root full integration suite requiring a native library was not run, and the
previous review's unrelated mutation-golden findings were not repaired here.
Phase 15 remains open.
