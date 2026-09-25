# Phase 13 input formatting and length limiting

Status: formatter/length slice implemented and verified on Android and iOS.
This does not mark all of Phase 13 complete.

## Pre-implementation audit (2026-09-25)

Flutter API verified: yes, against the local Flutter 3.47.2 / Dart 3.13.2
oracle checkout, `services/text_formatter.dart`, `material/text_field.dart`,
`material/text_form_field.dart`, and `widgets/editable_text.dart`.
The complete TextField and TextFormField constructor lists were compared with
`docs/API_FIDELITY.md`'s Phase 13 tables. Existing classifications remain in
force except the formatter/length entries being implemented in this task.
No other deferred constructor parameter is implicitly admitted.

Owning module: `natively_widgets` (editing configuration, formatter values,
and the existing native editor event handler). The existing foundation editing
values retain ownership of UTF-16 selection and composition ranges.
Capability: Class C native text-input subsystem. Dart transforms proposed
values; the existing UITextField/UITextView/EditText remains the only editor.
No new native control, rendering path, ABI opcode, or text measurement is needed.

Existing abstractions inspected:
- TextEditingValue, TextSelection, TextRange, TextEditingController.
- _TextFieldElement host-edit/controller-origin handling and command projection.
- TextFormField's existing controller/form-state forwarding.
- NativeControlRoot's pending mutation and transaction acknowledgment machinery.
- NativeDiffer, NativeTreeSnapshot, NativeMaterializationResult.
- IntrinsicLeafLayoutNode and editable native measurement.
- Existing Flutter text-field oracle generator and geometry fixtures.
- CreateCommand and the dedicated canonical-counter acceptance entry point.

Reason a new abstraction is necessary:
- No formatter abstraction exists. The requested TextInputFormatter and its
  two reusable concrete helpers own transformations of complete editing values;
  neither controller notification nor native transport should own these rules.
- Unicode segmentation must use the Dart ecosystem `characters` library, already
  available in the local Flutter toolchain cache (1.4.1), rather than implement
  Unicode tables. This is a pure Dart data library, not a new framework/runtime.

## Formatter public-surface admission plan

All members of the pinned formatter classes are classified here before code:

| Surface | Classification / decision |
| --- | --- |
| TextInputFormatter const constructor, formatEditUpdate(oldValue, newValue), const withFunction factory; TextInputFormatFunction | Admitted in this slice: pure editing-value transformation. |
| FilteringTextInputFormatter constructor (filterPattern, required allow, replacementString), allow/deny constructors, all three properties, formatEditUpdate, digitsOnly, singleLineFormatter | Admitted in this slice. Patterns replace banned spans and adjust UTF-16 ranges. |
| LengthLimitingTextInputFormatter(maxLength, maxLengthEnforcement), both properties, formatEditUpdate, static truncate | Admitted in this slice with grapheme-aware segmentation. |
| getDefaultMaxLengthEnforcement() | Admitted for the actual native operating system. |
| getDefaultMaxLengthEnforcement(TargetPlatform?) optional override | Deferred to an ambient platform-configuration API; Natively has no TargetPlatform abstraction. Explicit enforcement remains available for portable deterministic behavior. |
| MaxLengthEnforcement.none/enforced/truncateAfterCompositionEnds, enum values/index/name | Admitted in this slice. |
| TextField/TextFormField inputFormatters, maxLength, maxLengthEnforcement; TextField.noMaxLength | Admitted experimentally; integration and conformance pass. Counter presentation remains not admitted. |
| expands | Deferred to editable constraint-fill layout; see assessment below. |

## Behavioral reference

- Every formatter sees the same pre-edit old value. New values flow in list order;
  implicit maxLength limiting is last. Native selection-only updates and changes
  to an active composing range with unchanged text bypass formatting. Composition
  commit runs the chain even when the text is unchanged.
- Controller-authored updates bypass input formatting, as does changing the
  formatter configuration until the next qualifying user edit.
- null and -1 disable enforcement. Flutter uses -1 to request count-only counter
  presentation; that visual distinction is deliberately unavailable in Natively.
- none accepts overflow. enforced rejects overflow if the old value is already
  exactly at the limit with a collapsed selection, otherwise truncates.
- truncateAfterCompositionEnds rejects new overflow when the old value is exactly
  at the limit and has no valid composing range; otherwise a valid proposed
  composing range may overflow, and committed overflow is truncated.
