# Apple Feedback draft — not submitted

**Suggested title:** UIKit navigation title/subtitle becomes white on white during interactive pop with a scrolled colored backdrop, iOS 26.4

## Environment

Independent UIKit app, built with simulator SDK 27.1, Debug. Reproduced on iOS 26.4 (23E244), iPhone 17 Pro Max simulator. Targeted control on iOS 27.0 (24A434), iPhone 18 Pro Max simulator stays readable. No claim about other iOS 26 versions or physical devices.

## Minimal reproduction

Use [NativeSubtitleRemedyApp.swift.txt](NativeSubtitleRemedyApp.swift.txt) as the application's AppDelegate source in a scene-enabled UIKit app. No Natively dependency. Launch with `-remedy-case attributed` in light appearance (fixture default). The source uses UINavigationController, managed item title/subtitle APIs, an associated UIScrollView with green rows/black blocks, and native back interaction. No delegate appearance writes, forced title colors, custom title views or transition overrides.

1. Scroll Chats upward until its large title collapses.
2. Activate Open detail; observe the Buttons title and Subtitle throughout push.
3. Begin an interactive back-swipe partway, hold, then release to cancel.
4. Repeat with a complete pop.

[Input test source](NativeSubtitleRemedyInput.swift.txt) automates these steps. The `none` mode omits all subtitle properties and still reproduces title illegibility; `plain` uses plain instead of attributed subtitle setters. `neutral-backdrop` removes colored/block rows. `hard-edge` opts the root scroll view into the public hard edge style.

## Expected / actual

Expected: native title/subtitle remain readable against their presented background throughout push and interactive navigation, including cancellation.

Actual on this 26.4 configuration: title and subtitle become white/very pale against the white detail page during inspected transition frames, then recover; returning to a settled readable state does not prevent transient disappearance. Removing subtitles is insufficient in the reduced case. The same inspected transitions remain readable on 27.0.

## Controls and limits

No title/tint colors or navigation-bar backgrounds are assigned. Copying already inherited native bar appearances to the item does not fix the failure. Changing the actual row backdrop to neutral avoids it. The public hard top-edge treatment keeps inspected light-mode transitions readable but changes appearance, so it is not applied automatically in the framework. Default dark-mode samples were readable. Exact internal cause is unknown; please assess native transition legibility/backdrop handling. No private-API inference intended.

## Attachments to supply manually

- The two source files linked above.
- [26.4 default transition samples](native-detail-264-attributed-light.jpg) and [27.0 control](native-detail-270-attributed-light.jpg).
- [26.4 hard-edge comparison](native-detail-264-hard-edge-light.jpg).
- Relevant raw recordings from the local paths in [the report](subtitle-navigation-remedy-followup.md), if available when submitting. Raw recordings are not in Git and no report has been submitted.
