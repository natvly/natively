# Historical first-pass native search-entry evidence

> **Superseded in part (2026-11-01):** results here for the iOS appBar+field
> title-view entry describe a mapping that has since been retired; iOS now maps
> that combination to the separate-row field. See the ADR-0044 amendment
> "Retire the iOS inline search field". Other results are unaffected.


**Superseded recommendations:** [the focused review follow-up](review-followup/README.md)
and the revised ADR replace this first pass’s inline-field assessment, mismatched
trigger/heading comparisons and hidden-only entry-update proposal. The material
below is retained as historical evidence, including failures; it is not the
current implementation recommendation. In particular, titleView was subsequently
tested, a separate native entry succeeded, and construction-only entry changes
are now proposed. No API or ownership amendment has been approved.

31 October 2026. **Proposal only; no production implementation or new API approval.**
Existing automatic/appBar implementation and all accepted search, results, publication
and navigation behavior are preserved. Phase 15 remains open.

## Recommendation

Add one orthogonal entry choice to AppBarSearch: `adaptive` (default), `icon`,
`field`, or `none`. Keep existing `AppBarSearchPlacement` unchanged. Entry describes
what an inactive search affordance is; placement describes native arrangement.
Neither guarantees identical active layouts across platforms.

Android supports a connected Expressive SearchBar or an independently opened
Expressive SearchView. UIKit supports a managed icon, a persistent stacked field,
and direct native UISearchController presentation from an application trigger.
The reliable public persistent UIKit field is a separate native row, not a
promise of an inline field inside an iPhone's title region. Do not use `.integrated`
as evidence of a guaranteed field.

