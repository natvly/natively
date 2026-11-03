# AppBar logo, status and count compositions — 3 November 2026

Based on committed avatar implementation `aa6ea17`. Experimental ADR-0045 client;
Phase 15 remains open. No public widget, native control type, ABI, capability,
renderer, navigation coordinator or scheduling mechanism is added.

## Changes and ownership

- Runnable dedicated `examples/counter/lib/app_bar_composition_main.dart`: logo
  leading and logo/name compact title; 32-point clipped initials avatar with an
  inside-bounds directional status dot, decorative or inside IconButton.filled;
  image-backed inbox action with an intrinsic-width unread pill; text/status/count
  compact title. Count cycles 9 → 10 → 100 → absent → 9. Status removes/returns.
- Two small generated fixture-only images, composition_logo.png and
  composition_inbox.png, use the existing assets-directory registration. They
  contain simple geometric artwork, no personal assets.
- `natively_widgets` private hosted-content owner now invalidates preferred
  measurement when an above-adapter component updates its structural terminal.
  Previously removing the badge could retain the old preferred width. A focused
  red/green test changes widths from `[46,54,62,62,46]` to `[46,54,62,24,46]`
  under fixed independent fake glyph metrics. These are test units, not native
  screenshot expectations.
- Configured-button readiness stops at the existing hosted-content adapter.
  Internal Directionality/MediaQuery rebuilds configure their own native leaves;
  they are not projected button sources. Previously an actionable status avatar
  could remain unresolved after an RTL update. The retained-input regression
  exercises larger text followed by both direction changes.
- Dedicated Dart tests, pinned Flutter oracle, Android real-input acceptance
  class, UIKit application observer and separate XCUITest driver. Existing
  generated-app acceptance selection registers the new entry point; neither
  protected Xcode project nor developer example needs registration edits.

Existing abstractions inspected:
- Element.updateChild/updateChildren, component State/keys and existing inherited
  dependencies; Stack/PositionedDirectional, Row/Flexible and native Text measure.
- _AppBarSlotElement, _HostedContentElement/_HostedRootElement/_HostedLayoutNode,
  configured IconButton, native snapshot/diff and publication admission.
- Native subtree slots, existing image allocation/fitting and hostedBounds events,
  native action/overflow semantic paths, image providers and property clearing.

Reason a new abstraction is necessary:
- None. Dedicated private application widget classes express these compositions.
  Production changes repair invalidation and projection readiness in existing owners.

Ownership analysis:
- Dart owns: composition, keys/State, status/count configuration and internal layout.
- Natively owns: validation, preferred/final layout, native root association,
  publication and routing current callbacks.
- Native platform owns: toolbar placement, final content offer/allocation,
  overflow presentation, input, enabled/selected state and native background feedback.

Platform requirement being satisfied: native content slots must refit when the
Dart composition's preferred extent changes. Why existing ownership was
insufficient: a compatible component above the adapter could dirty only its
previous tight allocation, leaving the adapter's loose preferred pass clean.
The existing owner now invalidates that pass; no new measurement algorithm exists.
The button owner stops its projection-readiness traversal at the established
subtree boundary; hosted layout/validation retain their existing owners.

## Supported mapping and example controls

Run the fixture with `../../bin/natively run -t lib/app_bar_composition_main.dart` from
examples/counter, selecting a simulator/emulator explicitly. Its dedicated widget
classes are the runnable API examples. `Next leading` cycles logo, decorative
status avatar, actionable status avatar. `Next title` cycles logo/name, count/status
and ordinary native Text. The other named controls exercise updates and clearing.
No extracted subtree is a widget-returning helper.

