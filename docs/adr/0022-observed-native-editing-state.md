# ADR-0022: Reconcile against observed native editing state

Status: accepted by explicit user approval on 2026-09-25.

## Evidence and existing owners

ADR-0021 gives the native editor ownership of user text, selection and composition.
NativeDiffer currently compares only the last successfully commanded snapshot.
The regression in `text_input_formatting_sync_test.dart` demonstrates that native
`12a` rejected to previously committed `12` emits no correction. Conversely,
accepted edits can be emitted again during unrelated property materialization.

Existing owners inspected: TextField's command projection, NativeControlRoot's
queued mutation transaction callbacks, NativeMaterializationResult, NativeDiffer,
NativeTreeSnapshot and both existing native edit payloads. Queuing corrections
alone duplicates declarative mutations and retains obsolete corrections when
several edits arrive before a flush.

## Decision

Extend the existing materialization result with an optional observed diff base.
The widget root records only properties actually reported by a native event:
text, selection and composing ranges for the existing editor. It overlays these
observations on the committed snapshot for diffing; desired state remains the
normal controller-derived snapshot. The engine diffs observed against desired,
then commits the desired snapshot only after successful transport consumption.

Each reconciliation captures an immutable generation of the observed property
overlay. Its success callback acknowledges only observations in that capture;
newer observations remain pending and schedule another reconciliation. Failed
commits acknowledge nothing. Observations coalesce by node/property until
capture and survive failed commits.
A later native event supersedes earlier observations. Removed nodes are ignored.
New nodes still use ordinary creation. Programmatic changes remain desired
commands and are compared against the latest observed native value. Native edit
observations schedule synchronization even if Dart accepts the proposal, so a
zero-mutation commit can acknowledge the adopted state. Selection-only native
updates are adopted without replay. No ABI change, opcode, platform editor,
transport, or layout semantics change is needed.

The engine remains independent of text editing: it receives snapshots only.
The widget layer owns decoding and declaring authoritative observed properties.
Existing additional mutations retain their current imperative meaning.

## Required validation

Reject-to-previous correction; accepted edit emits zero editing mutations;
multiple native edits before flush; programmatic override before flush;
selection/composition-only changes; unrelated rebuild; failed commit and retry;
node disposal/replacement; both transports use the same canonical mutations.
Formatter composition, secure input and autofill continue using ADR-0021 hosts.

## Approval

The user explicitly approved ADR-0022 on 2026-09-25 before implementation.

## Captures, lifetimes, and host application

Native event adoption and observation recording are one widget-root operation;
work scheduling occurs after controller adoption. Each full edit records text,
selection and composition together after payload validation. A successful
zero-mutation reconciliation advances the committed desired snapshot and
acknowledges its captured observations. A capture never clears a newer record,
even if that record contains equal values. Failure acknowledges nothing.
Unmount removes observations for that native identity; replacement editors get
new identities and cannot inherit the old lifetime's overlay.

Native hosts retain the last reported ranges for properties omitted from sparse
canonical corrections. Android applies corrected text to its existing Editable
buffer, preserving the active InputConnection rather than restarting input with
setText. UIKit continues using the existing real editor and range transaction.
These are applications of the existing editing mutation contract, not new ABI
operations or native formatter implementations.

## Unicode dependency decision

The requested grapheme contract uses `characters` 1.4.1 (BSD-3-Clause), the pure
Dart Unicode segmentation library used by the pinned Flutter baseline. It is
explicitly admitted only in `natively_widgets` by the dependency hygiene gate.
It introduces no framework, renderer, platform bridge or layout dependency.
The user objective explicitly requests ecosystem segmentation instead of a new
Unicode algorithm. Offsets at the native boundary remain UTF-16.

## Amendment: native trailing decoration composition (2026-11-07)

Accepted by the owner's explicit approval in the native-control sizing task,
before implementation. Admit `InputDecoration.suffixIcon` as an ordinary widget
at the logical trailing end, inside the shared native fill/border. The pinned
Flutter 3.47.2 constructor and documentation establish a widget slot with a
48-unit minimum allocation, not an editor-owned drawable.

