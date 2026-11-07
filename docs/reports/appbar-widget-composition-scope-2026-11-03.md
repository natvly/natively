# AppBar widget composition — target scope

Status: broader product direction remains open. The ADR-0045 avatar client is
implemented experimentally. The subsequent logo/status/count client uses that
same hosting; the task reports distinguish validation and remaining acceptance.
Phase 15 remains open.

## Objective

Support general composition of native-backed widget subtrees in AppBar slots.
Do not design an avatar-only feature or a permanent whitelist of button/widget
constructors. An avatar is one representative acceptance case, not the scope.

Design the shared hosting contract first, then implement complete, validated
compositions through it. This does not promise every widget in every slot.
Record precise native limitations instead of silently dropping requested content.

## Target content

| Area | Content to assess and support where a verified native mapping exists |
| --- | --- |
| Leading | Buttons, avatars, logos, icons, text and composed content; preserve explicit-leading precedence and automatic back/up behavior |
| Compact title | Text, images, avatar plus name, title plus subtitle/status and other composed content |
| Expanded title | Assess independently; arbitrary composition must not imply support for native large-title transitions |
| Actions | All implemented button variants, avatars, icons, counters, badges, native menus, progress indicators and compact native controls |
| Bottom/accessory area | Tabs, segmented controls, filters and content requiring a separate row; define the slot and platform mappings before admitting an API |

Composition needs include rows, columns, stacks, padding, spacing, alignment,
constraints and supported backgrounds, borders and clipping. These are target
capabilities, not an assertion that particular public classes already exist.
Missing component families require their own complete native mapping and API
assessment; toolbar hosting alone does not implement them.

## Required behavior

- Preserve explicit supported styling. Omitted component properties retain native
  defaults; clearing an override restores those defaults.
- Support callbacks, menus, enabled/selected states, accessible names, focus and
  appropriate native interaction for interactive content. Decorative content
  must not automatically become a button.
- Preserve compatible State, keys and native identity through updates. Cover
  asynchronous images, counters, loading states, replacement, removal and teardown.
- Define constrained sizing, larger text, RTL, rotation and expanded/collapsed
  behavior, including coexistence with search, title/subtitle and other slots.
- Define overflow for composed content explicitly. A subtree with several
  interactions cannot be assumed to map to one native menu action. Essential
  content and actions must not silently disappear.
- Define behavior on supported older runtimes before admitting each API,
  including validated native fallbacks or documented/tested no-ops where valid.

## Ownership and boundaries

Dart owns requested composition, structural layout and application State.
Natively translates configuration and associates/publishes existing native
descendants. UIKit and Android/MDC own toolbar placement and native component
appearance and interaction. Reuse current layout, fitting, projection,
reconciliation and event paths; do not introduce a second renderer or reproduce
native interaction in Dart.

Preserve existing buttons, search, navigation and styling contracts. Do not reduce
their supported behavior to make composition easier. Do not promise unrestricted
hosting of nested scrollables, editors, video, web views or arbitrary platform
views without a separate concrete use case and contract assessment.

## Work and acceptance checklist

- [x] Refresh the initial assessment against the committed Android leading fix.
- [x] Inventory existing composition/hosting abstractions and relevant native APIs.
- [x] Produce a shared-hosting proposal with a per-slot/platform/runtime matrix.
- [x] Define proposed fitting, overflow, accessibility, lifecycle and search coexistence.
- [x] Audit the proposed AppBar/IconButton changes against the pinned baseline;
      repeat the audit after implementation before any admission.
- [x] Record narrow owner approval of ADR-0045 (2026-11-03), including its feedback limitation.
- [x] Implement decorative image/initials leading, actionable leading/actions and
      compact avatar/name/status using reusable hosting; retain scoped evidence.
- [x] Correct UIKit avatar allocation with matched native fitting; verify native
      reload/restart identity, TalkBack, AndroidAPI24 and already-open overflow.
- [ ] Complete remaining avatar targets: full VoiceOver and iOS16–25 execution.
      No executable Live Dev consumer exists; production FFI/shared bytes verified.