- Android defaults to enforced; iOS defaults to truncateAfterCompositionEnds.
- User formatters own their composition policy, as in Flutter. Filtering adjusts
  composition ranges; deferred length enforcement preserves active composition.
- No native editing replay is allowed for unchanged accepted proposals. A
  rejection back to a previously committed Dart value still requires correction
  because the native proposal is different.

## Implementation and reconciliation contract

Root cause / goal: comparing against only the last commanded snapshot loses
reject-to-previous corrections and can replay accepted native selection. The
approved ADR-0022 changes the diff base to the committed snapshot overlaid by
observed native properties. Desired properties always come from the controller.

Architecture change: `NativeControlRootElement` owns the observation overlay;
`NativeMaterializationResult` carries an optional observed diff base; the engine
still produces transport-independent canonical mutations. The ABI and native
editor types are unchanged. No native-side length filter was added.

Invariants:
- Each native edit atomically records its validated text, selection and composing
  state and adopts the formatted controller value before scheduling work.
- Each flush captures immutable observation records. Success removes only the
  exact captured records by identity; a newer equal-valued record also survives.
  Later observations stay pending and schedule another reconciliation.
- A zero-mutation flush commits the desired snapshot and acknowledges its capture.
  Failed commits acknowledge nothing; retry uses the latest observation.
- Unmount discards observations for the old native identity. Single/multiline
  replacement cannot transfer them to the new editor lifetime.
- `12a` observed versus `12` desired emits a correction, even if `12` was already
  committed. `123` observed and desired emits no editing mutation. A subsequent
  controller assignment to `999` emits an ordinary declarative update.

The native hosts cache the latest reported selection/composition for sparse
corrections that omit unchanged properties. Android applies text corrections to
its existing Editable buffer, avoiding InputConnection restart and lost queued
keys. UIKit retains its existing real UITextField/UITextView transactions.

`TextFormField` forwards the three parameters to TextField. Form state, validation
and onChanged see the final accepted text. Custom formatters run in list order,
with the same pre-chain old value, followed by exactly one implicit limiter when
maxLength is configured. A limiter explicitly supplied by the application remains
an ordinary user formatter; there is no hidden second native limit.

Unicode segmentation uses `characters` 1.4.1 extended grapheme clusters. Native
selection/composition offsets remain UTF-16. Truncation cuts at a cluster boundary,
clamps ranges and retains the surviving composing portion. Filtering transforms
ranges with each replaced span. The pinned static `truncate` helper returns an
empty prefix for non-overflowing input; this unusual baseline behavior is covered
by the oracle. Normal formatEditUpdate checks overflow first.

## Post-implementation API audit

Flutter API verified: TextField, TextFormField, EditableText's user-edit pipeline,
TextInputFormatter, FilteringTextInputFormatter, LengthLimitingTextInputFormatter,
TextInputFormatFunction and MaxLengthEnforcement.

