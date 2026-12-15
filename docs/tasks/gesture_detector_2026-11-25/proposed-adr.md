# Proposed ADR · GestureDetector ownership and native event contract

**Status** Withdrawn after owner review. The owner retained platform ownership
of gesture recognition and winners, and declined the proposed tap-move
semantics. This records the proposal that was reviewed. The native mapping
assessment is in [native-first evidence](native-first.md).

## Decision needed

The complete Flutter 3.47.2 API requires two different kinds of ownership. An app
gesture on a Natively composition needs candidate routing and pre-recognition
callbacks. A native button, editor, scroll view or navigator already has a
platform owner. The proposed contract gives Natively a local competition among
explicit application detectors and keeps native controls, scrolling, editor
selection, system Back and accessibility focused on their existing owners.

Approve the following behavior before implementation:

1. Allow **scoped host-side routing and recognition for explicit application
   detectors**. UIKit and Android remain authoritative for the controls and
   native interactions they deliver. When a native control or subsystem owns
   the stream, a competing detector stops receiving ordinary callbacks and
   receives any cancellation due under its own lifecycle. Same-axis native
   scroll, editor gestures and app detectors may select a different winner
   than an all-Flutter widget tree. General framework authority over native
   target selection, overriding native winners, and replaying input would be
   a separate architecture change. If the native ownership priority differs
   from the product contract, return to review before choosing a wider boundary.
2. Deliver **`onTapMove` on supported primary-pointer moves during a pending
   tap**, including when it is the only tap callback. Flutter 3.47.2 declares
   it but never wires it to its tap recognizer. The pinned oracle reproduces
   that omission. The proposal implements the documented purpose and records
   an explicit pinned-baseline departure. The other choice is a documented
   compatibility no-op, which would require changing the current requirement
   to implement every parameter.

Both decisions affect release. Release requires the agreed complete contract on
iOS and Android with native and oracle evidence, including applicable input
availability boundaries.

## Evidence

The pinned Flutter oracle reproduces these distinct results:

- An empty translucent foreground detector and an overlapping lower sibling
  both enter the hit path. If the foreground registers only tap, the sibling
  can recognize a horizontal drag. With opaque foreground it cannot.
- Nested taps both emit provisional down at the press deadline. Inner tap
  wins and the outer emits cancel. A failure requirement alone must be
  checked against these provisional callbacks, since the losing recognizer
  can already have invoked application code.
- The documented tap-move callback stays quiet in both its only-callback case
  and alongside a working `onTap` in Flutter 3.47.2.
- For a proper pan-zoom stream, scroll-to-scale retains the cursor anchor and
  multiplies physical scale by `exp(pan.x * factor.x + pan.y * factor.y)`.

UIKit hit testing returns the frontmost eligible descendant. Ordinary UIKit
recognizers receive touches hit-tested to their attached view or its
descendants. With stock hit testing a recognizer attached to an overlapping
sibling outside that path will never receive the stream. Android ViewGroup
can dispatch to a descendant, handle the stream, or intercept and cancel the
descendant. A child receiving a handled down does not also start an
independent down on an overlapping sibling. A stock recognizer/listener
attached only to each detector is therefore insufficient, even before
thresholds and velocity are considered.

