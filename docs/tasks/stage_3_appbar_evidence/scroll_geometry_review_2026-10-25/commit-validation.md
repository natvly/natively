# Scoped geometry / Scaffold / AppBar commit validation — 2026-10-25

## Review and source boundary

Reviewed the remaining patch against base `ef562f8a1d22bf859a58a7c45ec5fa026c8ec9e7`.
Validated it in an isolated detached checkout containing only the scope below,
not the owner's modified counter example or the other physical-measurement file
changes. No new production fix was needed during this review. Corrected one
stale ABI-v5 comment to match the repaired v6 test vector.

### Included file / hunk inventory

- `native/android/.../NativelyScrollView.kt` and both Swift branches in
  `native/ios/Sources/NativelyIos/NativelyIosHost.swift`: capture the live logical
  offset at outer batch entry; use that baseline for relative correction targets;
  clear it at outer batch completion. This is the earlier **geometry-baseline**
  fix, separate from the already committed pending-destination translation.
- `native/android/.../NativelyAndroidHost.kt`: begin a scroll batch before applying
  geometry properties; report both requested and allocated body dimensions.
- `native/android/.../NativelyAppBarEnvelope.kt`: retain incoming body width/height
  through insertion and reattachment; validate both against native allocation.
- `packages/natively_widgets/lib/src/{scaffold,app_bar_envelope,app_bar}.dart`:
  preserve the logical body slot through standard/medium/large transitions,
  switch only native containment, and discover the enabled envelope through the
  stable logical wrappers. No public API change.
- `packages/natively_widgets/test/app_bar_envelope_test.dart`: state, Element and
  native-child identity retention across repeated mode transitions; existing
  geometry/admission coverage retained; widget-class fixture extraction.
- `examples/counter/android/app/src/test/kotlin/com/natively/android/NativelyAndroidHostTest.kt`:
  real property-before-correction ordering across axis/reverse/direction/sign;
  real create → setFrame → insert and reattachment; intentional mismatch.
- `native/ios/Tests/NativelyIosTests/NativelyIosTests.swift`: real mutation-order
  correction matrix; repair eleven stale literal wire headers.
- `native/ios/Tests/NativelyIosTests/NavigationWireTests.swift`: repair two literal
  headers and their version comment. Test data only; decoder unchanged.
- `examples/counter/android/app/src/androidTest/kotlin/com/natively/android/AppBarCollapseAcceptanceTest.kt`:
  compare body and MDC geometry with recorded Dart-requested dimensions.
- ADR-0018, ADR-0042 and the current task record: these narrow corrections and
  their validation/limits. This evidence directory retains the initial run,
  the prior Fold excerpt, and this fresh validation.

Excluded and preserved: `examples/counter/lib/icon_button.dart`, four local
physical-clamp evidence differences, ignored `examples/navigation`, generated
assets/caches/build products and full local build logs.

## Fresh checks on the isolated scoped tree

| Check | Result |
| --- | --- |
| `dart test`, natively_widgets | 947 passed |
| `dart test`, natively_layout | 292 passed |
| `dart test`, natively_engine | 105 passed |
| `dart test`, natively_framework | 55 passed |
| `dart test`, natively | 110 passed |
| Root `dart test test/tool` | 34 passed |
| `dart analyze` on the five packages above | No issues |
| Full SwiftPM Xcode scheme NativelyIos, iOS 27.0 | 157 tests, 1 skipped, 0 failures |
| Full SwiftPM Xcode scheme NativelyIos, iOS 26.4 | 157 tests, 1 skipped, 0 failures |
| Android `testDebugUnitTest` | 232 tests, 0 failures |

The iOS skip is the non-application runner's unavailable system pasteboard read.
These runs include the geometry/correction and existing interaction-protection
regressions. Expected correction positions come from independently reasoned
physical/logical coordinates; expected identity is the previously retained
instance; the body mismatch test deliberately supplies an inconsistent width.

Android's first isolated run had 231 passes and one AppBar glyph rejection.
The disposable setup synced assets before resolving the counter package, so the
font manifest was empty. After dependency resolution, the existing asset-sync
routine generated the Material font manifest and the full suite passed. No
source/test assertion change was made for that failure.

[Fresh result excerpts](commit-validation.excerpt.log). Full build logs and result
bundles are local only, **not included in Git**:
`/var/folders/x4/4pgtj8zd6_595_nccwcd4h_00000gn/T/natively-geometry-commit-50_av18j/`.

No new visual run was needed for a review/documentation-only follow-up. The
[Fold excerpt](fold.excerpt.log) is the prior four-flow run (59.327 s); it is
not a fresh run on the isolated commit tree. No physical device was used here.

## Ownership / abstraction report

Existing abstractions inspected:
- Native host batch boundaries, logical/physical mapping, relative correction and
  prepared-window admission on both hosts.
- Scaffold logical slots, native-container registration, AppBarEnvelope and MDC's
  existing body allocation/mismatch diagnostic.
- Existing native wire vectors, host regression tests and Fold acceptance flow.

Reason a new abstraction is necessary:
- None. The fix extends existing batch/slot/envelope responsibilities. The stored
  pre-batch baseline is ordinary batch geometry state, not a new interaction
  classifier, queue or coordination lifecycle.

Ownership analysis:
- Dart owns: structural dimensions, logical widget/Element/State identity, and
  the relative correction produced after measured row geometry changes.
- Natively owns: applying that correction in the batch's original coordinate
  system, preserving logical identity while changing native containment, and
  validating the supplied body dimensions.
- Native platform owns: active scrolling/momentum and MDC's approved collapsing
  bar height/body position. Existing interaction protections remain intact.

Platform requirement being satisfied:
- Reversed/RTL mapping depends on extent; a relative correction must not count
  the same extent change twice. MDC must receive and validate Dart's requested
  body size. Changing chrome must not reset a semantically retained body.

Why existing ownership is insufficient:
- Ownership itself is sufficient. The implementation captured its baseline after
  geometry changed, replaced a logical Scaffold path, and lost requested size
  during insertion. These corrections enforce the accepted contracts; they do
  not add ownership exceptions or change ABI/mutation semantics.

Flutter API verified:
- No API added or broadened. Reviewed Scaffold retention and existing AppBar
  title-size admission against the accepted Natively reconciliation/ADR-0042
  contracts; no new Flutter rendering-compatibility claim is made.
Flutter baseline:
- Existing pinned Flutter 3.47.2 audit remains authoritative; not re-extracted
  for this internal correction.
Intentional deviations:
- Existing experimental native AppBar/envelope contract remains unchanged.

## Remaining limits

- Real-touch stateful body retention during an in-place AppBar mode switch has
  Dart/native-model coverage, not a new hosted acceptance run.
- The full deferred Fold acceptance matrix (IME, folded posture, navigation and
  other device configurations) remains open as recorded by ADR-0042.
- No physical-device acceptance or display-performance measurement here.
- Asynchronous indicator clamp lag, the two unresolved physical recording blanks,
  and broader synchronous preparation are not resolved by this commit.
- Phase 15 remains open. The scoped commit is authorized; no push is authorized.