[Proposed ADR amendment](../../../../../adr/0044-adaptive-native-appbar-search.md#proposed-additive-search-entry-choice--2026-10-31)
contains the API, compatibility and approval boundary. It is not approved by this report.

## Primary references and observed design reference

- [Pinned MDC 1.14 search guide](https://github.com/material-components/material-components-android/blob/1.14.0/docs/components/Search.md): supported Expressive Views assembly and contained search. No Compose migration is needed.
- [SearchView public source](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/search/SearchView.java) and [animation helper](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/search/SearchViewAnimationHelper.java): connected versus standalone motion and Back integration.
- [UIKit managed search item](https://developer.apple.com/documentation/uikit/uinavigationitem/searchbarplacementbarbuttonitem), [UISearchController](https://developer.apple.com/documentation/uikit/uisearchcontroller), and Xcode 27.1 public `UINavigationItem.h` declarations: placement availability, managed ordering and presentation. SDK comments are public API evidence; no private UIKit inspection.
- [Apple's UIKit design guidance](https://developer.apple.com/videos/play/wwdc2025/284/).
- [DartNative example](https://github.com/DartNative/dartnative/blob/main/tutorials/search_app_bar/lib/screens/material3/m3_search_appbar_demo.dart), retrieved source and owner recording at `/Users/binemmanuel/Desktop/Screen Recording 2026-10-31 at 07.35.12.mov` (frames near 3 and 20 seconds inspected). These show a field on Android and an icon on iPhone, with native active search. They do not prove internal implementation or establish its custom colors/avatar as framework defaults.

The pinned guide supplies theme/style names, not replacement tokens: base
`Theme.Material3Expressive.DayNight.NoActionBar`, assembly overlay
`ThemeOverlay.Material3Expressive.AppBarWithSearch`, SearchBar style
`Widget.Material3Expressive.SearchBar.CenteredText.AppBarWithSearch`, and contained
`Widget.Material3Expressive.SearchView.AppBarWithSearch`. Existing mounted and
measurement assemblies already use that path. The probes use the overlay's
resolved SearchBar style and margins, not copied dimensions.

## Option matrix

C = available in current Natively implementation; M = public native API requiring
an additive mapping; P = a further focused integration probe is necessary before
admission; U = unavailable in this assessed representation, with alternative.

| Request | Android | UIKit | Conclusion |
|---|---|---|---|
| Adaptive entry | C: automatic separate SearchBar row; appBar direct Toolbar child | C: automatic/adaptive; appBar integrated with toolbar integration prevented | Preserve both existing calls unchanged |
| Explicit native icon | M: IF_ROOM Toolbar item opens standalone SearchView; fresh input passes | M: iOS 26 integratedButton; fresh phone input passes | Add icon intent, not a new renderer |
| Persistent visible field | C for connected Android SearchBar | M: stacked plus hidesSearchBarWhenScrolling=false; fresh input passes | iOS row belongs to native bar area, not forced inline geometry |
| No built-in entry + app trigger | M: standalone SearchView.show/hide; fresh input passes | M: directly present same UISearchController, without navigation-item association; fresh input passes | Generalize existing association proof before admitting this mapping |
| Leading/trailing/ordered ordinary trigger | Existing supported buttons and controller.open; removal of duplicate entry needs M | Same; custom leading trigger tested | Application composition places an ordinary trigger; it is not UIKit's managed search item |
| Managed search among system items | M: ordinary menu-item order/IF_ROOM | M: searchBarPlacementBarButtonItem; ordered trailing items tested on 27 | Available native capability; do not add an entry widget solely for this extra control |
| Center/title region | Android field in Toolbar is native; headings compete for width | integratedCentered is conditional regular-width iPad/browser/editor/tab context; iPad capture inspected | U as an unconditional generic AppBar guarantee; native adaptive placement or separate field are alternatives |
| UISearchBar as titleView | Not applicable | Public view hosting, P: not executed here; replaces existing title owner | Not recommended when stacked field satisfies intent; no title-preservation promise |
| SearchTextField/EditText alone | Native editor, but not full search presentation/results containment | Same | U as a complete equivalent feature; existing SearchView/UISearchController is sufficient |
| Active inline editing with every title/action kept visible | Connected SearchView uses native results surface | Managed search may hide other bar content during activity | U as a cross-platform guarantee; permit native active presentation |
| Developer trigger, guaranteed connected morph with no anchor | Standalone native motion differs; no connected anchor | Direct presentation adapts, including bottom phone editing field | U: use a visible connected entry for its corresponding transition |
| Arbitrary exact title width/field width/font shrinking | Not an admitted native-search contract | Not an admitted native-search contract | U; native fitting plus structural constraints remain owners |

No universal title/subtitle exclusion is introduced. Existing Android integrated
field restrictions remain scoped: compact headings can receive zero width under
native fitting; medium/large integrated subtitle-only is not admitted. The prior
24-case independent 360/840 dp IF_ROOM, static/collapsing, RTL and light/dark
comparison is reused from [integrated follow-up](../appbar-placement-2026-10-30/android-integrated-followup/).
An icon/custom trigger is an ordinary native item and does not consume the same
MATCH_PARENT SearchBar title region. Its new full-Dart combinations still require
implementation acceptance. Do not transfer Android field restrictions to UIKit.

## Actual native screenshots and motion

All new visuals below are **independent native apps**, not screenshots of an
implemented new Dart API. Both use Documents, six matching document names, query
`report`, and Annual report selection. UIKit also displays document descriptions;
Android uses ordinary single-line list rows. These application-content differences
are not search-control deviations. Field rows intentionally compare Android's
titleless integrated field with UIKit's title/subtitle plus stacked field; this
illustrates their supported compositions rather than claiming identical headings.
Custom trigger placement is deliberately developer-selected: Android body versus
iOS leading. Selection closes native search in these fixtures.

| Choice | Idle / editing and populated results / dismissed | Short transition comparison |
|---|---|---|
| Icon | [screenshots](visuals/comparison-icon-light.jpg) | [native motion](visuals/motion-icon.mp4) |
| Persistent field | [screenshots](visuals/comparison-field-light.jpg) | [native motion](visuals/motion-field.mp4) |
| Developer trigger | [screenshots](visuals/comparison-custom-light.jpg) | [native motion](visuals/motion-custom.mp4) |
| Dark icon | [Android 37 and iOS 27](visuals/comparison-dark.jpg) | Existing matching placement motion is reused; no fresh dark movie claim |
| Wide / larger text | [iPad centered and stacked AX XXXL](visuals/comparison-ipad.jpg) | Prior wide Android comparisons reused |

Movies preserve 1x playback and independently trim native runs. The Android panel
holds its last frame after its shorter input sequence; they are **not synchronized
latency measurements**. Only the active 1080-pixel cover display is cropped from
the emulator's 2076-pixel recording canvas; no component geometry is changed.
Opening and closing frames were inspected. iOS 26.4 shows an actual on-screen
keyboard; iOS 27's accessibility hierarchy reported a keyboard but its captures
have none visible. That is not fresh iOS 27 software-keyboard visual evidence.
Android has visible IME, then keyboard-dismissed results. Native SearchView and
UISearchController place results above the originating page; a plain field without
a results container is not proposed as a substitute.

The closest supported equivalent to the owner's/DartNative reference is **existing
adaptive + appBar**, represented by [previous implemented comparison](../appbar-placement-2026-10-30/implementation/ios-phone-ipad.jpg)
and [Android placement](../appbar-placement-2026-10-30/implementation/android-placement.jpg).
The additive explicit field choice intentionally differs on iPhone by selecting
the supported stacked row. A top-only active editor from a custom trigger is not
promised; the tested direct UIKit presentation put its active editor at the bottom.

## Fresh execution and retained failures

| Runtime/configuration | Fresh result | Scope of proof |
|---|---|---|
| Android API 37, Pixel 9 Pro Fold cover 1080x2424, density 390 (~443 dp), light and dark, debug | Two final runs passed, field/icon/custom in each; 9.798/9.783 s | Actual pointer activation, IME-visible readiness, query report, populated results, key-event submission 1, result activation 1, HIDDEN completion |
| iOS 27 iPhone, light icon/stacked/ordered | Finalized XCTest pass, 41.860 s | Native entry, query/filtering, selection/dismissal |
| iOS 27 iPhone, custom + dark icon/stacked | Finalized XCTest pass, 38.496 s | Direct presentation works without duplicate idle entry |
| iOS 26.4 iPhone, icon/stacked | Both subcases completed; aggregate run failed later in obsolete custom candidate | Settled/transition captures and actual visible keyboard; not an aggregate green claim |
| iOS 26.4 iPhone, corrected custom direct presentation | Finalized XCTest pass, 16.144 s | Query, selection, dismissal and usable surviving page |
| iPad 27, centered browser + stacked dark AX XXXL | XCTest body passed, 38.239 s; result finalization hung and was interrupted | Inspected settled screenshots and body log; no finalized xcresult acceptance claim |

Fresh Android measured Toolbar bounds were 1080x156 physical pixels in all modes
(64 dp at this density), supplied by native construction, not a Dart-selected
height. [Final metrics](excerpts/android-final-metrics.txt) correlate each SHOWN /
HIDDEN transition, query and callback count. UIKit screenshot/hierarchy evidence
establishes managed icon versus field and native placement; its field frames can
be transitional and are not advertised as final hosted allocation.

Android's final driver waits for actual IME focus and a public hardware-frame
commit before capture. An earlier premature input lost the first character;
an earlier capture could precede the label paint. A reference listener initially
counted Enter DOWN and UP as two submissions; handling its one semantic action
fixed that fixture. [Earlier excerpt](excerpts/earlier-android-reference.txt) is
retained, separate from final counts. None is a Natively production correction.
Submission here uses an injected native key event, not a finger tap on keyboard
Search. No fresh UIKit keyboard submission or complete lifecycle/accessibility
acceptance is claimed for the proposed mappings.

Hiding UIKit's managed item and activating an associated controller did not open
usable editing in the tested candidate on either phone runtime. Delegating the
same hidden association did not establish a remedy. Direct supported presentation
without that association succeeded. These bounded failures do not establish that
all alternative public configurations are impossible. The source contains an
unexecuted titleView candidate; do not count it as passing.

Android window status-icon contrast was not configured for light mode in the
isolated probe; full system-bar appearance is not accepted from those screenshots.
Insets are supplied once to the native assembly. Existing full-Dart inset,
RTL/overflow, disposal/retention and handoff evidence is reused only for unchanged
behavior. No CPU software renderer was used; the emulator uses host Metal graphics.

## Compatibility, updates and remaining implementation decisions

The exact public API proposal is in ADR-0044. Availability is not transport
compatibility: UIKit integratedButton/managed item/toolbar-integration APIs require
iOS 26; stacked placement preference exists from 16, searchController and pinned
row behavior from 11. On older supported UIKit, propose an ordinary native icon
that directly presents UISearchController; explicit field uses the native pinned
row. These are compatibility mappings to validate after approval, **not fresh
older-runtime execution**. Owner-deferred execution stays deferred. Android keeps
the pinned Views dependency and supported native stack.

Styles remain the existing admitted hint/queryTextStyle and explicit trigger-button
APIs. Omission/clearing resolves current native defaults through existing state/theme
owners. The proposal does not expose arbitrary search palettes, field shape, exact
width or unrestricted TextField properties. Trigger styling affects that trigger,
not the native editor. Ordinary query/style/callback updates preserve the editor,
results root and State under current policy. Changing entry topology is proposed
only while completed-hidden; it may replace the entry affordance, not the editor,
controller or results root. Active/opening/closing changes fail before effects
under this proposed contract, with no deferred queue. This restriction itself needs
public-contract approval and tests; it is not production behavior today.

Standalone MDC Back needs explicit integration: public SearchView only automatically
registers its back helper when connected to a SearchBar; start/update/cancel Back
progress returns early without one. Its public handleBackInvoked can dismiss
standalone search. Extend the **existing Activity back owner**, including API 33+,
without promising connected predictive morph or inventing an animation. Fresh probe
selection-driven dismissal is not standalone Back acceptance.

## Existing owners, proposal scope and bounded next work

Existing abstractions inspected:
- AppBarSearch immutable configuration/controller, query observer, resultsBuilder
  reconciliation and internal results-required completion event.
- AppBar projection, generic property/capability validation, intrinsic service,
  cache and request/version selection; mounted and detached native assembly.
- NativelyAppBarSearch on both hosts, retained results root/container, native
  construction-theme exception and native activity/event routing.
- Existing Android Activity Back owner and UIKit navigation transaction/removal
  handoff, association guards and exact results cleanup authority.

Reason a new abstraction is necessary: one entry enum distinguishes intent that
placement cannot express. No new search coordinator, renderer, scheduler, native
view type, results event or publication rule is necessary. No entry widget is
needed for ordinary trigger positioning; use existing buttons in leading/actions.
The managed UIKit ordering capability is real but is not required for the minimum
cross-platform contract.

Ownership analysis:
- Dart owns entry intent, app composition/results, explicit styles and structural constraints.
- Natively owns translation, native association proof, intrinsic transport/cache,
  current callbacks and approved coherent publication/cleanup.
- UIKit/MDC own internal sizing, visual defaults, presentation, editing, focus,
  keyboard, interaction, motion and dismissal.
- Platform requirement: standalone presentation has a different association and
  Back attachment than connected entry; preserve native lifecycle rather than hiding
  a fake connected anchor. Existing owner proof must accept that documented topology,
  without weakening route-removal or release authority.

Approvals needed: (1) public entry enum/property and hidden-only topology updates;
(2) independent entry capability and candidate v18 intrinsic extension;
(3) bounded UIKit direct-presentation association in existing removal/results guards.
Numbers are a proposal, not reserved or implemented. ABI 8 publication bytes and
semantics, controllers, results lifecycle and public activity meanings stay unchanged.

After approval: characterize old omitted calls, implement through existing owners;
add independent capability/wire malformed/golden/cache and topology tests; verify
native active editing, native Back, actual keyboard submission, results access,
styles/clearing and retained identity for each new mapping in full Dart; reuse
unchanged lifecycle evidence but rerun association-sensitive disposal/retention,
rapid reopen and owner-removal cases. Check narrow/wide/RTL, titles/actions/overflow,
static/collapsing, light/dark and one accessibility text-size case. No broader
search acceptance restart or new publication expansion.

Flutter API verified: AppBarSearch/entry are intentional Natively extensions,
not Flutter SearchBar/SearchDelegate/showSearch equivalents. Flutter baseline:
3.47.2; reuse the pinned AppBar admission audit. Intentional deviations: native
placement and presentation, current supported styling surface and documented
runtime mappings; no new Flutter compatibility claim.

## Reproduction and artifact provenance

`sources/ios` is the independent scene-backed UIKit app and XCTest project.
Select `PROBE_MODES=icon,stacked,ordered` or `custom,icon-dark,stacked-dark` in the
scheme; `-mode` drives normal launch. Build/test with Xcode 27.1 on the indicated
simulator. `sources/android` contains the independent Activity, instrumentation
and relevant manifest/theme excerpts; use an AndroidX FragmentActivity test app
with MDC 1.14.0, compile SDK supporting WindowInsets IME APIs, and AndroidX test
runner 1.6.2/JUnit 4.13.2. The Activity does not call Natively or load Dart. Original
build project was a disposable generated acceptance project; excerpts omit its
unrelated Flutter Activity and links. Register this Activity with adjustNothing
and hardware acceleration. Run SearchOptionsProbeTest in light/dark via native
night-mode setting; screenshots are emitted to app external files.

[Manifest](manifest.json) contains hashes, sizes and clip source ranges. Original
xcresults, complete logs and raw movies remain **local only** under
`/tmp/natively-search-options-20261031/`; they are not included in Git. Owner
recording remains unchanged. Compact excerpts retain the explained failures.
No production files, example, Xcode project, physical device, staging, commit or
push were changed by this task. Protected file hashes matched at start and end
(see verification record). No universal visual acceptance or Phase 15 completion.
