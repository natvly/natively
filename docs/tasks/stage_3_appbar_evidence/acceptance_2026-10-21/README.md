# AppBar/IconButton acceptance captures — 2026-10-21

Downscaled captures for the owner's visual and interaction review. Devices:
iPhone 18 Pro Max / iOS 27.0 simulator and the `Pixel_9_Pro_Fold` AVD (API 37).
Results and numbers are in the
[task record](../../stage_2_native_app_bar_api_preimplementation.md#remaining-acceptance-completed--2026-10-21).

| Capture | Shows |
|---|---|
| `ios-baseline.png`, `ios-dark.png`, `ios-large-text.png`, `ios-landscape.png` | Managed bar with the four profiles across appearance, an accessibility text size and landscape. The bar title and glyphs keep system size under large text (UIKit inline-bar behaviour); body text scales. |
| `ios-uikit-reference-rest.png`, `ios-uikit-reference-scrolled.png` | Independent pure-UIKit reference on the same device. |
| `ios-natively-scrolled.png` | Natively demo scrolled under the bar (managed pair). |
| `ios-nested-shown.png`, `ios-nested-recreated.png` | Route B with its own bar and a nested Navigator's bar. |
| `ios-nested-recreate-stalled-before-fix.png` | The stalled recreation before the traversal fix. |
| `ios-hot-reload.png`, `ios-hot-restart.png` | Nested title changed by hot reload; restart back at route A. |
| `android-light.png`, `android-light-to-dark.png`, `android-dark-to-light.png` | After the background correction: live switches in both directions, with readable foreground, painted route background, matching status-bar icons and the explicit red tint preserved. |
| `android-large-text.png`, `android-rotated.png` | Font scale ×1.5 and 90° rotation from the device's own starting state. |
| `android-live-dark-before-fix.png` | Live night switch before any fix: stale black Toolbar title and icons. |
| `android-live-dark-partial-fix.png` | After the Toolbar fix only: pale text and actions on the stale white route background, the mismatch the second review found. |
| `android-cold-dark-before-fix.png`, `android-cold-dark.png` | Cold start in night mode, before and after the default icon tint fix. |

The live-switch background mismatch is corrected; see the
[review corrections](../../stage_2_native_app_bar_api_preimplementation.md#acceptance-review-corrections--2026-10-21).
