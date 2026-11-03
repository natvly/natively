# Historical sampling settings

These preserve the removed scripts' sampling inputs. Use `media.dart` JSON recipes;
source movies remain external and are not substituted with new acceptance runs.
AppKit scaling can differ from historical Pillow scaling; new pixels are not claimed
byte-identical to old contact sheets.

## Subtitle navigation

For finaltransition264 / finaltransition270 respectively, times in seconds:

| State | 26.4 | 27.0 |
|---|---:|---:|
| Dart settled | 12 | 17 |
| Dart held | 15 | 20 |
| Dart cancelled | 18 | 22 |
| UIKit settled | 33 | 38 |
| UIKit held | 35 | 40 |
| UIKit cancelled | 37 | 43 |

Crop XYWH 0,150,1320,400; thumbnail maximum 610x155; canvas 1240x1120;
cells 620x185 with image origin y=25.

## Native remedy

Use video-start epoch and run-log `REMEDY` launch/push/cancel/commit/done markers.
Summary samples: cancel-0.25, cancel+1.8, commit+1.6 seconds. Crop from 0.055H
to 0.26H, thumbnails 385x164, rows 195 pixels.
Detailed samples: push+[0.5,0.7,0.9,1.1,1.3,1.5],
cancel+[0.3,0.6,1,1.8,2.7,3], commit+[0.3,0.6,0.9,1.2,1.5,2].
Crop 0.055H to 0.27H, six columns by three rows; cells 300x200,
thumbnail maximum 298x167.

## Remaining search comparison strips

Twelve frames per row at four frames/second. Reference/application start times:
iOS27 dark opening 12.5/15.3, closing 20.8/23;
iOS26 light opening 13.8/11.8, closing 22/19.5;
Android opening 2/2.7 seconds.

## Search entry packaging

Icon/custom/row/field in light and dark: three columns idle/results/dismissed,
Android and iOS26 rows, canvas1040x1250, cells330x540,
x=12+column*344, y=40+row*590+48.
iOS27 inline comparison: four states, cells250x570, canvas1040x650.
Use package.dart for selected XCResult attachments, source copies and filtered logs.

## Search-entry paired motion

The `motion` generator preserves these eight selections. Android source is
`android-THEME-committed.mp4`; its crop is XYWH 498,0,1080,2424, scaled284x640.
iOS is scaled294x640. Both play at1×,20fps; the shorter input holds its final frame.
Output duration equals the iOS interval; this is illustrative independent timing.

| Kind/theme | Android start/duration s | iOS file | iOS start/duration s |
|---|---|---|---|
| icon/light | 1.7/2.6 | other26-motion.mov | 8.4/9 |
| custom/light | 4.4/2.6 | other26-motion.mov | 21/10 |
| row/light | 7.1/2.2 | other26-motion.mov | 33/10 |
| field/light | 9.45/1.95 | inline26-motion.mov | 7/9 |
| icon/dark | 1.4/2.5 | other26-dark-motion.mov | 8/11 |
| custom/dark | 4.1/1.8 | other26-dark-motion.mov | 22/9 |
| row/dark | 6.6/1.6 | other26-dark-motion.mov | 34/8 |
| field/dark | 8.8/1.4 | inline26-motion.mov | 25/9 |

## Lost composition-source capability verification

`media_test.dart` reads the retained `title-viewport-recipe.json` and
`review-input-recipe.json` in `docs/tasks/app_bar_composition_2026-11-03/evidence/`.
The latter's three transition samples use continuous4fps extraction from
`/tmp/composition-review-title-motion.mp4`, zero-based indices50/52/53, corresponding
to the archived one-based frame0051/0053/0054 files. It verifies exact decoded frame
pixels before applying the retained crop/scale/labels. Both sheets are rebuilt at
440px-wide cells,34px label area and220px image area. Existing committed Swift
assembly remains the independently reproduced path; the two lost scripts' source
parity is unknown. Recipes specify external source paths; absent inputs must fail.
