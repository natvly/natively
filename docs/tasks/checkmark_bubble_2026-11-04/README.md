# Checkmark bubble catalogue investigation — 2026-11-04

Status: **historical investigation; proposal superseded by the owner's
catalogue-wide approval, 2026-11-04.** The 112 comparisons and original evidence
below are retained unchanged with their original scope. The former two-symbol
exception was not adopted. See the [complete catalogue implementation,
Natively example and fresh evidence](../sf_symbols_catalogue_2026-11-04/README.md)
and [accepted ADR amendment](../../adr/0038-adaptive-native-icons.md#accepted-amendment--complete-public-catalogue-and-uikit-direction-2026-11-04).
Statements below about pending admission describe the investigation checkpoint,
not the current public API.

## Cause and decision boundary

The recorded catalogue contains `checkmark.bubble` and `checkmark.bubble.fill`
with iOS 15.0 introduction. The importer conservatively marks any base name
having a `.rtl` counterpart as `unverified direction`. Its only curated
exception is `arrow.backward`. This exclusion is an investigation gate, not
evidence that Apple lacks these symbols or that older runtimes are unsupported.

Public Apple guidance says SF Symbols can adapt automatically to right-to-left
languages ([WWDC22, Get it right (to left), image section](https://developer.apple.com/videos/play/wwdc2022/10107/)).
That establishes native ownership in general, but not per-icon overrides in
Natively's three containers. ADR-0038's accepted rule is stricter: Dart selects
fixed live variants, independent of native container direction, and the leaf,
configured button and managed bar action must behave consistently.

Fresh observations contradict treating these two bases as non-directional
entries or as the same kind of fixed pair as `arrowBackward`. Removing the
exclusion alone would silently weaken that accepted direction contract.

The exact bounded amendment is
[ADR-0038-amendment-proposed.md](ADR-0038-amendment-proposed.md). It proposes
admitting **only the two requested bases**, leaving their presentation to UIKit
and documenting the per-icon-direction limitation. It remains unapproved.

## Public names and availability

| Public UIKit resource name | Recorded iOS introduction | Fresh lookup on 26.4 / 27.0 | Public Natively status today |
| --- | --- | --- | --- |
| `checkmark.bubble` | 15.0 | Live symbol on both | Excluded: unverified direction |
| `checkmark.bubble.fill` | 15.0 | Live symbol on both | Excluded: unverified direction |
| `checkmark.bubble.rtl` | 17.0 | Live fixed RTL symbol on both | Excluded: locale variant |
| `checkmark.bubble.fill.rtl` | 17.0 | Live fixed RTL symbol on both | Excluded: locale variant |

There are no corresponding `.ltr` names in the public name availability
metadata. Introduction versions were cross-checked against the local CoreGlyphs
name availability data as well as the recorded snapshot (build `26A434`).
No symbol artwork or proprietary implementation was extracted or bundled.

Availability metadata is distinct from runtime evidence: the iOS 15 / 17
introduction boundaries were not exercised on those OS releases. Natively's
minimum remains iOS 16. iOS 16–25, 27.1 and other untested versions remain
rendering/direction acceptance gaps. No new devices were created or booted.

## Fresh native rendering evidence

The disposable [Probe.swift](Probe.swift) uses public UIKit APIs and the same
native container forms Natively uses: a live template symbol in an attachment
with explicit bounds and zero-size text font, a configured UIButton, and a
UINavigationController's standard UIBarButtonItems. It does not compile or
exercise the dirty Natively host or Counter app; this is a narrow ownership
probe, not end-to-end framework acceptance.

Both existing approved, already booted simulators were used:

- iOS 26.4, build `23E244`, iPhone 17 Pro Max,
  `21D1D23A-4F67-45D6-8002-4522F9BC3403`.
- iOS 27.0, build `24A434`, iPhone 18 Pro Max,
  `394B2939-328F-412D-9199-74C45E9164E6`.

Each was launched with English/LTR and Arabic/RTL app languages. Recorded
window traits confirm both contexts (`0` LTR, `1` RTL). Within each launch,
label and button samples cross both local trait directions and both semantic
content attributes for all four names. Trait overrides are **probe controls
only**, not a proposed production mechanism.

| Container | Base name | Explicit `.rtl` name |
| --- | --- | --- |
| UILabel attachment | Initial native app/window direction selects the form; local label trait and semantic overrides did not change it in this probe | Fixed RTL in all tested combinations |
| Configured UIButton | Image follows displaying native trait; semantic attribute alone did not change the image | Fixed RTL in all tested combinations |
| UINavigationBar item | Base follows bar trait in screenshots, in both native app languages | Fixed RTL in screenshots |

The native RTL form changes the bubble tail while preserving the checkmark's
handedness. It is not a whole-image horizontal reflection. Base RTL button
images are byte-identical to independently selected explicit RTL button images
within each runtime. `flipsForRightToLeftLayoutDirection` reports false even
when a base button image adapts: that flag alone is insufficient evidence.

Retained screenshots (visually inspected) show labels then buttons in each
half, LTR trait left and RTL trait right. Rows are base, filled base, explicit
RTL, filled explicit RTL. In bars UIKit reverses item order: the LTR bar reads
filled RTL, RTL, filled base, base from left to right; the RTL bar reads base,
filled base, RTL, filled RTL.

- [iOS 26.4 LTR](evidence/ios26.4-ltr.png), [RTL](evidence/ios26.4-rtl.png)
- [iOS 27.0 LTR](evidence/ios27.0-ltr.png), [RTL](evidence/ios27.0-rtl.png)
- Matching JSON files retain lookup flags, dimensions, traits and per-sample
  SHA-256 digests. Bar evidence is visual; it is not counted as a pixel assertion.

Earlier ADR-0038 arrow-direction evidence was reused for the accepted ownership
boundary and the reason a whole-bar override is inappropriate. It does not
prove these checkmark symbols' behavior or close older-runtime gaps.

## Runnable verified UIKit example / reproduction

The standalone probe is the runnable example of the verified **UIKit API**.
It installs a separate disposable app and never modifies Counter or its Xcode
project. With Dart and Xcode tools on PATH, from the repository root:

```sh
docs/tasks/checkmark_bubble_2026-11-04/run_probe.sh \
  21D1D23A-4F67-45D6-8002-4522F9BC3403 en /tmp/checkmark-26-ltr
docs/tasks/checkmark_bubble_2026-11-04/run_probe.sh \
  21D1D23A-4F67-45D6-8002-4522F9BC3403 ar /tmp/checkmark-26-rtl
docs/tasks/checkmark_bubble_2026-11-04/run_probe.sh \
  394B2939-328F-412D-9199-74C45E9164E6 en /tmp/checkmark-27-ltr
docs/tasks/checkmark_bubble_2026-11-04/run_probe.sh \
  394B2939-328F-412D-9199-74C45E9164E6 ar /tmp/checkmark-27-rtl

dart run docs/tasks/checkmark_bubble_2026-11-04/verify_probe.dart \
  docs/tasks/checkmark_bubble_2026-11-04/evidence/*.json
dart test test/tool/sf_symbols_availability_test.dart
```

The script rejects other device IDs and requires the selected device already
be booted. It never creates/clones/boots a device or operates physical hardware.
The probe requires iOS 17+ for its experimental trait controls; that is not the
symbols' availability or Natively's deployment minimum. Build artifacts stay
under `/tmp`; Xcode project files are not used. The installed SDK emits an
incompatible-sysroot warning during direct compilation, but both simulator
executables launch successfully and record their actual iOS runtime versions.

A runnable Natively example using `SFSymbols.checkmarkBubble` cannot truthfully
be supplied before those constants are admitted/generated. It and the requested
importer/admission/name/availability regressions are the post-approval slice
listed in the proposed amendment. No unapproved API is presented as runnable.

## Checks and changes

- Four existing catalogue tests pass, including exact reproduction of both
  generated catalogues from recorded inputs. They verify the current admitted
  surface; they do not claim the requested new constants exist.
- The retained native verifier passes **112** label/button image comparisons
  across four runtime/language launches. The runnable shell reproduction was
  also executed successfully.
- Added only this task directory: proposed amendment, narrow native probe,
  scene manifest, shell runner, Dart evidence verifier, screenshots and reports.
- No production code, admission snapshot, importer, generated catalogue,
  exclusions or accepted public-surface records changed before approval.
- Counter, Xcode files and concurrent menu files were not edited. No cross-chat
  communication, Python, device creation, physical-device operation, staging,
  commits or pushes occurred.

Existing abstractions inspected:
- `SFSymbol`, `SFSymbols`, `Icon.resolveResource`, `Directionality` and
  Material `IconData.matchTextDirection`.
- SF catalogue snapshot, importer, generator and exclusion report.
- `NativelyTextStyleResolver.systemSymbol`, generated native availability table,
  native label attachment, configured button and managed bar projection.
- Existing catalogue tests, `AdaptiveIconTests`, ADR-0038's original public API
  and fixed-direction amendment, and recorded 26.4/27.0 direction evidence.

Reason a new abstraction is necessary:
- No new production abstraction is proposed. A bounded exception and curated
  metadata would extend the existing catalogue and selection path if approved.

Ownership analysis:
- Dart owns: explicit platform pairing, existing fixed-pair direction selection,
  icon configuration and structural layout.
- Natively owns: catalogue admission, version metadata, validation, platform
  transport and projection into the existing native containers.
- Native platform owns: live SF Symbol resources and their container-dependent
  directional presentation.

Platform requirement being satisfied:
- Let UIKit render the selected native symbols without synthetic mirroring or
  stale framework direction replay over native presentation.

Why existing ownership is insufficient:
- The accepted fixed-pair rule requires a public fixed LTR resource that these
  bases do not provide. A base resource adapts in native controls; `.rtl` is
  fixed but introduced later and cannot serve as the missing LTR resource.
  Admitting bases as ordinary non-directional entries would misstate the
  contract; a bounded public promise change needs approval.

Flutter API verified:
- No Flutter-like constructor or parameter was added/changed. The existing
  ADR-0038 audit is the authority for Icon and its adaptive extension. No new
  Flutter conformance claim is made by this investigation.

Flutter baseline:
- Repository baseline is Flutter 3.47.2 / Dart 3.13.2. SF Symbols are an existing
  Natively extension, not a Flutter catalogue.

Intentional deviations:
- None implemented. Proposed: for exactly these two bases, native-container
  direction replaces the per-icon fixed-variant promise, with explicitly
  documented container differences and no independent Dart direction override.

Deferred:
- Owner decision on the exact amendment, then importer/snapshot changes,
  regeneration, public API regressions and runnable Natively usage example.
- Native rendering/direction acceptance on iOS 16–25 and other untested versions.

Not admitted:
- Both requested bases remain excluded pending approval; explicit RTL variants
  and unrelated directional/locale symbols remain excluded under current policy.