| Case | UIKit mapping | Android/MDC mapping |
| --- | --- | --- |
| Decorative logo/status leading | Passive customView root, no invented action/accessibility stop | Passive root in corrected leading chrome sibling |
| Actionable status/count | Existing native button + passive root, named primary action | Existing MaterialButton + passive root, IF_ROOM actionView |
| Logo/name or count/status title | Standard navigationItem.titleView, finite native rectangle | Standard Toolbar custom child, native gravity/allocation |
| Overflow | Semantic native action named with current count/status; visible More rows snapshot until reopen | Expressive themed native popup row with semantic current label |
| Expanded/collapsed | Composed leading/action beside ordinary native title; managed primary viewport under native chrome | Same mapping; native AppBarLayout collapse retains the action |

The status dot lives inside the avatar's requested square; circular content does
not determine the surrounding native button's shape. Counts use a border and
padding in ordinary Dart layout. Actions expose one meaningful tooltip including
count/status, while passive descendants have empty text semantics and native
accessibility exclusion. Compact title text/count retain ordinary text semantics.
Supported explicit button background and descendant text/decoration styles are
set and cleared. Omitted values retain existing native/theme defaults. No
foreground tint/fade inheritance or synthetic effect is introduced.

The two structurally different title presentations use distinct widget classes.
They replace as whole subtrees. Within the count/status title and each action,
compatible updates retain ordinary Element/State/native identity. Switching the
logo and counter layouts inside one unkeyed Row exposed the existing publication
boundary's rejection of multiple/mixed sibling removals/insertions. This task
does not broaden that protocol or claim those general edits are verified.
Switching standard ↔ large titleSize on Android replaces Scaffold's existing keyed
chrome topology and therefore remounts its contents. This is distinct from native
expanded ↔ collapsed scrolling within one large bar. Count/status, RTL, text scale,
search concealment/restoration and action-list updates are tested for retention;
no new cross-topology identity promise is made.

## Validation and evidence

See [API audit](api-audit.md), [compact evidence](evidence/README.md) and the
reproducible source tests. These checks use the actual runnable fixture, not a
second implementation of the client.

| Checks (fresh review versus reused implementation evidence) | Result and limit |
| --- | --- |
| Dart focused widgets — fresh review | 286 PASS: subtree, composition, IconButton AppBar, TextButton projection, button State, AppBar envelope/search. Includes badge-removal invalidation, readiness after scale/direction, count-width changes, compatible State/keys/root/control, semantic names, disabled/current callbacks, status/title removal, hidden retention and idle flush stability. New viewport regression fails before the fixture correction, passes after. |
| Pinned Flutter oracle — reused | 2 PASS: natural widths `[50.25,62.5,74.75,24,50.25]`, keyed State/current/disabled callbacks and directional inside-bounds dot. Public semantics only; native fonts have different metrics. |
| CLI registration | 17 PASS using existing fixture/paired-driver registration. |
| Focused analysis | Fresh final fixture/test: no issues. Reused unchanged-production check:0 errors,7 pre-existing info diagnostics (imports/braces). |
| Android API36 application — fresh review | Input4:1 PASS,59.151s. Corrected fixture, real taps/drags, native popup activation, callback totals through42,25 settled phases, light/dark, RTL,2×,300dp narrow, search, enabled/selected and style clearing. Collapse retains action root/control. Driver resolves actual unobscured, settled input targets. |
| iOS26.4 wide application — fresh review | `/tmp/composition-review-wide-green`: observer1 PASS/driver1 PASS,440pt;159 changed observations,5944 settled samples,2 transient refits, native title heights54/106pt, current callbacks42 and retained root/control. Native expanded/compact title pixels and transition captures inspected separately from AX assertions. |
| iOS26.4 narrow application — fresh review | SE3,375pt: observer1 PASS/driver1 PASS,271 changed observations,5991 settled samples,3 transient observations, native title heights54/106pt; visible ordinary expanded and compact titles. Callback total42, retained action/root/control, search/overflow, native light/dark, RTL/scale and style clearing. |
| Independent UIKit A/B — fresh review | Same440pt dark reference, content1052pt and real input; safe-area viewport reproduces missing title, under-bar viewport restores native compact title. Both AX queries pass; inspected pixels distinguish the result. |

