# ADR-0044: Adaptive native AppBar search

- Status: **Accepted — scoped owner approval, 2026-10-27; implementation and acceptance remain in progress.**
- Date: 2026-10-27; refined after focused native probes on the same date.
- Scope: complete native search, including application results; not admission of
  arbitrary toolbar content or completion of Phase 15.
- Preserves: ADR-0012 intrinsic measurement; ADR-0023 presentation-root identity;
  ADR-0041 leading/navigation; ADR-0042 title/subtitle, fitting and native defaults.
- Owner approved the three scoped decisions below on 2026-10-27. No broader navigation, scheduling or rendering change is approved.

The [Android semantic paint amendment](0054-android-appbar-search-paint.md)
defines how the complete ColorScheme updates the existing MDC components.
The [entry replacement amendment](0044-appbar-search-entry-replacement.md)
defines how a compatible AppBar accepts a new entry through Search child
replacement, including during hot reload.

## Standalone SearchBar planning addendum (2026-11-03) — NOT APPROVED

The owner authorized documentation and a bounded native-mapping assessment for
standalone application-content SearchBar in Phase 15. This authorizes neither
production implementation nor a change to this ADR's accepted contracts.
See the [existing roadmap](../ROADMAP.md#stage-3-follow-up-standalone-searchbar),
[composition plan and approval ledger](../reports/appbar-widget-composition-scope-2026-11-03.md#standalone-searchbar--planning-and-native-mapping-assessment)
and [complete Flutter API audit](../API_FIDELITY.md#standalone-searchbar--proposed-api-audit-2026-11-03).

The proposal separates the content entry from the native active editor and
application results, extending existing search ownership rather than creating a
second subsystem. Existing AppBar search defaults, placement/entry choices,
construction-only entry rule, query behavior and results lifetime stay accepted
and unchanged. The 2026-11-01 retirement of the iOS navigation-title field remains
binding: content placement does not authorize `navigationItem.titleView` search,
an inline replacement or the withdrawn alignment proposal. Extending exact
route/controller/results association beyond an AppBar, entry references,
measurement and capability/wire semantics requires a separately approved amendment
before implementation. No identifiers are allocated here. Phase 15 remains open.

## Owner decision — 2026-10-27

The owner approved the three bounded changes below together. Native search without visible,
interactive application results is not a complete implementation.

1. Public `AppBar.search`, `AppBarSearch` and `AppBarSearchController` intent below.
2. A retained search-results presentation root using the existing node registry,
   reconciliation, layout and inherited-environment owners. Android SearchView is
   a sibling of the route content root; UIKit uses a managed results controller.
   A local environment for that results root is the architectural extension.
3. Independent search capability and the proposed association, activity-command,
   event/environment and intrinsic-record additions below. Allocation and implementation use the existing transport owners.

Do not implement aggregate toolbar capacity allocation, a results route, a second
navigation coordinator, layout suspension or a new renderer. Native search owns
editing, presentation, placement, keyboard and internal motion.

## Evidence and public platform basis

[Focused probe report and reproducible sources](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/README.md)
separates native reference observations from proposed Natively behavior. Tests ran
on iPhone iOS 26.4, iPhone/iPad iOS 27.0 and the API-37 Fold emulator. They do not
establish legacy-runtime, screen-reader or complete Dart search acceptance.

Primary references:

- [MDC 1.14.0 Search guide](https://github.com/material-components/material-components-android/blob/1.14.0/docs/components/Search.md): SearchBar association, contained SearchView and accessibility teardown.
- [SearchView public implementation](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/search/SearchView.java): results content, editor access, transition/back callbacks, detach cleanup.
- [SearchBar public implementation](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/search/SearchBar.java): native entry control and text appearance.
- [Expressive search styles](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/search/res/values/styles.xml): AppBar-with-search and contained component configurations.
- [UISearchController](https://developer.apple.com/documentation/uikit/uisearchcontroller),
  [managed navigation-item association](https://developer.apple.com/documentation/uikit/uinavigationitem/searchcontroller),
  [results visibility](https://developer.apple.com/documentation/uikit/uisearchcontroller/showssearchresultscontroller),
  [delegate lifecycle](https://developer.apple.com/documentation/uikit/uisearchcontrollerdelegate),
  [presentation context](https://developer.apple.com/documentation/uikit/uiviewcontroller/definespresentationcontext),
  [Apple search guidance](https://developer.apple.com/design/human-interface-guidelines/search-fields).

These are Android Views/UIKit facilities. SwiftUI and Compose screenshots do not
specify this mapping. Research stops here: remaining end-to-end acceptance belongs
to implementation after approval, not another general fitting investigation.

## Public composition and styling proposal

```dart
final search = AppBarSearchController(text: 'initial');

AppBar(
  title: const Text('Documents'),
  subtitle: const Text('Recent documents'),
  search: AppBarSearch(
    controller: search,
    hintText: 'Find documents',
    results: DocumentSearchResults(controller: search),
    onChanged: updateResults,
    onSubmitted: submitSearch,
    onActiveChanged: searchActivityChanged,
  ),
)
```

`DocumentSearchResults` is an application widget class using ordinary Natively
widgets and existing scrolling. It is not a callback returning an unrelated route.
Its State, keys, native IDs and inherited application dependencies remain in the
owning page's element branch. The application owns controller disposal.

Exact proposed signatures:

```dart
const AppBarSearch({
  required AppBarSearchController controller,
  required Widget results,
  String? hintText,
  TextStyle? queryTextStyle,
  ValueChanged<String>? onChanged,
  ValueChanged<String>? onSubmitted,
  ValueChanged<bool>? onActiveChanged,
});

class AppBarSearchController extends TextEditingController {
  AppBarSearchController({String? text});
  AppBarSearchController.fromValue(TextEditingValue? value);
  bool get isAttached;
  bool get isActive;
  void open();
  void close();
}
```

Add nullable `AppBarSearch? search` to AppBar. No additional initial-query argument:
controller.value is the single source of application editing intent. At initial
admission no results builder was included. The later [accepted composition/retention
amendment](#accepted-amendment--optional-application-results-retention-and-query-composition-2026-10-29)
extends this initial API with the implemented mutually exclusive results sources
and optional retention. No placement
enum, keyboard-visibility alias, generic TextField configuration bag or new public
results widget is included. `open/close` require an attached,
live owner; otherwise throw StateError rather than storing a future command.
A controller cannot attach to two search owners simultaneously.

`queryTextStyle` is deliberately **active editor text only**. Admit nullable color,
fontFamily, fontSize, fontWeight and fontStyle through the public native editor
properties. Validate unsupported TextStyle fields explicitly under the API policy;
do not advertise styling search surfaces, hint text, icons or transition snapshots
through this property. Android's public expanded editor does not expose every
internal animated text view. Custom query typography therefore does not promise
identical typography in the closed entry or every native transition snapshot.
The closed native SearchBar/UISearchBar and native cancel/back affordances keep
native defaults. Broader styling requires its own native mapping, not guessed fields.

Omission preserves each native field. Partial overrides merge into the current
native editor text appearance; clearing reconstructs that current themed native
configuration without replacing the editor. Apply text scaling exactly once using
the existing editor convention. No hardcoded foreground, padding, height or font.
Application results retain their ordinary independent styling. Light/dark changes
must refresh omitted editor fields without removing explicit overrides.

### Editing, callbacks and activity

| Operation | Required semantics |
| --- | --- |
| Initial mount | Install controller.value before opening. Mount results once; do not implicitly focus or activate on rebuild. |
| User text edit | Update value including selection/composition before calling the current onChanged once for the text change. Selection/composition-only changes notify controller listeners, not onChanged. |
| Programmatic value | Reuse existing editor apply/echo-suppression rules. No user onChanged echo. Invalid UTF-16 ranges fail as in TextField. Do not replay old query/selection over an active native edit. |
| Native clear/cancel | Native policy applies: UIKit Cancel can clear text; Android back can retain it. Report actual user text changes; do not impose cross-platform retention. Native editing ownership decides composition completion/cancellation. |
| Submission | Current onSubmitted once per native submit; no automatic result navigation, selection or forced keyboard dismissal. |
| Replace controller while active | Detach old listeners, attach new value to the same editor through the existing programmatic update path. Old controller becomes unattached/inactive. New controller sees current activity; callback replacement alone emits no activity event. No replay queue. |
| Replace/remove callbacks | Latest callbacks only, including removal while open; native listeners never capture obsolete Dart closures. |
| open/close during transition | Forward the explicit request to the native component. No queue/retry or promise of a particular intermediate animation. Final events follow actual native outcomes. |
| Removal/page or sheet teardown | Close/detach native search, clear modal accessibility and editor delegates, unbind controller/results owner, ignore subsequent events for the retired node. Do not invoke disposed application callbacks or dispose its controller. |

`isActive` denotes the last reported **completed native search state**, not focus,
keyboard, willPresent, query updates or an outstanding open request. Initial value
is false. Emit `onActiveChanged(true)` only when native completion reports visible
active search (Android SHOWN; UIKit didPresent **and actual isActive**). Emit false
on completed dismissal if true was previously reported. Deduplicate equal states.
A cancelled Android predictive-back gesture leaves active true. A presentation
immediately reversed before any completed active state emits neither true nor a
spurious false. UIKit probes observed didPresent with isActive=false before
subsequent didDismiss; callback names alone cannot define activity. Native state
changes during teardown update controller detachment silently, without a callback
into a retired widget. This needs only retained last-published state, not another
transition machine, timer, epoch or settlement acknowledgement.

## Results ownership and local structural layout

A page-body results widget is insufficient: the native modal search surface covers
that body and hides it from accessibility. The required results subtree belongs
**inside** the native results container:

- iOS: a retained UIViewController supplied to UISearchController. Its view contains
  the results native root; `showsSearchResultsController = true` allows empty-query
  content. The owning route defines the presentation context, including within its
  existing per-sheet UINavigationController. Do not manually present a second
  search controller over the managed navigation item.
- Android: SearchView's public content container receives the retained results
  root. SearchView is a modal sibling in the existing route viewport. The original
  Dart route root remains its direct child; observedPresentation and publication
  identity remain unchanged. SearchBar is associated using setupWithSearchBar.

Reuse NativeControlElement's `isPresentationRoot`, the existing
`NavigationPresentationRoot` composition/environment pattern, LayoutOwner and
ordinary child mutations. The current helper explicitly belongs to ADR-0023 and
requires navigation publication to remain unreleased before measurement; search
must not instantiate that navigation contract unchanged. Extract only the shared
root/projection mechanics after approval, retaining navigation's existing gate
and keeping search outside route transactions. A
results root has the same fixed lifetime role; ordinary insertions cannot reparent
it into the route body. This extends the presentation-root **role**, not the route
transaction protocol. Do not fabricate route/presentation identities for results.

Native components report their actual results-container bounds, safe areas and
keyboard occlusion in that container's coordinate space. Extend the existing
scoped environment owner for this root. Dart lays out all results descendants
using those constraints; native containers fill only the root slot. Consume insets
once using existing MediaQuery/SafeArea conventions, not page insets plus modal
insets. Native available bounds already reduced by IME must not be reduced again.
Inherited theme, direction, text scale and accessibility update through the same
environment path. No root-device geometry fallback for a smaller sheet/results area.

Before the first valid local environment, retain an empty native results-root
reservation without mounting geometry-dependent application content. The first
valid environment mounts the results subtree through ordinary scheduling. After
that first mount, closing/reopening search retains its Elements, State and last
valid local environment; hidden or transient zero bounds must not unmount it or
become fabricated positive dimensions. Refresh actual bounds on reappearance.
This initial reservation is not a promise that Dart results paint synchronously
with native presentation; first-open/reopen acceptance must check the resulting
visible behavior. No arbitrary timeout may release or synthesize content.

Mount and ordinary layout use existing scheduling and failed-build publication
rules. No new synchronous native-to-Dart layout callback, contentReady gate,
suspension/resumption or keyboard animation coordinator is proposed. Exact
keyboard-following structural animation is not granted by this ADR (ADR-0036
remains separate). Implementation acceptance must demonstrate reachable results
and safe-area/IME handling; native-only results probes do not prove this Dart path.

This local environment and non-route presentation-root association is the exact
additional architecture decision. Existing editing and AppBar measurement owners
alone cannot make a hidden page subtree visible inside a modal native container.

## Platform mapping and coexistence

### Android — MDC 1.14.0 Expressive

Use the documented AppBar-with-search theme overlay and native SearchBar inside a
MaterialToolbar, plus **explicit contained SearchView style**. The AppBar overlay
alone does not select that SearchView style. Keep the original title/subtitle and
leading/action toolbar; add a native search-entry toolbar row in the same AppBar
assembly. Existing controls and their native IDs are not cloned into SearchView.
The original probe's two-row arrangement is not the only public native option.
MDC 1.14.0's pinned Search documentation also explicitly supports SearchBar in the
same MaterialToolbar as navigation/menu siblings; it supplies Expressive search
styles, contained expansion and spring motion for Views. The platform overview's
implementation table alone must not be interpreted as requiring Compose.

The current mapping deliberately preserves AppBar title/subtitle and their
leading/action row separately. Matched native/owner contained-motion, current
query, construction-theme and style-clearing checks have passed; see the
[30 October comparison](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/appbar-placement-2026-10-30/README.md).
A single-row search toolbar is a supported alternative, not an implicitly admitted
replacement of the existing title/subtitle contract. Do not move those contents
into search hints or silently discard them to imitate a titleless demonstration.

Static standard/medium/large: extend the existing detached native AppBar fitting
request to include the search-entry row. Android supplies the configured content
height; Dart applies constraints and places the bar/body. No copied native row
height. Collapsing: add the search entry as a pinned native row in the existing
AppBarLayout/envelope; retain existing title collapse, pinned toolbar and nested
scroll owners. Do not extend nested-scroll semantics merely for search. The
native-measured collapsed/expanded extents must include the additional native row.

SearchView covers the route's native search presentation region while active;
background controls are not simultaneous modal interaction targets. Its own
native back arrow dismisses search, not the route. Do not substitute explicit
AppBar.leading's callback or automatic up handling for that arrow. Existing
IF_ROOM menus remain on their toolbar; no new AppBar-actions-to-search-menu API or
custom overflow is proposed. Grouping/prominence updates remain in their current
owners. Native search entry, not an extra Natively icon, activates search.

SearchView owns contained Expressive transition motion and back integration.
Observed back on API37 first hid IME, then hid search. This sequence is not a
cross-platform contract. Public predictive-back progress/cancel retained query and
SHOWN state in the probe; real system predictive-back input remains an acceptance
gate. Clear modal accessibility through the supported component teardown API
before removing an open overlay, and release native back callbacks. No route
publication change or second coordinator is justified by this mapping.

### iOS — managed Liquid Glass search

Associate one UISearchController with the existing UINavigationItem; UIKit owns
adaptive placement. The existing automatic placement remains the default on all
supported iOS versions. The owner clarified on 2026-10-30 that app-bar integration
must be an explicit developer option, not a replacement of that default. The
brief default-changing candidate was withdrawn; its native comparisons remain
proposal evidence, not authorization or proof of a shipped option. See the
[accepted opt-in amendment](#accepted-amendment--explicit-app-bar-search-placement-2026-10-30).

Title/subtitle/large-title, leading/actions and overflow remain on the same
navigation item; UIKit decides visibility during search. No conversion to prompt,
custom titleView or a SwiftUI-like renderer. Search keeps its own editor and native
cancel/dismiss behavior; iPad integrated search need not expose an iPhone Cancel
button, so controller.close and native outside/back behavior remain distinct.

Keep the accepted, unfixed iOS26.4 light-mode navigation-title legibility limitation
from ADR-0042. It reproduces independently without subtitles and is not cured or
made acceptable anew by this search proposal. No hard-edge opt-in or color replay.

### Runtime compatibility

Essential search uses baseline UISearchController/results APIs on supported iOS16+
and MDC SearchBar/SearchView on supported Android versions. No essential query,
results, submission or dismissal no-op is proposed. Optional newer placement is
not exposed in the first API, so older runtimes use their native placement rather
than erroring for lacking a modern annotation. Predictive back applies only where
native support exists; ordinary native back still dismisses search elsewhere.

The original proposal probes did not cover older runtimes. Subsequent bounded
API24 generated-application execution verifies actual keyboard submission,
results interaction, default disposal/optional retention and page removal after
keyboard-dismissed theme reconstruction. Below API33, the existing search owner
connects the Activity back dispatcher to SearchView's public native back operation;
API33+ retains MDC's own platform integration. Older-iOS execution, the declared
API23 minimum versus the pinned runtime's API24 application minimum, and complete
legacy accessibility remain acceptance gaps, not evidence of working compatibility.
See the [extended acceptance matrix](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/acceptance-extended-2026-10-29/README.md).
OS availability and host protocol support remain separate: missing search host
capability must be reported explicitly, with no partial search projection on an
older host.

## Accepted transport allocation — search revision 1

Extend current owners: native_model mutation/event records, existing codecs and
Dev JSON translation, AppBar projection, shared native editor input adapter,
measurement service/cache and native AppBar factory. Do not add another transport.

Search capability **revision 1** is independent of subtitle, button typography,
icon-metrics and AppBar intrinsic capabilities. Both native transports advertise
it explicitly. It does not upgrade any other mapping version. Hosts must support
both presentation/results and editor semantics to advertise it. A missing or
incompatible capability rejects search before transporting its partial subtree;
non-search AppBars continue unchanged. The independent native symbol is `natively_<platform>_app_bar_search_abi_version`; revision 1 is also advertised by Dev transport. This does not alter button mapping or existing AppBar capabilities.

Proposed semantic node/fields, using existing property scalar encodings and null
clearing (allocation below):

| Owner | Fields / validation |
| --- | --- |
| AppBar | nullable `searchNode: nodeId`; same owning route, at most one live search per AppBar and one AppBar owner per search. |
| Search native control | `resultsRoot: nodeId` required, fixed presentation-root role; `hintText: string?`; `queryColor: color?`, `queryFontFamily: string?`, `queryFontSize: finite positive double?`, `queryFontWeight: supported weight?`, `queryFontStyle: supported enum?`. Omission/clear preserves/restores native fields. |
| Existing editor input | Reuse text, selection and composing values, update suppression, focus and submit encoding; do not encode callbacks or a second query string in search fields. |
| Explicit active command | Search node u64 then requestedActive u8 (0/1), nine-byte operation body; emitted only for open/close intent, never replayed by unrelated rebuilds. No response acknowledgement or request queue. |
| Native activity event | Target search node through existing event envelope; payload exactly one u8, 0/1, terminal native state as defined above. |
| Results environment event | Target retained results-root node; payload exactly the existing 192-byte NATE v3 environment packet, with local bounds/insets and native resource traits. Not a navigation event or invented route metric. Existing environment decoding/validation and ordered ingress apply. |

Editor changed events retain the existing UTF-8 text-length prefix and UTF-16
selection/composition ranges; submit/focus retain their existing payloads.
Reject malformed UTF-8, invalid/out-of-range ranges, unknown enums, nonfinite
geometry, trailing bytes, wrong association and duplicate ownership atomically.
Environment delivery for retired results roots is discarded under the existing
node/event ownership rules, not reassigned to a newly mounted search. Copy ingress
bytes before returning. Results local geometry must be real, positive geometry;
do not publish arbitrary fallback frames. Native event ingress does not synchronously
re-enter a framework build or invoke native callbacks from measurement.

AppBar intrinsic fitting also requires a **separately negotiated new record
format**, not length-based reinterpretation of v15. Proposed tail after the current
v15 AppBar request fields: `searchRecordLength:u32`, then exactly that many bytes.
Length 0 means absent; a present search record contains `format:u16=1`,
`hintByteLength:u32`, strict UTF-8 hint bytes (zero length canonicalizes absent/empty
hint for metrics), then `queryStyleMask:u8` and optional values in color/family/
size/weight/style order. Bits 0..4 respectively; other bits invalid. Color is u32
ARGB, family is u32 UTF-8 length plus bytes, size f64, weight u16, style u8. All
little-endian; nested length must equal bytes consumed and fit the outer record.
Existing outer frame/string bounds apply, with checked additions before allocation.
No new result packet: existing finite content-only intrinsic dimensions, context
identity and request identity validation. Results widgets are not measured in this
bar record. Query text, activity and results content do not affect bar height and
are not intrinsic keys. Hint/style presence, contents, width/constraints, native
theme/resource identity, direction and text scale are keys. Native fitting, not
preferred-size arithmetic in Dart, determines the configured row contribution.

The search-aware outer intrinsic format is NATM/NATR **v16**, kind 3 only. Existing
v12/v13/v14/v15 framing and capability selection stay unchanged. Hosted-button
records inside the new AppBar format use **one fixed v14 nested button format**,
length-delimited exactly as v15, requiring the same independent nested button
capabilities only when such records are present. No buttons means no nested-button
capability requirement. Never choose a nested version from its length or search
capability. A host lacking the new AppBar fitting format cannot advertise complete
Android search capability; it must not substitute a constant search-row height.

Dev/FFI produce/consume the same platform-neutral records, validate the same values
and deliver identical event/controller ordering. Dev is not an alternative search
renderer. Golden packets, malformed nested tests, capability absence/mismatch,
stale context, cache hits/misses/deduplication and failed-batch nonpublication are
required before capability exposure. The exact allocation is recorded in FFI_ABI before codec implementation.

## Phase 14 ownership audit

| Question | Answer / classification |
| --- | --- |
| 1. Observable requirement | Results visible and interactive in native search, current editing/callbacks, native dismissal before page navigation where appropriate. |
| 2. Platform requirement | Modal results containment, editor focus/IME, accessibility isolation and native transition lifecycle. |
| 3. Flutter requirement | Natively extension, not Flutter SearchAnchor/SearchDelegate compatibility. |
| 4. Self-created machinery | A search route/transaction or focus replay would be new complexity; exclude it. |
| 5. Native lifecycle | UISearchController association/delegates; SearchView transitions/back/editor and detach. |
| 6. Relevant precedent | Existing native text editing and presentation-root mechanisms; no further framework survey needed. |
| 7. Ownership | Dart content/configuration/constraints; Natively association/projection/current events; UIKit/MDC editing, placement, modal motion. |
| 8. Simplify | Reuse editor/event/layout owners; do not change route-root parent or add another publication coordinator. |
| 9. Focused evidence | Retained results input, Android direct-root/publication assertions, native back, open removal, UIKit sheet close and interrupted activation; remaining gaps are explicit below. |
| 10. Tests | Protect visible results, semantics and current callbacks/identity; do not preserve a queue or invented transition state merely because a test can encode it. |

Classification: **keep** native search lifecycle; **extend** existing presentation
root/environment and editor adapter; **remove the need** for a second navigation
coordinator. No queue, timer, replay, epoch or navigation-state machine is proposed.

## Bounded implementation and acceptance plan

1. After approval, characterize editor/controller ordering and retained results
   State, then extend existing projection/NativeControl owners and exact codecs.
   Extract a private editor-input adapter from current TextField machinery where
   needed; do not wrap a TextField widget or duplicate its resolver.
2. Wire detached native search-row fitting through service/cache and current AppBar
   factory; maintain standard/static versus collapsing ownership. Assert original
   route root remains a direct viewport child throughout activation and teardown.
3. Implement native containment, results-local environment and terminal activity
   reporting. Validate actual Dart results buttons/lists with native editing/IME,
   empty-query content, explicit open/close, controller and callback replacement,
   composition/selection, clear/cancel/submit and removal/page/sheet teardown.
4. Independently compare default and explicit query styling/clearing, same-mounted
   light/dark, RTL and large text; title/subtitle/action coexistence, crowded
   overflow/current callbacks, explicit/automatic leading and static/collapsing
   extents. Preserve existing prominence and subtitle acceptance limitations.
5. Run real system predictive-back/cancellation where available, native transition
   interruption, VoiceOver/TalkBack result traversal and focus return, iPad/sheet
   results/keyboard geometry and older supported runtime alternatives. Native-only
   accessibility flags and a public predictive-back method call are not acceptance
   of these user interactions. No broad unrelated suite rerun is required.

Flutter API verified: pinned Flutter **3.47.2**, revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`; AppBar's complete existing parameter
classification is reused from API_FIDELITY/ADR-0042. Flutter AppBar has no equivalent
search parameter. Flutter SearchController extends TextEditingController, but its
SearchAnchor attachment/openView/closeView semantics are not claimed here.
Intentional deviations: proposed Natively composition/controller extensions,
native adaptive placement/back/clear behavior, editor-only styling and no exact
cross-platform presentation geometry. Repeat the complete affected public audit
before exposing this API; this draft changes no supported-surface status.

Existing abstractions inspected: AppBar projection and hosted controls; existing
TextField editing state/controller/events; NativeControlElement presentation-root
handling; `NavigationPresentationRoot` composition/environment pattern; LayoutOwner; intrinsic
measurement/cache; native AppBar factories; current route/navigation owners.
Reason an extension is necessary: results need a retained native-container-local
layout/environment and search activity/association that an ordinary page editor
cannot provide. No new public universal base, renderer or coordinator is needed.

Search implementation and acceptance remain open; the other five areas stay in
[the single six-area matrix](../reports/joint_appbar_capability_audit_2026-10-27.md).
No full search, overall AppBar or Phase 15 completion claim follows from these probes.

### Allocated identifiers and compatibility

Mutation ABI **7** adds `SEARCH_ACTIVE` opcode **0x0F**, body `nodeId:u64, active:u8`
(only 0/1); its framed record is ten bytes. Prior ABI versions are not reinterpreted.
`AppBarSearch` is the native registry control; `searchNode` associates it with an
AppBar. Its `resultsRoot` is a retained, non-route presentation root. Existing
`edit`, `submit`, and `focus` events retain their exact editor payloads.
`searchActivity` is one byte 0/1. `searchEnvironment` carries exactly NATE v3
(192 bytes), decoded by each transport into the existing environment snapshot
before framework delivery. Event tags use the existing string namespace.

NATM/NATR v16 extends only kind 3. It retains the entire v15 record and appends
the length-delimited revision-1 search record specified above. Responses retain
the kind-3 response framing and echo v16. An absent record is length zero.
A present record requires search capability 1 independently of the AppBar fitting
capability. All nested button records remain exactly v14, including when there
is no search; their independent capabilities are required only if buttons occur.
Host/context mismatch rejects the complete request, without partial cache entries.
Search capability does not enable v16 for button/symbol requests.

## Accepted amendment — Android construction-theme refresh, 28 October 2026

**Status: Accepted by the project owner, 2026-10-28.** Approval permits only
effective-construction-theme reconstruction of Android SearchBar, SearchView and
editor, including IME-session restart and settling interrupted opening/closing at
its destination. It does not permit query loss, duplicate callbacks or replacing
the page/results subtree. The existing Android owner now implements this exception;
focused native checks pass. Full application and visual acceptance remain incomplete,
including the separate publication-admission blocker below.

### Requirement and bounded evidence

An already-mounted search must use the current native theme for omitted fields,
including its entry and results surface. Before this amendment,
`NativelyAppBarSearch.apply` refreshed editor fields from a detached current-theme
control, but retained the original SearchBar/SearchView surfaces. The independent MDC 1.14.0 comparison
finds that configuration dispatch, elevation reassignment and re-association do
not refresh those surfaces. Fresh dark controls differ from retained light ones.
[Reproduction, sampled colors and limits](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/android-theme-amendment.md).

This is narrower than a claim that no conceivable public API can recolor a view.
The missing supported operation is re-resolving the **complete native component
theme**, preserving native state/default semantics on the same component. Setting
an outer background does not refresh SearchView's internal surface or the rest of
its construction-time resources. No manual palette or restricted access is proposed.

[MDC 1.14.0 SearchView source](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/search/SearchView.java)
reads its background and elevation-overlay provider at construction and uses them
in its internal background update. Its public `setVisible` changes visibility
without animation; `isShowing` includes SHOWN and SHOWING.
[SearchBar source](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/search/SearchBar.java)
similarly constructs native themed presentation resources.
[Android configuration guidance](https://developer.android.com/develop/ui/views/theming/darktheme#configuration_changes)
places resource refresh responsibility on applications handling configuration
changes themselves. These sources motivate the proposal; they do not establish
that the replacement sequence or focus continuity below has passed acceptance.

### Accepted identity exception and existing owners

Allow `NativelyAppBarSearch`, and only that existing Android owner, to reconstruct
its SearchBar, SearchView and editor when their **effective construction theme**
changes. Ordinary query/style updates, callback changes and unrelated mutation
batches must not reconstruct them. Use the existing themed factory and resource
identity/change path; do not invent a second theme watcher or synchronization owner.

Retain the Dart controller, search Element, results Elements/State/keys, registry
search node and results-root IDs, actual results-root native view, route root,
AppBar/toolbar and leading/action identities. Transfer that same results root into
the new native content container. The route root remains a direct viewport child.
Only the search entry/surface/editor's concrete Android view identities change.
This explicitly relaxes native-editor identity for this case; it does not change
general reconciliation identity or authorize page/control reconstruction elsewhere.

Before detaching, read the actual native editing value, selection/composing ranges,
focus and transition state. Retire the old event listeners and clear its modal
accessibility/back association through existing teardown paths. Reconstruct with
the current native theme, reapply current explicit editor intent and bind current
callbacks once. Use the existing editor update-suppression path so transferring
the value emits no duplicate change/submit events. Old callbacks must not reach
the retained search node after detachment. Results local geometry is refreshed
from the actual new container through the existing environment path.

All actual native text (including composing characters) and valid UTF-16 selection
are transferred without a duplicate text/submission event. The old composing
span/session ends: transferred characters remain committed text, and the new IME
connection may begin a new composition. Ending a real composing range emits one
ordinary editing-value change with that range cleared; it must not silently leave
the Dart controller claiming an active old composition. No composing characters
may be discarded. Concrete
accessibility/editor focus identity cannot be preserved across replacement;
subsequent genuine native changes follow ordinary editor events. Restoring a
previously focused editor must use public focus APIs, without replaying focus or
forcing a keyboard that the user already dismissed. Actual keyboard, selection,
composition and accessibility behavior must be demonstrated before acceptance;
an unacceptable loss requires a further owner decision, not silent degradation.

### Accepted transition and activity semantics

No transition replay, timer, queue, epoch or new state machine is proposed. During
replacement, use MDC's current public transition state/direction to settle the new
surface through `setVisible`: SHOWN/SHOWING becomes SHOWN; HIDDEN/HIDING becomes
HIDDEN. This proposal permits **ending the interrupted search animation at that
destination on a theme change**, rather than preserving its progress or restarting
it. UIKit and ordinary Android search transitions are unchanged.

Keep the existing last-reported activity deduplication. Theme replacement alone
must not synthesize a false/true close-open pair. If a pending SHOWING/HIDING
transition is completed by this settling operation, report its actual terminal
activity once if it differs from the last delivered state. Suppress replacement
construction/old teardown notifications, not genuine editing or user dismissal.
Removal of the owning search still follows existing teardown with no callback to
a disposed owner. No keyboard-visibility-based activity inference is introduced.

This is an **owner-approved policy**. The mounted check covers theme replacement
during SHOWING/HIDING, including the retired animation finishing. MDC's contained
animation still needs its old SearchBar at animation end, so disconnect removes
application listeners and disables old keyboard/modal behavior but retains that
internal association on the detached pair. Calling `setupWithSearchBar(null)`
caused an observed native animation-end crash and is not used. See
[the public animation helper source](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/search/SearchViewAnimationHelper.java)
and [fresh evidence and limits](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/android-theme-amendment.md).
At this earlier mounted checkpoint, actual predictive-back and screen-reader
focus continuity remained acceptance gaps. The later acceptance checkpoints below
record bounded native-input passes; they do not establish comprehensive
cross-runtime cancellation/accessibility acceptance.

### Alternatives and recorded decision

- Retain construction-time surfaces: fails current-theme native-default behavior.
- Manually repaint internal resources: incomplete and substitutes framework
  appearance policy; not proposed.
- Recreate the Activity/page: broader identity and lifecycle consequences than
  the required search-only refresh; not proposed.
- Proposed search-only reconstruction: uses native construction defaults but
  relaxes native-editor identity and interrupts theme-time search motion as above.

The owner approved this exception and its declared IME/transition consequences
on 2026-10-28. No new public property, capability revision, wire
field, route or scheduling contract is needed. The accepted revision-1 search
transport remains unchanged; Dev and FFI must invoke the same native behavior.

### Focused acceptance before this exception can be called complete

1. On the same mounted Dart search, light → dark → light while closed, active
   typing, keyboard-dismissed, SHOWING and HIDING; compare native surfaces and
   motion with independent current-theme MDC controls. Preserve query, current
   explicit partial styles and clearing, results State/scroll position and IDs.
2. Verify composition/selection, focus and keyboard behavior with real native
   input; count edit/submit/activity events and confirm no artificial close/open
   pair, duplicate delivery or retired-editor events.
3. Verify modal accessibility restoration, back/predictive-back registration,
   result hit targets, removal and page/sheet teardown during a theme change.
4. Retain ordinary style-update native identity; preserve AppBar leading/actions,
   geometry, current callbacks and existing route publication invariants.

Existing abstractions inspected: `NativelyAppBarSearch.apply/attach/teardown`,
themed SearchView factory, AppBar theme resources, shared editor event suppression,
retained presentation-root/local environment and native activity deduplication.
Reason a new abstraction is necessary: **none proposed**; extend the existing
native search owner under the scoped approval.

Ownership analysis:
- Dart owns application editing intent, results State/composition and constraints.
- Natively owns native association, resource refresh, current event delivery and
  listener retirement and the bounded replacement operation.
- Native platform owns themed search appearance, editing/IME, focus, accessibility,
  back and ordinary presentation motion.
Platform requirement being satisfied: current-theme native search defaults.
Why existing ownership is insufficient: retaining construction-themed MDC views
does not re-resolve all native resources through the tested public update paths.
The identity relaxation is approved; the implementation and acceptance evidence
below must distinguish completed checks from outstanding coverage.

### Separate application-publication decision and fresh checkpoint

The owner approved ADR-0026's restricted fresh nested-entry and ordinary
retained-exit admission, then separately approved the necessary **ABI 8 OPEN
additional-exit-root manifest**, on 2026-10-28. The existing projection/differ,
inert hold and both native validators implement the bounded handoff. This is not
an implicit search-capability upgrade or new results coordinator. Earlier draft
and unchanged-ABI-7 wording for retained exits is superseded by that explicit
wire decision. Both immediately preceding ABI-7 decoders reject the new packet
before effects.

Fresh selected full-bootstrap, native failure/abort/successor and real
asynchronous-results acceptance now pass on Android API37 and iOS26.4/27.0.
[Counts, proof sources, limits and reused evidence](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/retained-exit-publication-followup.md).
This resolves the concrete loading/results rejection, not complete search.
The [earlier acceptance checkpoint](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/remaining-acceptance-followup.md) records real Android IME/candidate restart, actual back cancellation and native-owner teardown checks. The [final traversal/application follow-up](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/final-acceptance-followup.md) resolves the TalkBack test-driver failure: the same public emulator touchscreen sequence reaches enabled/disabled results, activates once and restores entry focus in both Natively and independent MDC. Eight actual Dart Android page/sheet teardown cases pass, including theme-time opening/closing removal. Four settled-search page/sheet cases pass on each iOS runtime. Native-owner traversal/removal is not full-Dart asynchronous focused-result-removal proof. VoiceOver, legacy-runtime execution and complete matched native-motion acceptance remain open.

The historical actual Dart opening-time removal failure at the navigation transition guard is superseded by the owner-approved removal-only handoff below. Independent UIKit completion-driven dismissal, 29 focused native tests and ten actual Dart page/sheet cases now pass on each of iOS 26.4 and 27.0. The generic navigation guard remains. Android full-Dart asynchronous focused-result removal also passes with actual TalkBack input. [Fresh evidence and remaining acceptance boundaries](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/search-removal-handoff.md). Complete search remains open, particularly VoiceOver, legacy execution and full matched-motion acceptance; the previous failures remain historical evidence rather than accepted platform limitations.

The owner's originating-page AppBar/ListView movement report was checked in a
separate fixture against UIKit on 26.4/27.0, with leading/native-entry activation,
expanded/scrolled collapsed bars and repeated native dismissal. Measured top
insets/bar changes and offset restoration match; no extra geometry production
correction retained. Keyboard avoidance is separately reported, and the probe
cannot establish zero offset writes or every interaction configuration.
[Transition strips, telemetry and bounded conclusions](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/originating-page-search-geometry.md).
The accepted iOS26.4 navigation-legibility limitation remains unchanged. No hard
edge workaround, frozen native transition or compensating offset is added.

The owner confirmed on 2026-10-28 that `Scaffold.resizeToAvoidBottomInset: false` resolves the originating ListView resize concern. This verifies the existing configurable Scaffold policy; its default and native AppBar collapse/restore remain unchanged. No search-specific keyboard compensation is introduced.


## Accepted amendment — iOS search dismissal before owner removal (2026-10-28)

**Approved by the owner, 2026-10-28.** Approval is scoped to the removal-only
handoff below, including cancellation, stale-completion protection and teardown.
No general queue, timer, second coordinator or ABI/publication change is approved.
This extends the
ADR-0023 preparation/start lifecycle only for an already-owned search surface on
a departing route. It does not approve a weaker generic transition guard, another
navigation coordinator, a replay queue, a timer, or publication/ABI-8 changes.

### Evidence and exact gap

The existing guard in `NativelyPageNavigation.projectPreparation` rejects the
actual Dart removal while the navigation controller's transition coordinator is
presenting `UISearchController` from `NativelyRouteViewController`. This is not a
route push/pop or the containing sheet's transition. Immediate pop, immediate
`isActive = false` then pop, and immediate nonanimated dismissal then pop failed
in the retained independent reference.

The [completion follow-up](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/search-removal-handoff.md)
establishes a supported native sequence on **26.4 and 27.0**: dismiss the owned
search controller and remove its page **from dismissal completion**. The observed
completion has no search presenter or navigation transition coordinator. This establishes the native handoff. The subsequent focused integration below
verifies page/sheet and keyboard-visible removal on both runtimes; it does not
establish complete accessibility, all cancellation gestures or all configurations.
Apple documents explicit dismissal completion after the presented controller's
`viewDidDisappear`; its search `didDismiss` delegate is not a completion guarantee
for explicit dismissal.

### Approved bounded semantics

1. Preserve complete side-effect-free batch validation. Resolve the exact
   departing page/sheet and its managed `NativelyAppBarSearch` through existing
   route/search association, not by class-name heuristics or any modal controller.
   Only a valid **removal-only suffix transaction** with no incoming routes may
   enter this handoff. All ordinary identity, revision, topology, root ownership,
   single active transaction and publication checks remain mandatory. An unrelated
   route/sheet transition, foreign presentation or conflicting request still fails.
2. In Phase B, reserve the **existing** navigation transaction; retain `before`,
   `desired`, route/results roots and callbacks under their existing lifetime
   rules. Preparation acceptance means accepted work, not native removal, logical
   stack commitment, release or success. Search dismissal starts only after the
   originating validated commit has unwound, using the existing preparation turn.
3. The existing transaction's `requestBegin`/`beginRequested` records BEGIN once.
   Do not emit `began`, pop/dismiss the route, promote the logical stack or release
   content until the owned search dismissal completes. This is the approved
   **deferred-start semantic**, not a second command queue. An exact duplicate
   must remain idempotent; a new transaction cannot occupy the active slot.
   BEGIN must reevaluate the current owned search surface: it may have opened or
   reopened after preparation or its earlier dismissal. Reuse an outstanding
   completion, or arrange the same post-commit dismissal handoff if none exists.
   Every accepted wait must own a completion or terminate through the existing
   failure path; preparation-time eligibility is not a lasting guarantee.
   This timing clarification (29 October 2026) implements the accepted removal-only
   semantics; it does not add a new scheduling stage or widen admission.
4. Use the existing search owner to dismiss its actual controller through public
   `dismiss(animated:completion:)`. If its current opening/closing transition
   needs to finish first, use that exact UIKit transition's completion; do not
   infer completion from keyboard visibility or schedule retries. Do not begin a
   competing route or sheet transition while UIKit still owns search presentation.
   At the handoff, recheck the same session, adapter, transaction, route and search
   identities, nil search presenter and the existing no-conflicting-transition
   invariant. Only then run the ordinary removal BEGIN path, including its
   existing observed settlement, acknowledgement and release guarantees.
5. Cancelling native search presentation/dismissal does **not** cancel the
   already-authorized route-removal intent. Once that transition finishes, dismiss
   the still-owned search surface explicitly if necessary, then use its completion.
   Do not reopen search or replay query/selection. If the actual owner changed,
   session reset/teardown retired it, or a safe completion cannot be established,
   make the stale completion inert and use existing rollback/fault/release rules;
   never report success or discard the request silently. Native route-pop/sheet
   cancellation after removal begins retains ADR-0023's existing terminal outcome.
6. Explicit dismissal must reconcile activity through the existing deduplicating
   search activity owner because UIKit need not send its automatic-dismissal
   delegate callback. Do not synthesize a close/open pair, editing or submission.
   Existing departing-route event authority and teardown continue to apply.
7. No new mutation, event, version, public API or publication admission is proposed.
   Dev/FFI use the same native owner. This changes when accepted native navigation
   may start, so the owner granted **scoped ADR-0023/0044 lifecycle approval** on
   2026-10-28 even with unchanged wire framing. No Dart readiness event or transport-success-as-settlement shortcut
   is introduced. Immediately preceding hosts continue to reject the overlapping
   preparation instead of accepting effects under incompatible semantics.

### Existing owners and justification

Existing abstractions inspected: `NavigationTransactionCommit`,
`NavigationTransactions`, `NativelyNavigationTransaction` (`beginRequested`),
`NativelyPageNavigation` preparation/control/retirement and
`NativelyAppBarSearch` association/delegates/teardown. Whole-Navigator retirement
in ADR-0025 does not implement this route-removal handoff. Incoming-route
preparation's existing overlay dismissal likewise runs only after admission.

Reason a new abstraction is necessary: **no new coordinator/service/queue is
proposed**. Extend the existing transaction's start eligibility and search
completion ownership. These bounded deferred-start semantics are owner-approved;
no general transition-waiting policy is admitted.

Ownership analysis:
- Dart owns: removal intent, committed stack, results State and structural layout.
- Natively owns: exact transaction correlation, valid batch admission, retained
  lifetime and safe search-to-route handoff; no logical success before observation.
- Native platform owns: search presentation, editing, dismissal completion and the
  subsequent page/sheet transition and its actual cancellation/settlement.
Platform requirement being satisfied: do not overlap UIKit search presentation
with removal of its presenter. Why existing ownership is insufficient: Phase-A
preparation rejects before the existing search owner can perform dismissal;
transport success can immediately queue BEGIN, and no current start condition
expresses search dismissal completion. Removing the guard or waiting only for a
search-activity boolean cannot establish the missing boundary.

### Approval and acceptance boundary

Owner approval: permit that exact existing-transaction deferred-start handoff
for removal-only page/sheet transactions. Do not generalize to push/replacement,
foreign modals or arbitrary transition waits. Before accepting the implementation,
run unchanged real Dart interrupted-opening/closing and keyboard-visible removal
on 26.4/27.0, cancellation and owner retirement, duplicate/stale completion and
rollback/fault tests, results/native identity and callback counts. Inspect recorded
transitions for stranded surfaces/keyboard/modal accessibility, plus surviving
route/focus and exact terminal/release correlation. The complete search slice and
Phase 15 remain open regardless of this amendment's approval.


### Implemented checkpoint — 2026-10-28

The approved handoff is implemented by the existing search and navigation
transaction owners. Exact opening/closing completion precedes explicit search
dismissal; only its completion permits ordinary route removal BEGIN. Cancellation
retains authorized removal intent; teardown/refused registration fails through
existing recovery, and stale completions cannot finish a later handoff. No ABI or
publication change and no weakening of unrelated transition admission.

Fresh: **29 focused native tests and ten actual Dart page/sheet removal cases per
runtime** on iOS 26.4 and 27.0, including actual software-keyboard editing removal,
opening/closing, programmatic cancellation, themes and current result callbacks.
Transition samples show sequential dismissal/removal with no stranded surface in
the inspected output. A discovered retained-results bounds-change failure was
corrected within the existing presentation-root invalidation owner; its regression
fails before the correction and the ten search plus seven shared presentation
tests pass afterward. Normal unsigned profile owner-target compilation passes.
Android full-Dart asynchronous TalkBack-focused row removal passes independently.
[Sources, counts, compact transitions, limitations and ownership](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/search-removal-handoff.md).

Actual VoiceOver, legacy-runtime execution and complete matched visual/motion
acceptance remain open. Controlled coordinator/programmatic cancellation is not
proof of every real interactive cancellation. Complete adaptive search is not
commit-ready and Phase 15 remains open. Accepted iOS 26.4 native navigation-title
legibility limitation and configurable Scaffold keyboard policy are unchanged.


### Remaining acceptance checkpoint — 2026-10-29

**Reproduction-audit qualification — 2026-10-29:** the original iOS 26.4 run
logged publication errors before result activation, but their precise real-host
trigger and connection to the missing callback remain unresolved. The earlier
checkpoint's resolved-diagnosis/supersession recommendation is withdrawn. The two
negative bootstrap checks deliberately withhold native acknowledgements; they
protect existing guards without proving ordinary-input reachability. The owner's
Documents recordings and two fresh iOS 26.4 application checks pass, including
mandatory keyboard submission and result activation. These passes do not erase
the historical failure or close full acceptance. No publication expansion,
results-disposal policy or ABI change is justified by this audit.
[Provenance, correlated timeline, driver corrections and current matrix](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/automated-reproduction-audit.md).
Actual VoiceOver, legacy execution and remaining matched motion acceptance remain
open. Complete search remains not commit-ready.

The reviewed removal-only timing correction remains closed. Fresh bounded
MDC/owner native comparisons and full-Dart iOS 26.4/27.0 results-input runs pass;
no new production or ownership change was established. Actual VoiceOver cannot
be executed in Simulator under Apple's documented testing requirements. Older
supported runtime execution and complete matched visual/motion acceptance remain
open, as does classification of one initial iOS application interaction failure.
[Detailed matrix, negative evidence and retained comparisons](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/acceptance-2026-10-29.md).

The owner's `resizeToAvoidBottomInset: false` verification uses existing Scaffold
policy; no default or search-specific compensation is changed. Complete adaptive
search is not declared commit-ready and Phase 15 remains open. This checkpoint
does not amend ABI 8, publication admission, native defaults or accepted native
limitations.


## Accepted amendment — release application results after completed dismissal (2026-10-29)

**Status: approved by the owner, 2026-10-29.** The owner approved completed-dismissal
disposal/fresh reopening, independent lifecycle capability/event, and the measured
empty retained root with bounded pending-release reconciliation. This supersedes
the earlier results-retention contract only. The
requested change is the application-subtree lifetime, not search navigation,
publication admission, editing policy or the native editor's lifetime.

### Replacement contract and compatibility

Retain the native search component, native results container, shared
`NativePresentationRoot` Element/native ID, association and last valid local
geometry. Mount application `results` only while the current native search
presentation requires it and a valid local environment exists. Unmount that
application branch after **completed native dismissal**, through ordinary child
reconciliation. Normal State disposal removes subtree-owned listeners/resources
exactly once. Reopening mounts fresh application State, even with the same widget
configuration, keys and unchanged bounds. Opening does not require a completed
public active notification first.

Do not unmount on close intent, keyboard disappearance, willDismiss, HIDING or a
cancelled dismissal that leaves search presented. A reversal that actually reaches
hidden is a completed close; a subsequent opening is fresh. A reversal that never
reaches hidden preserves the existing subtree. A presentation reversed before
public active completion must still release any application subtree it mounted.
If it was reversed before that subtree ever mounted, there is nothing to dispose.

This deliberately replaces the accepted guarantee of results State/native
**descendant** retention across completed close/reopen, including the existing
retention test. It does not replace native search/root identity. This accepted
disposal amendment originally added no retention option; the later owner-approved
query/retention amendment below now adds an explicit opt-in. Applications needing persistence keep query/data/controllers
outside the results subtree. App-owned controllers are never disposed by search;
existing platform clear/cancel query behavior is unchanged, with no extra reset.
Results disposal cannot collect data or widget configurations still referenced by
the page or elsewhere. A lazy 100,000-item list does not mean 100,000 mounted rows.

`isActive` and `onActiveChanged` retain their exact accepted completed-state,
equal-state deduplication and teardown semantics. They are **not** disposal
notifications. In particular, false need not fire for a reversed opening, and
application State need not already be disposed inside a false callback: disposal
occurs in the subsequent ordinary reconciliation turn. Reopening from that
callback must not cancel the completed old subtree's release.

### One internal lifecycle event; independent capability

Use the approved **results-lifecycle capability 1**, independently advertised as
`natively_<platform>_app_bar_search_results_lifecycle_version` (uint32-returning
symbol, for `ios` and `android`). Missing symbol/value 0 means absent; only value
1 is admitted by this amendment. Dev capability metadata uses the exact field
`appBarSearchResultsLifecycleVersion` with the same values. Carry this negotiated
fact alongside the existing capability context; it is not a measurement field.

New event **`searchResultsRequired`**, targeted at the live **AppBarSearch node**
(the same target as current searchEnvironment/activity registration), has exactly
one unsigned byte: `01` = the current native presentation requires application
results; `00` = native dismissal completed and those results may be released.
Reject other values, wrong length, trailing bytes or registration on another node
type. Node association, callback authority and retired-node filtering remain in
existing owners. This is internal, not an additional public callback/property.

Use existing registered event envelopes, copied payload ownership, ordered ingress
and engine scheduling in both transports. FFI payload is the single byte. Dev
carries the same byte payload through its existing binary-event representation;
normalization yields the same Uint8List and validation, not a JSON truthy value
or a second lifecycle interpretation. Register/allow the event in both native
validators. Events caused during a native commit are dispatched FIFO only after
successful commit and discarded if it fails, per RUNTIME_LIFECYCLE.

Keep existing search capability **1**, measurement v16 and its nested formats,
SEARCH_ACTIVE framing, NATE v3 and mutation/publication **ABI 8 unchanged**. Do not
upgrade search/measurement versions to imply this capability. New Dart search
admission requires existing search capability 1, this lifecycle capability 1 and
independent hidden release-publication capability 1 **before projecting/transporting
any search subtree** (ADR-0026 completed hidden cleanup amendment). An older host lacking
it fails explicitly as incompatible transport, not unavailable OS functionality;
non-search AppBars are unaffected. No silent fallback to retained results. An old
client on a new host continues its existing registered-event/retention contract;
the new event cannot require a Dart acknowledgement or change native presentation.
Dev and FFI must advertise only after implementing the same lifecycle semantics.
This scoped capability/event is approved; no additional wire allocation is admitted.

### Native production and ordering

Native owns this fact; it is not inferred from Dart open/close commands. Use the
existing search owner's callbacks and **one last-reported required boolean**,
initially false, independent of last-reported public activity. Deduplicate equal
required values, not whole lifecycle cycles. The exact live controller/view and
association must still match when a callback runs. No transition counter, epoch,
timer, command queue, per-frame replay or new coordinator is proposed.

| Native outcome | Internal results event | Public activity |
| --- | --- | --- |
| Start actual presentation, including native-field activation | Emit 01 before public active completion; mount when positive local bounds are available | Unchanged until genuine completion |
| Presentation completed active | Ensure required=true (also covers a supported nonanimated visible path) | Existing deduplicated true |
| Begin dismissal | No release; retain through native motion | Unchanged |
| Dismissal cancelled/reversed and still presented | No 00 | Existing actual-state semantics |
| Dismissal completed hidden, including an opening reversed before SHOWN | Emit 00 even if public activity was never true | Existing false only if previously true |
| Owner teardown | Retire ingress and use ordinary owner teardown, not a synthetic close/open pair | Silent detachment as already specified |

On Android use the current SearchView's transition listener: SHOWING/SHOWN require
results, HIDDEN permits release; HIDING does not. Check the emitting view is still
the current view and its actual transition state agrees before accepting a late
callback. Public SearchView completion, including nonanimated setVisible paths,
must feed the same owner; no direct inference from a requested hide.

On UIKit use the owned UISearchController's presentation delegate for actual
opening and completed dismissal, plus the **existing explicit dismissal completion**
used by owner removal. didPresent with actual isActive=false is neither proof of
active search nor a safe substitute for dismissal completion. Release only when
the current owned controller is inactive and presentation has relinquished it.
If an interrupted opening ends hidden without the ordinary dismissal delegate,
observe that exact public transition completion through the existing search owner
and verify the hidden outcome there. Cancellation leaving it presented cannot
release it. Do not poll or schedule a retry. Tests must demonstrate this terminal
path, rather than assume every reversal sends didDismiss.

Within an opening, emit 01 before any completion activity=true; environment may
already be cached or arrive subsequently. Within completed dismissal, emit 00
before any deduplicated activity=false. All callbacks for that native outcome
remain ordered; neither event synchronously builds/commits. A close callback may
request reopening without consuming or suppressing the completed release.

Android construction-theme reconstruction keeps its accepted exception: transfer
actual editing value/selection and the actual results-root view without disposing
results merely because the editor is replaced. Retire old listeners/completions
before replacement. Transfer the required fact from the actual destination:
SHOWING/SHOWN => required, HIDING/HIDDEN settled at hidden => completed release.
Do not emit a false/true pair for an active-to-active replacement. Ordinary hidden
theme/environment updates must not mount results. Preserve the approved IME
composition restart and keyboard-dismissed behavior; this amendment adds none.

### Dart reconciliation and the empty retained root

`_AppBarSearchElement` stores the required fact separately from cached environment
and public activity. Environment events only update validated local geometry;
they never authorize mounting. A delayed environment while hidden therefore
cannot remount content. Keep bounds deduplication and geometry caches unchanged.
On a later 01, mark dirty even when bounds are identical, using the latest cached
valid local geometry until the native container reports a real change. Before
first valid geometry, retain the existing empty reservation; do not invent size.

Represent a measured empty root as **environment present, content=null**. Extend
`NativePresentationRoot`'s current paired-null validation to the one-way rule:
content requires a positive finite environment; an environment may exist without
content. With environment but no content, its child is null and its dimensions
remain the actual cached container dimensions. With neither, it remains the
existing unmeasured empty reservation. Keep its key, Element, native ID,
isPresentationRoot role and constraint validation; do not zero measured geometry
to manufacture an event or replace the root. Navigation's wrapper continues to
supply its existing paired inputs and retain its publication/lease gates; this
change cannot admit navigation content before navigation's readiness boundary.

A completed-close boundary must survive coalescing: 00 then 01 before a rebuild
must **not** turn into a compatible update of old State. The existing search/root
reconciliation owner needs one pending-release fact, set by 00 and consumed when
it reconciles the old application child to null. In that ordinary build turn,
first reconcile the retained root with null content, then reconcile fresh content
if still required and measured. NativeControlElement.update already reconciles
its child through updateChild; use that path, not a manual State.dispose call or
a generic new lifecycle service. Repeated 00 does not dispose twice. Multiple
cycles before any child mounts create no fictitious State lifetimes. Consume the
pending release only after the old branch was actually detached; failed builds
must retain the remaining work under existing failure rules.

This small fact is forced by the requested fresh-State guarantee and existing
coalesced scheduling, not by an additional native interaction state machine.
The resulting ordinary diff retains the root and removes old descendants;
reopened descendants receive fresh IDs. Existing publication may retain inert
prior pixels under its approved rules; it must not restore logically removed
callbacks/accessibility authority. Do not wait for a new native acknowledgement
or add a results-ready protocol. Inspect reopening transitions for old pixels or
an unusable interval instead of declaring first-frame acceptance from unit tests.

### Replacement, asynchronous work and teardown

- Controller replacement is not a dismissal. Keep the current results lifetime,
  detach the previous controller listener, bind the current controller and preserve
  existing command-currentness checks. Lifecycle belongs to the search node, not
  a captured controller closure. Latest callbacks only; no duplicate edit/submit.
- Results-owned listeners are removed by normal dispose. Arbitrary application
  futures are not framework-cancelled: applications cancel subscriptions/check
  mounted and correlate asynchronous query work as usual. Late work for disposed
  State cannot mutate a new branch. Parent-owned data can legitimately supply the
  next mount; search neither clears it nor promises to free it.
- Removing search or its page/sheet retires events and disposes through existing
  lifecycle/navigation owners. Native route-release leases and the accepted
  removal-only handoff retain their precedence; this event cannot bypass release,
  change transaction settlement or dispose leased route content prematurely.
  Ordinary close cleanup and later owner teardown must not double-dispose.
- Stale native callbacks from retired Android controls, a removed search node or
  an old UIKit association are inert. Existing ordered ingress handles same-node
  environment delivery: it can update cached geometry, never release/activate
  content. No geometry-cache reset, new generation field or supersession policy.

### Approved implementation inventory

1. Characterize then replace retention expectations in
   `packages/natively_widgets/test/app_bar_search_test.dart`; add shared-root and
   navigation regression cases in `navigation_presentation_root_test.dart`.
2. Extend existing capability binding/context/admission in
   `packages/natively_ffi/lib/src/transport/bindings.dart`,
   `ffi_measurement_transport.dart`, `packages/natively_layout/lib/src/intrinsic_measurement.dart`
   and `packages/natively_widgets/lib/src/app_bar.dart`; carry the independent
   metadata through existing service/Dev capability owners without changing
   measurement record bytes or cache geometry semantics.
3. Implement event production in `NativelyAppBarSearch.swift` and
   `NativelyAppBarSearch.kt`; extend existing host event-registration validators.
   Export the capability beside existing search symbols in
   `NativelyMeasurementHost.swift` and `natively_android_jni.cpp`. Use the existing
   event bridge/Dev normalization; add malformed/order/compatibility tests there.
4. Update `packages/natively_widgets/lib/src/app_bar_search.dart` and
   `presentation_root.dart` using the retained root and ordinary child updates.
   Document changed public lifetime without changing constructors or signatures.
5. Add full-bootstrap checks in `packages/natively/test/bootstrap_test.dart`,
   focused native search tests and separate application acceptance fixtures;
   update FFI_ABI, NATIVE_HOSTS, SUPPORTED_SURFACE and lifecycle/API documentation
   only to the extent its implementation is verified.

### Required independent regressions and application acceptance

| Case | Required observation |
| --- | --- |
| Mount, close, reopen | No results before actual opening plus valid bounds; one mount/listener registration; completed close disposes once/removes listeners and native descendants; reopening gives fresh State/descendant IDs but identical search/editor/root IDs |
| Identical bounds; stale/hidden environment | Reopen works without a new environment event; delayed bounds, theme and parent rebuilds while hidden never mount results; root keeps valid dimensions |
| Opening immediately reversed | 01 then 00 releases any mounted content with no required public true/false callbacks; reversal before build creates no phantom disposal |
| Cancelled close; rapid reopen | Still-presented results retain State; actually completed close then reopen, including both events before one flush and reopening inside onActiveChanged(false), disposes old State once before fresh mount |
| Async results; controller changes | Loading/populated/empty updates during activity; completion during/after close; current controller/callback only; detached listeners gone, disposed State cannot affect reopened descendants; no additional query reset |
| Owner removal/teardown | Page/sheet removal while opening, editing and closing uses reviewed handoff/release rules; no stranded surface, focus/modal authority, stale callback or duplicate dispose |
| Android theme reconstruction | Closed stays empty; active preserves State/root/query/selection; HIDING settled hidden releases once; old editor/animation events cannot close or remount the replacement |
| Protocol and scheduling | Capability absent/unknown fails before search projection in Dev/FFI; ordinary AppBars unaffected; exact 00/01 payloads; malformed/wrong-node events fail; FIFO and failed-commit event discard preserved |
| Shared presentation root | Measured empty content keeps geometry/root ID; content without environment still fails; navigation's unmeasured/readiness/publication and constraint tests unchanged |

Run actual separate Dart application flows on Android and iOS 26.4/27.0 using
native field activation and controller.open, close/reopen, software keyboard,
query submission, interactive/disabled results and asynchronous updates. Observe
State/listener counts and native root/descendant identity; inspect opening,
completed/cancelled dismissal and rapid reopening output, not just settled trees.
Check accessibility focus after result removal and reopening under existing native
ownership. Reuse unaffected evidence, but previous retention tests/visual flows
do not prove this new lifetime. Actual VoiceOver/older-runtime execution gaps
remain explicit; no physical-device authorization is part of this proposal.

### Approval boundary, ownership and evidence status

Owner decisions approved (2026-10-29): (1) replace retained application results with the
above completed-dismissal disposal/fresh-reopen default; (2) admit the independent
results-lifecycle capability 1 and exact internal event; (3) allow measured empty
content in the existing shared root, with unchanged navigation gates, and the
bounded pending-release fact needed for coalesced close/reopen. Implementation is authorized within these three scoped decisions.

Existing abstractions inspected: `_AppBarSearchElement`, NativeControlElement's
updateChild reconciliation, NativePresentationRoot, current native search
delegates/transition listeners/theme retirement/removal completion, existing
capability/event transports, runtime ordered ingress and ADR-0025/0026 leases.
Reason a new abstraction is necessary: no new service/class/coordinator is needed;
the internal signal is necessary because public activity suppresses equal states
and geometry suppresses unchanged bounds. Neither is a results-lifetime boundary.

Ownership analysis:
- Dart owns: application results composition/State, external data/controllers and
  structural layout; normal subtree lifecycle releases its own resources.
- Natively owns: native-to-framework lifetime translation, event authority,
  retained root identity, reconciliation and existing validated publication.
- Native platform owns: actual search presentation/dismissal/cancellation,
  editing, keyboard, accessibility and theme-specific control construction.
Platform requirement being satisfied: retain content through native dismissal;
release after actual completion, not after keyboard disappearance or close intent.
Why existing ownership is insufficient: current bounds-driven mounting and public
activity deduplication deliberately implement retention and cannot express all
opening/reversal/close/reopen outcomes. This is a requested lifecycle compatibility
change, not a workaround for a native transition defect.

Flutter API verified: reuse this ADR's existing search API audit; this amendment
adds no Flutter-like constructor/property. Flutter baseline: pinned 3.47.2.
Intentional deviations: AppBarSearch/controller and this disposal contract are
Natively extensions; no equivalence to Flutter SearchDelegate disposal is claimed.

Implementation checkpoint (2026-10-29): the approved lifecycle event/capability,
measured empty root, per-lifetime envelope, unopened same-slot normalization and
[completed hidden cleanup](0026-coherent-native-replacement-publication.md#accepted-amendment--completed-hidden-search-results-cleanup-2026-10-29)
are implemented through existing owners. Independent release capability 1 gates
admission; ABI 8 framing remains unchanged. Native validators revalidate a bounded
release-only proof rather than treating a detached root as drawable.

Fresh full-bootstrap phase tests cover reopening before OPEN, between OPEN/STAGE
and STAGE/PUBLISH on both platform contexts. Native tests validate actual removal,
abort/recovery and stale authority on iOS 26.4/27.0 and Android. Full Dart applications
pass normal/reversed-opening close, repeated and rapid reopening, controller
replacement and page/sheet removal on all three environments. iOS native tests
independently prove registry deletion; Android application checks inspect it too.

The earlier iOS missing disposal counter was a cleanup rejection after real Dart
disposal. The bounded release proof resolves that demonstrated failure. A separate
scene-less native-unit reversal was unsuitable for the asserted UIKit lifecycle.
The replacement real-scene Runner regression passes on iOS 26.4/27.0, including
actual hidden completion, native cleanup, fresh reopening and stale completion.
Cleanup-specific scoped-retirement protection also passes on both native hosts.
See the [focused review follow-up](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/results-lifecycle/focused-review-followup.md). Actual
VoiceOver, older-runtime execution and full search visual/motion acceptance remain
open. See the [implementation report and fresh/reused matrix](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/results-lifecycle-implementation.md).
The disposal correction has targeted passing application evidence; this does not
establish complete adaptive-search commit readiness or Phase 15 completion.

The [historical publication failure](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/automated-reproduction-audit.md)
remains unresolved and does not justify supersession. Preserve all ABI 8 guards,
exact-PUBLISHED promotion and failure/abort behavior. Test ordinary unmounting
through actual bootstrap/materialization/publication; if it encounters a
restriction, retain the exact valid-input reproduction and seek its own decision.
Do not suppress it or silently expand this amendment. Complete adaptive search
and Phase 15 remain open.

## Accepted amendment — optional application results retention and query composition (2026-10-29)

**Status: owner approved and implemented experimentally — 2026-10-29.** Approval covers exactly one of `results`
or `resultsBuilder(context, query)`, `retainResultsOnClose` defaulting to false,
the nullable `results` field compatibility change, and the query-delivery, hidden-
update, retained-State and irreversible-cleanup rules below. Focused query/retention, actual publication and Android/iOS application checks pass;
[the implementation report](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/query-retention-implementation.md)
distinguishes fresh validation, reused disposal evidence and remaining acceptance.
This is not complete adaptive-search acceptance. Completed-
dismissal disposal and the two closed focused-review items remain unchanged;
[their evidence](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/results-lifecycle/focused-review-followup.md)
is reused without rerunning them. This replaces the earlier retention-only
proposal, not the accepted disposal/event/publication contracts.

### Exact public composition API

Implemented complete constructor (existing parameter types and callback meanings are
preserved):

```dart
const AppBarSearch({
  required this.controller,
  this.results,
  this.resultsBuilder,
  this.retainResultsOnClose = false,
  this.hintText,
  this.queryTextStyle,
  this.onChanged,
  this.onSubmitted,
  this.onActiveChanged,
}) : assert((results == null) != (resultsBuilder == null));

final AppBarSearchController controller;
final Widget? results;
final Widget Function(BuildContext context, String query)? resultsBuilder;
final bool retainResultsOnClose;
final String? hintText;
final TextStyle? queryTextStyle;
final ValueChanged<String>? onChanged;
final ValueChanged<String>? onSubmitted;
final ValueChanged<bool>? onActiveChanged;
```

Exactly one of `results` and `resultsBuilder` is required. Supplying both or neither
is an argument error, not precedence, an empty fallback or a capability error.
Keep const construction and the early assertion; also validate in the existing
search admission/projection path in all build modes, before feature effects.
The builder returns one non-null Widget; exceptions follow ordinary build-error
handling, not an empty-results substitution.

- `results` keeps the existing direct-widget composition. There is no automatic
  query injection into an arbitrary Widget, and no implicit application listener.
  Existing manually reactive results continue working; adopting the builder is
  the path that removes that plumbing.
- `resultsBuilder` receives the current delivered query as immutable widget
  configuration, without an application controller subscription. It runs during
  ordinary framework building, never inside a native delegate/transport callback.
  It may run again for the same query; it must not start requests or mutate the
  controller as a build side effect. No call-per-keystroke/count guarantee exists.
- Its context is **inside** the measured results presentation root's MediaQuery
  and Directionality, with the application's inherited ancestors. It must not be
  the originating page's context with the wrong local geometry. Ordinary inherited
  dependencies registered by the builder participate in normal rebuilding.
- No public typedef, results widget, enum, new controller, suggestions/results mode
  or submission-only mode is needed. One boolean expresses the two lifetime policies.

Existing `AppBarSearch(controller: c, results: widget)` calls, including const
configurations, remain source-compatible and keep default disposal. There is one
explicit source compatibility consequence: the public `results` field changes
from `Widget` to `Widget?`, because builder configurations have no direct widget.
Code reading that field as non-null must check it or migrate to the chosen source;
there is no throwing getter or synthetic empty widget concealing this distinction.
The current repository's only production read is the shared search composition
owner. This type change is explicitly owner-approved, not silently classified
as additive. All other existing fields, controller methods, styles and callbacks
remain unchanged. Both additions are experimental after the focused validation below.

**Migration examples — implemented experimental API:**

```dart
// Existing direct composition remains valid. It receives no injected query.
AppBarSearch(
  controller: controller,
  results: const RecentDocuments(),
)

// Automatic query configuration, disposal after completed close by default.
AppBarSearch(
  controller: controller,
  resultsBuilder: (context, query) => SearchResults(query: query),
)

// Same query delivery, but reuse compatible results State across close/reopen.
AppBarSearch(
  controller: controller,
  retainResultsOnClose: true,
  resultsBuilder: (context, query) => SearchResults(query: query),
)
```

The builder only supplies a dedicated results widget's configuration. It does not
own an alternate subtree, renderer or route. A new closure or builder invocation
is not a results lifetime. Updating the content source, builder or query uses the
same reconciliation slot: compatible returned type/key preserves State and native
identity; an intentionally different type/key has ordinary replacement semantics.
Do not key results by query unless the application intentionally wants replacement.

### Automatic query observation and callback ordering

Extend the listener already bound by `_AppBarSearchElement._bindController`.
Observe the controller's complete editing value for existing editor transport,
but compare **text** for results configuration. Keep a last-observed text and the
last query delivered to the mounted results configuration in that existing owner;
these are rebuild inputs, not another lifecycle state machine or event queue.
The controller remains the current query source; do not maintain a second editor
value or replay a captured query to the platform. The query-delivery rules below
apply to builder composition; direct results retain their existing application-
managed reactivity. Query-only notifications must not rebuild direct content merely
because this optional builder API exists.

| Input | Proposed results behavior and unchanged callback contract |
| --- | --- |
| Initial query, including changes before first opening | First actual results mount uses the bound controller's current text, not an empty-string default or construction-time snapshot |
| Native edit changes text | Existing edit adoption updates controller/value first; mark query composition dirty when native results are required; current user `onChanged` runs once under its existing rule; builder runs later in normal rebuild |
| Native selection/composition-only change | Preserve the full native editing value and normal controller notifications, but no results invalidation solely for that change when text is unchanged |
| Composing edit changes text | Deliver the actual current text, including composing text; expose no separate composition/selection input and perform no normalization/debounce |
| Programmatic text/value/clear | Use existing editor diff/origin rules and the same text comparison; update needed results automatically, without synthesizing user `onChanged`, activity or submission callbacks |
| Clear/cancel from native UI | Deliver actual reported text changes; preserve UIKit/Android's existing different clear/retain behavior; no additional reset on close/reopen |
| Submission | Call current `onSubmitted` once with the native submitted query through the existing path; submission alone neither clears the query, starts another results lifetime nor forces a duplicate query rebuild |
| Several text changes before build | Normal dirty-work coalescing delivers the latest accepted controller text; no guarantee to build every intermediate query; callback ingress retains its existing order |
| Controller replacement | Detach the old listener, bind the new controller once; when results are required deliver its current text through compatible reconciliation; while hidden retain the previously delivered query until resumption; no implicit lifetime/activity change |
| Callback replacement/removal | Continue invoking only current callbacks; results observation does not add application callback invocations |

Results invalidation must **not** be suppressed by `_handlingEdit`: that existing
flag prevents echoing native edits, not delivery of their query to application
content. Conversely, a builder-driven rebuild cannot mark an unchanged native
editing value authoritative again. If an application callback synchronously
changes the query, ordinary rebuilding reads the latest accepted value. Existing
text-input interaction ownership and echo protections still apply.

### Hidden query delivery and native lifecycle boundary

`searchResultsRequired` remains the exact native presentation requirement, not
public activity. Existing native production is reused: Android SHOWING/SHOWN
requires results; actual HIDDEN permits release; UIKit's existing opening and
verified completed-dismissal owner supplies the corresponding requirement.
The independent, deduplicated public `isActive`/`onActiveChanged` meanings do not
change. Keyboard disappearance and a close request supply neither suspension nor
release authority.

1. While the native requirement is true, including opening and an unfinished
   dismissal, text changes can rebuild results with the latest query. With valid
   environment, first mount uses the current text. Without it, wait for existing
   environment delivery; do not fabricate dimensions or a results-ready protocol.
2. On confirmed completed-hidden requirement false, default policy records the
   existing irreversible release and ordinary reconciliation disposes results.
   Retention true keeps an existing results branch, but **suspends framework-managed
   query delivery**. It records no release for that close.
3. Hidden controller edits still update the controller and existing native desired
   state as appropriate. They do not dirty the results branch merely for query
   delivery. Preserve its last-delivered query. Do not invoke the builder with a
   new query just because a hidden geometry, theme, parent configuration or inherited
   dependency rebuild happens; such ordinary rebuilds may invoke it with that
   last-delivered query. Retention is not a blanket rebuild freeze.
4. The next actual requirement true resumes delivery immediately through normal
   dirty work, even with unchanged bounds, the same key and no public activity
   change. Read the current controller text once building and update the compatible
   retained widget, or mount fresh if none exists. No geometry-cache reset.

If requirement true/false/true coalesces before one build, use the final required
state and latest query for delivery, while preserving any earlier default-policy
release fact: dispose the old lifetime before mounting fresh. With retention true
throughout, there is no release fact and the existing lifetime is reused. If
opening reverses and **actually** finishes hidden before public active completion,
false still suspends/releases any mounted branch; if no branch mounted there is
no phantom disposal. A cancelled dismissal that stays presented supplies no false
and therefore neither suspends query delivery nor releases State. Reopening during
an unfinished dismissal without completed hidden keeps the same lifetime.

Stale environment delivery cannot mount absent hidden content, resume query
delivery or cancel cleanup. Android construction-theme reconstruction while
active preserves results and query delivery; while hidden it cannot remount or
resume them. Retired editor events retain existing filtering. Native controls,
results container, measured presentation root and root ID stay retained in both
policies. Native presentation/keyboard behavior is unaffected.

This is specifically suspension of **framework-managed query-driven updates**.
Application-owned streams, timers, subscriptions, futures and explicit setState
can still update hidden retained State. A builder that deliberately reads the
controller instead of its query parameter bypasses this convenience contract;
the framework does not intercept arbitrary application reads or work.

### Retention changes, reconciliation and cleanup

Use the latest configuration **already accepted by the Element** when it processes
an event or configuration update. A setState merely scheduled in application code
has not yet changed that configuration. A release fact is irreversible when recorded,
before State.dispose or publication OPEN; later enabling retention cannot undo it.

| Ordering | Required outcome |
| --- | --- |
| Initially hidden, either policy | Keep an empty measured root; cached bounds/query and retention true cannot mount results |
| Completed dismissal with false | Record release, ordinarily dispose exactly once, validate cleanup of the exact retired envelope |
| Completed dismissal with true | Retain mounted State/descendants and last-delivered query; preserve completion authority for later hidden release |
| false → true while active/dismissing, before release | Subsequent completed dismissal retains the existing lifetime |
| true → false while active/dismissing | Preserve results through native dismissal; release only at actual completion |
| true → false already hidden | Release existing retained results with completed-dismissal authority; do not wait for another active/false public callback |
| false → true after release fact/disposal | Finish cleanup; never cancel, revive or mount hidden results; next requirement mounts fresh |
| Repeated hidden toggles | Release cannot be undone or duplicated; absent results cannot be retained retroactively |
| Reopen before OPEN | Preserve pending release; use the accepted same-slot normalization where eligible; old State disposes before fresh State |
| Reopen between OPEN/STAGE/PUBLISH or after cleanup | Existing phase-safe reconciliation preserves fresh descendants and old cleanup's exact authority; no delay of native activation or consumption of a later lifetime's dismissal |
| Owner/search/page/sheet removal, either policy | Existing teardown/removal handoff disposes mounted results once, retires listeners/completions and does not keep a dismissed native surface attached |

Changing policy inside `onActiveChanged(false)` can arrive after internal release
was recorded; that callback is not a disposal-completion or release-cancellation
API. Controller replacement is not a lifetime boundary. Compatible returned widget
State sees its latest configuration before didUpdateWidget, as elsewhere. Application
key/type changes still undergo ordinary reconciliation, including while retained.

Reuse `NativePresentationRoot`, its measured-empty representation, the transparent
per-lifetime DecoratedBox envelope, pending release and ordinary `updateChild`.
A small private StatelessWidget inside that envelope may adapt direct/builder
composition so the callback receives the correct presentation-local context. It
adds no native view or separate lifecycle owner; keep that adapter stable across
source/query changes. No synthetic TextButton-like adapter, new public base class
or alternate reconciliation path is needed.

Native completion authority covers the exact lifetime envelope; OPEN captures and
revalidates current descendants, not a frozen dismissal-time child list. Hidden
ordinary updates remain under the accepted guards. Neither retention nor builder
composition adds detached drawable evidence, supersession, entry/exit scope,
lease exceptions or broader replacement authority. Only exact PUBLISHED promotes
the baseline. Failure/abort must preserve the old projection and permit recovery.
If a valid proposed composition exposes a restriction, retain its reproduction and
seek the exact separate decision. The historical automated/ordinary-Column failure
remains unresolved; these examples and this proposal do not establish its resolution.

### Example adapted to the owner's SearchResults structure

**Experimental API example.** Replace the results widget's controller parameter and
manual listener with query configuration. The owner example itself is not edited.
Its image/row styling can remain inside a dedicated row widget; this abbreviated
example shows filtering and State ownership rather than changing those visuals.

```dart
AppBarSearch(
  controller: controller,
  retainResultsOnClose: true,
  resultsBuilder: (context, query) => SearchResults(query: query),
)

class SearchResults extends StatefulWidget {
  const SearchResults({required this.query, super.key});

  final String query;

  @override
  State<SearchResults> createState() => _SearchResultsState();
}

class _SearchResultsState extends State<SearchResults> {
  final _allItems = List<String>.generate(100000, (index) => 'Item $index');
  late List<String> _filtered;

  @override
  void initState() {
    super.initState();
    _filter();
  }

  @override
  void didUpdateWidget(SearchResults oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query) _filter();
  }

  void _filter() {
    final query = widget.query.toLowerCase();
    _filtered = _allItems
        .where((title) => title.toLowerCase().contains(query))
        .toList();
  }

  @override
  Widget build(BuildContext context) => Scrollbar(
    child: ListView.builder(
      itemCount: _filtered.length,
      itemBuilder: (context, index) => _SearchResultRow(title: _filtered[index]),
    ),
  );
}

class _SearchResultRow extends StatelessWidget {
  const _SearchResultRow({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => Text(title);
}
```

No controller addListener/removeListener is needed just to obtain query changes.
`didUpdateWidget` is already followed by build, so filtering there needs no extra
setState. Filtering starts with the actual initial query. A stable type/key retains
this State and compatible list/row identity across query updates and retained
close/reopen; it does not promise that filtered-out rows stay mounted or force a
scroll position beyond the new valid extent. No query-dependent key is added.
With the default false policy the State disposes after native dismissal and is
fresh on reopening. Retention keeps the data above alive; 100,000 data items still
do not imply 100,000 mounted native rows. Resource-owning State must perform its
normal cleanup in dispose under either policy when actually unmounted.

### Asynchronous results example and resource responsibility

**Experimental API example.** `load` is an application service, not a new framework
API. Start work in initState/query-or-service changes, not on every build. A future
identity check prevents an older query's completion overwriting newer results:

```dart
AppBarSearch(
  controller: controller,
  retainResultsOnClose: true,
  resultsBuilder: (context, query) => AsyncDocumentResults(
    query: query,
    load: repository.findDocuments,
  ),
)

class AsyncDocumentResults extends StatefulWidget {
  const AsyncDocumentResults({
    required this.query,
    required this.load,
    super.key,
  });

  final String query;
  final Future<List<String>> Function(String query) load;

  @override
  State<AsyncDocumentResults> createState() => _AsyncDocumentResultsState();
}

class _AsyncDocumentResultsState extends State<AsyncDocumentResults> {
  Future<List<String>>? _request;
  List<String> _items = const [];
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _startRequest();
  }

  @override
  void didUpdateWidget(AsyncDocumentResults oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query || oldWidget.load != widget.load) {
      _startRequest();
    }
  }

  void _startRequest() {
    final query = widget.query;
    final request = Future<List<String>>.sync(() => widget.load(query));
    _request = request;
    _loading = true;
    _error = null;

    request.then<void>((items) {
      if (!mounted || !identical(_request, request) || widget.query != query) {
        return;
      }
      setState(() {
        _items = items;
        _loading = false;
      });
    }, onError: (Object error, StackTrace stack) {
      if (!mounted || !identical(_request, request) || widget.query != query) {
        return;
      }
      setState(() {
        _error = error;
        _loading = false;
      });
    });
  }

  @override
  void dispose() {
    _request = null;
    // Cancel owned subscriptions or cancellable service work here, if any.
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Text('Loading documents');
    if (_error != null) return const Text('Unable to load documents');
    if (_items.isEmpty) return const Text('No documents');
    return ListView.builder(
      itemCount: _items.length,
      itemBuilder: (context, index) => _SearchResultRow(title: _items[index]),
    );
  }
}
```

The checks ignore stale completions; they do not cancel a Future or network work.
A retained hidden State may finish a request and call setState while hidden. New
framework-managed query configuration is suspended then, so another query's
request starts on resumption, unless application-owned logic starts it itself.
Repeated builds for an unchanged query/service do not start another request.
Applications needing caching, cancellation or pausing supply that behavior and
release owned resources in dispose. Controllers, externally retained data and
caches remain application-owned and are not cleared. Disposal cannot guarantee
collection of objects still referenced elsewhere. This example is not evidence
that every loading/removal composition bypasses existing publication restrictions.

### Capabilities, compatibility and bounded implementation plan

No new native property, event, wire field, mutation, capability value or ABI version
is introduced. Both APIs are Dart composition/lifetime policy over the existing
search capability 1, results-lifecycle capability 1 and completed-hidden-release
capability 1, independently negotiated identically in Dev/FFI. Retention true must
not bypass incompatible hosts because disabling it/owner removal needs cleanup.
`searchResultsRequired`, environment bytes, native editor events and ABI 8 remain
unchanged. OS availability is distinct from protocol compatibility; reuse existing
declared native search mappings and no-ops without claiming new runtime evidence.

Implementation inventory and validation plan (fresh results versus reused evidence
are recorded in the linked report):

1. `packages/natively_widgets/lib/src/app_bar_search.dart`: constructor validation,
   fields/docs; extend existing bound listener and rebuild inputs, policy decision,
   sticky release and retained-child selection. Add only the private composition
   adapter needed for presentation-local BuildContext. No new native owner.
2. `packages/natively_widgets/test/app_bar_search_test.dart`: both content sources,
   neither/both rejection in all admission modes; initial/native/programmatic query,
   clear/submit callback counts, selection/composition-only exclusion, coalescing,
   callback/controller replacement, listener registration/removal and correct local
   inherited context. Compatible type/key State, native IDs and didUpdateWidget
   see the latest delivered query, without restarting a lifetime per builder call.
3. Same tests: actual disposal/listener counts; hidden retained query changes cause
   no query-only rebuild/request, unrelated hidden rebuilds use last-delivered query;
   requirement true delivers latest text with identical bounds/public activity;
   cancelled dismissal, reversed opening, false/true coalescing, all policy changes,
   sticky release, stale environment/editor callbacks, Android theme reconstruction
   and owner teardown. Test async out-of-order success/failure and late completions.
4. `packages/natively/test/bootstrap_test.dart`: actual resolver for default and
   retained branches, hidden updates then disabling; before-OPEN normalization,
   OPEN/STAGE/PUBLISH rapid reopening, stale ack, abort/recovery, retirement lease
   protection and no orphaned fresh IDs against unchanged native validators.
   Keep historical failures visible and separate.
5. Existing native tests: verify unchanged required-event ordering, active/hidden
   theme replacement and exact hidden-envelope release authority after legitimate
   retained updates. Do not presume native production changes are necessary.
6. Separate full-Dart Android and iOS 26.4/27.0 application fixtures: real edits and
   programmatic updates, clear/submit/current callbacks, normal/cancelled/reversed
   dismissal, retained and fresh identical-key reopening, query changes while hidden,
   policy/controller/theme changes and page/sheet removal. Observe disposal/listeners,
   retained root/editor versus descendant identities, actual native cleanup, query
   catch-up and async results; inspect transitions for stale/stranded content.
7. Dev/FFI negotiation/event parity and content-independent native bytes; update API,
   lifecycle and supported-surface documentation only after affected checks pass.

Expected results come from explicit lifecycle/query invariants and independent
native completion observations, not implementation-generated counters/answers.
Reuse completed disposal/lease/scene-harness evidence where unchanged; run only
checks affected by these additions. Real VoiceOver, older-runtime
execution, live Dev and complete matched visual/motion acceptance remain separately
open/unavailable as recorded in the existing matrix. These focused tests do not establish complete adaptive-search/Phase 15 acceptance.

### API-fidelity check, ownership and recorded approval

Fresh source audit used Flutter tag **3.47.2**, revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`, from the local Flutter Git object,
**not** the installed working SDK (3.47.6). Pinned
[`material/search.dart`](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/search.dart)
shows `SearchDelegate.query`, framework-owned listening/rebuilding, and
`buildSuggestions`/`buildResults` reading current query. Its suggestions contract
requires updates with query changes and its results builder may repeat for the
same query. This supports removing mandatory application listener plumbing, not
copying Flutter's route, rendering, selection or suggestions/results-mode design.
`showSearch.maintainState` controls an inactive route, not preservation after
completed search dismissal; it is not this retention policy. Flutter's private
listener also observes editing-value notifications; this amendment intentionally
restricts automatic query invalidation to changed text. No new API equivalence or
Flutter public API is admitted. Reuse the existing complete AppBar/search audit.

| Affected public surface | Classification in this revision |
| --- | --- |
| controller, hintText, queryTextStyle and existing three callbacks | Existing experimental contract unchanged; not newly admitted |
| direct results | Existing experimental composition retained; nullable field change explicitly approved |
| resultsBuilder | Implemented experimental Natively extension; focused validation passed |
| retainResultsOnClose | Implemented experimental Natively extension, false default; focused validation passed |
| AppBarSearchController constructors/value/text/selection/composing/clear/open/close/activity/attachment/dispose | Existing declared semantics unchanged; no new listener responsibility for builder users |
| Flutter SearchDelegate/showSearch/maintainState/suggestions mode | Semantic reference only; no source or behavioral equivalence claim |

Existing abstractions inspected:

- `packages/natively_widgets/lib/src/app_bar_search.dart`: AppBarSearch/its Element,
  existing controller binding/listener, native edit
  adoption and text-input echo suppression.
- `packages/natively_widgets/lib/src/presentation_root.dart`: retained root and
  local MediaQuery/Directionality; ordinary StatelessWidget composition, updateChild
  and compatible State/widget/key reconciliation in `natively_framework`.
- Native results-required/completion owners, pending release, lifetime envelope,
  hidden-cleanup authority, retirement leases and exact-PUBLISHED promotion.

Reason a new abstraction is necessary:

- No new service, scheduling, native, transport or lifecycle abstraction is needed.
  A private composition widget is justified only to evaluate the optional callback
  inside the existing presentation-local inherited context. It shares the same
  slot for direct and builder content and owns no lifetime or native view.

Ownership analysis:

- Dart owns: retention choice, results configuration/State, explicit application
  query intent, async work and resources/data/controllers, structural layout.
- Natively owns: observing its already-bound controller, text-only invalidation,
  last-delivered query during hidden retention, lifecycle-policy translation,
  ordinary reconciliation and validated exact-lifetime cleanup.
- Native platform owns: editing/selection/composition, presentation, dismissal/
  cancellation, keyboard, accessibility, native controls and motion in both policies.

Platform requirement being satisfied: results remain available through native
presentation/dismissal; only actual completed dismissal permits hidden cleanup.
Why existing ownership is insufficient: existing owners are sufficient internally;
current public composition requires application query-listener plumbing and offers
only disposal. The missing change is explicit Dart composition/retention semantics,
not another native coordination mechanism.

Flutter API verified: relevant SearchDelegate/showSearch semantics at pinned 3.47.2;
existing complete AppBar audit reused. Intentional deviations: Natively builder
query argument, text-only invalidation, native editing/presentation and optional
application-results retention; no Flutter rendering/navigation equivalence.

**Approval recorded — 2026-10-29:** the exact mutually exclusive `results`/`resultsBuilder`
constructor and `results` nullability compatibility change; automatic text-only
query delivery with presentation-local context and compatible reconciliation;
`retainResultsOnClose = false` with completed-hidden query suspension/resumption,
mounted policy changes and irreversible cleanup as specified. The Dart API and composition policy are implemented within this approval. No new
capability/wire or publication extension was needed or introduced.

## Accepted amendment — explicit app-bar search placement (2026-10-30)

**Status: implemented experimental; bounded acceptance recorded below. Owner approval recorded 2026-10-30:**
The owner approves `AppBarSearchPlacement`, its independent capability and v17
fitting extension below, including native-constrained compact heading visibility
and the Android integrated medium/large subtitle-only exclusion. Existing automatic
placement remains the default; native controls and lifecycle owners remain retained.
No unrelated architecture, publication or scheduling changes are approved.

The owner requires preservation of the current default and an explicit developer
choice. This supersedes the brief candidate that changed all iOS attachments to
integrated placement. The implemented option changes only explicit requests.

### Existing configuration and smallest API

The complete current AppBarSearch constructor, controller and AppBar association
were inspected. `hintText`, `queryTextStyle`, controller activity and results
policies do not select entry placement. AppBar title alignment is unrelated.
There is no existing public placement option to reuse. Do not overload styling,
`open()` or `retainResultsOnClose` to express this intent.

Approved addition to AppBarSearch:

```dart
enum AppBarSearchPlacement { automatic, appBar }

// Additional constructor parameter and immutable property:
// this.placement = AppBarSearchPlacement.automatic
// final AppBarSearchPlacement placement;
```

A two-value enum names the shared intent without exposing a UIKit enum or
promising identical active layouts.
It is a configuration value on the existing search owner, not a new widget,
controller, rendering abstraction or lifetime policy. No pixel position or field
width is promised. This is a Natively extension, not a Flutter placement API.

Existing calls preserve their behavior without modification:

```dart
AppBar(
  title: const Text('Documents'),
  search: AppBarSearch(
    controller: searchController,
    resultsBuilder: (context, query) => DocumentResults(query: query),
  ),
)
```

Explicit app-bar preference (title/subtitle are forwarded to native components;
compact visibility remains native-constrained as specified below):

```dart
AppBar(
  title: const Text('Documents'),
  subtitle: const Text('Personal workspace'),
  search: AppBarSearch(
    controller: searchController,
    placement: AppBarSearchPlacement.appBar,
    retainResultsOnClose: true,
    resultsBuilder: (context, query) => DocumentResults(query: query),
    onSubmitted: submitSearch,
  ),
)
```

`DocumentResults` is a dedicated application widget class taking query
configuration. Exactly one results source remains required. Retention is optional
and independent of placement; its default remains false.

### Native meaning of each choice

| Choice | Android MDC 1.14.0 Expressive | iOS |
| --- | --- | --- |
| `automatic` (default) | Preserve current native search-entry toolbar row within the AppBar assembly, separate from the title/subtitle/leading/actions row. | Preserve existing automatic UINavigationItem placement and native bottom-toolbar-integration default. UIKit chooses realized placement on iPhone/iPad. It is not a guarantee of bottom placement. |
| `appBar` | Put the existing Expressive SearchBar in the primary native MaterialToolbar alongside native navigation/menu items; open the same contained SearchView. Forward requested title/subtitle to the native Toolbar and, for medium/large, its native CollapsingToolbarLayout title owner. Compact visibility is native-constrained; see the explicit coexistence contract below. No blanket title/subtitle rejection is admitted. | On 26+, request `.integrated` and opt out of bottom-toolbar integration using the public UINavigationItem properties. UIKit may realize a field or button and owns active adaptation. On supported 16–25, request native `.stacked` placement; no bottom-integration property invocation. The older mapping uses public API availability; its execution remains owner-deferred, not runtime-accepted by this review. |

In **both** choices: Android opens its existing themed contained SearchView in the
route presentation region; iOS opens the same UISearchController with its current
results controller/presentation context. Native editing, keyboard, dismissal and
transitions remain native-owned. Dismissal returns to the chosen idle native
entry, with no synthetic activity callback, query reset or results-ready protocol.
Neither choice changes essential results access, submission or current callbacks.

### Android mapping and bounded coexistence contract — revised 2026-10-30

**Accepted contract: no blanket title/subtitle restriction; exclude only
subtitle-only medium/large Android appBar placement.** The
[first probe](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/appbar-placement-2026-10-30/README.md)
used an incomplete container and ALWAYS action. The
[documented-container follow-up](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/appbar-placement-2026-10-30/android-integrated-followup/README.md)
uses AppBarLayout, native style-supplied placement/margins, IF_ROOM and native
leading. Native compact titles/subtitles fit at 840 dp but receive zero width at
360 dp in that fixture. Medium/large have their own expanded native title area.
Neither MATCH_PARENT (which is in MDC's example) nor these measurements establishes
a universal prohibition. The pinned TopAppBar guide explicitly describes search as replacing heading text
in a search app bar: that is design intent, not an API-level prohibition on
Toolbar.title/subtitle. It does not promise that heading text and arbitrary
controls remain visible in the compact row. The Search guide's toolbar example
omits heading text.

The accepted explicit-option contract is therefore **native coexistence, without
a persistent compact-title visibility guarantee**. Always forward requested
content, partial styling and clearing to its native title owner. Do not remove
content, convert it into a hint, add a title row automatically, shrink fonts,
choose a width breakpoint or allocate combined widths in Dart/Natively. The native
component can truncate a compact label completely under constraints; document
that observable limitation with this opt-in. Applications requiring title/subtitle
in a separate row use `automatic`, which remains unchanged. This visibility
contract is accepted for the explicit option; it is not a general title no-op.
No Android restriction is imposed on iOS.

One specific configuration is not admitted: Android medium/large
`appBar` placement with a nonempty subtitle but no title. The independent reference
accepted the properties but displayed no expanded subtitle at 360 dp in either
variant. In pinned CollapsingToolbarLayout.onMeasure, expanded text-height
recalculation is conditional on a nonempty title (public source, lines 707–728).
That supports a bounded fitting concern; it does not establish a platform-wide
ban or an exact cause for all subtitle-only configurations. Do not inject a dummy
title, recast the subtitle as a title, or call the absent text an approved no-op.
The implementation uses clear pre-effect unsupported-combination validation for
this representation only; developers can retain `automatic` for separate native
heading/search rows. This exception and the native-constrained compact visibility
contract both were approved on 2026-10-30. A different subtitle-only native mapping
could be admitted later after evidence, without changing search lifetime semantics.

Exact native construction for `appBar`:

- Base theme remains `Theme.Material3Expressive.DayNight.NoActionBar` (matching
  light/dark resources). Apply `ThemeOverlay.Material3Expressive.AppBarWithSearch`
  to the AppBar assembly's construction context, not merely SearchBar. This selects
  `Widget.Material3Expressive.AppBarLayout.AppBarWithSearch`,
  `Widget.Material3Expressive.Toolbar.AppBarWithSearch` and
  `Widget.Material3Expressive.SearchBar.CenteredText.AppBarWithSearch` through their
  native attributes. Retain centered adaptive-max-width behavior, native colors,
  typography, padding and minimums. The guide's alternative start-text SearchBar
  style is not a second public placement choice in this proposal.
- Put the existing SearchBar directly in the primary MaterialToolbar with
  MATCH_PARENT/WRAP_CONTENT layout parameters. Resolve its selected style's
  `layout_gravity`, `layout_marginStart` and `layout_marginEnd` as XML inflation
  would. Navigation and IF_ROOM actions belong to this Toolbar, outside SearchBar;
  retain existing hosting, grouping, overflow and event owners.
- Retain native AppBarLayout containment and existing static/collapsing ownership.
  Standard static content uses native intrinsic fitting; the native collapsing
  envelope owns scrolling. Medium/large retain their Expressive
  CollapsingToolbarLayout style, native expanded title/subtitle, pinned compact
  Toolbar and native collapse animation. Existing Natively scrolling semantics
  remain; do not mechanically copy the guide's example `enterAlways` flags over
  an already-approved scroll contract.
- Select `Widget.Material3Expressive.SearchView.AppBarWithSearch` using
  `materialSearchViewStyle` in the same existing search theme. Keep the route's
  existing native contained SearchView/results root and `setupWithSearchBar`.
  Expressive theme supplies spring motion, contained style supplies its surface
  and internal toolbar. A direct Toolbar parent lets MDC animate its native
  sibling navigation/menu views. Do not emulate those transitions or copy tokens.
- The documented AppBarLayout system-inset/status-bar treatment must be mapped
  through the existing envelope/Scaffold owners exactly once. Static fitting is
  content-only; native insets from the reference activity are not additional Dart
  padding. Explicit supported title/button/query styling remains applied after
  native defaults; clearing restores the current themed component defaults.

| Requested content / context | Approved native mapping / evidence boundary |
| --- | --- |
| Standard, titleless | Primary Toolbar/SearchBar; 360/840 dp reference entry/result/leading/action checks pass. |
| Standard, title only / subtitle only / both | Forward all content. Wide reference shows it; narrow reference allocates zero label width. No universal fit or visibility claim. |
| Medium/large static, title only or title + subtitle | Native expanded heading below the compact search row; detached content-only fitting must use this complete assembly, not add the old separate search row. Native expanded composition and focused Natively static fitting are verified in the implementation report; no universal heading-visibility claim. |
| Medium/large collapsing, title only or title + subtitle | Same native title owners and pinned compact search row; native collapse controls visibility. Follow-up captures distinguish expanded from fully collapsed, not merely a nonzero offset. This does not establish all title/scale/scroll combinations. |
| Medium/large, subtitle only | Excluded in this representation: expanded subtitle was absent in both narrow native references. Do not silently accept lost content. `automatic` remains the alternative; no equivalent restriction is imposed on iOS. |
| Medium/large, no heading | Native variant retains its own expanded region; no Natively collapse-to-standard or invented height. The native titleless reference is retained; the fresh full-Dart static fixture uses combined headings, so titleless application visuals are not separately re-certified. |
| Any active search | Existing contained SearchView owns editing/results/modal interaction; originating title/actions are not cloned into that surface. |

**Factory changes implemented under this approval:** `NativelyAppBar.create`
previously constructed the primary Toolbar under the ordinary Expressive theme;
`setSearchBar` previously constructed a second Toolbar under search context. The search owner
and generated theme already select the AppBarWithSearch/contained styles, but that
does not style the primary Toolbar or its enclosing AppBarLayout. The detached
measurement factory constructs a themed SearchBar and calls the same two-row
attachment path. Merely reparenting SearchBar is insufficient. The existing
AppBar assembly/configuration and fitting owners now select/apply the native
assembly consistently, including style-supplied parent layout attributes. Preserve
retained Toolbar/SearchBar/editor identity and supported overrides when switching
placement and clearing. A constructor-only native attribute needs a verified
supported retained mapping; this proposal does not authorize replacing controls,
a second theme observer or silently omitting that attribute.

Fitting includes variant, allocated width, title/subtitle optional intent,
alignment, hosted-control configuration, text scale, direction, theme/context and
placement in the existing metric key. Mounted and detached factories must use the
same native construction/configuration path; intrinsic preferred size is not the
final parent-constrained allocation. Static standard/medium/large measure the
configured native assembly's content height; collapsing height remains the native
envelope's responsibility. No new height/padding constant or aggregate allocator.
iOS geometry remains UIKit-owned and the existing integrated-placement evidence
is reused unchanged.

### Retained updates and compatibility

- Omission means `automatic`; returning from explicit `appBar` to `automatic`
  restores current native default placement/integration through the existing
  configuration owner. Do not assume a universal bottom/inline position or save
  a default from a stale theme.
- Update the same navigation item/controller/editor; never replace results or
  controls merely because placement changes. Apply native placement preferences
  without forced close/reopen, offset replay or custom geometry. UIKit determines
  when its next fitting/presentation reflects a changed preference; no immediate
  relocation during an active transition is promised. Native activity and results
  lifecycle signals retain their existing meaning.
- Android must reconfigure placement through the retained search/AppBar owners,
  preserving SearchBar, SearchView, editor and results identity and current native
  activity. Slot fitting changes belong to the existing native measurement owner,
  not a new Dart height. Focused retained active-placement updates pass on Android, iPhone and iPad;
  they do not add a deferred-command mechanism.
- OS availability is separate from host transport compatibility. Older iOS
  execution remains owner-deferred; document `.stacked` as the native
  fallback and do not claim it has executed. No essential search function is a
  no-op.

### Approved host contract and implementation boundaries

Use existing generic mounted properties, capability negotiation and Dev/FFI
translation. Independent capability `appBarSearchPlacement: 1` and
optional AppBarSearch string property `searchPlacement: "appBar"`; omission is
`automatic`, including property clearing. Unknown strings/types reject before
feature effects. Do not infer support from OS version or automatically upgrade the
existing search capability. Existing calls omit the property and remain compatible;
an explicit nondefault request requires the independently advertised host support
before mount/update. Both native hosts advertise and validate the same intent,
including the explicit native-constrained Android title-visibility contract above.

These names/values are the approved scoped contract; implementation and acceptance
are tracked separately.
No mutation opcode, ABI 8 framing, publication rule, results event or scheduling
change was introduced. Android fitting must include placement in its existing metric
identity and request; the current record cannot distinguish the two arrangements.
The approved wire extension is NATM/NATR **v17 kind 3**: retain the complete v16
kind-3 record, then append one `u8 searchPlacement` (`0 = automatic`, `1 = appBar`)
inside its existing length framing. With absent search only 0 is valid. Existing
record/batch/string/nested bounds remain unchanged; reject unknown values, trailing
bytes, short records, unsupported capability or mismatched response version.
The response retains the existing metrics and echoes v17. Nested button records
remain the established v14 format selected by the AppBar contract, not an inferred
new button version. Default-only requests continue selecting their existing
version; batches containing explicit appBar intent require placement capability 1
and existing search/fitting/nested prerequisites. No other kind or button
capability is upgraded. Placement participates in request equality/cache identity
and context invalidation. Both transports carry equivalent intent; mounted
NativeValue properties retain their existing framing. These numbers/bytes were approved with the scoped public API and capability on
2026-10-30.

Implementation owners:
- `app_bar_search.dart`: constructor/property, capability check and mounted intent;
  leave controller/query/results reconciliation untouched.
- Existing host capability declarations, search property validation and Dev/FFI
  configuration tests; no new transport or renderer.
- `NativelyAppBarSearch.swift`: apply/clear native placement preference on the same
  attachment. `NativelyAppBarSearch.kt` and existing AppBar/fitting owners: configure the
  primary-toolbar child only for the explicit option, preserving editor/results
  owners. The measurement factory uses the same assembly configuration.
- Existing native/Dart regression files, supported surface and API documentation.

### Focused acceptance requirements

1. Existing omitted calls emit no new property and preserve current native
   behavior. Explicit automatic is equivalent. Nondefault capability absence and
   malformed properties reject before effects on both hosts/transports.
2. Automatic → appBar → automatic on a retained owner preserves controller,
   editor/results-root identity, current callbacks and results lifetime; no extra
   submissions/activity or keyboard reopening. Include updates while active and
   native transitions without forcing placement/geometry.
3. Native iPhone/iPad comparisons: idle field/button adaptation, opening/editing,
   actual keyboard submission, results access, keyboard-dismissed results and
   completed/cancelled dismissal, light/dark. Reuse the retained candidate mapping
   evidence but validate the actual opt-in/default/clearing implementation.
4. Android default remains compatible with its separate title/subtitle row. Opt-in
   compares no/title/subtitle/both content at narrow/wide widths, standard/static
   and medium/large expanded/collapsed, with IF_ROOM and leading. Inspect actual
   title visibility, clipping and hit targets; do not infer CollapsingToolbarLayout
   drawing from its hidden Toolbar TextView widths. Verify complete native fitting,
   explicit title/query/button styles and clearing, theme/RTL/larger text, native
   contained motion and distinct current callbacks. Validate retained placement
   updates against independent native construction; no unrelated publication rerun.
5. Existing disposal/retention/query-builder, removal handoff and ABI 8 evidence
   remain valid unless a new change affects them. Older-runtime execution remains
   explicitly deferred; Live Dev is excluded. No Phase 15 completion claim.

Existing abstractions inspected: AppBarSearch configuration/controller/projection,
AppBar native fitting/association, generic property/capability transport, native
search attach/apply, results lifecycle/publication and navigation handoff owners.
Reason for new configuration value: no existing input expresses placement intent;
no new implementation owner is necessary. Dart supplies the preference; Natively
translates and validates it; UIKit/MDC own actual fitting, editing, presentation
and motion. The public choice changes configuration, not ownership.


Approval boundary for this revision: the public enum/property, independently
negotiated mounted intent and v17 intrinsic extension above, plus the explicit
native-constrained compact visibility contract and subtitle-only flexible-bar
exclusion. Implementation is authorized by the recorded owner approval above. Probe evidence
establishes the native representation; implementation acceptance is recorded
separately and does not imply owner visual acceptance or complete search acceptance. Preserve the accepted iOS
26.4 native legibility limitation, ABI 8 and all results/navigation semantics.


### Implementation and bounded acceptance — 2026-10-30

The [implementation report](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/appbar-placement-2026-10-30/implementation/README.md)
records exact files, fresh versus reused tests, native-reference comparisons and
retained failures. The approved public option, independent capability and v17
fitting path are implemented. Existing owners support active placement updates
without forced close/reopen. A fresh retained-theme regression exposed the enclosing
Android AppBar's stale background; applying the current themed native component's
background through the existing assembly owner corrects it without a new palette.
The separate static acceptance fixture now uses Scaffold's existing static slot
and once-only inset handling; no framework geometry workaround was added.

Fresh full-Dart input passes on Android API 37, iOS 26.4/27.0 and iPad 27.0; focused
static/collapsing, theme, RTL/larger-text and overflow checks are detailed in the
report. Prior independent native construction and lifecycle/accessibility evidence
are reused only for unchanged contracts. These results are not owner visual
acceptance of every configuration or complete adaptive-search/Phase 15 acceptance.
Older-runtime execution remains owner-deferred, Live Dev excluded, and the accepted
iOS 26.4 native navigation-legibility limitation is unchanged.


## Accepted additive search-entry choice — 2026-10-31

**Status: approved by the owner, 2026-10-31.** The owner approved the enum,
all sixteen mappings, construction-only selection and titleless UIKit inline field;
the independent entry capability and NATM/NATR v18; and durable direct-presentation
association in the existing search/removal/exact-results-cleanup owners. This does
not approve broader publication admission, a coordinator, or changes to ABI 8.
Existing automatic/appBar, results, navigation and iOS 26.4 limitations remain.
Implementation approval is distinct from visual and full-platform acceptance.
[Focused review evidence](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/search-entry-options-2026-10-31/review-followup/README.md)
records actual successes, failed candidates and remaining execution gaps.

### Minimum public addition and precedence

```dart
enum AppBarSearchEntry { adaptive, icon, field, none }

// Addition to the existing AppBarSearch constructor:
// this.entry = AppBarSearchEntry.adaptive
// final AppBarSearchEntry entry;
```

Entry selects the idle affordance; placement then selects its native arrangement.
`adaptive` delegates to the **unchanged existing** placement behavior. No new entry
widget is necessary. Exactly one of `results` and `resultsBuilder` remains required.
The capability and protocol allocation below are approved for this implementation.

Existing calls are unchanged:

```dart
AppBarSearch(
  controller: controller,
  resultsBuilder: (context, query) => DocumentResults(query: query),
)
```

Two explicitly different field arrangements:

```dart
// Persistent separate native row, with an ordinary title where supported.
AppBar(
  title: const Text('Documents'),
  search: AppBarSearch(
    controller: controller,
    placement: AppBarSearchPlacement.automatic,
    entry: AppBarSearchEntry.field,
    resultsBuilder: (context, query) => DocumentResults(query: query),
  ),
)

// Search-first primary toolbar/title region: intentionally no title/subtitle.
AppBar(
  leading: IconButton(onPressed: goHome, icon: homeIcon),
  actions: [IconButton(onPressed: createDocument, icon: createIcon)],
  search: AppBarSearch(
    controller: controller,
    placement: AppBarSearchPlacement.appBar,
    entry: AppBarSearchEntry.field,
    resultsBuilder: (context, query) => DocumentResults(query: query),
  ),
)
```

`entry: AppBarSearchEntry.icon` requests a native icon instead. An application
places an **ordinary** trigger without an additional built-in entry using:

```dart
AppBar(
  title: const Text('Documents'),
  leading: IconButton(onPressed: controller.open, icon: searchIcon),
  actions: [IconButton(onPressed: createDocument, icon: createIcon)],
  search: AppBarSearch(
    controller: controller,
    entry: AppBarSearchEntry.none,
    retainResultsOnClose: true,
    resultsBuilder: (context, query) => DocumentResults(query: query),
    onSubmitted: submit,
  ),
)
```

The same trigger can be in actions/body using existing composition. It is not
UIKit's managed search item. `DocumentResults` is a dedicated widget; builder
invocation supplies configuration, not a new lifetime or an asynchronous request
start hook. Application data/controllers remain application-owned. Hidden retention
suspends only framework-managed query delivery, not application subscriptions/work.

### Complete placement × entry matrix

Android uses MDC **1.14.0 Views**, not Compose. Base theme
`Theme.Material3Expressive.DayNight.NoActionBar`; enclosing assembly overlay
`ThemeOverlay.Material3Expressive.AppBarWithSearch`; resolved SearchBar style
`Widget.Material3Expressive.SearchBar.CenteredText.AppBarWithSearch`; contained
SearchView style `Widget.Material3Expressive.SearchView.AppBarWithSearch`. Reuse
mounted/detached construction, native resource margins/fitting and native motion.
No replacement colors, dimensions, springs or width allocator.

| Android placement | Entry | Idle entry | Active editor/results and dismissal |
|---|---|---|---|
| automatic | adaptive | Exact existing separate connected SearchBar row | Connected contained SearchView; native expansion/Back/close |
| appBar | adaptive | Exact existing integrated connected SearchBar | Same connected surface, not guaranteed persistent inline editing |
| automatic | icon | Ordinary IF_ROOM search item in primary Toolbar | Standalone contained SearchView; native slide/close and existing Activity Back owner |
| appBar | icon | Same ordinary IF_ROOM Toolbar item | Same; placement intentionally has no additional effect for this representation |
| automatic | field | Persistent connected SearchBar in separate AppBar row | Connected contained SearchView and native transition |
| appBar | field | Connected SearchBar in primary Toolbar | Connected contained SearchView; headings/actions subject to native fitting |
| automatic | none | No built-in entry | `controller.open()` opens standalone contained SearchView |
| appBar | none | No built-in entry; placement has no idle target | Same standalone presentation; does not force an active inline editor |

Standalone native Back must be wired through the **existing** Activity Back owner.
Do not promise connected predictive progress/morph without a SearchBar anchor;
public standalone dismissal and its actual cancellation behavior require integration
acceptance. An invisible anchor is not the substitute.

| UIKit placement | Entry | Idle entry | Active editor/results and dismissal |
|---|---|---|---|
| automatic | adaptive | Exact existing `.automatic` preference | Managed UISearchController; UIKit adapts placement/presentation |
| appBar | adaptive | Existing `.integrated`, toolbar integration disabled on 26+; existing `.stacked` fallback on 16–25 | Existing managed presentation, not a guaranteed inline field |
| automatic | icon | 26+: managed `.integratedButton`, toolbar integration allowed; older: ordinary native item | Managed presentation on 26+; older ordinary item directly presents retained UISearchController |
| appBar | icon | 26+: managed `.integratedButton`, toolbar integration disabled; older: same ordinary item | Same native editor/results; older placement has no additional item-placement effect |
| automatic | field | Pinned separate search row: `.stacked` on 16+, `searchController` plus `hidesSearchBarWhenScrolling=false` on older supported runtime | Managed UISearchController; native active adaptation |
| appBar | field | ~~Separate native UISearchBar in `navigationItem.titleView`, search-first, no title/subtitle~~ **Superseded 2026-11-01:** same as automatic+field (pinned separate row); headings admitted | Same as automatic+field; inline placement is not guaranteed on iOS |
| automatic | none | No built-in entry or navigation-item search association | Existing controller intent directly presents retained UISearchController |
| appBar | none | No built-in entry; placement has no idle target | Same direct presentation; no top-only editing guarantee |

> **Superseded 2026-11-01** by the
> [retired iOS inline field amendment](#accepted-amendment--retire-the-ios-inline-search-field-2026-11-01).
> The inline-entry paragraphs below, the heading exclusion and the two inline
> follow-ups later in this ADR are retained as history only.

The inline title-region entry is a real public UISearchBar, not a rendered imitation.
Its should-begin delegate initiates native presentation and returns false, so the
idle field does not become a competing editor. The retained controller owns text,
selection/composition and results; the entry mirrors current query configuration
without replaying editing over that native interaction. Clear/cancel keeps the
existing platform query behavior. Do not imply its separate idle field and active
editor are the same view or promise connected-anchor motion. Existing hint/query
style must be applied consistently to both relevant native controls and clearing
must restore each current native default; no new unrestricted styling API.

The titleless inline fixture fits Home, native field and New without explicit
widths, font shrinking or forced bar dimensions on 26.4/27.0. The first candidate,
putting **the controller's own searchBar** in titleView, did not produce completed
usable editing on either runtime, including an explicit delegate presentation
attempt. This is evidence about those candidates, not all UIKit configurations.
The successful separate-entry candidate uses public native presentation and
results containment. That was proposal-time native evidence; subsequent focused
Natively association/cleanup, removal and application validation is recorded in the
[implementation report](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/search-entry-options-2026-10-31/implementation/README.md).

**Requested heading semantics:** UIKit appBar+field intentionally occupies the
title region. Admit only titleless/subtitleless search-first configuration; reject
an explicit heading with a clear alternative (automatic+field), never erase it or
turn it into a hint. This is the owner-approved scoped compatibility decision.
Other UIKit entries retain ordinary title/subtitle semantics; active UIKit may
hide them. Existing Android integrated-field fitting/restrictions remain unchanged:
headings may receive no compact width; flexible subtitle-only remains not admitted.
Do not impose the UIKit search-first exclusion on Android or its other entries.
The inline UIKit mapping supplies a compact native title region, not an expanded
search field or an unconditional iPad-centered field; qualifying expanded/static/
collapsing combinations need focused implementation acceptance. Preserve UIKit and
Android collapsing ownership; no new Dart height default.

Public titleView/UISearchBar/UISearchController presentation APIs also exist below
26. Proposed inline compatibility uses that same native alternative, not a newer
placement call or an automatic availability error. Actual older-runtime execution
is owner-deferred. Omitted adaptive retains **all** current compatibility behavior.
No platform placement is certified merely from an availability annotation.

**Deliberate deferral:** positioning UIKit's managed search item among public bar
item groups/arrays is natively possible and previous ordered-item evidence is
reused. It is not exposed by this minimum enum. A developer-positioned ordinary
trigger is explicitly different; neither an exact managed ordering API nor
unconditional integratedCentered/iPad geometry is promised.

### Topology changes: replace the unsafe hidden-only proposal

Source review: `AppBarSearchController.open/close` request activity and return void;
`isActive`/onActiveChanged report deduplicated **completed activity**, not an entry
reconfiguration barrier. Initial false includes opening before active completion;
an opening reversed to hidden may never emit public true/false. Calling close,
observing false, then updating entry cannot exclude activation already in flight.
The internal results-required event is a lifetime boundary, not an exposed atomic
readiness reservation. A completed-hidden check only at host application could
reject after `NativeControlElement.update` has already installed new Dart widget
configuration. Therefore the earlier hidden-only restriction is **withdrawn as
insufficiently specified**, not implemented or treated as safe.

**Original decision: `entry` is construction-only for a mounted search owner.**
The [replacement amendment](0044-appbar-search-entry-replacement.md) now defines
how the AppBar creates a fresh Search child for a changed entry. Equality is
allowed in any state on one native owner. A different value,
including clearing to adaptive, is rejected on retained updates whether hidden,
opening, presented, dismissing or in removal/cleanup. Set entry before mounting;
changing it requires deliberate ordinary owner teardown and a fresh search owner,
with the documented State/native identity consequences. This does not restrict the
already-approved retained placement/style/controller updates. No public lifecycle
API, lock, timer, queue or implicit close is added.

The entry compatibility check belongs before `super.update` and before results
release flags, callback replacement or property generation in the existing search
Element; AppBar projection preflight must use the same check before accepting its
search child configuration. The native host additionally validates the full batch
against a retained owner's entry before any effects. Measurement validates the
same representation/heading/capability rules. Rejection preserves the last accepted
search configuration, native binding and published projection; it cannot promise
to roll back arbitrary application State changed before an invalid build. Tests
must prove no partial search update, native mutation or callback replacement.

Close/activity/completed-dismissal ordering is otherwise unchanged: entry changes
never become legal on that existing owner, so racing activation cannot transform
a legal hidden update into an unsafe one. Existing placement changes keep their
accepted contract. If retained hidden entry switching is desired instead, that is
a separate atomic reconfiguration/public-contract decision; do not invent a new
lifecycle signal merely to rescue the earlier proposal.

### Durable direct-presentation binding and exact release authority

Current `NativelyAppBarSearch` already retains its controller/results controller,
weak route page/results root, `releaseAssociation` identity and exact retired
children in `ResultsRelease`. `owns`, `releaseFor` and `ownsRelease` additionally
require `navigationItem.searchController === controller`; presenter-only matching
cannot replace that check because the presenter becomes nil after dismissal.
Extend this **existing owner/binding**, not a new coordinator, as follows:

- Live host registry search node and AppBar/route association must identify this
  exact owner, page/navigationItem, retained UISearchController/results controller,
  results-root registry ID and actual view, and current association identity.
  Managed topology additionally requires the exact navigation-item search
  association. Direct topology requires the registry's exact live route binding
  and absence of a conflicting managed association; inline additionally requires
  that item's titleView be this owner's separate entryBar. Nil presenter or nil
  navigation-item association alone never proves ownership.
- Before presentation that binding is the authority. While presenting/presented,
  require any presenting/transition relationship to belong to that exact bound
  route/controller as well; it is additional evidence, not the durable identifier.
  Existing transition/removal guard still arbitrates competing presentation.
- Completed dismissal is accepted only from that controller's current existing
  completion owner, with association intact and native state actually hidden.
  Cancelled dismissal keeps results. Capture the exact root/retired-lifetime child
  views in the existing ResultsRelease. That proof survives a nil presenter and
  later reopening, but is one-use and confers only existing release-only authority.
- Every OPEN/STAGE/PUBLISH revalidation retains host baseline, root/subtree identity,
  child/parent order, lease/overlap and capability proofs. Direct binding qualifies
  the owner association; it grants **no** general detached/drawable permission.
  A release proof never establishes drawable evidence for replacement content.
- Retention keeps the same results lifetime and no close disposal is invented.
  With default disposal, rapid reopening may create fresh descendants under the
  same root; old authority matches only captured retired children, never fresh
  nodes or a later dismissal. Existing unopened replacement normalization/ABI 8
  guards and exact-PUBLISHED promotion remain unchanged.
- Entry changes during outstanding cleanup reject under construction-only rules.
  Query/style/callback changes and replacement of the **Dart controller** do not
  replace the native controller or rotate the live association; retire old Dart
  listeners/event targets by existing mechanisms. An actual route/root/native
  owner replacement or teardown rotates/invalidates the association and rejects
  stale completions/proofs. Do not erase an in-flight valid release on an unrelated
  configuration batch.
- Page/sheet removal uses the existing reserved transaction and search-dismissal
  completion handoff, now checking the durable association for either topology.
  Keep its cancellation/rollback/teardown terminal paths and transition guard.
  Teardown invalidates callbacks/authority through existing release/registry owners;
  do not use a deallocated owner or accept arbitrary detached content for cleanup.

This is an explicit bounded **owner-approved association-contract change**.
Probe success alone established public native presentation. The subsequent
implementation report distinguishes fresh binding/publication/removal integration
checks from remaining broader accessibility/runtime acceptance.

### Approved independent capability and intrinsic extension

Approved `appBarSearchEntry: 1`, independently negotiated. Omitted/explicit adaptive
emits no new property and preserves existing version selection/host compatibility.
Nondefault entry requires this capability plus existing search/results/cleanup/
fitting prerequisites before feature effects; appBar still requires its independent
placement capability. No automatic button/search-capability upgrade. Host protocol
compatibility remains distinct from runtime availability/fallbacks above.

Approved generic NativeValue property `searchEntry`: absent=adaptive, string
`icon`/`field`/`none`; reject unknown/wrong type or retained unequal entry during
whole-batch prevalidation. Dev/FFI encode identical intent/rejection semantics.
No new activity/results event, opcode or ABI 8 publication change.

Approved NATM/NATR **v18 kind 3**: complete v17 AppBar request record followed by
one u8 searchEntry **inside the existing record length** (0 adaptive, 1 icon,
2 field, 3 none). No search requires 0. Nested buttons retain the established v14
format/capability requirement; do not infer it from length or upgrade capabilities.
Response echoes v18 with unchanged complete metric payload. Existing service
rejects short/trailing/unknown values, capability absence, wrong response version/
context and failed batches. Entry participates in equality/cache identity/batch
deduplication; default-only requests retain existing versions. The implemented FFI_ABI tables, independent golden/malformed fixtures and both
codecs define these allocated bytes. Default-version compatibility remains tested.

### Recorded approval and implementation/acceptance status

Decisions approved together by the owner on 2026-10-31:

1. Enum/property, all sixteen mappings above, including titleless inline UIKit
   entry and construction-only retained-update restriction replacing hidden-only.
2. Independent entry capability and candidate v18 extension.
3. Durable direct-presentation association extension in existing search/removal/
   exact-results-release owners; no new publication admission or coordinator.

After approval, characterize old omitted calls; preflight configuration before
mutation; extend existing projection/fitting/cache/transport/factories; implement
entry/native Back and binding through current owners. Tests must independently
cover all sixteen request mappings, title validation, retained equal/unequal entry
updates, initial/cleared style, unknown/malformed records, capability absence and
cache separation. Native integration must cover direct/managed activity and actual
keyboard submission, results accessibility, identity/current callbacks, disposal/
retention, close/reopen before/during cleanup, controller replacement, association
loss, page/sheet handoff/cancellation and retired callbacks. Reuse ABI 8 tests;
add association-negative tests without changing validators/admission semantics.

Full-Dart acceptance: matched inline and row phone fields, actions icon and leading
custom trigger; normal native input/Back/close; static/collapsing native fitting,
narrow/wide/RTL, existing headings/prominence/grouping/overflow, light/dark and one
larger-text case. Resolve iOS 27 onscreen-keyboard capture and iPad finalization
before claiming those visual checks passed. Older-runtime execution stays deferred,
Live Dev excluded. Independent reference screenshots establish possibilities, not
owner visual acceptance or complete adaptive search/Phase 15 completion.

Existing abstractions inspected: AppBarSearch/controller/results projection;
NativeControlElement update/reconciliation; AppBar intrinsic service/cache and
native factories; generic capability/property/measurement transports; native
search theme/events; Android Activity Back; UIKit association/removal handoff;
retained presentation root and exact results cleanup/publication hold.
Reason a new abstraction is necessary: only an entry configuration enum separates
intent from placement. No new renderer, scheduler, coordinator, view type or results
lifecycle event is necessary; the separate entry is an ordinary UIKit UISearchBar.

Ownership analysis: Dart owns intent/composition/explicit requests/structural
constraints/results; Natively owns validated translation, association, publication
and current event routing; UIKit/MDC own native fitting, omitted visual defaults,
editing, keyboard, presentation, dismissal, accessibility and motion. Platform
requirement: public direct presentation has a durable owner different from managed
navigation-item association. Current association-only proofs cannot represent it
after dismissal; extending that existing proof is the bounded change proposed.

Flutter API verified: AppBarSearch/entry are Natively extensions, not Flutter
SearchBar/SearchDelegate/showSearch equivalence. Flutter baseline: 3.47.2; existing
complete pinned AppBar admission audit reused. Intentional deviations: native
placement/presentation and declared styling/runtime mappings; no new Flutter
compatibility claim or ordinary Flutter constructor change.


### Implementation evidence — 31 October 2026

The approved entry contract is implemented through existing projection, fitting,
measurement, cache, transport, search, results and navigation-removal owners.
No ABI 8/publication expansion was made. Direct UIKit presentation uses the bound
navigation controller when available so iPad navigation chrome cannot occlude the
active editor; exact owner/route/root association remains independently required.
Results appearance supplies the existing lifecycle completion when a directly
presented UISearchController does not emit managed-search delegate presentation.
Each editor resolves its native query typography in its own current trait context,
including clearing, rather than copying an application-wide larger-text font over
UIKit's locally bounded editor. No new observer or font-size token is introduced.

The [implementation report](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/search-entry-options-2026-10-31/implementation/README.md) records source inventory, actual input,
focused regressions, native comparisons and remaining unverified acceptance.
The plan above is retained as acceptance criteria, not a blanket success claim.
Phase 15, broader search acceptance and managed-item ordering remain open.

### Focused corrections and review — 31 October 2026

The [correction report](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/search-corrections-2026-10-31/README.md)
records fresh iOS 26.4/27.0 and Android input, geometry and matched UIKit evidence.
Within the accepted owners:

- `ScrollViewKeyboardDismissBehavior.onDrag` maps to UIKit `.onDrag`, not
  `.interactive`. The existing Android drag behavior is unchanged.
- The existing host keyboard/environment update refreshes an attached search
  results environment even when its full-screen bounds do not change. Local
  environment equality still deduplicates delivery; no geometry-cache reset,
  additional observer, replay or results-lifecycle event is introduced.
- An Android managed search icon receives the current toolbar theme's
  `colorControlNormal` state list through the supported menu-item tint API.
  Query-field styling does not redefine that menu action's color.

The controlled retained-results fixture using the reported MediaQuery padding
and a non-resizing Scaffold did not reproduce accumulating top space. Native
safe-area changes, unchanged results bounds and retained scroll offsets are
recorded separately from the corrected stale keyboard inset. This does not close
an unexplained owner-specific spacing trigger. Matched UIKit transitions also
cross-fade/overlap originating and results content; no animation compensation was
added. These findings are bounded evidence, not full visual or Phase 15 acceptance.

### Proposed amendment: hidden retained entry reconfiguration — NOT APPROVED

**Status:** historical review proposal. The accepted
[entry replacement amendment](0044-appbar-search-entry-replacement.md) governs
updates and hot reload. Native entry still belongs to the constructed owner.

Problem: changing only `placement` is already admitted and must not trigger the
entry guard. Changing `entry` changes the native affordance and, on UIKit, may
change managed/direct association. An inactive public controller is insufficient
proof of safety: an opening can precede its completed `isActive=true` event.

Proposed smallest contract:

1. Permit a retained unequal `entry` update only when native whole-batch
   prevalidation proves this exact owner is fully hidden: not presenting,
   presented or dismissing; no owned presenter/transition; no entry/editor first
   responder; no reserved owner-removal handoff or outstanding results cleanup/
   release publication. Reject a batch that also requests activation. Never
   dismiss search automatically to make an update admissible.
2. Reuse existing search configuration, association and menu/title-entry owners
   to remove the old entry and install the new requested entry once. Retain the
   search marker/node, native search controller/editor, results container,
   measured root, controller/query and compatible application results State.
   The affordance/menu/title-entry view itself may change identity. Association
   changes use existing exact binding validation; they cannot invalidate a live
   release proof because pending release is excluded.
3. Preserve current query/selection and explicit style configuration without
   replaying them over an active interaction. A hidden update has no editing
   focus or keyboard to transfer. Opening/active/dismissing updates fail clearly
   before native effects; there is no delayed application, auto-close, retry or
   queue. Hot reload follows the same rules as an ordinary retained update.
4. Independently advertise proposed `appBarSearchEntry: 2`. Version 1 retains
   construction-only semantics; absence retains the existing nondefault-entry
   capability error. Do not infer support from OS version or placement support.
   Reuse the existing generic `searchEntry` property and v18 measurement bytes;
   no new event, measurement format or ABI 8 publication bytes are proposed.
   Dev and FFI must preflight and reject equivalently.
5. Use existing failed-batch/reconciliation recovery. Before admitting this
   promise, prove a rejected retained update leaves the previous mounted
   configuration usable and a later valid update succeeds. Do not assume that
   a thrown Dart update supplies native hidden-state rollback automatically.

Approval required: relax the public retained-update/affordance-identity contract
and negotiate entry capability version 2. No renderer, lifecycle coordinator,
new scheduling stage or publication admission is proposed. If existing atomic
configuration/failure owners cannot satisfy item 5, return that concrete gap for
review rather than inventing another synchronization mechanism.

Focused implementation criteria after approval: both transports and platforms;
all eligible entry pairs hidden with title-validation rules; placement-only
updates through all activity phases; hidden/opening/active/dismissing and
cleanup-pending rejection; focus/keyboard/query/current callbacks; retained root
and editor identity with allowed affordance replacement; theme/style clearing;
stale callbacks; failed-batch recovery; ordinary retained update and hot reload.
The current regression characterizes the existing stricter rule; it is not proof
that the proposed hidden reconfiguration is implemented.


### Implementation follow-up: inline entry native bar position — 31 October 2026

> **Superseded 2026-11-01:** the inline entry and its `.topAttached` hint were
> removed with the retired iOS inline field. Retained as history.

The titleless iPhone inline entry uses the existing UISearchBar delegate’s public
`UIBarPosition.topAttached` hint. It describes the entry’s actual navigation-bar
context so UIKit fits its field alongside bar items. The presented editor keeps
automatic positioning; there is no offset, forced toolbar size or new presentation
owner. The same native fitting path remains responsible for intrinsic information.

Default-size geometry and real input were verified on iOS 26.4 and 27.0. Larger
text comparisons are qualified: native geometry varies by runtime, a 26.4
background difference between the comparison contexts is not isolated, and global
mirrored navigation-bar RTL is not claimed. See the
[focused follow-up](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/search-corrections-2026-10-31/keyboard-spacing-alignment-followup.md).
This implementation note does not approve the separate entry-reconfiguration
proposal above or change its guard.


### Implementation follow-up: direct-presentation results content scroll view — 31 October 2026

A directly presented search controller (none entry; icon before iOS 26; the
retired inline entry at the time)
treated a retained Dart results scroll view as its own content scroll view on
reopening: UIKit added a native top inset equal to the local safe area that Dart
already consumes, and moved the retained offset. The existing results controller
now declares no content scroll view for direct presentation and keeps the
results scroll view designated for managed search, where UIKit drives
large-title collapse from it. Inset consumption stays single and Dart-owned; no
offset replay, ABI or lifecycle change. The large-title band during managed
search is UIKit's own bar geometry and is not compensated. See the
[focused follow-up](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/search-corrections-2026-10-31/results-reopen-followup/README.md).

## Proposed amendment — inline field alignment (2026-11-01)

- Status: **Withdrawn — superseded on 2026-11-01** by the
  [retired iOS inline field amendment](#accepted-amendment--retire-the-ios-inline-search-field-2026-11-01).
  It was never approved; option C is not implemented. Retained as history.
- Scope: the idle UIKit entry for `placement: appBar, entry: field` only.
  Direct presentation, the retained `UISearchController`, results, query
  synchronisation, cleanup, Android and every other placement × entry mapping are
  unchanged.

### Observable requirement and evidence

The owner requires the idle inline field to be visually centred with the
neighbouring leading item and actions. Painted surfaces were measured from real
simulator captures against an independently constructed UIKit reference with the
same configuration
([evidence](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/search-followup-2026-11-01/README.md);
`RunnerTests.testInlineSearchFieldAlignmentUIKitReference`). Offsets are
field centre minus item centre; heights are painted heights.

| Candidate (all public UIKit) | iOS 27.0 | iOS 26.4 | Field height / width | Arrangement |
|---|---|---|---|---|
| A. `UISearchBar` titleView, `.topAttached` (current) | +4.00 | −0.33 | 44 (52 at AX-XL) / 296 | leading · field · actions |
| `UISearchBar` titleView, default `.any` | +10.00 | +5.00 | 44 / 296 | leading · field · actions |
| `UISearchBar` `.minimal` style | +4.00 | −0.33 | 44 / 296 | leading · field · actions |
| B. `UISearchTextField` titleView | 0.00 | 0.00 | 34 / 209 (242 at AX-XL) | narrow centred pill |
| C. `UISearchTextField` in an expanding container | 0.00 | 0.00 | 28 (33 at AX-XL) / 288 | leading · field · actions |
| D. Managed `.integrated` (existing appBar+adaptive) | 0.00 | 0.00 | 44 / — | leading · actions · field |
| E. Managed `.integratedCentered` | — | — | 44 | second row on iPhone |

Natively already equals candidate A to the point in light/dark, accessibility
extra-large text, after opening/dismissal/reopening and after body scrolling.
The iOS 27.0 difference is UIKit's own `UISearchBar` title-view layout: the
field frame is identical on both runtimes while iOS 27.0 places bar items
4.33 pt higher. No Natively geometry contributes to it.

### Ownership

- UIKit owns title-view fitting, bar-item placement, the field's intrinsic
  height and all Liquid Glass painting.
- Natively owns only which public native control it installs as the idle entry
  and how that control requests the existing direct presentation.
- Dart owns nothing in this region; no Dart height, width or offset is
  introduced.

### Proposed decision

Replace the idle `UISearchBar` with candidate C: a real public
`UISearchTextField` hosted in a title-view container whose
`intrinsicContentSize` width is `UIView.layoutFittingExpandedSize.width` and
whose height is the field's own intrinsic height. UIKit then grants the title
region's available width and centres the field vertically; no width, height,
offset or transform is specified by Natively.

- Entry activation uses `textFieldShouldBeginEditing` returning `false` after
  `setActive(true)`, exactly as `searchBarShouldBeginEditing` does today, so the
  idle field never becomes a competing editor.
- Placeholder, mirrored text, colour and the existing per-trait font resolution
  apply to the field unchanged; `position(for:)` no longer applies to it.
- `UISearchTextField` (iOS 13) and `layoutFittingExpandedSize` (iOS 6) exist on
  every supported runtime, so iOS 16–25 uses the same mapping; no availability
  branch, capability, wire, ABI or Dart API change.
- Association checks that require `titleView === entryBar` use the container.

### Consequences and risks

- The painted field becomes 28 pt (33 pt at AX-XL) against 44 pt items; the
  owner's screenshot shows a 44 pt field. This is UIKit's intrinsic height for
  the control; matching 44 pt would require a fixed height and is not proposed.
- The navigation bar region becomes 54 pt instead of 63 pt on both runtimes,
  moving page content up by 9 pt for this configuration only.
- The tappable entry area shrinks with the field; hit-target acceptance must
  confirm the idle entry remains comfortably activatable.
- ADR text describing this entry as "a real public UISearchBar" changes to
  "a real public UISearchTextField".

### Alternatives

- **A — keep the current mapping.** Preserves a 44 pt field and full width;
  accepts UIKit's +4 pt on iOS 27.0.
- **B — bare `UISearchTextField`.** Centred but narrow (209 pt); rejected for
  not filling the title region.
- **D — use appBar+adaptive in the application.** Already supported and
  aligned at 44 pt, with UIKit placing the field after the actions; requires no
  framework change.
- **E — `.integratedCentered`.** Moves the field to a second row on iPhone;
  rejected.
- Offsets (`searchFieldBackgroundPositionAdjustment`), fixed heights, transforms
  and screenshot-specific compensation remain excluded.

### Acceptance required before implementation is called complete

- Painted-surface comparison against the matched UIKit reference on 26.4 and 27.0:
  light/dark, default and accessibility text sizes, RTL with a correctly
  configured RTL input, compact and expanded bars, opening, dismissal, reopening.
- Existing direct-presentation, managed↔direct placement switching, query
  synchronisation, cleanup and retained-reopening regressions unchanged.
- VoiceOver exposes the idle entry as a search field that activates search.
- Standalone, stacked, icon and custom-trigger behaviour unchanged.
- Older-runtime execution remains owner-deferred, as for the current mapping.

## Accepted amendment — retire the iOS inline search field (2026-11-01)

- Status: **Accepted by the owner on 2026-11-01** as a scoped change to the
  approved search-entry contract. It does not remove or redesign adaptive search.
- Scope: the UIKit mapping for `placement: appBar, entry: field` only.

### Decision

The iOS mapping that hosted a separate `UISearchBar` as the navigation item's
`titleView` is retired. It has no replacement field, title-view workaround or
hardcoded position. On iOS an explicitly requested `field` uses the existing
separate-row managed mapping for **both** placements:

- `navigationItem.searchController` set to the retained `UISearchController`;
- `.stacked` preferred placement on iOS 16+ (toolbar integration left allowed on
  26+, as for automatic+field);
- `hidesSearchBarWhenScrolling = false`.

`placement: appBar` with `entry: field` therefore **does not guarantee inline
placement on iOS**. It is neither changed to an icon nor rejected. Because the
field no longer occupies the title region, the search-first heading exclusion is
removed: titles and subtitles are admitted with this combination on iOS as with
any other entry.

### Preserved

- `adaptive` on both placements, including any field or button UIKit chooses.
- Native icon entry, the separate-row field and `entry: none` with application
  triggers calling `controller.open()`.
- Android's integrated AppBar field and every other Android mapping.
- Controller, query, `resultsBuilder`, retention, disposal, scroll-position and
  cleanup behavior. Wire values (`searchPlacement`, `searchEntry`), capabilities
  and ABI 8 are unchanged; Dart still sends the requested values and the iOS host
  owns the mapping.

### Removed with the mapping

Only code exclusive to it: the title-view entry bar, its `.topAttached` bar
position, its should-begin redirect, its query/typography mirror, the
managed→direct controller replacement (reachable only by a placement-only switch
into the inline entry; entry is construction-only), the title-view direction
propagation, the Dart and iOS-host heading rejections, and their tests. Historical
evidence stays under its original folders and is labelled superseded.

### Open finding (not decided by this amendment)

Under Dart-only RTL on an LTR device, the UIKit-hosted search field's interior
(magnifier, placeholder, editor) stays LTR on iOS 26.4 and 27.0 for the managed
mappings, while bar items mirror. Public direction properties on the managed
`UISearchBar` do not reach the toolbar-hosted field; a fix needs a separate
decision. See the evidence README.

### Acceptance

A Dart regression checks that iOS appBar+field is admitted with headings and keeps
the requested wire values. An iOS host regression checks that appBar+field and
automatic+field produce the same managed navigation-item configuration with no
title view. Simulator checks on 26.4 and 27.0 confirm the separate row with
headings. See the
[search follow-up evidence](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/search-followup-2026-11-01/README.md).

### Configurable scrolling for the explicit UIKit field

AppBarSearch.hidesSearchBarWhenScrolling defaults to false. For an explicit
field, a capable UIKit host maps it to the same UINavigationItem property on
the existing managed search controller. Updating or clearing the setting
preserves editor identity. UIKit owns collapse, reveal and indicator geometry.
Android and other entries keep their existing behavior. The optional iOS
search scroll policy ABI version 1 admits one Boolean property on the search
node. Older hosts omit the property and retain the pinned field.
