# Column loading/results publication correction — 29 October 2026

**The confirmed ordinary-input Column defect is fixed and verified on Android,
iOS 26.4 and iOS 27.0.** This corrects classification inside existing admission;
it does not expand publication permissions. ABI 8, native validators, publication
guards and exact-PUBLISHED baseline promotion are unchanged. No new approval is
needed for this implementation correction. Complete search/Phase 15 acceptance
is not asserted.

## Cause and accepted contract

The original [fixture](../ColumnSearchAcceptance.dart.txt) remains unchanged:
SafeArea → Column(query, submission, conditional loading, Expanded → ListView).
Activating Annual sets loading; its ordinary 250 ms application future removes
the label and replaces Annual with New while retaining the other keyed rows.

`Element.updateChildren` preserves the suffix Expanded/scroll Element and moves
its numeric reconciliation slot from 3 to 2 when the loading child at slot 2 is
removed. `_normalizeUnopenedSameSlotReplacement` incorrectly interpreted that
retained occupant as a **fresh same-slot refill**. Its fresh-ordinary-UIView guard
then rejected the retained UIScrollView. The guard is correct for replacement;
choosing replacement for this removal was the defect.

The admission owner now recognises an occupant whose immediate native roots are
all in the previous published snapshot as retained, and leaves it to existing
coupled-removal validation. That path independently proves retained parent/order,
eligible nested entries/exits, boundary containment and coupled geometry. A fresh
or mixed occupant still reaches the existing fresh-refill checks. Recognising a
retained root does not authorise arbitrary changes underneath it.

This follows ADR-0026's accepted **coupled-removal clarification**, **ordinary
retained exits under retained scroll descendants**, and **unopened ordinary
same-slot replacement** distinction: no-slot removal is not fresh refill.
The ordinary physical boundary and ABI 8 exit manifest already express the
update. No supersession, boundary expansion, detached permission or validator
relaxation is introduced.

## Exact task inventory

- `packages/natively_widgets/lib/src/native_control.dart`: nine added lines in
  `_normalizeUnopenedSameSlotReplacement`, classifying the retained occupant.
  Other working changes in this mixed file predate this correction.
- `packages/natively_widgets/test/column_loading_publication_test.dart`: four
  permanent regressions for the original ordering, exact acknowledgement,
  retained reorder/reparent rejection and abort/prior-projection preservation.
- Parent acceptance README: replace the now-stale Column blocker with this result,
  retaining the failed recording/capture/log provenance.
- This directory: compact evidence, exact disposable input drivers, excerpts and
  manifest. The application fixture is reused, not replaced with DirectList.

Existing bootstrap tests are freshly executed evidence, not new changes in this
task. Native hosts, search lifecycle, retained query composition, Android Back,
Counter example and Xcode project were not edited. No normative contract change
is necessary because the accepted admission is sufficient.

## Failing before / passing after

Source is HEAD `773cd7c91fa65eb6a8d41a43684c5dec1389f297` plus the existing dirty
adaptive-search checkout and this correction. This is not clean-commit validation.

Before changing production code, four full-bootstrap tests (loading/insertion and
retained exits on platform IDs 1 and 2) fail in the actual resolver with
`Unopened replacement must refill the original ordinary slot only`.
The new focused positive and abort tests also fail at that guard before the fix.
The final negative fixtures additionally test well-formed invalid parent/order
snapshots; their expected rejection is a reasoned invariant, not native geometry
computed by Natively.

Fresh after-fix results:

| Check | Result / scope |
| --- | --- |
| Widget publication tests | **39 passed**: new Column file plus `unopened_same_slot_replacement_test`, `coupled_removal_lazy_entry_test`, `publication_open_admission_test`. Fresh-refill rejection, retained structure, boundary/ancestor changes, independent/nested publications and recovery remain protected. |
| Full bootstrap | **5 passed**: two platform variants each of asynchronous loading/insertion and retained-result exits, plus ordinary non-search loading/insertion. Repeated fewer/mixed add-remove/empty/restore updates traverse actual materialisation/publication. |
| Android original application | **1 passed / 13.091 s**, then extended repeated-query input **1 passed / 16.102 s**, API 37.2 Fold emulator, debug, MDC 1.14 Expressive. |
| iOS 26.4 original application | **1 passed / 37.673 s**, two query/submission/async/close cycles, debug. |
| iOS 27.0 original application | **1 passed / 38.136 s**, same two cycles, debug. |

The final new regression file also passes standalone analysis and its four tests
after removing an unused import. Combined analysis with the mixed production file
reports three unnecessary-non-null warnings and three existing style notices in
the surrounding same-slot implementation, outside the nine added lines; these
were not repaired as unrelated cleanup. `git diff --check` passes. No full-suite
or fully green repository claim is made.

The focused geometry expectation is independent: two remaining 20-unit headers
put the same scroll view at y=40 rather than y=60; a fixed 300-unit parent gives
260 rather than 240 units of height. It asserts candidateRootId=0, held projection
equal to the previous tree, fresh entry exclusion before publish, retained parent,
and rejection of wrong/duplicate PUBLISHED revisions. Abort does not promote the
desired tree; it leaves the existing recovery obligation. Negative parent/order
rejection happens before OPEN and a subsequent valid resolution succeeds.

