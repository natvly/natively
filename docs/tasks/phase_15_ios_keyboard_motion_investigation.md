# Phase 15 — Spacing checkpoint and ADR-0036 timing investigation

Date: 2026-10-11. Branch: `phase/15-theme-adaptive-design`.

**Spacing: checkpointed, accepted experimental scope. ADR-0036: Proposed / BLOCKED
for complete ordinary root-and-sheet keyboard show/hide.** This record contains
authorized nonproduction investigation, not keyboard-motion implementation or
acceptance. Phase 15E remains paused and unapproved.

## 1. Reviewed local checkpoints

| Local commit | Reviewed scope |
|---|---|
| `12431fa89f95b83be0a92ebc784d854a362826d0` | Generic bottom child without implicit SafeArea; affected deterministic/oracle tests, shared public demo and native acceptance helpers. |
| `4c1bd71a77f4fc4eaf2feadda4fd818e56b0150f` | Accepted spacing contracts, API/surface/task records and exact retained evidence; ADR-0036 remains Proposed. |

Reviewed tracked diffs and the changed-file manifest; retained spacing acceptance
and verified its 47 checksum entries before staging. Raw diagnostic logs remain
immutable evidence; authored changes passed whitespace checks. No completed
acceptance programme was rerun. Prior Phase 15D checkpoints
`cb9a209c9724d493f78a17becf8c9f2353d3c81c` and
`01ca2479b3d683cdb0fb5956e6824a923abe75fb`, and the Phase 15C checkpoint, are
preserved. No push, amend, reset or discarded work.

The pending [15E preflight](phase_15e_bottom_body_extension_preimplementation.md)
was excluded and remains untracked, unchanged by this investigation. Its SHA256
is `6bf2732734d20ae212c6bb46a6ed9ef3a528b935b02351fceb727310e85e2dca`.
These new investigation records/evidence and the ADR update remain unstaged and
uncommitted.

## 2. Probe and evidence boundary

Mandatory AGENTS reading, relevant accepted ADRs 0003/0007/0016/0017/0023/0035,
proposed 0036, runtime/animation/API gates and completed 15B–15D records were
reviewed. The Flutter Zero gate remains passed with accepted limitations.
Widget-class composition and existing ownership rules remain unchanged.

Disposable checkout: `/tmp/natively-adr0036-probe`, archived from `4c1bd71`.
Only test instrumentation and probes were added there. The
[retained patch and evidence index](phase_15_ios_keyboard_motion_evidence/README.md)
identify every instrumented source and the reproduction inputs. The repository's
production runtime, native hosts, layout and public demo were not modified.

Environment: iPhone 17 Pro Simulator, iOS **26.0 / 23A343**, UDID
`A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B`, logical root **402×874**;
Xcode simulator SDK 27.0. Host had approximately 60 GiB free before the probe.
The actual Natively runtime built `example/counter/lib/scaffold_demo.dart` using
its managed Flutter Zero generation. Runtime Dart **3.14.0-95.1.beta** is not
the compatibility oracle; pinned Flutter API baseline remains **3.47.2 / Dart
3.13.2**. Full docked software keyboard overlap was **345** logical points.

Swift and Dart record the same `mach_absolute_time` clock (timebase 125/3).
Dart looks up the existing system-library symbol solely in the disposable
instrumentation; no Natively symbol, event channel or ABI field was added.
Test-only display-link samples observe retained model/presentation frames and
native scroll state. They are not a production polling mechanism.

| New characterization | Result and limitation |
|---|---|
| `RunnerTests.testADR0036EarlyZeroCharacterization` | **1 passed**, 0.008 s; deliberately characterizes the current unsafe zero-request implication, not desired future semantics. |
| `RunnerTests.testADR0036PublicMotionProbe` | **1 passed**, 53.732 s; actual runtime, root/sheet inset delivery and retained root action observed. Trace has 4,510 records / 3,996 presentation samples. |
| `ControlTests.testADR0036KeyboardInputProbe` | **1 passed**, 31.780 s; genuine focus, software keyboard, native touch scrolling, Done, real smaller-sheet presentation/dismissal and final public Count update. |

