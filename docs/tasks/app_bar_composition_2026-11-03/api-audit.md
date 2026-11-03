# Logo/status/count composition API audit

Flutter API verified: existing AppBar and IconButton constructors/properties,
Stack and PositionedDirectional construction, Row/Flexible constraints and
compatible keyed State updates. No public API is added or reclassified by this
client. This is application composition through experimental ADR-0045 hosting.

Flutter baseline: 3.47.2 / Dart 3.13.2, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`, engine
`a804b261645ef8c13eb3d5c44a5c2fb0340c5539`.
The actual pinned `packages/flutter/lib/src/widgets/basic.dart` and
`material/icon_button.dart` were inspected locally. The complete AppBar,
IconButton (all four constructors and styleFrom), Text, image/decoration and
layout inventory is reused from the [avatar audit](../../reports/appbar-avatar-api-audit-2026-11-03.md),
which this task does not amend. Existing Flutter-like fields retain those
admitted/deferred/not-admitted classifications, including the whole native
button style resolver and the composed-foreground rejection.

## Complete additional constructor/property inventory

| Pinned entry | Classification for this client |
| --- | --- |
| Stack: key, alignment, textDirection, fit, children | Admitted on the existing structural layout path; no new native layout owner. Directionality resolves directional alignment. |
| Stack: clipBehavior | Admitted existing clipping mapping. Intentional existing default deviation: Natively Clip.none, Flutter Clip.hardEdge. Fixture explicitly requests hardEdge, so the default difference cannot hide a protruding dot. |
| PositionedDirectional: key, start, top, end, bottom, width, height, child | Admitted existing parent-data mapping, including null defaults and ambient direction. Fixture uses end=0, bottom=0, width=height=8 inside a 32 square, never a negative offset. |
| Corresponding stored public properties | Same classification as constructor entries. No extra public helper/constructor exists on pinned PositionedDirectional. |

Row/Flexible, SizedBox.square, Padding, ClipOval, DecoratedBox/BoxDecoration,
DecorationImage/AssetImage and Text retain their existing surfaces. This client
adds no wrapping, maxLines, ellipsis, image callback or typography inheritance
API. The image-backed inbox icon uses DecorationImage deliberately: nested Icon
inheritance inside a composed IconButton remains deferred/rejected by ADR-0045.
No Logo, Badge, Avatar, Counter or public hosting widget is introduced.

## Oracle and limits

The dedicated [oracle](oracle/test/composition_test.dart) runs against that exact
SDK: digit growth/removal/restoration, keyed State and current/disabled callbacks,
and inside-bounds directional status placement. Its output records natural
Flutter widths; those are not expected UIKit/MDC toolbar sizes. Phase 8's existing
3.44.8 Stack profile is unchanged; COMPATIBILITY_BASELINE records the identical
rendering/stack.dart blob across 3.44.8 and 3.47.2. This additional client oracle
uses the repository-wide 3.47.2 baseline.

Intentional deviations: native toolbar placement/control appearance and overflow,
finite compact title allocation with existing wrapping/clipping, composed
foreground feedback/tint exclusion, Stack's existing default clip difference,
and all previously recorded AppBar/IconButton omissions. Only ordinary native
Text titles can use expanded/collapsed bars; arbitrary expanded compositions,
independent nested actions, progress, menus and accessory rows remain separate.

Runtime contract unchanged: matching subtree capability 1; iOS16+ native API path,
Android24+ pinned MDC/AppCompat path, with old host rejection instead of dropping
essential content/actions. Existing avatar runtime execution is reusable evidence;
this task's fresh runtime coverage is recorded separately. Actual iOS16–25 and
full VoiceOver remain unverified. No executable Live Dev consumer exists.
