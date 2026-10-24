# Directional SF Symbol acceptance — 2026-10-23

Result: **48/48 rendering comparisons pass**, with no wrong-way fixed variants.
The requested four-case × three-container matrix passes on iOS 26.4 and 27.0.
The entire matrix was also repeated with a genuinely RTL native window trait.
No rendering, mirroring, direction or ownership compensation was implemented.
This verifies these two releases only; **iOS 16–25, other untested releases,
including iOS 27.1, remain unverified**. Phase 15 and the icon subphase remain open.

## Catalogue and devices

`SFSymbols.arrowBackward` is the only admitted directional entry (the only
`leftToRight:` entry in `sf_symbols.g.dart`). It selects `arrow.left` for LTR
and `arrow.right` for RTL. No other directional symbol is claimed here.

- iOS 26.4: iPhone 17 Pro Max, `21D1D23A-4F67-45D6-8002-4522F9BC3403`.
- iOS 27.0: iPhone 18 Pro Max, `394B2939-328F-412D-9199-74C45E9164E6`.
- `ios26` / `ios27`: native LTR trait, normal English fixture.
- `ios26-rtl` / `ios27-rtl`: Arabic test language/region, with `en` and `ar`
  declared in **the disposable built app's** `CFBundleLocalizations`.
  Observer logs confirm `trait=1` (RTL), including the leaf's effective RTL.
  No `traitOverrides`, `compatibleWith:` direction, image flipping or production
  changes were used. The source Info.plist was not edited.

## Method and independent oracle

A disposable Dart screen used the real router, Scaffold/AppBar, `Icon.adaptive`,
IconButton and Directionality. It displayed all three containers together.
A real TextButton advanced between the four cases. Ambient direction was LTR,
RTL, RTL, LTR; `Icon.textDirection` was null, null, LTR, RTL respectively.
The leaf and button used a 24-point symbol; the hosted action retained its native
size. Symbols were requested red to isolate their ink from the bar background.

A disposable RunnerTests observer waited for attached native views in the actual
host registry, then let layout settle for 0.5 seconds (probe timing only).
It rendered the **actual UILabel attachment and configured UIButton layers** at
3× scale, without replacing their images or drawing a separate test widget.
The configured glass button's layer capture contains a white template glyph on
transparent backing, so its alpha channel, rather than its tint, is the ink mask.
This is direction evidence, not a glass/background-colour test.

An independent ControlTests XCUITest activated the same running app, waited for
the observer's capture marker, and took `navigationBar.screenshot()` for each
case. This captures the actual managed UINavigationBar/UIBarButtonItem, avoiding
the known blank bar layer-render problem. Bar screenshots are retained whole;
the expected horizontal movement from trailing-right to trailing-left is visible.

References were created independently with public UIKit
`UIImage(systemName: "arrow.left" / "arrow.right", withConfiguration: ...)`,
regular weight, 24-point medium scale for leaf/button, and weight-only native
size for the bar. They were drawn directly into a transparent image at 3× on
**the same running OS**, without calling Natively's resolver or measurement code.
Both correct and opposite/wrong variants are retained for every run.

Pixel comparison (Pillow Lanczos + NumPy, same procedure for every cell):

1. For leaf, bar and references, ink = `max(0, R - max(G,B))/255 * alpha/255`.
   For the transparent white button layer, ink = `alpha/255`.
2. Find the ink bounding box using ink > 0.25; reject captures with fewer than
   10 qualifying pixels. Crop that box and normalize the mask to 64×64.
   This removes native padding and size differences **in analysis only**;
   it does not alter the application or its live symbols.
3. Compute mean absolute pixel difference (0 = identical; 1 = maximal) against
   each independently rendered reference. The opposite variant is the negative
   control. Pass requires expected difference < half the wrong difference,
   and wrong difference > 0.1. Thresholds were set before computing results.

Leaf and button expected masks match exactly on both runtimes. Bar differences
are nonzero because its screenshot rendering differs from direct image drawing,
but expected variants are clearly separated from their wrong-way controls.
This establishes orientation, not pixel-identical typography or equal sizing.

