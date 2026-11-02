# Joint AppBar capability audit — 27 October 2026

**Audit, not whole-surface acceptance.** Base `0566e9c`,
`phase/15-android-page-transition`. The Expressive foundation is committed. The initial audit was read-only. The owner subsequently approved subtitle,
Android alignment, native automatic wrapping/truncation and the scoped v15
extension (2026-10-27); that first slice is now implemented. Adaptive search has scoped owner approval and is being implemented; its
visual acceptance remains open. The narrow Android construction-theme native-editor identity exception is owner-approved and implemented; its complete acceptance remains open. The owner example and Xcode edits are preserved.
The owner-approved framework-wide native-alternative policy is recorded separately
in COMPATIBILITY and ADR-0006; it is effective now. The updated AGENTS Public API
policy also admits explicit, documented and tested no-op compatibility; absence
of a preferred API must not automatically become an exception.

## Query composition and retention checkpoint — 29 October 2026

Search now experimentally supports exactly one direct results widget or query builder,
plus optional hidden results retention with default completed-dismissal disposal.
Fresh widget/bootstrap/transport and Android/iOS 26.4/27.0 application checks pass.
This does not close all search visual/motion, VoiceOver, older-runtime or live Dev
acceptance. No search/publication protocol was changed by this slice. The other five
areas retain their existing statuses. See the [precise query/retention matrix](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/query-retention-implementation.md).

## Sources and implementation boundaries

- Requirements: owner's joint-audit request and subsequent framework-wide fallback
  policy; AGENTS native ownership, architecture approval and API-fidelity rules.