- [x] Implement logo leading/logo-name compact title, inside-bounds status-dot
      avatars and changing icon/count actions and text/count/status compact titles
      through existing widgets and ADR-0045 hosting. No new public widget family.
      See the [client report](../tasks/app_bar_composition_2026-11-03/README.md)
      for the two existing-owner corrections, fresh input/visual evidence and limits.
- [ ] Admit progress indicators, nested independent controls, native menus or
      accessory rows only through their own complete mappings. These are missing
      capabilities, not compositions requiring an AppBar-specific widget whitelist.
- [x] Exercise logo/status/count admitted compact mappings on both platforms:
      narrow widths, RTL, 2× text, native light/dark, updates and clearing, search
      concealment/restoration and native overflow. Frame observations preserve
      ADR-0045's accepted transient refit clipping; settled clipping is a failure.
- [x] Resolve the client's iOS ordinary-title finding with matched committed-source
      and independent UIKit evidence. An outer SafeArea incorrectly constrained
      the fixture's primary viewport; placing it inside the scroll restores the
      accepted under-bar mapping/native transition. See the
      [review](../tasks/app_bar_composition_2026-11-03/review.md) for red/green and
      inspected pixels; accessibility existence alone is not visual proof.
- [ ] Complete the broader interaction/accessibility/runtime matrix.
      Arbitrary composed expanded titles remain unadmitted.
- [ ] Record each target as implemented, deferred with a concrete reason, or not
      admitted with a documented native limitation. Passing avatar tests alone
      must not mark the broader composition scope complete.

## Standalone SearchBar — planning and native-mapping assessment

