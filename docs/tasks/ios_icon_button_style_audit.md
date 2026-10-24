# UIKit icon-button styling audit — 22 October 2026

Authority: public iOS 27.1 SDK UIButtonConfiguration.h and
UIBackgroundConfiguration.h, iOS minimum 16, plus Apple's documentation:
https://developer.apple.com/documentation/uikit/uibutton/configuration-swift.struct
https://developer.apple.com/documentation/uikit/uibackgroundconfiguration

This is a complete member inventory of those two configuration headers, grouped
by responsibility. Admission is for an icon-only UIButton, not a general-purpose
mirror of every UIKit object. Implementation/verification status is tracked below.

| UIKit members | Classification and mapping |
| --- | --- |
| plain, gray, tinted, filled, borderless, bordered, borderedTinted, borderedProminent | Admit explicit IOSIconButtonAppearance values; native factories, iOS 15+. |
| glass, prominentGlass, clearGlass, prominentClearGlass | Admit explicit appearances; reject below iOS 26, never silently substitute. Omitted appearance retains existing adaptive profile defaults. |
| buttonSize | Existing controlSize, UIKit vocabulary. |
| baseForegroundColor, baseBackgroundColor | Admit foregroundColor/backgroundColor as native base colors, not custom fill emulation. |
| imageColorTransformer, backgroundColorTransformer | Admit finite native state color overrides via IOSButtonStateColors; not arbitrary Dart callbacks during native interaction. Disabled > highlighted > selected > focused > base. UIKit applies normal style transformations to selected base colors. |
| cornerStyle | Admit fixed/dynamic/small/medium/large/capsule. |
| background.cornerRadius, strokeColor, strokeWidth | Admit cornerRadius/borderColor/borderWidth, preserving native configuration ownership. |
| contentInsets, setDefaultContentInsets | Admit directional/physical EdgeInsetsGeometry; null restores defaults. |
| image, preferredSymbolConfigurationForImage | Existing explicit SF Symbol composition; admit symbolWeight alongside symbolSize. Explicit iOS fields win over shared Icon fields (owner-approved ADR-0038 amendment, 23 October). Medium symbol scale remains the explicit-size contract. |
| updated(for:) | UIKit owns native updates; no public manual-update method. |
| automaticallyUpdateForSelection | UIKit-owned default retained; disabling native selection updates is not admitted in this style contract. Selection itself remains IconButton.isSelected. |
| macIdiomStyle | Deferred Mac Catalyst platform scope; not an iOS phone/tablet style promise. |
| symbolContentTransition | Deferred symbol-animation subsystem with availability, identity and animation policy audit. |
| showsActivityIndicator, activityIndicatorColorTransformer | Deferred loading-button content/state scope, including accessibility and intrinsic geometry. |
| indicator, indicatorColorTransformer | Deferred menu-button subsystem; no fake popup indicator without menu semantics. |
| title, attributedTitle, titleTextAttributesTransformer, titleLineBreakMode | Outside icon-only content; existing TextButton and future attributed-button text scope. |
| subtitle, attributedSubtitle, subtitleTextAttributesTransformer, subtitleLineBreakMode | Deferred subtitle-button content scope. |
| imagePlacement, imagePadding, titlePadding, titleAlignment | No image/text pair or subtitle in IconButton; not admitted here. Content inset owns icon spacing. TextButton content scope owns paired placement. |
| background | Mutate native factory's existing background; do not replace with a second drawing surface. |
| UIBackgroundConfiguration.clear; listCell/listHeader/listFooter/listAccompaniedSidebarCell and deprecated list factories | List-background factories are outside button styling; preserve UIButton factory background. |
| customView | Not admitted: arbitrary background view composition needs an approved ownership/identity contract. |
| backgroundInsets, edgesAddingLayoutMarginsToBackgroundInsets | Deferred native background-layout scope; must independently establish fitting vs outsets and clipping, rather than equating them to contentInsets. |
| visualEffect | Not admitted as an arbitrary effect object. Native appearance factories own glass/material effects. |
| image, imageContentMode | Deferred image-background resource scope; unrelated to SF Symbol foreground. |
| strokeOutset | Deferred background-layout scope with inset/outset clipping and geometry verification. |
| strokeColorTransformer | Native default retained; custom stroke state palettes deferred with background state appearance extension. |
| resolvedBackgroundColor(forTintColor:), resolvedStrokeColor(forTintColor:), updated(for:) | Native implementation helpers, not declarative inputs; UIKit owns resolution. |
| shadowProperties (iOS 18+) | Deferred native shadow capability with availability and clipping policy; no layer approximation. |
| NSObject copying, coding, equality, constructors | Native object infrastructure, not Dart styling API. |

