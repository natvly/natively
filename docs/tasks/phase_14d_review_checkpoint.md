# Phase 14D review checkpoint — 7 October 2026

This is a review of the completed Phase 14D implementation and its current
uncommitted verification repairs. It does not change the approved phase status:
14A, 14B, 14C and 14D are COMPLETE; 14E is NOT STARTED; Phase 14 remains IN
PROGRESS.

## Review boundary and findings

- Preceding completed implementation checkpoint: `07a5dc6` (`feat(navigation):
  complete Phase 14C router and location resolution`). The two subsequent
  committed changes, `799b761` and `815686c`, record the Phase 14D policy
  proposal and its acceptance. Reviewed HEAD: `815686c` on
  `phase/14-navigation`.
- At the start of this review there were no staged changes, 37 modified tracked
  files and eight relevant untracked files. The implementation, native-fixture
  and verifier repairs remain in that worktree; this report is its only
  intentional review edit. No concurrent change to the reviewed files was
  observed. The final Git status must be checked again before any commit.
- **Actionable findings: none confirmed.** No demonstrated bug or strongly
  supported code-level defect emerged from this scoped review. This is not a
  claim that every native gesture, device configuration or policy combination
  was rerun here.

## Source and contract reviewed

The review compared accepted ADR-0030 and ADR-0031 (including the final owner
amendments) with the Phase 14D audit, acceptance matrix, roadmap, navigation
record, API audit and experimental supported-surface record. It traced
`Router` matching and nullable-string policy through the scoped `Navigator`
request, revision/generation validation, existing transaction queue, native
preparation and settlement, deferred result binding, release and disposal.

The public route guard receives immutable `NativeRouteState`. The application
example uses an unannotated Account declaration, `NativeApp.router`,
`Navigator.of(context).pushPath<_AccountResult>('/account')`, auth notification
without continuation plumbing, and an Account pop returning the typed value.
The public exports retain `refreshListenable` and `reevaluateRoutes()`; there is
no public continuation API. Initial admission and redirected retry share final
leaf result-type validation. A broad unannotated declaration does not reject a
typed request prematurely; the actual popped value is checked against the
caller's type. A concrete incompatible declaration fails before preparation.

The private routed-result request stays unbound while Login or an intermediate
redirect is current. On successful final admission, the committed-transaction
callback binds it once to the intended real route's ordinary `popped` Future
before route lifecycle callbacks. Successful committed departure abandons an
unbound request; a merely started, failed or cancelled competing operation does
not. Retry errors after a redirect commit preserve the pending caller request.
Retirement, session replacement and stale policy results have terminal and
identity checks. Alternative `RouterDriver` implementations enter this same
Navigator machinery without receiving private result state.

Both native adapters were reviewed for the accepted one-transaction incoming
page plus terminal overlay shape. The real Premium page is the Buy sheet's
presenter. The Android host stages and publishes the incoming Fragment and
Material sheet; the iOS host uses the incoming UIKit page controller as the
presenter. The native ABI did not change. Native Back, overlay dismissal and
retained presenter input remain native-host responsibilities. The matching
tests cover equivalent nested `buy` and `/buy` declarations, canonical paths,
parameters and ambiguity without accepting malformed input locations.

The verification repair review covered ABI-v5 golden headers (with malformed
and legacy rejection still asserted), macOS native-library output discovery and
required-symbol validation, UIKit compile boundaries, package test working
directories, and the XCTest sheet fixture's same-process reset/release. The
historical failed combined XCTest invocation remains recorded as failed; the
corrected fixture has passing evidence in both test orders. No assertion was
removed or skipped to make that result green.

## Verification and limits

Fresh on this reviewed worktree:

- `bash tool/verify.sh` passed all stages in 53.14 seconds: dependency
  resolution, formatting, strict analysis, module boundaries, hygiene, macOS
  native test-library build, root architecture tests, conformance harness and
  all 11 package test suites. The verifier reports suite outcomes, not an
  aggregate individual-test count.
