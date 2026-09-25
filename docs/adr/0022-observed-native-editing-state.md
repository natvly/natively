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