State overrides are data, consumed synchronously by UIKit's configuration update
handler. No Dart press animation, state replay, or custom gesture owner is added.
Default null colors preserve UIKit's own state treatments. Configuration, not
SwiftUI dimensions, defines fitting. Android never receives this iOS branch.

Existing abstractions inspected: IOSIconButtonStyle, IconButton._localStyle,
_ButtonConfiguration.resolve, configured measurement request/encoder/cache,
NativelyMeasurementHost.configureIconButton and updateConfiguredButton.
New values needed: closed native appearance/corner enums and immutable state-color
palette. They express native configuration; no new rendering or lifecycle owner.

Flutter API audit: pinned Flutter 3.47.2 IconButton four constructors/properties
retain the complete API_FIDELITY classifications. These iOS values are intentional
Natively extensions. Full UIKit inventory does not mean every UIKit member is
appropriate to expose on an icon-only control.

## UIButton and symbol configuration boundary

The enclosing public `UIButton.h` was also inventoried, including inherited
control state relevant to styling:

| Members | Classification |
| --- | --- |
| configuration, configurationUpdateHandler, automaticallyUpdatesConfiguration, setNeedsUpdateConfiguration, updateConfiguration | Host-owned configuration and synchronous native state resolution. Automatic updates stay enabled. No Dart callback during touch. |
| tintColor | Declarative foregroundColor supplies the configuration's base foreground; omitted values preserve native tint inheritance. No separate competing tint channel. |
| buttonType and system/custom/info/detailDisclosure/contactAdd/close factories | Existing system UIButton. Semantic convenience button types require separate admitted controls; not appearance aliases. |
| init/frame/coder/primaryAction and factory overloads | Host construction and existing onPressed target-action ownership; no public native-object constructors. |
| role (normal/primary/cancel/destructive) | Deferred semantic button roles scope; not merely a color. Requires action/accessibility policy. |
| isHovered/isHeld; pointerInteractionEnabled/pointerStyleProvider | Native interaction state. Custom pointer styling deferred pointer/hover subsystem; no copied hover animation. |
| menu/preferredMenuElementOrder/changesSelectionAsPrimaryAction | Deferred native menus/toggle-action semantics. Existing isSelected remains declarative selection. |
| setTitle/setAttributedTitle/setTitleColor/setTitleShadowColor and corresponding state/current getters | TextButton or subtitle/text styling scope, not icon-only styling. |
| setImage/preferredSymbolConfiguration and state/current getters | Existing Icon/selectedIcon composition plus symbolSize/symbolWeight. No second imperative image setter. |
| backgroundImage and its state/current getters | Deferred background-image resource scope. |
| titleLabel/imageView/subtitleLabel | UIKit-owned content views; never exposed for Dart mutation. |
| deprecated font/lineBreakMode/titleShadowOffset, contentEdgeInsets/titleEdgeInsets/imageEdgeInsets | Not admitted: configured-button path uses current configuration properties; deprecated inset APIs are ignored by UIKit. |
| deprecated reversesTitleShadowWhenHighlighted/adjustsImageWhenHighlighted/adjustsImageWhenDisabled/showsTouchWhenHighlighted | Not admitted: preserve UIKit's configured native state treatment instead of reproducing legacy effects. |
| deprecated backgroundRect/contentRect/titleRect/imageRect overrides | Not admitted: UIKit owns fitting/content layout, Dart owns the outer constrained frame. |
| inherited enabled/selected/highlighted/focused/content alignment | Existing control state/semantics remain. Native transient highlight/focus are not public writable style state. Content alignment beyond native defaults is deferred within this separated style scope; use parent constraints for outer layout. |
| inherited target/action, tracking, gesture and accessibility APIs | Existing host interaction/accessibility contracts, not new style inputs. |

