# Android integrated-search proposal refinement — 2026-10-30

> Historical proposal evidence. The owner subsequently approved this bounded
> option and its capability/v17 extension. See the [implemented experimental
> contract and fresh acceptance](../implementation/README.md). Statements below about pending
> approval or no production API describe this earlier investigation, not current
> support. Its native observations remain retained evidence.

Proposal evidence only. No production placement API, capability, codec or native
factory change was implemented. The current automatic search behavior remains the
default. This follow-up supersedes the parent report's initial titleless-only
recommendation, not its retained observations or iOS evidence.

## Recommendation and decision

Remove the blanket Android title/subtitle restriction. Narrow the proposed
exclusion to **subtitle-only medium/large `appBar` placement** in the tested
CollapsingToolbarLayout representation. The native API accepts other heading
combinations; wide compact bars and expanded flexible bars demonstrate coexistence.
Native constrained compact headings can nevertheless receive zero width.

The proposed opt-in explicitly forwards heading content/styles but makes no
persistent compact-heading visibility guarantee. Do not turn titles into hints,
add another heading row, shrink fonts or allocate widths in Natively. Use the
unchanged `automatic` arrangement when separate heading/search rows are required.
The specific subtitle-only flexible-bar exclusion is pending owner approval; the
probe does not prove a platform-wide inability to show a subtitle without a title.
No Android exclusion is proposed for iOS.

