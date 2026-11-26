# NavigationBar release candidate verification

The isolated candidate starts at `8b5ee489` and includes the application
theme in `7fbcd167` and the scoped ADR-0057 accessory layout. The public
NavigationBar status and composition boundaries still apply.

## Application theme and native options

| Runtime and source | Verified behavior |
| --- | --- |
| Pinned Dart 3.13.2, final candidate | 280 application, 1,470 widget, 186 FFI, 113 engine and 333 layout tests passed. Public theme tests cover both bar modes, the old host, explicit overrides, empty local theme shielding, scope removal and live reset with retained IDs. |
| Android API 37 and API 24, clean-derived public fixture | Standalone and paired bars used the application's theme. A long label changed to two lines, selection moved away and back with retained state, one line returned and clearing restored the baseline numeric layout. The tab accessibility label retained its badge value. API 37 measured heights were 186, 235, 206 and 186 px. API 24 stock truncation can leave the ellipsis absent after multiline → one line. Release APK built separately. |
| iOS 27 phone simulator, final candidate UIKit suite | 343 total, 339 passed, zero failed. The iPad-only customization validation and three tests requiring a foreground app scene skipped on this test host. |
| iOS 26.4 phone simulator, candidate public fixture | Both bar modes updated and cleared explicit badge foreground and background, including dot and numeric values, and preserved selection. The modern tab projection used native paint and the independent strip reapplied the opt-in. |
| iPadOS 27, clean candidate-derived public fixtures | Both bar modes retained a tappable accessory across Search and Close at 375 pt width. Paired persistent Search retained its browse counter, then returned to Home with the footer count intact. The window returned to regular width and restored the sidebar. A separate run verified section veto, native Edit/Done, hiding the selected section, Back, persisted hiding after relaunch, and native Reset. |
| iPadOS 27, candidate fixture with capability 14 response | Both bar modes retained reachable ordinary destinations and the authored Library section links. Existing capability-14 customization received the portable declaration. The candidate also passed its separate iPad-only packet validation. |
| iOS device Release, unsigned | Candidate-derived fixture built for arm64. Runtime interaction checks were simulator Debug runs. |

Earlier public fixtures covered regular/compact Vault reachability, pinned
placement, hidden Grid routing, and native Back in the same v16 source
family. The current iPad fixture exercised a real window resize. XCTest
reported repeated 60-second animation-idle waits after Search, while the
recorded view changes and final assertions completed.

## Android icon-start indicator

The API 37 Fold fixture used a 2.4375 density and width 2,076 px in both
public modes. The short third item rendered at 269 × 118 px for a fixed
110.25 logical width with a 48.5 minimum height. Match-available and
wrap-content both rendered at 419 × 118 px in this layout, with distinct
native settings -1 and -2. The same retained stock MDC control and its cold
mounts gave those results. Clearing restored width setting -2, height 98 px
and margin 9 px, and the selected item and application counter survived.

An existing bar resized to a 980 px window retained its icon-start
layout and adapted its measured indicator. Returning wide restored the
earlier bounds. A cold compact bar used MDC's icon-top layout. Its
137 × 78 px indicator stayed the same when expanded values changed,
matching stock. In both public compositions a build advertising the old
tier 3 kept the default native settings through all expanded width modes.

## Android active indicator and label controls

Both API 37 public compositions changed indicator visibility while
selection and badge remained usable. At a system font scale of 1.35,
the same selected tab label measured 39 px with scaling and 29 px
without it. At density 2.4375, the 27.25 logical vertical value became
66 px and the 38.25 logical horizontal value became 93 px. The cold
compact icon-top path applied the top margin, while the wide icon-start
path used its separate horizontal margin. Individual clears restored
the 10 px native values, and the indicator and application content
retained their identities. A matched build advertising capability 4
retained default values throughout the same controls in both modes.

## Standalone persistent Search

The final public fixture passed on iPhone 17e simulators running iOS
26.4 and 27, and a regular iPadOS 27 iPad Pro 11-inch (M5) simulator. A native tap selected the app-owned
browse body without opening a keyboard. Its AppBar, browse counter,
and retained bottom accessory were interactive. Explicit opening
focused native Search, rendered query results, and native Close returned
to the same browse state without an extra selection callback. While
editing a second query, programmatically committing Home dismissed
the editor, restored the tab strip and enabled a later Search tab tap.
Both browse and accessory counts survived.