Flutter baseline: Flutter 3.47.2 / Dart 3.13.2, framework revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`.
The complete constructor/property classifications in `docs/API_FIDELITY.md` were
rechecked after implementation. Only the requested formatter/length entries
changed admission. All formatter public members are classified in the table above.

Intentional deviations:
- No visual count/error counter: null and noMaxLength both disable enforcement;
  noMaxLength retains its distinct public sentinel but cannot request count-only UI.
- No TargetPlatform override argument; actual OS default is supported. Explicit
  enforcement is available on both hosts.
- Invalid reusable-limiter lengths throw ArgumentError in release as well as
  development. TextField/TextFormField reject invalid lengths with assertions.
- Native paste spacing, secure masking glyphs, handles, keyboard and scrolling
  remain platform-owned rather than normalized to Flutter's rendered editor.

## Expands assessment

Intentionally deferred to **editable constraint-fill layout**. The existing
IntrinsicLeafLayoutNode measures content and constrains that size. Tight parent
constraints already force a size, but loose finite constraints do not mean
"fill the available height". There is no admitted editor fill-height policy.
Correct expands support needs a reviewed extension of that existing owner, with
bounded/unbounded constraint tests, minLines/maxLines exclusion validation,
decoration alignment and native scrolling verification. It should not invent a
height, use a large line count, or move sizing into UIKit/Android. This independent
layout slice is unnecessary for formatter correctness and was not implemented.

## Tests added and updated

- Formatter unit tests: ordering primitives, allow/deny replacement, digits,
  Unicode, range transforms, limit modes and composition.
- 4,320 complete editing-value comparisons against independently generated pinned
  Flutter oracle output, including static truncate at/below/above the input length,
  reverse selections, directional/affinity metadata, composing and replacement text.
- Widget/sync regressions: ordering, implicit limiter last, programmatic bypass,
  composition commit without text change, multiline shrink, secure/autofill paths,
  form validation, no replay and correction, atomic adoption, equal newer
  generation retention, failure/retry, and editor lifetime replacement.
- Engine regressions: observed diff base, zero-mutation acknowledgment, commit
  failure and retry. Existing reconciliation/layout invariant suites also pass.
- Android native regressions: Editable/InputConnection retention and text-only
  corrections preserving observed ranges. UIKit tests cover both native editors.
- Existing measurement fixtures were updated to explicitly specify the already
  required normal font metrics/wrapping and valid unlimited-line sentinel.
  The Android focus test now attaches its editor to a real Activity before asking
  for focus, matching the existing deferred-until-attachment host contract.
- The full gate exposed a pre-existing scaffold mismatch. CreateCommand now uses
  the dedicated canonical-counter entry point and rewrites the example package
  imports for the generated package; its regression test verifies that behavior.
  Existing example const-constructor lint findings were also fixed.

## Exact validation commands

Run from the repository root unless a working directory is stated:

```sh
dart run tool/flutter_text_field_oracle/generate.dart /Users/binemmanuel/Projects/flutter-3.47.2-oracle/bin/flutter --formatters
dart test packages/natively_widgets/test/text_input_formatter_conformance_test.dart
dart test packages/natively_widgets/test packages/natively_engine/test packages/natively_layout/test packages/natively_framework/test
dart test
dart test tool/conformance
dart run tool/verify_architecture.dart
dart run tool/verify_hygiene.dart
dart run tool/verify.dart
ANDROID_SERIAL=emulator-5554 bash tool/test_android.sh '-Ptarget=/Users/binemmanuel/Projects/natively (antigravity)/example/counter/lib/counter_acceptance_main.dart'
```

The unified verification passes dependency resolution, formatting, fatal-info
analysis, module boundaries, dependency hygiene, root/ABI tests, conformance and
all 11 package test suites. The targeted four-package run passed 763 tests; root
passed 146; conformance harness passed 103. The standalone formatter oracle test
now compares 4,320 cases. Android unit tests and all 13 connected tests pass.

From `example/counter/ios`:

```sh
xcodebuild -workspace Runner.xcworkspace -scheme Runner -configuration Debug -destination 'platform=iOS Simulator,id=D2BC2496-8D23-4700-BB85-23C9BDD3ED36' -parallel-testing-enabled NO -only-testing:RunnerTests test CODE_SIGNING_ALLOWED=NO 'FLUTTER_TARGET=/Users/binemmanuel/Projects/natively (antigravity)/example/counter/lib/counter_acceptance_main.dart'
```

All 27 UIKit RunnerTests pass, including the real counter launch, native text
input, focus traversal, selection/composition and both-editor sparse corrections.
Log: `/tmp/natively-formatters-uikit-final.log`.

## Actual runtime interaction record (2026-09-25)

The formatter app was launched and interacted with on **both** platforms using
user-authorized ADB input and XCTest UI gestures. These were real native editing,
selection, keyboard and Paste actions, not controller-value injection.

From `example/counter`:

```sh
../../bin/natively run -d emulator-5554 -t lib/formatter_acceptance_main.dart
../../bin/natively run -d D2BC2496-8D23-4700-BB85-23C9BDD3ED36 -t lib/formatter_acceptance_main.dart
```

Android: Pixel 9 Pro emulator, Android 16, `emulator-5554`.
iOS: isolated iOS simulator `D2BC2496-8D23-4700-BB85-23C9BDD3ED36`.
The example has a native mode button, multiline 20-grapheme editor, digits
TextFormField, secure 5-grapheme editor, and clipboard seed buttons.

| Scenario | Android observed | iOS observed |
| --- | --- | --- |
| Fast mixed typing | `12a3b4` became `1234`; queued keys retained | `12a3b4` became `1234` |
| Middle filtering | Move left and type disallowed/allowed text without moving to end | Native handle selection replacement gave `1945`; typing `a5` gave `19545` at the middle caret |
| Native handle drag/replacement | Drag both handles to select `34` in `123456`; type `9x8` -> `129856` | Drag both native handles, replace selected middle range; handles stayed attached |
| Multiline limit/caret | Type 23 ASCII characters -> 20; delete and insert in middle | Type beyond 20 -> 20; middle rejection retained caret; delete/insert and selected-range replacement passed |
| Oversized native Paste | Mixed clipboard -> first 20; digits field -> digits only | Native Paste menu and Command-V: same filtered/limited result |
| Enforcement modes | enforced/deferred committed paste limit to 20; none permits 26 | All three mode results asserted via native UI |
| Emoji | Repeated sample paste stops at 20 graphemes, including flag/family/decomposed accent | Stops at 20 graphemes, counting spaces inserted by UIKit smart paste |
| Secure input | Native mask remains; seven ASCII keys -> five masked characters; emoji paste -> five clusters | Same, with five emoji clusters represented by native UTF-16 masking count (20 bullets) |
| Multiline growth/scroll | Twenty-line paste in none mode caps frame at five lines; swipe scrolls inside it | Same capped frame before/after native swipe; content scrolls |
| Shrink/newline | Replace long text with `a\nb`, then `a`: two lines then single-line height | Same, with frame shrinking back to 56 points |
| Focus/keyboard | Native IME stays open throughout rejection and replacement | Keyboard remains available through limit, paste, secure and middle-edit assertions |

Paste, middle editing and emoji were therefore exercised on **both platforms**.
No focus loss, detached handles, or shaking was observed in these interactions.
No unnecessary editing mutations for accepted values are asserted independently
by the canonical-mutation regressions; visual inspection alone is not that proof.

XCTest temporary UI runner command:

```sh
xcodebuild test -project /tmp/natively-formatter-ui/FormatterUI.xcodeproj -scheme FormatterUI -destination 'platform=iOS Simulator,id=D2BC2496-8D23-4700-BB85-23C9BDD3ED36' -derivedDataPath /tmp/natively-formatter-ui/build -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=NO
```

Final successful UI logs: `/tmp/natively-formatters-xcui-range.log`,
`/tmp/natively-formatters-xcui-limit-middle-pass.log`,
`/tmp/natively-formatters-xcui-all-pass.log`. Android screenshots include
`/tmp/natively-formatter-android-dragged.png` and
`/tmp/natively-formatter-android-scroll.png`. These temporary artifacts are local
session evidence, not permanent repository fixtures.

## Changed files by responsibility

- Widget API/pipeline: `packages/natively_widgets/lib/src/text_input_formatter.dart`,
  `text_field.dart`, `text_form_field.dart`, `native_control.dart`, public barrel,
  widget pubspec and workspace/example lockfiles.
- Reconciliation integration: engine `engine.dart`, `materializer.dart`, bootstrap
  `packages/natively/lib/src/bootstrap.dart`; existing owners extended.
- Native sparse corrections: canonical Android `NativelyAndroidHost.kt` and iOS
  `NativelyIosHost.swift`.
- Tests: formatter unit/conformance/sync files, existing text-field/autofill and
  engine-flush tests, both native suites, layout/native integration fixtures.
- Oracle: generator, formatter oracle source, checked-in JSON fixture and analyzer
  exclusion for the standalone Flutter-only generator source.
- Runtime example: `example/counter/lib/formatter_acceptance_main.dart`.
- Gate repairs: CLI scaffold implementation/test; const lint fixes in grid,
  images, scroll screen and scroll surface examples; dependency hygiene allowlist.
- Contracts: ADR-0022, ADR-0021 amendment/index, TEXT_INPUT, RECONCILIATION,
  API_FIDELITY, SUPPORTED_SURFACE and this report.

## Remaining limitations and follow-up

**Deferred:** expands as explained above; optional TargetPlatform override to
ambient platform configuration. Existing independently deferred Phase 13 APIs
retain their complete audit classifications.

**Not admitted in this slice:** visual counter/counterText/buildCounter. The
other explicitly excluded decorator, selection/context-menu, scroll, restoration,
undo, spell-check and tap-routing surfaces retain their existing individual
deferred/not-admitted classifications; none is newly admitted. No claim that
Phase 13 is complete.

**Verification limits:** composition policy and complete ranges have direct
oracle/widget/native coverage, but these runtime gestures did not exercise a
real CJK composing keyboard. Existing autofill event/pipeline regressions pass;
a live password-manager account/service was not seeded. Native UI evidence is
from simulators/emulators, not physical devices. Custom formatters remain
responsible for their own composition policy, as in Flutter.

