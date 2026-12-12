# FreshLine

FreshLine is a standalone Natively example for sourcing produce, booking a cold
van, and releasing demo escrow on delivery. Both runners use
`dev.natively.example.freshline`.

## Run

From the repository root, select an existing approved simulator or emulator.

```sh
cd examples/freshline
../../bin/natively pub get
../../bin/natively devices
../../bin/natively run -d EXISTING_DEVICE_ID -t lib/main.dart
```

Build one platform at a time with the repository CLI. Run the session policy
regression tests with `dart test` from this directory.

```sh
../../bin/natively build ios --simulator --debug
../../bin/natively build apk --debug
```

## Demo routes and session

Choose **Open active workspace** for the populated overview, or **Start a new
workspace** for setup and an empty pipeline. Email and Google both open the
same local workspace picker. Under **View suppliers** or **Browse nearby lots**,
open Adeyemi Family Farms and choose **Book shipment**. Confirm the review,
open tracking, and confirm demo delivery to release escrow. Under **Account**,
choose **Sign out** to return to onboarding.

Public onboarding and sign-in form one route hierarchy. The guarded
`/workspace` hierarchy contains supplier, review, confirmation, tracking,
notifications, payouts, and producers. Sign-in and sign-out reconcile to the
other hierarchy at its root. The fake session owns the booking and setup
state. UIKit and FragmentManager own native Back within each hierarchy.
Setup actions return typed route results so the workspace applies them after
the native pop settles. Sessions are local and in memory.

For a signed-out direct-route check, run with
`--dart-define=FRESHLINE_START=/workspace/supplier/review`. It opens sign-in.
The example does not register external URL associations.

## Appearance and layout

FreshLine follows system light and dark appearance using the semantic palette
in `lib/theme.dart`. The palette changes independently of the Router and
session. Overview, onboarding, supplier, booking review, confirmation and
tracking use two related content panes when they both fit. The pane layout
keeps the same child slots when it switches direction. Narrow or
large-text layouts stack the same sections. Short utility pages keep a local
reading width.

Pushed utility pages use the themed native AppBar and its automatic Back or
Up control. The supplier's About action lives in its AppBar, and the branded
supplier profile scrolls below it. Onboarding keeps the wordmark and progress
indicators in the page content. System Back returns to the preceding panel.

The timed launch splash is stationary. Onboarding and workspace pages keep
one native vertical scroll view at every viewport and text size. Its range
comes from the actual content and available viewport. System
insets keep controls accessible. Scaffold allocates the space above the body
for AppBar and accounts for the bottom navigation bar in the workspace. The
onboarding gradient and supplier profile still extend to the horizontal screen
edges. With fitting content, iOS can rubber-band and return to the starting
offset. Android clamps the offset when there is no scroll range.