`UIImage.SymbolConfiguration` point-size and weight map to the existing shared
symbol resolver. Font/text-style-derived configurations, explicit symbol scale,
hierarchical/palette/multicolor rendering and variable-symbol values are deferred
to the SF Symbol rendering extension in this icon subphase. They need a shared
Icon/leaf/button/AppBar resource contract, not button-only color emulation.

Negative content insets are not admitted: Natively's intrinsic measurement
contract admits finite nonnegative padding. No UIKit frame or touch-area override
is inferred from them. Border color requires a width; radius requires fixed or
dynamic corner style. Null values preserve factory defaults.

## Implementation and verification checkpoint — 22 October 2026

The owner-authorized scope is implemented after the ADR-0038 amendment. The
13-field style uses the existing configured-button resolver and native measurement
path. Measurement v9 / mapping 7 carries appearance and corner selection;
render-only colors, stroke and radius remain canonical properties. UIKit factory
configuration and configurationUpdateHandler own native fitting and state colors.
No new renderer, interaction scheduler or Dart highlight replay was introduced.

Validation evidence:

- Full widget suite: 845 passed; subsequent focused suite: 44 passed, including
  the additional measurement-cache identity and inset validation checks.
- Layout: 292 passed; FFI: 102 passed; public package: 105 passed; analysis clean.
- iOS 27.0: independent UIKit comparisons cover all 12 appearances × 6 corner
  styles, including public configuration values, symbol pixels and fitted bounds.
  Removing render-only color/stroke/radius inputs preserves fitting.
- Native state tests cover highlight, selection, disabled state, restoration and
  clearing a palette while retaining the button. Canonical property validation and
  independently encoded v9 measurement/rejection tests also pass.
- Android regression compares the complete resolved measurement request and native
  property map with and without all expanded iOS style fields: identical.

Local logs: /tmp/style-widget-full.log, /tmp/style-widget-final.log,
/tmp/style-layout.log, /tmp/style-ffi.log, /tmp/style-natively.log,
/tmp/style-analysis.log, /tmp/natively-style-final.log,
/tmp/natively-style-properties.log and /tmp/natively-style-native-new.log.
The latter contains the successful state test and an earlier failed whole-object
configuration comparison; the corrected independent public-value comparison is in
natively-style-final.log. These are local evidence, not hosted CI results.

Ownership analysis:
- Dart owns immutable choices, public validation and outer constraints.
- Natively owns resource projection, transport and intrinsic measurement caching.
- UIKit owns intrinsic control fitting, rendering and transient interaction/state
  feedback. Android retains its existing Material implementation.
Platform requirement being satisfied: declarative configuration must preserve
UIKit's own state updates and factory defaults.
Why existing ownership is insufficient: it was sufficient; the previous public
style simply exposed too few of its configuration inputs.

Flutter API verified: all four pinned IconButton constructors, public properties
and styleFrom retain the complete recorded classifications.
Flutter baseline: 3.47.2.
Intentional deviations: IOSIconButtonStyle and its supporting values are Natively
extensions. No Flutter rendering-equivalence claim is added.

Deferred features remain classified above. Earlier-iOS runtime verification,
full pointer/focus device acceptance and hosted CI are not established by these
local tests. The surface remains experimental; Phase 15 is not complete.
