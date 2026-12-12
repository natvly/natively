> Repository tooling update (2026-11-03): executable replacements are in `tool/evidence/`. See [tooling instructions](../../../../tool/evidence/README.md) and the complete old-to-new command inventory. Historical measurements remain unchanged. Capture recipes require explicit targets and fresh output paths.

# Expressive default-color follow-up — 27 October 2026

## Finding and correction

The reported dark capture is real, but its cause is the acceptance fixture's
forced **light** local palette, not a failure to invalidate native button resources.
`static_app_bar_acceptance.dart` started `_dark = false` and wrapped its subtree
in `Theme(ThemeData(brightness: light))`. The native Activity/surfaces were dark.
This affects body TextButtons and both AppBar slots through the same inputs.
ADR-0037's local Theme contract is palette-only: it does not force platform surface
appearance. The old [dark capture](static-large-rtl-dark.png) remains as evidence
of that mismatched configuration; it is superseded for default-palette acceptance.

The separate acceptance fixture now follows NativeApp's system appearance, without
that local Theme or its palette-only toggle. The owner's `icon_button.dart` is
unchanged. **No production framework color, theme or scheduling code was changed
in this follow-up.** Reinstating the old fixture makes the new mounted system-night
regression fail (`OS palette committed dark=true`); restoring the correction passes.
This is a fixture regression and correction, not a claimed fail-before native fix.

## Traced owners and independent reference

The shared Dart button configuration resolves local Theme brightness when present,
otherwise MediaQuery/platform brightness. `buttonBrightness` already marks a native
resource change. `NativelyMeasurementHost.themedContext` converts the numeric input
into a Configuration night mode before constructing the themed button. Its factory
uses the official component attributes; `applyConfiguredButton` updates the native
text/background/ripple/stroke state lists and image inputs on resource changes.
Consequently retained controls correctly changed palette when given the correct
input. Adding another invalidation or overwriting labels with white would mask the
fixture mismatch and violate intentional local-theme semantics.

Tests build independent MaterialButtons using explicit
`Theme.Material3Expressive.Light.NoActionBar` / `.Dark.NoActionBar`, rather than
asking Natively for expected colors. Native state lists agree for enabled, pressed
and disabled states. The MDC [text foreground selector](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/button/res/color/m3_text_button_foreground_color_selector.xml)
uses theme roles and native disabled treatment; those lists are retained, not flattened.

## Fresh validation

Source: working tree based on `7f87e52`, `phase/15-android-page-transition`.
MDC **1.14.0**, `Theme.Material3Expressive.DayNight.NoActionBar`, pinned Flutter Zero
runtime ending `f98b486b54eb4fa6237be0c29842fd0ef5c76412`, Java 17.
Pixel_9_Pro_Fold `emulator-5554`, API **37**, Android 17, density 2.4375, debug.
These are functional/color results, not release-performance or physical-device evidence.
[Compact terminal/native excerpts](dark-mode-contrast.excerpt.log).

| Check freshly run | Result |
| --- | --- |
| NativelyMeasurementHostTest complete class | 23 passed, 0 failures/errors, 6.197 s |
| StaticAppBarAcceptanceTest | 2 passed, 6.604 s |
| AppBarButtonHostingAcceptanceTest | 2 passed, 35.250 s |
| Generated-project static acceptance | Same 2 passed, 6.790 s |
| Generated-project system-palette test at font scale 2.0 | 1 passed, 4.249 s |
| Dart analysis of corrected fixture | No issues |

The two new unit regressions cover cold requested light/dark resources independently
of the Activity, and same-control light → dark → light, default → explicit → clear,
text/icon/background colors, pressed/disabled native lists, callbacks and unchanged
background/animator identity. TextButton and TextButton.icon share the text profile;
four IconButton profiles cover the other supported Expressive constructions.
The existing contact/state-override regression remains in the passing class.

The mounted static flow starts cold dark and follows dark → light → dark → light;
leading, action and body TextButtons retain identity and match independent state
lists. Existing sizing/body allocation, width/title/RTL changes, callbacks and
clearing still pass. The seven-constructor hosted flow checks both slots, current
callbacks, disabled state, RTL, explicit style/clearing and native overflow on a
320-dp bar. Five Material constructor profiles receive independent light/dark list
comparisons; generic Button and compatible system-icon hosting are not falsely
classified as MaterialButton references. The seven-constructor contact sheet
shows their actual different native representations.

The generated project was built through the existing CLI asset-sync/pinned build
path. Its copied measurement-host source matches the active source, and the same
live palette/static tests pass, including a separate scale-2 system-palette run.
This establishes generated Android parity for this scenario, not every generator
option or accessibility configuration. Static/collapsing geometry and native shape
motion evidence from [the earlier fitting slice](static-fitting.md) and
[foundation report](README.md) is reused; those full suites were not rerun here.

## Visible contrast

![Correct system-light defaults](dark-mode-static-light.png)
![Correct system-dark defaults](dark-mode-static-dark.png)
![Seven hosted constructors, light and dark](dark-mode-hosted.png)