An initial harness attempt did not enter its test after simulator startup;
the owned test process was interrupted and the same simulator booted normally.
Explicitly disabling parallel test execution made the bounded retry pass. No
simulator data was erased. Two disposable instrumentation compile errors were
corrected before the successful test builds. These are harness results, not
product acceptance failures. The previously built accepted Counter app was
reinstalled after the probe; its data was preserved.

## 3. Measured timing: root and smaller native sheet

Each row uses milliseconds relative to its own will-change entry. All four
notifications report duration **383.3 ms**, raw curve **7**. Show begins at
`[0,874,402,0]`, ends `[0,529,402,345]`; hide begins at that docked frame and
ends `[0,874,402,345]` offscreen. Frames are screen coordinates; sampled route
intersection uses the actual view conversion. Metadata duration is not proof
of observed dismissal duration: did-hide occurred much earlier in this input
run. No exact spring/interactive parity is claimed.

| Transition | Notification / measured environment | Handoff and canonical geometry |
|---|---|---|
| Root show | Root environment delivered +0.111, Dart enters +0.205, callback returns +1.203; root-route delivery returns +1.641; will returns +1.689. H=874 / I=345. | Scheduled flush +22.640; materialise +24.020; commit +24.371; action frame +24.752 with inherited duration 0. Root show has an idle-handoff candidate, not a proven added handoff. |
| Root hide | Will is inside a focus commit entered **−15.468**; observer returns +0.213; original commit returns +2.466. Did-hide +15.161 supplies zero; root callback returns +16.040. | Materialise +24.988; endpoint commit +25.450; action +25.947, outside animation context. Existing idle-only mechanism cannot flush inside the original focus commit. |
| Sheet show | Will samples H=469.667 / I≈347.251740; will returns +1.659. Actual `viewDidLayoutSubviews` +5.202 measures **H=812 / I=345**; route callback returns +5.697 inside UIKit timing. | Runtime-frame enters +5.767; at +5.877 pending=true / engine idle. Materialise +8.118; 418-byte endpoint commit +8.467; root/sheet action frames +8.924/+9.154 inside 383.3 ms UIKit context; handoff returns true +9.373. |
| Sheet hide | Focus commit entered **−12.229**. Will returns +0.244. Layout +4.904 measures **H=469.667**, but cached I≈347.251740 remains; route callback returns +5.315 inside UIKit timing. | Handoff +5.436 sees pending=false / engine committingNative; returns false +5.512. Original commit returns +7.931. Intermediate geometry +14.378 uses old I; did-hide +22.310 delivers zero, final commit +30.470 / action +30.909/+30.977 outside timing. |

Sheet show resolves the previously unmeasured timing question: actual target
constraints and media arrive in an existing synchronous UIKit animation block.
Both root and sheet actions have **23 non-model presentation samples out of 29**
in its first 500 ms. Both retained identities persist across every sampled
transition. The later 127-byte reveal batch contains no action-frame update;
it is not a duplicate endpoint geometry commit. No new handoff or animation
wrapper was needed to observe sheet-show interpolation.