- Current contracts: [ADR-0042](../adr/0042-native-appbar-large-titles.md),
  [ADR-0038](../adr/0038-adaptive-native-icons.md),
  [ADR-0041](../adr/0041-appbar-leading-and-native-up-navigation.md),
  [ADR-0012](../adr/0012-native-text-measurement-and-styling.md),
  [COMPATIBILITY](../COMPATIBILITY.md#native-alternatives-across-platforms-and-runtime-versions),
  [PLATFORM_CAPABILITIES](../PLATFORM_CAPABILITIES.md).
- Android design: [Material app bars](https://m3.material.io/components/app-bars/overview).
  Exact implementation stack: [MDC 1.14.0 app-bar documentation](https://github.com/material-components/material-components-android/blob/1.14.0/docs/components/TopAppBar.md),
  [MaterialToolbar](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/appbar/MaterialToolbar.java),
  [CollapsingToolbarLayout](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/appbar/CollapsingToolbarLayout.java),
  [AppBarLayout](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/appbar/AppBarLayout.java).
  Views APIs, not inferred Compose capabilities. The Expressive theme and flexible
  component styles are already selected by the committed foundation.
- Apple: [subtitle](https://developer.apple.com/documentation/uikit/uinavigationitem/subtitle),
  [largeSubtitle](https://developer.apple.com/documentation/uikit/uinavigationitem/largesubtitle),
  [titleView](https://developer.apple.com/documentation/uikit/uinavigationitem/titleview),
  [prompt](https://developer.apple.com/documentation/uikit/uinavigationitem/prompt),
  [scrollEdgeAppearance](https://developer.apple.com/documentation/uikit/uinavigationbar/scrolledgeappearance),
  [UIKit Liquid Glass session](https://developer.apple.com/videos/play/wwdc2025/284/).
  Checked current documentation and installed UIKit 27.1 public headers. Native
  subtitle/large subtitle APIs start at iOS 26; deployment remains iOS 16.
- Actual owners: `packages/natively_widgets/lib/src/app_bar.dart` (classes at
  12/41/62; validation at 285; configuration at 367; intrinsic request at 471),
  `native/android/src/main/kotlin/com/natively/android/NativelyAppBar.kt`
  (`configure`, `refreshTheme`), `NativelyAppBarEnvelope.kt`, and
  `native/ios/Sources/NativelyIos/NativelyPageNavigation.swift`
  (`configureContentScrollViews` at 174, title configuration at 186, `applyChrome`
  at 190). Subtitle/alignment now extend these existing owners; search projection and containment are in progress under ADR-0044.

## Single progress matrix — all six agreed areas

This is the overall progress record. Proposed APIs are not current support, and a
passing existing-behavior slice does not complete the joint task.

| Area | Current support | Proposed change | Production implementation | Validation actually available | Unresolved decision / next gate |
| --- | --- | --- | --- | --- | --- |
| 1. Subtitle | Experimental shared optional plain Text, including admitted component wrappers and partial optional style/direction. | Approved Android Toolbar/CTL; iOS 26+ compact/expanded attributed subtitles. iOS 16–25 deliberately displays neither text nor style. | Implemented; content projection capability 1, Android intrinsic capability 3/v15. | Dart projection/cache/wire suites; independent Android fitting and rendered pairs; full iOS suites and real-input 26.4/27.0 flows, partial styles/clear/removal, same-mounted theme transitions; fresh Android Dart/JNI/v15 mounted theme/style/update acceptance and two failing-before native regressions. | Owner accepts the exact documented iOS 26.4 transition-legibility limitation (2026-10-27), retaining native defaults with no hard-edge workaround. Native reproduction also fails without subtitles; matched 27.0 frames readable; defect not fixed ([evidence and decision](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/subtitle-navigation-remedy-followup.md)). No actual iOS 16–25 execution, fresh generated project or comprehensive accessibility/large-text rendered acceptance. Forced availability-branch test is not legacy-runtime execution. |
| 2. Title alignment | Nullable Android compact/expanded start/center intent. Unspecified/clear restores factory defaults. iOS documented no-op. | Approved fields/enum and optional metric inputs. | Implemented through MaterialToolbar centering and CTL gravity, shared fitting factory. | Emission/clearing/no-op tests, independent fitting across width/direction/text scale, Android five-mode rendered/input comparison; fresh Dart-to-Android alignment/update/clear and RTL flow. | Live large-text rendered acceptance remains limited; do not infer from native fixture alone. |
| 3. Title wrapping | Native automatic wrapping/truncation retained; no exact line-count or forced-newline API. | Bounded scope approved. | No new wrapping API or restricted runtime setter. Existing explicit unsupported requests still reject. | Public native API/source assessment; native fitting and rendered subtitle checks. | No identical line-count guarantee; additional explicit tuning needs separate approval. |
| 4. Adaptive search | Scoped AppBar.search/controller/results contract approved; complete capability acceptance open. | ADR-0044 construction-theme exception and ADR-0026 restricted entries/ordinary exits plus ABI8 OPEN manifest approved (2026-10-28). | Existing theme owner, projection/differ and both native validators extended; no new coordinator. | Fresh: wire 15, selected bootstrap 6, final Android manifest 1, iOS nested/exit 2 each; old ABI7 decode rejection before effects. Real async/input API37 + iOS26.4/27.0 pass. UIKit/Natively geometry comparison 4 clean tests: matching top transition/restoration in inspected fixtures. Theme 5 unit + 1 mounted reused. | [Current publication evidence](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/retained-exit-publication-followup.md), [AppBar/list comparison](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/originating-page-search-geometry.md). Full Android motion comparison, real IME restart, system predictive back, screen-reader focus, legacy runtime and theme-time page/sheet teardown remain open. |
| 5. Native scroll-under | Existing UIKit content-scroll association and Android collapsing lift; static/standard Android keep native fixed surfaces. | No new appearance API or scroll coordination. | Existing paths unchanged. | New subtitle real-input expanded/collapsed/return and standard iOS checks on 26.4/27.0; same-mounted light/dark/light; Android 15 settled native-reference bar pairs across five modes. | Settled native rendering evidence, not frame-by-frame animation equivalence. Native edge defaults retained; owner rejects the hard-edge workaround for the documented 26.4 limitation. Static Android linked lift is not admitted. |
| 6. Actions, prominence, grouping, overflow | Accepted shared hosting, UIKit groups/menu representation and Android IF_ROOM unchanged. | Preserve while adding secondary content. | Existing production paths reused. | Action identity/projection regressions and live leading/action callbacks with subtitle, style/removal/theme updates; full affected native suites. | Existing hosting evidence reused; no new exhaustive crowded, open-overflow, accessibility or search-coexistence claim. |

Explicit developer styling and clearing apply across the matrix. Unspecified
fields must remain native-owned. Accessibility and older-runtime coverage are
cross-cutting acceptance gates, not a seventh implemented feature. No row promotes
an unapproved proposal to supported surface.

## Native-alternative assessment for this admission

Essential shared subtitle semantics proposed: secondary non-interactive text
associated with the title, retained updates/removal and supported partial text
styling, meaningful accessible association, usable native layout beside controls.
A specific Liquid Glass arrangement is not itself essential. Expanded subtitle
placement is a distinct semantic promise and must be named if unavailable.

- **Android:** Toolbar subtitle is an existing native alternative to a flexible
  expanded subtitle for compact bars, not a substitute that drops text on collapse.
  Use Toolbar and CTL public subtitle properties together. The pinned stack exposes
  both; no new Android minimum or availability rejection is justified. Standard/
  static/envelope dimensions must be measured with the actual subtitle content.
- **iOS 26+:** use both public compact and expanded attributed subtitle APIs.
  An unstyled string has empty attributes, preserving native defaults; partial
  styling derives each native font independently. Clearing attributes restores
  native inputs; removing content clears both plain and attributed forms.
- **iOS 16–25 — accepted compatibility decision:** subtitle text and styling have
  an intentional no-op. No prompt, titleView, concatenation, geometry change or
  OS-availability exception. Developers can query
  `ConfiguredButtonMeasurementContext.supportsAppBarSubtitle` to supply alternative
  content. It combines mounted content capability 1 with numeric iOS availability;
  Android exposes support when content capability 1 is present. Protocol mismatch
  remains distinct from OS availability. The legacy branch is unit-tested on
  current runtimes; no actual 16–25 runtime is installed. This supersedes the
  earlier prompt recommendation, which is not an admitted fallback.
- **Alignment:** public MaterialToolbar title/subtitle centering plus CTL collapsed/
  expanded gravity can express Android start/center intent. Preserve each native
  default when absent; clear through the existing themed factory/default owner,
  not a remembered previous-theme value. Android-only fields have a declared,
  tested no-op on iOS; no identical placement is promised.
- **Wrapping — scoped assessment resolved:** MDC 1.14.0 reads `titleMaxLines` and
  `subtitleMaxLines` from public XML styles; runtime `setMaxLines` is explicitly
  `@RestrictTo(LIBRARY_GROUP)` and sets both text helpers. It is not an admitted
  public per-label retained-update API. UIKit's managed navigation title exposes
  no exact max-lines property. Thus native automatic wrapping/truncation is the
  recommended contract for this slice, with no portable exact line count or
  forced-newline API. Public themed construction is an alternative for a future
  Android construction-only policy, but cannot be called a verified mutable
  update/clear contract. No restricted API, custom title renderer or silent
  success for an explicit limit is proposed. This is a concrete limitation of
  the selected representations, not platform-wide impossibility. Relevant source:
  [XML title/subtitle limits](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/appbar/CollapsingToolbarLayout.java#L336),
  [restricted runtime setter](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/appbar/CollapsingToolbarLayout.java#L1802).
- **Search:** the repository's supported OS minimums include the baseline native
  UISearchController and MDC search implementation. Assess their native adaptive
  placement before requiring iOS-26-only search placement APIs. Exact newer
  placement is separate from shared query/presentation semantics. No fallback to
  an ordinary toolbar TextField is admitted.

### Reassessment under the updated Public API policy

| Request | Compatibility assessment / proposed outcome |
| --- | --- |
| Shared subtitle on older iOS | Accepted explicit content/style no-op on 16–25, with availability information for caller adaptation. No prompt/titleView or geometry change. Branch tested; actual legacy execution unavailable. |
| Android-only alignment on iOS | Use the established foreign-platform no-op rule. Document/test it as supported compatibility, not an unavailable-iOS-API error. The new alignment fields are approved and implemented. |
| Optional wrapping/line-limit tuning | Recommend no new exact-line-count API in this slice. Native wrapping/truncation remains native-owned. Public XML construction does not establish retained per-label runtime updates; restricted setters are excluded. Any later tuning/no-op contract needs explicit approval and tests. |
| Adaptive search on older runtime | Reuse baseline native search and adaptive placement. Optional placement tuning may have documented no effect without losing query/submission/dismissal; dropping the search interaction is not an acceptable implicit no-op. No new runtime exclusion admitted. |
| New content on an older host | First determine whether an existing encoding expresses the admitted behavior. Never send unknown wire records. Host-upgrade errors remain appropriate only when the request cannot be expressed under the declared compatibility contract, not merely because a newer encoding exists. |

Only iOS 26.4/27.x runtimes are installed. The accepted legacy no-op has branch
coverage on current runtimes, not actual legacy execution. Missing runtime
coverage is not platform impossibility. Existing accepted grouping/glass gates are
not silently rewritten by this audit. No production exception is added.

## Earlier audit checks and reused visual evidence

The results below predate production subtitle implementation. Current slice
results and restoration are in [subtitle/alignment evidence](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/subtitle-alignment.md).

[Reproducible probes, sources, logs and restoration](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/README.md):

- Android: one Robolectric API-34 test, 12 matched observations (medium/large ×
  light/dark × offsets 0/200/0), actual envelope vs independently constructed MDC.
  Lift state matches false/true/false; immediate fill samples match. Callback-driven
  observations are not real gestures or settled rendered-color acceptance.
- UIKit: one focused test on iOS 27.0 and one on 26.4, each with two route
  presentation observations. Native edge/default appearance matches a plain
  UINavigationController; route content-scroll association and inset handling
  survive push/pop acknowledgement. Title-color update/clear does not install an
  edge/background override. These are not fresh scroll-edge videos.
- **Fresh rendered/input follow-up:** one real-input control test passes on each
  iOS runtime (27.0: 31.589 s; 26.4: 26.905 s), exercising the actual Counter medium
  bar and independent UIKit bar at edge → scrolled → returned. Expanded bar height
  was 106 pt on both; compact settlement and re-expansion are asserted. Save remains
  hittable and the Counter callback updates after scrolling. Dark settled captures
  show native edge/compact treatment. Different body/action fixtures mean these
  are qualitative references, not pixel-equal images. No fresh standard iOS
  scrolling page, theme transition, accessibility or animation-frame claim.
- **Android rendered/input follow-up:** API-37 Pixel_9_Pro_Fold, MDC 1.14.0
  Expressive DayNight dark, debug. One instrumentation test passes (28.818 s):
  standard, static medium/large, collapsing medium/large. Fifteen edge/scrolled/
  returned bar-render pairs have zero differing pixels against independent MDC
  counterparts; ten Save activations route correctly. Real input drives the
  outward scroll; return is programmatic. Collapsing lift matches false/true/false;
  fixed bars retain their fixed native surface. This pairs real NativelyAppBar
  with independent native scroll hosts, not a fresh end-to-end Dart envelope run.
  Settled screenshots were inspected; no frame-by-frame animation equivalence is
  claimed. Sources, excerpts and contact sheets are in the linked evidence.
- Reused: [Expressive foundation reports](../tasks/stage_3_appbar_evidence/expressive_foundation_2026-10-26/README.md),
  [native sizing](../tasks/stage_3_appbar_evidence/expressive_foundation_2026-10-26/native-default-sizing.md),
  [native title transitions](../tasks/stage_3_appbar_evidence/expressive_foundation_2026-10-26/native-title-transition.md),
  [button hosting](../tasks/stage_3_appbar_evidence/button_hosting_2026-10-25/).
  Inspected retained native-sizing-medium-light.png and ios27-accessibility.png;
  they support those scenarios, not subtitle/search or comprehensive accessibility.
  Previously reported full-suite counts are historical, not rerun here.

## API fidelity, ownership and next approval

Flutter API verified: complete AppBar 34-entry classification in
[API_FIDELITY](../API_FIDELITY.md#appbar-34-entries), checked against pinned Flutter
3.47.2 AppBar source (blob `c5b1504fa7eca756d225201a77f73b40984b4ddf`). Subtitle,
large subtitle and AppBar search configuration are Natively extensions; Flutter's
centerTitle is not an expanded/compact dual-alignment contract. Subtitle and Android dual alignment are intentional Natively extensions; the
complete existing Flutter parameter classification is unchanged. Existing intentional deviations include
native intrinsic sizing, native title placement, admitted button-only slots and
native overflow presentation.

Existing abstractions inspected: AppBar/Scaffold Elements and plain Text/component
projection; shared hosted-button configuration; NativeMeasurementService/cache and
NATM/NATR codecs; NativelyAppBar/Envelope and nested scroll owner; UIKit navigation
item/appearance/content-scroll owners; native event/focus and page-navigation paths.
Reason a new abstraction is necessary: none for scroll-under. Subtitle extends
existing configuration and intrinsic inputs; no scheduler/renderer/structural owner.
Search needs a narrowly specified public configuration/lifecycle boundary because
none currently owns the native search subsystem, not a new page navigator.

Ownership analysis:
- Dart owns developer intent, compatible identity, constraints and structural placement.
- Natively owns projection, feature admission, pure intrinsic requests and event routing.
- UIKit/MDC own component defaults, internal layout, adaptive placement, focus,
  presentation, accessibility and animation.
Platform requirement being satisfied: native components need real subtitle content
and native search lifecycle inputs. Why existing ownership is insufficient: it is
sufficient for current scroll-under; new content/query semantics are absent, not an
excuse to transfer ownership or add synchronization machinery.

Next decision: the search-specific scope and Android theme exception are approved;
ADR-0026 restricted nested entries/ordinary exits and the separately approved ABI8 OPEN manifest are implemented with existing guards preserved. Subtitle/alignment/v15
approval is recorded in ADR-0042; neither implementation completes overall
AppBar or Phase 15 acceptance. Current evidence and remaining coverage gates are
recorded in the single matrix above and the linked slice report.

### Retained Android subtitle theme follow-up

[Focused report, before/after visuals and reproduction](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/subtitle-theme-followup.md):
retained Toolbar subtitle appearance/color now refreshes through the existing
themed owner; same-character expanded subtitle style changes invalidate MDC's
character-only cache through its public setter. Fresh 13 focused native tests
and two real-Dart/JNI/v15 application tests pass, including static/collapsing
light → dark → light, style clearing, alignment, current callbacks and retained
controls. This closes the focused Android application-path gap, not the remaining
large-text/accessibility/older-runtime/generated-project or whole-task gates.

## Search-entry implementation follow-up — 31 October 2026

The explicit adaptive/icon/field/none entry extension is implemented under accepted
ADR-0044, independent capability 1 and intrinsic v18. Existing adaptive placement
remains the default. See [focused entry implementation and acceptance matrix](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/search-entry-options-2026-10-31/implementation/README.md).
This updates the search area only; the six-area audit and Phase 15 are not closed.
The report separates fresh entry-specific input, native comparisons, Android
TalkBack and standalone Back checks from deferred older-runtime execution,
new-entry VoiceOver and broader feature acceptance. An additional iOS 27
matched-toolbar software-keyboard attempt remains failed and explicitly recorded.
