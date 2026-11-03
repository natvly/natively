# Scoped progress commit preparation — 3 November 2026

This commit packages the reviewed experimental native circular-progress slice,
native variants and nullable-layout identity correction. It does not complete
progress-family or Phase 15 acceptance.

## Selective inventory prepared before staging

The exact path inventory is in inventory.json. It includes the widget/export and
inherited key documentation, passive AppBar projection, shared model traits,
typed measurement/cache/service and canonical wire/capability dependencies;
Android MDC factory/host/JNI and UIKit factory/host/measurement/validation; focused
Dart/native/application tests, independent XML reference, separate runnable
entrypoints, ADR-0046, normative/public property documentation and the three
reviewed reports with compact logs, inspected captures, recipes and native drivers.

Excluded: .gitignore, AGENTS.md, CLI/tooling/packaging work, unrelated AppBar
evidence/reports, native_control.dart publication cleanup, Counter icon_button.dart,
sample application, owner Xcode project/test changes, personal assets and heap/build
outputs. Bootstrap work is already committed in 529aa42 and is not included again.
The progress-only hosted observer is retained separately as a disposable test
fixture; the owner's original RunnerTests.swift stays untouched.

No native source-registration edit is needed: the already-registered iOS host
contains the UIKit type; SwiftPM discovers its test source, and Android's existing
native Kotlin source directory and MDC 1.14 dependency cover the new factory.
The existing JNI translation unit contains both optional exports. Source/export
registration is checked against the staged tree.

## Validation and provenance

Fresh checks run against an exported index snapshot, with dependencies resolved
offline using Dart3.13.2 from the pinned Flutter3.47.2 SDK:

| Check | Result |
| --- | --- |
| natively_widgets | 1142 passed |
| natively_layout, including layout invariants and progress cache | 309 passed |
| natively_ffi, including progress/passive malformed wire fixtures | 148 passed |
| natively | 135 passed |
| natively_native_model | 48 passed |
| Analysis of 27 changed Dart production/test/example sources | exit0; no errors/warnings, 11 informational notices |
| Separate identity/TalkBack driver analysis | no issues |
| Formatting all 30 staged Dart sources/fixtures | 0 changes |
| Source/export registration and artifact provenance | 14 registration checks, 155 historical artifact hashes; 3 explicit manifest exceptions |
| Staged source/document/fixture whitespace check | passed; archived raw .log emitter whitespace excluded |

See validation.json, analysis.txt and registration.json for commands, qualifications
and hashes. reference/source_registration.cjs reproduces the static registration
and artifact audit against an exported tree. Initial lint validation found twelve
redundant null assertions in the new progress requests and an unused test import;
only those were removed. The oracle fixture was mechanically formatted. No
publication code/assertions or native behavior changed. Informational notices are
three progress constructor public-to-private field assignments plus eight existing
deprecation/style notices; they are not suppressed.

Native applications are not rebuilt or operated during this packaging task.
Historical manifests are point-in-time provenance, not assertions that superseded
base-slice files still match the final implementation.

The options source manifest matches current native factories/host/measurement,
cache/service and native test sources. Its later changes are the reviewed
identity widget/tests and identity documentation, plus already committed bootstrap
work and the semantics-preserving request lint cleanup described above. The
identity source manifest matches its reviewed widget, tests and driver.
This commit also clarifies supported-surface wording and retains the hosted
observer/reproduction note; those documentation/fixture packaging changes do not
alter native behavior. Native-control publication cleanup is excluded; focused
tests run against the committed publication implementation.

Reused evidence: base native input/TalkBack/VM lifecycle and pinned Flutter oracle,
options independent MDC/UIKit comparisons, themes/variants/input, and identity
mounted Android/UIKit object-identity/motion checks. Original captures and hashes,
comparison boards and reproduction sources are retained in their reviewed task
directories. The identity board recipes use the refreshed top-level Android
captures; the nested android/progress-identity directory contains earlier samples,
not the final refreshed run.

The historical artifact audit matches155 entries. Its three exceptions are
explicit in registration.json: the new base reproduction note, formatting of the
base Flutter oracle, and the existing UIKit identity raw log. The latter contains
the passing final21:40:05 result bundle, followed by late diagnostics from the
earlier failed21:37:32 bundle (including a600s diagnostic-collection timeout and
zero-byte padding). The historical hash predates that trailer. The raw file is
preserved, not rewritten; its trailing TEST FAILED belongs to the earlier run,
not the final successful run. This is qualified reused evidence, not a fresh
UIKit result or an assertion that the mixed log matches its historical manifest.

Fresh visual inspection rechecked the saved MDC flat/wavy and UIKit medium/large
side-by-side boards, plus the identity and motion boards. The native references
agree in profile/style; constrained native AppBar allocations and the previously
documented clipping limits remain visible. Successive motion samples show changed
arc/tick positions, not a cross-platform phase guarantee. These are existing
captures with existing recipes; no fresh device capture is claimed.

## Acceptance limits

The surface remains experimental. Physical VoiceOver disabled-row traversal,
older supported-runtime execution, Live Dev application consumption, broader
transient motion/refit and arbitrary AppBar clipping acceptance remain open.
Option-specific VM reload/restart reuses base evidence. Native open-menu status
snapshot behavior remains Android live refresh / UIKit snapshot until reopen.

The initial UIKit identity observation sampled one stopped AppBar indicator during
the first RTL update while retaining its object, without recording visibility.
Its exact cause remains unestablished. The final visibility-aware check passed,
including settled animation; no uninterrupted phase promise or animation replay
was added. See the identity report for the original observation and final result.

Native drawing, animation, fitting/interaction and lifecycle remain UIKit/MDC
owned. Dart owns configuration/keys/structural layout; Natively reuses retained
association, intrinsic measurement/cache, canonical publication and existing
AppBar slots. No coordinator, scheduler, custom drawing or additional rendering
path is introduced.