Both measured sheet callbacks have `transitionCoordinator == nil` and
`UIView.inheritedAnimationDuration == 0.3833`. Apple documents
[inherited duration](https://developer.apple.com/documentation/uikit/uiview/inheritedanimationduration)
as the enclosing UIView animation context; a
[controller coordinator](https://developer.apple.com/documentation/uikit/uiviewcontroller/transitioncoordinator)
is not a prerequisite for that context. Will-change endpoint coordinates and
timing follow Apple's [notification contract](https://developer.apple.com/documentation/uikit/uiresponder/keyboardwillchangeframenotification);
the documented raw-curve mapping is `curve << 16` into animation options.
[Apple curve documentation](https://developer.apple.com/documentation/uikit/uiresponder/keyboardanimationcurveuserinfokey).

Root action endpoints are `[274,790,112,48]` hidden and `[274,445,112,48]`
docked. Sheet endpoints are `[274,385.667,112,48]` hidden and
`[274,383,112,48]` docked. On sheet hide, native frame tracing additionally
records transient `[274,72,112,14.414926]` from smaller bounds plus old cached
occlusion before did-hide. This is a recorded model assignment, not a claimed
visible screenshot or new acceptance regression verdict. Hide samples show
endpoint changes, not the sustained interpolation observed on sheet show.

## 4. Existing owners and dismissal execution

Existing abstractions inspected:

| Owner | Concrete mapping / finding |
|---|---|
| `NativelyIosHost.installEnvironmentObservers` / `sampleEnvironment` / `updateEnvironment` | Existing main-actor notification, actual local conversion and root snapshot delivery. Will-hide preserves cached keyboard; did-hide clears it. |
| Host `applyMutations` / `applyProperty(isFocused:)` | Existing validated single commit; `resignFirstResponder()` runs synchronously inside Phase B and initiates nested UIKit dismissal. Retained `setFrame` already inherits a current UIKit animation context. |
| Page controller `viewDidLayoutSubviews` / `publishMetrics` / `refreshEnvironment` | Actual sheet constraints, route snapshots and existing runtime-frame handoff after callback return. Show is idle; hide is nested in the focus commit. |
| Bootstrap environment/navigation events; `RuntimeSession.flushPendingNow`; engine `flush` | Stage media/constraints, consume pending work only when idle, preserve schedule generation and Rebuild → Layout → Materialise → Commit. No recursive flush. |
| `TextField` editing-complete / `FocusNode`; public demo | Done performs normal unfocus. Changing that public semantic solely for animation is not an approved correction. |
| `NativelyScrollView` reveal, cleanup, cancellation and native delegates | Sole temporary-range/physical-offset owner; see Section 5. |

Reason a new abstraction is necessary: **none established**. Existing owners
explain the observations. An abstract timing scope or another queue would conceal
the unresolved focus-commit boundary.

Ownership analysis:

- Dart owns current widget/media configuration, structural endpoint layout,
  retained Element and State identity.
- Natively owns native adaptation, transaction guards, validation and canonical
  model mutation delivery.
- Native platform owns keyboard/sheet transitions, focus, presentation
  interpolation, scroll cleanup, offsets and gestures.
- Platform requirement being satisfied: retained structural views follow an
  ordinary docked keyboard through native interpolation.
- Why existing ownership is insufficient: the proposed idle handoff has no
  demonstrated idle target opportunity during dismissal initiated inside Phase B.

Sequence: public Done → normal focus configuration commit → UIKit
`resignFirstResponder()` → nested will-change and sheet layout → measured route
event → handoff refuses committing engine → original commit returns → ordinary
scheduled geometry outside UIKit timing → did-hide zero → final endpoint.
Relaxing the idle guard would create recursive materialisation/commit. Capturing
metadata for an unspecified later commit would violate the proposed synchronous
scope. No alternative safe complete execution sequence was demonstrated.

## 5. Scroll lifecycle characterization and minimum correction

The focused native probe uses viewport 100×200, content height 320. A positive
80-high reveal obtains offset **220** and keyboard-only range **100**, with
actual-hidden flag false. Without any did-hide notification, a zero request
sets that flag true, retires range to **0**, and reaches offset **120**. During
an active 500 ms native cleanup, zero likewise sets hidden=true; reveal movement
cancels cleanup and the existing interruption path retires its range. A new
scroll starts with hidden=false independently of the host lifecycle.

Minimum proposed correction, **not implemented**:

1. Existing host notification owner supplies actual-hidden state to existing
   and newly registered scrolls. Positive will-change marks not hidden; will-hide
   preserves it; did-hide marks hidden. Initialize/reset from that lifecycle.
2. A zero residual/endpoint reveal must not independently mark actual hidden,
   retire keyboard-only range, or cancel active native keyboard cleanup. Gate
   hidden cleanup on the host predicate; preserve cleanup ownership when reveal
   arrives during dismissal. Keep actual viewport geometry for reveal.
3. Preserve positive interruption and native user-gesture paths. Native cleanup
   may still finish when offset reaches normal range, before did-hide, as the
   accepted implementation allows. Do not introduce mandatory did-hide-only
   range retention under the guise of correcting actual-hidden truth.

The public trace includes **29 dragging samples and zero decelerating samples**.
Source explains cancellation/retirement behavior under inertia, but this run
does not prove a genuine inertia/hide interruption, positive interruption, new
scroll during transition or zero-duration correction. These remain finite
future checks, not reasons to extend the present investigation indefinitely.

## 6. Decision, finite verification and stop

**Keep complete keyboard motion deferred.** Sheet-show timing fits existing
owners; root show has a plausible synchronous mapping. Ordinary root and sheet
hide do not meet the existing idle, single-transaction boundary. A notification
scope alone is insufficient. No root-only admission is recommended or claimed.

| Required before a subsequently approved implementation is admitted | Existing layer / stopping condition |
|---|---|
| Concrete idle opportunity for authoritative root/sheet hide | Bounded source mapping and one public-runtime timing trace; stop for architecture review if it needs recursion, predicted bounds, persisted timing, another scheduler or commit owner. Reuse measured show evidence. |
| One consumed endpoint transaction, no duplicate scheduled work; failure/reentrancy | Existing runtime/engine deterministic tests with fake scheduler; include nested focus commit, non-idle/no-work and layout/validation failure. No stale timing or partial failed geometry. |
| Actual-hidden lifecycle and native cleanup isolation | Existing iOS scroll tests: zero residual/target while visible and during cleanup, native completion, positive interruption, newly registered scroll in hidden/show/hide states, did-hide and zero duration. No premature hidden flag or gesture-offset replay. |
| Retained-frame eligibility, unrelated properties and identity | Existing iOS mutation tests: compatible/recycled/removed views, coalesced non-frame properties, failed batch, decoration geometry. No blanket animation of unrelated updates. |
| Genuine ordinary root/sheet show/hide and one interruption | One shared Dart demo flow on the accepted iOS simulator; full software keyboard, actual route geometry, presentation frames, focus/scroll, retained editor/scroll/action/parent objects and actual-hidden cleanup. Observe drag and inertia where ownership is affected; stop at first failure. |
| Final affected contracts | Documentation/links/checksums/whitespace and affected architecture/API checks. Root NATE v3 **192 bytes**, route v2 **176 bytes**, mutation **v5** unchanged; valid earlier evidence reused. |

Owner decisions: keep deferred or authorize a further bounded investigation of
the existing focus/native-commit boundary; separately approve/reject the minimal
host/scroll actual-hidden correction; approve a complete source-mapped ADR and
ordinary docked scope before any production keyboard-motion work. No public API
or ABI addition is justified. Stronger range-retention semantics require an
explicit separate decision.

Ordered next work, only with approval: resolve focus boundary → revise Proposed
ADR-0036 → architectural approval → finite runtime/scroll/mutation tests → bounded
production mapping → one genuine root/sheet motion acceptance → update claims.
No Stage 15E, Stage 3, Android motion, historical API 37 ANR investigation,
interactive spring parity or FAB entrance/exit work.

Flutter API verified: existing complete Scaffold inventory reused; no new member
or compatible-animation claim. Flutter baseline: **3.47.2 / Dart 3.13.2**.
Intentional deviations: retained native endpoint interpolation is the proposed
direction; Flutter's intermediate viewport interpolation is not copied. Existing
generic-slot, above-keyboard, typography and other admitted deviations remain.

Affected documentation and evidence checks are recorded in the
[manifest](phase_15_ios_keyboard_motion_evidence/file_manifest.md). Stop after
this record and proposed ADR update. Await explicit owner approval.
