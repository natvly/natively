# Status-bar return fix: task-relative inventory — 2026-10-26

This inventory is relative to the captured start-of-task checkout, **not** all
changes against HEAD `c437785`. At the end of the diagnostic task nothing had been staged. The start already contained
button-hosting source, native tests, ABI/docs and evidence changes. Those are
outside this fix.

## Retained production and regression changes

| File | This task's exact scope |
| --- | --- |
| `packages/natively_layout/lib/src/layout_node.dart` | New documented `sizedByConstraints` getter (default false); include it in the existing boundary decision and update that method's comment. No other hunk. |
| `packages/natively_layout/lib/src/lazy_scroll_layout_node.dart` | Override that getter to true with its sizing rationale. No other hunk. |
| `packages/natively_layout/test/layout_node_test.dart` | One regression before the existing tests: Column/Expanded under loose cross-axis constraints, row insert/resize/remove, and genuine parent resize escaping scope. |
| `packages/natively_widgets/test/visible_range_preparation_test.dart` | Parameterize the existing independent scoped-layout test for direct and Column/Expanded+sibling placement; dedicated `_List` widget; ordinary scroll event before scoped request; preserve frame, identity, deferred listener and incompatible-width checks. |
| `docs/LAYOUT.md` | One paragraph after “Dirty layout propagates only as far as required”, documenting the constraint-sized boundary and real parent-constraint changes. |
| `docs/adr/0043-synchronous-lazy-layout-preparation.md` | Append “Layout-boundary correction — 2026-10-26” only; approved synchronous scope and decisions unchanged. |
| `docs/tasks/stage_2_native_app_bar_api_preimplementation.md` | Append “Status-bar return layout-boundary correction — 2026-10-26” only. Earlier uncommitted hosting entries remain separate. |
| This evidence folder's `README.md` | Append a short link to this follow-up; earlier probe/hosting evidence unchanged. |
| This evidence folder's `.gitignore` | Four exact-name `!status-return-*.excerpt.log` entries; no blanket log exemption. |

The four source/test files were clean at the start, so their entire current Git
diffs belong to this fix. Existing edits in `intrinsic_measurement.dart`, the
button/hosting classes and all native production files are **not** part of it.
The task record is mixed: retain only the appended checkpoint if packaging this
fix separately in future.

## New compact evidence

All files below are prefixed `status-return-` in this directory:

- `layout-boundary.md`: cause, contract, method, results and limitations.
- `inventory.md`: this baseline-relative inventory.
- `cause.excerpt.log`: first clean-to-dirty ancestor transitions and callers.
- `regression.excerpt.log`: fail-before and pass-after results.
- `coverage.json`, `coverage.excerpt.log`: all-sample aggregates and examples.
- `validation.excerpt.log`: actual suite/input terminal results.
- `observation.patch`: disposable native attached-row coverage observation.
- `fixture.dart.txt`, `driver.swift.txt`: disposable acceptance source, manually invoked.
- `video-analysis.py.txt`, `video-candidates.json`: retained screening method/results.
- `27-contact.jpg`, `264-contact.jpg`: small representative contact sheets.
- `local-artifacts.md`: local-only raw recording identifiers; videos/full logs
  are not included in Git.

Existing evidence files without this prefix were not rewritten. Debug simulator
results do not establish device/release timing, universal blank-free rendering or
Phase 15 completion.

## Disposable source restoration

- `native/ios/Sources/NativelyIos/NativelyIosHost.swift`: exact pre-task bytes; SHA-256 `36028403216e68224dcd757d052b64c971a782af8b15e1fcd7bdb0da35a89c44`.
- `packages/natively_engine/lib/src/engine.dart`: exact pre-task bytes; SHA-256 `733d854e9e5b9e6fd2d67175e282a07ea4c8b9e588058336197bc81eba4b49e4`.
- `packages/natively_layout/lib/src/layout_owner.dart`: exact pre-task bytes; SHA-256 `098c8ff15c1d5f9d73d707942506ef287db7c950d9ab7029abe44a7ef64c1fe2`.
- `tool/ios_navigation_control/ControlTests.swift`: exact pre-task bytes; SHA-256 `e7ae22d9b243cc7dd1b76edd5e5e0eedaf0a754b150dc410166fd558cd383e8a`.

`examples/counter/lib/toolbar_scroll_probe.dart` was removed after retaining its
exact source as evidence. The existing `app_bar_button_hosting_acceptance.dart`
was retained. No XCTestDevices directory/clones remain. No simulator was created.
The owned Flutter processes have ended.

## Concurrent owner example and unrelated work

This task never wrote `examples/counter/lib/icon_button.dart`. It changed during
execution: a `/scroll` route/page was added, the camera callback opens it, and
TextButton.icon was uncommented. These current contents are preserved. Baseline
SHA-256 `1788631e9a5398a6d3d4d360df7e0175c42eb8d945287c4ec1509dafdc97cafd`;
final observed SHA-256 `48e8096a50ebac3b3e10b902bd662a7993261709b4a78fcc6772b07b7cb3fe5d`.

All pre-existing modified paths remain modified. The only newly modified tracked
paths relative to the initial status are LAYOUT, ADR-0043, and the four source/test
files above. The task record and evidence directory were already modified or
untracked. Index remains empty; no staging, commit or push.


## Scoped commit packaging — 2026-10-26

The inventory above records the diagnostic task, not blanket staging authority.
Packaging includes only its four source/test diffs, LAYOUT paragraph, ADR-0043
appendix, final task-record checkpoint, and compact `status-return-*` evidence.
The checkpoint/report additionally attribute successful physical-iPhone profile
interaction testing to the owner; no instrumented release-performance claim.

The mixed folder README is excluded. Its existing `.gitignore` is staged with
only the four exact status-return log exceptions. The driver and validation
excerpt are staged without the unrelated toolbar-state-only method/results;
those original working files are preserved. Original mixed-toolbar source is
retained as historical evidence with its excluded-hosting prerequisite explicit.
The added `status-return-system-fixture.dart.txt` is a standalone reproduction
using committed system IconButtons, not a claim of new simulator recordings.
All uncommitted native/ABI/toolbar files, `intrinsic_measurement.dart`, other
hosting evidence and the owner's example remain outside the commit.

Exact-snapshot packaging checks: 434 tests passed (layout 293, visible-range 2,
engine 105, tool 34); layout/widgets analysis and the system-only reproduction's
counter-package analysis found no issues. Native evidence is reused from the
combined diagnostic checkout, explicitly distinguished in the report. No native,
button, ABI or example hunk is needed by the scoped commit.
