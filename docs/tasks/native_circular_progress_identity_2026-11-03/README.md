# Circular progress: nullable layout identity correction

**Scoped verdict: passed, 3 November 2026.** Compatible CircularProgressIndicator
updates now retain the native progress leaf when padding/constraints are added,
changed or cleared. This is an identity correction, not progress-family or Phase
15 acceptance. Existing experimental admission and native compatibility rules stay
in force.

## Precise inventory

- `packages/natively_widgets/lib/src/circular_progress_indicator.dart`: always
  compose existing Padding → ConstrainedBox → private native leaf. Missing padding
  supplies EdgeInsets.zero; missing constraints supplies const BoxConstraints().
  Validation, field normalization, native configuration and measurement are unchanged.
  Class documentation explicitly includes adding/clearing layout overrides in the
  compatible-update identity promise.
- `packages/natively_widgets/test/circular_progress_test.dart`: record canonical
  mutation batches; add 18 regression cases across both configured platforms.
  Twelve cases cover padding, constraints and combined/independent updates in both
  directions, two cover live direction changes, two cover parent offers, and two
  cover explicit key replacement. Existing ten tests remain.
- `docs/CIRCULAR_PROGRESS.md`: clarify nullable layout update/clearing identity.
- ADR-0046 sizing paragraph: document the stable layout-only wrapper path and
  neutral absent values. This enforces its approved identity/layout rules; it adds
  no architecture, public API, capability or wire amendment.
- This task directory: separate runnable Dart fixture, native mounted drivers,
  reproduction notes, logs, original captures, review boards and manifests.

Existing abstractions inspected:
- StatelessElement/updateChild and native-ID allocation in NativeControlElement.
- Padding/ConstrainedBox widgets and layout nodes, ordinary directional resolution,
  constraints enforcement and LayoutOwner invalidation.
- CircularProgressIndicator's private leaf, typed intrinsic service/cache and
  canonical native snapshot/differ/mutation consumer.
- Existing AppBar subtree hosting and native progress configure/visibility paths.

Reason a new abstraction is necessary:
- None. Both existing layout primitives have neutral configurations. Keeping them
  mounted fixes the reconciliation position without transferring identity or
  changing the reconciler. They introduce no native views.

Ownership analysis:
- Dart owns: immutable properties, keys, structural layout, padding resolution and
  parent constraints/positions.
- Natively owns: the stable private composition, existing element/native-ID
  association, intrinsic requests/cache and canonical mutations.
- Native platform owns: drawing, animation, fitting inside the allocated native
  frame, visibility/attachment and AppBar allocation/interaction.

Platform requirement being satisfied: a compatible layout update must reach the
same live UIKit/MDC object; changing structural geometry is not a request to restart
native animation.
Why existing ownership is insufficient: ownership itself is sufficient. Conditional
wrappers accidentally bypassed ordinary compatible reconciliation. The correction
keeps the existing owners and mechanisms.

## Failing before, passing after

[evidence/dart-before.log](evidence/dart-before.log) records the first 14 new tests
failing against the unmodified widget: NativeNodeId(1) becomes NativeNodeId(2) at
the first absent→set step (including same explicit key). Existing ten tests pass.
The tests were written and executed before the production correction. Four extra
parent/direction checks were then added. The final focused run has **28 passes**:
[evidence/dart-after.log](evidence/dart-after.log).

Expectations use independently specified 20×20 fake native intrinsic metrics and
explicit arithmetic for outer/leaf sizes and offsets. Tests assert identity and
absence of create/delete/remove records after each compatible update, not just
final equality. Odd/even updates concurrently change and clear variants, colors,
value/mode and semantics, verifying those canonical properties on the retained
node. UIKit remains activity for numeric input. Key replacement requires a new
native ID with create/delete records. Parent checks include loose, tight, zero and
small allocations; LTR/RTL checks include absent/set/changed/cleared directional
padding and live direction changes.

Fresh full suites:

| Check | Result | Evidence |
| --- | --- | --- |
| natively_widgets | 1142 passed | evidence/widgets.log |
| natively_layout, including progress/cache/layout invariants | 309 passed | evidence/layout.log |
| natively_ffi, including progress/passive/wire malformed fixtures | 148 passed | evidence/wire.log |
| natively | 135 passed in current concurrent checkout | evidence/natively.log |
| Changed Dart sources and separate fixture analysis | no issues | evidence/analyze.log |

**Separate publication status:** the earlier report's two bootstrap publication
expectation failures are not fixes in this patch. Neither bootstrap assertions nor
publication code was edited by this task. The current concurrent working tree's
assertions expect `Unopened replacement must refill the original ordinary slot
only.`; its fresh full suite passed. This point-in-time result does not attribute
publication work to the progress correction or revise the earlier failure record.

## Mounted native verification

