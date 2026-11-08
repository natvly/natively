# Interactive keyboard geometry

7 November 2026. **Approved for bounded implementation.** The owner approved
the concrete H/B/T/K contracts, including T’s read-only native text view and the
responsive Chat header. Relocation changes neither approval nor scope.
Implementation and integrated acceptance remain in progress.

This folder owns the reusable framework contract and its evidence. Chat-specific
composition and reference acceptance remain in [the Chat checklist](../chat_example_2026-11-07/REMAINING_WORK.md).
See [approval provenance](../app_bar_supplementary_content_2026-11-07/APPROVALS.md),
[reproduction](REPRODUCTION.md), [historical proposal](CONTRACT_ORIGIN.md) and
[evidence inventory](EVIDENCE_FILES.txt). Historical “proposed” / “before approval”
wording below records the investigated contract; the approval above supersedes its
status, without broadening its boundaries.

**Public API change: none.** Amend the meaning of existing environment/viewInsets
updates through native guide layout, not future notification targets. During animated
layout the guide supplies model endpoints; the approved handoff preserves the native
transaction for compatible retained frames. See the source-mapped correction in
[Integrated findings](INTEGRATED_FINDINGS.md).
The historical commit-initiated dismissal failure is corrected by the separately
approved [synchronous acknowledged-focus boundary](ACKNOWLEDGED_FOCUS.md). Fresh
actual application opening, commit dismissal, full interactive hide and reopening
pass at newest/history positions. Owner-performed held cancellation/reversal at
newest and older-history positions is now inspected and passes within its recorded
scope. The history gesture intentionally scrolls; separate arrival/prepend checks
establish reader-anchor retention.
[Actual application gesture evidence](../chat_example_2026-11-07/MANUAL_KEYBOARD_ACCEPTANCE.md).
The existing NATE v3 environment bytes, MediaQuery and Scaffold APIs stay unchanged.

**iOS representation/owner:** one private noninteractive observation view constrained
to the host's UIKeyboardLayoutGuide observes guide changes in native layout; it is
not a Dart structural node. Convert/intersect guide layout geometry with the
appropriate root/route coordinate space, publish through the existing deduplicated
environment snapshot, then request the existing runtime frame scheduler. Dispose
the observer with its host. Native guide ownership ends at observation; no native
Auto Layout on Dart structural descendants. Do not add a display-link sampler:
the reused probe already has 75 distinct guide positions in native layout callbacks
(609…922), equal to all 75 marker positions. Its separate display-link trace is
evidence only, not a proposed production mechanism.

**Android representation/owner:** existing WindowInsets listener retains initial
and endpoint handling. API30+ WindowInsetsAnimation.Callback.onProgress publishes
actual IME insets through the same environment owner and schedules the same normal
frame path. Respect native child dispatch and current resize/navigation-bar policy;
do not replace an unrelated listener or replay focus/text. Earlier API levels retain
documented endpoint behavior. UIKit guide is available since iOS 15. The independent probe targets iOS 17.4;
the framework package minimum is iOS 16. No pre-guide iOS fallback is claimed.
The probe target is not evidence of the Chat Xcode deployment setting.

**Scheduling finding:** the new model regression stages 200 then 140 during native
commit, refuses reentrant service, consumes only 140 at the next existing frame,
then commits reversing observations 90→180→240→0. The stale scheduled callback
does not double commit. Existing RuntimeSession/engine ownership is sufficient for
that ordering; no new queue, epoch, recursion, timer or state machine is justified.
It does not prove that integrated UIKit/Android frame ingress meets visual latency.

**Initial ADR amendment (superseded at the observed lag boundary):** replace ADR-0036's blocked idle synchronous
endpoint candidate with observed intermediate geometry + ordinary deferred frame
service; amend ADR-0016's environment semantics. Keep idle-only flush protection.
The first approved production slice must immediately record actual keyboard,
composer and viewport edges through show, slow dismiss, reversal/cancel and hide
at newest end and older history. If normal scheduling leaves a strip or frame
lag, stop at that exact boundary and request a specific decision. No second
animator, synthetic keyboard gestures, guessed height, duration or offset replay.

## Evidence ownership and limits

Evidence is under `evidence/native-keyboard/`. Original captures, JSON and logs were moved
byte-for-byte. The native keyboard probe is self-contained here. Historical temporary paths
remain unchanged to preserve provenance. They are not framework feature names.
The shared [relocation ledger](../app_bar_supplementary_content_2026-11-07/RELOCATION.json) maps
every old path to its current location and records the unchanged SHA-256.

## Existing abstractions and ownership

Existing abstractions inspected:
- NativelyIosHost environment observers and UIKeyboardLayoutGuide.
- NativelyViewGroup/NativelyAndroidHost native insets listeners.
- Existing bootstrap environment ingress, RuntimeSession, frame scheduler and
  engine canonical commit/reentrancy protection.

Reason a new abstraction is necessary:
- No new service, queue or state machine. A private native observation view
  exposes guide layout changes through the existing environment owner.

Ownership analysis:
- Dart owns structural constraints, frames and application state.
- Natively owns native-coordinate adaptation, environment publication and ordinary
  deferred layout/commit scheduling.
- UIKit/Android own keyboard motion, editing, selection and scroll interaction.

Platform requirement being satisfied: viewInsets describes actual local occlusion
during native motion. Existing ownership is sufficient; future notification targets
must be replaced by observed geometry rather than replayed over the interaction.

Flutter API verified: no new Flutter-like API or constructor change. Existing
MediaQuery.viewInsets and Scaffold contracts are retained.
Flutter baseline: 3.47.2, pinned commit
`d3b14c876900e553bc736ca19295fc09e3853e8e`.
Intentional deviations: Android before API 30 retains endpoint handling. This
contract does not promise a native gesture on a platform that does not provide it.

## Later message-motion scope correction

The latest owner recording reopens message-content anchoring during viewport
changes. Previous cancellation acceptance establishes retained editor/draft/selection
and composer/viewport edge gaps, not every message's position. The approved geometry
and acknowledged-focus corrections remain intact. See the [fresh application motion
findings](../chat_example_2026-11-07/KEYBOARD_READER_MOTION.md) and [separate native scroll
resize amendment](../native_scroll_viewport_anchoring_2026-11-07/README.md), which was
approved and implemented with actual idle-reader before/after validation. The
separate oldest/top-boundary overscroll during dismissal remains under correction;
idle-reader acceptance does not establish that active-gesture behavior.
Historical evidence/hashes are unchanged.