- `dart run benchmark/run_all.dart` completed successfully. Its iOS transport
  section selected the debug macOS Swift stub from discovered build output,
  verified `natively_ios_navigation_epoch` and ABI v5, and ran measurements.
  Native-library preparation occurred before the measured transport intervals.
  These are macOS host/FFI measurements, not iPhone rendering measurements.

Retained, not rerun in this review: the Phase 14D acceptance record's 552
`natively_widgets` tests, 53 canonical `natively` tests, Android 16 API 36
policy runtime test (1/1), iPhone 17 Pro iOS 26.0 policy runtime test (1/1),
affected Android JVM/native and UIKit checks, and the same-process sheet suite
in both orders (four tests per order). Their exact commands, fixtures,
pass/fail/skip counts and evidence boundaries remain in
`phase_14d_policy_implementation_acceptance.md`. Mounted injected-protocol
tests are not relabelled as external gestures or physical-device evidence.
No simulator, emulator or physical-device run was added solely for this review.

The earlier benchmark symbol-lookup failure was real and is retained in the
benchmark follow-up history. Its current repair is **resolved on this worktree
with a fresh full benchmark run**. This result depends on committing the shared
native-library helper; the passing repository verifier alone would not have
established benchmark success.

## Proposed owner-authorised checkpoint scope

Nothing was staged or committed by this review. The proposed order keeps both
candidate commits buildable and makes their shared dependency explicit:

1. `feat(navigation): checkpoint completed Phase 14D policy routing` — include
   the current Phase 14D source, public exports, policy example, native adapter
   changes, affected tests and fixtures, verification repairs, and completion
   records: `docs/ROADMAP.md`, `docs/SUPPORTED_SURFACE.md`,
   `docs/adr/0030-router-location-and-driver-contract.md`,
   `docs/adr/0031-router-policy-and-redirect-continuation.md`,
   `docs/adr/README.md`, `docs/tasks/phase_14_api_audit.md`,
   `docs/tasks/phase_14_navigation.md`,
   `docs/tasks/phase_14d_policy_preimplementation_audit.md`,
   `docs/tasks/phase_14d_policy_implementation_acceptance.md`, this review
   report, `example/counter/lib/navigation_public_main.dart`,
   `example/counter/lib/navigation_policy_main.dart`, all currently modified
   `packages/natively*` files and their four new policy/public-export tests,
   the currently modified `native/android`, `native/ios`,
   `example/counter/android`, `example/counter/ios`,
   `test/abi/fixtures/golden_batches.json`,
   `test/native_integration/ios_vertical_slice_integration_test.dart`,
   `tool/flutter_navigation_oracle/test/navigator_test.dart`,
   `tool/verify.dart`, `tool/native_ios_library.dart`, and
   `test/tool/native_ios_library_test.dart`. The helper belongs here because
   the Phase 14D verifier now imports it; omitting it would break this commit.
2. `fix(benchmark): discover and verify the native iOS transport library` —
   include `benchmark/ios_transport_benchmark.dart`, `benchmark/README.md`,
   and `docs/PERFORMANCE_ARCHITECTURE.md`. This follow-up depends on the helper
   in commit 1 and is separately verified by the fresh full benchmark run.

This scope includes every relevant untracked source, test and acceptance file.
There is no identified unrelated source change. Exclude generated Swift/Dart
build products, temporary logs, local benchmark output and credentials. Recheck
status and the exact staged diff before an owner-authorised commit; do not
silently include any new file appearing after this review.

The Phase 14D candidate and the complete current worktree are review-ready at
this source state. The benchmark follow-up is also review-ready, provided the
shared-helper commit precedes it. This review is not commit authorisation.

REVIEW CLEAR — READY FOR OWNER-AUTHORISED CHECKPOINT COMMIT