Native natural unread widths are46→52→59→24→46pt on UIKit and45→52→58→24→45dp on
MDC. The 2× UIKit content becomes79×33pt and refits to59×24 when scaling clears.
The host preserves requested content whenever its native offer is sufficient.
The owner explicitly accepted ADR-0045's allocation-event → ordinary-flush
transient clipping; [the clarification](allocation-boundary-proposal.md) and
frame pairs record the boundary. Intermediate Flex overflow diagnostics in those
old tight allocations are disclosed; persistent overflow remains a failing
condition. No scheduling, acknowledgements, synchronous native layout or offset
workaround was added.

Fresh visual inspection covers round inside-bounds status pixels, readable
explicit badge contrast, count growth/removal/return, selected/disabled controls,
style clearing, title content, search and semantic overflow. Native control
background shapes are unchanged. A successful input/geometry assertion is not
reported as complete visual or assistive-technology acceptance.

At 2× text the finite compact title can show `Inbox ·` with the status text
clipped, while the independently allocated `100` pill remains whole. This is
the existing finite-title wrapping/clipping contract, not automatic status
omission or a claim that every title glyph fits. No font shrinking or offset is
used. Applications needing all status text must choose shorter content for that
native allocation.

### Resolved ordinary-title fixture finding

Switching to ordinary `Text('Workspace')`, enabling the large native bar,
expanding, then scrolling to collapse removes the title's visible pixels on
iOS26.4. The bar changes from106 to54pt and its title configuration remains
`Workspace`, with no custom titleView. Waiting an additional3 seconds does not
restore it. Accessibility existence/hit-testing still succeeds; these checks
cannot establish visual acceptance. Android's ordinary title remains visible.

The original fixture used `SafeArea(child: SingleChildScrollView(...))`. This
constrained the primary native viewport to y116,height754pt, rather than the
accepted managed route viewport under native chrome. The short baseline probe
reproduces the same missing pixels without changing
counts, scale, direction, appearance or opening search. Its disposable SDK was
checked against `aa6ea17`: all215 corresponding Dart/iOS SDK source files
match, including both files corrected by this task. The new fixture/assets are
unchanged. See the [source check](evidence/ios-title-baseline-source-check.json)
and the historical [comparison](evidence/ordinary-title-comparison.jpg). This
establishes chronology, not cause or harmlessness.

The matched [independent UIKit A/B](reference/ios/README.md) reproduces the same
missing title with the same safe-area viewport. Changing only that viewport to
`view.bounds` with automatic native insets preserves the native transition/title.
The fixture now places SafeArea inside SingleChildScrollView. The selected primary
scroll consumes inherited media padding through the existing mapping. The new
regression fails with top116 before, passes with top0/full800pt viewport after.
Corrected application pixels show expanded and collapsed Workspace. This is a
fixture defect reproducing UIKit behavior, resolved without a native production
change. See [review findings](review.md) and the matched
[before/after/native comparison](evidence/title-viewport-review.jpg).
Model UILabel alpha and AX presence are diagnostic data, not painted-visibility
oracles. Earlier observer assumptions about alpha and sizeThatFits were rejected
when inspected screenshots contradicted them. No title color, appearance replay,
offset, guard or synchronization mechanism enters this patch.

Reused evidence from committed avatar work:1110 widgets;304 layout,55 framework,
140 FFI;146 Android native (Robolectric API34);203 iOS native (iOS27.0, existing
clipboard permission test excluded); image-provider success/failure/loading races,
actual VM reload/restart retention/teardown, TalkBack and AndroidAPI24 execution,
malformed/capability/v19 measurement/48-byte geometry fixtures, independently
constructed UIKit/MDC fitting and native More snapshot/stale-action guards.
Provenance is the [avatar report](../app_bar_avatar_2026-11-03/README.md) and its
[evidence index](../app_bar_avatar_2026-11-03/evidence/README.md). These are reused,
not rerun or represented as fresh badge acceptance. No public API, layout
algorithm, reconciliation identity rule, ABI or native fitting path changed.

