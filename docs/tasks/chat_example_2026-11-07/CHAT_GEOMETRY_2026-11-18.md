# Chat entry and keyboard geometry

18 November 2026. The first long-history push and the held return from Stickers
reproduced on the existing iPhone 17 Pro Max simulator running iOS 26.4. The two
fixes are in the framework. The replay used the actual Chat Home and Chat
Screen, with a disposable entry point that loaded eight archive messages before
opening Home so the long history was present at the first push.

## Owner recording

The source is the owner's 33.137-second iPhone 18 Pro Max recording, 1320 × 2868
pixels, SHA-256
`3265f10deaf5d9f1b29b7557f575f95026963289e5c222eb152e7044b415234c`.
Coordinates below are approximate points obtained from the visible edges at
one-third scale. A covered editor has no measurable bottom in the recording.
The visible history cutoff and its actual viewport bottom are different when
the keyboard overlaps the list.

| Video time (s) | Visible transition | Keyboard top | Editor bottom | History bottom |
| --- | --- | ---: | ---: | --- |
| 3.90 and 4.50 | Settled Chat with a multiline draft | 609 | 607 | 537 |
| 4.63–4.88 | First push to Stickers | ≈609 on the exposed Chat slice, then covered | Covered while the Chat slice is still visible | Cut off by the keyboard at ≈609 |
| 7.30–7.50 | First Back from Stickers | ≈609 | ≈607 once visible | ≈537 once visible |
| 9.13–9.38 | Second push to Stickers | ≈609 on the exposed Chat slice, then covered | Covered while the Chat slice is still visible | Cut off at ≈609 |
| 10.69–16.10 | Held edge return, including changes in horizontal progress | ≈609 whenever the keyboard preview is exposed | Covered throughout the sampled hold | Wallpaper and older rows extend to the keyboard edge at ≈609 |
| 16.15–16.35 | Edge return completes | 609 | 607 | 537 |
| 22.88–23.13 | Chat pops to Home | ≈609 on the exposed departing page, then absent | ≈607 in the departing page | ≈537 in the departing page |
| 24.25–24.75 and 30.33–31.00 | Two Home-to-Chat pushes, with the keyboard closed | Absent | ≈911 | ≈870, newest bubble and 11:43 clipped below it |
| 27.05 and 32.60 | Following visible list movement | Absent | ≈911 | ≈870, newest bubble and 11:43 visible again |

## Keyboard and native navigation

