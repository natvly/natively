# Native call icon composition — approved and implemented

Status: owner approved this bounded admission, 7 November 2026. Implementation
and actual application acceptance are recorded separately. The combined Material raster
icon was rejected by the owner. It is withdrawn; it is not visual acceptance.

Expected: a live SF Symbols `phone` outline with a separate `chevron.down`,
positioned using ordinary Stack composition, inside the existing call/menu
IconButton. Android uses explicitly chosen Material counterparts. One native
button continues to own the menu, touch frame, accessibility and pressed feedback.
No rasterized SF Symbols, extra control or gesture handler is proposed.

## Boundary before the approved amendment

ADR-0045, “Decorative versus interactive content”, admits passive native-backed
content but defers nested Icon requiring button-provided size/tint inheritance.
`packages/natively_widgets/lib/src/native_subtree_host.dart`,
`_HostedRootElement.scopedChildElement`, previously rejected **every** nested Icon,
including explicitly styled leaves. Stack and native SF Symbol leaves already
exist. This is a Natively admission boundary, not a UIKit limitation.

Minimal reproduction: an AppBar action IconButton with a nonempty tooltip,
onPressed and `SizedBox(width: 34, height: 26, child: Stack(...))`, containing
positioned Icon.adaptive leaves with explicit size and color. Mounting fails with
“Nested Icon inheritance in composed IconButton content is deferred”.

## Smallest proposed amendment

Admit nested passive Icon leaves only when their size and color are explicit.
Keep rejecting unresolved size/tint inheritance. Each leaf uses the existing
native icon resolution, measurement and properties. Explicit weight, direction
and scaling keep their existing leaf semantics. Button/IOSButtonStyle foreground
and symbol-size overrides do not propagate into this separately styled subtree;
existing unsupported composed foreground requests continue to reject.

The existing native button owns background/pressed feedback, focus, enabled state,
accessibility label, menu and hit testing. The established ADR-0045 limitation
remains: passive content does not inherit native projected-image fade/state tint.
No synthetic foreground animation or tint is added. Descendants do not become
separate accessibility elements. Normal direct Icon projection is unchanged.

Implementation owner: natively_widgets native_subtree_host.dart. Amend ADR-0045
and the supported-surface record before implementation. No new API parameter,
native type, transport record, ABI, layout owner or interaction owner is needed.

Validation: failing-before admission regression; missing-size/color rejection;
retained icon/button identities across theme, direction and selected updates;
ordinary projected Icon unchanged; actual iOS/Android call-menu taps and matched
captures showing the handset and chevron. Native hosting geometry is reused.

Existing abstractions inspected:
- Icon.adaptive, SFSymbols.phone/chevronDown and native symbol measurement.
- SizedBox, Stack/PositionedDirectional and passive hosted content.
- IconButton/AppBar/MenuAnchor and existing native pressed/accessibility ownership.

Reason a new abstraction is necessary: none. This is a bounded admission of
explicitly styled existing leaves within the existing host.

Flutter API verified: existing Stack, PositionedDirectional, Icon and IconButton
surfaces; no new Flutter-like constructor is proposed. The existing complete
Icon and IconButton audits remain in ADR-0038 and the button API records.
Flutter baseline: Flutter 3.47.2 / Dart 3.13.2.
Intentional deviations: explicit adaptive pairing and SF Symbols on iOS are
Natively extensions; passive composed foreground feedback has the existing
ADR-0045 limitation.

## Implemented acceptance

ADR-0045 and the public documentation were amended before the admission changed.
Explicit size/color leaves now mount; missing size or color still rejects. Both
platforms have retained button/leaf, RTL, larger text, selected/disabled update and
clearing regressions. Actual menu checks are linked from CONTINUATION_VALIDATION.md.
The owner requested that their latest positioning be retained; physical right: 1,
top: 9, size: 10 is preserved. Bold is limited to iOS because the Android bundled
Material font has no bold face. No new API or hosting geometry was introduced.
