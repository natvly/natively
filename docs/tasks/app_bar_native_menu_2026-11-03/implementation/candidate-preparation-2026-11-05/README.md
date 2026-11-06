# Isolated experimental menu candidate — 2026-11-05

The final menu candidate is prepared and has passed the focused checks below. The two-change sequence is **not yet fully commit-ready**: the extraction-only prerequisite cannot complete its original dependency graph offline. Three existing older Android artifacts are absent from the local cache. This is an environment prerequisite, not a demonstrated source defect. No production source was changed during preparation, and nothing was staged or committed.

Base: `f98b218b2deb5e50b9140cb88ce71763717ddd91`, branch `phase/15-theme-adaptive-design`. The real checkout and real index are preserved; the before/after content comparison is in the external bundle. All source selection, builds and generated applications are external to the checkout.

## Proposed sequence and exact scope

1. `00-android-extraction.patch`: one file, `native/android/src/main/kotlin/com/natively/android/NativelyAndroidHost.kt`. Six existing statement bodies move into private methods on the same host: `validatePublicationAdmission`, `prepareDetachedControls`, `applyCommittedCommands`, `applyPreparedItemControls`, `applyPreparedAppBars`, and `associateSearchControls`. Their body hashes and line counts are in [prerequisite-inventory.json](prerequisite-inventory.json). Menu-only arguments are excluded. Command order, error returns and publication/measurement ownership remain with the existing host. No dependency, ABI, coordinator or native view type is added. Local history contains no extraction commit; historical investigation is not evidence of owner approval. This task authorizes preparation of this separate prerequisite, not a commit.
2. `01-menu-source.patch`: 62 source/test/contract files, 229 hunks on top of the prerequisite. [menu-hunk-inventory.json](menu-hunk-inventory.json) gives every path, before/after SHA-256 and hunk header. This includes the approved availability boundary, menu declarations/controllers, native presentation/measurement/event paths, tests, public documentation and narrowly required Counter Android configuration. The evidence overlay is separately packaged; it must accompany this patch. The final candidate manifest identifies the complete tree and all additions; no mutable working-tree files are required for reconstruction.

The same Android host file participates in both changes; the second patch contains only the menu delta against the extracted prerequisite. Existing extraction statement bodies were compared byte-for-byte with HEAD, rather than treating the mixed checkout as an extraction-only baseline. Fresh DEX measurements are 11,245 instruction units / 87 registers for the extracted host under matched menu dependencies, and 12,202 / 88 for the final menu host. The former 25,466 / 136 baseline is reused historical evidence, not a newly measured binary.

Counter Android changes are limited to `android/app/build.gradle.kts`, `android/settings.gradle.kts` and its native host test batch encoder. They supply compile SDK 37, Compose compiler configuration, official Material3 `1.5.0-beta02` and the required host dependencies. Generated-project registration is verified through the existing template/source-copy owners and create tests; no replacement generator is introduced. [exclusions.md](exclusions.md) identifies protected and concurrent work left out, including ongoing MenuItemButton styling, symbols, analyzer cleanup, Xcode and personal assets.

## 217 versus 208: demonstrated cause

The retained `availability-2026-11-05/evidence/dart-final.log` was produced by a **four-file** invocation, recovered from this chat's original local tool-call record at `2026-11-05T11:26:09.700Z`. Its historical reproduction document listed only the first two files. It was a command-documentation omission, not lost tests or changed test behavior.

| Suite | Fresh actual tests |
| --- | ---: |
| app_bar_native_menu_test.dart | 45 |
| icon_button_app_bar_test.dart | 163 |
| button_state_test.dart | 3 |
| navigation_transaction_commit_test.dart | 6 |
| Total | 217 |

The first pair is exactly 208. The other two suites supply nine. [test-count-reconciliation.json](test-count-reconciliation.json) preserves the original command/log hash, all nine names and candidate test source hashes. The retained historical log and commands document remain byte-identical to their manifest; this report supplies the correction without rewriting history. No coverage restoration was necessary. Hidden test-runner loading events are excluded from every count.

## Fresh checks against the isolated candidate

Fresh build/test toolchain: Dart 3.13.5 stable (macOS arm64), Xcode 27.1 (27A9275). The pinned compatibility baseline remains independently audited; no fresh pinned Flutter oracle is claimed.

| Check | Result and boundary |
| --- | --- |
| Dart formatter | 24 selected Dart files, zero changes. |
| Scoped Dart analysis | Zero errors or new warnings. Three warnings are unchanged from HEAD; 11 info diagnostics remain, including one new curly-braces lint in the menu wire encoder. This is not an analysis-clean claim. HEAD comparison: 18 total diagnostics, candidate: 14. |
| Dart widget/controller suites | 217 pass, exact four-file command above. |
| FFI descriptor/measurement suites | 27 pass. |
| Configured measurement cache | 6 pass. |
| CLI create/registration | 6 pass. The first fixture run had its empty temporary Git directory at the wrong root; final run corrected fixture placement without changing source. |
| Android final native tests | 137 pass: host 122, menu 7, AppBar subtree 4, icon metrics 4. |
| Android generated app | Normal CLI APK debug build passes with offline Gradle. First native test run failed because the disposable app had not yet synchronized font assets; normal CLI asset preparation fixed the fixture and all 137 then passed. Both outcomes are retained. |
| UIKit source and test compilation | Generic simulator `build-for-testing` passes, arm64 and x86_64. No device was booted or tests executed on a device during this preparation. Compiler deprecation warnings remain. |
| Generated iOS app | Normal CLI simulator debug build passes after reusing cached generated Flutter plugin/package files in the disposable app. Fresh scaffolding initially lacked those files; the same missing-package failure reproduced on the pristine prerequisite/HEAD-generated project. This is a pre-existing bootstrap prerequisite, not an unassisted fresh-project success. |
| Extraction-only original graph | BLOCKED offline by three uncached artifacts listed below. No dependency was downloaded. |
| Extraction-only matched graph (supplemental) | 130 host/subtree/metrics tests and APK build pass using unchanged prerequisite native sources under the final menu dependency graph. This does not validate the original graph. |
| Patch whitespace/application | Both patches apply cleanly in sequence with `--whitespace=error-all`; final reconstruction verified by file hashes and modes. |
| Provenance and retained links | Historical verifier passes: 60 manifest entries, four explicit later document revisions, 55 unchanged probe entries, 21 repaired link targets and 527 relative links with none missing (including this new report). Its historical P1 status text is superseded by the accepted availability decision, not a current runtime verdict. |

