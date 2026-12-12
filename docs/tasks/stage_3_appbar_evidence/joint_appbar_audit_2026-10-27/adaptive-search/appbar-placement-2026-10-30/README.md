# Native AppBar search mapping — 30 October 2026

> **Superseded in part (2026-11-01):** results here for the iOS appBar+field
> title-view entry describe a mapping that has since been retired; iOS now maps
> that combination to the separate-row field. See the ADR-0044 amendment
> "Retire the iOS inline search field". Other results are unaffected.


> Historical proposal evidence. The owner subsequently approved this bounded
> option and its capability/v17 extension. See the [implemented experimental
> contract and fresh acceptance](implementation/README.md). Statements below about pending
> approval or no production API describe this earlier investigation, not current
> support. Its native observations remain retained evidence.

## Outcome and scope

**Existing behavior remains the default. No production placement change or new
public API is implemented by this review.** The owner's clarification supersedes
the brief default-changing candidate. That candidate and its test were withdrawn;
the native owner is byte-identical to its pre-review source. Its input/visual
results are retained as evidence for an explicit option, not as justification to
change existing calls.

There is no existing placement configuration. The [ADR-0044 proposal](../../../../../adr/0044-adaptive-native-appbar-search.md#accepted-amendment--explicit-app-bar-search-placement-2026-10-30)
adds `AppBarSearchPlacement.automatic` (default) and `.appBar`. iOS can request
integrated navigation-bar placement through public configuration. Android's
single-toolbar alternative works. The [documented-container follow-up](android-integrated-followup/README.md)
supersedes the initial titleless-only recommendation: wide compact heading
coexistence and expanded headings work; narrow compact labels can have zero width.
The revised proposal narrows the exclusion to subtitle-only medium/large bars,
whose expanded subtitle was not displayed in the tested native representation.
It neither silently removes content nor claims arbitrary coexistence. The public option and fitting/capability extension remain
pending approval.

Android does **not** require Compose for the admitted Expressive search mapping.
The pinned **MDC 1.14.0** documentation explicitly supplies Views Expressive search
styles, an AppBar-with-search overlay, contained expansion and native spring
motion. The current Natively theme selects the overlay **and** contained
SearchView style. A theme name alone would not establish this result.

No Android production change was justified by the matched evidence. Its retained
original title/subtitle/leading/actions row plus measured native search row is an
intentional coexistence mapping, rather than the only native arrangement.
A focused independent single-toolbar alternative is recorded below. No title,
subtitle or existing control was discarded to match the titleless demonstration.

The lifecycle, default disposal, optional retention, query builder, native cleanup,
ABI 8 publication and removal-only navigation handoff remain unchanged. This is
bounded mapping acceptance, not complete adaptive-search or Phase 15 acceptance.
Older-runtime execution is **owner-deferred**; Live Dev is **excluded from this
task**. Their historical prerequisite records are preserved, not rerun or claimed
as passes.

## Public references and observed context

- [Material search overview](https://m3.material.io/components/search/overview).
  Its implementation table is not sufficient to decide the pinned Views library's
  actual features.
- [MDC 1.14.0 Search implementation guide](https://github.com/material-components/material-components-android/blob/1.14.0/docs/components/Search.md),
  “M3 Expressive updates/styles”: centered/adaptive SearchBar,
  `ThemeOverlay.Material3Expressive.AppBarWithSearch`, explicit
  `Widget.Material3Expressive.SearchView.AppBarWithSearch`, and Expressive-theme
  spring motion. The same guide documents SearchBar as a MaterialToolbar child
  with native navigation/menu siblings. Ordinary M3 supports the contained visual
  style with a different transition; this review does not label that Expressive.
- [Pinned public styles](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/search/res/values/styles.xml).
- Apple [preferredSearchBarPlacement](https://developer.apple.com/documentation/uikit/uinavigationitem/preferredsearchbarplacement)
  and [searchBarPlacementAllowsToolbarIntegration](https://developer.apple.com/documentation/uikit/uinavigationitem/searchbarplacementallowstoolbarintegration).
  Integrated placement is preferred, not a promise of fixed field dimensions.
  iOS 26 also provides centered/button preferences with context-dependent behavior;
  stacked placement is available on older supported runtimes. None warrants a
  custom titleView, custom glass, offset replay or geometry owner.
- [DartNative demonstration](https://dartnative.com) and the owner's local
  `Screen Recording 2026-10-30 at 17.23.31.mov` were inspected as observable
  references. The recording shows a top search entry and an Android single-row
  search arrangement; its titleless contexts do not establish a policy for a
  separately requested Documents title/subtitle. No inference about its internals.

## Existing API and application composition

The following existing API remains unchanged. A new option is only proposed in
ADR-0044; neither that API nor its proposed wire extension is implemented:

```dart
AppBar(
  title: const Text('Documents'),
  search: AppBarSearch(
    controller: searchController,
    hintText: 'Search documents',
    retainResultsOnClose: true, // optional; default false
    resultsBuilder: (context, query) => DocumentResults(query: query),
    onSubmitted: submitSearch,
  ),
)

class DocumentResults extends StatelessWidget {
  const DocumentResults({super.key, required this.query});

  final String query;

  @override
  Widget build(BuildContext context) {
    return SafeArea(child: Text('Results for $query'));
  }
}
```

Exactly one of `results` and `resultsBuilder` is required. This small composition
example is not an asynchronous data-loading implementation. The existing
acceptance examples retain stale-response/disposal handling. Builder invocation
supplies widget configuration; it does not require the page to rebuild, create a
new results lifetime or start a request on every build. Compatible result widgets
retain State through query changes.

| Contract | Android | iOS |
| --- | --- | --- |
| Existing default idle entry | Expressive SearchBar in native measured AppBar search row | Automatic navigation-item placement, retaining UIKit's native toolbar-integration default; realized iPhone/iPad placement is adaptive. |
| Active surface | Native contained SearchView in the route presentation region | UISearchController with existing defining presentation context and results controller; native adaptive iPhone/iPad layout |
| Title/subtitle/actions | Original title/subtitle row and native leading/actions/IF_ROOM overflow remain; active SearchView owns modal interaction | Same navigation item, native large-title collapse/visibility and native actions/overflow; no cloned controls |
| Static/collapsing | Existing detached fitting includes measured search row; collapsing row remains natively pinned | UIKit owns navigation geometry, collapse and presentation; no Dart search-row height |
| Results | Application results in measured retained presentation root inside SearchView | Same root role inside search results controller; accessible application descendants, not hidden originating-page content |
| Keyboard/back | Native IME and SearchView back; keyboard dismissal need not close search | Native search keyboard/dismissal; native collapse/offset behavior preserved |
| Explicit style | Existing partial query TextStyle through native editor configuration; omitted fields use native defaults | Same admitted partial query style; native attributes/tint/font restoration, no replacement glass palette |
| Clearing | Existing configuration owner restores native current defaults, including theme-reconstruction policy | Existing editor configuration owner restores defaults |

Public style inputs remain `hintText` and `queryTextStyle` (supported color,
family, size, weight and style). This does not admit an unrestricted TextField,
custom search surface color, placement enum or AppBar-actions-to-search-menu API.
Existing AppBar/button explicit styling remains effective through its owners.

Default results dispose only after confirmed native dismissal. Retention keeps
State hidden and suspends framework query delivery, not application streams or
requests. Neither policy changes native dismissal or clears application-owned
data/controllers. `isActive`/`onActiveChanged` retain completed activity semantics;
keyboard visibility is independent.

## Fresh proposal evidence, not a retained implementation

Retained inventory for this review: ADR proposal, supported-surface clarification,
this report, reproducible native fixtures, compact captures and excerpts. There
are no retained production placement edits or new native test expectations.

A candidate changed iOS attachments to integrated placement and disabled bottom
integration. Its temporary regression failed before the candidate (**one test,
two assertions**) and **10 focused search tests passed on each of iOS 26.4 and
27.0** afterward. These are candidate results, not evidence that the preserved
automatic default is defective under the clarified contract. The removed test is
retained as [candidate source](CandidatePlacementRegression.swift.txt); a future
opt-in regression must distinguish default, explicit option and clearing.

Scene-backed independent UIKit reference versus Natively native search owner:

| Runtime / debug fixture | Fresh result |
| --- | --- |
| iPhone 17 Pro Max, iOS 26.4 (23E244) | Six configurations: automatic/stacked native light comparison; integrated native/owner light/dark. One UI test, zero failures, 138.178 s. Candidate owner placement was explicitly selected in this initial probe; it does not test the preserved default or an implemented public option. |
| iPhone 18 Pro Max, iOS 27.0 (24A434) | Four integrated native/owner light/dark configurations. One UI test, zero failures, 89.359 s; owner uses the then-candidate integrated attachment, subsequently withdrawn. |
| iPad Pro 13-inch M5, iOS 27.0 (24A434) | Four integrated native/owner light/dark configurations. One UI test, zero failures, 93.833 s; owner uses the then-candidate integrated attachment, subsequently withdrawn. |

Each configuration requires native entry activation, editing `report`, the actual
keyboard Search action, observable `Submission 1: report`, disabled result state,
one Annual activation, completed close and usable reopen. There is no optional
submission skip. These probes use native result controls, **not Dart**; they do
not replace the reused application/publication/lifecycle evidence.

Inspected [iPhone 26.4](ios26-contact.jpg), [iPhone 27.0](ios27-contact.jpg),
[iPad 27.0](ipad27-contact.jpg) side-by-side contacts: columns native light,
owner light, native dark, owner dark; rows idle, editing, results and closed.
The iPhone with Menu/Add adapts to a magnifier entry and an active top field;
iPad retains an inline field in the tested context. Results remain reachable;
completed close leaves no stranded results, and reopening works. The differences
are native adaptation, not a promise that every context uses a full idle field.

Inspected [opening](ios27-opening.jpg) and [closing](ios27-closing.jpg) samples,
row order native light, owner light, native dark, owner dark. Samples show native
bar/field morphing and results fading, without a retained stranded overlay. They
are approximately action-aligned observations, **not timing or frame-equivalence
measurements**. The raw movies are local-only, listed in the manifest. A repeat four-configuration
iOS 26.4 candidate run also passed (97.162 s); it adds no new acceptance claim
beyond the initial candidate comparison. No new default/opt-in/clearing API was exercised.

The new editing screenshots do not paint a full software keyboard, even though
XCTest finds and activates its Search key. They establish delivered submission,
not independent visual keyboard-inset acceptance. Reused real-keyboard Dart and
native-theme flows supply the earlier evidence; no new keyboard geometry claim.

## Initial Android single-toolbar alternative — superseded recommendation

Preserved as historical probe evidence. Use the [follow-up](android-integrated-followup/README.md)
for the documented container, IF_ROOM actions, broader content cases and current recommendation.

Independent MDC 1.14.0 native comparison: API 37.2, sdk_gphone16k Fold,
Debug, host GPU/Metal. The final fixture constrains the native content region to
360 dp (877 pixels at the emulator density), rather than changing native component
sizes. It uses public native themes, SearchBar child configuration, native system
insets, contained SearchView and injected touchscreen entry activation. Four cases:
light/dark, with/without Documents title and Personal workspace subtitle. Each
requires SHOWN, HIDDEN and no leading/action callback from the search-entry tap.

The single-row entry and contained opening/closing work. In the titled narrow
case, MDC measures both requested title and subtitle to **zero width**, while
search, Menu and New remain. The wide 2076-pixel viewport fits all contents. This
is a specific native allocation observation, not a claim that every possible
single-row configuration is impossible. It answers why silently substituting that
arrangement would not preserve the admitted title/subtitle semantics. No aggregate
capacity policy or manual dimensions are added. A future single-row option needs
a concrete decision about title/subtitle coexistence or their omission; none is
required for the existing separately measured native-row contract.

See [the comparison](android-single-toolbar.jpg), [native fixture](SearchEntryPlacementComparisonTest.kt.txt),
[activity](NativeSearchProbeActivity.kt.txt), [registration patch](AndroidManifest-probe.patch)
and [geometry excerpts](android-geometry-excerpts.txt). These are supplementary
native capacity/entry checks, not new full-Dart editing or accessibility acceptance.
The existing matched owner/reference application and contained-motion evidence is
reused for those paths.

Failed setup is retained: the initial Flutter MainActivity comparison never
reached its input step because startActivitySync did not become idle. A minimal
native activity corrected that fixture issue. Two subsequent attempted narrow
runs built new tests but used the wrong APK installation path and exercised the
previous wide fixture; their green output is **excluded** as narrow evidence.
After installing the actual generated test APK, the measured 877-pixel run above
passed (one test, four cases, 50.326 s). A final inset correction places system-bar
margins on Toolbar only, leaving SearchView to consume its own native insets; its
final run passed all four cases (one test, zero failures, 7.021 s);
geometry and the retained comparison image are from that final run. This avoids treating duplicate probe inset
handling as a production geometry defect. The probe does not type or submit;
those full-application checks are reused, not claimed by this comparison.

## Reused evidence and preserved limitations

The [previous finite acceptance comparison](../acceptance-extended-2026-10-29/acceptance-completion-2026-10-30/README.md)
was read and its Android owner/reference contained-motion samples inspected again.
It covers matched query/insets, native spring transition, accessibility-XXXL iOS
and Android scale 1.5, explicit query style/clearing, theme-interrupted opening and
closing. Its full-Dart Column results, disposal/retention, callbacks, API 24/37.2,
TalkBack, owner-assisted VoiceOver and removal/timing-gap evidence remain valid.
No suite is rerun merely to inflate counts.

The iOS 26.4 title/subtitle transition-legibility limitation remains accepted and
unfixed, including its independent no-subtitle reproduction. No hard-edge policy.
Historical unknown publication rejection remains separate from the corrected
Column cause. No publication or results-retention expansion. Older-runtime
execution is deferred; no newer test establishes its runtime behavior. No Live Dev
work or physical-device operation occurred in this review. Phase 15 stays open.

## Reproduction and ownership

Use the separate generated Search Acceptance project, not Counter. Apply the
[scene patch](SceneDelegate-probe.patch), append the [UIKit fixture](SearchPlacementProbe.swift.txt),
and explicitly apply the candidate placement in the generated SDK copy for the
integrated comparisons. Preserve the source default for automatic comparisons. Build Runner
for Simulator. Run [the Control driver](ControlTests.swift.txt),
`testTopBarNativePlacements`, on each identified simulator with parallel testing
disabled. `full = true` selects the initial six-case placement comparison; false
selects the four integrated comparisons. No timer, retry or geometry cache reset.
Native tests use the NativelyIosTests package test target, selecting
NativelyAppBarSearchTests. The [run excerpts](run-excerpts.txt) and
[manifest](manifest.json) distinguish full local artifacts from retained files.

Existing abstractions inspected:
- Android native AppBar/SearchBar row fitting, themed SearchView owner and native
  editor/theme/state/callback paths.
- iOS search controller/navigation-item attachment, editor configuration,
  presentation/results controller and existing removal-only handoff.
- Dart AppBarSearch/controller/resultsBuilder and retained presentation-root,
  lifecycle and publication owners.
Reason a new implementation owner is necessary: none. Existing owners suffice.
A new public configuration value is proposed because no existing value expresses
placement intent; it is not yet admitted.

Ownership analysis:
- Dart owns application intent, explicit supported styles, results, constraints
  and structural layout.
- Natively owns translation, measurement/publication and approved lifecycle handoffs.
- Native platform owns search internal placement/fitting, editing, keyboard,
  accessibility, presentation and transitions.
Platform requirement being satisfied: request an app-bar entry without replacing
native adaptive layout, plus reachable application results in the native surface.
Why existing ownership is insufficient: ownership is sufficient; the missing
part is explicit developer placement intent. Existing automatic calls must keep
their current behavior.

Flutter API verified: reused pinned AppBar/Search audit; AppBarSearch remains an
intentional Natively extension, not SearchAnchor/SearchDelegate API equivalence.
Flutter baseline: 3.47.2 / Dart 3.13.2.
Intentional deviations: native platform-specific presentation/lifetime contract;
no claim of identical Flutter rendering/navigation or cross-platform active layout.


## Final packaging and preservation

The temporary scene entry, copied SDK source and Android activity registration in
`/tmp/natively-search-final/search_acceptance` were restored to their recorded
pre-probe bytes after retaining the probe sources/registration patches. The
candidate placement correction was withdrawn from this checkout after the owner
clarified default preservation. No Counter project registration or example edit
was needed.

The protected example changed externally during this task: initial SHA-256
`d29815683db875e2f11faf3d07e3be21f76ff3d6d72ba99111f461af98229a9f`,
then `43c6359f4350cdbdac400da1352bed861a5b60cd147aa951904d59f83d59a8da`,
final `a5bda5ee0ac4adf1d2b1a7c32259735ae794228f44a8619972d3ab983987315f`.
Those concurrent edits were preserved without restoration. The protected Counter
Xcode project stayed at
`cd44e4a5524b9c12a4ee318c36577da3efa1efea2fb10227773ea8a2eabb5aa7`.
No staging, commits, pushes or physical-device operations.

The exact approval requested is the proposed public placement option, independent
host property/capability and native-fitting extension, plus the revised Android
compact-visibility contract and subtitle-only flexible-bar exclusion. The initial
titleless-only recommendation is superseded by the linked follow-up. Nothing is implemented merely because this
proposal exists. iOS native placement needs no new owner; Android measurement
must describe the configured arrangement rather than reuse the two-row result.
The complete adaptive-search acceptance matrix and Phase 15 remain open; this
review does not turn reused checks or native-only probes into universal acceptance.
