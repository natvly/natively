# Approved static AppBar fitting — executed 2026-10-27

Implemented working source based on `7f87e52`, branch
`phase/15-android-page-transition`; no new commit. This supplements the
[foundation report](README.md), not a claim of complete Phase 15 acceptance.

## Contract and implementation

The owner approved ADR-0042's scoped extension on 2026-10-27. Android independently
advertises static-AppBar capability **1**, selecting NATM/NATR **v12 kind 3**.
Button measurement remains **v5 / mapping 3**; capability absence or unknown
versions do not enable v12 or upgrade button negotiation. iOS is unchanged.
[Exact framing and validation](../../../FFI_ABI.md#static-appbar-intrinsic-measurement-v12)
include independent golden bytes, strict nested bounds and failed-batch handling.

Existing IntrinsicMeasurementService, CachedIntrinsicMeasurementService,
FfiMeasurementService, transport and synchronous exchange own this extension.
Native fitting reuses detached themed AppBar/button factories, with exact width
and unconstrained height. It attaches nothing, dispatches no events or insets,
and does not touch mounted controls. Cache hits make no native crossing; misses
complete synchronously under ADR-0012. No scheduling or resumption mechanism.

Public leadingWidth stays rejected. Native internal leading allocation is not
public parameter support. The shared hosted sizing resolver applies existing
state/style precedence, effective minimum/maximum, then clamps fixedSize and
tightens each finite fixed axis into the existing nested v5 min/max fields.
Native preferred fitting remains input to Toolbar allocation, not guaranteed
final width. The live fixture independently expects requested fixed width 120 dp
clamped to maximum 90 dp, within 70..90 dp bounds, and observes that allocation.

Dart selects structural width, consumes content-only height, honors extra parent
minimum height and rejects inadequate maximum height before publication. Insets
are excluded from measurement and counted once by existing Scaffold/safe-area
owners. Standard AppBars and collapsing envelopes keep their existing paths.

## Fresh checks

[Retained terminal excerpts](static-fitting.excerpt.log). Full logs and xcresults
are local `/tmp/natively-static-*` artifacts, not included in Git or durable links.

| Check | Result |
| --- | --- |
| natively_layout | 296 passed |
| natively_ffi | 113 passed |
| natively | 111 passed |
| natively_widgets | 1,023 passed |
| Subsequent extra-minimum-height regression, AppBar file selection | 12 passed; full widgets suite not rerun after this additional test |
| Root test/tool | 34 passed |
| Android host unit suite | 242 tests, 11 XML reports, zero failures/errors/skips |
| Subsequent explicit typography native selection | 5 passed |
| Changed-package analysis | No errors/warnings; six existing compatibility-alias deprecation infos |
| Static real-input fixture | 1 passed |
| Collapsing acceptance, separately built matching fixture | 5 passed |
| Generated-project static real-input fixture | 1 passed; repeated mounted checks in platform night and light also passed |
| iOS 27.0 increased-contrast/large-text toolbar input | 1 passed, 27.875 s |
| iOS 26.4 increased-contrast/large-text toolbar input | 1 passed, 27.111 s |

The Android unit suite contains 36 independent native comparisons: medium/large
at 260/600 dp, scale 1/2, LTR/RTL, plain and mixed constrained controls (32), plus
30-point bold/italic typography (4). Expected height comes from separately built
public MDC components, not Natively's fitter. Strict malformed second/nested
records and stale context leave the response unpublished. Dart tests cover
neutral injected metrics, parent bounds/body allocation, capability isolation,
wire version/bounds, result validation, complete keys, synchronous misses,
deduplication and whole-batch no-cache-on-failure.

The static integration test uses actual Dart layout and JNI fitting. It checks
native height against independent MDC, body top against bar bottom, retained bar
and control identities, clamped leading dimensions, title/size/width/theme/RTL
updates and clearing. Real DOWN/UP input yields distinct callback counts 1/1,
updated action 1/11, then cleared current action 1/12. Reproduction fixture:
[static_app_bar_acceptance.dart](../../../../examples/counter/lib/static_app_bar_acceptance.dart);
[real-input test](../../../../examples/counter/android/app/src/androidTest/kotlin/com/natively/android/StaticAppBarAcceptanceTest.kt).
Build with the pinned Flutter Zero runtime, then run the named Android test with
`ANDROID_SERIAL=emulator-5554`; other acceptance tests require their own fixture.

Initial test attempts exposed a fixture lookup error and an expected-width
rounding error (dp-to-pixel ceiling); both were corrected using independent
geometry. No unresolved static test failure is omitted. The generated-project
raw build initially omitted managed assets; using the existing CLI build path
resolved packaging. Generated project is local/ignored under
`tmp/expressive-foundation/static_verified`, not included here.

The five collapsing checks retain the independently justified finite-fling
expectation correction in [fling evidence](fling-followup.md). Rapid flicks and
large-title RTL reached their assertions. No production scrolling was changed
for that test. Static passing results are not substituted for collapsing results.

Debug and FFI use the same bootstrap measurement/cache/transport owners here;
there is no separately implemented dev measurement protocol to compare. This is
shared semantics by construction plus live debug JNI coverage, not an assertion
that an independent dev codec was tested.

## Environment and visual observations

MDC **1.14.0**, `Theme.Material3Expressive.DayNight.NoActionBar`, Java 17, pinned
Flutter Zero runtime ending `f98b486b54eb4fa6237be0c29842fd0ef5c76412`.
Android: Pixel_9_Pro_Fold `emulator-5554`, API 37, density 2.4375, **debug**.
These are functional and geometry checks, not release performance measurements.

[Medium/light capture](static-medium-light.png) shows the title, separate leading
and action, and body below the fitted bar. [Large/RTL/dark capture](static-large-rtl-dark.png)
shows adaptive title/background and RTL placement. It also exposes dark purple
control text with weak contrast. The [follow-up](dark-mode-contrast.md) independently
diagnoses the fixture's forced light local Theme, corrects the separate fixture and
records fresh system-palette comparisons and contrast ratios. This historical
capture is retained, not presented as current default-palette acceptance. Narrow long titles use native ellipsis;
no claim of all-title ink containment or custom overflow was added. Native
Toolbar still owns IF_ROOM placement and overflow.

The iOS checks use the existing mixed-toolbar fixture on 27.0
(`394B2939-328F-412D-9199-74C45E9164E6`) and 26.4
(`21D1D23A-4F67-45D6-8002-4522F9BC3403`), with **Increase Contrast enabled** and
**accessibility-extra-large** content size. Mounted default → explicit override
→ clear, RTL, custom/system transition and current callbacks pass. Retained
[27.0 capture](ios27-contrast-large-text.png) and
[26.4 capture](ios264-contrast-large-text.png) show actual toolbar output.
Settings were restored (contrast disabled; prior 27.0 medium and 26.4 extra-small
content sizes). These checks cover particular toolbar settings, not a complete
accessibility audit or full native iOS suite.

## Remaining acceptance and decisions

- Static fitting blocker is corrected. Phase 15 and full migration acceptance
  remain open: beyond the bounded [palette follow-up](dark-mode-contrast.md), broader accessibility/text scales,
  lower API runtime, folded posture, cutouts and three-button navigation are not
  all established by this slice.
- iOS Reduce Transparency/Motion, older iOS 16–25 fallback runtime checks and
  generated-project runtime acceptance remain unverified. Existing CLI source
  checks do not replace generated-iOS launch evidence. No iOS production change.
- Generic public Button remains a separate owner policy decision; no new
  Expressive appearance or public removal was invented for it.
- No physical-device operations, broad performance claim or Phase completion.

## Ownership and abstraction report

Existing abstractions inspected: AppBar element/Scaffold slot; shared hosted
button constraints/configuration/projection; intrinsic measurement service and
session cache; FFI transport/codec/capability negotiation; themed native
AppBar/button factories, fitting and event routing; generated-project integration.

Reason a new abstraction is necessary: a typed AppBar request extends those
existing owners because text or button measurement cannot describe native AppBar
minimums/title margins/toolbar content. No new renderer, scheduler, state machine,
structural layout owner or publication gate was needed.

Ownership analysis:
- Dart owns: immutable configuration, constraints, structural size/body placement
  and semantic identity.
- Natively owns: faithful metric translation, caching, framing/validation and
  explicit rejection of unsupported/insufficient inputs.
- Native platform owns: intrinsic component information, internal placement,
  shapes/animations, overflow, focus and interaction.
- Platform requirement being satisfied: native Expressive title metrics can
  exceed resource minimums and must inform the Dart static slot.
- Why existing ownership was insufficient: ownership itself was sufficient;
  the old static resource-height assumption lacked complete intrinsic input.

Flutter API verified: reused complete AppBar/Scaffold/button inventories against
Flutter **3.47.2**, revision `d3b14c876900e553bc736ca19295fc09e3853e8e`.
Intentional deviations: experimental Natively title-size extension, documented
static-versus-envelope behavior, public leadingWidth rejection and approved
Android native-shape policy. No new public support or complete Flutter-equivalence
claim.

## Preservation

The owner example was not edited by this work. Its final SHA-1 is
`8c82f2734057beb6107c3e567f5146f1ac01f8c9`; the earlier session note contains a
different example digest, so byte-for-byte baseline equality is not asserted.
The current owner file was left intact. Xcode project SHA-1
`0c63324e31583c0b2e7dfd46d486633a47acbb59` matches the recorded baseline. No physical
operations, staging, commits or pushes. Retained acceptance fixtures are separate
from the owner example; disposable instrumentation is not present in production.
Only small captures and excerpts are retained. No raw recordings/build products
are included. No XCTestDevices clones were created by these nonparallel flows.


## Follow-up — native defaults, 27 October 2026

[Native default-sizing checkpoint](native-default-sizing.md) supersedes earlier
standard Dart-selected height and the capability-1-only description. Capability 2
adds standard and pinned-row intrinsic information without changing v12 framing;
capability 1 retains static medium/large. Independent sizing and fresh Android live
checks pass within the recorded scope.

[Button typography diagnosis](button-native-typography.md) confirms a separate
migration blocker: native-default weight is overwritten with 400. Root/run size and
style absence is also lost. The [ADR-0037 versioned correction](../../../adr/0037-button-content-projection-and-native-fitting.md#proposed-amendment--native-default-android-button-typography-2026-10-27)
is Proposed pending owner ABI review, not implemented or deferred to another phase.
Passing sizing/palette evidence does not imply typography default acceptance.
