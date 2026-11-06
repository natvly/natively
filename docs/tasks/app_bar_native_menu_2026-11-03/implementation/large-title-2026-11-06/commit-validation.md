# Scoped commit validation — 6 November 2026

This packaging check supplements the [reviewed implementation report](README.md).
Its historical statements about an empty index/no commit describe the earlier
implementation and acceptance runs. This continuation authorizes one local commit.
No application input or device operation was repeated for packaging.

## Exact scope and source identity

Parent: `82a0ae29d23b524fad5ad4983ba8868d89c9226d`, on
`phase/15-theme-adaptive-design`. The index was empty before selection.

The selected implementation is exactly the two Android production files and two
Counter Android regression-test files in the reviewed inventory. Their bytes match
the existing [manifest](manifest.json), including the source used by the reviewed
Android application evidence. No public API, descriptor, dependency, UIKit,
navigation or search code is included.

The other selected files are the task-owned report, compact captures, historical
failures, fixture/driver sources and provenance manifest. This packaging note is
an addition outside that historical manifest; none of its 97 recorded entries or
checksums was rewritten. APKs, build outputs, raw recordings, signing material and
disposable projects remain outside the commit.

## Fresh validation of the index export

The 98-file reviewed selection was exported from index tree
`29f489f622611e92ceabb981ee2872f7af7e3ddf` into
`/Users/binemmanuel/.codex/tmp/natively-large-title-commit-20261106/snapshot`.
This note is the only subsequent addition; production and test bytes did not change.
The isolated Android fixture links its shared native sources to that export, and
its test sources were copied from the export rather than the concurrent checkout.

| Fresh check | Result |
| --- | --- |
| Offline Android unit execution | 12 passed: 10 native menu tests and the two large-title/reparenting regressions; 0 failed, errored or skipped. |
| Dart menu tests | 55 passed. |
| Dart formatting | The focused menu test is formatted; 0 changes. No Dart source changes are staged. |
| Focused analysis | No issues in `app_bar_native_menu_test.dart`. |
| Historical manifest | All 97 entries match size and SHA-256 in the index export. |
| Documentation links | Local links in the reviewed report resolve; the packaging note's report/manifest links also resolve. |
| Owned production/test whitespace | Pass. Documentation and retained source copies also pass. |
| Captured evidence whitespace | Full `git diff --cached --check` reports 61 trailing-whitespace warnings across eight historical capture files. They are preserved intentionally, not source defects or hidden failures. Seven contain literal native/build/input logs; `evidence/correction.patch` contains space-prefixed unified-diff context lines. Historical bytes/checksums remain intact. |
| Scope/protected work | Reviewed allowlist only, plus this note. All 137 recorded protected/concurrent paths retain their bytes or pre-existing deleted state. |

Android compilation emitted existing deprecated-API/Gradle notices, without errors.
Fresh full logs and JUnit XML remain in the isolated packaging area; they are not
build artifacts added to the repository.

Reproduction commands used (with `C` pointing to the packaging area and `DART` to
the pinned Flutter Zero SDK's Dart executable):

```sh
cd "$C/application/android"
./gradlew --offline --no-daemon --console=plain :app:testDebugUnitTest \
  --tests com.natively.android.NativeMenuTest \
  --tests com.natively.android.NativelyAndroidHostTest.largeTitleMenuUsesAttachedChromeAndWindowHostInBothSlots \
  --tests com.natively.android.AppBarSubtreeTest.leadingCompositionRetainsTheReparentedNativeButton

cd "$C/snapshot/packages/natively_widgets"
"$DART" test test/app_bar_native_menu_test.dart --reporter expanded
"$DART" format --output=none --set-exit-if-changed test/app_bar_native_menu_test.dart
"$DART" analyze test/app_bar_native_menu_test.dart
```

The export used offline workspace dependency resolution. Android used the unchanged
isolated fixture configuration recorded in the implementation report. No dependency
or toolchain was downloaded, upgraded or substituted.

## Reused acceptance and remaining limits

The reviewed application sources are identical: reuse the completed Android
leading/actions, icon/live-avatar, expanded/collapsed/re-expanded, switching,
submenu, scroll, current-callback, disabled/stale-action and retained-identity
evidence. Reuse the unchanged iOS 26.4/27.0 large-title regression checks and the
earlier five eligible cross-page overlap sequences only for their recorded scope.
The historical failed/interrupted attempts remain labelled and excluded.

This is ready for a scoped experimental correction commit, not complete menu
acceptance. Fresh UIKit hardware-keyboard/physical-accessibility and iOS 16–17.3
execution are not established. Earlier VoiceOver evidence retains its original
scope; no fresh accessibility pass is claimed. N1 remains pending and
unimplemented, and Phase 15 remains open.

Counter Dart, the sample application, Xcode changes and unrelated concurrent work
are excluded. Only the specifically reviewed Counter Android test hunks are included.
No push is authorized or performed.