The two static images are unchanged-pixel crops of emulator screenshots. The hosted
image is a labeled contact sheet, not a single simultaneous toolbar. Reproduce the
sRGB relative-luminance calculation with `swift tool/evidence/images.swift contrast CONTRAST.json OUTPUT.json`.
For each static label, the script counts pixels in its documented region, takes the
solid adjacent surface and full-opacity ink, linearises sRGB and computes
`(Llighter + .05)/(Ldarker + .05)`. Anti-aliased edge pixels are excluded; this does
not measure physical display calibration or all backgrounds/states.

| Enabled content / actual surface | Light | Dark |
| --- | ---: | ---: |
| Lead, Save and body Static size text | 6.12:1 | 10.91:1 |
| Plain/outlined icon | 8.88:1 | 10.91:1 |
| Filled icon | 6.44:1 | 7.71:1 |
| Tonal icon | 7.19:1 | 7.19:1 |
| Sampled tonal pressed surface | — | 6.35:1 |

Static text colors are `#6750A4` on `#FEF7FF` and `#D0BCFF` on `#141218`.
The measured enabled samples exceed WCAG's [4.5:1 normal-text criterion](https://www.w3.org/WAI/WCAG22/Understanding/contrast-minimum.html)
and [3:1 non-text criterion](https://www.w3.org/WAI/WCAG22/Understanding/non-text-contrast.html).
Disabled controls are exempt from those criteria; their native state-list equivalence
is tested rather than treating intentional low emphasis as an enabled-color defect.
These sampled ratios are bounded contrast acceptance, not an all-state accessibility
certification. Generic Button's retained legacy appearance has no Expressive claim.

## Fresh bounded iOS accessibility follow-up

The existing mixed-toolbar input flow was repeated with each public Accessibility
setting enabled separately through Settings, on the same fixture and installed host:

| Runtime | Reduce Transparency then Reduce Motion | Result |
| --- | --- | --- |
| iOS 27.0 / iPhone 18 Pro Max | Both settings verified enabled, each followed by the existing mixed-toolbar flow | 1 probe test passed, 115.060 s |
| iOS 26.4 / iPhone 17 Pro Max | Same | 1 probe test passed, 102.597 s |

Each flow covers default foreground, explicit purple override, clearing, actual
Camera/Add/Prominent activations with current counts, RTL and custom/system path
transitions. Screenshots were inspected: default symbol and text remain legible,
explicit overrides remain effective, and clearing returns the native default.
These are functional and still-image observations; they do not quantify motion,
prove all combinations of settings, or replace VoiceOver traversal acceptance.
The 27.0 run used dark appearance and the 26.4 run light appearance.

![iOS 27.0 settings and color phases](ios27-accessibility.png)
![iOS 26.4 settings and color phases](ios264-accessibility.png)

These are labeled crops/rescalings of XCTest attachments, each row a separate
setting. [Disposable method patch](ios-accessibility-probe.patch) reproduces the
probe with the existing `app_bar_button_hosting_acceptance.dart` fixture installed;
no production iOS changes. The Settings toggles were checked enabled before input
and restored to off afterwards. The test file was restored byte for byte.
Earlier unsuccessful automation attempts (Settings navigation/toggle selection and
an initially mismatched installed fixture) are local diagnostic attempts, not
passing product evidence; the final runs above are the correctly configured runs.
Historical increased-contrast/accessibility-extra-large results are reused.
Generated-iOS runtime and iOS 16–25 fallback acceptance remain unverified.

## Ownership, compatibility and remaining work

Existing abstractions inspected: shared button inputs/configuration/state handling;
NativeApp/Theme/MediaQuery brightness propagation; Android themed component factory,
resource invalidation and retained application; AppBar fitting/hosting; generated
project integration. Reason a new abstraction is necessary: none. Existing owners
already satisfy the correct-input behavior.

Dart owns requested palette/configuration, constraints and semantic identity.
Natively translates it into native resources; Android/MDC owns surfaces, state
lists, shapes/animations, feedback, placement and overflow. No synchronization,
ABI, interaction ownership, static fitting or scrolling contract changes.
Flutter API verified: existing complete ButtonStyle/TextButton/IconButton inventories
against pinned Flutter 3.47.2 are reused; no public API was added or reclassified by
this follow-up. Android arbitrary shape overrides remain explicitly unsupported;
supported color customization remains available.

Generic public Button is a separate unresolved owner decision: retain its existing
legacy semantics temporarily, deprecate with caller migration, or internalize in a
source-breaking change. This task chooses none and does not make other buttons
inherit from it. Older Android runtimes, folded posture, cutouts/three-button mode,
full assistive-technology traversal and all text-scale combinations remain open.
Generated-iOS runtime acceptance and iOS 16–25 fallback evidence remain open.
No claim of a fully green repository, complete migration or Phase 15 completion.

Raw build/test logs and full-resolution intermediate captures are local under
`/tmp/natively-contrast-20261027/`, not Git artifacts or durable links. Only compact
excerpts/crops are retained. Disposable fixture instrumentation is restored; owner
example and Xcode project changes are preserved. No physical-device operation,
staging, commit or push.