An independent `UINavigationController` used a page-owned `UITextView`
constrained to `UIKeyboardLayoutGuide.topAnchor`, a viewport above it, and a
second page without an editor. A held edge return disclosed a gray keyboard
preview in UIKit as well. In the control, the preview top and editor bottom
were both y=611 and the viewport bottom was y=531. The short hold returned
to the Stickers page and hid the keyboard. The following longer hold completed
and returned to the same visible draft. The comparison used each app's
page-owned editor and its native navigation gesture. [Apple's guide contract](https://developer.apple.com/documentation/uikit/adjusting-your-layout-with-keyboard-layout-guide)

| Held edge return on iOS 26.4 | Keyboard top | Editor bottom | Chat history viewport bottom | Relative to interactive `willShow` |
| --- | ---: | --- | ---: | --- |
| Chat before | ≈611 | Visually covered | 850 | Stayed expanded until 35 ms after `didShow`; then 539 |
| Chat after | ≈611 | 609 | 539 | Reached 539 after 130 ms, 2.81 s before `didShow` |
| Chat after, short hold | ≈611 | 609 where exposed | 539 | Reached 539 after 177 ms. Released to Stickers, then a further Back succeeded. |
| UIKit control, short hold | 611 | 611 | 531 | Guide, editor and viewport reached their docked positions while the gesture was still held. |

[Matched held and cancelled frame crops](evidence/geometry-2026-11-18/edge-return.jpg)

The host's route environment sampling required the keyboard to span the full
local page width. A page sliding off either side of the window includes an
offscreen strip, so that test could report zero even when UIKit's docked
keyboard covered all of the exposed page width. The existing sampling path now
tests width against the part inside the UIKit window. The vertical edge and
inset depth still come from the existing observed keyboard overlap. A fully
offscreen page still receives zero.

## First long-history push

The seven-message short history showed the whole newest bubble on entry before
and after the fix. Its closed-keyboard timestamp bottom stayed at 662.19 in
the 870-point viewport. Opening the keyboard put its timestamp bottom at
539.52 in the resized 559-point viewport. The long seeded scenario used the
original seven messages plus the standard eight archive messages. Chat Home has
no editor, so the first push starts with the keyboard closed. The keyboard and
draft-size comparisons follow that same first push.

| Measurement on iOS 26.4 | Before | After |
| --- | ---: | ---: |
| Provisional content height / viewport height | 1094 / 870 | 1094 / 870 |
| Provisional prepared maximum / first native jump | 224 / 201.33 | 224 / 224 |
| Authoritative content height / viewport height | 1148 / 870 | 1148 / 870 |
| Authoritative prepared maximum / actual native offset (before `didShow`) | 278 / 201.33 | 278 / 278 |
| Timestamp bottom on first accessibility query and after a further second, keyboard closed | 927.19 | 850.52 |
| Viewport bottom / timestamp bottom, keyboard open | 559 / below viewport | 559 / 539.52 |
| Viewport bottom / timestamp bottom, three-line draft | 539 / below viewport | 539 / 519.52 |

[First visible push and settled frame crops](evidence/geometry-2026-11-18/first-push.jpg)

The first inspected moving frames showed the same defect and correction as
settlement. On the patched run the bubble enters with the page, as soon as that
part of the page is horizontally exposed. The full bubble and timestamp end
about 14.5 points above the viewport edge after entry, with the keyboard and
with a three-line draft. The accessibility frames measured the label and footer
independently. The native frame crops verify the surrounding bubble.

The lazy list previously chose an initial end from estimated row geometry and
then applied a first-visible-row correction during measurement, as if an
existing reader already occupied that provisional offset. The first command
landed 22.67 points short of the prepared end. When authoritative route padding
then increased the content by another 54 points, the native host correctly
treated the short position as a reader away from the end. The Dart lazy
viewport now prepares the measured end through all initial measurement passes
and sends a single jump. The existing iOS end-following path handles the
authoritative geometry change in the page's first layout.

## Ownership and verification

- **Existing abstractions inspected** include the Dart lazy viewport and extent
  index, `ScrollToMutation`, the iOS scroll host's prepared bounds and end
  following, and the host's keyboard observation and route environment sampling.
- **Dart owns** row layout, trailing-range preparation and the initial target.
  **Natively owns** the route inset projection and applies existing scroll layout
  policy to native geometry. **UIKit owns** navigation, the keyboard, active
  drag and the responder lifecycle.
- **Platform requirement** is to size the visible page against the docked
  occlusion while UIKit translates it. The previous width comparison treated
  the offscreen portion as visible. The existing observation and frame handoff
  are sufficient. The initial end requirement comes from ADR-0049. The reader
  correction only applies once there is a reader position worth preserving.
- **New abstractions** are unnecessary. The existing ABI, native identities,
  mutation order and public API contract remain in use.
- **Public compatibility**. The fixes implement the existing Natively
  `keepsEndVisible` extension and docked keyboard contract. Neither alters a
  Flutter API or broadens the admitted surface.
- **Failing regressions**. The Dart test emitted 428 against a measured and
  prepared 480-point end. The iOS test projected 0 instead of 300 points in
  both translation directions. Both pass after the changes.
- **Passing checks**. 62 focused Dart tests and 15 focused Swift tests passed.
  In the running seeded app, a three-line draft survived the completed and
  cancelled edge-back replays. An older reader's anchor stayed at y=376.67
  through keyboard opening and multiline growth, and the draft survived
  interactive keyboard dismissal. Existing tests exercised retained editor
  identity and repeated viewport reversal.

The straight partial keyboard drag also completed dismissal and retained its
draft. It could not exercise a finger reversing direction before release.
The prior independent UIKit comparison observed the same dismissal on release.
See the [keyboard motion evidence](../interactive_keyboard_geometry_2026-11-07/INTEGRATED_FINDINGS.md#partial-release-is-not-cancellation-evidence).

The second ordinary push after entering Development tools, loading archive
messages and returning Home once did not expose the history or Attachments to
XCTest. Its test log was sent for separate navigation review. The successful
seeded first-push comparison isolates initial geometry from that sequence.
Fresh native validation used the existing iOS 26.4 simulator. The iOS 27
recording provides the original symptom. Physical-device and Android runs
remain outside this evidence.

The managed diagnostic builds linked before and after. Two later generic
simulator links of normal Chat reported unresolved Flutter Objective-C symbols.
The short-history replay used the freshly compiled regular `lib/main.dart`
entry in the already-linked patched diagnostic host. Its keyboard-closed and
keyboard-open checks both passed.

The review keeps the two compact frame comparisons and the measurements above.
Raw simulator recordings, test result bundles, temporary app builds, and the
disposable simulator probe and test runner were removed. The simulator was
returned to its home screen.
