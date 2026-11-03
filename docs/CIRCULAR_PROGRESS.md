# CircularProgressIndicator (experimental)

Native circular progress uses MDC Material 3 Expressive on Android and
UIActivityIndicatorView on iOS. This API has incomplete visual/accessibility/runtime
acceptance; it does not admit the entire Flutter progress family or Phase15.
The exact field contracts are also available in Dart editor documentation beside
[CircularProgressIndicator](../packages/natively_widgets/lib/src/circular_progress_indicator.dart).

All options below are available across the supported Android24+/iOS16+ runtime
floors: bundled MDC1.14.0 supplies flat/wavy; UIKit medium/large exists since iOS13.
No extra OS cutoff or scaled/custom-drawn fallback applies. Older supported runtime
execution remains unverified; declaration availability is not execution evidence.
A matching native circular host capability1 or2 is required; an active explicit
variant/style requires2. Missing/unknown/incompatible hosts fail before effects
with rebuild/omit guidance. Opposite-platform no-ops do not require capability2.
macOS progress is not admitted.

| Parameter / public property | Scope and Android native mapping | iOS native mapping / exact compatibility behavior | Omission, change/clear and validity |
| --- | --- | --- | --- |
| key | Shared ordinary Element/native identity | Same reconciliation | Null unkeyed positional identity; any Key valid. Compatible runtimeType/key retains identity. Changing/clearing may replace it; no visual default. Declared at Widget.key. |
| value | Shared intent; finite input clamped0–1 drives native MDC determinate progress, null indeterminate | **Activity fallback:** numeric or null always native indeterminate activity, no visual percentage | Null is framework mode selection, not theme. Retained mode/progress updates on Android; no iOS native/metric change. NaN/infinity ArgumentError before effects. |
| backgroundColor | Android-only ARGB native trackColor | Intentional no-op; activity has no track | Any Color valid. Null/clear restores current native themed track; retained Android updates. |
| color | Shared ARGB indicatorColor | UIKit color | Any Color valid. Null/clear restores current native theme/traits and selected-style color; retained updates. No replacement color constant. |
| strokeWidth | Android-only logical-pixel native trackThickness | Intentional no-op | Finite positive, native-pixel representable; invalid even on iOS. Android rejects physical thickness below half a native pixel or beyond half the selected native diameter before effects. Null/clear restores current selected-profile default. Retained geometry/refit on Android. |
| semanticsLabel | Shared contentDescription | accessibilityLabel | Any String; null/clear unlabelled native state. Empty decorative leaf excluded from passive summary/AX. Passive action subtree needs a nonempty summary or ArgumentError. Retained update, no activation. |
| semanticsValue | Shared application-provided state description; absent numeric default rounded percentage | accessibilityValue; **never infer percentage from value** | Any String including empty; explicit task information independent of visual appearance. Null/clear restores Android numeric percentage or clears UIKit value. Retained update; native menu snapshot may remain until reopened. |
| constraints | Shared Dart ConstrainedBox then native intrinsic fitting | Same structure with UIKit fitting | Null/clear removes extra constraint; parent remains authoritative. Nonnegative ordered bounds, no NaN; existing layout errors retained. Adding, changing and clearing refit the same compatible native control. No style inference/scaling. |
| trackGap | Android-only logical-pixel native indicatorTrackGapSize | Intentional no-op | Finite nonnegative/native-pixel representable; invalid even on iOS. Null/clear current selected-profile native default. Retained Android geometry/refit. |
| padding | Shared outer Dart Padding, directionally resolved | Same | Null/clear no outer padding (framework default); finite nonnegative insets per Padding contract. Adding, changing and clearing relayout the same compatible native control, including direction changes. Native internal inset stays native. |
| androidVariant | Natively Android-only extension; flat or native Expressive wavy in **both modes** | Intentional no-op, never changes UIKit style | Nullable enum only. Null/clear ordinary current themed native factory; existing calls unchanged. Retained native setters and metric/refit changes. Active option needs capability2. |
| iosStyle | Natively iOS-only extension; intentional no-op, never selects wave | Actual mutable UIKit .medium/.large | Nullable enum only. Null/clear existing .medium factory; native-owned size/color. Retained style/metric changes, no transform. Active option needs capability2. |

Every supported override clears through the existing desired-property update path.
Light→dark→light resolves defaults from the **current** native theme/traits, not a
mount-time snapshot. Native drawing, phase, animation, fitting and menus remain
platform-owned. Detached measurement controls never animate. Numeric values,
colors and semantics do not alter intrinsic extent; effective mode/geometry/style,
context/serial, direction/brightness and bounds remain metric identity inputs.
iOS activity normalization occurs before cache/transport and mounted publication,
after validating supplied arguments. Low-level malformed noncanonical native
records remain errors; compatibility is not permission to relax wire validation.

## Shared code, without platform checks

```dart
const CircularProgressIndicator(
  value: .4,
  color: Color(0xff006699),
  backgroundColor: Color(0xffdddddd),
  strokeWidth: 3,
  trackGap: 2,
  androidVariant: AndroidCircularProgressVariant.wavy,
  iosStyle: IOSActivityIndicatorStyle.large,
  semanticsLabel: 'Uploading',
  semanticsValue: '4 of 10 files',
)
```

Android draws a colored wavy circle at40%, with explicit track/thickness/gap.
iOS displays a colored **large activity indicator**, irrespective of .4; Android
styling has no effect. Both expose the explicit task label/value. Application
accessibility text does not imply visual determinate UIKit progress. Omit
semanticsValue to use Android's numeric percentage and no generated UIKit value.
Selecting wavy alone never selects large. Use null to clear an option.

The separate runnable [options example](../examples/counter/lib/circular_progress_options_main.dart)
shows every option, numeric/null updates, explicit styling/clear, theme, direction,
text scale, AppBar leading/title/actions, navigation/search and passive overflow:

```sh
cd examples/counter
natively run -t lib/circular_progress_options_main.dart
```

Use an existing approved device; do not create devices or test clones implicitly.

## AppBar and compatibility limits

Progress composes through ordinary widget and existing AppBar subtree hosting.
Actions are passive status, with no callback/event/button style. A nonempty
semantic summary is required; an empty label is decorative. Native overflow rows
are disabled and handler-free. Android may expose clickable metadata for a
disabled menu row; actual activation must remain inert. Android can update an open
row; UIKit's open native menu retains its opening snapshot until reopened. Native
accessible presence/readability is distinct from verified physical VoiceOver.

Finite title/leading/action allocation can constrain content. ADR-0045's accepted
transient-refit contract stays in force; no arbitrary geometry hides persistent
clipping. Large text plus nonflex title content can exceed its native allocation.

Flutter baseline3.47.2/Dart3.13.2 and every constructor/member classification are in
[the complete audit](tasks/native_circular_progress_2026-11-03/api-audit.md).
Native geometry/colors/animation/AX, iOS activity fallback, platform styling
no-ops and the two Natively selectors are explicit deviations. Linear progress,
Flutter adaptive/painter/controller semantics and a public progress-theme API
are outside this slice. Validation and remaining gaps are recorded in the
[options acceptance report](tasks/native_circular_progress_options_2026-11-03/README.md).
