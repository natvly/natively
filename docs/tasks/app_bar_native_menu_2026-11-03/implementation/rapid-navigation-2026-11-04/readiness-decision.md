# N1 — destination search geometry changes on content attachment

Status: owner explicitly kept N1 pending; not implemented. T1/R2 are accepted bounded baseline fixes;
this proposal does not reopen them or claim complete menu/Phase 15 acceptance.

## Reproduction and owner

A separate actual Dart application pushes a page with an automatic AppBarSearch,
a ListView, and closed AppBar/body MenuAnchors. On iOS 27.0, generation 2 records
440×956 points with top/bottom padding 170/86. The ordinary contentReady command
attaches the complete root. UIKit then changes the top padding to 116, leaving
bottom padding 86. BEGIN passes pre-effect admission but fails the existing
post-attachment `canBegin` check. The appearance callback observes no accepted
BEGIN and restores the previous stack. A menu selection triggering the same push
fails identically. This is not evidence that rapid input itself fails.

Fresh traces: external workspace
`/Users/binemmanuel/.codex/tmp/natively-menu-navigation-20261104/`,
`readiness-trace-27.xcresult`, `readiness-traces/navigation-native.log`.
Earlier failed runs remain there. Diagnostic output records actual UIKit touch
recipients, Dart intent, pre/post-attachment environment and command ordering.
Counter's unchanged source passes its exercised flow on 26.4 and 27.0.

An independent UIKit-only reference on 26.4 did **not** reproduce this change:
both measurements were 116/86. Its expectation failed and the source/result are
preserved in `native-reference/Tests/NativelyIosTests/SearchAttachmentReferenceTests.swift`
and `uikit-attachment-26.xcresult` in the external workspace. That reference is
not yet a matched reproduction of the 27.0 application attachment sequence.
The application trace establishes the Natively readiness failure; it does not
establish that this geometry change is unavoidable in an ordinary UIKit host.
The native configuration/timing comparison remains unresolved, so this proposal
must not be treated as an approved or independently validated correction.

Owning modules: existing iOS route preparation owner
`NativelyPageNavigation` / `NativelyRouteViewController`; existing transaction
readiness owner `NativelyNavigationTransaction`. No menu presenter change.

## Contract and proposed bounded correction

ADR-0023's preparation handshake already requires invalidating readiness and
ordinary layout again if metrics change before the first visible frame. The
current implementation instead fails after attachment and cannot consume a new
metrics generation within this appearance boundary. The precise additional
permission requested is:

1. Preserve Phase A transaction/current-generation/contentReady admission.
2. Treat an admitted BEGIN as transaction intent, not proof that its preceding
   attachment left geometry unchanged. Record that intent without bypassing the
   current-generation check before actual native begin.
3. If attachment changes route-local geometry during viewIsAppearing, publish the
   new actual metrics and consume the ordinary pending framework frame only
   after the prior native commit has returned and the engine is idle. Reuse the
   same appearance boundary; no asynchronous transition continuation.
4. Begin only with matching complete content readiness and laid-out content for
   the latest generation. If that ordinary pass fails or geometry changes again,
   retain existing preparation failure/rollback behavior. Do not loop, retry a
   failed commit, replay input, or wait on a timer.
5. Preserve transaction/revision identity, release proof, native Back guards,
   routing gates and current callbacks. No public API, ABI, queue or coordinator.

This requires making BEGIN request admission distinct from readiness-to-start in
this exact attachment interval; it must not relax checks for stale external
contentReady, unrelated commands or actual begin. The implementation and tests
must establish this distinction before production integration.

## Ownership analysis

- Dart owns: route intent, current-generation child layout and content mutations.
- Natively owns: correlation, attachment, generation validation and ordinary
  framework handoff while idle.
- Native platform owns: search placement, safe-area geometry, presentation,
  animation and interaction.
- Platform requirement being satisfied: Natively must honor actual route-local
  UIKit geometry. Whether the observed attachment change can instead be avoided
  through the existing native configuration boundary remains unresolved.
- Why existing ownership is insufficient: it assumes attachment cannot change
  authoritative geometry and treats that native change as failed preparation.

Existing abstractions inspected: route controller appearance/readiness,
transaction measured/contentReady/contentLaidOut/begin, host Phase A/B command
processing, Dart NavigationTransactionCommit, ordinary runtime frame ingress,
content-scroll association and AppBarSearch placement.
Reason a new abstraction is necessary: none; extend these existing owners only.

## Required proof before acceptance

Native regression: incoming automatic-search scroll content changes safe area
on attachment; old implementation refuses BEGIN; corrected path uses a newer
metrics generation and commits exactly once, without nested mutation application.
Retain stale-generation refusal, withheld-readiness rollback and release tests.
Independent UIKit comparison must reproduce the attachment-dependent geometry.
Actual Dart application on both installed authorized runtimes: closed-menu push,
rapid distinct pushes, immediate back/fresh push, cancellation/commit back,
State/scroll retention, then menu-origin pushes and opening/dismissing overlap.
Capture delivered input separately from intercepted transition/menu contacts.

No code implementing N1 is authorized by this document. AGENTS.md requires owner
approval for changes to native interaction ownership/navigation reconciliation;
the task explicitly requires approval before changing the preserved handshake.
