# Proposed ADR-0047 amendment: native command-row styling

**S1–S3 APPROVED by the owner on 5 November 2026; implementation in progress.**
Approval provenance: owner reply to call_d44c12596ae243428897afd39df67267: “Approve S1–S3”. The approval covers only S1–S3 below. All accepted MenuAnchor/MenuController,
runtime availability, button composition, native interaction and lifecycle owners
remain. F1 is rejected/closed, F2 unapproved, N1 pending/unimplemented. This proposal
does not reopen them. The [audit](api-audit.md) classifies every relevant pinned API.

## S1 — exact public surface and compatibility behavior

Add exactly one parameter/property to the existing restricted declaration:

```dart
const MenuItemButton({
  Key? key,
  VoidCallback? onPressed,
  ButtonStyle? style, // new; default null
  Widget? leadingIcon,
  bool closeOnActivate = true,
  Widget? child,
});
final ButtonStyle? style;
```

No other constructor or class gains styling. CheckboxMenuButton and SubmenuButton
remain unchanged; a MenuItemButton **inside** a SubmenuButton accepts the same
style. No new ButtonStyle fields, styleFrom method, theme class or semantic
destructive attribute is added. Ordinary buttons gain no menu input/configuration.
Null callbacks still disable whole triggers or individual items independently.

Native mappings, null behavior and clearing are part of the contract:

| Property | Android 24+, existing official Expressive row | UIKit 17.4+, existing UIMenu/UIAction |
| --- | --- | --- |
| foregroundColor | MenuItemColors.textColor or disabledTextColor; icon fallback below. | No-op for title; image fallback below only. |
| backgroundColor | MenuItemColors.containerColor or disabledContainerColor. Native Surface still draws and animates. | No-op. No public arbitrary UIAction background color. |
| iconColor | Final image tint after precedence below; native leading slot. | Existing `UIImage.withTintColor(..., renderingMode:.alwaysOriginal)` path. UIKit owns displayed disabled/highlight feedback. |
| textStyle | Native Text slot fontSize/weight/style/family, inheriting omitted Material typography fields; color no-op, use foregroundColor. Size is native scalable text; no Flutter pixel promise. | All fields intentional no-op; native menu typography/color. |
| padding | Public contentPadding, directional values resolved to current LTR/RTL. Logical dp; native still owns menu fitting/minima. | Intentional no-op. |
| iconSize | Public leading Icon size in dp, only when there is an icon. | Intentional no-op; UIKit fits the image. |
| Other 11 existing ButtonStyle properties | Intentional no-op: overlayColor, minimumSize, fixedSize, maximumSize, alignment, iconAlignment, side, shape, visualDensity, tapTargetSize, enableFeedback. | Same contextual no-ops. |

For each mapped property: **absence, style:null or a current-state null resolution
means the native default**, not an explicit copy of a Flutter/default color/metric.
Empty ButtonStyle has the same appearance as omission. Replacing a field with an
absent field restores its default at the next native menu configuration/opening.
copyWith(null) does not clear a field. For TextStyle, omitted fields inherit native
row typography; clearing the entire textStyle restores it completely. For padding,
zero is an explicit request and is distinct from omission. For iconSize, no icon
means no new icon/content is created. Native row minima and edge constraints still
apply; explicit inputs do not authorize a custom renderer or overridden focus target.

Resolve each supplied state property only for the current command state: empty set
if enabled, `{WidgetState.disabled}` if onPressed is null. Disabled-state values
may customize appearance but **cannot enable selection**. No hover/focus/pressed/
dragged/selected/scrolledUnder/error states are observed or synthesized. Native
components retain transient interaction/feedback. No per-state wire table or
statesController is added. Resolver null falls through to the native default;
there is no implicit copy of the enabled value into the disabled branch.

Tint precedence, on both platforms:
1. Explicit supported leading Icon.color.
2. Current resolved style.iconColor.
3. Current resolved style.foregroundColor as icon fallback.
4. Native default.

The UIKit foregroundColor limitation is explicit: this may tint an image without
changing the text. Neither red nor any other color implies `.destructive`.
TextStyle.color is a documented no-op on both platforms; use foregroundColor for
the supported Android label projection. Explicit Icon geometry restrictions remain;
style.iconSize does not silently admit Icon.size/fontWeight or arbitrary row Widgets.

