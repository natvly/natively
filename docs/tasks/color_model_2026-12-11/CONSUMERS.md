# Native color consumer audit

Status: the listed producers and native consumers are migrated. Shared wire,
paint, state and runtime acceptance is recorded in README.md. The original
representation column describes the audited starting point, not current code.

## Shared boundaries

| Owner inspected | Audit-time representation | Delivered mapping and acceptance |
| --- | --- | --- |
| foundation/color.dart | One int, no color-space or semantic identity | Numeric components plus immutable deferred declaration; all methods and constants audited in API.md. |
| widgets/color_interpolation.dart | Rounded eight-bit ARGB arithmetic | Delegate to foundation operations. Preserve adaptive sources without changing animation timing or ownership. |
| native_model/property.dart | NativeColorValue.argb and NativeTextRun.color int | Preserve legacy values; add the reviewed lossless color representation for properties and runs. No platform objects. |
| ffi/wire/encoder.dart and decoder.dart | COLOR 0x07/u32; ATTRIBUTED_TEXT 0x08 with u32 color | Add independently gated typed records. Legacy buffers stay byte-compatible. Development and FFI transports share canonical values. |
| widgets/native_control.dart and natively/bootstrap.dart | Root service/capability injection; stable registered native IDs | Inject snapshot service/capability through the existing root. Select actual mounted native environment; no new node or global service singleton. |
| ffi/transport/ffi_clipboard_service.dart | Existing bounded synchronous read pattern | Reuse allocation/thread/lifetime discipline, not clipboard semantics. A distinct color query needs its own optional function contract. |

## Rendering consumers

Paths below are relative to `packages/natively_widgets/lib/src` unless noted.

