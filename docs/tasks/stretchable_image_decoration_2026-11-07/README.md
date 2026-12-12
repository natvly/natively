# Stretchable image decoration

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

**Exact proposed API:** add pinned Flutter `DecorationImage.centerSlice: Rect?`,
default null. Existing null behavior stays unchanged. Initial admission is bounded
to an asset image, positive interior source rect, `fit:null` or `BoxFit.fill`, and
`repeat:noRepeat`. Null fit with centerSlice means fill, as in pinned Flutter.
Other combinations fail explicitly rather than silently stretching incorrectly.
The existing provider's scale maps pixels to logical image dimensions.

**Representation:** optional four-double source rectangle in the existing
decoration-image payload, with native validation/capability admission. It is in
source-image logical coordinates, not destination coordinates. No extra native
view, path drawing, dependency or measurement algorithm. Clearing restores the
ordinary decoration image. Native source size/scale determine cap insets once.
Amend the existing decoration admission in ADR-0015 and the relevant property
tables; do not alter the concurrent Image work.

**Observed independent mappings:** UIKit resizable UIImage with capInsets 10
preserves source caps for a 26×26 logical image rendered at 96×40 and 240×90,
at native source scales 1/2/3. Android's compiled NinePatchDrawable renders the
same fixture at density 3; independent sampled pixels retain red top-left, blue
bottom-left and green center. These diagnostic colors are not Chat artwork.

**Tight destination boundary:** pinned Flutter asserts at 16×16 because the fixed
caps total 20 on each axis; native APIs still render. Therefore do not blindly
delegate that invalid combination and claim Flutter equivalence. Proposed bounded
contract rejects a centerSlice destination smaller than the fixed cap sums, in all
build modes, with a clear unsupported-combination error. Parent constraints are
never overridden and no minimum magic size is substituted. This restriction is an
explicit admission limit; independent native compression is not Flutter parity.
Acceptance must include this failure, valid tight constraints, fractional scale,
loading/update/clearing and both platforms at several densities.

**Complete pinned DecorationImage constructor audit (13 parameters):**

| Parameter | Classification for this proposal |
| --- | --- |
| image | Admitted existing managed asset path; provider limitations remain documented. |
| onError | Deferred to image-loading/error callback surface; not silently accepted. |
| colorFilter | Deferred to native image color-filter admission. |
| fit | Existing admission retained; with centerSlice initially only null/fill admitted. |
| alignment | Existing concrete Alignment admission retained; directional AlignmentGeometry deferred. |
| centerSlice | Proposed admission above; currently absent. |
| repeat | Existing admission retained; centerSlice requires noRepeat. |
| matchTextDirection | Existing explicit rejection retained; native mirroring admission deferred. |
| scale | Deferred decoration-level scale; existing ImageProvider scale remains usable. |
| opacity | Existing admission retained. |
| filterQuality | Deferred native sampling-quality mapping. |
| invertColors | Deferred native color inversion mapping. |
| isAntiAlias | Deferred native image-edge mapping. |

Readonly properties follow the same classifications; equality/hash must include the
new rect. Example-specific artwork, direction variants and content padding belong in
[Chat integration acceptance](../chat_example_2026-11-07/FRAMEWORK_WORK.md#bubble-artwork-acceptance).

## Evidence ownership and limits

Evidence is under `evidence/native-contracts/`. Original captures, JSON and logs were moved
byte-for-byte. The combined native harness is retained once in
[AppBar probe support](../app_bar_supplementary_content_2026-11-07/probes/shared/); its text/stretch outputs are partitioned into
their respective task folders. Harness bundle identifiers and historical temporary
paths remain unchanged to preserve provenance. They are not framework feature names.
The shared [relocation ledger](../app_bar_supplementary_content_2026-11-07/RELOCATION.json) maps
every old path to its current location and records the unchanged SHA-256.

## Existing abstractions and ownership

Existing abstractions inspected:
- DecorationImage/BoxDecoration and existing managed ImageProvider scale.
- NativelyBoxDecorationDrawable and the iOS decoration-image layer owner.
- Native UIImage cap insets and Android NinePatchDrawable.

Reason a new abstraction is necessary:
- None. Extend the existing decoration configuration and native image owners;
  preserve the separate Image widget work.

Ownership analysis:
- Dart owns immutable source rectangle, fit and structural destination constraints.
- Natively owns validation, asset-scale adaptation and retained decoration updates.
- UIKit/Android own stretching and image painting.

Platform requirement being satisfied: fixed image caps remain fixed while the
center stretches. Existing native decoration owners are sufficient; centerSlice
configuration is the missing admission. No custom path renderer is introduced.

Flutter API verified: the complete 13-parameter DecorationImage audit is above.
Flutter baseline: 3.47.2, pinned commit
`d3b14c876900e553bc736ca19295fc09e3853e8e`.
Intentional deviations: only the documented asset/null-or-fill/no-repeat subset
is admitted. Too-small destinations are rejected in every build mode. Full Image
centerSlice, image mirroring and deferred decoration parameters remain separate.

## Implementation representation — 7 November 2026

The approved four-double rectangle is the optional existing-property value
`imageCenterSlice`, encoded as a comma-separated `left,top,right,bottom` string,
matching decoration's existing numeric geometry properties. Null clears it.
Native batch preflight validates the final combined source/scale/fit/repeat/frame
before applying any mutation, using the existing managed asset loader. Missing
assets, out-of-source rectangles and too-small destination frames fail explicitly.

The independent optional export
`natively_{ios,android}_decoration_image_stretch_version()` returns 1; absent is 0.
It is carried in the existing ingress measurement context, independently of Image
widget admission. Old hosts reject only this opt-in before materialisation.
There is no new mutation opcode, view kind or transport path.

The existing iOS image layer uses Core Animation's native `contentsCenter` nine-grid
with `contentsScale` equal to provider scale. This is the existing CALayer painting
owner's equivalent of resizable image cap insets, avoiding a new raster renderer.
Android's existing decoration drawable uses native NinePatch drawing with source
pixel divisions; density/provider scale are applied to its canvas, never to the
cached bitmap. Fractional logical coordinates map to source-pixel divisions using
native integer pixel rounding on Android; acceptance must measure that boundary
rather than claiming subpixel-exact cross-platform raster parity.

Public native references: [CALayer.contentsCenter](https://developer.apple.com/documentation/quartzcore/calayer/contentscenter)
and [NinePatch](https://developer.android.com/reference/android/graphics/NinePatch).