[ADR-0044's complete proposed contract](../../../../../../adr/0044-adaptive-native-appbar-search.md#accepted-amendment--explicit-app-bar-search-placement-2026-10-30)
specifies the default/opt-in examples, native mapping, updates/clearing, independent
capability and bounded fitting extension. Those remain unapproved proposals.

## Authoritative configuration

Pinned primary sources:

- [MDC 1.14.0 Search](https://github.com/material-components/material-components-android/blob/1.14.0/docs/components/Search.md): Expressive AppBarWithSearch overlay, direct Toolbar SearchBar, contained SearchView and native spring motion.
- [MDC 1.14.0 TopAppBar](https://github.com/material-components/material-components-android/blob/1.14.0/docs/components/TopAppBar.md): describes a search field instead of heading text and documents flexible AppBar/native inset configuration. This design description is not an API prohibition on Toolbar.title/subtitle.
- [Public CollapsingToolbarLayout source](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/appbar/CollapsingToolbarLayout.java), onMeasure: expanded text-height recalculation is conditional on a nonempty title. This is evidence of a fitting boundary, not proof of the exact cause of every subtitle-only rendering result.

The independent reference constructs native components directly, without calling
Natively's mounted-control or measurement factories:

| Part | Exact configuration |
| --- | --- |
| Theme | `Theme.Material3Expressive.Light.NoActionBar` / `.Dark.NoActionBar`, equivalent branches of the intended DayNight theme |
| Assembly overlay | `ThemeOverlay.Material3Expressive.AppBarWithSearch` |
| AppBar | Native `AppBarLayout` with overlay-selected `Widget.Material3Expressive.AppBarLayout.AppBarWithSearch`; native system-inset treatment |
| Compact row | `MaterialToolbar`, overlay-selected `Widget.Material3Expressive.Toolbar.AppBarWithSearch` |
| Entry | Direct child `SearchBar`, selected `Widget.Material3Expressive.SearchBar.CenteredText.AppBarWithSearch`; MATCH_PARENT/WRAP_CONTENT with style-derived gravity/start/end margins |
| Native controls | Toolbar navigation item and `SHOW_AS_ACTION_IF_ROOM` action outside SearchBar |
| Expanded title | Native medium/large CollapsingToolbarLayout style, pinned Toolbar; native resource heights and scroll/exitUntilCollapsed flags |
| Active surface | `Widget.Material3Expressive.SearchView.AppBarWithSearch`, `setupWithSearchBar`, contained in the same CoordinatorLayout |
| Motion | Component-owned SearchView transitions and native sibling-control behavior; no replaced animation or copied motion tokens |

The small local theme used by the reproduction is exactly:

```xml
<style name="NativelyAppBarSearchTheme"
    parent="ThemeOverlay.Material3Expressive.AppBarWithSearch">
    <item name="materialSearchViewStyle">@style/Widget.Material3Expressive.SearchView.AppBarWithSearch</item>
</style>
```

External 360/840 dp viewport constraints are test inputs, not component sizes or a
proposed production breakpoint. Native resource/style dimensions are not copied
into Dart. The activity has a real native window and scrolling-view behavior.
This is a proposal/reference probe, not final Scaffold inset or static-fitting
acceptance. System-bar contrast is outside this bounded comparison.

## Fresh execution and independent observations

Target: GPU/Metal-backed Pixel 9 Pro Fold Android emulator, API 37.2, arm64,
MDC **1.14.0**, native debug instrumentation. No physical device was operated.
A persistent emulator unfold command provided enough physical display area for
the 840 dp cases. The original folded state was restored afterward.

Three passing executions of one parameterized test:

1. 14 cases: 360/840 × no/title/subtitle/both standard, both flexible variants at
   both widths with combined heading, narrow dark titleless and wide dark RTL
   large at font scale 1.3. 48.703 seconds.
2. Five targeted flexible/collapse cases with stricter input geometry checks.
   15.741 seconds. Offset endpoint alone did not establish finished native title
   fade; some captures were still in transition.
3. Five boundary cases: narrow title-only/subtitle-only medium/large and wide
   dark RTL large at scale 1.3. 17.445 seconds. Collapsed capture also required
   the public content scrim's alpha to reach 255. These replace the earlier
   transition captures wherever a settled endpoint is claimed.

These are overlapping cases, not 24 distinct configurations. Input checks require
window focus and an on-display, globally visible target before touchscreen input.
Each case taps the actual entry, observes SHOWN, activates its results button once,
requests native hiding and observes HIDDEN, then taps navigation/action separately
and checks distinct counts. Flexible cases also tap both controls after collapse
(count two each). Collapse is requested through public native AppBar expansion
APIs, not a measured finger-fling test. No fresh query-typing, keyboard submission,
retention or full-Dart publication claim follows from these reference-only checks.

Selected actual bounds, dp, from retained native logs (not expected constants):

| Allocated viewport / state | Toolbar width × height | SearchBar width × height | Native compact heading widths |
| --- | --- | --- | --- |
| 360, standard | 351.59 × 64.00 | 214.97 × 56.21 | title 0; subtitle 0 |
| 840, standard | 831.59 × 64.00 | 347.49 × 56.21 | title 113.23; subtitle 116.51 |
| 360, medium title-only expanded | native CTL height 172.31 | 214.97 × 56.21 | Expanded title drawn by CTL, not the zero-width compact TextView |
| 360, large title-only expanded | native CTL height 181.74 | 214.97 × 56.21 | Expanded title visible; after settled collapse compact heading is absent |

Bounds include fractional dp conversion and native style margins. They are fixture
observations, not promised production dimensions. Inspect expanded drawing, not
only Toolbar TextViews: CTL draws its own heading. Subtitle-only expanded captures
show no subtitle in both narrow variants. With a real title, title plus subtitle
appear in the expanded area. Wide compact combined content is visible. Dark RTL
scale 1.3 retains the native entry/heading arrangement and input paths; this is not
an exhaustive text-scale or accessibility acceptance claim.

![Independent standard native references: 360 and 840 dp, no/title/subtitle/both](compact-coexistence.jpg)

![Independent expanded/collapsed native references and subtitle-only limitation](expanded-collapsed.jpg)

The first two rows use matching title-only boundary-run frames with settled
collapse; the third shows expanded combined headings. The earlier large
combined-heading offset-endpoint capture still had expanded text during its fade
and is not presented as settled.

![Wide native dark RTL scale 1.3: expanded, settled collapsed, active and closed](dark-rtl-input.jpg)

Images are annotated crops of raw screenshots, resized for comparison. Different
viewport crops use different display scale; use the recorded bounds for geometry.
The active surface's result is a fixture button, not a claim about application
results design. Full frames, failed runs and raw logs are local artifacts outside
Git at `/tmp/natively-search-placement-followup-20261030` (not permanent external
URLs). Retained [source](IntegratedSearchFollowupTest.kt.txt),
[run excerpts](run-excerpts.txt), [geometry excerpts](geometry-excerpts.txt) and
[manifest](manifest.json) are the compact reproducible package.

## Failed driver setups retained and explained

Three collapse setup attempts failed before the final input safeguards. A shell
fold-state override expired; the 840 dp subtree extended outside the actual folded
display. Injecting a requested coordinate was therefore not evidence of delivered
input. Another attempt lacked a committed/focused window. These runs remain in the
local artifact set and concise failure excerpts; they are not product failures or
passing acceptance. Persistent `adb emu unfold`, actual display/visible-rectangle
validation, window focus and native state/frame conditions correct the setup.
No arbitrary delay/retry was added. Successful reruns alone are not the explanation;
the off-display/focus conditions are the concrete driver faults.

## Implementation inventory after approval

Current production behavior is unchanged. The primary Toolbar is built under the
ordinary Expressive context; `setSearchBar` installs a second, themed toolbar row.
The detached factory creates a themed SearchBar but uses that same two-row path.
For explicit integrated intent, merely reparenting the entry is insufficient:
configure the primary assembly consistently with the documented overlay and native
layout attributes, in both mounted and detached paths. Retain current search,
editor, toolbar/results identities and accepted theme-reconstruction exception.

Affected existing owners, not new services:

- `NativelyAppBar.kt` construction/association, `NativelyMeasurementHost.kt` native
  intrinsic assembly and existing metric/cache request owners.
- `NativelyAppBarSearch.kt` / `.swift` attachment/configuration and existing
  property/capability validation; no change to editing/results lifetimes.
- `AppBarSearch` immutable preference, generic properties, existing Dev/FFI paths
  and bounded AppBar measurement record. Proposed independent placement capability
  1 and NATM/NATR v17 remain for approval, not reserved/implemented bytes.

Static medium/large production fitting for integrated placement, retained placement
changes, explicit styling/clearing and actual opt-in Dart-to-native acceptance
remain implementation work after approval. The reference proves native composition,
not those unimplemented paths. Older-runtime execution remains owner-deferred;
Live Dev is excluded. Existing iOS placement captures/probes in the parent report
are reused, without a new UIKit investigation or Android restriction on iOS.

The focused acceptance plan is in ADR-0044: default/opt-in/clearing and capability
failure; retained identity/callbacks and active updates; matching native fitting
and once-only insets; title combinations, IF_ROOM/leading and overflow; native
motion, input/results access; explicit styles/clearing, theme/RTL/larger text.
No ABI 8 or publication/lifetime expansion is proposed.

## Ownership, API and preservation

Existing abstractions inspected:
- Search configuration/controller/results builder and native attachment owners.
- AppBar assembly, intrinsic measurement/cache, retained control hosting and native
  collapsed/expanded title ownership.
- Generic property/capability transport, approved publication and navigation handoff.
Reason a new abstraction is necessary: only an immutable placement configuration
value is missing; no new renderer, scheduler, coordinator or width allocator.

Ownership analysis:
- Dart owns application intent, explicit requests, results and structural constraints.
- Natively owns translation, intrinsic requests/cache and validated publication.
- MDC/UIKit own component defaults/fitting, internal editing, presentation and motion.
Platform requirement being satisfied: native app-bar entry without replacing the
existing default or taking over native title fitting.
Why existing ownership is insufficient: ownership is sufficient; existing
configuration cannot distinguish the two requested arrangements.

Flutter API verified: existing pinned AppBar/search audit reused; the proposed
placement enum is a Natively extension, not a Flutter SearchDelegate equivalent.
Flutter baseline: 3.47.2 / Dart 3.13.2.
Intentional deviations: native adaptive presentation and explicit opt-in visibility
contract; no identical active layout or Flutter navigation/rendering claim.

Only proposal/report/evidence files changed in the repository. No framework source,
Counter example, Xcode project, staging, commit or push. Protected hashes and exact
temporary registration restoration are recorded in the manifest. Phase 15 remains
open. Proposal refinement is complete; production implementation awaits approval.
