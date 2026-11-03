> Repository tooling update (2026-11-03): executable replacements are in `tool/evidence/`. See [tooling instructions](../../../tool/evidence/README.md) and the complete old-to-new command inventory. Historical measurements remain unchanged. Capture recipes require explicit targets and fresh output paths.

# ADR-0036 — bounded nonproduction evidence

2026-10-11. Supports the [investigation record](../phase_15_ios_keyboard_motion_investigation.md)
and [Proposed ADR-0036](../../adr/0036-ios-keyboard-following-geometry.md).
**Characterization only; complete motion remains BLOCKED.**

Source baseline `4c1bd71a77f4fc4eaf2feadda4fd818e56b0150f`; disposable archive
`/tmp/natively-adr0036-probe`. Seven instrumented source/test files are preserved
in [disposable-probe.patch.txt](disposable-probe.patch.txt). Apply only to a
separate archive of that commit. Runtime behavior is unchanged: trace observers,
shared monotonic clock and test-only display-link inspection; no new scheduling,
earlier inset publication or native frame animation wrapper.

Build/runtime inputs: public `example/counter/lib/scaffold_demo.dart`;
managed Flutter Zero generation
`0.1.0-851a7be53b09c99a7ca52a5f32e5b627592ba1de`, runtime Dart
3.14.0-95.1.beta. Xcode SDK 27.0; iPhone 17 Pro / iOS 26.0 (23A343),
`A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B`, 402×874. All test invocations disable
parallel testing and select just the named new characterization. This is not
a Flutter compatibility oracle or a repeat of completed acceptance.

Disposable reproduction sequence:

1. Archive the baseline; apply the patch, resolve existing packages offline.
2. Use the existing Natively iOS debug/simulator build for `lib/scaffold_demo.dart`.
3. Build Runner and `tool/ios_navigation_control/Control.xcodeproj` for testing,
   with separate DerivedData directories and the simulator above.
4. Run `RunnerTests/testADR0036EarlyZeroCharacterization` once.
5. Concurrently run `RunnerTests/testADR0036PublicMotionProbe` and
   `ControlTests/testADR0036KeyboardInputProbe` through their generated
   xctestrun files. The inspector publishes `PUBLIC_READY`; the driver uses
   ordinary controls/input and final Count: 1 as completion. Time bounded at
   150 seconds; public input must not be replaced with callbacks/native fixtures.
6. Export the driver's full-keyboard attachments. Analyse the mounted log with
   `dart run tool/evidence/measurements.dart keyboard LOG OUTPUT.json` in a separate output directory; it writes
   derived files there and does not alter retained originals.

| Retained item | Purpose |
|---|---|
| [public-mounted.log](public-mounted.log) | Actual Swift/Dart notification, callbacks, materialisation, commits and presentation samples; mounted observation passed 1. |
| [public-input.log](public-input.log) | Real root/sheet keyboard, native scroll, Done/dismiss and completion input; UI driver passed 1. |
| [early-zero-characterization.log](early-zero-characterization.log) | Existing scroll-state behavior, passed 1; unsafe behavior is explicitly the characterized result. |
| [trace.jsonl](trace.jsonl) / [timeline.txt](timeline.txt) | One sorted monotonic trace and relative transition timeline. Timings derive only from raw log timestamps. |
| [root-full-keyboard.png](root-full-keyboard.png) / [sheet-full-keyboard.png](sheet-full-keyboard.png) | Full software keyboard and actual public root/sheet. Endpoint images alone are not motion proof. |
| [screenshot-export.json](screenshot-export.json) | Original XCTest attachment identifiers, timestamps and simulator metadata. |
| [file_manifest.md](file_manifest.md) / [SHA256SUMS](SHA256SUMS) | Scope and integrity, including historical spacing snapshot verification. |

Affected documentation checks are reproducible with
`dart run tool/evidence/audit.dart AUDIT.json OUTPUT.json`. It verifies the retained patch against the
executed disposable archive and writes a new result JSON. A new checksum manifest
is written only when explicitly configured. Missing historical source inputs
remain a replay blocker; it does not regenerate evidence or run native acceptance.

External result bundles retained in `/tmp`: `adr0036-early-zero-2.xcresult`,
`adr0036-public-mounted.xcresult`, `adr0036-public-input.xcresult`.
Successful build logs remain `adr0036-runner-build.log` and
`adr0036-control-build-3.log`. Initial startup/compile attempts are described in
the record; they are not silently counted as native passes.

No genuine deceleration or interrupted positive keyboard transition was observed;
do not infer that acceptance from source/drag traces. No affected production code
was copied back. The accepted Counter app was reinstalled without wiping data.