## Actual native input, original application

The retained Column fixture was copied byte-for-byte into the separate generated
Search Acceptance application (`com.natively.acceptance.searchacceptance`). Its
SDK was matched to the checkout including this correction; the generated JNI
package name remains the expected application-specific difference. No Counter
installation, example edit or owner project registration change was used.

Android extended driver types **report → team → report** using actual Gboard
letter keys, observing each delivered editor value and query header. It requires
the actual keyboard Search key and `Submission 1: report`, activates Annual once,
waits for New and absence of Annual, closes, reopens fresh results, repeats the
async replacement, and verifies optional hidden retention/current result callback.
Correlated application logs show one submission, one activation/completion per
async update, one default disposal, a fresh mount, then retained reopening without
another mount. The driver observes native SHOWN/HIDDEN and actual IME windows.

iOS uses real simulator software-keyboard input and the mandatory Search key:
report/submission 1, async update/activation/close, then team/submission 2 after
reopening. Each run observes New, absence of Refreshing/Annual, retained enabled
result and disabled result, then taps New and Retained and returns to a usable
page. These are complete Dart → FFI → unchanged native-validator/application
flows, not manually supplied publications. iOS callback console logs were not
available from this external-app XCTest harness; callback-count claims beyond the
observable submission count use Android logs and bootstrap tests, not screenshots.

Inspected captures show the old Annual row replaced by New, the retained row
present, the disabled row still disabled, and no remaining loading message:

- iOS 26.4: [before](ios264-before.png), [published](ios264-published.png).
- iOS 27.0: [before](ios27-before.png), [published](ios27-published.png).
- Android: [published](android-published.png).

These are settled functional/visual publication checks, not new matched native
motion, accessibility traversal, display-hitch or physical finger-latency evidence.
No new transition-recording claim is made.

Two Android setup/driver failures are preserved locally: the initial Japanese
keyboard did not expose the required English keys; then the extended driver's
empty-editor observation mistook accessibility hint text for query content.
The latter now accepts the empty native editor's displayed hint while requiring
each subsequent delivered query value. Neither failure reached the async
publication step. No production workaround, extra retry or delay was added.
The original Japanese keyboard subtype was restored after testing. Android uses
the existing host-GPU/Metal emulator configuration; this is not a no-CPU claim.

## Reproduction and retained artifacts

Use the pinned Flutter Zero runtime. From `packages/natively_widgets`:

```sh
dart test test/column_loading_publication_test.dart test/unopened_same_slot_replacement_test.dart test/coupled_removal_lazy_entry_test.dart test/publication_open_admission_test.dart
```

From `packages/natively`:

```sh
dart test test/bootstrap_test.dart --name 'bootstrap publishes asynchronous search loading removal|bootstrap publishes retained result exits|bootstrap publishes ordinary asynchronous loading'
```

Build the separate generated app with target `lib/column_search_acceptance.dart`.
Android uses its matching debug/AndroidTest APKs, explicit `emulator-5554` and the
retained [driver](ColumnKeyboardAcceptanceTest.kt.txt). iOS uses the same simulator
Runner.app and separate XCTest [driver](ColumnPublicationTests.swift.txt), on
iOS 26.4 (23E244) and 27.0 (24A434). Native commands/builds use the pinned Java 17
and Flutter Zero configuration in the parent report. No new dependency is added.

[Excerpts](run-excerpts.txt) preserve the failing-before stack, passing test counts
and correlated Android events. [Manifest](manifest.json) identifies exact retained
files and local raw logs/XCResults. Those `/tmp` artifacts are **local and not
included in Git**; compact excerpts/images/sources are retained here. Disposable
Android driver changes were restored after preserving the exact tested source.

## Ownership and remaining acceptance

Existing abstractions inspected:
- `Element.updateChildren` keyed/slot reconciliation.
- `NativeControlRootElement` same-slot normalisation, coupled-removal admission,
  scoped snapshots and acknowledgement/recovery owners.
- Bootstrap materialisation, canonical native differ and unchanged native
  publication validators.

Reason a new abstraction is necessary: **none**. The correction routes a retained
branch to the existing owner; no queue, epoch, scheduler or state machine is added.

Ownership analysis:
- Dart owns application State, composition, asynchronous intent and layout.
- Natively owns classification and coherent validated publication; logical
  removal still retires callback authority, and only exact PUBLISHED promotes.
- UIKit/Android own native views, search presentation and active interaction.

Platform requirement being satisfied: publish removal, surviving layout and
eligible nested result changes coherently. Existing ownership is sufficient;
the implementation selected the wrong admission, rather than lacking a native
lifecycle or ownership contract.

Flutter API verified: no public API changed; scoped pinned Flutter **3.47.2** audit
is reused. AppBarSearch remains an intentional Natively extension, not a claim of
showSearch rendering/navigation equivalence.

There is **no remaining blocker for this confirmed Column defect**. The separate
historical pre-tap rejection still has an unknown trigger; passing this explicit
ordering does not explain it. Whole-application root replacement remains a
separate restriction. Actual VoiceOver, older-iOS execution and absent live Dev
transport remain exactly as recorded in the parent acceptance matrix. The Android
image-memory crash is outside this task. No physical operations, staging, commits
or pushes; protected hashes remain unchanged. Phase 15 remains open.