**Status: proposed Phase 15 Stage 3 follow-up, 2026-11-03. Documentation and
bounded assessment only; no implementation, API admission or architecture approval.**
This extends the [existing roadmap](../ROADMAP.md#stage-3-follow-up-standalone-searchbar),
not the toolbar-slot admission. Phase 15 remains open. The unrelated menu,
centerTitle and composition work retains its own scope and approvals.

### Scope and the three search surfaces

Developers should be able to place a SearchBar in ordinary application content,
with or without Scaffold/AppBar and independently of `AppBar.search`.

| Surface | Responsibility |
| --- | --- |
| Visible entry | A native content-positioned affordance showing hint/current query; activating it requests the associated search owner to open. It is not a second live editor. |
| Active editor | Existing MDC SearchView EditText / UIKit UISearchController search field. Native owns selection, composition, keyboard, focus and editing interaction. Its active position may differ from the entry. |
| Results | Existing measured search presentation root containing ordinary Dart application widgets. The application supplies search logic/data. Native owns presentation and Dart owns results layout/State. |

This is deliberately narrower than Flutter SearchBar's editable-in-place
contract. Do not market the proposed native entry as a source-compatible Flutter
SearchBar. An independently editable field with always-in-page results is a
different contract and is not admitted here. Do not add a search engine,
results renderer, route, navigation coordinator or synchronization mechanism.

### Proposed public usage and association

**Review candidate only, not usable public API.** Prefer one `SearchBar` widget
with two explicit construction roles, reusing the existing owner implementation:

- `SearchBar(...)` owns one search configuration and its one visible entry. It
  takes required `AppBarSearchController controller`, exactly one of `results` /
  `resultsBuilder`, and the existing `hintText`, `queryTextStyle`, `onChanged`,
  `onSubmitted`, `onActiveChanged`, `retainResultsOnClose = false` semantics.
  Proposed additional Flutter-shaped inputs are `key`, `constraints` and
  `enabled = true`. No AppBar is required. `placement` and `entry` are absent:
  content position comes from application layout, not AppBar configuration.
- `SearchBar.entry(...)` references an existing same-page search owner by
  required `AppBarSearchController controller`; it does not attach another owner.
  Proposed inputs are only `key`, `constraints` and `enabled = true`. It inherits
  hint/query from the owner and installs no query/results/activity callbacks.
  It can reference `AppBarSearch` only when that owner explicitly uses
  `entry: AppBarSearchEntry.none`. This is a new association promise requiring
  approval; controller attachment alone currently does not implement it.

Conceptual proposed usage (not public Dart API; named result components are
dedicated application widget classes, not widget-returning helpers):

```text
Content-only screen, no AppBar.search:
  application State owns search = AppBarSearchController()
  Column(children: [
    SearchBar(controller: search, hintText: 'Find documents',
      resultsBuilder: (context, query) => DocumentResults(query: query)),
    Expanded(child: DocumentList()),
  ])

Content entry for an existing AppBar search owner:
  Scaffold(
    appBar: AppBar(title: Text('Documents'), search: AppBarSearch(
      controller: search, entry: AppBarSearchEntry.none,
      retainResultsOnClose: true,
      resultsBuilder: (context, query) => DocumentResults(query: query))),
    body: Column(children: [
      SearchBar.entry(controller: search),
      Expanded(child: DocumentList()),
    ]))
```

The application creates/disposes its controller in State lifecycle, after owner
detachment; neither entries nor results dispose a borrowed controller. Results
start asynchronous work in their widget lifecycle, not the builder. Reuse exactly
one native editor/results owner and the current query events. User edits update
the controller before the current onChanged; programmatic changes have no user
echo; submission has no forced navigation or dismissal. `isActive` remains
completed native presentation, not keyboard visibility or a readiness barrier.

Proposed association invariants:

1. One controller attaches to one owner. One owner has at most one visible
   SearchBar entry, either its own content entry, its AppBar entry or the explicit
   external entry. Reject duplicate/orphan/cross-page references before effects;
   never suppress an existing AppBar default automatically to accommodate one.
   Multiple distinct inactive owners need distinct controllers; simultaneous
   presentations remain subject to current native presentation restrictions.
2. Resolve entry and owner by exact mounted logical identities, route/presentation
   context and existing native registry association, independent of sibling build
   order. Same-batch association must be prevalidated; do not queue an orphan
   entry waiting for an owner. No controller pointer or nil presenter alone proves
   authority. Scope is the same live page/presentation root, not cross-route/global.
3. Entry role and external owner reference are construction-only in this candidate.
   Explicit teardown/remount is required to change them; do not reuse the separate
   unapproved hidden-entry-reconfiguration proposal. Ordinary owner controller,
   query/style/callback/retention updates retain ADR-0044 semantics. For a borrowed
   entry, replacing its owner's controller requires remounting/rebinding that entry
   explicitly; otherwise reject the inconsistent association before effects.
4. Removing just an external entry must not dispose the owner's results or close
   an otherwise live presentation: this candidate uses it as an activation
   affordance, not a replacement transition anchor for an AppBar owner. Unlink
   that exact reference and never restore focus to the removed entry. Removing
   the content-owning SearchBar removes its connected anchor, owner and results
   through the existing dismissal/removal completion rules. Route/sheet removal
   reuses the current removal handoff; no coordinator or delayed rebind is
   introduced. Content-owner teardown needs proof and approval; if existing
   owners cannot express it, return the precise gap.

### Existing abstractions and ownership analysis

Existing abstractions inspected:
- `AppBarSearch`, `AppBarSearchController`, `_AppBarSearchControl` /
  `_AppBarSearchElement` in `packages/natively_widgets/lib/src/app_bar_search.dart`;
  AppBar projection, retained-entry preflight and intrinsic measurement.
- `NativeControlElement`, ordinary layout/reconciliation, measured presentation
  roots, native-model mutation/events and both Dev/FFI transport contracts.
- Android `NativelyAppBarSearch`, SearchBar/SearchView, construction-theme refresh,
  Activity Back, modal-accessibility teardown and exact results-release authority.
- iOS `NativelyAppBarSearch`, retained UISearchController/results controller,
  exact route binding, direct presentation and owner-removal completion.
- ADR-0045 subtree hosting and the existing composition plans: useful native
  hosting precedent, not permission to put a search editor in a title/action slot.

Reason a new abstraction is necessary:
- A public content widget/entry reference expresses application positioning that
  AppBar projection cannot. Extend existing internal search owners rather than
  introducing another controller, results host or lifecycle subsystem. Exact
  public naming and whether both constructors are necessary require review.

Ownership analysis:
- Dart owns: immutable configuration, application controller/data, content
  constraints/position, query-driven results composition, State and lifetime policy.
- Natively owns: validation, logical entry-owner association, native intrinsic
  measurement translation, current event routing and existing publication/cleanup.
- Native platform owns: entry internals, active editor, focus/IME/selection,
  native results containment/presentation, adaptive placement, motion, dismissal
  and accessibility interaction.

Platform requirement being satisfied: a content entry and modal search surface
have different geometry and can have different native identity; an Android
connected transition also needs its actual entry anchor. UIKit needs an exact
presentation context and completion before owned presentation teardown.

Why existing ownership is insufficient: current admission/association requires
an AppBar search projection and AppBar `searchNode`; it cannot publish a content
entry or bind a body-only owner. Extend those same owners and exact release checks;
do not make an invisible AppBar, stale-state replay or a new state machine.
Owning modules remain `natively_widgets` (public composition),
`natively_native_model` (neutral association if approved), native hosts
(UIKit/MDC), and existing measurement/transport/runtime adapters for their current
responsibilities. Layout never depends on native/FFI internals.

### Android mapping: standalone differs from AppBarWithSearch

The checkout pins **MDC 1.14.0** in Counter's Android build; its
`NativelyAppBarSearchTheme` uses the Expressive AppBarWithSearch overlay and
contained SearchView. Google's [pinned Search guide](https://github.com/material-components/material-components-android/blob/1.14.0/docs/components/Search.md)
and [pinned style resources](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/search/res/values/styles.xml)
are the authority, rather than a Compose example or current AppBar screenshot.

| Configuration | Native mapping / scope |
| --- | --- |
| Proposed standalone entry default | `Widget.Material3Expressive.SearchBar`, in ordinary content with the current Expressive theme: inherited `hideNavigationIcon=false` (search magnifier visible), `textCentered=false` (start-aligned query/hint, respecting direction). Do not inherit the AppBar overlay accidentally. |
| Current AppBar search | `ThemeOverlay.Material3Expressive.AppBarWithSearch` selects `SearchBar.CenteredText.AppBarWithSearch`: centered text and hidden leading icon. Preserve this existing choice for all AppBar entry/placement combinations. |
| Explicit native alternatives assessed | CenteredText selects centered text/iconless entry; the noncentered and Outlined native styles, icon/tint, text appearance, background tint, stroke/shape and elevation have native APIs/resources. Availability does not admit arbitrary Flutter state/shape/padding policies. A finite Android style selector/override API needs separate approval. |
| Proposed content-owning active surface | Existing owner uses native `SearchView.setupWithSearchBar(actualContentEntry)` with the ordinary Expressive SearchView style. This supplies native connected expansion/collapse and supported predictive-back integration; results stay in the same measured root. No placeholder/invisible anchor. |
| Borrowed entry for AppBar `entry: none` | Use a standalone-styled body entry to request the existing owner's open command. Retain that owner's current SearchView style, no-anchor presentation and dismissal; do not call setupWithSearchBar on this external reference or promise connected morphing. Removing only the affordance leaves its owner live. A connected borrowed-entry transition would need another explicit mapping/approval and is outside this candidate. |
| Contained Expressive AppBar transition | Google's guide ties `SearchView.AppBarWithSearch` to an AppBarLayout assembly. Do not promise that contained spring transition for an arbitrary body entry, wrap the body in an AppBarLayout just to obtain it, or change AppBar search's current transition. |

SearchBar is a Toolbar-based entry with a text display, not EditText. Actual input
is in SearchView. Public styling must preserve MDC's background/shape machinery;
the guide disallows arbitrary `android:background` replacement. Native default
margins and adaptive width policies are container-sensitive: Dart owns external
spacing/constraints; detached intrinsic fitting must separate native control
insets from AppBarLayout-only margins. No copied Flutter 360/800/56 geometry.
Ordinary fixed/content scrolling is sufficient; scroll-away/lift coordination
with AppBarLayout is not added. A scrolled-off or removed anchor is a bounded
question below, not permission to fabricate animation geometry.

MDC documents native slide-up/down presentation without a connected SearchBar,
not connected morphing. Reuse the existing AppBar none-entry path for a borrowed
entry; do not add another no-anchor owning form here. Unreferenced AppBar search
is unchanged. Back/IME and native sibling accessibility handling reuse current
owners, including restoration before removal.

### iOS mapping: content entry, native editing and results

Apple documents [UISearchBar](https://developer.apple.com/documentation/uikit/uisearchbar)
and [UISearchTextField](https://developer.apple.com/documentation/uikit/uisearchtextfield)
as public controls, and [UISearchController](https://developer.apple.com/documentation/uikit/uisearchcontroller)
as the editor/results presentation owner. The latter permits incorporating its
searchBar into an application's interface. A bare UISearchTextField does not
itself supply a results controller, presentation or dismissal lifecycle.

Preferred candidate: a separate ordinary **UISearchBar in application content**
as the idle entry; its public [should-begin-editing delegate](https://developer.apple.com/documentation/uikit/uisearchbardelegate/searchbarshouldbeginediting(_:)) requests the existing
owner's direct presentation and returns false. Only the retained
UISearchController's search field becomes the active editor. Mirror current
query/hint to the inactive entry through existing configuration/event updates;
never replay stale query, selection or focus into the active editor. This reuses
the previously verified separate-entry/direct-presentation technique, not its
retired navigation-title placement. A content-positioned controller-owned
searchBar is a documented alternative to assess only if the narrow probe shows
the preferred candidate cannot satisfy the requirement; no parallel editing path.

The existing exact live route/search/controller/results-root association remains
authority after dismissal; no `navigationItem.searchController` association is
installed for a body-only owner. Set/restore the real page [presentation context](https://developer.apple.com/documentation/uikit/uiviewcontroller/definespresentationcontext)
through existing ownership; UIKit's presenting hierarchy performs results
containment. Reuse the established navigation-controller presenter when contained
(page otherwise), so iPad navigation chrome does not cover the active editor.
Do not add the results view as an uncontained child or use the tvOS-only
UISearchContainerViewController as an iOS fallback. Ordinary root screens must
bind the existing root presentation context without requiring a synthetic route.

Native activation makes the active field first responder under the existing
search policy. The content entry never opens a competing keyboard. Native Cancel,
outside dismissal/adaptation and explicit controller.close use current native
completion and deduplicated activity/results events. Keyboard hiding alone is
not dismissal. Restore entry accessibility focus only through valid native focus
behavior to the still-mounted entry; removal must not focus a retired view.
UIKit decides compact/wide/iPad and newer-OS active placement; a body field does
not force the active editor to stay in the body or at the top of the screen.
UISearchBar's native icon/hint fitting and material may differ from Android.
No Android-equivalent morph, fixed dimensions, glass imitation or forced
cross-platform hint alignment is promised.

**Preserved stop condition:** never install the content entry in
`navigationItem.titleView`. No inline title SearchBar/UISearchTextField, alignment
offset, forced height or replacement of the retired field is authorized.
AppBar adaptive/icon/field/none and both placements retain ADR-0044 behavior.

### Defaults, styling, clearing, runtime alternatives and no-ops

- Proposed defaults: no activation/autofocus on mount/rebuild; null hint; native
  entry appearance, magnifier, hint alignment and native query clear/cancel policy;
  enabled true; default results disposal only after confirmed dismissal.
  `constraints=null` means parent constraints plus native intrinsic information,
  not Flutter SearchBarTheme sizing. Theme changes refresh omitted fields.
- Proposed explicit scope is the existing active-only `queryTextStyle` subset
  (color/family/size/weight/style) and hint, plus constraints/enabled. Partial query
  overrides merge into the editor's current native traits. Clearing restores the
  current native default on that editor; it does not style the idle hint, icon,
  surface or transition snapshots. Each idle entry clears its hint back to its
  native empty-hint behavior. Programmatic controller.clear has no user echo;
  native clear reports an actual user edit. Do not force identical Cancel/Back
  query retention across platforms.
- Proposed enabled=false disables entry activation and active-editor input using
  native enabled controls, without erasing query/results or treating it as a
  close command. Native disabled appearance is deliberate platform variation;
  validation must establish focus/IME behavior before this parameter is admitted.
  Entry-only enabled controls that entry, while owner configuration controls the
  editor. These are distinct scopes, explicitly documented in the API review.
- Flutter stateful visual properties are audited separately; native static
  alternatives are not grounds to silently narrow the Flutter types. No finite
  Android style selector or iOS customization bag is admitted by this assessment.
  If later approved, omission/clearing must restore each *current* native default
  on retained updates and construction-theme refresh, not an initial snapshot.
- Android target: existing application floor API24+, bundled MDC1.14.0 (library
  floor API23 does not lower the application floor). Public connected search is
  available without an Expressive-only OS floor. Pre-predictive-back runtimes use
  existing Activity Back dismissal; absence of predictive progress is a native
  motion limitation, not loss of dismissal. Reuse existing API24 editor/results
  evidence only for those unchanged mechanisms; standalone input is unverified.
- iOS target: package floor iOS16+, UISearchBar / UISearchController and public
  searchTextField APIs predate it. Baseline direct native presentation is the
  proposed older-runtime path, without requesting newer navigation placements.
  iOS16–25 uses its native appearance, with no Liquid Glass imitation. Existing
  iOS26.4/27.0 evidence is not proof of older execution or standalone containment.
  Do not alter Counter's Xcode target settings to resolve historical metadata.
- No essential query, activation, results, submit or dismissal no-op is proposed.
  The initial candidate has no platform-only style parameters requiring no-ops.
  If future Android icon/centering/outlined selectors are admitted, explicitly
  deciding/documenting/testing their iOS no-op is preferable to emulation; this
  is an approval candidate, not a selected or implemented contract. Existing
  unrelated AppBar no-ops/fallbacks remain unchanged. macOS is outside this
  assessment; there is no silent TextField substitute.
- Host protocol is independent of OS availability. Existing AppBar search/entry
  capabilities do not advertise a body owner or external entry association. A
  missing new capability must fail before effects with an upgrade/adaptation path;
  never transmit unknown fields or silently drop the entry. Concrete wire names,
  versions and identifiers are unallocated pending approval.

### Reused evidence and smallest unresolved probes

Reuse ADR-0044's [query/retention evidence](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/query-retention-implementation.md),
[construction-theme assessment](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/android-theme-amendment.md),
[entry implementation report](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/search-entry-options-2026-10-31/implementation/README.md),
[direct-results reopen correction](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/search-corrections-2026-10-31/results-reopen-followup/README.md)
and [inline retirement evidence](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/search-followup-2026-11-01/README.md).
Historical title-view candidates are evidence about presentation technique only,
not permission to restore that placement. Source inspection in this assessment
confirmed current ownership and MDC resources; no devices or probes were run.

Only these architecture-relevant questions remain before implementation approval:

| Precise question | Smallest later probe / decision signal |
| --- | --- |
| Android: does an ordinary content SearchBar, outside AppBarLayout, connected to ordinary Expressive SearchView preserve correct anchor geometry, input, native Back and accessibility restoration, including after content scroll? | One independent native content screen, one real bar/SearchView pair with explicit standalone styles, fixed then scrolled entry; capture bounds and opening/closing, type/submit, Back/cancel, remove anchor while active. Reuse current theme/back evidence; do not survey other frameworks or try contained style variants. |
| iOS: can a separate content UISearchBar activate the existing direct presentation with usable first responder/results on an ordinary root and contained page, without being reparented or changing body geometry? | One independent UIKit content fixture using the existing proven should-begin redirect; type/submit, Cancel/reopen, keyboard hiding, root versus navigation presenter and iPad adaptation. Record entry/editor identity, responder, results containment, bounds and completion. Compare controller-owned content searchBar only if this candidate fails. |
| Can existing exact association/removal/release owners validate a content-only owner and borrowed entry, including entry removal during active presentation, without an AppBar identity? | A focused source/validation design and then one teardown regression per platform after approval. If it requires a new queue or lifecycle machine, stop and return the ownership gap for review. |

Use only existing owner-approved devices for later probes; new devices need
explicit approval. Older-runtime execution remains a required validation gap,
not an invitation to create a simulator. Documentation and resources answer the
style/default question now; no additional style survey is needed.

### Required tests and completion criteria (all pending)

- **Public semantics / independent oracle:** exact pinned signature audit,
  source deviations, key/constraint behavior and enabled semantics; native-entry
  versus inline-editor distinction; one results source, initial/programmatic/user
  edits, selection/composition-only changes, current callbacks, clear/submit and
  completed activity. Flutter fixtures establish only claimed common semantics;
  native reference fixtures independently establish platform behavior.
- **Association / public examples:** body-only without AppBar/Scaffold; explicit
  AppBar none-entry plus content reference; reject duplicate entries/owners,
  orphan/cross-route references and unsupported properties before effects,
  including same-batch mount order. Prove all existing AppBar placement × entry
  defaults, headings, collapse, overflow and construction-only rules unchanged.
- **Independent native references / actual input:** ordinary MDC standalone
  icon/start alignment and connected motion versus existing AppBar contained
  motion; matched UIKit content/direct presentation. Genuine taps, text/IME
  composition, hardware and software submit, clear, keyboard hide, Back/Cancel,
  interrupted opening/dismissal, results interactions, root/page/sheet and reopen.
  Inspected frames plus responder/containment evidence, not positive bounds alone.
- **Accessibility:** TalkBack/VoiceOver search purpose, one entry/editor target,
  keyboard focus and traversal, disabled state, native modal isolation/restoration,
  focus after dismissal/removal, large text, RTL, light/dark, contrast and reduced
  motion. No duplicate labels or dead entry gestures.
- **Retained updates / lifetimes:** compatible keys/State/native IDs, no-op parent
  rebuilds, current query/hint/callback/style updates while hidden/opening/active/
  dismissing, native entry mirror without stale editor replay; controller
  replacement/entry remount; default disposal, cancelled-close retention,
  retainResultsOnClose hidden query policy and irreversible release; async work
  cannot update disposed results. Remove entry, owner, page/sheet while open;
  stale native callbacks and one-use release proofs cannot affect a new lifetime.
- **Theme / layout / compatibility:** omitted, partial and cleared styles;
  construction-theme changes reuse the accepted Android identity/IME exception
  only after its extension to content is approved. Preserve results-root State and
  current native text, report ended composition once. Native intrinsic fitting,
  narrow/wide/rotation/scroll/insets and metric invalidation obey constraints;
  no arbitrary geometry or double safe-area/keyboard consumption. Exercise API24
  and supported older iOS plus newer native branches, distinguishing availability
  from execution. Test each later admitted no-op on both sides of its boundary.
- **Reload/restart / transport:** hot reload preserves compatible owner, entry and
  results and obeys construction-only association validation; native code changes
  require rebuild. Hot restart clears registry, presentation, Back/a11y, delegates,
  callbacks, controllers' old attachment and results before new bootstrap. Dev
  and FFI must preflight the same association and capability semantics, including
  malformed/missing/unknown protocol requests and failed-batch recovery. Record
  unavailable Live Dev execution explicitly rather than claim parity from bytes.

Completion requires the later approvals below, narrow probes resolved, required
tests passing with scoped evidence, repeated complete API audit, and only then a
SUPPORTED_SURFACE update. Deferred APIs and not-admitted APIs remain separate;
passing one entry or platform does not complete standalone search or Phase 15.

### Outstanding approval decisions

1. **Public API:** accept/revise the two construction roles, required narrowed
   AppBarSearchController, reused results/query/lifetime inputs, constraints/enabled
   contracts and explicit deviation from Flutter's in-place editing, optional
   controller and visual defaults. No SearchAnchor/SearchController rename or
   alias, no unchanged-import compatibility claim. Approve the complete
   [31-parameter audit](../API_FIDELITY.md#standalone-searchbar--proposed-api-audit-2026-11-03),
   not just the examples. Decide any platform style selectors/no-ops separately.
2. **ADR-0044 ownership amendment:** permit a content/root search owner without
   AppBar, exact same-page entry association, duplicate validation, construction-
   only reference changes, content-owner/anchor teardown and extension of the existing
   route-removal/release authority. Accept the preferred UIKit separate-content
   entry/direct presentation only after the bounded containment/focus probe.
3. **Capability admission:** record Class A entry plus Class C native editing/
   presentation (native composition where needed); materialize one native entry,
   reuse one active editor/results root. Approve runtime matrix, native disabled
   behavior and extending Android construction-theme identity exception to content.
   No new platform dependency or layout owner is proposed.
4. **Native model / wire / measurement:** decide whether existing search node and
   root association can be extended with an explicit content entry reference, or
   a dedicated entry node is necessary; require evidence before adding a type.
   Specify exact neutral properties, independent capability/version negotiation,
   whole-batch validation, intrinsic request/cache identity, exports/Dev metadata
   and any format changes in FFI_ABI before implementation. Allocate identifiers
   only in that approval; existing search/entry capability 1 and ABI8 are not
   blanket authorization. Prefer unchanged activity/query/results events and
   publication protocol; any required change returns for review.

The current task approves recording these decisions, not answering them on the
owner's behalf. No production code, device operation or supported-surface change
is part of this assessment.

## Related records

- [Reusable subtree-hosting proposal — ADR-0045](../adr/0045-native-subtree-hosting-for-appbar-composition.md)
  is narrowly approved and implemented experimentally; see its runtime limits.
- [Complete repeated API audit](appbar-avatar-api-audit-2026-11-03.md)
- [Avatar architecture gate, fixture/validation plan and remaining targets](appbar-avatar-hosting-gate-2026-11-03.md)
- [Initial composition assessment](appbar-widget-composition-assessment-2026-11-02.md)
  records the earlier investigation, including historical leading-placement gaps.
- [Android leading implementation](../tasks/stage_3_appbar_evidence/android_leading_2026-11-02/implementation-followup.md)
- [Android overflow correction](../tasks/stage_3_appbar_evidence/android_leading_2026-11-02/overflow-followup.md)
- [ADR-0041](../adr/0041-appbar-leading-and-native-up-navigation.md)

This scope record does not approve additional APIs. See the
[avatar implementation report](../tasks/app_bar_avatar_2026-11-03/README.md) for
implemented cases, independent references, tests and remaining verification.
Passing avatar cases does not complete broader composition or Phase 15.

The [logo/status/count implementation record](../tasks/app_bar_composition_2026-11-03/README.md)
extends examples and acceptance coverage, not the architecture or public API.
Its ordinary-title transition checks must be read with their recorded outcomes;
a successful callback alone does not establish visual acceptance.

## Application-defined native menus — proposal pending

The [menu task specification and acceptance ledger](../tasks/app_bar_native_menu_2026-11-03/README.md)
and [proposed ADR-0047](../adr/0047-appbar-application-native-menus.md) define the
next bounded slice: flat application-defined native actions on existing AppBar
buttons, including icon/avatar triggers, with native overflow submenu projection.
The [pinned API audit](../tasks/app_bar_native_menu_2026-11-03/api-audit.md) and
[concrete Dart examples](../tasks/app_bar_native_menu_2026-11-03/proposed-api.md)
are proposals, not admitted public APIs. Owner approval is required before the
public compatibility/property/event/capability changes are implemented.

Official Apple/Material guidance is mapped to public UIKit and pinned MDC APIs.
The proposed Android path uses baseline native AppCompat menus under the existing
Expressive-compatible theme; Material currently lists the newer Expressive
Android Views menu variant as unavailable. Native appearance, placement, sizing,
selection, dismissal, animation and accessibility remain platform-owned. Menu
implementation, application input, inspected visuals and admission are pending;
this entry closes no composition checkbox or Phase 15 requirement.
