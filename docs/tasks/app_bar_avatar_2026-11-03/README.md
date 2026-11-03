# AppBar avatar composition — implementation and evidence

2026-11-03; inspected baseline `f759107`, working changes only. Phase 15 remains
open. ADR-0045 is accepted by the owner's explicit four-part approval, limited to
this hosting protocol/client and its foreground-feedback limitation. No unrelated
architectural approval is inferred.

## Implemented slice and ownership

Existing widgets compose decorative image/initials leading, actionable leading
and actions, and avatar/name/status standard compact titles. No public avatar,
gesture or host widget was introduced. The private reusable adapter supports
passive native descendants by capability, not an avatar/widget-constructor list.
It mounts application components normally and preserves compatible State.

| Owner | Exact change / reused responsibility |
| --- | --- |
| `natively_widgets` | Private `_AppBarSlotElement` / `_HostedContentElement` adapter and presentation root. Existing Element update/key semantics, configured IconButton, LayoutNodes, native snapshot/diff and dispatcher are reused. Native child publication waits for actual allocation; no second Element tree. |
| `natively_layout` | Platform-neutral preferred subtree descriptors and measurement-context/cache identity, finite validation. No platform/transport dependency. |
| `natively_ffi`, `natively` | Optional independent hosting capability 1, association scalars, exact 48-byte geometry event, NATM/NATR 19 Android measurement extension; existing binding/measurement/event paths. ABI 8 mutation header/opcodes unchanged. |
| Android host | Private native slot wrapper, existing corrected leading sibling/weighted Toolbar, compact native custom title and IF_ROOM actionView. Existing configured buttons, themes, menu semantics and dispatcher. Compact-row offer notification also works when the row moves into MDC's scrolling container. |
| iOS host | Private native UIView slot in existing AppBarContent source; existing titleView/customView, configured UIButton and semantic item groups. Actual native image allocation and normal button tracking/input. Existing page layout callback refreshes geometry. |

Existing abstractions inspected:
- Element.updateChild/updateChildren and configured-button/AppBar projection scopes.
- LayoutElement/LayoutNode, intrinsic measurement/cache and presentation-layout attachment.
- NativeHostElement.isPresentationRoot, canonical native snapshot/differ and event registry.
- UIKit item/titleView/group paths; Android corrected leading row/Toolbar/actionView.
- Existing native button factories, theme/style clearing, image loaders and lifecycle reset.

Reason a new abstraction is necessary:
- Frameless native bar items cannot carry a Dart structural subtree. One private
  slot adapter associates a separately registered existing presentation root;
  it neither renders widgets again nor assigns outside toolbar positions.

Ownership analysis:
- Dart owns: composition, keys/State, inherited dependencies, internal layout and preferred extent.
- Natively owns: passivity/restriction validation, root association, publication, geometry translation and current-event routing.
- Native platform owns: outside allocation, control appearance/tracking, toolbar placement, native overflow, search/collapse/navigation interaction.

Platform requirement being satisfied: custom native slots receive constrained
allocations and do not run Dart structural layout.

Why existing ownership is insufficient: existing item/title projection intentionally
removes structure. A separate root preserves that boundary while admitting content.
No navigation coordinator, renderer, dependency or scheduler was added.

## Sizing and compatibility contract

Native real compact-row offer → loose existing Dart layout → preferred extent →
native fitting with native insets/minima/explicit bounds → actual content allocation
→ tight layout of the same nodes → final local native frames. Only final frames
materialize. Allocation-only events do not shrink preferred size. Initial empty
reservation mounts State but performs no fabricated zero/infinite child layout.
Hidden/search/overflow representation retains the last valid layout and State.
Root attachment changes reset native bounds deduplication; explicit removal uses
ordinary unmount, unregister and release.

Independent native references use no Natively factories/fitter. UIKit reference:
440×54 compact bar; preferred320×40 title allocates268×40, then96×40 in a260-wide
bar. Repeating unchanged fitting preserves the allocation. Empty reservations,
content changes, search-controller association/clearing and removal are recorded.
Android reference at density3: 32dp leading becomes96px, filled native32dp image
button becomes168×168px (56dp); narrowing the row1280→780px clamps the title
960→468px without changing its preferred320dp content request. See retained JSON.

### Sizing correction and independent regression

The earlier 32×22 allocation was a Natively error, not an unavoidable UIKit
limitation. Subtracting nominal configuration insets from the compressed 56×36
button treated its 7-point vertical margins as fixed. A matched independent
configured UIKit button instead compresses those margins and preserves its
32×32 image at (12,2). Tight Dart constraints then made the old ClipOval elliptical;
BoxFit/clip operated on that already distorted geometry.