Exact names, source hashes, normalized analysis comparison, DEX headers, build outcomes and preserved failures are under [evidence](evidence/dart-tests.json). Reproduction is in [commands.md](commands.md). No simulator/emulator/phone input, downloads, installations, device creation, cross-chat messages or production fixes occurred during preparation.

## Reused evidence and limits

The accepted availability report's production-source inventory matches 36 of 38 candidate application files, including every menu owner. The two deliberately excluded concurrent files are `NativelySymbolCatalogue.generated.swift` and `NativelyTextStyleResolver.swift`; the candidate uses HEAD for those. [application-sources-reuse.json](evidence/application-evidence-reuse.json) records each comparison. This supports reuse of unchanged menu behavior, not a claim that the whole historical runtime binary equals this candidate. Fresh builds cover integration with the selected baseline sources. The historical verifier also checks 447 explicitly external raw files on this machine; those hashes and paths are provenance references, not required build/test fixtures and not files in the commit. Its external-raw check will require those retained outputs on another machine; the reconstruction verifier and source tests do not depend on them.

The five completed eligible cross-page overlap sequences and accepted Android keyboard/reference comparison are retained in [eligible-overlap-keyboard.md](../remaining-acceptance-2026-11-05/eligible-overlap-keyboard.md); none was repeated. Existing light/dark native comparisons and recordings are retained with their manifests. The matched tonal native/application image and Android positioning comparison were inspected again during preparation. No new visual capture or application input is claimed. Rejected, failed and excluded captures remain historical evidence; build caches, full apps, raw recordings beyond the explicit compact closure and SDK material are outside the proposed commit.

Current accepted behavior is preserved: MenuAnchor/MenuController, callback-authorized opening or decline, ordinary null-callback disabling, live composed body/AppBar anchors, admitted submenus, current selection authority, compatible State/native identity, R1/R2, T1, fitting/background/glyph/positioning corrections. Automatic overflow remains AppCompat and is separately owned from visible Expressive menus. UIKit draws and presents its native menus. F1 is rejected, F2 unapproved, and N1 pending and unimplemented.

Flutter API verified: reuse the complete pinned MenuAnchor/MenuController/MenuItemButton/CheckboxMenuButton/SubmenuButton audits in ADR-0047's linked task documents; this preparation changes no public signature.

Flutter baseline: Flutter 3.47.2 / Dart 3.13.2, framework `d3b14c876900e553bc736ca19295fc09e3853e8e`.

Intentional deviations: the admitted native subset and snapshot behavior remain as documented in [NATIVE_MENUS.md](../../../../NATIVE_MENUS.md). Android Expressive menus differ from AppCompat overflow. iOS 17.4+ advertises capability 3; iOS 16–17.3 advertises 0, retains framework minimum 16, and uses the capability-based application alternative rather than silently discarding actions. Actual iOS 16–17.3 execution remains unverified; no provisioning is reopened. UIKit hardware-keyboard interaction remains unverified, and manual VoiceOver is explicitly deferred. These are disclosed experimental limits, not passes. Phase 15 remains open.

## Remaining actionable prerequisite

The original prerequisite graph needs already-resolved versions of these artifacts made available to the offline cache before its exact standalone native test/build commands can complete:

- `androidx.emoji2:emoji2-views-helper:1.3.0` AAR
- `androidx.emoji2:emoji2:1.3.0` AAR
- `androidx.window.extensions.core:core:1.0.0` AAR

No source correction is justified by that cache failure. Dependency retrieval is outside this task's authorization. Until that exact standalone check is executable and passes, the sequence is prepared but not fully commit-ready. The final menu candidate itself has no newly demonstrated semantic blocker in the checks performed here. The iOS generated-cache bootstrap requirement and accessibility/keyboard/runtime limits must remain visible if this sequence is later committed experimentally.

Existing abstractions inspected:
- NativelyAndroidHost command validation, preparation and commit owners; native AppBar/button, subtree, measurement, event and menu owners.
- Existing generated-project template/source registration, ABI transports, capability validation and historical evidence verifier.

Reason a new abstraction is necessary:
- None. The isolated preparation reuses existing owners and separates an existing same-host extraction from the menu delta.

Ownership analysis:
- Dart owns application intent, current callbacks and declared menu content.
- Natively owns association, validation, transport and lifecycle admission.
- Native platform owns presentation, positioning, drawing, animation, focus and interaction.
Platform requirement being satisfied: retain native ownership and keep the Android mutation host below the measured instruction-limit boundary.
Why existing ownership is insufficient: it is not insufficient; six private helpers preserve the same host ownership and reduce one oversized compiled method.
