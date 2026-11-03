# Shared AppBar.centerTitle

The owner approved the four scoped decisions and ADR-0042 amendment on
3 November 2026. See [the implementation and acceptance report](implementation.md)
for the current result, fresh regressions and application evidence. The proposal
below is retained as the reviewed assessment; its future-tense wording and
assessment-only evidence describe the pre-implementation state.

Assessment date: 3 November 2026.
Baseline repository revision: `180ecfdb1b93c4b8e4f9482cf88cb81a053ea240`, with the
owner's existing working changes preserved. Normative approval is recorded in
[ADR-0042](../../adr/0042-native-appbar-large-titles.md#accepted-amendment--shared-compact-centertitle-2026-11-03).

Recommendation: add nullable `AppBar.centerTitle` as a **compact-title native
placement preference**. Reuse Android's existing compact alignment mapping. Keep
expanded placement independent. On iOS retain the existing navigation-bar
representation and explicitly document both values as no-ops. Do not infer
Flutter presentation from the shared parameter name.

## 1. Proposed public API and adjacent compatibility documentation

This is the proposed addition to the existing constructor, not a replacement
constructor or an API available today:

```dart
// Proposed constructor entry: this.centerTitle,

/// Native placement preference for the compact AppBar title.
///
/// Null preserves native defaults, unless AndroidAppBarStyle.titleAlignment
/// supplies an explicit compact alignment. No Flutter AppBarTheme.centerTitle
/// lookup is performed.
///
/// Android: true requests native compact centering; false requests logical
/// start. An explicit AndroidAppBarStyle.titleAlignment takes precedence.
/// Plain title and subtitle move together. A composed standard title uses
/// native Toolbar custom-child gravity; this does not align its descendants.
/// Centering is relative to the retained Toolbar's native title region, not
/// necessarily the whole AppBar. Controls and integrated search can constrain,
/// shift, truncate, or leave no visible title space.
///
/// Expanded resting placement is unaffected; native collapse motion may reflect
/// the changed compact target. Configure Android's expandedTitleAlignment
/// separately. This property does not enable composed
/// expanded titles or a composed title plus an external subtitle.
///
/// iOS: null, true and false all preserve UIKit placement, including large
/// titles, titleView allocation, search and navigation transitions. True does
/// not guarantee a centered large title. False does not force a leading
/// compact title. Neither value changes text alignment inside a title view.
/// This compatibility no-op also applies on later OS versions until a newer
/// native alignment mapping is independently verified and admitted.
///
/// Clearing this preference reveals any explicit Android compact override;
/// clearing both restores the native default without replacing the title.
final bool? centerTitle;
```

Proposed usage (requires implementation and approval first):

```dart
AppBar(
  title: const Text('Messages'),
  subtitle: const Text('Work account'),
  titleSize: AppBarTitleSize.large,
  centerTitle: true,
  android: const AndroidAppBarStyle(
    expandedTitleAlignment: AndroidAppBarTitleAlignment.start,
  ),
)
```

Android requests a centered compact title/subtitle while preserving an explicitly
start-aligned expanded title/subtitle. On iOS the shared preference and Android
style are no-ops: UIKit retains its compact/large-title placement. Subtitle content
and styling remain intentionally absent on iOS 16–25; the existing iOS 26+ managed
subtitle mapping is unchanged. Native controls, search and available space still
govern what is visible. This example does not promise matching platform geometry.

### Values, precedence and clearing

Here `A` is `android.titleAlignment`, `E` is
`android.expandedTitleAlignment`. “Native default” means the existing selected
representation's default, not a new hard-coded `false`.

| Configuration | Android compact title + native subtitle | Android expanded title + subtitle | iOS compact / expanded / composed |
| --- | --- | --- | --- |
| `centerTitle: null`, A absent | Existing native default | E if supplied; otherwise native default | Existing UIKit placement |
| `centerTitle: true`, A absent | Native center request | E if supplied; otherwise native default | Documented no-op; compact commonly already centered, expanded remains native leading placement in the existing representation |
| `centerTitle: false`, A absent | Native logical start request; right in RTL | E if supplied; otherwise native default | Documented no-op; compact is not forced to logical start; expanded remains native |
| `true`, A=`start` | Start: platform-specific compact override wins | E independently | Both inputs have no placement effect |
| `false`, A=`center` | Center: platform-specific compact override wins | E independently | Both inputs have no placement effect |
| A cleared to null, shared value still present | Shared true/false becomes effective | Unchanged | Unchanged |
| Shared cleared, A still present | A remains effective | Unchanged | Unchanged |
| Shared and A cleared | Restore native compact default, including native subtitle default | Unchanged | Unchanged |
| E cleared | Compact unchanged | Restore native expanded default | Unchanged |

Resolution is per channel, before publication and intrinsic measurement:

```text
Android compact = android.titleAlignment
                  ?? (centerTitle == null ? absent : centerTitle ? center : start)
Android expanded = android.expandedTitleAlignment
iOS             = no shared or Android alignment projection
```

Supplying both shared and Android-specific intent is valid; it does not throw or
produce competing native assignments. `null` is not an imperative reset of the
other input. A null Android style and an alignment-null style are equivalent for
this resolution. An explicit existing expanded alignment on a standard plain bar
retains its current behavior; it is not synthesized from the shared property.

### Exact content scope

| Content | Effect of shared property on Android | Effect on iOS |
| --- | --- | --- |
| Standard plain title, including component-wrapped Text | Compact native title placement | No-op |
| Medium/large plain title, collapsed state | Compact native title placement via CTL collapsed gravity and Toolbar centering | No-op |
| Medium/large plain title, expanded state, including static noncollapsing bars | None; E controls it independently | No-op; no new large-title policy |
| Plain external subtitle | Follows compact request with native title; expanded subtitle unaffected by shared property | No-op for alignment; existing subtitle availability unchanged |
| Composed standard title | Places the existing hosted root using Toolbar START or CENTER_HORIZONTAL gravity | Existing UINavigationItem.titleView placement remains UIKit-owned |
| Text/Row/Column inside a composed title | No descendant `Text.textAlign`, mainAxisAlignment, crossAxisAlignment or writing-direction change | Same |
| No title / no subtitle | No visible content introduced; preference can apply to a later compatible content update | Same no-op |
| Composed title + external subtitle, composed medium/large, or explicit expanded intent with composed title | Existing rejection remains; shared compact preference alone does not become expanded intent | Existing validation remains, including the explicit Android expanded-intent check |

“Expanded unaffected” refers to expanded resting alignment. During collapse,
MDC interpolates toward its compact target using its existing native motion;
changing that target can change intermediate title positions. No transition
freeze, custom morph or reapplication of native scroll offsets is proposed.

The compact-only recommendation matches the scope of Flutter **AppBar**.
Applying the shared boolean to both phases was considered and is not recommended:
it would silently change the independent expanded channel and add a non-Flutter
meaning to this parameter. An owner may choose that different contract before
implementation, but the resolution, documentation and tests would need revision.

## 2. Existing native mappings and their limits

### Android — supported existing mechanisms, proposed shared alias

MDC **1.14.0**, Material 3 Expressive, is the current dependency. The existing
`NativelyAppBar.configure` already maps compact center/start to both
`MaterialToolbar.setTitleCentered` / `setSubtitleCentered` and CTL's collapsed
title gravity. Explicit expanded alignment changes CTL's expanded title gravity.
Only horizontal gravity bits change; native vertical placement, typography,
margins, collapsing text layout and transitions remain native-owned. The shared
proposal only feeds that existing compact channel.

The plain-label center algorithm targets the **Toolbar midpoint**, reducing the
label width symmetrically when nearby native children constrain it. It is not
the midpoint of an arbitrary residual gap. Start uses native content insets and
logical direction. Configured rich/passive leading is an already-approved sibling
before the weighted Toolbar; the compact midpoint is therefore the midpoint of
that remaining Toolbar. Native navigation/up icons are instead inside Toolbar.
Expanded CTL content continues using its own native title bounds and margins.
See [MDC source](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/appbar/MaterialToolbar.java)
and [accepted leading mapping](../../adr/0041-appbar-leading-and-native-up-navigation.md#accepted-amendment--retained-native-leading-sibling-2026-11-02).

A composed title is a Toolbar custom child, not the native label. Native center
gravity attempts to center the child group and can shift it to fit neighboring
controls. It does not acquire MaterialToolbar's symmetric label narrowing.
Natively's existing finite slot offer, child layout and clipping still apply.
No global/full-bar centering promise, width balancing, invisible balancing action,
forced offset or second fitting algorithm is proposed.

Automatic search uses its existing separate native row. Integrated search shares
Toolbar allocation and may leave zero title width; native custom-child placement
can differ from label placement. Opening search can cover/hide the title. The
preference does not reserve space, move search, alter search construction-only
entry rules, dismiss search, or reset its controller/results. Search and menus
keep their existing owners. LTR/RTL changes logical start; `Text.textDirection`
continues to affect only text, not the bar's alignment axis.

### iOS — assess true and false independently

The current plain representation uses `UINavigationItem.title`, existing native
title attributes, managed iOS 26+ subtitle properties, and
`UINavigationController` large-title behavior. Composed standard titles already
use the approved `UINavigationItem.titleView` host. UIKit owns positioning,
fitting, back/action allocation, search and animated transitions in both cases.

* **True:** ordinary compact UIKit presentation often already centers the title,
  but retaining that default does not enforce a new alignment. There is no
  isolated public setter in the inspected SDK 27.1 that makes both the managed
  compact and large title centered while preserving this representation.
* **False:** ordinary compact titles may remain centered. Changing a label's
  `textAlignment` or an attributed paragraph affects content within its own
  bounds, not where UINavigationBar allocates the title. It cannot establish a
  leading compact-title contract. Native expanded leading placement is a default,
  not evidence that the boolean controls it.

Consequently the recommended initial compatibility contract is a tested no-op
for **both explicit values** on iOS, in LTR and RTL, with and without leading,
actions or search. It changes neither layout nor native item/titleView identity.
No exception is justified solely by an unavailable alignment option. It is an
explicit native-presentation deviation, not a promise to honor alignment visually.

Public alternatives were checked, rather than assuming no API could exist:

| Candidate | Assessment |
| --- | --- |
| Keep ordinary compact native centering for true | Preserves representation; useful native default, not a controllable all-context placement guarantee |
| `UINavigationItem.style = .browser` / `.editor` (iOS 16+) for false | Public leading-title alternatives, but also change center-item/overflow behavior; editor changes the back button. Switching the navigation style to implement a boolean is a different native navigation contract. Not proposed or newly admitted |
| Existing custom titleView + UILabel/paragraph alignment | Affects inner text; UIKit still owns titleView placement. Not equivalent to leading/center placement of the title in the bar |
| New titleView/custom large-title renderer, title-position offsets, replacement navigation layout, disabling large titles, or direction tricks | Violates task scope or changes existing ownership/semantics; rejected |
| `UINavigationItem.titleAlignment` | Apple now documents automatic/center/leading preferences **introduced in iOS 27.2**. The installed SDK is 27.1 and does not declare it. This is a concrete future native path, not verified support. Effects on large titles, subtitle placement, custom titleView, search and transitions need independent admission evidence |

The 27.2 finding prevents a timeless claim that UIKit can never expose alignment.
The recommended initial no-op is also used when this host runs on later systems:
it does not opt into a new API merely because it is available. A later version
may admit a conditional 27.2+ mapping with a documented older-runtime no-op, but
must first verify each value and each affected title representation. No new SDK,
simulator, runtime selector access or dependency is required for this proposal.
Primary sources: [titleView](https://developer.apple.com/documentation/uikit/uinavigationitem/titleview),
[item style](https://developer.apple.com/documentation/uikit/uinavigationitem/style),
[new alignment preference](https://developer.apple.com/documentation/uikit/uinavigationitem/titlealignment-swift.property).
The [evidence record](evidence/README.md) separates these documentation findings
from actual native execution.

## 3. Retained updates, omission and native identity

Resolve configuration from the **current** widget, using the existing AppBar
Element's configuration/diff path. Do not store the previous boolean as a second
authoritative state. The mounted compact property remains absent for unresolved
native default, `1` for explicit start and `2` for explicit center. Clearing emits
the existing property removal/null through the normal diff; host absence resolves
to measurement value `0` and native defaults. Never encode null as false.

The existing native label path restores captured native title/subtitle centering
defaults and per-variant CTL gravity. The composed path restores its existing
START + CENTER_VERTICAL custom-child default, which is distinct from themed
plain-label defaults. No style default is copied from a screenshot or Flutter.

An alignment-only compatible update must retain the AppBar Element/native node,
Toolbar, UINavigationItem, same-variant CTL, native actions/leading, hosted title
root and compatible descendant State. No new key, destroy/create, release,
navigation transaction or subtree reparent is needed. Variant changes and
plain↔composed switches retain only the identity already promised by their
existing contracts; this proposal does not expand those guarantees.

Android fitting must use the same resolved compact intent as publication, so an
alignment change can invalidate an affected intrinsic cache entry and remeasure
through the existing owner. Equal resolved intent must not create redundant native
assignments; the existing measurement cache handles repeated equal requests.
iOS shared preference changes produce no alignment mutation or alignment-dependent
measurement request. Do not write native focus, scroll/collapse offsets or
selection to synchronize a retained update. UIKit/Android continue active motion
and search under existing rules.

## 4. Exact capability, measurement and protocol delta

**No new native capability, wire field, measurement record, opcode, event, version
reservation, transport or native node type is required.**

| Existing owner | Required post-approval change |
| --- | --- |
| `natively_widgets` AppBar / `_AppBarElement` | Add nullable public constructor entry + final field + adjacent docs. Resolve shared compact fallback before capability validation/configuration. Reuse the existing private Element; no resolver class/service |
| Existing Android content projection | Gate nondefault effective alignment on `appBarContentVersion == 1`, including false; reject incompatible hosts before publication/measurement effects as existing explicit alignments do. A masked shared input uses the overriding existing intent; null with no override retains existing default-host behavior |
| Mounted generic properties | Reuse `appBarTitleAlignment` 1/2 and removal. Leave `appBarExpandedTitleAlignment` exclusively owned by existing E; iOS emits neither |
| `StaticAppBarMeasurementRequest`, service/cache, encoder/decoder | Feed resolved compact 0/1/2 through existing `compactAlignment`; `expandedAlignment` unchanged. Equality/hash already contain both. No new field or duplicate cache dimension |
| Android intrinsic support | Reuse existing content-capable static AppBar intrinsic capability **3 or the already-selected later capability**; v15 introduced these existing alignment bytes. Existing search, composition, nested-button and progress requirements continue to select their current records independently. Do not force all requests to historical v15 or allocate a new version |
| Android host / measurement host | No expected production semantic change: current configure, composed-title association and detached fitting already accept the resolved alignment. Add alias-driven integration coverage after approval; fix only a demonstrated contract gap under its existing owner |
| iOS host / measurement | No alignment production change. Existing title/subtitle/style/search/composition behavior and availability checks stay intact |
| Dev / FFI | Same already-admitted generic properties and existing measurement bytes; no transport-specific interpretation |

No `supportsCenterTitle` boolean is proposed: the initial contract is fixed
Android mapping plus fixed iOS no-op, not an OS-variable guarantee. Existing host
content capability detects protocol incompatibility; it is not a UIKit alignment
capability. Document the platform limit where the parameter is used. If a future
27.2+ iOS path is selected, separately decide what capability callers need for
value/representation-specific effective alignment; do not claim it today.

## 5. Evidence and bounded implementation/test plan

The [full 34-entry pinned audit](api-audit.md) records Flutter semantics and native
deviations. [Native/Flutter evidence](evidence/README.md) includes two passing
pinned Flutter oracle tests (54 default/override cases and 12 independently
calculated placement cases), two passing independent MDC JVM tests (192 compact
fitting configurations and medium/large × LTR/RTL gravity/default restoration),
and the exact reused rendered/collapse/iOS evidence. These are separate kinds of
evidence; no fresh device rendering or new mapping is declared supported.

After approval, implement one bounded slice:

1. Record an owner-approved ADR-0042 amendment for this exact public compatibility
   contract; reference ADR-0045 for compact composition. Reconcile the existing
   `centerTitle` fidelity row and public docs when the shared owner is available.
   This task deliberately provides a [separate amendment draft](approval-draft.md).
2. Add failing Dart tests first for all 3×3 shared/Android compact combinations,
   independent E values, Android/iOS projection, missing host capability,
   false-vs-null, no title, plain/component/composed titles and existing invalid
   composition combinations. Cover retained null→true→false→null, override→clear,
   equal effective intent, keys/State/native IDs and measurement request/cache
   identity. iOS true/false must not manufacture a custom title or property.
3. Add the small AppBar field/resolution/docs change. Do not modify action/menu
   projection or the currently changing NativeControl file. Recheck the live tree
   before touching AppBar. Extend existing tests rather than editing Counter.
4. Extend native tests in task-owned test targets or coordinate with the native
   test owner. Compare resolved alias vs the **existing explicit Android style**
   for standard, medium and large, static and collapsed/expanded, LTR/RTL, nav-up
   vs configured sibling leading, ordinary actions, separate and integrated
   search. Check ordinary label/subtitle and composed standard title separately;
   assert unchanged expanded intent and clear-to-native defaults. Expected native
   geometry comes from independent MDC construction, not the production factory.
5. Validate alignment-only retained updates while collapse/search is active:
   retain owner/controller/root/action identity and current callbacks; no forced
   scroll or dismissal. On existing approved iOS targets compare null/true/false
   native item/titleView/large-title configuration and rendering with leading,
   actions, search and RTL. Reuse prior menu acceptance; do not rerun or redesign
   menus. Missing older-runtime execution remains an explicit gap, not rejection
   of those runtimes.
6. Run affected widget/envelope/measurement-cache tests and existing measurement
   wire round trips; prove equivalent existing bytes and default version selection.
   Run focused native integration/ordinary FFI application acceptance with an
   isolated task fixture. Reuse existing approved devices only, disable automatic
   cloning/creation, and request approval if no necessary existing target exists.
   Native live-Dev execution is not claimed if no consumer is available.
7. Repeat the full pinned audit, then update API docs, capability description and
   supported-surface status only after the required checks pass. Recommend initial
   **experimental**, consistent with current AppBar content/composition admission;
   do not mark Phase 15 or broader AppBar parity complete.

Concrete existing test owners: `packages/natively_widgets/test/app_bar_envelope_test.dart`,
`app_bar_subtree_test.dart`, `app_bar_composition_test.dart` and `app_bar_search_test.dart`;
`packages/natively_layout/test/static_app_bar_cache_test.dart`;
`packages/natively_ffi/test/static_app_bar_measurement_test.dart`,
`passive_app_bar_wire_test.dart` and `app_bar_subtree_measurement_test.dart`;
`native/ios/Tests/NativelyIosTests/AppBarSubtitleTests.swift`, `AppBarSubtreeTests.swift`
and `NativelyAppBarSearchTests.swift`. Keep new alias fixtures isolated and avoid
editing shared native targets concurrently.

No structural layout/reconciliation/ABI semantics change is proposed. Existing
invariant suites remain applicable; do not create an unrelated layout redesign
or a full menu acceptance program as part of this alias.

## 6. Decisions requiring approval

1. **Public meaning:** admit the nullable compact-only preference, preserving native
   null defaults rather than Flutter theme/platform default resolution. Keep
   Android expanded alignment separate; shared preference also moves compact native
   subtitles and the existing composed compact root, not its descendant layout.
2. **Precedence:** Android-specific compact intent wins, independently of E;
   clearing reveals the next source and eventually the native default.
3. **iOS compatibility:** explicitly accept both true and false as no-ops with the
   asymmetric visible limits above. Do not conditionally opt into unverified iOS
   27.2 APIs in this slice. This can later be reconsidered with native evidence.
4. **Admission and scope:** approve the separate ADR amendment and bounded
   implementation/test slice with native fitting/zero-space limits and initial
   experimental status. Use an owner-approved window for shared-document/source edits after ongoing
   menu changes are understood. Cross-chat messages require separate explicit
   owner approval. This assessment does not grant either approval.

Deferred: iOS 27.2 native preference validation/admission; any shared expanded
alignment API; arbitrary expanded composition; broader Flutter AppBar/theme parity.
Not admitted by this proposal: custom title renderer to align UIKit labels,
forced offsets, replacement navigation layout, full-bar Android balancing,
guaranteed visible title beside integrated search, or altered menu behavior.

## 7. Ownership and task report

Existing abstractions inspected:
- `AppBar`, `AndroidAppBarStyle`, `_AppBarElement`, plain label projection and
  existing hosted subtree/title slots.
- Static AppBar intrinsic requests, measurement service/cache and FFI encoding.
- `NativelyAppBar.configure`, retained Toolbar/leading chrome, composed-title
  association, CTL/envelope and search placement; Android mounted/detached hosts.
- UIKit managed title/subtitle, navigationItem/titleView and existing search owner.
- Accepted ADRs 0006, 0041, 0042, 0044 and 0045, platform capability/no-op policy,
  API fidelity/baseline and existing independent reference tests/evidence.

Reason a new abstraction is necessary:
- No new abstraction is necessary. Add one public field and resolve it into the
  existing Android compact alignment channel. The independent probe is disposable
  evidence and must not become framework code.

Ownership analysis:
- Dart owns: immutable preference and platform override, keyed composition and
  existing structural constraints.
- Natively owns: one resolved native intent, validation, property diff/removal,
  compatible association and identical mounted/measurement inputs.
- Native platform owns: actual title/subtitle/custom-child placement and fitting,
  control allocation, search, large-title/collapse/navigation motion and transient
  interaction.
- Platform requirement being satisfied: use MDC centering/gravity for its native
  title representations; leave UIKit's current title placement with UIKit.
- Why existing ownership is insufficient: it is sufficient. Only a shared API
  preference is missing; no synchronization mechanism or new ownership is needed.

Goal: assess one shared public placement parameter. Owning module:
`natively_widgets`; existing native/measurement modules remain their current
owners. Invariants: native-default omission, independent expanded alignment,
compatible native identity, native interaction ownership and shared transport
semantics. Architecture change: proposed compatibility promise requires approval;
no implementation or ownership change made. Tests: independent assessment probes
only. Limits/follow-up: as listed above and in the evidence record. Counter,
Xcode, production files, concurrent menu files and shared ADR sections are not
edited. No device operations, Python, staging, commits, pushes or wire reservations.
