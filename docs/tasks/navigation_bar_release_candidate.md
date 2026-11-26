# NavigationBar release candidate verification

The isolated candidate starts at `8b5ee489` and includes the application
theme in `7fbcd167` and the scoped ADR-0057 accessory layout. The public
NavigationBar status and composition boundaries still apply.

## Application theme and native options

| Runtime and source | Verified behavior |
| --- | --- |
| Dart, final candidate | 280 application, 1,470 widget, 186 FFI, 113 engine and 333 layout tests passed. Public theme tests cover both bar modes, the old host, explicit overrides, empty local theme shielding, scope removal and live reset with retained IDs. |
| Android API 37 and API 24, clean-derived public fixture | Standalone and paired bars used the application's theme. A long label changed to two lines, selection moved away and back with retained state, one line returned and clearing restored the baseline numeric layout. The tab accessibility label retained its badge value. API 37 measured heights were 186, 235, 206 and 186 px. API 24 stock truncation can leave the ellipsis absent after multiline → one line. Release APK built separately. |
| iOS 27 phone simulator, final candidate UIKit suite | 343 total, 339 passed, zero failed. The iPad-only customization validation and three tests requiring a foreground app scene skipped on this test host. |
| iOS 26.4 phone simulator, candidate public fixture | Both bar modes updated and cleared explicit badge foreground and background, including dot and numeric values, and preserved selection. The modern tab projection used native paint and the independent strip reapplied the opt-in. |
| iPadOS 27, earlier public v16 foundation fixture | Native Edit/Done and persisted section visibility, authored route indices, pinned and sidebar-only roles, compact reachability, native Back, and regular restoration. A separate mixed Search/accessory run and a tier-14 host fixture passed. The tier-14 fixture used a host with the older capability response and no new packet. |
| iOS device Release, unsigned | Candidate-derived fixture built for arm64. Runtime interaction checks were simulator Debug runs. |

## Detached Search accessory motion

Compare cold launches on the same iOS 27 iPhone 17e simulator in Dark
appearance. The public Natively fixture has three normal destinations and
detached Search. Its committed accessory uses the Chat-style icon, one-line
title and two controls. Real Play and Forward callbacks update counters.
Stock UIKit uses a `UITabBarController`, `UISearchTab` and `UITabAccessory`
with a matched layout. The public fixture is separate from the Chat app.

Both arms entered a query, showed the result, used the keyboard's actual
native Close, confirmed the keyboard was gone and Home and a hittable
ordinary Saved tab were restored, and delivered exactly one callback per
accessory button tap. A separate app-owned Close test also delivered both
callbacks. Its editor dismissed while the compact Search launcher remained,
so that test is excluded from the system Close comparison.

The table shows the peak-to-peak variation of each visible element relative
to its capsule edge, in points, over the sampled moving frames. The note
and title are measured from the left edge of the centered capsule. The
controls are measured from the right edge. Frames with the accessory
occluded by the keyboard are excluded. Marker positions are color
centroids in the 3× recordings. Small differences are subject to raster
sampling and antialiasing.

| Arm and transition | Frames | Note | Title | Play | Forward |
| --- | ---: | ---: | ---: | ---: | ---: |
| Candidate Open | 33 | 0.42 | 0.86 | 0.54 | 1.01 |
| Stock Open | 31 | 0.50 | 0.70 | 0.56 | 1.05 |
| Candidate Close, visible segment | 45 | 0.34 | 0.90 | 0.40 | 1.01 |
| Stock Close, visible segment | 48 | 0.34 | 0.89 | 2.22 | 1.22 |

Moving-frame sample intervals were 15/12 ms median and 21/21 ms maximum
for candidate Open/Close, compared with 15/10 ms and 21/20 ms for stock.
The recorder measures observed frame spacing during the visible segments.

In an instrumented copy of the candidate, the title started at 205 pt and
measured at the newly offered 191 pt during the 334 pt allocation. The
callback applied and acknowledged the full frame batch on the main thread
in 6.62 ms. Close returned to 348 pt for the same retained root and
acknowledged in 0.55 ms. This trace is separate from the visual arm.

The prior accepted Debug implementation comparison measured the first cold
paragraph at 201 pt, inside the actual 334 pt accessory offer, and observed
successful application and acknowledgement before UIKit layout returned.
Its reverse allocation was 348 pt with the same root. Across that work,
independent text and wrapping, nested/stateful controls, RTL, reversal and
refusal probes cover additional compositions. Candidate Dart and UIKit
tests cover reentrant refusal, inactive or stale roots, frame-batch
validation, reversal and ordinary recovery. The iOS 26 and paired paths
retain their existing asynchronous allocation.

## Open acceptance

- The iPhone XS on iOS 18.7.12 was disconnected during this candidate pass.
  Earlier physical legacy accessory results remain valid for their tested
  builds. Fresh signed candidate runtime and separate standard/scroll-edge
  appearance behavior on that device still need direct verification. The
  iOS 26.4 stock appearance probe showed no independent visible mapping.
  The candidate exposes no new standard/scroll-edge API.
- Accessibility tree labels, values, selection and hittability were
  inspected across the native fixtures. VoiceOver and TalkBack spoken
  announcements and external keyboard traversal remain unverified.
