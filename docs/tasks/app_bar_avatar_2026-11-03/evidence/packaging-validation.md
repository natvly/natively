# Scoped local commit validation

2026-11-03. Owner-authorized packaging of ADR-0045 and the reviewed sizing follow-up.
Feature status: **experimental**. Phase 15: **open**. No push or physical devices.

## Exact source snapshot

The initially staged tree `10220d1e16e4a69ca363ebbf6449e12b58519d7b`
was exported with `git checkout-index` to `/tmp/natively-adr45-commit-snapshot`.
It contains the HEAD versions of the two protected files, not their owner edits.
All 57 task source/fixture/test hashes in [source-manifest.json](source-manifest.json)
match both the index and this tested copy. Subsequent changes are documentation,
whitespace cleanup of retained log excerpts and these compact validation records.
No production source changed during packaging. Before commit, the final index is
compared with the exported snapshot and the same source manifest again.

Fresh tests run from that snapshot:

| Check | Result | Local complete log |
| --- | --- | --- |
| `packages/natively_widgets`: `dart test --reporter expanded` | 1110 pass | `/tmp/adr45-snapshot-widgets.log` |
| `packages/natively_ffi`: `dart test --reporter expanded` | 140 pass | `/tmp/adr45-snapshot-ffi.log` |
| `packages/natively`: `dart test test/ffi_measurement_service_test.dart --reporter expanded` | 6 pass | `/tmp/adr45-snapshot-service.log` |
| `packages/natively_cli`: `dart test test/create_test.dart test/link_sync_test.dart --reporter expanded` | 10 pass | `/tmp/adr45-snapshot-cli-retry.log` |
| Root: `dart test test/tool/ios_acceptance_selection_test.dart --reporter expanded` | 17 pass | `/tmp/adr45-snapshot-selection.log` |
| Task oracle: pinned `/tmp/avatar-flutter3472/bin/flutter test --reporter expanded` | 3 pass | `/tmp/adr45-snapshot-oracle.log` |
| SwiftPM iOS 27.0: six `AppBarSubtreeTests` | 6 pass | `/tmp/adr45-snapshot-ios.log` |
| SwiftPM iOS 27.0: status removal, empty semantics/clearing, malformed association graph, image replacement/failure/late removal | 4 pass | `/tmp/adr45-snapshot-ios-followup.log` |
| Android Robolectric API34: host / static measurement / subtree groups | 122 + 20 + 4 pass | `/tmp/adr45-snapshot-android-prepared.log` |
| `packages/natively`: `dart test test/bootstrap_test.dart --reporter expanded` | 102 pass / 2 known failures | `/tmp/adr45-snapshot-bootstrap.log` |

The CLI initially rejected the plain export because its existing source-distribution
inventory requires Git metadata. An isolated local index of the exported tracked
files was initialized; no validation-copy commit was created. The unchanged tests
then passed. Android's first run had 145 pass / 1 failure:
`NativelyAndroidHostTest.appBarNavigationSlotKeepsTrailingItemsAndRoutesNativeClicks`
expected OK, got INVALID_PROPERTY_TYPE, because the clean export had no generated
Material glyph font bundle. Invoking the existing `syncNativelyAssets` preparation
step (the normal build path) supplied the tracked package font and declared assets.
The same 146 tests then passed. Neither prerequisite required source/test changes.
No personal assets were copied into the validation snapshot.

## Reused evidence, kept separate from fresh checks

The [implementation report](../README.md), [validation ledger](validation.json),
[follow-up excerpts](sizing-followup-validation.txt) and [evidence index](README.md)
record final-source application input/geometry/visual inspection on iOS26.4 and
AndroidAPI24/36, actual native object retention/release across VM reload/restart,
TalkBack input, search/overflow, and independently constructed UIKit/MDC references.
Those application runs were not repeated during packaging. The prior full iOS
203-test run (existing clipboard permission-prompt test excluded), layout304 and
framework55 results retain their stated provenance. Fresh focused native checks
above supplement them. The pinned Flutter3.47.2/Dart3.13.2 oracle was rerun.

## Known failures and acceptance boundaries

Both bootstrap failures are named
`bootstrap retains the published projection when loading restarts before removal publishes on platform 1`
and the same name ending in `platform 2`. They expect StateError.reason
`Coupled removal changed retained native structure.` and receive
`Unopened replacement must refill the original ordinary slot only.`.
The same two errors were reproduced at unchanged HEAD `f759107` in the earlier
disposable baseline. [Precise baseline excerpts](bootstrap-baseline.txt) preserve
both current and HEAD outcomes; no assertion was weakened. The earlier whole
package run was132 pass /2 failures; this fresh bootstrap-file-only run is102 /2.

Open: full VoiceOver traversal/activation and actual iOS16–25 execution (no such
runtime installed). No executable Live Dev consumer exists, so no application-level
Dev validation is claimed. Production FFI and shared protocol evidence are separate.
UIKit's already-open More menu retains its snapshot until reopened; disabled or
removed actions cannot invoke stale callbacks. Android updates its open rows.
Circular avatar content does not change the surrounding native button shape.
Native input, background feedback and supported explicit styling/clearing remain;
composed foreground fading/tint is not synthesized. Custom expanded-title animation
and the broader AppBar composition scope remain outside this slice.

## Inventory and protected files

Existing source sets, SwiftPM discovery and existing Xcode registration suffice.
The CLI regression explicitly checks `NativelyIosHost+AppBarContent.swift` inclusion
in generated sources. The Xcode working diff contains only owner entry reordering;
none of it is staged. The protected example and Xcode working files retain exactly
the SHA-256 values in [source-manifest.json](source-manifest.json).

Excluded: heap dump, two personal image files, unrelated form example and the two
broader AppBar composition planning reports. The dedicated avatar fixture uses the
already tracked `assets/running 5.jpg`; no new binary fixture asset is necessary.
No temporary builds, oversized recordings or generated native asset bundles enter
the commit. [Artifact hashes](artifact-manifest.json) cover retained compact visuals,
geometry, excerpts and validation records; the hash manifests exclude themselves.
