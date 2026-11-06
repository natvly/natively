# Inspected native styling evidence

All images are actual screenshots, with labelled crop/scale sheets for comparison;
no generated UI. Original selected PNGs are retained alongside the sheets.

- `ios-before-after-reference.png`: original black body symbols, Dart-only correction,
  final explicit body/AppBar tint and independent UIKit control. Only final images
  establish the combined correction; the intermediate body defect stays visible.
- `ios-explicit-disabled-clear.png`: explicit image override and native disabled
  feedback compared with UIKit; no claim of arbitrary UIKit menu-title tint.
- `ios-clearing-large.png`: native defaults restored after clearing, larger text,
  live avatar update/RTL. Native surfaces remain platform-owned.
- `android-explicit-light-final.png`: corrected equivalent independent reference
  insets and production application explicit surfaces. Earlier unmatched reference
  inset captures are excluded, not evidence of a production fitting defect.
- `android-state-dark.png`: enabled/disabled colors, clearing and dark appearance.

`../checks/ios-painted-bounds.json` contains76 painted-color measurements. Explicit
body outlines are168×168px at3x (56×56pt), matching UIKit in all four profiles.
Equivalent AppBar leading/menu and action ordinary/menu painted outlines match
within their existing contextual paths:168×132px, or155×108px for the filled
profile. These are painted surfaces, not just tap frames. Android explicit green
bounds126×150px and native frames150×150px match the independent reference across
four profiles and all three themes/configurations. Antialias pixel counts need
not be identical. Default dark filled native body/AppBar colors can differ under
existing native toolbar contrast policy; no universal default-pixel identity claim.

Fresh result bundles: `variants-final.xcresult` (four application tests) and the
reference-only cases in `variants-reference.xcresult` (two independent tests).
Their full paths, reproduction and earlier failures are documented in the parent
README/reproduce. Compact logs/manifests identify the selected evidence; binaries,
all attachments and build/result caches remain disposable outside the repository.
