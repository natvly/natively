# ADR-0048: Reusable native image composition

Status: **Accepted for implementation — explicit owner approval, 2026-11-07.**

The owner approved revised I1–I4 in the [consolidated proposal](../tasks/reusable_image_composition_2026-11-07/proposal.md), including its exact API, source-container/pixels separation, pure intrinsic sizing, optional image capability and metadata/binding protocol, builder lifecycle, stale acquisition protection and accessibility contract. That document is the complete bounded decision; its linked API audit records the pinned Flutter classification.

This admits Image/Image.asset/Image.network with frameBuilder placeholders and errorBuilder replacements, using existing providers, native loaders, native image views, ordinary widget composition and ADR-0045/0047 live hosting. No progress protocol, renderer, cache, public Avatar or interaction owner is added. ABI8, NATE and NATM/NATR23 remain unchanged. Native pixels do not own structural layout.

Approval is authorization to implement, not evidence of conformance or runtime acceptance. The [task report](../tasks/reusable_image_composition_2026-11-07/README.md) must distinguish implementation checks, independent Flutter evidence, rendered/native acceptance, unavailable runtimes, deferred APIs and APIs without an approved mapping. Phase 15 remains open.

## Android bundled image acquisition amendment · 2026-11-28

Managed `Image.asset` sources read and decode on an Android host worker.
FreshLine paging traces measured 5–7 ms of bundled bitmap decode inside
the UI-thread transaction when a neighboring page mounted. The public
contract already delivers ready and failure asynchronously to Dart.

The host admits one worker job at a time. Waiting sources stay in their
existing mounted load state until selected. Source replacement, clearing,
unmount and host reset invalidate the same load identity. Only the main
thread publishes decoded pixels or a load error, after verifying the
current view, native state, load and source token. The native decoder,
asset key, ready dimensions, failure category and placeholder behavior
stay as specified above.

`DecorationImage` uses its existing synchronous bundled asset path,
including the precommit geometry and bitmap validation for `centerSlice`.
This amendment adds neither a decoded image cache nor an ABI change.
