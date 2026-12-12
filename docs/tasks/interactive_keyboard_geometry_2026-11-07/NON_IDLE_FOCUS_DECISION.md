# Native focus during an acknowledged mutation commit

7 November 2026. **Historical probe decision, subsequently superseded by the explicit production approval.**
See [implemented acknowledged-focus boundary](ACKNOWLEDGED_FOCUS.md) for current status.
The approved idle-only handoff remains intact. Fresh actual Chat traces demonstrate
that it cannot serve a keyboard layout callback nested inside the native mutation
which resigns first responder. See [integrated evidence](INTEGRATED_FINDINGS.md).

## Decision requested

Permit one disposable probe of an explicit **post-acknowledgement native focus-effect
boundary**, using the existing engine/materializer/consumer/runtime owners. This is
permission to establish a concrete correction and contract, not approval for a new
production transport, queue, lifecycle phase or public API. Stop when the probe
answers whether a native focus effect can run with the engine idle after its
configuration snapshot is acknowledged, and whether the same existing guide/frame
handoff then joins UIKit's transaction without recursion or timing storage.

The observable requirement is ordinary public unfocus/Done causing native keyboard
motion without a composer/viewport jump. UIKit requires native first-responder
ownership. The non-idle callback is imposed by Natively applying focus as a property
inside canonical mutation consumption; UIKit does not require Dart to be inside an
unacknowledged commit when resignFirstResponder runs.

## Exact boundary to establish before production design

Current order:

1. Engine enters committingNative and consumer applies the validated batch.
2. isFocused calls UIKit inside that batch; guide/environment callbacks reenter.
3. Idle-only frame handoff correctly refuses; native call returns.
4. Consumer returns, snapshot/observations acknowledge, engine becomes idle.
5. Deferred geometry applies after UIKit's animation context has unwound.

Probe only the alternative order: geometry/configuration consumption and snapshot
acknowledgement finish first; the original current focus intent is then applied once
while engine is idle. Its resulting guide callback may use the already approved
idle-only handoff. It must not retain/replay a stale focus value over native selection,
navigation or another native interaction. Probe failures/removal/clearing and event
order, not only keyboard endpoint geometry.

This potentially changes native interaction-effect timing and acknowledgement
semantics. ADR-0036 explicitly prohibits silently deferring focus solely for motion.
Therefore this document does not amend that ADR or implement this order. Before
production, report the exact minimal owner/API/ABI delta, acknowledgement/error
semantics, compatibility with Dev/FFI paths, and required ADR amendment for a separate
implementation decision. There is no approved new callback, opcode or host function.

Existing abstractions inspected:
- NativelyIosHost.applyProperty(isFocused), validated mutation consumption and guide observer.
- NativelyEngine.flush, materialization onCommitSuccess and deferred native events.
- RuntimeSession.flushPendingNow/_flushEngine and bootstrap afterFlush.
- Existing focus observations/commands and ADR-0022/ADR-0036 ownership limits.

Reason a new abstraction is necessary:
- Not established. onCommitSuccess still runs while committingNative. afterFlush
  currently reports metrics only; it is not an established native-effect boundary.
  Do not manufacture a second consumer or transport before the probe answers this.

Ownership analysis:
- Dart owns immutable focus intent and the acknowledged configuration snapshot.
- Natively owns safe native effect application and canonical commit ordering.
- UIKit owns first responder, selection, keyboard motion and native interaction.

Acceptance for the probe: actual visible keyboard before triggering; one native
focus effect; idle-only handoff; retained editor/draft/selection; opening, commit-
initiated hide and reopening at end and history; no guessed timing, polling, retry,
state replay or recursive commit. Native-only results cannot establish Chat
integration acceptance. Cancellation/reversal still requires the separate real
held-gesture prerequisite documented in INTEGRATED_FINDINGS.md.

Public Flutter API change proposed: none. Existing FocusNode/TextField semantics
must be audited against the pinned baseline if the timing contract is changed.
No production architecture or ABI change is authorized by this proposal.
