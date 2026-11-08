# Stretchable image decoration — original scoped proposal

Historical proposal extracted without changing its contract wording. Its pending
approval language is superseded by [the recorded approval](../app_bar_supplementary_content_2026-11-07/APPROVALS.md).
The complete pre-relocation documents remain in the shared history archive.

## B — stretchable native bubble decoration

Expected: small incoming/outgoing tails and rounded corners at natural bubble sizes.
Current BoxDecoration supports rectangles/circles/radii; it has no tail path.
Arbitrary clipped/rotated fragments would disguise that missing capability.

Proposed admission: existing Flutter DecorationImage.centerSlice: Rect?, currently
absent from Natively. Extend DecorationImage and the existing decoration-image
measurement/serialization/native drawable owners, not the concurrent Image widget.
Use original local nine-slice bubble rasters with transparent tail margins,
fixed corner/tail regions and a stretchable interior. Eight palette/side/direction assets
are example artwork, not proprietary source or screenshot extractions. Content
padding reserves the tail; the entire bubble retains natural constrained sizing.

Native public paths: UIImage.resizableImage(withCapInsets:resizingMode:.stretch)
and Android NinePatchDrawable. The pinned Flutter contract determines source
coordinates, image scale, fit/repeat restrictions and undersized-destination behavior;
verify the complete DecorationImage public surface before admission. Native density,
RTL/matchTextDirection, loading/update/clearing and too-tight constraints require
independent comparisons. No new dependency, path renderer or layout owner.
Amend the decoration/native mapping admission; leave Image.centerSlice deferred.

Minimal reproduction: same message at short/long/multiline/quoted natural widths;
current radius-only decoration lacks a tail at every size. Acceptance must show
fixed logical corner/tail dimensions while the center stretches on both platforms.
