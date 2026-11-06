# Native visual evidence

These are actual application/native-reference screenshots; contact sheets only
crop and scale originals. They do not generate or repaint controls.
`source-attachments.json` maps original captures to source paths, XCTest attachment
metadata/result bundles where available, and SHA256. The task-wide manifest also
covers the sheets and original files. Full recordings/result bundles and builds
remain in the disposable validation root; no new menu-motion claim is made.

## Inspected comparisons

| Sheet | Inspection / valid scope |
|---|---|
| [iOS before/after](comparison-ios-before-after.png) | Original incorrect glass font/tint versus corrected regular-size application and UIKit reference. Font20 and plus tint visibly corrected. |
| [iOS light states](comparison-ios-light-states.png) | Idle, green update, clear, disabled, RTL; existing normal-size content results are unchanged by the later trait fix. |
| [iOS dark states](comparison-ios-dark-states.png) | Same checks under dark appearance. Final original `after-dark-idle.png` was additionally inspected after the final rebuild. |
| [iOS larger-text fitting](comparison-ios-large-fitting.png) | Before native trait correction, final application, matched independent UIKit body reference. Previously clipped titles now fit. |
| [iOS larger-text states](comparison-ios-large-states.png) | Final application green update, clearing, disabled and RTL; explicit descendant colors remain visible where admitted. |
| [Android light](comparison-android-light-states.png) | Application/reference rows for idle, update, clear, disabled and RTL. |
| [Android dark](comparison-android-dark-states.png) | Same under dark appearance. |
| [Android larger text](comparison-android-large-states.png) | Same at scalar1.8; final reference uses matched pixel font input. |

The original final iOS26.4 images use `after-*`; final matched UIKit body references
use `reference-*`. Android counterparts use `android-application-*` and
`android-reference-*`. Fresh input and the separate disabled-center-input checks
are reported in the task README and logs, not inferred from screenshots.

## Comparison boundaries

- Independent UIKit reference uses the same effective explicit content/style
  inputs and native body fitting. Its native toolbar custom-view layout/grouping
  is different from Natively's established Dart allocation and toolbar-background
  correction. It is **not** a whole-AppBar background/position pixel oracle.
  AppBar preservation additionally relies on native fitting/subtree regressions.
- The reference recreates controls when modes change; retained identity is proved
  separately by Natively Dart/native tests, not that reference's screenshots.
- Cleared legacy reference tint inherits its controller's white/black, while the
  application inherits blue from its component theme. Disabled toolbar explicit
  colors also differ. Those differently configured values are excluded from
  matched-default-color claims. Explicit matched body content remains comparable.
- Android inherited surface colors differ between fixture themes. Compare the
  matched explicit content, native sizes and input; no entire-canvas parity claim.
- Painted-content scan logs measure colored pixels, not hit rectangles or glass
  backgrounds. The top leading/action entries form one scan group and are not
  interpreted as a single control. The legacy larger-text plus row differs by one
  raster pixel in total width and has separate structural allocation.

## Preserved excluded/historical evidence

`historical/after-light-large-*-before-final.png` records the real clipping defect,
including frames whose input tests passed. `before-trait-light-large-idle.png` is
that defect's indexed before image. These are not final acceptance captures.

`historical/reference-light-large-*-before-final.png` used preferred-body scaling
instead of the declared reference-font14 scalar and is excluded from matched
larger-text comparison. Earlier reference builds with zeroed glass insets,
unset UIBarButtonItem enabled state, Android status-bar overlap or nonlinear SP
remain in the isolated result bundles/logs; no final matched claim uses them.
`checks/paint-bounds-large.jsonl` records superseded scale/ROI evidence, while
`checks/paint-bounds-ios-scaled-final.jsonl` uses final source and full glyph ROI.

`checks/app-scaled-build.log` has excluded mixed-source provenance after a failed
copy command. The final verified build/input logs and matching source hashes are
recorded separately. Historical failures are kept, not relabelled as passes.
# Fresh iOS27 and MenuItemButton follow-up

`ios27-attachments.json` identifies the original native screenshots used for
`ordinary27-light-dark.png` and `ordinary27-large-states.png`. These sheets were
inspected for explicit body text/image styling, larger-text clipping and retained
state changes. The independent UIKit reference's toolbar grouping/backgrounds
remain excluded from whole-AppBar equivalence claims. The sheet renderer only
crops/scales originals; no mockups or retouching.

Menu row state colors have a separate [evidence report](../menu-state-colors/README.md)
with original application/reference screenshots in both themes. The UIKit title
color limitation is visible independently; Android disabled labels and icons use
the requested reddish color. These checks do not repeat navigation overlap tests.

