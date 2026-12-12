# Android Chat content sheet sizing and system bars

## Actual Chat measurements

The existing New Chat route was opened from the Chats plus button on the
Pixel 9 Pro emulator, Android API 36, 1280 × 2856 px at 3×. Chat was built
from the active app sources with its Android `[.content]` declaration and
its light and dark themes. The committed change has no Chat source edits.

| Run | Panel top and height | Body surface | Top status area | Bottom navigation area |
| --- | --- | --- | --- | --- |
| Before, light | 0 px, 2856 px | `#FAF8FF` | `#F7F2FA` | `#F7F2FA` |
| Before, dark | 0 px, 2856 px | `#121318` | `#1D1B20` | `#1D1B20` |
| After, light | 1767 px, 1089 px | `#FAF8FF` | Dimmed Chats, `#AAA8AD` | `#FAF8FF` |
| After, dark | 1767 px, 1089 px | `#121318` | Dimmed Chats, `#0C0D10` | `#121318` |
| After, expanded comparison, light | 0 px, 2856 px | `#FAF8FF` | `#FAF8FF` | `#FAF8FF` |
| After, expanded comparison, dark | 0 px, 2856 px | `#121318` | `#121318` | `#121318` |

Read panel edges and labels from the Android UI hierarchy. Sampled sRGB
pixels away from text and the display cutout. The unmodified route's
1089 px comprises 192 px for the native AppBar, 825 px for the actions,
and one 72 px gesture inset. The last action's terms line ends at
y=2784, where the strip begins. The top 156 px status region is outside
this panel. The darkened light and lightened dark contrast of the actual
gesture glyph was preserved across the live mode change. The close button
and a drag dismissal each returned to Chats.

The expanded comparison used the same Chat route content in a disposable
build with explicit half/full positions, opening full. This covers the
status region without making the fixed production sheet take over the
presenter. With dismissal disabled in the drag comparison, a real drag
rested the sheet at y=1392 px and revealed the dimmed presenter above it.
A separate build using content/full with the identical Scaffold still
opened at full, where its two positions coincide.

## Cause and ownership

- Existing native sheet measurement already offered a finite, loose height.
  The disabled AppBar envelope and measured Scaffold slots tightened it to
  the maximum, so the native panel received a full-height frame. The same
  measured slots can now pass the bound to the body for an outer Scaffold
  in a sole Android content stop. AppBar and body consumption of SafeArea
  is unchanged. The current Chat body has no explicit SafeArea wrapper;
  Scaffold's AppBar consumes applicable top padding. An independent Dart
  and Android fixture also exercises an explicit body SafeArea.
- The retained Material shape painted its native fill under the status and
  navigation regions while the same route's solid Scaffold surface began
  after native padding and ended before it. The existing pre-draw callback
  now reuses a verified opaque, full-coverage outer drawable color for the
  Material fill. The trigger is the painted route surface, independent of
  its configured stops. An unstyled, translucent or inset child keeps
  Material's own fill. The native host captures that fill once the first
  layout has installed the Material drawable. The sheet does not add
  another bar or overlay.
- The native insets dispatch refreshes Material's status icon contrast
  with the current fill. Navigation icon contrast follows the sheet if it
  covers the bar across the dialog width. Stock navigation policy, scrim,
  panel shape and dismissal remain native.
- Dart owns ordinary child layout and its surface declaration. Native
  navigation observes the committed frame and fill. Material and Android
  own visible insets, motion, input and system icons. No independent
  measurement, frame replay, or wire shape is added.

The established combined content/full contract uses one frame for content
measurement and Dart placement. Making a short Scaffold offer a separate
content stop and subsequently lay out at full height needs a separate
extent contract. A shrink-wrapped body can already provide distinct stops;
explicit numeric/full positions keep their existing geometry.

[ADR-0023](../adr/0023-native-navigation-and-routing.md#content-only-android-scaffold-and-sheet-surface--approved-in-coordinating-review)
records the scoped decision. [Material 1.14.0 BottomSheetDialog](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/bottomsheet/BottomSheetDialog.java)
and [Android edge-to-edge guidance](https://developer.android.com/develop/ui/views/layout/edge-to-edge)
describe the platform fallback and contrast layers.

## Regression coverage

The independent Scaffold rectangles use manually calculated bar, body and
safe-area heights. The Counter native stop fixture covers fitted height,
solid-to-solid recoloring, clearing to the current themed fill, a tall
scrolling body, real drags and explicit stops. Both Counter tests passed on
API 24 and 36. Five API 36 stock-dialog checks passed, including matched
opening geometry and paint, keyboard, drag and predictive Back. The iOS 27
sheet touch regression, 2,241 Dart tests and the website link checks passed.

Flutter 3.47.2 / Dart 3.13.2
at framework revision `d3b14c876900e553bc736ca19295fc09e3853e8e` keeps
ordinary Scaffold viewport sizing. The content-only Android sheet behavior
is a Natively extension. No public Scaffold parameters changed.

Only compact observations are retained. The screen captures and standalone
build products are disposable.
