# Composition review and collapsed-title resolution

Review base: `aa6ea17`; experimental slice, Phase 15 open. No additional native
production, API, ABI, navigation or synchronization change is required.

## Findings and cause

1. **Corrected fixture defect:** `examples/counter/lib/app_bar_composition_main.dart:109` placed `SafeArea`
   outside its primary `SingleChildScrollView`. On the 440pt iOS26.4 reproduction
   that moved the native scroll viewport to y116 and reduced its height to754pt.
   Select ordinary Workspace after the two compact compositions, enable large
   title, swipe down twice to expand, then swipe up and wait3 seconds. The bar
   collapses106→54pt but the ordinary compact title's pixels disappear. No custom
   titleView remains. This occurs with both current production and all215 matched
   `aa6ea17` SDK sources using the same original fixture and short real-input
   sequence. Baseline presence establishes chronology; it does not establish cause.
2. **Independent native A/B establishes the boundary:** direct UIKit navigation
   controller, modern scene, custom compact title→ordinary title, integrated
   search, configured native buttons, content extent1052pt and real input. A scroll
   viewport constrained to `view.safeAreaLayoutGuide.layoutFrame` reproduces the
   missing collapsed title at the same440pt size,116/754pt viewport and298pt final
   offset. A full-route viewport with UIKit automatic insets preserves the native
   transition and compact title. Reference button content differs; this comparison
   establishes ordinary-title/scroll fitting, not composed button pixel parity.
3. **Corrected test evidence:** AX existence/hittability passes while pixels are
   absent. Conversely UIKit can display a cached title while its model UILabel
   ancestors have zero alpha. Neither is a painted-visibility oracle. The paired
   test now records model alpha/clipping as diagnostics, requires actual expanded
   and collapsed native bar allocations, and retains transition frames for visual
   inspection. It does not force native title styling or replay appearance.

The accepted managed-primary-scroll mapping already allocates the viewport under
native chrome and assigns insets/transition to UIKit (SUPPORTED_SURFACE managed
primary scroll; ADR-0037 and ADR-0042). Move `SafeArea` **inside** the scroll view.
This preserves content composition while letting the selected primary scroll
consume inherited media padding. No toolbar-specific offset, duplicated inset,
color override, title replay or framework ownership change is introduced.
The primary-viewport regression fails before this change (top116, expected0),
then passes (top0, full800pt test viewport). The actual corrected application
shows both native title presentations. The finding is tracked and resolved here;
it is not a newly discovered native-host defect or an additional avatar gap.
The short corrected-fixture real-input recording also shows successive expanded,
fading and compact-title frames. It preserves UIKit's transient title animation;
the settled paired-run screenshots show the final title still visible. See the
[inspected transition sheet](evidence/review-input-and-transitions.jpg).

Composed logo/name and count/status titles continue to map only to standard /
compact `titleView`. No arbitrary composed large-title animation is admitted.
Ordinary `Text('Workspace')` uses UIKit's own large/compact transition with composed
leading/action content beside it.

## Production and regression review

- `packages/natively_widgets/lib/src/native_subtree_host.dart:143`:
  `_HostedContentElement.performRebuild` invalidates its existing root's preferred
  layout and native geometry when an above-adapter component changes its terminal.
  The regression observes count9→10→100→absent→9 with independently supplied glyph
  metrics: before `[46,54,62,62,46]`, after `[46,54,62,24,46]`. It also checks State,
  keyed image/root/button identity, current and disabled callbacks, removal/return,
  containment and three empty idle flushes. Expected widths are reasoned from
  fixed metrics, not calculated by the implementation under test.
- `packages/natively_widgets/lib/src/text_button.dart:825`:
  `_ConfiguredButtonElement.childConfigurationPending` stops projection traversal
  at `_HostedContentElement`; ordinary hosted leaves configure themselves. The
  regression retains input after2×→1× text and LTR↔RTL changes, where the old
  traversal left the native action unresolved. Existing projected button tests
  protect their separate path. Hosted restrictions and publication validation
  retain their existing owners and run before native effects.
