# Stage 2 — Button label and native disabled state

**Status:** COMPLETE for the owner-approved experimental Button correction.
**Date:** 2026-10-11. **Branch:** `phase/15-theme-adaptive-design`.
No new numbered Phase 15 slice, Material button family or AppBar implementation.

## 1. Approved public contract and compatibility audit

```dart
const Button({
  Key? key,
  required String label,
  required void Function()? onPressed,
});
```

All three constructor entries and corresponding fields are audited: `key`
retains ordinary Widget identity; `label` is a required String; `onPressed`
remains required and null disables. There is no `title` alias, public `enabled`
parameter/getter, child, style or sizing API. This deliberately breaks old
`Button(title: ...)` source usage. Seven canonical-import compile fixtures cover
positive nullable/non-null callbacks and rejection of missing fields, old title,
extra enabled/child and a non-String label.

Flutter API verified: the retained [complete button-family audit](stage_2_button_variants_appbar_dependency_review.md#3-complete-pinned-flutter-button-family-api-audit)
classifies all ten text-family constructors, four IconButton constructors,
ButtonStyleButton and their relevant inherited/style/state members. Actual
nullable callback declarations were rechecked in the pinned source. None of
those Flutter classes is implemented by this correction. The earlier record's
recommendation to keep `title` is superseded only by this explicit owner-approved
rename; its deferred/not-admitted family decisions remain unchanged.

Flutter baseline: **Flutter 3.47.2 / Dart 3.13.2**, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`.
Intentional deviations: Button remains a Natively-specific string-labelled,
finite-tight native leaf. Flutter family content/`.icon` label is a Widget;
this String rename does not admit that content contract. There is no intrinsic
Button measurement, Material style/state facade, Flutter FocusNode integration
or promise of full Dynamic Type/MediaQuery Button typography.

## 2. Existing owners and implementation

Existing abstractions inspected:

| Owner | Reused responsibility / approved change |
|---|---|
| [Button](../../packages/natively_widgets/lib/src/button.dart) | Public label maps to existing native `title`; always emits existing bool `enabled`; includes `onPressed` only for a non-null callback. |
| [NativeControl / NativeControlElement / NativeControlRoot](../../packages/natively_widgets/lib/src/native_control.dart) | Compatible Widget/Element updates, current callback lookup, activity rejection, native ID, projection and removal. No changes. |
| [NativeNode](../../packages/natively_native_model/lib/src/node.dart), [NativeDiffer](../../packages/natively_engine/lib/src/diff.dart) | Existing property/event sets and full/incremental mutations. No changes. |
| [NativelyEngine](../../packages/natively_engine/lib/src/engine.dart) | Existing rebuild/layout/materialise/commit transaction. No changes. |
| [iOS host](../../native/ios/Sources/NativelyIos/NativelyIosHost.swift) | Admit Button bool/null `enabled`; set/reset `UIButton.isEnabled`; existing system-button factory, targets, validation and registry. Non-UIKit test shim gains the same bool storage. |
| [Android host](../../native/android/src/main/kotlin/com/natively/android/NativelyAndroidHost.kt) | Admit Button bool/null `enabled`; existing `View.isEnabled` setter, framework Button factory, listeners and registry. |
| Existing Counter and test infrastructure | One shared [Dart entrypoint](../../examples/counter/lib/button_demo.dart), dedicated private widget classes, mounted UIKit inspection/external XCUITest and Android public-runtime instrumentation. |

Reason a new abstraction is necessary: **none in production**. Private demo
widgets and focused test fixtures use the existing owners. No scheduler, event
epoch, native view type, rendering path, measurement path or ABI field is added.

Ownership analysis:

- Dart owns immutable label/callback configuration and explicit finite layout.
- Natively owns retained reconciliation, latest-callback/activity dispatch,
  desired property/event projection and the single mutation commit.
- Native platform owns the real control, disabled appearance, touch feedback,
  native focus and accessibility, plus existing page presentation.

Platform requirement being satisfied: null callback must disable the retained
control and remove its press listener. Apple's [UIControl.isEnabled](https://developer.apple.com/documentation/uikit/uicontrol/isenabled)
and Android's [View.setEnabled](https://developer.android.com/reference/android/view/View#setEnabled(boolean))
provide the native state mapping; actual input is independently verified below.
Why existing ownership is insufficient: it is sufficient; only Button's
configuration and the two existing host allowlists needed extension.

Enabled → disabled commits `enabled=false` and unregisters the event; disabled
→ enabled commits `enabled=true` and registers the current callback. Callback
replacement while enabled updates Dart's latest lookup without a native batch.
Label-only changes update `title`. Compatible updates create/delete no views.
Existing editor enabled semantics and atomic rejection of invalid batches remain.
Native null reset remains enabled=true; Button itself always emits a bool.
Root NATE v3/192 bytes, route NATE v2/176 bytes and mutation ABI v5 are unchanged.

## 3. Active migration and preserved boundaries

The [migration inventory](stage_2_button_label_disabled_evidence/call-site-migration.json)
records **133 Button arguments in 40 tracked Dart files**: Counter examples,
bootstrap/widget tests, mutation/native-integration fixtures and benchmarks.
Migration used syntax-tree Button arguments, not a global `title` replacement.
Their call-site diffs contain `title:` → `label:` and one formatter-required
terminal newline in `navigation_runtime_main.dart` (also absent in its entry
baseline). The two existing Counter projection fixtures additionally expect the
new explicit `enabled=true` property in the initial batch and snapshot; their
subsequent single-text-property update and identity assertions are unchanged.
Native transport names, unrelated
widget titles, frozen historical examples/evidence and ignored concurrent
navigation/signup sources remain untouched. The CLI's generated Counter source
comes from these migrated files; no separate Button template was invented.

The [file manifest](stage_2_button_label_disabled_evidence/changed_files.json)
lists exact production, test, migration, demo, current-contract and evidence paths.
Earlier accepted Phase 15A–15E records/evidence are preserved, not rewritten or
rerun. AppBar remains blocked on native item hosting. Widget-child variants,
native chrome, overlays and Stage 3 are not admitted. ADR-0036 remains
Proposed/BLOCKED. Historical API 37 ANR and sheet-dismissal overflow remain outside
this task. No accepted ADR, dependency, SDK floor, layout/navigation owner or ABI
contract changes.

## 4. Finite acceptance and independent evidence

| Requirement | Existing layer / result |
|---|---|
| Exact public fields and required nullable signature; old/extra parameters rejected | Canonical public API fixtures: 2 Dart cases, seven compile fixtures. |
| Enabled/disabled/enabled, latest callback, no stale disabled dispatch, callback-only empty batch, label-only property, retained key/Element/State/native ID | New deterministic Button state test; finite-tight rejection is a second case. |
| Full/incremental equivalence, property/event-only mutations, one canonical commit, covered-route activity rejection | Same deterministic engine/materialisation test, using the existing independent full diff as comparison. Existing native-controls cases retained. |
| Button bool/null admission, wrong types/controls rejected atomically, editor semantics unchanged, listener lifetime and identity | 2 focused iOS host tests and 2 Android host tests, all passing. macOS Swift shim tests do not establish UIKit interaction. |
| Actual disabled touch suppression, current callback exactly once, native label/accessibility and sibling/parent identity, covered page, removal cleanup | One shared Counter flow on each platform: paired iOS mounted/external tests and one Android instrumentation test, all passing. |
| Finite fitting and uncovered hits at one larger-text setting | Within those same flows: iOS XXXL category and Android scale 1.3; measured actual target/ancestor/window bounds, no keyboard or overlapping slots. No extra configuration matrix. |
| Existing architecture/ABI/hygiene | Architecture: 12 packages/0 violations. Hygiene: six suites/0 violations. Six canonical ABI golden cases pass. |
| Source, documentation and preservation | Canonical formatting, affected analysis, local links, whitespace, exact changed-file hashes, checksum integrity and entry-snapshot preservation checks pass. |

**15 distinct focused Dart cases pass**: 4 new API/state cases, 9 existing
native-control cases and 2 affected Counter projection fixtures. Those last two
are deterministic Dart tests despite their native-integration directory names;
they do not provide platform interaction evidence. The four new cases were
rerun after a null-aware map-element lint correction and are counted once.
That final spelling retains the
same emitted callbacks/properties exercised in the native runs. No unchanged
platform flow was repeated for a Dart syntax-only correction.

iOS: iPhone 17 Pro, iOS **26.0 / 23A343**, arm64 simulator
`A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B`. Mounted
`RunnerTests.testButtonLabelDisabledMountedInspection`: **1/0**, 52.735 s.
External `ControlTests.testNativelyButtonLabelDisabled`: **1/0**, 38.821 s.
These form one real touch flow, not two independently driven demos. Eleven
mounted phases retain native ID 7 until removal. `isEnabled`, native
`.notEnabled` accessibility trait and registration track null/non-null callbacks.
Frame remains `[20,152,362,72]` in the visible root; parent-local identity/frame
checks respect UIKit-owned presentation movement. The larger category is
`UICTContentSizeCategoryXXXL`; existing system-button font remains 15 points.
Saved label fitting reaches 42×18 within 362×72. No automatic Dynamic Type Button
font mapping is claimed. Ten screenshots and native JSON are retained.

Android: Pixel 9 Pro API **36**, arm64-v8a, 16 KiB Google APIs Play Store image,
AVD `Natively_Phase15E_Pixel9Pro_API36_Control_20261011`, `emulator-5562`.
`CounterAcceptanceTest.buttonLabelDisabledPublicDemo`: **1 test / 0 failures**,
**10.387 s**; transcript proves method entry. Native ID 7 and bounds
`[60,426][1220,642]` pixels stay retained. Font scale 1.3, actual text size 56 px,
text height 76 px inside a 216 px control. Native accessibility text changes
Save → Saved and enabled state follows the callback. Seven native samples,
removal screenshot and log are retained; Dart counters end Old=1/New=2.

Independent Android health: boot complete, responsive ADB, Settings launch/input
and UI dump before Counter; host 58 GiB available and memory-pressure free value
47%. Emulator 37.2.12.0, existing `-gpu auto` launch; actual SurfaceFlinger
reports ANGLE/Vulkan SwiftShader. No renderer changes or emulator reboot. Exact
image/fingerprint/configuration and diagnostics are in the evidence directory.
Original text settings (Android 1.0, iOS large) were restored after both runs.

Whole-workspace analysis has two pre-existing unused-variable warnings in
ignored `example/navigation/lib/src/pages/auth/signup/signup.page.dart`.
That file is byte-preserved. Affected widgets/public package, root tests,
benchmarks and Counter analysis each report **no issues**. This is not a claim
that whole-workspace strict analysis passes. Existing unrelated Swift/Xcode
warnings are retained in build logs.

## 5. Failure history, stopping conditions and completion

Tests first exposed the old constructor/validator. The initial native Swift
build then exposed the non-UIKit UIButton shim's missing enabled storage; the
shim was corrected and both host cases pass. The initial migration utility used
an older analyzer AST type; it was corrected to the installed NamedArgument API
before applying the recorded migration. Early public test loads failed until
active callers were migrated. Initial full analysis found a null-aware-element
lint in the new callback map; its equivalent spelling and four affected cases
now pass. These intermediate failures are not counted as acceptance passes.
An affected-example format check also found that pre-existing missing final
newline; the formatter added it without changing widget composition.
See [evidence index](stage_2_button_label_disabled_evidence/README.md) for exact
commands and retained transcripts.

Acceptance stops here: approved experimental Button label/disabled mapping is
complete. Both real runtime flows and the scoped gates pass. No new owner,
intrinsic measurement, non-retained identity or ABI problem was encountered;
no additional architectural decision is required for this correction.
No staging, commits, push, reset or work discard occurred. AppBar/content
variants and ADR-0036 require their own future approval.

## 6. Retained-update follow-up — 2026-10-12

Owner request: reproduce the reported generic Button re-rendering in the current
public runtime before changing production code. The preceding completed
TextButton foreground/implicit-overlay correction was checkpointed locally as
`1c3268991679711c04dbc07cee7cac23fe5e0739`. This follow-up does not reopen that
acceptance, introduce a Button variant, or begin ADR-0037 H4.

**Outcome: native recreation was not reproduced on either platform.** No
framework or native-host production change was made. The public demo adds
repeatable Save/Saved toggling, callback-only replacement and a delayed label
update during a genuine held press. Existing private widget-class composition,
keys and finite Button constraints are preserved. Focused regressions exercise
these interactions rather than replacing the earlier completed programme.

Existing abstractions inspected:

- `Button` owns immutable label/enabled/callback configuration.
- `Element.updateChild` and `NativeControlElement` retain compatible Elements,
  native IDs and current callback dispatch.
- `NativeDiffer` emits retained property changes through the existing mutation
  pipeline; callback replacement with unchanged event registration emits no
  native mutation.
- Existing UIKit and Android generic Button factories/setters update the same
  `UIButton`/`android.widget.Button` objects. Label changes use the existing
  `title` property; enabled changes use the existing native setters.

Reason a new abstraction is necessary: none. Dart owns application configuration
and setState; Natively owns compatible reconciliation/property publication;
UIKit/Android own native press feedback. Existing ownership is sufficient, and
no scheduler, rendering path, interaction state machine or ABI change is needed.

Focused evidence (diagnostics remain outside the repository under
`/tmp/natively-button-retained-20261012/`):

| Layer | Result | Independent observation |
| --- | --- | --- |
| Dart `button_state_test.dart` | 3 tests passed | Real setState/engine flush; eight label/sibling changes retain Element, State, native IDs and frames, with no create/delete. Unchanged parent and callback-only changes yield empty batches; disabled dispatch and current callbacks remain correct. |
| iOS mounted inspection plus genuine XCUITest input | One paired flow; each test 1/0, 97.842 s and 71.061 s | iPhone 17 Pro, iOS 26.0/23A343, arm64. Native ID 7, UIButton pointer `0x00000001043378b0`, parent and frame `[20,152,362,72]` retained throughout 5,753 display frames; zero identity/detachment/control-visibility failures. Nine label transitions, 204 highlighted frames, held update, release and real drag-out cancellation observed. |
| Android public-runtime instrumentation | 1 test / 0 failures, 12.385 s | Pixel 9 Pro/API 36, arm64 16 KiB Google APIs Play Store image; AVD `Natively_Phase15E_Pixel9Pro_API36_Control_20261011`, emulator-5554, automatic graphics/ANGLE SwiftShader. Native ID 7, actual View object identity hash 187583254, parent and bounds `[60,426][1220,642]` retained; 528 frames, zero invalid frames, 134 pressed frames. Actual TextView layout labels, enabled state, current callbacks, held update and input cancellation asserted. |

Recordings and contact frames were visually inspected on both platforms:
Save/Saved changes retain the control geometry and native feedback, with no
control remount or subtree flash. UIKit title presentation can fade while the
system button remains highlighted; this is distinct from control recreation.
The first display-frame observer may see the old titleLabel text before UIKit
lays out its newly assigned normal title. Settled input checks verify the actual
rendered new label; no synchronous titleLabel or constant title-opacity promise
is introduced. Neither native run claims keyboard-focus transition coverage.
Both flows finish with Old=1/New=3 and cancelled contact adds no activation.

The first Android attempt entered the test but failed before its first tap:
a **Settings isn't responding** window covered Counter, so the measured target
lacked window focus. Earlier unrelated system-app ANRs were recorded. That
attempt is not a Button failure or a passing result. After the interrupted
emulators closed, a bounded fresh boot of the same existing API 36 AVD preserved
its data and used automatic graphics. Boot completion, a rendered responsive
Settings window and foreground state were checked before the passing Counter
flow. No host/SDK/dependency or production change compensated for the environment.

Affected Dart analysis/formatting, Android instrumentation compilation and Git
whitespace checks pass. Prior completed evidence is retained rather than rerun.
Unrelated `.gitignore`, the pre-existing Phase 15E emulator-log change and
navigation work remain untouched. New demo/test/record edits remain uncommitted.

Flutter API verified: the existing complete button-family inventory is reused;
this follow-up leaves the Natively-specific `Button(label: ...)` public contract
unchanged. Flutter baseline: 3.47.2 / Dart 3.13.2. Intentional deviations: the
existing finite-tight, string-label generic native Button contract remains; no
new Flutter Material button-family compatibility or focus guarantee is claimed.
Stop after this verification; no production correction is justified by these
results.
