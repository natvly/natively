# Menu commit-review resolution — 5 November 2026

Verdict: **NOT READY under the accepted contracts**, including for an experimental
commit. P2 capability documentation and P3 historical provenance are corrected.
P1's older-iOS direct-opening mapping remains unresolved. No production presenter,
button, navigation, fitting, callback or runtime behavior was changed. N1 remains
pending and unimplemented; Phase 15 remains open.

## Findings and disposition

| Finding | Resolution |
| --- | --- |
| P1: capability3 on iOS16+ admits an older visible-trigger implementation which requires another activation | [Narrow public-API assessment](older-ios-boundary.md) finds no established compliant mapping. The wrapper is preserved as an unresolved implementation, not newly admitted. No floor/capability/no-op change or F1 request. Actual16–17.3 execution remains unavailable and mandatory. |
| P2: normative text required exactly2, said hosts report2 and omitted body/hierarchy distinctions | Corrected the MenuAnchor section of PLATFORM_CAPABILITIES, matching FFI_ABI and ADR-0047 to accepted D1–D4/E1–E4. Added explicit negotiation regressions without changing working production behavior. |
| P3: four proposal-document hashes and21 historical links | Independently resolved the manifest against its API-review parent. Recorded four subsequent revisions with both old and current hashes. Repaired21 relocated targets in three history documents, preserving exact pre-repair snapshots and all historical decisions. Original manifest/native artifacts remain unchanged. |

Exact references: `NativelyMeasurementHost.swift:2059–2062`;
`NativelyIosHost.swift:6901–6916,6950–6960`; ADR-0047's mapping/acceptance sections;
`PLATFORM_CAPABILITIES.md:268` and `FFI_ABI.md:1495`;
`app_bar_native_menu_test.dart:560` onward. This continuation does not change the
supported-surface admission status or bless the older implementation.

## Exact continuation inventory

Seven existing files changed:

- `docs/PLATFORM_CAPABILITIES.md`: menu capability/version, hosting/measurement,
  closeChildren and unresolved runtime admission section only.
- `docs/FFI_ABI.md`: menu negotiation paragraph only.
- `docs/adr/0047-appbar-application-native-menus.md`: reconcile flat-only historical
  decision text with already-approved MenuAnchor/body/hierarchy amendments; no new
  approval or changed native mapping.
- `packages/natively_widgets/test/app_bar_native_menu_test.dart`:18 negotiation
  regressions; no existing assertion removed or relaxed.
- `implementation/history/{adr,api,task}-before-menu-anchor.md`:21 relative link
  targets only. These are historical text, not current executable APIs.

New files are confined to this report directory: this report, the narrow boundary
assessment, read-only verifier, JSON inventories/results, compact validation logs,
and three pre-repair `.md.txt` snapshots. External scratch scripts/raw outputs live
under `/Users/binemmanuel/.codex/tmp/natively-menu-review-resolution-20261105/` and
are excluded from source. No new production abstraction/dependency is introduced.

## Provenance repair and reproduction

[historical-manifest-revisions.json](historical-manifest-revisions.json) resolves
all 60 entries of the unchanged probe manifest against
`api-compatibility-review-2026-11-04/`, **not** `two-decisions-probe/`.
56 match; four subsequent proposal revisions are explicit. All 55 probe-prefixed
entries match. Parent README is 24,805 bytes versus its original 24,504; the distinct
probe README is 14,294 bytes and matches its own entry. The original bytes of those
four proposals were not recovered. Their recorded old hashes remain evidence of
the earlier snapshot; current prose is not retroactively called the approved input.

[historical-link-repairs.json](historical-link-repairs.json) records all 21 old/new
targets and three exact pre-repair snapshots. Reversing only those substitutions
must reproduce the snapshots byte-for-byte. No historical decision was rewritten.
The read-only [verifier](verify.rb) checks this, the original manifest, explicit
revisions, relative-link existence, and the latest 91 retained/447 external raw
acceptance artifacts. It does not create runtime acceptance evidence.

Run from the repository root:

```sh
ruby docs/tasks/app_bar_native_menu_2026-11-03/implementation/commit-review-resolution-2026-11-05/verify.rb
```

## Accumulated implementation and concurrent dependency

[android-dependency-inventory.json](android-dependency-inventory.json) records the
exact current Android host SHA, HEAD blob,25 diff-hunk hashes and six same-host
extracted helper boundaries/body hashes. Seven hunks mix extraction/moved code and
menu integration; they must not be taken wholesale as menu-owned.

| Existing extracted owner | Menu dependency in current snapshot |
| --- | --- |
| prepareDetachedControls,2628–2734 | Prepare menu descriptors and existing subtree/button content before effects. |
| applyCommittedCommands,2738–3027 | MenuActive command, removal/dismissal and reset integration. |
| applyPreparedItemControls,3030–3064 | Existing prepared-item publication chain; no direct menu-specific line in this helper. |
| applyPreparedAppBars,3067–3163 | Publish current descriptors and bind actual retained button anchors. |
| associateSearchControls,3166–3187 | Existing search ownership in the same extracted apply chain; no direct menu-specific line. |
| validatePublicationAdmission,3190–3249 | Current body/subtree/menu publication validation. |

The extraction belongs to the concurrent compiler-instruction-limit task. Menu
integration now sits in its same-host preparation/application chain. This is a
textual/build-snapshot dependency, not a new menu coordinator, package or ABI.
Separately accepting/landing that exact dependency or authorized isolation against
an accepted host is necessary before validating an eventual staged/exported menu
snapshot. Green tests of the mixed worktree do not prove that hypothetical snapshot.
No extraction was rewritten, reverted, claimed as menu work or staged here.

The retained path-level [accumulated commit boundary](accumulated-commit-boundary.json)
records required partial selections, concurrent exclusions and the earlier compact
visual subset. The earlier review's exact proposed accumulated inventory remains at
`/Users/binemmanuel/.codex/tmp/natively-menu-commit-review-20261105/proposed-inventory.json`
(51 whole-file candidates,8 partial selections,579 evidence files). It is a
**historical proposal**, not an instruction to stage current whole files: ongoing
MenuItemButton styling must be excluded or separately approved. In particular,
`native_menu.dart` and related current native/style tests/docs cannot be absorbed
merely because that earlier inventory listed a whole-file candidate. The explicit
new continuation delta above and current Android hunk/body hashes bound this work.

Required accumulated dependencies remain host-only Material3 1.5.0-beta02,
compileSdk37/compatible Compose plugin and toolchain, authorized narrow Counter
Android configuration, generated-project source/dependency registration, existing
subtree/body measurement23 and recursive descriptor/capability3 paths. None was
changed by this continuation.

Explicit exclusions: owner AGENTS/.gitignore; Counter Dart/assets, sample application,
Xcode/RunnerTests/signing; centerTitle/search planning, SF Symbols, analyzer cleanup,
CLI distribution and ongoing MenuItemButton styling; compiler extraction ownership;
build/caches/heap dumps, SDK copies, APK/AAB/IPA/app/xcresult outputs, signing keys and
profiles, raw external recordings. No blanket add of owner files or evidence trees.
The previous19 large evidence candidates remain candidates for later curation, not
deleted artifacts. Historical failures and excluded captures remain retained.

## Ownership and API boundary

Existing abstractions inspected:

- MenuAnchor/MenuController declarations, callback authority and capability validation.
- Existing button hosts, subtree allocation and configured-button measurement.
- UIKit retained UIButton/menu lifecycle and UIEditMenuInteraction path.
- Android same-host prepare/apply/validation owners and native Expressive presenter.
- Existing capability/ABI codecs and historical evidence manifests.

Reason a new abstraction is necessary: none. This continuation adds regressions and
corrects documentation/provenance; it does not introduce a new menu system.

Ownership analysis:

- Dart owns: explicit application intent, declarations/checked values/current callbacks.
- Natively owns: association, validation, retained identity and current callback authority.
- Native platform owns: menu rendering, placement, focus, interaction, motion and dismissal.
- Platform requirement being satisfied: capability negotiation must describe the actual
  accepted protocol without claiming unverified native runtime behavior.