The existing configured-button factory now reserves the preferred subtree extent
with an empty, always-original native image. No subtree is rasterized. The existing
slot obtains placement and available content from the button's public imageView
frame, intersected with legitimate control bounds. The compact native row supplies
the initial offer without prematurely subtracting nominal insets. Dart still owns
preferred and final structural layout. Preferred-content updates refresh that
reservation on the retained button; padding/alignment/bounds/theme/clearing remain
native. No corrective offset, toolbar constant, foreground effect or new owner was
introduced. The matched reference records native and reservation buttons side by
side, initial/repeated fitting, asymmetric/excessive padding, clearing, 260-point
width, 2× text, RTL/dark and explicitly insufficient 20×24 bounds.

`testComposedContentUsesNativeImageAllocationInBothToolbarSlots` failed with 32×22
before the fix and passes with 32×32 after it, inside actual 56×36 toolbar buttons
in both leading and actions. It covers empty reservation, retained roots/controls,
explicit insets/alignment and clearing, enabled/selected changes. A separate host
regression changes preferred content 32→40→32 without replacing the button/root.
Legitimately insufficient allocations still constrain content; no impossible
32-point guarantee is made for a smaller parent.

Compact-title review found a second issue: removing optional status while changing
preferred height was rejected by the coupled-removal publication guard. Preferred
width/height now travel through the existing geometry classification, restricted
to the associated retained boundary. Widget and both native regressions cover
status removal, retained State/root, and rejection of an unrelated opacity change.
The normal fixture shows name/status at 1× and a short name without status at 2×;
stress fixtures separately expose long-name wrapping/clipping. The independent
native UIStackView/UILabel title has the same finite native region. Its one-line
UILabel truncation differs from existing Natively Text wrapping; no text API was
added to disguise this difference.

Custom title is standard/compact only, replaces native title/subtitle, and rejects
external subtitle or expanded/collapse intent before effects. Leading/actions
with ordinary native expanded titles retain the accepted mapping. Long/large
Text wraps and can clip within finite native height; this adds no maxLines or
ellipsis API and promises no arbitrary large-title animation.

Composed action: one named native primary action, current enabled/selected state
and callback. Nonempty tooltip is mandatory. Descendants are passive and excluded
from button accessibility; decorative leading has no invented focus/action stop.
Native title Text remains accessible. Nested controls/events, long press, explicit
unsupported foreground/tint (including themed/inactive states), button-provided
Icon inheritance and unnamed composed actions reject before publication.
Supported native background/border/insets/bounds styling/clearing and explicit
descendant Text/decoration styles remain available.

Hosting uses existing iOS 16+/Android24+ facilities and existing button fallback
contracts, without an image/action-discarding no-op. Android API 24 (Android 7.0) application execution now passes; iOS 16–25
runtimes are not installed and remain unverified. This remains experimental. An old/missing/unknown host capability rejects requested composition and
keeps ordinary projected bars usable. macOS advertises0. No executable Live Dev consumer is present. Production FFI integration is exercised
on both applications; shared mutation/event bytes and capability rejection are
tested independently. No Live Dev execution is claimed or invented.

## Validation: fresh follow-up versus reused evidence