Valid existing shared ButtonStyle inputs lacking a menu mapping **do not throw**
because of platform/runtime inability. They retain native defaults. This is a
menu-context compatibility amendment, not permission to relax existing ordinary
button validation (including Android button shape policy). Known invalid resolved
input still fails before publication: nonfinite mapped numbers, out-of-range
encoded ARGB, negative/nonfinite mapped size/insets, malformed typed payloads, and
existing invalid style value invariants. Size zero is valid; padding must be
finite/nonnegative for this admitted native projection. Typography fontSize must
be finite/nonnegative, fontWeight/style use existing enum/range validation, and
fontFamily is a string interpreted by the existing native system-family resolver.
Validate those values on UIKit too before their documented no-op. Resolve supplied
no-op properties for current-state data validation, but do not serialize or apply
them. Colors, including overlayColor and textStyle.color, must fit UInt32 ARGB.
For size-bound no-ops, minimum dimensions are finite/nonnegative; maximum and
fixed dimensions may be positive infinity but not NaN/negative, and maximum must
not be below minimum. No-op side widths and existing rounded radii are finite/
nonnegative, side colors fit ARGB, alignment coordinates are finite, and density
retains its existing finite -4 through4 invariant. Ordinary-button mapping limits,
such as nine-position alignment or native shape restrictions, do not become
invalid-value rules for a documented menu no-op. Existing typed enums and value
constructor invariants remain. Do not probe unobservable resolver combinations
merely to validate never-used branches. Validation adds no native geometry or
interaction observation, and calls no resolver for an unavailable transient state.

## S2 — exact descriptor and capability extension

Use existing menu capability export/context, introducing known value **4**, which
includes existing version 3 body/hierarchy support and the bounded row-style schema.
Android advertises 4 on its admitted hosts; UIKit advertises 4 on 17.4+, 0 below 17.4.
No new capability service, C signature, measurement packet field, ABI8 mutation
opcode or lifecycle/select event format. Existing subtree2/NATM23 prerequisites
remain. Update all exact-known-value checks and context propagation tests.

New hosts accept existing descriptor 2/3 unchanged. New Dart accepts known 2/3/4:
- Unstyled flat AppBar on capability 2 keeps descriptor 2; on 3/4 uses unchanged 3.
- Body/hierarchy without styles uses descriptor 3 on capability 3/4.
- Any nonnull MenuItemButton.style, including an empty/no-op-only style, requires
  capability 4 and descriptor 4. Older hosts receive the existing actionable
  incompatible-host diagnostic **before publication**, rather than silently losing
  a styling contract. This is a matched-host version requirement, not a UIKit
  platform-style exception.
- Unknown versions remain rejected. Old Dart currently rejects new capability 4;
  therefore host/Dart packages must update together for this experimental change.
  This compatibility cost is explicit, not a claim of backward negotiation by old Dart.

Descriptor 4 keeps the same exact top-level keys as 3:
`version`, `owner`, `enabled`, `iosPreferredElementSize`, `items`.
Each recursive row keeps the version 3 keys plus one new required key `style`:
`token`, `label`, `enabled`, `checked`, `icon`, `iconColor`, `children`, `style`.
Existing owner/token validation, strict key validation and current callback authority
are unchanged. `iconColor` carries the final current tint using S1 precedence,
including existing explicit Icon.color; no redundant second wire icon color.

`style` is null for unstyled command leaves and **must be null for checked rows
and submenu branches**. A styled MenuItemButton leaf has this exact object:

```json
{
  "foregroundColor": null,
  "backgroundColor": null,
  "textStyle": null,
  "padding": null,
  "iconSize": null
}
```

Colors are nullable UInt32 ARGB. iconSize is nullable finite nonnegative number.
padding is null or exactly `[left, top, right, bottom]`, each finite/nonnegative
logical unit, already direction-resolved. textStyle is null or exactly
`{"fontSize":null,"fontWeight":null,"fontStyle":null,"fontFamily":null}`;
nullable validated size, existing 100–900 weight in increments of 100, existing 0/1
style and string.
There are no copied default metrics/colors and no textStyle.color wire field.
All present style objects have exact keys, including null fields. Unsupported
no-op values do not create new wire keys. UIKit validates this same neutral shape,
then keeps native menu-row geometry/typography/background. Values do not depend
on whether FFI or development transport carries the existing property string.

The authoritative current state and current row callback stay in existing Dart
declarations. Disabled/removed rows/branches/owners remain unable to deliver stale
callbacks even when an open native menu retains old visual styling. No style token,
presentation ID, epoch, request queue or lifecycle event is added.

## S3 — native application, clearing, snapshots and scope

Android: reuse `NativelyAppBarMenu.MenuRows` and the pinned official Expressive
`DropdownMenuItem`, keeping existing MenuDefaults grouped/state shapes and native
Surface feedback. Start from **current** `MenuDefaults.itemColors()` and apply only
nonnull current-state overrides using its public eight-color copy; unspecified
values retain the theme's native defaults. Pass textStyle through the existing
public Text slot, icon size through the existing Icon slot and padding through
contentPadding. Use the existing Typeface resolver and public Compose FontFamily
adapter for explicit family; omitted typography fields inherit native typography.
No extra dependency, custom row View, background drawing, shape reproduction or
manual popup sizing. Checkbox and branch component calls remain unchanged.