- Why existing ownership is insufficient: no ownership change is needed for P2/P3;
  the older imperative presentation gap remains a separate unresolved native mapping.

Flutter API verified: reuse the completed full MenuAnchor/MenuController/MenuItemButton/
CheckboxMenuButton/SubmenuButton baseline audits. No constructor/property was added
or changed here. New tests exercise accepted negotiation/native deviations.
Flutter baseline:3.47.2 / Dart3.13.2, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`.
Intentional deviations: attached flat closeChildren is a no-op; hierarchy throws
UnsupportedError; root observation does not expose native child navigation. Omitted
styles/native defaults and supported styling remain governed by the current admitted
surface, not changed or reclassified here.

## Validation and remaining gates

Fresh results are recorded in [validation.json](validation.json). Reused results
are not fresh application input. No device interaction, overlap replay, production edit, staging,
commit, push or cross-chat communication was performed.

| Fresh check | Result |
| --- | --- |
| Menu tests before/after additional coverage |24→42 passed;18 new regressions, no production correction required. |
| Menu/button/navigation-authority focused widget suite |214 passed. |
| MenuActive and body composed-measurement transport |4 passed. |
| Owned test analysis |No issues found. |
| Owned Dart formatting, output-only |1 file,0 changes. |
| Owned whitespace |Passed; initial wrapper's no-index exit-status assumption corrected, recorded in whitespace.log. |
| Read-only evidence verifier |Original manifest intact;4 revisions explicit;21 repairs byte-reversible; relative-link targets valid;91 retained+447 external raw artifacts match. |
| Original checkout fingerprints |4,759 checked; exactly7 authorized existing files changed; native/production/protected files unchanged; index empty. |

The widget total includes the 42 menu tests; these counts must not be added twice.
The fresh transport checks are supplemental to the previous complete suite. Compact
logs have hashes in validation.json. [verification.json](verification.json) records
link/artifact counts; [integrity.json](integrity.json) lists the exact seven changed
paths. Public-SDK header identities and installed runtimes are recorded in
[public-sdk-inspection.json](public-sdk-inspection.json) and
[installed-runtimes.txt](installed-runtimes.txt). Syntax validation of verify.rb
also passed. No native build was required for documentation/test-only changes;
the preceding unchanged-source native builds/results are reused explicitly below.

Reproduce with the pinned Dart SDK from the indicated package:

```sh
# packages/natively_widgets
dart test test/app_bar_native_menu_test.dart test/icon_button_app_bar_test.dart test/button_state_test.dart test/navigation_transaction_commit_test.dart
dart analyze test/app_bar_native_menu_test.dart
# packages/natively_ffi
dart test test/menu_active_wire_test.dart test/body_subtree_measurement_v23_test.dart
# repository root
dart format --output=none --set-exit-if-changed packages/natively_widgets/test/app_bar_native_menu_test.dart
```

Reused: the five eligible cross-page overlap checks and accepted matched Android
keyboard comparisons in
[eligible-overlap-keyboard.md](../remaining-acceptance-2026-11-05/eligible-overlap-keyboard.md),
the previous review's 382 Dart/137 Android passes and iOS build-for-testing, and
unchanged inspected fitting/positioning/background/glyph/tonal/R1/R2/live-avatar
native evidence. The narrow edit-menu images were re-inspected, not recaptured.
The integration delta of 770,420 bytes is the earlier pre-body snapshot; 831,146 bytes
remains probe-only. Neither is relabeled as final accumulated release cost.

Remaining gates: compliant16–17.3 direct mapping **and actual eligible-runtime
execution**; UIKit hardware-keyboard delivery/interaction comparison; explicitly
deferred manual VoiceOver. No older target exists locally and the owner refuses its
provision/download. These remain unproven, not new test passes, and no repeated
access request is made. N1 stays pending/unimplemented. Under ADR-0047's current
admission restriction, correcting P2/P3 alone cannot make the snapshot commit-ready.