The initial Arabic-language attempt without declared Arabic app localization
still reported native LTR traits; it was **not** counted as RTL-trait coverage.
The final RTL runs above corrected the disposable app's localization declaration
and recorded real RTL traits. No device-wide locale setting was changed.

## Full matrix

All rows concern `SFSymbols.arrowBackward`. Diffs use nine decimal places;
full precision and source-image paths are in [matrix.json](matrix.json).

| Runtime | Native trait | Dart case | Container | Expected fixed variant | Expected difference | Wrong difference | Result |
|---|---|---|---|---|---:|---:|---|
| 26.4 | LTR | ambient LTR | leaf | `arrow.left` | 0.000000000 | 0.216119983 | PASS |
| 26.4 | LTR | ambient LTR | button | `arrow.left` | 0.000000000 | 0.216119983 | PASS |
| 26.4 | LTR | ambient LTR | bar | `arrow.left` | 0.043321078 | 0.219322534 | PASS |
| 26.4 | LTR | ambient RTL | leaf | `arrow.right` | 0.000000000 | 0.216119983 | PASS |
| 26.4 | LTR | ambient RTL | button | `arrow.right` | 0.000000000 | 0.216119983 | PASS |
| 26.4 | LTR | ambient RTL | bar | `arrow.right` | 0.035226141 | 0.218565219 | PASS |
| 26.4 | LTR | explicit LTR / RTL ancestor | leaf | `arrow.left` | 0.000000000 | 0.216119983 | PASS |
| 26.4 | LTR | explicit LTR / RTL ancestor | button | `arrow.left` | 0.000000000 | 0.216119983 | PASS |
| 26.4 | LTR | explicit LTR / RTL ancestor | bar | `arrow.left` | 0.043321078 | 0.219322534 | PASS |
| 26.4 | LTR | explicit RTL / LTR ancestor | leaf | `arrow.right` | 0.000000000 | 0.216119983 | PASS |
| 26.4 | LTR | explicit RTL / LTR ancestor | button | `arrow.right` | 0.000000000 | 0.216119983 | PASS |
| 26.4 | LTR | explicit RTL / LTR ancestor | bar | `arrow.right` | 0.035226141 | 0.218565219 | PASS |
| 27.0 | LTR | ambient LTR | leaf | `arrow.left` | 0.000000000 | 0.219507315 | PASS |
| 27.0 | LTR | ambient LTR | button | `arrow.left` | 0.000000000 | 0.219507315 | PASS |
| 27.0 | LTR | ambient LTR | bar | `arrow.left` | 0.041353592 | 0.215851907 | PASS |
| 27.0 | LTR | ambient RTL | leaf | `arrow.right` | 0.000000000 | 0.219507315 | PASS |
| 27.0 | LTR | ambient RTL | button | `arrow.right` | 0.000000000 | 0.219507315 | PASS |
| 27.0 | LTR | ambient RTL | bar | `arrow.right` | 0.037683824 | 0.215240119 | PASS |
| 27.0 | LTR | explicit LTR / RTL ancestor | leaf | `arrow.left` | 0.000000000 | 0.219507315 | PASS |
| 27.0 | LTR | explicit LTR / RTL ancestor | button | `arrow.left` | 0.000000000 | 0.219507315 | PASS |
| 27.0 | LTR | explicit LTR / RTL ancestor | bar | `arrow.left` | 0.041353592 | 0.215851907 | PASS |
| 27.0 | LTR | explicit RTL / LTR ancestor | leaf | `arrow.right` | 0.000000000 | 0.219507315 | PASS |
| 27.0 | LTR | explicit RTL / LTR ancestor | button | `arrow.right` | 0.000000000 | 0.219507315 | PASS |
| 27.0 | LTR | explicit RTL / LTR ancestor | bar | `arrow.right` | 0.037683824 | 0.215240119 | PASS |
| 26.4 | RTL | ambient LTR | leaf | `arrow.left` | 0.000000000 | 0.216119983 | PASS |
| 26.4 | RTL | ambient LTR | button | `arrow.left` | 0.000000000 | 0.216119983 | PASS |
| 26.4 | RTL | ambient LTR | bar | `arrow.left` | 0.043321078 | 0.219322534 | PASS |
| 26.4 | RTL | ambient RTL | leaf | `arrow.right` | 0.000000000 | 0.216119983 | PASS |
| 26.4 | RTL | ambient RTL | button | `arrow.right` | 0.000000000 | 0.216119983 | PASS |
| 26.4 | RTL | ambient RTL | bar | `arrow.right` | 0.035226141 | 0.218565219 | PASS |
| 26.4 | RTL | explicit LTR / RTL ancestor | leaf | `arrow.left` | 0.000000000 | 0.216119983 | PASS |
| 26.4 | RTL | explicit LTR / RTL ancestor | button | `arrow.left` | 0.000000000 | 0.216119983 | PASS |
| 26.4 | RTL | explicit LTR / RTL ancestor | bar | `arrow.left` | 0.043321078 | 0.219322534 | PASS |
| 26.4 | RTL | explicit RTL / LTR ancestor | leaf | `arrow.right` | 0.000000000 | 0.216119983 | PASS |
| 26.4 | RTL | explicit RTL / LTR ancestor | button | `arrow.right` | 0.000000000 | 0.216119983 | PASS |
| 26.4 | RTL | explicit RTL / LTR ancestor | bar | `arrow.right` | 0.035226141 | 0.218565219 | PASS |
| 27.0 | RTL | ambient LTR | leaf | `arrow.left` | 0.000000000 | 0.219507315 | PASS |
| 27.0 | RTL | ambient LTR | button | `arrow.left` | 0.000000000 | 0.219507315 | PASS |
| 27.0 | RTL | ambient LTR | bar | `arrow.left` | 0.041353592 | 0.215851907 | PASS |
| 27.0 | RTL | ambient RTL | leaf | `arrow.right` | 0.000000000 | 0.219507315 | PASS |
| 27.0 | RTL | ambient RTL | button | `arrow.right` | 0.000000000 | 0.219507315 | PASS |
| 27.0 | RTL | ambient RTL | bar | `arrow.right` | 0.037683824 | 0.215240119 | PASS |
| 27.0 | RTL | explicit LTR / RTL ancestor | leaf | `arrow.left` | 0.000000000 | 0.219507315 | PASS |
| 27.0 | RTL | explicit LTR / RTL ancestor | button | `arrow.left` | 0.000000000 | 0.219507315 | PASS |
| 27.0 | RTL | explicit LTR / RTL ancestor | bar | `arrow.left` | 0.041353592 | 0.215851907 | PASS |
| 27.0 | RTL | explicit RTL / LTR ancestor | leaf | `arrow.right` | 0.000000000 | 0.219507315 | PASS |
| 27.0 | RTL | explicit RTL / LTR ancestor | button | `arrow.right` | 0.000000000 | 0.219507315 | PASS |
| 27.0 | RTL | explicit RTL / LTR ancestor | bar | `arrow.right` | 0.037683824 | 0.215240119 | PASS |

## Evidence and limits

- [iOS 26.4 LTR-window run](ios26.log), [iOS 26.4 RTL-window run](ios26-rtl.log).
- [iOS 27.0 LTR-window run](ios27.log), [iOS 27.0 RTL-window run](ios27-rtl.log).
- Original captures and independent references: [ios26](ios26/), [ios26-rtl](ios26-rtl/),
  [ios27](ios27/), [ios27-rtl](ios27-rtl/). Each contains all four cases and both references.
- Each observer and driver test passed; these are focused acceptance runs,
  not a rerun of the complete native suite.
- No failures or compensation. iOS 16–25 and all untested OS releases remain open.
- The gate's test concerns existing fixed-variant rendering, not admission of
  more directional catalogue entries or re-verification of Apple's directional
  symbol-to-fixed-variant artwork correspondence.

## Restoration

See [restoration.txt](restoration.txt) for byte hashes and concurrent-edit limits.
The observer and driver source files were restored byte for byte; the disposable
Dart entry point was deleted. No production framework code was changed.
Only ADR-0038, SUPPORTED_SURFACE and this evidence folder are intentional task
changes. Nothing was staged, committed or pushed. No XCTestDevices clones remain.