Existing owners inspected: TextField State, _NativeTextEditor, native decoration
planes, ProxyLayoutNode, Row/Flex, ConstrainedBox, and InputDecoration. UIKit's
single-line rightView and Android compound drawables do not provide arbitrary
accessible multiline accessory widgets. No new hosting service is necessary.

Keep a stable private decoration → Row → Expanded native-editor path, including
when the accessory is absent. Row owns disjoint structural allocations and RTL
ordering; the native editor and supplied accessory own their respective native
interactions. A passive existing UIView decoration parent carries fill/borders
only while the suffix is present. Without a suffix the editor retains its prior
decoration and sizing. Native editing state, controller and focus ownership do
not move. No replay, forwarding, overlap or competing focus mechanism is added.

Exact internal representation: reuse the sizing amendment's optional
`editorVisualHeight` SET_PROPERTY double on the shared decoration UIView as well
as editors. It is the native editor's retained fitted height, capped by the
container. The existing decoration plane/drawable centers its paint vertically;
the UIView's full bounds contain two disjoint child interaction allocations.
The editor retains original content padding and its compact outer surplus.
Changing or clearing the suffix preserves the editor element/native identity.
No ABI shape, opcode, event, view type or measurement record changes.

Bounded limitations: no prefix/suffix text/widget slots, suffixIconConstraints,
automatic Material IconTheme, floating labels or accessory animation are admitted.
Callers style the suffix explicitly. The standard minimum is parent-constrained;
an externally forced width below the accessory allocation cannot also promise a
usable editor. Tests must distinguish this native composition from complete
Flutter InputDecorator parity, and verify retained focus/selection/composition,
clearing, growth, RTL, narrow constraints and real adjacent native taps.

Suffix clearing/default fitting detail: the private Row passes original parent
constraints directly to its sole editor when no suffix exists. This preserves
the pre-composition tight/unbounded fitting contract instead of imposing Flex's
loose cross-axis allocation on ordinary fields. With a suffix, normal Row/Flex
allocation reserves disjoint editor and minimum-48 accessory rectangles. Local
MediaQuery text scale drives native intrinsic fitting as well as the native font;
using root scale for one and local scale for the other caused clipped large text.

## Approved amendment: synchronous acknowledged focus effects (7 November 2026)

The owner explicitly approved the bounded implementation in
[FOCUS_PROBE_RESULT.md](../tasks/interactive_keyboard_geometry_2026-11-07/FOCUS_PROBE_RESULT.md).
The disposable microtask candidate is withdrawn. No asynchronous focus scheduling,
queue, retry, transport, mutation opcode or native interaction owner is added.

Internal representation: `NativeMaterializationResult.afterCommit` is an optional
one-shot callback. After successful configuration acknowledgement, end the dirty
transaction, return the engine to idle, deliver already-deferred native events,
and invoke the callback synchronously. Successful empty configuration follows the
same ordering. Failure, teardown and unpublished staging do not apply this effect.
An effect failure propagates to the caller without rolling back acknowledged
configuration or making that effect eligible for implicit retry.

Explicit focus requests use the existing root pending-mutation owner; no second
queue is created. Existing queued action-key selection restoration follows its
focus effect; ordinary editing configuration stays in the canonical commit.

The existing bootstrap materializer separates only ordinary TextField focus
mutations through its canonical batch builder. The existing editor owner captures
its current focus-intent identity and supplies eligibility checks. This identity
belongs to the current request, not a second focus state machine: replacing or
clearing focus, observing native focus, replacing/disposal of the FocusNode,
disposal of the editor, or route ineligibility invalidates the captured request.
Value equality alone is insufficient for false → true → false. Consume the
callback before entering the original native consumer. Each selected mutation is
revalidated immediately before application through that same consumer. Native
focus observations retain authority; no stale intent is replayed over them.
Navigation publication and unpublished candidate focus retain their existing
contracts. The engine remains independent of text editing and concrete widgets.

Dart owns explicit focus intent; Natively owns configuration acknowledgement and
applying a still-current effect once; UIKit/Android own actual responder state,
selection, editing and keyboard motion. First-responder changes may synchronously
enter native layout, which requires the already-approved idle-only frame handoff.
Required regressions cover ordering, empty commits, authoritative observations,
supersession/clearing/ABA, disposal, one-shot consumption, configuration/effect
failure, publication isolation and existing editing/reload/restart behavior.
