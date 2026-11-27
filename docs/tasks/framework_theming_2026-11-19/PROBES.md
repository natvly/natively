# Native theme mapping probes — 19 November 2026

These are disposable independent platform controls, not Natively acceptance.
No new simulator or emulator was created. The already-existing NativelyAvatarApi24
AVD (emulator-5554, API 24) and already-booted iPhone 17 simulator
8D536F6A-00FF-469D-A1C6-6E1C9BA6D858 (iOS 26.4) were used. The user’s active
simulators and physical phone were not used. Free space was about 107 GiB before
probing. No Instruments recording or raw trace was created.

## Android public setters

A disposable instrumentation test constructed all four native Material 1.14.0
Expressive icon-button styles in a local themed context. On the main thread it
retained the actual background and `shapeAppearance` object, set native checked
and pressed state, then replaced text/icon/background/ripple ColorStateLists.
It asserted background and shape reference identity, checked/pressed retention,
checked fill, disabled foreground and original foreground/background/ripple
restoration. Result: **OK (1 test)**; all four style iterations passed on API 24.

This establishes that public setters can preserve native stateful shapes and
background ownership. It does not establish the correctness of a future Natively
role mapping, gesture animation, actual rendered contrast or framework retention.
The probe initially referenced a nonexistent shape getter; the corrected probe
uses MaterialButton's public `shapeAppearance` getter. No hidden resource loader
or restricted Material ColorResourcesOverride API is needed.

## UIKit tint-only configuration

A separate UIKit app mounted `.plain`, `.filled`, `.glass` and `.prominentGlass`
UIButtons with title and template checkmark. Their only color input was
`tintColor = #16834a`; configuration baseForegroundColor and baseBackgroundColor
remained nil. Each state settled for one second before logging and capture.

| State | Plain foreground | Filled foreground | Glass foreground | Prominent foreground |
| --- | --- | --- | --- | --- |
| Light enabled | #16834a | white | black | white |
| Dark enabled | #16834a | white | white | white |
| Dark highlighted | (0.2690, 0.6110, 0.4322, 1) | white, alpha .75 | white | white |
| Dark disabled | native secondary label, alpha .2980 | same | same | same |
| Dark increased contrast, enabled | #16834a | white | white | white |
| Clear tint, light | native system tint | white | black | white |

The native glass foreground remains neutral; tint is not an instruction to paint
all glass content green. Visual captures confirmed native green filled/prominent
surfaces and neutral ordinary glass. Foreground RGBA is not a measurement of
composited glass pixel contrast. Increased contrast is native behavior, not a
synthetic Material contrastLevel adjustment. Disabled controls are not an enabled
contrast claim. A preliminary synchronous state capture was discarded because
UIKit configuration updates had not settled; only the delayed results above count.

## Availability finding

The installed UIKit SDK declares UITab.selectedImage available from iOS **26.1**.
UITabBarItem.selectedImage is available on the older supported runtimes. UISearchTab
continues to own its Search symbol and interaction on iOS26+. The iOS26.0 ordinary
UITab path needs a documented public fallback; never call the newer setter there.

## Cleanup / acceptance

Disposable source, builds and screenshots remain under /tmp/natively-theme-probe
until the final compact evidence export; cleanup must be recorded before handoff.
No production framework code has been changed by these probes.

## Selected-image integration checkpoint

Dart standalone projection/removal tests pass on both platform descriptors.
The first iOS26.4 native test run passed paired controller/item retention and
application-declined selection, but its standalone clearing assertion incorrectly
expected selectedImage's getter to return nil. UIKit returns the ordinary image
as its fallback. The test now compares an independent UITabBarItem created with
selectedImage:nil. This changes the test expectation, not the native mapping.
The first run's 43 MiB xcresult was deleted after recording this result.

Corrected selected-image run: iOS26.4 passed three tests (two selected-image,
one palette decoder). Android API24 Robolectric passed palette decoding and
selected-image checked-state/removal. The 276 KiB successful xcresult was deleted
after recording the outcome. Full user-input and hot-reload acceptance is pending.
A later macOS Swift run is blocked by a concurrent unguarded UIKit-only
NativelyIndexedStackView reference in NativelyIosHost.swift; iOS runtime validation
continues independently. No unrelated source correction was made for that failure.

Configured-button checkpoint: iOS26.4 passed four focused tests (palette parser,
two selected-image tests, retained ambient tint/clear). The corresponding
20:09:59 xcresult was removed after recording this outcome. Android API24
Robolectric now passes seven focused tests, including fresh native Material
navigation paint comparison across dark/light changes and explicit palette
clearing, plus effective enabled-fill contrast for legacy accent buttons.
Sixteen focused Dart value/theme/selected-image tests pass. These remain scoped
checks, not acceptance of the unfinished consumer matrix.