Fresh Android API36 check on existing `emulator-5554`: **1 passed**, real pointer
input activates the separate fixture's Next layout button. Across steps0–18,
registry IDs9/7 and the actual body/bar Java objects remain identical. During
layout-only steps the indeterminate drawable also remains identical. Independent
public MDC construction/measurement establishes default size; explicit48/56
allocations are checked in actual pixels. Native wavy/color/determinate updates
and clearing reach that same object. Native-rendered pixel samples differ170ms
apart at every indeterminate step. Explicit key replacement retires both old
objects and makes their drawables invisible. Logs:
[evidence/android-mounted.log](evidence/android-mounted.log),
[evidence/android-native-observations.log](evidence/android-native-observations.log).

MDC's inherited isRunning describes show/hide animation, not its indeterminate
cycle ([public source](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/progressindicator/DrawableWithAnimatedVisibilityChange.java)).
An initial driver incorrectly used that signal; the final driver checks actual
motion plus drawable visibility/identity. The observation log's `running` label
contains isVisible; it is not an assertion about that inherited isRunning API.
No animation implementation was changed.

Fresh hosted UIKit test on existing iOS26.4 simulator
`21D1D23A-4F67-45D6-8002-4522F9BC3403`: **1 passed**. In-app native UIButton activation
advances Dart state; this is mounted application validation, not a fresh XCUI
pointer campaign. Registry IDs9/7 and ObjectIdentifiers stay identical through
steps0–18. The body remains animating through sampled relayout. The bar's native
visibility governs animation; settled samples require animation. Independent
UIActivityIndicatorView controls establish20×20 medium/37×37 large intrinsic sizes;
explicit48/56 bounds, actual style/color/default restoration, semantics values,
and stop/retirement on key replacement are asserted.
[evidence/ios-mounted.log](evidence/ios-mounted.log) records the final result bundle.

The initial fixture observation sampled one stopped AppBar indicator on the first
RTL update while retaining the same object. It did not record the visibility at
that instant; the exact cause cannot be established from that sample. The final
visibility-aware oracle enforces native suspension semantics plus settled
visibility/animation, preserving ADR-0045's accepted transient-refit contract. The
final run had no logged invisible sample. See the compact
[evidence/ios-initial-observation.log](evidence/ios-initial-observation.log).
No synchronization, forced animation replay or geometry workaround was added.

## Inspected captures and reused evidence

The first UIKit capture exposed fixture content under the native bar. The separate
fixture now uses the existing SafeArea widget; refreshed originals and final tests
are retained. No framework/sample geometry was altered to hide that fixture issue.

Inspected [identity-review.jpg](evidence/identity-review.jpg): default, combined
padding/constraints, RTL and styled native controls in body and AppBar. UIKit large
uses native ticks inside its larger allocation; constrained UIKit does not scale
its spinner. Android AppBar content reflects its native constrained allocation,
which can differ from the standalone native bounds. This identity check does not
expand toolbar fitting admission.
Inspected [motion-review.jpg](evidence/motion-review.jpg): successive native Android
arc positions and UIKit tick phases advance. Boards crop/scale source captures
only; recipes/manifests preserve original hashes. Android motion crops capture
native View.draw output on a transparent bitmap (white board background), not a
new renderer. Original full captures are in evidence/android and evidence/ios.

Reused, not rerun: the prior task's independent MDC/UIKit variant, theme, native
measurement and detached-animation comparisons; pinned Flutter oracle; overflow
accessibility/input, VM reload/restart and navigation/search lifecycle evidence.
See [options evidence](../native_circular_progress_options_2026-11-03/README.md) and
[base evidence](../native_circular_progress_2026-11-03/README.md). Production native
factories, animation/configuration, measurement/cache, transport and AppBar code
are untouched. No fresh iOS27/older-runtime, VoiceOver, overflow, VM reload/restart
or transport campaign is claimed for this correction. Fresh mounted checks start
from compiled application launch. Earlier broader acceptance gaps remain open.

Flutter API verified: complete existing CPI unnamed/adaptive/member audit and
AppBar inventory rechecked; no parameter/classification added by this correction.
Flutter baseline:3.47.2 / Dart3.13.2, revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`; source SHA256
`3227834938a84fcf50ba2f3989231d18a0fdf65d31775abe3ea98e6cf8f46daf`
reconfirmed. Intentional deviations: existing native metrics/animation/semantics,
UIKit numeric activity fallback and Android-only styling no-ops, independent
platform selectors/opposite-platform no-ops, native toolbar behavior and deferred
Flutter painter/controller/adaptive APIs are unchanged.

## Preservation and limits

The Counter library, sample app, owner's Xcode project/test source, publication
assertions and tooling/packaging source were not edited. The mounted UIKit driver
uses a disposable project copy outside the repository. Android adds its driver
through a task-local Gradle init script. Normal generated build outputs changed.
Protected icon_button.dart and project.pbxproj hashes match the initial snapshot
in evidence/source-manifest.json. No device/clone was created, no physical device
was used, and no Python, staging, commit or push occurred.

Native animation continuity here means retained actual controls/drawable, ongoing
native motion and no replacement-induced reset. It does not promise a public,
measurable cross-platform animation phase or uninterrupted animation while native
visibility legitimately suspends an AppBar slot. No new such promise is admitted.