| Layer | Result and precise scope |
| --- | --- |
| Fresh pinned Flutter oracle | 3 PASS, Flutter 3.47.2 / Dart 3.13.2: keyed State/current callbacks/removal; loose preferred32×32 versus tight20×24 using the same State; empty Text.semanticsLabel excludes decorative initials and clearing restores text semantics. Framework `d3b14c876900e553bc736ca19295fc09e3853e8e`, engine `a804b261645ef8c13eb3d5c44a5c2fb0340c5539`. This does not establish native fitting/appearance parity. |
| Fresh widgets | 1110 PASS, including optional status removal/preferred-height change and existing reservation, finite compression, hidden retention, callback/disable, restrictions, key/reassembly and event-byte coverage. |
| Reused layout / framework / FFI | 304 / 55 / 140 PASS from the initial slice. Follow-up does not change layout algorithms, reconciliation identity, protocol/ABI shape or transport. Exact v19 measurement and48-byte event, independent capability/malformed association validation remain applicable. |
| Reused bootstrap baseline | 132 PASS / 2 FAIL. Both search-publication error-string mismatches reproduce at unchanged HEAD in a disposable test archive. The follow-up's narrow preferred-geometry removal change has separate passing regressions; these baseline failures are not hidden. Exact test names, expected/actual reasons and unchanged-HEAD excerpts are retained in [bootstrap-baseline.txt](evidence/bootstrap-baseline.txt). |
| Fresh Android native | 146 PASS:122 host,20 measurement,4 slot; Robolectric API 34. Includes preferred geometry removal and empty-label exclusion/clearing, plus controlled delayed HTTP success/failure/replacement/late-after-remove, malformed graph rejection before effects, fitting and retained roots. |
| Fresh iOS native | 203 PASS, iOS 27.0 Simulator; existing clipboard permission-prompt test excluded. Matched native image allocation in both toolbar positions, preferred extent updates, status-removal publication, decorative Text semantics/clearing, controlled URLProtocol image races, input and styling. |
| Fresh iOS application | iPhone 17 Pro Max iOS 26.4,440pt. Paired Runner observer/input driver run5 passes counters1/11/21/31/41/51, initial reservations, both 32-square button contents, disabled/selected, image replacement, styles/clearing, normal2×/long titles, RTL, OS light/dark, search restoration, ordinary expanded/collapsed titles, removal/recreation and native overflow. |
| Fresh Android applications | Pixel 9 Pro API 36 and task-owned API 24 Android 7.0 emulator; real pointer input, current callbacks through51, enabled/selected, styles/clearing, long/2× text, RTL/light/dark, search, collapse, removal/recreation and native overflow. API 24 used density2,1280×2856 test viewport then900×2000 narrow; screenshots captured externally because UiAutomation.takeScreenshot returns null there. API 36 uses density3. Both assert actual light/dark configuration; API24 uses public UiModeManager because the shell command is absent. Mode/display cleanup runs in finally. Temporary settings restored. |
| Fresh actual VM lifecycle | Managed source-change `r` and `R` on iOS 26.4 and AndroidAPI 36. Native observer holds weak root/control objects: same objects after hot reload/content update, old objects released after restart. Earlier source-change runs independently establish retained Dart State/current widget, reset/disposal on restart; native unit/application removal checks establish teardown. |
| Fresh TalkBack | Actual service traversal and emulator touch gestures on API 36: title name/status readable, no extra initials stop, one named native action, activation once, disabled action silent, search close restores title focus, subsequent activation once. Empty Text semantics mapping was corrected in existing native text paths and tested against Flutter. Service settings restored. |
| Fresh already-open overflow | Android refreshes visible rows in the same native popup. Labels/enabled/selected/current callbacks and removal tested without dismissing it. UIKit keeps a visible row snapshot until dismissal; a separate UIKit-only reference reproduces this. Disabled/removed stale rows cannot invoke current actions; reopening exposes current labels/enabled/selected state and current callback once. No synthesized menu synchronization. |
| Fresh tool inventory |17 PASS; lifecycle observer selection uses existing registration. Scoped analysis has zero errors with recorded baseline warnings/infos. Formatting reviewed. |

See [compact before/after evidence](evidence/README.md), native geometry and
[sizing-followup-validation.txt](evidence/sizing-followup-validation.txt). The
native reference repeats unchanged fitting; application observations assert final
Dart/native allocation agreement and retained root/control identity. Initial empty
and hidden reservations do not fabricate child geometry. Search concealment and
restoration retain the last valid layout. No stable-size oscillation or doubled
inset allocation is observed. Explicit removal and switching slot ownership may
recreate objects; there is no cross-slot identity promise.

The generated app is a source snapshot. Refresh its SDK and RunnerTests after
changes. Failed stale-copy attempts, one install racing an instrumentation run,
and overflowing test timers are excluded from final-source acceptance. Launching
a reference app during an iOS input run also invalidated that run; the clean paired
run5 passes without overlap. These were corrected in test execution, not with
production scheduling or navigation machinery.

Reused evidence: committed Android leading placement/popup theme correction;
ADR-0037 G-H4.0 negative UIKit foreground-fade result; unchanged decoration
conformance exception; accepted search/native-title ownership; initial byte fixtures
and unaffected suites. Native button background/input stay native; no composed
foreground fade/tint is synthesized. Semantic overflow omits avatar pixels.

## Verdict and remaining boundaries

The sizing correction and the bounded experimental implementation are reviewable,
with fresh real input on both platforms and AndroidAPI 24. The owner authorized
a scoped local commit with acceptance gaps open. Full acceptance remains pending:
full VoiceOver traversal/activation/disabled/focus restoration has not run, and
iOS 16–25 execution is unavailable. This environment
has only iOS 26.4/27.0/27.1 simulator runtimes; completing the former needs an
appropriate VoiceOver-capable iOS target, and the latter needs an installed older
supported runtime or an explicitly authorized device. No physical-device work is
authorized. Native accessibility properties/XCTest are not substituted for VoiceOver.
No executable Live Dev consumer exists; this is an absent integration, not a tested
transport. Production FFI and shared protocol are verified.

Circular avatar content is separate from the surrounding native button shape.
The native control can remain pill-shaped or rounded according to its platform
configuration; packaging does not change that shape or synthesize foreground
fading/tint.