- [UIKit UIView hit testing](https://developer.apple.com/documentation/uikit/uiview/hittest(_:with:))
- [UIKit gesture recognition and cancellation](https://developer.apple.com/documentation/uikit/uigesturerecognizer)
- [Android ViewGroup touch dispatch](https://developer.android.com/develop/ui/views/touch-and-input/gestures/viewgroup)
- [Flutter 3.47.2 detector constructor and recognizer wiring](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/widgets/gesture_detector.dart#L223-L1269)

## Existing abstractions inspected

- `NativeControl`, `NativeControlRoot`, logical nodes and
  `DelegateNativeTreeMaterializer` own compatible element-to-host identity.
- Existing UIKit `NativelyTapGestureRecognizer` reports recognized tap and
  deliberately observes native text selection without cancelling it. Android
  click event registration preserves the control click listener. Neither
  provides down, cancel, multitouch details, or candidate discovery.
- `NativelyViewGroup` already owns container dispatch for publication.
  `NativelyScrollView`, UIKit scroll views, and the platform navigation
  adapters own their existing input and cancellation policies.
- The existing mutation/property model, event descriptor, FFI dispatcher and
  runtime ingress carry retained configuration and semantic notifications.

A new detector-specific host adapter is necessary because layout-only ancestors
lack an input object and the existing event registration has no mechanism to
express a detector's full configuration or report its provisional events.
Retain existing frame, layout, event and native-host infrastructure. Prefer an
unpainted proxy materialization preserving the child's layout and ordering.
Assess overlap at the existing local composition boundary. A composite
hit-test probe must establish where the native adapters can see that stream
without intercepting unrelated descendants. The proposed authority does not
imply a root/window router or a global gesture registry.

## Ownership analysis

- Dart owns immutable configuration, the API and callback identity, existing
  bounds and transforms, and application state changed by a callback.
- Natively owns admission, routing and arbitration among explicit application
  candidates within a native composition, any gesture calculations missing from
  native primitives, and conversion to the agreed callback details.
- UIKit and Android own input delivery and cancellation, active interactions in
  their controls and subsystems, and assistive activation. Reuse platform
  recognizers and metrics where they preserve the public contract.
- Platform requirement: input consumption and control cancellation occur on the
  native dispatch thread. Native input cannot wait on a Dart rebuild or be
  restarted by callback-driven reconciliation.
- Existing ownership is insufficient for app-defined candidate routing.
  Existing text, scroll and Back authority is sufficient and should remain in
  place. Distinguish loss before recognition from terminal cancellation after
  recognition. Only fire callbacks the corresponding public lifecycle defines.

## Proposed event boundary

Use the existing typed property mutations and event registration for one
detector-specific logical type and a capability-gated configuration. Publish
configuration coherently with the node and callbacks. Compatible rebuilds keep
native identity. Replacing an app callback must never restart active native
input. Removed/detached candidates cannot deliver later successful
callbacks. The structural removal and platform terminal behavior must be
verified under ADR-0028.

Reuse the current platform-thread event dispatcher with a versioned payload
carrying the specific recognized or provisional callback and its logical
positions, device/velocity/scale details and source timestamp where applicable.
Use the same event descriptor and typed payload in development and FFI.
Require a validated host capability before sending the new configuration.
No synchronous Dart answer should decide input consumption. The host
borrows payload buffers only through synchronous event ingress. Existing
runtime deferral owns reentrancy during mutation application. Final field
encoding and host negotiation belong in the ABI amendment after the probes
establish the data that can be supplied faithfully.

## Alternatives

- **Stock recognizers only.** Good fit for an isolated native tap or pinch.
  A single native hit branch cannot express the measured translucent-sibling
  result. Independent native pinch/rotation recognizers also do not establish
  unified scale/rotation/pan lifecycle or axis scale. This option needs a
  narrower public contract and would require a separate product decision.
- **Global Flutter-style routing and recognition.** Could approximate Flutter's
  system among Dart-defined render targets. It cannot stay faithful where it must
  overrule a Natively native control to reproduce a Flutter winner. It expands
  the authority and lifecycle boundaries well beyond this widget. The proposal
  does not depend on this alternative.
- **Local app competition under native ownership.** Proposed. Prove the native
  interception/admission rules first. If a scoped adapter cannot meet overlap
  and nested control tests without overriding active native owners, return
  with the exact failing case for review.

## Required evidence before implementation continues to public admission

1. Verify the local composition probe on both platforms. Test overlapping
   siblings for all hit modes, nested detectors losing after provisional down,
   and a child native button inside a row.
2. Verify native takeover, cancellation and mounting in scroll views, native
   Back, editor selection, and hit-test geometry/transform composition.
3. Verify a combined touch or indirect-input scale lifecycle against the
   pinned oracle. Include movement, rotation, count changes, signed
   velocity, timestamps and pan/drag drag-start policies.
4. Establish access to button masks and pressure ranges, trackpad scroll
   versus pinch and physical accessibility actions. Hardware that cannot
   produce a suitable native signal is a different result from a missing
   host mapping. Test both sides of every declared OS availability boundary.
5. Once implementation is approved, add widget contract, host and ABI
   coverage with separate physical interaction tests. Exercise identity,
   callback changes, cancellation/removal, reload/restart and retired
   route isolation. Repeat the public API audit before public admission.

Relevant existing decisions include ADR-0002, ADR-0003, ADR-0006, ADR-0017,
ADR-0019, ADR-0021, ADR-0023, ADR-0024, ADR-0027 and ADR-0028.