UIKit: reuse existing UIAction creation and tinted-image resource path. No
attributed/private title, custom row view, color-derived destructive attribute or
menu-specific button styling mechanism. Direct UIButton and automatic-More paths
remain their already-approved mappings and ownership.

Body, AppBar leading/actions and nested MenuItemButton leaves use the same projection.
Automatic AppBar overflow still belongs to AppCompat/UIKit: the ordinary trigger
representation is unchanged. If activating that representation invokes the current
callback and it opens the application menu, **its application-menu leaves** use
this styling contract. No style is promised for AppCompat overflow's outer rows or
UIKit More's wrapper/trigger. Those surfaces can legitimately differ visually.

Retained style updates prepare the next current descriptor without replacing the
compatible trigger, native button, anchor, declaration token or application State.
An already-open menu may retain the prior native visual snapshot, including colors,
enabled appearance and typography. No forced dismiss/reopen or continuous replay
is introduced. A later opening must use the latest style/theme/direction, including
cleared fields. If UIKit adopts an update in place, it still owns the interaction.
Selection always revalidates latest membership/enabled/route/callback authority.
R1/R2, native dismissal observations and stale-completion protection remain unchanged.

## Native evidence for the mapping, not runtime acceptance

- Published pinned source artifact:
  [material3-android1.5.0-beta02 sources](https://dl.google.com/dl/android/maven2/androidx/compose/material3/material3-android/1.5.0-beta02/material3-android-1.5.0-beta02-sources.jar),
  `commonMain/androidx/compose/material3/Menu.kt`, new shape-taking
  DropdownMenuItem386 onward and MenuItemColors public copy1057 onward;
  `MenuDefaults.kt` itemColors. The cached source SHA is in source-provenance.json.
  This is the new Expressive overload used by the host, not the older ordinary
  Material DropdownMenuItem inferred from a design picture.
- [Official MenuItemColors API](https://developer.android.com/reference/kotlin/androidx/compose/material3/MenuItemColors)
  confirms enabled/disabled container/text/icon colors and the eight-color copy;
  [public FontFamily adapter](https://developer.android.com/reference/kotlin/androidx/compose/ui/text/font/package-summary)
  accepts an Android Typeface. The exact pinned source takes precedence over
  future changes to online API pages.
- Installed public UIKit UIAction.h/UIMenuElement.h and
  [UIAction](https://developer.apple.com/documentation/uikit/uiaction) expose title,
  image, attributes and checked state, with no arbitrary row typography/color/
  padding/background/shape API. The current host already uses the public tint path.
- [Apple menu guidance](https://developer.apple.com/design/human-interface-guidelines/menus)
  and [Material menu guidance](https://m3.material.io/components/menus/overview)
  inform native hierarchy, legible states and familiar menu interaction. Design
  guidance is not evidence of API availability. Explicit supported inputs are
  allowed; omissions preserve platform defaults and platform differences.

The public APIs answer the implementation choice; no new device probe is needed
before this decision. Actual styling visuals, disabled contrast, clearing and input are recorded in the README matrix. Source availability
is not execution evidence on every admitted runtime.

## Recorded approval and implementation

The owner approved **S1** (one style parameter, six projections, contextual no-ops,
empty/disabled-only states and precedence), **S2** (exact version 4 schema/capability and
matched-host compatibility consequence), and **S3** (native application/defaults/
snapshots/automatic-overflow scope). Implementation proceeds under that approval through the
focused acceptance matrix; the report must contain a runnable example using the
then-approved API, inspected native visuals and actual input. The complete runnable example is now retained in `examples/main.dart`.

The retained implementation example uses direct ButtonStyle construction, current
WidgetStateProperty resolvers for enabled/disabled colors, a disabled Export row,
an ordinary callback calling controller.open(), and a normal application control
that replaces the style with null to restore defaults. A CheckboxMenuButton and
nested leaf protect unchanged declarations. No styleFrom or invented capability
helper is used. This is the admitted API usage:

```dart
MenuItemButton(
  style: styled
      ? ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith<Color?>(
            (states) => states.contains(WidgetState.disabled)
                ? const Color(0xff777777)
                : const Color(0xff2058b0),
          ),
          iconColor: const WidgetStatePropertyAll<Color?>(Color(0xff2058b0)),
          padding: const WidgetStatePropertyAll<EdgeInsetsGeometry?>(
            EdgeInsetsDirectional.symmetric(horizontal: 20, vertical: 12),
          ),
        )
      : null,
  onPressed: onOpenProfile,
  leadingIcon: const Icon.adaptive(
    material: Icons.person,
    sfSymbol: SFSymbols.person,
  ),
  child: const Text('Profile'),
),
const MenuItemButton(onPressed: null, child: Text('Export…')),
```

`styled`, callbacks and a clear/default toggle belong to application State in the
full runnable example. The referenced Icon resources, directional inset
constructor and state-property signatures exist in the current source. MenuItemButton.style is implemented under S1–S3; fresh execution and native-reference results are recorded in README.md.
