# Complete decision-specific MenuItemButton styling audit

S1–S3 owner-approved on 5 November 2026; bounded implementation under validation.
The prior complete [menu audit](../../api-compatibility-review-2026-11-04/baseline-audit.md)
and [accepted subset](../../api-compatibility-review-2026-11-04/menu-anchor-surface.md)
are reused. Their earlier runtime/fallback statements are superseded by ADR-0047's
accepted initial availability amendment, not reinstated by this audit.

Flutter API verified: all 17 MenuItemButton constructor parameters/stored public
properties, enabled and other relevant public members; all 26 styleFrom parameters;
all 25 ButtonStyle constructor fields and relevant methods; all 8 WidgetState values.
Flutter baseline: **3.47.2 / Dart 3.13.2**, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`.
Sources read using `git show` from the local Flutter Git object database, without
changing its checkout. Installed Dart 3.13.5 is not the compatibility baseline.

Primary pinned source:
- [MenuItemButton](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/menu_anchor.dart#L931): constructor931–949; styleFrom1115–1142, delegates to TextButton; build1235 onward merges menu defaults/theme/style before creating its internal TextButton.
- [ButtonStyle](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/button_style.dart#L164): constructor164 onward; copyWith428, merge489, hash523, equality555, diagnostics591, lerp712.
- [ButtonStyleButton resolution](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/button_style_button.dart#L377): state resolution, icon fallback, and resolved text foreground601.
- [WidgetState](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/widgets/widget_state.dart).

A = already admitted within existing experimental restrictions. P = approved bounded experimental admission in S1–S3. D = deferred to the named later native
slice with a concrete candidate path. N = not admitted full Flutter semantics.
P/no-op is an explicit approved platform compatibility behavior, not absence
mistaken for support. No global ButtonStyle constructor member is added here.

## MenuItemButton: all 17 parameters and corresponding properties

| Entry | Admission classification |
| --- | --- |
| key | A unchanged declaration identity/membership token. |
| onPressed | A unchanged; null disables; current callback once after selection validation. |
| onHover | N unchanged; no uniform public UIKit row-hover observation contract. |
| requestFocusOnHover | N unchanged; native focus policy is not this explicit Flutter policy. |
| onFocusChange | N unchanged; no UIAction row-focus stream is admitted. |
| focusNode | N unchanged; no public focusable UIAction View association established. |
| autofocus | N unchanged; no cross-platform row focus request. |
| shortcut | D unchanged, later native menu keyboard-shortcut registration/label slice, not decorative text alone. |
| semanticsLabel | D unchanged, later native row accessible-name override slice. Native label remains accessible name. |
| style | P `ButtonStyle?` with six bounded projections and explicit no-ops below. No full Flutter theme/rendering contract. |
| statesController | N unchanged. Pinned type is `MaterialStatesController?` (deprecated alias); do not introduce a different-looking signature or native transient-state stream. |
| clipBehavior | N unchanged; native owns menu clipping. |
| leadingIcon | A unchanged resource/direction/color projection; explicit child Icon.color wins. Icon.size/fontWeight/applyTextScaling/semanticLabel remain outside that child projection; style.iconSize is a separately bounded native input. |
| trailingIcon | N unchanged; native check/branch indicator is not arbitrary widget placement. |
| closeOnActivate | A true only; false still rejected, never accepted as a no-op. |
| overflowAxis | N unchanged; native row wrapping/layout differs. |
| child | A optional Widget? signature; restricted to nonnull nonempty plain Text. Styled/arbitrary Text children remain unadmitted; use the approved row style. |

Public enabled getter: A, exactly onPressed!=null. Natively createElement/lifecycle
remain its implementation. Flutter createState, StatefulWidget subtype identity,
defaultStyleOf, themeStyleOf and debugFillProperties/Flutter diagnostics remain N.
Inherited Widget key follows its existing admission. No new static helper is needed.

## ButtonStyle: all 25 parameters/properties

The same object may be shared across ordinary buttons and menu declarations.
The menu interpretation below **does not relax or change ordinary-button policy**,
including Android's existing ordinary-button shape rejection. Eleven properties
already exist in Natively but have a menu-context no-op. Eight baseline properties
do not exist in Natively's ButtonStyle and are not added just to ignore them.

| Entry | Menu mapping / Android | Menu mapping / UIKit |
| --- | --- | --- |
| textStyle | P fontSize/weight/style/family into the native Text slot; textStyle.color is a no-op: use foregroundColor. | P accepted no-op, all 5 existing TextStyle fields; native title typography/color. |
| backgroundColor | P native MenuItemColors container/disabledContainer. | P accepted no-op; native row/background. |
| foregroundColor | P native text/disabledText; fallback for an otherwise untinted leading icon. | P label no-op; fallback tint for an otherwise untinted image only. Does not make the action destructive. |
| overlayColor | P accepted no-op; native interaction feedback remains. | P accepted no-op; native highlighting remains. |
| shadowColor | N absent from existing shared type; no new Flutter shadow contract. | N same. |
| surfaceTintColor | N absent; no new Flutter elevation overlay contract. | N same. |
| elevation | D existing later native button elevation slice; no menu admission now. | D same named shared-type slice, no arbitrary UIKit row elevation mapping. |
| padding | P native contentPadding; directional insets resolved from current menu direction. | P accepted no-op, native spacing. |
| minimumSize | P accepted no-op, native row minimum and edge fitting. | P accepted no-op, native menu sizing. |
| fixedSize | P accepted no-op, native row sizing. | P accepted no-op. |
| maximumSize | P accepted no-op, native popup constraints/scrolling. | P accepted no-op. |
| iconColor | P native leadingIconColor/disabledLeadingIconColor unless explicit Icon.color. | P existing UIImage tint path unless explicit Icon.color; UIKit owns disabled/highlighted appearance. |
| iconSize | P leading Icon slot size, logical dp; absent leaves MenuDefaults.LeadingIconSize. | P accepted no-op, native image fitting. |
| iconAlignment | P accepted no-op; leadingIcon remains native leading. | P accepted no-op. |
| side | P accepted no-op, no custom row border. | P accepted no-op. |
| shape | P accepted no-op; keep official grouped/stateful Expressive shapes. | P accepted no-op, no custom clipping/background. |
| mouseCursor | D existing later pointer/cursor subsystem; not added here. | D same shared-type slice. |
| visualDensity | P accepted no-op, native menu density. | P accepted no-op. |
| tapTargetSize | P accepted no-op, native row interaction target. | P accepted no-op. |
| animationDuration | N absent; motion remains native-owned. | N same. |
| enableFeedback | P accepted no-op for menus, native sound/haptic/interaction policy. | P accepted no-op. |
| alignment | P accepted no-op; native label/icon arrangement. | P accepted no-op. |
| splashFactory | N absent; no Flutter ink renderer. | N same. |
| backgroundBuilder | N absent; no custom row background widget renderer. | N same. |
| foregroundBuilder | N absent; no custom row foreground widget renderer. | N same. |

TextStyle's existing 5 fields are exhaustively covered above. FontSize is native
scalable text (sp) on Android, not a copied Flutter pixel metric. Weight/style/family
use public native typography; existing Typeface family resolution can feed Compose's
public `FontFamily(android.graphics.Typeface)` adapter. Unspecified fields inherit
the native Material typography rather than Natively's ordinary Text defaults.
Unknown family behavior follows the existing public Android system-family resolver,
not a new font loader. No new TextStyle fields or font subsystem are admitted.

Relevant ButtonStyle members: existing constructor/copyWith/merge/equality/hash
are A for the existing 17-field shared type; their current semantics are reused,
not changed by menus. Full 25-field copies/merges are N until those fields are
separately admitted. `ButtonStyle.lerp` and Flutter debugFillProperties/type
diagnostics retain the existing deferral to the animation/value/diagnostic
subsystem; this slice admits none of those methods or native interaction
animation from them. copyWith(null) retains an existing value, as in Flutter; **clearing means
supplying a new style with that field absent, or style:null**, not using copyWith
to pass null. No change to global merging or ordinary-button themes is proposed.

## All8 states and precedence

| WidgetState | Menu behavior |
| --- | --- |
| disabled | P present iff row.onPressed==null; resolve mapped properties with `{disabled}`. Still no activation. |
| hovered | Native-owned; no such Dart state supplied, no hover-only branch projection. |
| focused | Native-owned; no such Dart state supplied. |
| pressed | Native-owned; no such Dart state supplied. |
| dragged | No admitted row-drag state; not supplied. |
| selected | Not supplied to MenuItemButton: it has no checked/selected value parameter. CheckboxMenuButton remains separate and unchanged. |
| scrolledUnder | No admitted command-row state; not supplied. |
| error | No admitted command-row state; not supplied. |

Enabled command rows resolve against the empty set. Supplied no-op state
properties resolve for data validation only, with no native projection. There is no enumeration of
transient state combinations, row interaction observer, frame polling or Dart
replay. A resolver can return null to retain native defaults for the current
state. A hover-only property resolving null for empty/disabled is a deliberate
no-op; a constant value still applies for the whole native interaction. Resolution
is snapshot-time and does not claim Flutter's full WidgetStateProperty behavior.
Explicit child Icon.color > resolved style.iconColor > resolved foregroundColor
for icon fallback > platform default. ForegroundColor alone controls the Android label
color; textStyle.color is deliberately not a competing color channel. No menu-row
Theme/ButtonTheme inheritance is newly admitted; omission means native defaults.

## MenuItemButton.styleFrom: all 26 arguments

The method remains absent/N as a **whole**, so no Flutter-looking partial helper
is invented. The table distinguishes available building blocks from admission.
Direct ButtonStyle construction is sufficient for the approved implementation
under S1; another static convenience API is unnecessary now.

| Exact pinned arguments | Classification / path |
| --- | --- |
| foregroundColor, backgroundColor, disabledForegroundColor, disabledBackgroundColor, iconColor, disabledIconColor | D to a later menu styleFrom convenience facade; the approved direct ButtonStyle colors give a concrete native path. |
| iconSize, textStyle, padding | D to the same convenience facade, bounded native inputs above. |
| overlayColor, minimumSize, fixedSize, maximumSize, side, shape, visualDensity, tapTargetSize, enableFeedback, alignment | D to that facade only if its contextual no-op contract is separately approved; not direct native drawing promises. |
| enabledMouseCursor, disabledMouseCursor | D later pointer/cursor subsystem plus helper admission. |
| shadowColor, surfaceTintColor, elevation, animationDuration, splashFactory | N in this menu helper now; full semantics are not mapped/admitted. The separate global elevation investigation does not admit this helper. |

Count:6+3+10+2+5=26. No styleFrom iconAlignment parameter exists in this pinned
MenuItemButton helper. No destructive/selected/group API is invented.

Intentional deviations: restricted native declaration rather than Flutter row
rendering; native theme/defaults; empty/disabled snapshot resolution only; native
feedback/layout; per-platform no-ops above; unchanged asynchronous lifecycle and
availability. A complete audit is not a full compatibility claim or evidence that
the styling has passed native/runtime acceptance.
