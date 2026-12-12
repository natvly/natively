# Native-owned Android AppBar default sizing — 27 October 2026

This checkpoint supersedes earlier fixed standard-height and Dart-selected
112/120 defaults. It completes the scoped default-sizing correction, not Phase 15
or the whole Expressive migration. The separately approved
[button typography correction](button-native-typography.md) is also implemented;
its independent validation and remaining limits are recorded there.

## Ownership and implemented mapping

ADR-0042 records the owner's requirement before implementation. All unspecified
Android AppBar heights now come from existing cache-first intrinsic measurement:
Android/MDC supplies intrinsic information; Dart constrains and positions it.
No new scheduler, suspended layout or FFI dependency enters structural layout.

Independent AppBar capability **2**, same NATM/NATR v12 kind-3 framing, adds
presentation 0 (standard MaterialToolbar) and 3 (native pinned row). Capability 1
retains static medium/large 1/2 only. Neither capability upgrades button mapping
3 / ABI 5. iOS measurement and UIKit geometry are unchanged.

Static bars query their allocated finite width. Admitted explicit standard
`toolbarHeight` bypasses the default query; clearing resumes it. Medium/large
explicit toolbarHeight and public leadingWidth remain rejected. Insufficient
space fails rather than falling back or clipping. Extra parent minimum height is
honoured. The collapsing envelope keeps MDC ownership and reserves the measured
pinned row in Dart. Top/system insets remain outside content-only metrics and are
added once. Removed numerical initializers were design guesses, not structural
constraints; native published minimums still legitimately constrain native fitting.

Unspecified toolbar title typography no longer passes ordinary Text's 14/400/normal
defaults. Partial family/weight/style overrides resolve against the native face;
explicit title styling remains available. Color/default-palette behavior is unchanged.
This title correction does **not** fix button typography's separate concrete-value
wire contract.

## Independent checks and fresh results

MDC **1.14.0**, Expressive DayNight theme. Robolectric API 34 comparisons construct
plain MaterialToolbar / CollapsingToolbarLayout references independently, not with
Natively's AppBar factory. 72 cells: 32 plain, 32 mixed controls, eight explicitly
styled; presentations 0–3, widths 260/600, text scales 1/2, LTR/RTL. Eight additional
pinned-row comparisons cover collapsing geometry. The fixture's observed plain
heights at density 1 were standard 64, medium 116/127 at scale 1/2, large 126/134,
pinned 64. They are observations, not replacement framework constants.

The mixed sizing case independently resolves requested fixed 120×50, max 90×60,
min 70×40 to effective 90×50 before native allocation. Independent wire tests
check nested records, bounds, context mismatch and failed-batch behavior. A title
partial-font regression fails before preserving the native base, then passes.

| Validation actually run | Result |
|---|---|
| natively_widgets full suite | 1,025 pass |
| widgets focused after final brightness fallback | 169 pass |
| natively_layout | 297 pass |
| natively_ffi | 114 pass |
| natively | 111 pass |
| Android host unit suite, final native title change | 247 pass, zero failures/errors |
| Fold static acceptance, correct matching Dart fixture | 2 pass |
| Fold AppBar title acceptance | 1 pass |
| Fold collapsing acceptance, separate matching fixture | 5 pass |
| Root test/tool after final documentation updates | 34 pass |
| Dart analyze: four affected packages | zero errors/warnings; six existing deprecated-alias infos |

The final title-only native correction was followed by full Android units and
static/title acceptance; collapsing acceptance preceded that partial-font change.
No scrolling production change. Earlier static launch against the wrong compiled
Dart fixture failed; rebuilding its matching fixture passed. This was a fixture
selection failure, not hidden product acceptance. Dart suites preceded the final
native-only title-span correction. Root tool validation was rerun after final documentation updates. [Compact build/test excerpts](native-default-sizing.excerpt.log).

Dart neutral fake intrinsic height 180, explicit 87 and clear back to 180 prove
allocation follows measurement instead of native-looking constants; identity is
retained. Tests cover body/insets, constraints, title/theme/width changes, complete
keys, cache hits/misses/deduplication, capability isolation and invalid replies.
Existing generated-project parity and native state-shape evidence are reused from
[the migration report](README.md), not rerun as a new generated-project claim.

## Live geometry and visual scope

Pixel_9_Pro_Fold, explicit emulator-5554, API **37 / Android 17**, debug functional
build, density 2.4375, pinned Flutter Zero. No physical device, release timing,
finger-latency or fresh hitch claims. Matching fixture input verifies callback
continuity across size/title/theme/RTL updates. The static sequence covers standard,
medium/large, explicit sizing/clearing and supported title styling.

Retained representative captures:

- [Medium light](native-sizing-medium-light.png)
- [Large narrow RTL](native-sizing-large-narrow-rtl.png)
- [Standard narrow RTL](native-sizing-standard-narrow-rtl.png)
- [Standard explicit height](native-sizing-standard-explicit.png) → [cleared](native-sizing-standard-cleared.png)
- [Dark appearance](native-sizing-dark.png)

Inspection confirms the measured static slots and body placement, native title
ellipsis at narrow widths and controls present in these captures. Ellipsis is not
full-title containment. The dark sample is readable, but no fresh pixel contrast
measurement is claimed; reuse the independently measured palette report. No new
held-press frame sequence or full accessibility matrix is established by these
captures. Historical iOS 26.4/27.0 evidence remains in its original reports; no
fresh iOS suite or device operation was performed for this Android correction.

## Remaining work and restoration

The separately approved button typography amendment is now implemented with
[bounded acceptance](button-native-typography.md). Generic public Button policy,
older Android coverage, generated-iOS/runtime gaps and final broad platform
acceptance remain open. Native default sizing itself no longer relies on Dart
56/112/120/64 design defaults. Phase 15 remains open.

Owner example/Xcode files are preserved. Disposable typography instrumentation
was restored byte for byte. No source-control staging, commits or pushes. Raw
build outputs stay local under `/tmp/natively-appbar-sizing-20261027` (not Git
artifacts); retained excerpts/captures are the compact evidence linked here.

Existing abstractions inspected: AppBar element and Scaffold/envelope, intrinsic
service/cache, FFI codec/capability query, themed native AppBar/button factories,
TextStyleResolver/spans and native inset handling. No new abstraction: extend the
existing measurement owners. Dart owns constraints and placement; Natively maps
and validates requests; MDC owns intrinsic design dimensions and collapsing
geometry. Existing ownership was sufficient; Dart-selected defaults violated it.

Flutter API verified: pinned Flutter 3.47.2 full AppBar inventory reused; no public
parameter admitted. Native title sizes/fitting are intentional extensions, not
SliverAppBar equivalence. Standard explicit toolbarHeight remains supported;
leadingWidth and expanded toolbarHeight remain unsupported.