Flutter API verified: the full existing AppBar/IconButton/text/image/layout
inventory is reused; Stack/PositionedDirectional are additionally audited in
[api-audit.md](api-audit.md). Flutter baseline:3.47.2/Dart3.13.2,
framework `d3b14c876900e553bc736ca19295fc09e3853e8e`.
Intentional deviations: finite compact custom titles, native toolbar/control and
overflow appearance, no composed foreground tint/fade, existing Stack default
Clip.none versus Flutter hardEdge (fixture explicitly requests hardEdge).
No new public Logo/Badge/Avatar/Counter or generic interaction API.

The runtime contract is unchanged: matching subtree-host capability1,
iOS16+ existing native path and Android24+ pinned MDC/AppCompat path. Old hosts
reject unsupported composition explicitly rather than silently dropping an
essential action. Fresh execution is limited to iOS26.4 and AndroidAPI36; older
Android evidence is reused from the avatar client, not claimed as fresh execution
of these exact cases. Actual iOS16–25 remains unavailable.

## Preserved acceptance gaps

These belong to the avatar baseline and are not newly passing claims:
full VoiceOver traversal/activation/focus restoration; actual iOS16–25 execution;
and no executable Live Dev consumer (shared protocol/production FFI evidence is
not application-level Dev acceptance). The two unrelated bootstrap failures
retain their exact unchanged-HEAD identification in the
[avatar baseline evidence](../app_bar_avatar_2026-11-03/evidence/bootstrap-baseline.txt).
They are not fixed, weakened or hidden here.

UIKit's already-open More menu retains its visible snapshot until reopened.
Disabled/removed stale actions must not invoke callbacks; the avatar's independent
native and real-input evidence remains the authority for that guard. A badge's
visual pixels are not a custom menu row; its meaning is included in the action's
semantic overflow name. Full general composition, nested independent controls,
progress, menus, accessory rows and arbitrary expanded titles remain outside this
slice. Implementation and review performed no physical-device operations, staging,
commits or pushes. Subsequent authorized local-commit packaging is recorded below.

## Change inventory and review verdict

Production changes are limited to the two private owners in
`packages/natively_widgets/lib/src/native_subtree_host.dart` and `text_button.dart`.
Application coverage is the dedicated Dart entry point, two fixture PNG assets,
`AppBarCompositionAcceptanceTest.kt`, the added RunnerTests observer and ControlTests
driver, plus two existing generated-test registration entries. The new Dart
composition test, pinned Flutter oracle, this report/audit/clarification, compact
evidence and independent reference complete the slice's review inventory.
`docs/SUPPORTED_SURFACE.md` describes these verified cases and limits. The broader
composition scope record remains outside this commit. ADR-0045, ABI and native
production files are unchanged.
[Source](evidence/source-manifest.json) and [artifact](evidence/artifact-manifest.json)
manifests enumerate the exact files and hashes.

**Ready for a scoped experimental composition commit**, with the fixture and
driver corrections, tests and compact review evidence included. The collapsed-title
finding is resolved; no outstanding new production defect was found. This verdict
does not close inherited VoiceOver/older-iOS/Live-Dev/bootstrap gaps, broaden public
composition admission or complete Phase15. The [review](review.md) records the
cause, regressions, validation provenance and precise limits. The later
[local-commit packaging record](commit-validation.md) separates fresh snapshot
checks from reused application/native/visual/oracle evidence.

The developer's `icon_button.dart` and Xcode project retain their original hashes,
respectively `8e844f802deaa9b1ae0173608e1885a47a51d9f4dbb9648f20d9cbf61e73304f`
and `ec158194ac936667a8f530208672ab2ef6f6c0fcfbeea32ce6d81ee9ceb9bad1`.
The pre-existing assessment, form example, personal images and heap dump remain
unrelated/unmodified. No required registration shares the protected project.
At review completion nothing was staged, committed or pushed. Local-commit
packaging excludes the separate tooling migration and broad planning reports.
Scoped whitespace checks pass; the whole-tree check still reports the
pre-existing protected example's line111 trailing whitespace, left intact.
