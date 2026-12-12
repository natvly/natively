# Native label button variants

`FilledButton`, `FilledButton.tonal`, `OutlinedButton`, `ElevatedButton` and
their icon constructors are experimental ordinary controls. They reuse the
configured label-button owner in `natively_widgets` and the existing native
measurement and mounting owners. Their component themes resolve matching
widget style first, then the nearest component theme or application theme,
then each native default. Filled and tonal share one component theme.

The existing TextButton/NativeControl projection, ConfiguredButton layout,
native measurement transport, and MaterialButton/UIButton factories were
inspected. The new public types select profiles on the same path. They do
not need a native node type, independent child layout or event path. A private
label-button base shares constructor state and projection across the independent
public types. The Flutter constructor and field inventory is in the
[API audit](../API_FIDELITY.md#experimental-filled-outlined-and-elevated-label-buttons).

Dart owns callbacks, app choices and local style resolution. Natively maps
the resolved profile and mounts one accessible native control. UIKit and
Material own fitting, native state and feedback. Android's live elevation
animator can temporarily differ from the detached style template. The
retained elevated label control leaves elevation to the live animator.

## Verification

- The public Counter entry point `lib/label_button_variants_main.dart` passed
  on Android API 24 and 36. For each of eight constructors, an actual touch
  activated once when enabled and was ignored when disabled in light and dark.
  The test independently mounts stock MaterialButton instances from the four
  MDC style attributes. It compares native tint, foreground states, stroke,
  top padding, minimum height, icon slots and elevation. Before the retained
  elevation fix, both simulators reported 0 px for the live ElevatedButton.
  Stock reported 2 px (API 24) or 3 px (API 36). The corrected controls match
  stock. The filled-to-tonal update retained the control and its action.
- iPhone Air on iOS 27.0 passed the public fixture's real XCUITest taps for all
  eight constructors, enabled and disabled in both appearances. Reviewed light
  and dark captures show the four distinct native appearances and the requested
  trailing outline icon. The mounted inspection independently checks UIKit
  insets/configurations, stroke, native shadow and native icon placement.
- The pinned Flutter oracle passed both constructor/enabled and component theme
  cases. Natively tests cover public exports, mounted precedence and identity,
  legacy and unknown host gating, unchanged legacy wire bytes and the new tags.
  The targeted Dart and architecture run passed 337 tests. Five Android theme
  tests passed, covering semantic roles, explicit values and palette clearing.
  The existing native shape-motion test passed on Android API 36. Its disabled
  screenshot comparison also failed on the API 24 pre-change baseline.
- The [developer guide](../../docs-site/pages/actions.md#choose-a-native-button-variant)
  has a runnable sample. The generated site and local link/search checks pass.

The shared API uses the current native host. UIKit keeps its neutral elevated
surface on iOS 15–17, where native background shadow is unavailable. That older
runtime fallback was checked against the SDK availability declarations. The
device run used iOS 27.0. Arbitrary widget children, toolbar placement and caller
specified elevation/shadow behavior are outside this admission.

## Correction to iOS variant defaults

The original shadow and outline measurements above describe the first
implementation. The first correction left OutlinedButton's plain background
and ElevatedButton's bordered background as supplied by UIKit. The mounted
regression compares the current defaults with stock configurations.

A separate simulator check called the production button configuration on
a retained UIButton in light and dark appearances. It compared stroke width
and shadow opacity, radius and offset against UIKit, applied a 3-point pink
border, then removed it. The original host failed four comparisons on iOS
26.4. The corrected host passed all comparisons on iOS 26.4 and 27.0.