UIKit's already-open More menu is a native snapshot; reopening refreshes it. This
is a verified platform boundary, not a promise of live visible row updates.
UIKit ordinary large-title transition appearance retains its existing independent
acceptance limits. UIKit260-point narrow fitting is independently verified; the
application covers crowded overflow at440pt rather than a separate260pt window.
Unsupported by this slice: custom expanded-title morphing, multiple essential
interactions per action, nested editors/scrollables/platform views, standalone
arbitrary button composition and broader logo/badge/counter/progress/menu APIs.
Broader AppBar composition and Phase 15 remain open.

## Reproduction and protected work

Run from the repository unless a working directory is specified. Use a fresh
generated app or refresh its task-owned SDK copies to avoid stale-source evidence.

```sh
bin/natively create natively_avatar_app --output /tmp --org com.example
# Copy app_bar_avatar_main.dart and normal counter assets to the generated app.
# The CLI's normal asset preparation/build registers native sources/resources.
# For an existing generated app, refresh native/ into natively_sdk/native/ and
# RunnerTests.swift into ios/RunnerTests/RunnerTests.swift.
dart tool/test_generated_ios.dart --app /tmp/natively-avatar-app \
  --simulator 21D1D23A-4F67-45D6-8002-4522F9BC3403 \
  --only testAppBarAvatarCompositionInspection --results /tmp/avatar-ios-sizing-acceptance5
# Generated app cwd, using repository bin/natively:
natively build apk --debug -t lib/app_bar_avatar_main.dart
# Android source sets discover AppBarAvatarAcceptanceTest.kt. In a generated app,
# change only its MainActivity import to the generated namespace and copy test deps.
adb -s emulator-5554 shell am instrument -w \
  -e class com.natively.android.AppBarAvatarAcceptanceTest#composedAvatarsUseRetainedNativeControls \
  com.example.nativelyavatarapp.test/androidx.test.runner.AndroidJUnitRunner
# Package dirs:
dart test # natively_widgets, natively_layout, natively_framework, natively_ffi
# examples/counter/android:
./gradlew :app:testDebugUnitTest --tests com.natively.android.NativelyAndroidHostTest \
  --tests com.natively.android.StaticAppBarMeasurementTest \
  --tests com.natively.android.AppBarSubtreeTest
# Native iOS package; exact simulator ID may differ:
xcodebuild test -scheme NativelyIos \
  -destination 'platform=iOS Simulator,id=394B2939-328F-412D-9199-74C45E9164E6' \
  '-skip-testing:NativelyIosTests/NativelyIosTests/testClipboardCAbiFunctions()' \
  -parallel-testing-enabled NO
# oracle cwd, pinned SDK:
/tmp/avatar-flutter3472/bin/flutter test
```

Independent reference source is retained under `reference/`; build the Android
Gradle project with AGP 9.1.1 / SDK 36 / MDC 1.14.0 and the UIKit source as a simulator
app with a generated Info.plist. The matched UIKit fitting source is `reference/ios/fitting.swift`; its public
imageView-frame results are in `evidence/ios-matched-fitting.json`. The independent
More-menu reference is `reference/ios/overflow.swift`. It writes Documents/geometry.json; Android writes
files/geometry.json and AVATAR_REFERENCE logs. No Natively imports are permitted.
XcodeBuildMCP was unavailable; native CLI tools were used on simulators only.

Separate dedicated widget classes implement all fixture subtrees. Registration
uses existing Android source sets, SwiftPM discovery, already registered
AppBarContent/RunnerTests files and existing acceptance-selection tooling. No
protected Xcode-project registration change was necessary. The owner's
`examples/counter/lib/icon_button.dart`, Xcode project, form fixture, assets and
heap dump were not edited by this task. The protected example changed concurrently;
the owner's latest version is preserved. The owner subsequently authorized a scoped local commit of the experimental
implementation, preserving these gaps. No push or physical-device work is authorized.

Flutter API verified: complete AppBar34-entry and all four IconButton26-entry
constructors/styleFrom and relevant properties; both complete 17-entry pinned
Text/Text.rich constructor audits were rechecked against API_FIDELITY.md. See the
repeated API audit.
Flutter baseline:3.47.2 / Dart3.13.2, pinned framework above.
Intentional deviations: native geometry/minima/overflow, finite clipping, explicit
accessible primary action, native background feedback without composed foreground
fade/tint, standard custom-title-only mapping and hosted-only composition.

## Local commit validation — 2026-11-03

The authorized packaging pass validates the staged source snapshot separately from
the owner’s working-tree edits. [Packaging validation](evidence/packaging-validation.md)
records fresh checks, prerequisites, reused application/native evidence, exact
baseline failures and the protected-file/source manifests. No production behavior
was changed during packaging; the additional CLI test checks generated iOS source
registration. The feature remains experimental and Phase 15 remains open.
