# ADR-0057 — Coherent standalone accessory geometry during detached Search

Status: bounded ABI and ownership contract approved in coordinating review.
The cold iPhone Search motion and current-layout acknowledgement were
verified in the [release candidate](../tasks/navigation_bar_release_candidate.md#detached-search-accessory-motion).

## Context

[ADR-0045](0045-native-subtree-hosting-for-appbar-composition.md#paired-uikit-bottom-accessory)
and the [NavigationBar contract](../NAVIGATION_BAR.md) give UIKit the accessory
allocation and Dart the hosted content layout. The current allocation event
leads to an ordinary framework frame. On Search Open and Close, UIKit can
start animating the accessory before the child frames from that frame arrive.
The trailing controls can move in the opposite direction and then jump.

On iOS 27.0 on the iPhone 17e simulator, a matched first Open moved the
allocation from 348 × 48 to 334 × 48 points. Chat's Forward glyph moved
13.9 points between adjacent decoded frames on Open and Close. Stock
UIKit moved about 1 point. Applying previously committed complete
endpoint frames during UIKit's own layout matched stock on revisited
widths. The cold offer required a new native paragraph measurement at
201 points. The existing cache entry was for 215 points, so the earlier
read-only probe correctly refused it. The independent action offsets
are calculable for Chat's tight Flex, but updating them alone overlaps
the old label frame and leaves no canonical restoration after a reversal.
[Release evidence](../tasks/navigation_bar_release_candidate.md#detached-search-accessory-motion)

## Approved scope

Admit a synchronous, whole-accessory frame update for an already committed
direct standalone Scaffold accessory during the regular-to-regular width
change associated with detached Search. Start on compact iPhone, iOS 27
or later. A live Search association and a native allocation from UIKit
are required. Closing can lay out the returning accessory before native
Search selection clears, so the current selected-tab flag alone cannot
identify whether the offer is opening or closing.

Admit a width-only change at stable height, placement and other
layout-relevant environment inputs. Keep one retained presentation root,
its existing app state and its registered native descendants. Eligibility
depends on the mounted layout and native capabilities of the entire
subtree. Structural nodes must be able to copy their resolved inputs and
run their ordinary algorithm in isolation. Leaves must be able to size
from resolved inputs or use the admitted detached measurement. All
affected native geometry must be expressible as ordinary frame updates.
Stateless and stateful component wrappers are transparent to this test.
The admitted paragraph can wrap and use the resolved writing direction.

Existing public accessory content rules continue to admit display
content and native buttons and exclude text entry, independently hosted
scrolling and navigation. Content requiring fresh build-time input,
additional scoped measurement, native properties that change with
layout, or a separately owned presentation needs its ordinary layout
path whenever the frame-only contract cannot express the offer. Initial
mount, replacement, inline placement, other devices and missing host
support also continue through the ordinary allocation event. Add no
public API or necessary app parameter.

UIKit owns the real offer, placement, clipping, animation, hit testing
and native accessibility. Dart owns application state and structural
layout. Natively validates the live association, obtains intrinsic
inputs, prepares and applies the frame batch, and acknowledges its
physical result before the next diff.

### Mounted layout eligibility

The isolated pass currently supports built-in proxy, sizing, constraint,
alignment, padding, Flex and Stack layout. It reuses each node's ordinary
algorithm and copied parent data. Virtual component, inherited and
parent-data widgets contribute their resolved configuration through
those nodes. A compatible stateful component can therefore remain
mounted through the offer without running its build method.

Ordinary Text uses detached paragraph measurement. An already-resolved
Image can size from its supplied pixels. Native symbols, configured
buttons and progress indicators can reuse a resolved result under
unchanged constraints. A tight native leaf can recompute its allocation
from the new tight constraints. Plain native containers use their existing
frame and decoration application. A control with composed native-hosted
content, a leaf that needs a different synchronous measurement, or a
layout node with unproven frame-dependent native properties continues to
use the ordinary path. This includes independently hosted composed
button content and the derived clipping of an IndexedStack. These motion
limits do not change eligibility for ordinary accessory rendering.

## Preparation from the real allocation

1. In the existing accessory wrapper's UIKit layout callback, fit the
   native root to the actual allocation. While that same UIKit layout
   callback is active, ask the live Dart session for a complete frame set
   for that root and offer. Native validates the current footer, root
   association, scene/window and visibility and excludes held, staged
   and retiring content. The ordinary viewport event still reports
   allocation and resting clearance after this callback.
2. Admit only an idle, live session with the committed root and
   descendants still current and their layout inputs clean. Exclude
   pending reconciliation or publication that can affect the inputs,
   unresolved failures and recursive requests. Use the existing
   layout-relevant environment and measurement identities. A changed
   trait, scale, direction, placement, unsupported leaf or unproven
   input leaves the ordinary path in charge.
   The direct standalone projection requires the existing route
   MediaQuery around its authored subtree. The private allocation's
   keyboard intersection can change during Close without replacing
   that route data or changing the resolved layout inputs. Compare
   the other allocation inputs and continue to reject pending work
   affecting the route or accessory.
3. Run only the existing structural algorithms on isolated instances
   configured from that clean, committed subtree. Copy resolved
   constraints and immutable layout inputs from mounted framework
   configuration. Use the existing frame projection and parent-relative
   coordinates. The isolated pass has no Element owner and cannot run
   builders, inherited dependency resolution, lifecycle hooks, effects
   or a full engine/layout-owner drain. It must leave the live
   LayoutNodes, their offsets and the committed desired tree unchanged.
   Compute the whole visible geometry, including the paragraph and the
   controls. Refuse a missing, stale or invalid input, or any result that
   cannot supply frames for the complete admitted subtree.
4. An unchanged leaf constraint and resolved measurement identity can
   reuse its existing intrinsic result. For ordinary Text, construct
   the exact existing paragraph request from its resolved runs, style,
   scale, direction, wrapping, overflow and line limit and the new
   constraint computed by Dart. On first Open this means a request for
   width 201, even if width 215 is cached. On a cache miss, use
   `FfiMeasurementService.measureParagraphBatch` and the existing
   text-options NATM/NATR measurement in `NativelyMeasurementHost`.
   The iOS implementation uses the detached paragraph measurement label.
   Admit only this kind of nested native measurement on the platform
   thread, outside an active measurement, with no mounted view/layout
   writes or event delivery. The measurement result still feeds the
   normal Dart paragraph and Flex algorithms. Unsupported measurements,
   recursive entry and invalid results decline the whole operation.

## Apply and acknowledge before UIKit layout returns

After preparing all descendant frames, submit them synchronously from
the same Dart call before the wrapper's UIKit layout callback returns.
Use the existing platform-neutral `SetFrameMutation` and its current
encoder. The restricted iOS entry point accepts only a complete frame
batch for the active offer. It validates all records before the first
write, including unique expected IDs, exact current ancestry, finite
rectangles, valid sizes and ownership by that live root. The root's
outer frame stays UIKit-owned. Native applies the complete frame set
using the existing frame application semantics for those retained
views, inside the active UIKit layout. It does not enter general
`applyDecodedMutations`, which also reconciles unrelated hosted
geometry and configuration. Each admitted view's drawing, hit area
and accessibility geometry use its actual frame. There are no
presentation copies or separate hit rectangles.

Reuse the engine's commit exclusion and deferred-event handling. Reserve
the idle engine for the isolated calculation, then use its
`committingNative` exclusion for the restricted frame application and
the acknowledgement. The restricted application cannot deliver
application callbacks or drain framework work. If frame writes produce
events, keep them and subsequent ingress in the existing commit-event
buffer until the next ordinary runtime-frame callback, when the engine
is idle and the UIKit layout callback has returned. Drain them in
arrival order before normal frame processing. Prepare the data needed
for acknowledgement before invoking the validated native write. A
rejected application changes neither the registered frames nor the
observation baseline.

On successful native application, record the exact installed descendant
frames in the owning root before the synchronous callback returns.
Extend the native observation baseline from ADR-0022 to capture
acknowledged descendant frames for this one scope. Frame observations
describe already-applied native frames. They do not update widget
configuration or become the canonical *desired* layout. On the next
ordinary materialization, overlay those observations on the diff
baseline and include observed frame IDs in frame-change candidates,
including when the next desired frame equals the previous committed
frame. If complete ordinary layout agrees with the installed frames,
its desired snapshot can advance without writing those frames again.
Otherwise the regular diff corrects the installed frames. A successful
commit acknowledges exactly the observations it captured. On failed
commit the observations remain available for recovery. Use the existing
runtime-frame request for pending observations or buffered events even
when the ordinary viewport event deduplicates a rapid round trip.

On rapid reversal, a successful return to the former width replaces
the earlier observation for the same root. A refused reversal keeps
the last complete descendant frame set, clipped to the current UIKit
allocation, until ordinary layout catches up. The observed baseline
ensures that returning to the old Dart geometry can still emit a
restoring frame. Retirement clears the association and acknowledged
frames before releasing the registered views. A retired or replaced
root cannot accept a result or affect its successor. Reuse current root
identity and the synchronous call lifetime. No independent animation
clock, deferred request, publication epoch or app rebuild is required.

## Approved transport contract

Negotiate optional iOS standalone accessory layout capability 1.
Absence, an unknown version or unavailable callbacks retain the
existing path. The mutation ABI, measurement ABI, navigation metadata
and public declaration remain the same. The additions are:

- A version query and callback installation/uninstallation, following
  the isolate-local registration lifetime of ADR-0043.
- A synchronous callback with the current footer ID and accessory root
  ID as unsigned 64-bit values and the borrowed existing NATE root
  environment bytes and unsigned 64-bit byte length. The offer is the
  actual root bounds in that packet. The callback copies any data it
  uses beyond the ABI call. The return is a signed 32-bit status:
  0 complete and acknowledged, 1 busy, 2 stale or retired, 3
  ineligible, 4 preparation or application failed.
- A frame-application function taking the same footer and root IDs
  plus a borrowed existing encoded mutation batch and unsigned
  64-bit byte length. It accepts only the frame-only batch described
  above and returns the existing signed native error result. It is
  callable once during the matching active UIKit allocation call.
  Native clears that call scope on return. No borrowed pointer or
  frame request survives the call. Do not treat a calculated or
  rejected batch as a completed result.

The existing lazy-range callback serves `LazyScrollViewElement` and
can configure descendants. It stays on its current contract.

## Consequences, alternatives and reversal conditions

The cold-width measurement and isolated layout add bounded work within
native layout. Verify presented frames as well as the native call's
duration. Retain the asynchronous contract if the admitted measurement
can reenter application work, the whole-frame result cannot be validated
and acknowledged, or the time cost causes a visible regression.
Earlier viewport delivery, warm endpoint reuse, partial control moves,
sampling intermediate presentation widths and a general synchronous
framework flush do not satisfy this slice.

## Verification required before acceptance

- Compare the first Open and Close from cold launch to matched stock
  UIKit on the iOS 27 iPhone 17e. Compare note, title, Play and Forward
  against the moving capsule frame by frame. Capture the real first
  paragraph measurement, native apply and observation before the next
  diff. Record measurements and presented-frame timing for both.
- Use materially different app-authored compositions in addition to the
  matched playback fixture. Include text-only and localized wrapping
  text, multiple controls, and nested or conditional stateful content.
- Verify RTL, width-dependent wrapping with coherent text height and
  positions, geometry-only updates with zero extra app builds, one tap
  per action, retained Dart and UIKit identity, and no regression in
  first paint, Search query/results, keyboard occlusion and recovery,
  scroll collapse/reverse or conversation Back.
- Test busy/recursive, stale owner, invalid or refused measurement,
  held/retired root, removal/replacement, rapid reversal before the
  ordinary diff, native rejection, and ordinary-commit retry. Verify
  that displayed geometry, hit and accessibility bounds agree and that
  the acknowledged baseline restores even when canonical desired
  geometry returns to its former value.
- Verify omission and unsupported compositions, runtimes and hosts use
  their existing path. Use a matched public fixture when necessary and
  record any differences from the current Chat source.