| Surface / source owner | Audit-time color boundary | Delivered native mapping |
| --- | --- | --- |
| Text, text.dart | textColor NativeColorValue(style.color.value) | Existing NativeParagraph and resolver receive lossless colors; UIKit text colors remain UIColor, Android TextView's integer API converts to sRGB. No text remeasurement on paint changes. |
| Text.rich, attributed_text.dart | toNativeAttributedText drops each color to int | Preserve per-run color description through the new attributed-text record. TextKit dynamic attributes and trait changes require independent mounted checks; Android spans convert where public API takes int. |
| SelectableText, selectable_text.dart | Root int foreground and attributed runs | Same color mapping while preserving native selection, responder and text identity. No appearance-triggered selection replay. |
| TextField, text_field.dart | text/placeholder/fill/border ints and edge-border strings | Extend existing editor decoration/state owners. Keep editing, selection, IME and native disabled state. |
| TextButton and label variants, text_button.dart | Generic colors plus configured style/state records | Public UIColor/configuration and Material ColorStateList inputs. Preserve native disabled/pressed/focus/ripple transformations and explicit-vs-theme precedence. |
| IconButton and icon.dart | Projected glyph tint int; native button path | Preserve image/symbol source and native tint behavior. No conversion to custom raster controls to force P3. |
| BoxDecoration, decorated_box.dart / decoration.dart | background/border typed ints; asymmetric border CSV | Lossless property/edge records on existing native decoration owner. UIColor destinations stay dynamic; CGColor-backed paint refreshes from the owning view's traits. |
| Gradients, gradients.dart | Decimal ARGB list string | Rich color-list record, existing CAGradientLayer or Android Shader. Recompute only paint inputs when traits change. Android long-color constructors may be used where publicly available; older/int-only paths convert. No new shader renderer. |
| BoxShadow, box_shadow.dart | Color embedded in comma-delimited record | Rich color entry under reviewed descriptor contract. Existing native layer/drawable owns shadow, blur and clipping. Trait changes refresh snapshot CGColor. |
| CircularProgressIndicator | Generic progress/track ARGB properties | Existing UIKit/MDC component properties. Preserve component state and native animation. This work does not add color parameters absent from other progress APIs. |
| Ordinary ListView / lazy_viewport.dart | Background NativeValue.color | Existing viewport fill only. Scroll range, offsets, reuse and indicators are unchanged. |
| Grouped Section, grouped_section_list.dart | groupedListCanvas bool/ARGB and viewport background | Extend existing table/wrapper paint contract. Alpha composites once; native cards, section geometry and insets remain separate. |
| ListTile, list_tile.dart | Title styles, decoration tint and tile fill inside tuples | Extend the already-versioned descriptor's color fields under shared capability. Preserve native card, native feedback, live child anchors and row action identity. |
| ThemeData/ColorScheme, native_theme.dart | nativeTheme JSON schema 1, roles/accent/surface int | New schema only for advanced values, using the same canonical color record. All 46 roles retain existing precedence and native state derivation. Native tokens must not be read through .value in Dart. |
| ColorScheme.fromSeed, color_scheme.dart | Numeric MCU seed through .value | Explicitly resolved seed required, as agreed for scalar algorithms. Reuse material_color_utilities; do not duplicate palette generation natively. Explicit role colors can be adaptive. |
| AppBar, app_bar.dart | Foreground ints, appearance/title and button projections | Existing bar/title/slot owners. No structural size change or replacement material merely to display a color. UIKit documented appearance limits remain visible. |
| AppBarSearch / app_bar_search.dart | Query color int, native state ownership | Preserve native editor/search presentation and explicit tint clearing. Only admitted color fields change representation. |
| NavigationBar, navigation/navigation_shell.dart | Appearance/state/badge colors in JSON lists/maps | Extend those fields under the color capability; retain tab identity, current selection, material and native state choice. |
| MenuItemButton / native_menu.dart | Color values inside recursive menu rows | Existing UIKit UIAction/image mappings and Android Material/Compose state mappings. Do not turn platform-ignored text/background overrides into claimed support. |
| Glass, glass.dart | tintColor encoded to integer in the effect description | Public native tint only, preserving UIKit material/compositing. Rich color describes tint; it does not define or replace glass rendering. |
| Native AlertDialog | Detached root nativeTheme roles; stock native component | Extend the existing role projection. Android native state/explicit component styles retain precedence. UIKit's verified stock-alert contract remains brightness-only where public setters do not admit arbitrary role colors. |

Other controls that consume the shared `nativeTheme` record (switch, slider,
segmented control, refresh and picker owners) require regression coverage through
that existing owner. This task does not invent new widget arguments for them.

## Native setter boundaries

`NativelyIosHost.argbToUIColor` and
`NativelyTextStyleResolver.resolveColor(UInt32)` currently reconstruct UIColor
from quantized components. Extend the existing resolution responsibility to
accept the new descriptor. Do not create a parallel host or renderer.

UIColor-taking UIKit properties can retain dynamic colors. CALayer border,
shadow and CAGradientLayer stops take CGColor snapshots; their existing native
paint owner must refresh those values on relevant local trait changes. A root
brightness callback alone cannot establish per-view appearance correctness.

Android TextView colors, spans, Material ColorStateLists and many native tint
APIs accept sRGB ints. Convert to their supported space and preserve native
state arrays/alpha. Existing native decoration Paint/Shader APIs have their own
wide-gamut and API-level support; assess their actual setter rather than
converting all Android colors unconditionally.

## Completeness test

The source search found 500 candidate component/value references in widget
sources; many are unrelated values such as IDs, slider values and font weights.
They are not 500 confirmed color bugs. The raw candidate inventory is retained
outside the repository for inspection. The migration must additionally scan for
typed Color fields and embedded descriptors, then review each remaining .value
read: it must be a proven numeric operation, not implicit adaptive resolution.

A shared capability may only advertise the completed set of consumers. A passing
background test does not authorize declaring rich text, themes or native state
colors supported. Unsupported native styling requests keep their existing
documented semantics; the color representation does not expand those APIs.