The splash market scene, field, pickup and payment photos were generated for
FreshLine. Their art direction was a portrait market street from a pickup's
tailgate (`market-splash.jpg`), parallel green rows with the grower at right
(`farm-field.jpg`), produce crates in an angled pickup bed (`cold-van.jpg`),
and a lime payment terminal and black phone over wood
(`payment-terminal.jpg`).
The in-app leaf and wordmark retain their existing artwork. The launcher uses
a larger lime leaf on an opaque deep-green ground. Xcode applies the iOS
mask to the app catalog image. Android uses adaptive color and monochrome
layers on API 26+ and density-specific legacy PNGs. [Apple app icon catalog](https://developer.apple.com/documentation/xcode/configuring-your-app-icon)
· [Android adaptive icons](https://developer.android.com/develop/ui/compose/system/icon_design_adaptive)

## Revision verification

- **iPhone 17e, iOS 26.4.** Native edge Back stayed at the workspace root,
  cancelled and committed on a private route, and returned from tracking to
  confirmation. The active-workspace journey included review cancellation,
  booking, a live light-to-dark switch during tracking, delivery, and sign-out.
  A separate Accessibility Medium run reached sign-in, supplier, booking,
  confirmation and sign-out. The installed App Library icon used the rounded
  iOS mask with the enlarged leaf.
- **iPad Pro 11-inch, iOS 27.0.** In light and dark, the wide empty workspace displayed the
  setup and pipeline side by side. The run connected a demo payout account,
  booked through supplier and review, and returned and signed out. The
  onboarding image and copy and the confirmation summary and actions
  occupied separate panes.
- **Pixel 10 Pro, Android API 37.** The baseline reproduced the recording:
  predictive Back previewed onboarding from the workspace and landed there
  on commit. The revised workspace root previews the launcher, stays in the
  workspace on cancel, and returns to the launcher on commit. Native injected
  touch checked cancel and commit within Notifications and Supplier.
  The active-workspace journey retained tracking through a live theme
  switch, delivered the shipment and signed out. The wide dark setup journey
  connected a demo payout account, booked, and returned to overview. The
  installed launcher used the circular mask with visible green around the leaf.
  In the 1,400 px viewport at font scale 1.6, scrolling reached sign-in,
  supplier booking, confirmation, tracking and delivery.
- **Route policy.** The regression suite covers direct opens of all ten
  private locations while signed out, disjoint public/private histories, and
  shipment prerequisites. A cold iOS 27 launch directly at the private
  review route rendered sign-in. Both debug builds and static analysis passed.

### Vertical drag verification

Native drags on iPhone 17e and Pixel 10 Pro covered all three introduction
panels, sign-in, the four workspace tabs, notifications, supplier and
supplier information, booking review, confirmation, and tracking. Both runs
reached demo delivery. The iPhone sign-in content measured 338 pt in a
763 pt viewport, moved under the finger, and settled at its original position.
On Pixel, the native scroll view stayed mounted and fitting pages held
their position. At Accessibility Medium, the iPhone introduction measured
1,133 pt in an 844 pt viewport and kept a scroll offset after release. The
Pixel also scrolled through the introduction and supplier in a 1,400 px
viewport at 1.6× font scale. Both reduced-space journeys reached demo
delivery.

Native AppBar checks included sign-in, notifications, supplier About, booking
review and tracking. On iOS, the sign-in bar ended at 101 pt and the first text
started at 113 pt, the authored 12 pt content gap. On Android, the supplier
bar ended at 348 px and its scroll view began at 348 px. Native Back and Up
returned to their preceding routes on both targets.

### iOS native scroll edges

On iPhone 17e, UIKit's top-edge association was active on sign-in and
supplier detail. Both scroll viewports ran from y=0 to y=844 pt. The native
top and bottom resting insets were 101 pt and 34 pt. The supplier profile
started below the bar and moved behind it during scrolling. The iOS AppBar
uses its native appearance. Android retains the themed Material AppBar.

Overview uses a primary scroll view with its safe-area clearance inside
the content. UIKit's bottom-edge association was active. The viewport ran
from y=0 to y=844 pt, with the native tab bar beginning at y=761 pt. Pipeline
rows passed beneath the glass. At the end of the scroll, the last pipeline
label ended at y=745 pt, leaving 16 pt above the tabs. The tab strip stays
expanded. The shared height, background, indicator and label behavior
values continue to configure Android.

## Remaining SDK gaps

The supplier uses the standard AppBar surface above the forest-green
profile. A branded AppBar trial left a visible Android toolbar end margin
and produced dark iOS status icons over forest green in light mode. The
public AppBar has no per-route status icon style. The action glyph takes
its color explicitly from the theme.

The empty pipeline card uses a solid outline because native box borders
expose solid and none. The native label button accepts a platform icon
and text, so the demo's Google button retains its text-only presentation.
The photos and system symbols are replacements for the original artwork.

Earlier Android predictive Back checks caught headings clipping and button
labels disappearing in Notifications, Supplier, and Tracking even with
correct route history and one scroll owner per page. Hold the
edge drag at roughly 15% of screen width to reproduce. The settled destination
and labels are correct after cancel or commit. The SDK's Fragment pre-draw
path resamples the visible route rectangle while the native transition is
active. That is an investigation lead, not a confirmed cause.

A genuine horizontal pager remains pending. The public SDK exposes
horizontal offsets and programmatic scrolling but lacks snap mode,
drag-release and cancellation events, and a settled-page signal. The current
intro remains route-based.
