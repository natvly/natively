# ADR-0054: Semantic native color schemes

Status: implementation direction approved by the coordinating owner on
19 November 2026; integration and runtime acceptance pending.

## Authority and scope

The coordinating chat approved decisions 1–4 in
[the task plan](../tasks/framework_theming_2026-11-19/PLAN.md), explicitly including
material_color_utilities 0.13.0 and the documented legacy/component precedence.
The approval requires native probes, exact schema/capability documentation before
production changes, and independent runtime validation. It does not establish
production readiness. A new native interaction ownership boundary still requires
review. [Probe results](../tasks/framework_theming_2026-11-19/PROBES.md) establish
the public color setter/tint feasibility on API24 and iOS26.4.

## Value contract and dependency

ColorScheme belongs in natively_widgets, beside ThemeData. Admit its 46 current
and three deprecated color roles, brightness, required/default constructor
fallbacks, fromSeed, copyWith, equality/hash and the nine DynamicSchemeVariant
values listed in the plan. Use the exact Flutter 3.47.2 dependency
material_color_utilities **0.13.0** (Apache-2.0); no second tonal palette algorithm.
Flutter baseline revision is d3b14c876900e553bc736ca19295fc09e3853e8e.
Any adapted Flutter BSD source must retain copyright, license and provenance.
Neither dependency changes native rendering or introduces Material widget layout.

The complete helper/deferred inventory and complete role list in the plan are
part of this decision. Preset factories, swatch/image generation, interpolation,
ColorScheme.of and diagnostic APIs are not admitted by this slice.

ThemeData retains required brightness and existing nullable legacy fields;
colorScheme stays nullable. Matching scheme/theme brightness is required.
IconButtonTheme receives the same application fallback already owned by
TextButtonTheme. Local Theme remains a replacement scope. copyWith null retains;
fresh configuration removes. The plan's per-property explicit/component/legacy/
semantic/native-default precedence applies. Legacy accent alone colors applicable
controls without fabricating a surface palette. Arbitrary explicit role overrides
carry no generated contrast guarantee.

## Native ownership and canonical representation

Dart owns immutable palette selection and inherited invalidation. Existing native
control projection owns role mapping. UIKit/Android retain state, interaction,
glass, ripple, shape and navigation ownership. Layout and text metrics do not
consume paint-only palette values. Existing property diff/clear remains the only
transport; no new mutation opcode, renderer, scheduler or view wrapper.

The optional `nativeTheme` property is a strict JSON string:
`[1, brightness, accentOrNull, rolesOrNull, resolvedSurface?]`. The optional fifth integer is the declared theme surface (legacy backgroundColor before scheme.surface); omission resolves the native Material surface. Translucent declared surfaces composite over that native surface. This does not infer arbitrary app-painted backdrops. Brightness is 0 dark / 1 light.
Accent is an unsigned 32-bit ARGB integer. Roles is either null or an object with
exactly all 46 current role names from the plan, each an unsigned 32-bit ARGB
integer. Deprecated aliases remain Dart values; they are not independent native
roles. Booleans, fractional numbers, unknown/missing roles, invalid versions and
out-of-range colors are rejected before native effects. Null/absent property
restores defaults after applying remaining explicit control overrides.

The independent optional export
`natively_{ios,android}_native_theme_abi_version()` returns 1 when the complete
mapping is available. Missing export is zero. Propagate it through the existing
measurement context as `nativeThemeVersion`; themed native projection requires 1
and fails before effects on an older host. Paint values do not enter intrinsic
measurement keys. An absent palette requires no new capability.

UIKit receives ambient accent as tint, separate from explicit foreground.
Configured/button/bar-item factories retain native contrast handling and explicit
color precedence. Never convert ambient tint to alwaysOriginal glyph foreground.
Android retains Material-managed backgrounds/shapes and resolves semantic role
inputs through public ColorStateLists, including native disabled and interaction
resources. Compose menus receive the roles exposed by their native ColorScheme
in the existing theme; Compose has no shadow color role, so native elevation
continues to own menu shadows. ColorScheme.shadow remains available to Dart
compositions and is not an instruction to replace native shadow rendering.
No API30-only dynamic resource loader or hidden/restricted resource override.
Consumer-specific exact mapping and tests must be recorded before that consumer
is changed; the plan is an inventory, not evidence every consumer is implemented.

## Selected destination icons

Extend the existing destination declaration with nullable selectedIcon under the
same default-styled adaptive Icon restriction. Ordinary image is the fallback.
The complete baseline constructor audit remains key/icon/selectedIcon/label/
tooltip/enabled; tooltip is deferred and arbitrary widget icon trees not admitted.
Native Search retains its existing system-owned icon on iOS26+.

