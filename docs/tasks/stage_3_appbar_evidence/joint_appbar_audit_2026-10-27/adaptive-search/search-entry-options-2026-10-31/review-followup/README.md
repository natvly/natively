# Search-entry review follow-up — 31 October 2026

**Proposal and independent native evidence only.** No production implementation,
public API, capability or v18 extension was added. Existing automatic/appBar,
query/results, ABI 8 publication, cleanup, navigation and native limitations are
unchanged. This supersedes the parent report’s entry recommendations; its failed
runs remain retained. Phase 15 remains open.

[Revised ADR-0044](../../../../../../adr/0044-adaptive-native-appbar-search.md#proposed-additive-search-entry-choice--2026-10-31)
contains the complete sixteen-row matrix, exact API examples, compatibility,
association proofs and approval boundary. [Reproduction](REPRODUCE.md),
[artifact hashes](manifest.json), [motion provenance](motion-provenance.json).

## 1. Inline iPhone field: a supported public candidate works

A titleless search-first bar with a **separate UISearchBar in
navigationItem.titleView** fitted alongside Home and New on iOS 26.4 and 27.0,
without explicit field widths, forced bar geometry, font shrinking or custom
transitions. Tapping the entry asks UIKit to present the retained UISearchController;
its delegate returns false so the idle entry is not another active editor. The
controller’s actual native search bar owns editing; results use its native results
controller. Entry text mirrors the query after native updates.

Actual taps typed `report`, filtered to Annual report, selected it, completed
dismissal, activated Home and New, then reopened the same entry. The active editor
adapted to the bottom of the iPhone for this direct presentation. **An inline idle
field does not promise inline active editing.** The native root/controller were
retained by the fixture; no Natively association or disposal integration was tested.

The earlier candidate putting the controller’s **own** searchBar in titleView did
not complete usable editing on either runtime, including explicit delegate
presentation. The retained logs distinguish that failure from the separate entry
which succeeded. This does not prove every possible UIKit configuration fails.

| Settled titleless geometry (points) | iOS 26.4 | iOS 27.0 |
|---|---|---|
| Navigation bar | (0,62,440,64) | (0,62,440,64) |
| Home | (24,71,36,36) | (24,66,36,36) |
| Native entry | (72,72,273,44) | (72,72,273,44) |
| New | (357,71,59,36) | (357,66,59,36) |

Horizontal bounds do not overlap; Home/New and entry were actually tapped. These
are fixture observations, not proposed dimensions. Wider/narrower, RTL, expanded
and accessibility-size fitting remain implementation acceptance cases.

The primary title region cannot simultaneously be an ordinary title owner and
this search entry. The proposal admits explicit **appBar+field only without
requested title/subtitle** on UIKit and recommends automatic+field for a separate
row with headings. It never silently removes content. This compatibility decision
requires approval. It does not impose a new exclusion on Android or other entries.
Managed UIKit search-item ordering is deliberately deferred; an ordinary leading
button calling open is not the managed item.

## 2. Matched native comparisons

Each image has Android above UIKit, with columns **idle / editing and populated
results with visible keyboard / completed dismissal**. Both use the same six
basic document names, query `report`, and selection-driven dismissal. UIKit also
shows document descriptions; those belong to application content. Icon/custom
fixtures request Documents / Personal workspace on both platforms; both field
fixtures intentionally request no heading. Android custom trigger is now in
leading, matching UIKit. Native layout and active placement legitimately differ.

| Entry comparison | Light | Dark | Motion |
|---|---|---|---|
| Actions icon | [capture](visuals/icon-light.jpg) | [capture](visuals/icon-dark.jpg) | [light](visuals/motion-icon-light.mp4) / [dark](visuals/motion-icon-dark.mp4) |
| Custom leading trigger | [capture](visuals/custom-light.jpg) | [capture](visuals/custom-dark.jpg) | [light](visuals/motion-custom-light.mp4) / [dark](visuals/motion-custom-dark.mp4) |
| Titleless persistent separate row | [capture](visuals/row-light.jpg) | [capture](visuals/row-dark.jpg) | [light](visuals/motion-row-light.mp4) / [dark](visuals/motion-row-dark.mp4) |
| Titleless inline primary field | [capture](visuals/field-light.jpg) | [capture](visuals/field-dark.jpg) | [light](visuals/motion-field-light.mp4) / [dark](visuals/motion-field-dark.mp4) |

The inline comparisons show Android’s connected SearchView expansion and UIKit’s
direct native presentation, not identical motion. The separate-row comparison
uses a separate row on **both** platforms. Movies preserve 1x independent input
timing; the shorter Android panel holds its final frame. They are not synchronized
latency/performance measurements. The Fold canvas is cropped to its centered cover
display (1080×2424 at x=498 in a 2076×2424 recording), then scaled for packaging.
No control geometry is changed. Opening/closing frame samples were inspected.
Some short Android samples include the fixture Activity launch/teardown between
modes, and UIKit samples can include the initial draw. Those frames are fixture
handoffs, not claimed search transitions; the named settled captures are the
state comparison. These clips do not establish uninterrupted Natively motion.

MDC assembly uses Theme.Material3Expressive.DayNight.NoActionBar plus
ThemeOverlay.Material3Expressive.AppBarWithSearch, its resolved SearchBar style,
and contained SearchView. Native resource sizing and motion are preserved.
Android’s 1080×156 toolbar and 761×137 field observations are physical pixels at
390 dpi, not Dart defaults. Standalone SearchView Back remains an integration
requirement; result-driven native dismissal here is not Back acceptance.

## 3. Fresh execution and explained failures

| Check | Fresh result | What it establishes |
|---|---|---|
| Android API 37 Fold cover, light and dark, four modes each | Final instrumentation passes: 12.046 s / 11.776 s | Pointer entry activation, visible IME, report query, native key-event submission count 1, result activation count 1, HIDDEN completion |
| iOS 26.4 phone, all four modes light/dark | Finalized XCTest pass, 113.084 s | Actual editing/result/dismissal; inline leading/action input and reopening |
| iOS 27.0 phone, inline light/dark | Finalized XCTest pass, 40.731 s | Same input and native field fitting, with keyboard-capture limitation below |
| iOS 26.4 motion, light inline and other three modes | Finalized passes, 37.103 s / 38.606 s test-body durations | Recorded opening, editing and dismissal with visible software keyboard |
| iOS 26.4 motion, dark other three modes | Finalized pass, 39.015 s test-body duration | Fresh matched dark transitions, not a new lifecycle matrix |
| Controller’s own searchBar as titleView, explicit presentation | Failed on 26.4 / 27.0 | Native candidate did not reach usable keyboard/results; failure preserved |
| First separate-entry run | Editing/dismissal succeeded, later Home selector failed | Driver used symbol-derived label; native reference now explicitly labels Home; current run proves actual Home/New input |

UIKit driver optionally submits only when its Search key is hittable. These probes
**do not establish mandatory keyboard-submission acceptance** for new mappings.
Android submission is an injected native Enter action, not a finger tap on the IME
Search key. These are reference/mapping probes, not a repeat of complete search
acceptance.

On iOS 26.4 the actual keyboard frame (0,655,440,243) intersects the 440×956 screen
and is visible. On 27.0 its reported frame is (0,1000,440,245), outside that screen;
actual captures contain no keyboard. Input success/hierarchy presence does not
resolve that gap. [Retained iOS 27 comparison](visuals/inline-ios27-keyboard-gap.jpg).
Prior iPad screenshot/test-body evidence is reused; its result finalization hung
and remains unverified. No older-runtime execution was reopened. Status-icon
contrast in Android’s isolated light fixture is not system-bar acceptance.

## 4. Update restriction and durable direct ownership

The complete matrix distinguishes inline primary field, separate persistent row,
icon and no built-in entry independently from active editor/results placement.
Omitted entry remains adaptive and preserves every existing call. UIKit placement
preferences are native preferences; neither no-entry nor ordinary custom triggers
promise a top-only active editor. No existing placement behavior is changed.

**Hidden-only entry updates are withdrawn.** Controller isActive and public
onActiveChanged are completed, deduplicated activity, not an atomic configuration
barrier; opening can exist while false, and reversal can finish without public
true/false. A close call plus inactivity observation cannot reserve a hidden state.
Native rejection after Dart super.update could leave partial accepted configuration.
The minimum revised proposal is **construction-only entry per mounted owner**:
retained equal values work in all phases; unequal values reject before child
configuration/release flags, callback replacement or super.update, with native
whole-batch prevalidation as well. Deliberate teardown/remount is required for a
new entry. Existing placement/style/controller updates retain their accepted rules.
This is an explicit new compatibility decision for approval, not an implementation.

Current NativelyAppBarSearch owns the exact native controller/results controller,
route association and one-use ResultsRelease proof. Its current association checks
require navigationItem.searchController. The revised direct mapping extends that
**same binding** to exact live registry owner/AppBar/route/page/navigation item,
controller, results-root ID/actual view and association identity; inline additionally
requires its exact titleView. Presentation relationships add evidence while active;
nil presenter after dismissal never loses or establishes authority by itself.
Captured retired-child release proofs remain exact across reopening and cannot
remove fresh descendants. Retention, teardown, stale callbacks and page-removal
handoff retain existing rules. Entry changes cannot race with cleanup because the
new proposal rejects all retained unequal entry updates. Full details and negative
tests are in ADR-0044; no guard, publication admission or ABI 8 change is proposed.

Source anchors: [Dart activity/update owner](../../../../../../../packages/natively_widgets/lib/src/app_bar_search.dart),
[UIKit association/release/removal owner](../../../../../../../native/ios/Sources/NativelyIos/NativelyAppBarSearch.swift).
Relevant methods inspected: update, _activity, _resultsRequired; attach, owns,
releaseFor, ownsRelease, completion, ownsTransition and teardown. Source paths are
working-checkout references, not new implementation evidence.

## 5. Exact approval decisions and next implementation

1. AppBarSearchEntry adaptive/icon/field/none, all matrix mappings, titleless inline
   UIKit restriction and construction-only retained-entry contract.
2. Independent appBarSearchEntry capability 1 and candidate NATM/NATR v18 request
   suffix, version validation, cache identity and independent nested v14 button
   capability rules. These are not reserved or implemented.
3. Durable direct-presentation association extension through existing search,
   navigation handoff and exact retired-results release owners.

After approval, implement through existing projection, measurement/cache/transport,
factory/search and event owners. Characterize omitted calls, add matrix/preflight/
malformed/golden tests, then run full-Dart input/Back, native fitting, explicit style
and clearing, callbacks/identity, disposal/retention/rapid-reopen and owner-removal
acceptance. Native reference success is not a substitute for those integrations.
Resolve iOS 27 keyboard visibility and iPad finalization before claiming them
passed. No new public lifecycle signal, coordinator, renderer, queue or publication
rule is necessary in this proposal. No production code changed in this task.

Existing abstractions inspected: AppBarSearch/controller and query/results rebuild;
NativeControlElement and AppBar preflight; native search/factories/Back owner;
intrinsic measurement/cache/transport; exact UIKit association/removal/release;
retained presentation root and ABI 8 publication hold.
Reason a new abstraction is necessary: only the entry configuration enum separates
idle intent from placement; a separate ordinary UISearchBar is public native view
composition, not a new native renderer/view type.

Ownership analysis: Dart owns intent, explicit requests, results and structural
layout; Natively owns validated translation, binding, publication and current
callbacks; UIKit/MDC own internal appearance/fitting, editing, keyboard,
accessibility, presentation and transitions. Current managed-only association does
not establish direct ownership after dismissal; extending it is the scoped pending
approval. No synchronization machinery was added.

Flutter API verified: AppBarSearch and entry are intentional Natively extensions.
Flutter baseline: 3.47.2; existing complete pinned AppBar audit reused. Intentional
deviations: platform-native placement/motion, admitted styling and runtime mappings;
no new Flutter equivalence claim.

Primary sources: [MDC 1.14 search guide](https://github.com/material-components/material-components-android/blob/1.14.0/docs/components/Search.md),
[UIKit titleView](https://developer.apple.com/documentation/uikit/uinavigationitem/titleview),
[UISearchController searchBar](https://developer.apple.com/documentation/uikit/uisearchcontroller/searchbar),
[public presentation delegate](https://developer.apple.com/documentation/uikit/uisearchcontrollerdelegate/presentsearchcontroller(_:)).

Raw xcresults, full logs and recordings are **local only** under
/tmp/natively-search-entry-review-20261031; not included as repository artifacts.
Compact excerpts, independent source, stills and short encoded comparisons are
retained here. Existing owner recordings and failed evidence were preserved.
Protected hashes and settings restoration are recorded in verification.md.