- `packages/natively_widgets/test/app_bar_composition_test.dart:205`: the new
  fixture test checks the primary viewport rather than accepting the
  incorrect outer-SafeArea geometry. Application input covers restored callbacks,
  enabled/selected, search/overflow and ordinary title transitions.
- `examples/counter/ios/RunnerTests/RunnerTests.swift:337` and
  `tool/ios_navigation_control/ControlTests.swift:6`: observer/real-input driver
  distinguish actual allocation and pixels from AX/model-label diagnostics.
- `examples/counter/android/app/src/androidTest/kotlin/com/natively/android/AppBarCompositionAcceptanceTest.kt:36`:
  Android's driver now excludes native overlaid chrome and system bars when
  locating body input. This protects actual hit targets rather than model bounds
  obscured by native UI. No framework hit-testing mechanism is added.

Constraints still go down, preferred sizes up, Dart sets internal positions;
native slots own offers and allocations. Publication retains the compatible root
and native control, while callback dispatch uses current configuration. No new
renderer, public widget, native control, event path or scheduling mechanism exists.

## Acceptance interpretation

ADR-0045 explicitly allows allocation-change→ordinary-Dart-flush transient clipping.
The retained frame pairs show it resolving; settled observations, idle-flush
checks and real input check refit/identity without oscillation. Finite compact
title text may wrap/clip at large scale; an explicitly requested badge allocation
must settle intact. Circular avatar pixels do not change the native button shape.
Native input/background feedback and supported style clearing are preserved;
composed foreground does not inherit UIKit fading or general tint.

Fresh run identifiers and exact results are indexed in evidence/README.md and
validation-excerpts.txt. Existing Flutter/native/image/lifecycle/protocol evidence
is reused with its original provenance, not represented as a new full-suite run.

Inherited gaps remain separate: full VoiceOver traversal/activation/focus restore,
actual iOS16–25 execution, no executable Live Dev consumer, and the two precisely
recorded unrelated unchanged-HEAD bootstrap failures in the avatar baseline.
Those bootstrap tests are `bootstrap retains the published projection when loading
restarts before removal publishes on platform 1` and the same name on `platform 2`.
At unchanged historical HEAD `f759107`, they expect `Coupled removal changed retained
native structure.` but receive `Unopened replacement must refill the original
ordinary slot only.` Full suite evidence is132 PASS/2 FAIL; the independent baseline
selects these two failures. See the [retained original evidence](../app_bar_avatar_2026-11-03/evidence/bootstrap-baseline.txt).
The review performed no physical-device operations, staging, commit or push. Protected example and Xcode owner
edits are unchanged. Broader composition and Phase15 remain open.
Subsequent authorized packaging is recorded in [commit-validation.md](commit-validation.md).

## Commit-readiness verdict

Ready for the bounded **experimental** composition commit. Include both existing
production corrections, the four compositions, fixture viewport correction,
regressions, registered application tests, two fixture assets and compact evidence.
No unresolved new production defect or architectural decision blocks this slice.
Do not include unrelated owner/tooling changes, protected example/project edits,
personal assets, heap dump, oracle build/cache, temporary apps or raw xcresults.
Full Phase15 acceptance and the inherited gaps above remain open.

Existing abstractions inspected: hosted adapter/root/layout, configured-button
projection, Element keys/State, publication admission, native slot/event paths,
Scaffold managed primary-scroll selection and media-padding consumption, existing
generated application registration and paired input drivers.
Reason a new abstraction is necessary: none; correction uses the accepted owners.
Flutter API verified: unchanged AppBar/IconButton/layout composition audit plus
existing Stack/PositionedDirectional inventory in [api-audit.md](api-audit.md).
Flutter baseline:3.47.2/Dart3.13.2, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`.
Intentional deviations: finite native compact allocation, native overflow and
control appearance, composed foreground tint/fade exclusion and the existing
explicitly audited Stack default. No compatibility promise is broadened.