Append optional selected symbol and selected glyph fields to existing destination
rows only when requested: standalone rows become
`[label,symbol,glyph,enabled,selectedSymbol,selectedGlyph]`; paired rows become
`[root,label,symbol,glyph,selectedSymbol,selectedGlyph]`. Legacy four-field rows
remain valid. Exactly one platform field is non-null when selectedIcon is set;
clearing sends the original four-field form. Both representations are validated
before effects. New descriptors require the native theme capability above.
UIKit standalone uses UITabBarItem.selectedImage. Android uses native checked
StateListDrawable with independent drawable instances. Paired selection still
requires application commitment and declining cannot change the selected icon.
UITab.selectedImage uses its actual iOS26.1 boundary. The iOS26.0 fallback must be
verified and recorded before implementing that path; no interaction emulation or
Search override is authorized by availability alone.

## Completion

Follow the finite matrix in the plan. Publish support only after all relevant
conformance, native, retained state, removal and changed-code hot-reload checks
pass. This ADR does not close Phase15 or admit unimplemented consumers.

### Internal representation owners inspected

Existing NativeValue.string and property prevalidation carry the record. The
widgets-layer nativeThemeProperties helper extends native_theme.dart; it is not
exported. Native parsing/value records belong to the existing host appearance
layer, where UIKit UIColor / Android ColorStateList mapping is possible. No theme
registry or retained palette manager is introduced. Native records are needed to
validate the same canonical value before each platform's public appearance APIs.

### iOS 26.0 ordinary UITab fallback

The paired shell's existing delegate declines native selection until the app
commits its selectedIndex. UITab.image (available on iOS18+) therefore represents
the selected/ordinary image on iOS26.0 using that committed declaration, without
adding an interaction owner or state machine. Both assets remain validated.
Changing only image properties retains UITab, pane/controller and Search identity.
The fallback never changes UISearchTab imagery. iOS26.1+ uses selectedImage and
older controller-only paths use UITabBarItem.selectedImage. A forced-fallback
native test and actual older-runtime execution are distinct evidence; the latter
must remain explicitly unverified if no approved runtime is available.

### Configured button role mapping and legacy pairing

Android uses the pinned Material1.14 Expressive token mapping: standard icons
onSurfaceVariant (checked primary); filled primary/onPrimary (unchecked toggle
surfaceContainer/onSurfaceVariant); tonal secondaryContainer/onSecondaryContainer
(checked secondary/onSecondary); outlined transparent/onSurfaceVariant (checked
inverseSurface/onInverseSurface), outlineVariant stroke. Text buttons use primary.
Ordinary filled and tonal label buttons use primary/onPrimary and
secondaryContainer/onSecondaryContainer, respectively. Outlined labels use a
transparent surface, onSurfaceVariant content and outlineVariant stroke.
Elevated labels use surfaceContainerLow/primary. The matching Material style
still supplies disabled alpha, shape, insets and elevation animation.
Disabled and ripple alpha come from the existing native selector resources;
Material owns state choice, ripple and stateful shape. Apply palette before
explicit control foreground/background/icon/border/overlay overrides.

The coordinator explicitly approved the legacy accent-only enabled filled pairing:
when component foreground and supplied scheme onPrimary are absent, choose native
black or white with higher ColorUtils contrast against the effective fill,
compositing translucent fill over the actual resolved surface. This is Natively's
legacy fallback, not behavior attributed to Material. Native disabled/pressed
state handling remains intact. Tonal legacy accent derives its container roles
through existing MaterialColors.getColorRoles; no global surface palette appears.

UIKit configured controls take accent/primary as tint, leaving configuration
baseForeground unset unless the app already requests an explicit foreground.
Native glass and prominent factories retain their own foreground transformation.
Clear restores the existing factory's default. No palette input participates in
fitting or replaces the native control.

### iOS AppBar appearance scope

A complete ColorScheme supplies both semantic surface and foreground roles.
For that declaration the retained UINavigationBar adopts palette brightness;
Dart-projected title colors and explicit title overrides retain precedence.
Clearing the scheme, selecting an unthemed route, or returning to an accent-only
palette restores `.unspecified` through the existing appearance callbacks.
The containing navigation controller, page and window are not overridden.

Accent-only ThemeData does not declare a surface. Its native AppBar material
and default title foreground continue to follow the platform, even when its
palette brightness differs from the system. An attempted forced native title
foreground was withdrawn after it produced white-on-white text on the ordinary
light native page. This is not solved by overriding the page from an AppBar.
The coordinator confirmed this boundary on 19 November 2026. Native Search
owns whether the origin header is visible during its separate presentation.

An explicit legacy background without ColorScheme does not by itself admit
new native foreground contrast inference. Existing explicit title styling
remains available; arbitrary surface overrides have no contrast guarantee.
[Apple view appearance contract](https://developer.apple.com/documentation/uikit/uiview/overrideuserinterfacestyle)
