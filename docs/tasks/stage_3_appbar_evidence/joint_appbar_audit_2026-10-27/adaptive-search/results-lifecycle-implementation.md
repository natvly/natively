# Search results disposal — implementation checkpoint, 2026-10-29

The approved disposal and bounded hidden-cleanup slice is implemented. Targeted
full-Dart application checks pass on Android API 37 and iOS 26.4/27.0. This is not
complete adaptive-search acceptance, a full-suite green claim or Phase 15 closure.
The historical automated publication failure and ordinary-Column restriction remain
separate; this change does not claim to resolve them.

## Subsequent query/retention slice

Owner-approved optional retention and automatic query composition are now implemented
experimentally. This report remains the default-disposal checkpoint; its passing
completion, lease and scene-backed evidence is reused. See the [new matrix](query-retention-implementation.md)
for fresh query/retention checks and explicit remaining gaps.

## Confirmed cause and correction

The retained earlier iOS 26.4 failed run did invoke normal Dart dispose and remove
its listener. Its next native batch failed with -28 because UIKit legitimately
removed the dismissed results root from its window. The displayed count was stale,
not evidence that State.dispose failed. Both real-scene opening-reversal runs had
the same cleanup rejection. The [original traces](results-lifecycle/ios264-normal-close-cleanup.txt)
and failed transition evidence are preserved, not replaced by successful reruns.