The first regular iPad run found the native tab strip hidden after
selecting a different native tab during dismissal. A repeat verified
the strip after applying the latest authored index from completed
UIKit dismissal. The older-capability build on iOS 26.4 kept the
authored ordinary destination. Its local TextField accepted a query
and displayed the result. Swift validation covered composite metadata
and strict version/key values. All 346 Swift cases reported zero
failures with four environment-specific skips. The Dart suites passed
280 application, 1,473 widget, 188 FFI and 333 layout tests.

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

## Physical iOS 18

The signed Profile fixture ran on the iPhone XS with iOS 18.7.12
(build 22H390). The direct standalone IndexedStack with two scrolling
branches and no top AppBar reproduced a 64-point endpoint drop at
`f25809a0`: the last row went from y613–665 to y677–729 after switching
away and back. The native viewport stayed 729 points, and UIKit clamped
1,201 to 1,137 when the inactive scroll's content lost the resting
padding. A matched disposable run with the scoped ADR-0058 correction
restored y613–665 immediately in both bar modes and opened the detail on
the first tap. Back returned to the same interactive accessory state.
Both modes cleared and re-added the accessory. The exact production
correction also kept a mid-list row at y83.67. A static branch reserved
its body to y665, expanded to y729 on removal, and returned to y665
on re-add. The keyboard run measured the active viewport edge at y521,
matching the reported native keyboard key-region boundary. Tapping
the visible native Done key closed the keyboard and restored the
hittable accessory. The same signed fixture rendered the opt-in blue numeric badge on the iOS 18 item-backed strip
in both modes.

The separate stock UIKit Debug probe verified a feasible native
appearance mapping on iOS 18.7.12. Controller-backed legacy and UITab
presentations rendered independent standard and scroll-edge background
and shadow when the native scroll reached its edge. For an unmanaged
UITabBar the standard paint persisted at both positions. Updating and
clearing restored the expected paint in all three stock configurations.
The iOS 26.4 floating tests did not render the separate override. A
public signed Profile fixture then verified the approved explicit colors.
Standalone kept its standard surface in both positions. Paired rendered
green to orange and pink to cyan at the native edge. A separator-only
edge kept the default endpoint background exactly white at the sampled
surface and changed the separator to blue. Clearing restored the measured
standard and edge backgrounds and their native separator. The test also
selected a retained destination and exercised the legacy accessory. This
is iPhone XS runtime evidence.

## Android TalkBack spoken verification

TalkBack 17.0 ran on the API 37 Fold emulator with the public app
at `e1bfbcfe`. Audio came from the guest's actual PCM stream and was
transcribed locally. Both standalone and paired bars announced Feed
with its numeric badge 7 and selected state, Saved and Profile with tab
positions, and Unavailable as disabled. A separate TalkBack gesture run
activated Saved in both compositions. The spoken run targeted actual
native accessibility focus with TalkBack still bound. The gesture run
confirmed the resulting authored Saved content. Accessibility labels,
audio recordings and activation each verified a different part of the
same exposed control.

## Android keyboard verification

The API 37 Fold emulator ran the release-derived app at `e1bfbcfe`.
Both standalone and paired bars received Tab, Shift+Tab and Enter through
the guest's virtual hardware keyboard. Android logged `qwerty2`, input
device 0 and real keyboard scan codes. Focus traversed Feed, Saved and
Profile in both directions and skipped disabled Unavailable. Enter
activated Saved and Profile, and returning to Feed preserved its body
counter. These events were generated through the emulator keyboard
transport. No physical keyboard was connected to an Android device.

## Open acceptance

- The older iOS fallback has source and capability evidence. A clean
  phase-15 checkout passed 27 targeted legacy and standalone policy
  tests. The available simulators started at iOS 26.4 and no available
  authorized device ran iOS 15–17. Native runtime acceptance needs an
  existing iOS 15–17 target. Earlier physical iPhone XS evidence covers
  iOS 18.7.12.
- Physical external-keyboard traversal and activation needs an authorized
  device and connected keyboard. The API 37 run covers the Android virtual
  hardware input path.
- VoiceOver remains paused. The prior physical owner heard Feed. Spoken
  Saved, badge and accessory acceptance remains open. No VoiceOver
  setting was changed in this run.