[ADR-0026's approved release-only proof](../../../../adr/0026-coherent-native-replacement-publication.md#accepted-amendment--completed-hidden-search-results-cleanup-2026-10-29)
now admits only the exact retired ordinary lifetime under its associated measured
search root after actual completed native dismissal. The native hold retains the
owner/root/subtree association and completed-release authority and revalidates them
before effects. Candidate must be zero, extra exits empty and STAGE empty. PUBLISH
allows only exact retired-subtree unregister/remove/delete effects. Ordinary
attachment, interaction, baseline, overlap and phase restrictions remain. Release
is not drawable evidence. ABI 8 bytes are unchanged.

Independent `searchResultsReleasePublication` capability 1 is required alongside
search 1 and results-lifecycle 1 before feature effects. Missing/unknown capabilities
reject incompatible host transport, independently of OS availability. Both native
exports, bindings, context/service/cache metadata and shared event contract agree.
No concrete live Dev transport exists here; shared metadata/byte checks do not prove
live Dev integration. See the normative [wire contract](../../../../FFI_ABI.md).

Results unmount by ordinary reconciliation: dispose once and remove owned listeners.
The native search/editor, results container and measured presentation root survive.
Fresh State and descendants mount on reopening, including unchanged keys and bounds.
Cancelled dismissal retains results; an opening that actually completes hidden
releases them independently of public active notifications. Geometry, keyboard
visibility and close requests cannot authorize release.

Before OPEN, the accepted same-slot normalization uses the existing replacement
publication. After OPEN, fresh native projection stays outside the release hold;
exact PUBLISHED settles old cleanup, then ordinary reconciliation publishes fresh
content. There is no supersession, delayed native activation, results-ready protocol,
queue, timer or new coordinator. A later dismissal's authority is not consumed by
the earlier hold. Abort/rejection preserves old projection and unconsumed authority.

Final review also found that release tokens strongly retained captured child views
after native registry deletion. Tokens now capture those descendants weakly and
clear their capture on consumption. The registry and publication hold remain the
strong owners until normal removal completes; neither a consumed token nor a later
unconsumed dismissal proof keeps an already-deleted lifetime alive. No native
search/control replacement or additional lifecycle machinery was introduced.

## Precise inventory for this follow-up

The checkout contains substantial earlier uncommitted adaptive-search work. This
inventory identifies the current completion, not every hunk in those files.

| Existing owner / files | Change in this completion |
| --- | --- |
| `native/ios/Sources/NativelyIos/NativelyAppBarSearch.swift`; Android `NativelyAppBarSearch.kt` | Completed-release root/subtree association, weak descendant capture and exact consumption; native completion/retired-callback checks retained |
| iOS `NativelyIosHost.swift`; Android `NativelyAndroidHost.kt` | Bounded release-only OPEN/STAGE/PUBLISH proof, exact effects and pre-effect revalidation; ordinary drawability unchanged |
| Android `NativelyMeasurementHost.kt`, JNI `natively_android_jni.cpp`; iOS measurement host | Independent release capability export/metadata |
| `packages/natively_layout/lib/src/intrinsic_measurement.dart`; `natively_ffi` bindings/measurement transport/decoder; `natively/lib/src/ffi_measurement_service.dart` | Preserve independent capability in immutable context, equality/hash/copies and service; no record-byte change |
| `packages/natively_widgets/lib/src/app_bar_search.dart` | Admission of all three capabilities; existing lifecycle reconciliation and per-lifetime transparent DecoratedBox reused |
| `packages/natively_widgets/lib/src/native_control.dart` | Original-slot proofs and bounded fresh-projection exclusion for an already-open exact search cleanup; no general opened replacement |
| `packages/natively/test/bootstrap_test.dart` | Full-bootstrap before-OPEN and OPEN/STAGE/PUBLISH reopening tests, both platform contexts and repeated cycles |
| widgets search/ordinary-slot tests; FFI wire/context tests | Capability rejection, malformed lifecycle events, disposal/listeners, retained roots/fresh descendants, negative ordinary-slot and acknowledgement/recovery cases |
| iOS `NativelyIosTests.swift`; Android `NativelyAndroidHostTest.kt` | Release-only positive/negative phase tests, actual registry deletion, stale authority, overlap, active-control rejection and recovery |
| `search_results_lifecycle_acceptance.dart`; `SearchResultsLifecycleAcceptanceTest.kt`; `tool/ios_navigation_control/ControlTests.swift` | Separate full-Dart disposal fixture/drivers; normal/reversed opening, rapid reopen, async/current callbacks, controller replacement and identity assertions |
| `tool/src/ios_acceptance_selection.dart`; `test/tool/ios_acceptance_selection_test.dart` | Classify two existing isolated native-host publication regressions as native tests, with focused classification coverage; neither requires a Dart fixture |
| `SearchDartLifecycleAcceptanceTest.kt` | Main-thread atomic replacement/root observation fixes an off-main theme-reconstruction observation race in the driver |
| ADR-0026, ADR-0044, FFI_ABI, RECONCILIATION, SUPPORTED_SURFACE; this directory | Approval, precise contract, public disposal semantics, scoped evidence and remaining limitations |

The earlier lifecycle event, empty measured root, immutable ABI-8 manifest, search
removal handoff and presentation-root geometry corrections remain intact. This
completion does not redefine their unrelated semantics. No owner example or Xcode
project changes were made.

## Fresh validation

All live runs below are **debug simulator/emulator** checks, not performance data.
The [manifest](results-lifecycle/hidden-cleanup-manifest.json) identifies fixtures,
runtimes, raw local recordings and image sampling. [Concise log excerpts](results-lifecycle/hidden-cleanup-validation.txt)
are retained; full logs/results/recordings remain local outside Git.

| Check | Actual result | Evidence and scope |
| --- | --- | --- |
| Search + ordinary-slot Dart regressions | 26 passed | Real dispose/listener removal, same bounds, cancelled/reversed lifecycle, controller/hidden updates, capability errors, negative normalization and exact acknowledgement |
| FFI/context capability checks | 18 passed | Missing/unknown release capability, metadata/copies and unchanged wire compatibility; not live Dev |
| Original full-bootstrap coalesced reopen | 2 passed after correction | Both platform contexts; original 2 failures retained |
| Full-bootstrap phase/repeat matrix | 8 passed | Reopen after OPEN before STAGE and after STAGE before PUBLISH; repeat false/true × both platform contexts; actual resolver, no bypass |
| Android search native unit tests | 5 passed | Existing search lifecycle/native interaction tests affected by this completion |
| Native release-only guard test | 1 passed per iOS runtime, 1 on Android | 7 iOS / 8 Android ordering branches; exact deletion, root/editor retained, stale/foreign proof, invalid candidate/STAGE/extra effects, overlap, revision, abort/recovery, association/teardown, later dismissal token, active control and duplicate publication |
| Final reference-retention regressions | 2 passed per iOS runtime; Android guard passed | Consumed proof clears captures; independent iOS weak-lifetime check confirms detached descendants deallocate after temporary UIKit references drain |
| Test selection/classification | 28 passed | Two root tool files; native entry/exit tests correctly classified, no tests excluded |
| Existing retirement-lease owner | 1 passed | Configured content remains frozen during native retirement; distinct from the missing cleanup-specific lease negative |
| iOS 26.4 full-Dart disposal application | 1 UI flow passed, 41.976 s | Normal close/reopen, reversed opening finishes hidden, rapid completed-close reopen, async query, current callback once, retained controller replacement, final mounted=disposed=5/listeners=0 |
| iOS 27.0 same full-Dart flow | 1 passed, 46.341 s | Same outcomes; no assumption based on 26.4 |
| Android full-Dart disposal application | 1 flow passed | 3 normal cycles, actual registry cleanup/root retained/fresh IDs; active/hidden theme, SHOWING reversal; rapid reopen, controller replacement/current callback, final mounted=disposed=6/listeners=0 |
| iOS page/sheet owner removal | 1 flow passed per runtime | 10 combinations each: page/sheet × remove/theme/opening/closing/cancellation, surviving page usable, keyboard visible in editing removal; 123.882 / 122.277 s |
| Android page/sheet owner removal | 1 flow passed | 8 page/sheet combinations with actual Dart removal during native/theme lifecycle |

Native tests establish registry/registration removal on iOS; the application UI
separately establishes disposal/listener cleanup and usable transitions. Android's
application test also reads the actual registry. The exact phase races are
**deterministic bootstrap + native** coverage, not phase-instrumented application
recordings. No fresh real-gesture cancelled-dismissal trial is claimed: its existing
native/widget evidence is reused. The explicit new negative native tests exercise
overlap and active-control rejection. At this original checkpoint a dedicated
hidden-cleanup retirement-protection case was missing; the subsequent focused
review adds and passes that check through both actual native cleanup paths. See
the [focused review follow-up](results-lifecycle/focused-review-followup.md) for the
fresh results, unchanged protected authority/baseline and legitimate-release retry.

Reused unaffected evidence: 19 shared/widget/navigation-root checks, metadata/wire
and C event-bridge checks, earlier cancellation/removal-handoff and native-reference
comparisons. These are not added again to the fresh totals. No unrelated full suite
was rerun.

### Final reference-retention regression

The consumed-token assertion failed before the correction on Android and both iOS
host orderings. The detached-descendant lifetime check additionally verifies that
an unconsumed proof does not own a removed child; its autorelease pool drains
UIKit temporary references before testing deallocation. The first version of that
check omitted the drain and still failed with weak storage, so that run is retained
as an observation defect rather than evidence against the correction. Final native
results and local log locations are included in the validation excerpts below.
The full-Dart recordings predate this final weak-capture-only correction; affected
native checks are rerun rather than repeating unaffected application flows.

### Failed runs and driver corrections

- An Android extended flow requested its callback-driven reopen while SHOWING,
  before public active completion. Public activity correctly emitted no false for
  a never-active cycle. The driver now waits for SHOWN for that specific completed-
  close scenario; a separate SHOWING-reversal check remains mandatory.
- Another assertion incorrectly expected all descendants to survive an async
  controller/query update. The loading row legitimately replaces the old result.
  Stable semantic controls/root and fresh post-update result interaction are now
  asserted independently; production was not changed to retain obsolete rows.
- The owner-removal driver read theme replacement/root attachment off the main
  thread midway through reconstruction. Atomic main-thread observation fixes that
  test race without delays or production geometry changes.
- The original scene-less iOS native reversal run remains historically **8 pass,
  1 fail per runtime**. Independent scene-less UIKit had the same incomplete
  terminal callback. The [focused review follow-up](results-lifecycle/focused-review-followup.md)
  replaces that invalid behavioral harness with an actual foreground-scene Runner
  regression; it passes on iOS 26.4/27.0 and exercises native cleanup/reopening.
  This is a harness correction, not a production completion fix or accepted native
  limitation. Existing real-scene full-Dart reversal evidence is reused.

## Inspected transition evidence

Samples are read left-to-right, then top-to-bottom. They show native opening,
dismissal, returned originating page and fresh usable content; no stranded results
surface was observed in these sampled runs. Sampling cannot establish universal
absence of blanks, display hitches or physical finger latency. The first iOS 26.4
recording includes a long setup interval; only the labeled application interval is
retained here. Earlier failed images/traces are deliberately preserved.

![iOS 26.4 close, released originating page and fresh reopening](results-lifecycle/hidden-cleanup-ios264-close-reopen.png)

![iOS 27.0 transition samples](results-lifecycle/hidden-cleanup-ios27-transition.png)

![Android query, dismissal, theme changes and reopening](results-lifecycle/hidden-cleanup-android-transition.png)

These captures precede the final extended controller/owner-removal runs; those
later runs have fresh driver logs/test attachments, not a new matched-reference
visual acceptance claim. Raw artifacts named in the manifest are local, not Git
attachments.

## Public lifecycle and remaining limits

Results stay mounted during dismissal. After completion, ordinary framework work
unmounts them and calls dispose exactly once. onActiveChanged is **not** a disposal-
completion callback. Resource cleanup must be owned by State.dispose/listener
removal as appropriate. Controllers, caches, data referenced elsewhere and arbitrary
async work remain application-owned; no extra query reset was added. Disposal
cannot guarantee collection of externally referenced data. A 100,000-item lazy
list does not mount 100,000 native rows.

The original [ordinary-Column source](results-lifecycle/ordinary-column-publication-reproduction.dart.txt)
and failed evidence remain. No fresh pass is claimed; the ListView isolation
fixture is not a replacement for that reproduction. The historical automated
publication rejection remains unresolved and does not justify supersession.

Actual VoiceOver and supported older-runtime disposal execution are unavailable/
unverified; no physical devices were operated. Live Dev integration and complete
matched visual/motion acceptance remain open. Prior TalkBack/IME evidence is reused,
not recast as fresh disposal-specific assistive-technology acceptance. Complete
adaptive search is **not ready for an unqualified acceptance/commit claim**. This
bounded implementation has targeted passing evidence and retains the limitations
above. Phase 15 remains open.

Existing abstractions inspected:
- Search completion/root association, NativePresentationRoot, DecoratedBox,
  Element.updateChild, native-root admission, differ and exact-PUBLISHED owner.
- Native publication holds/phase/effect validators, interaction/lease guards,
  immutable measurement context, capability bindings and registered-event ingress.
Reason a new abstraction is necessary:
- No new coordinator, scheduler, native view type or renderer. The approved bounded
  release proof extends existing holds because drawability cannot represent cleanup
  after legitimate native detachment; independent capability prevents old hosts
  receiving unsupported semantics.
Ownership analysis:
- Dart owns: results State/listeners, controller/data and structural layout.
- Natively owns: lifecycle translation, identity/authority checks and coherent removal.
- Native platform owns: presentation/completion/cancellation, editing, accessibility,
  native search retention and motion.
Platform requirement being satisfied: release results without keeping dismissed
UIKit content attached or changing native transitions.
Why existing ownership is insufficient: drawable-only publication admission rejects
legitimate detached cleanup. Only that proof boundary was extended under approval.

Flutter API verified: ADR-0044's existing audit reused; no new Flutter-like API.
Flutter baseline: pinned 3.47.2. Intentional deviations: Natively search/results
lifecycle extension; no SearchDelegate disposal-equivalence claim.

Protected initial/final SHA-256 values match:
- `examples/counter/lib/icon_button.dart`:
  `d21d537912f85dbe355df0ad976a927759108ef9330164a96f015b8b99c12dc7`
- `examples/counter/ios/Runner.xcodeproj/project.pbxproj`:
  `cd44e4a5524b9c12a4ee318c36577da3efa1efea2fb10227773ea8a2eabb5aa7`

No physical-device operations, staging, commits, pushes, deletion of owner evidence
or restoration over concurrent work.

## Focused review closure and proposed retention option

The [2026-10-29 follow-up](results-lifecycle/focused-review-followup.md) closes the
cleanup-specific scoped-retirement negative and scene-backed interrupted-opening
regression items. Fresh: 10 native package tests and one Runner case per iOS
runtime, one Android guard test (nine ordering branches), and 17 classification
tests. No production or transport behavior changed for these two review items.

The [optional results-retention ADR amendment](../../../../adr/0044-adaptive-native-appbar-search.md#accepted-amendment--optional-application-results-retention-and-query-composition-2026-10-29)
is **proposal only**, not an implemented option or changed support claim. The
proposed boolean defaults to false, retains only existing mounted lifetimes when
true, never revives released State and cannot cancel authorized cleanup. Current
disposal behavior and the outstanding broader acceptance limitations remain.

## Source packaging note — 3 November 2026

The linked `.dart.txt` sources preserve the recorded Dart bytes. Copy their
contents to the `.dart` destination when reproducing. Historical manifest entries
retain their original paths and hashes; the [supplementary migration manifest and
validation](../../../dart_analysis_2026-11-03/README.md) explicitly resolve them. Recorded native evidence was
not regenerated.
