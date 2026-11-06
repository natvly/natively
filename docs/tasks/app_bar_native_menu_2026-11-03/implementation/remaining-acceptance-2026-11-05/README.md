# Remaining menu acceptance and Android positioning — 5 November 2026

The Android body-menu displacement is corrected in the existing menu presenter.
The original rapid-contact diagnosis is resolved: the contact reaches the Dart
engine, then the mounted root rejects an action from a route that is no longer
eligible. No new dispatch, navigation or synchronization mechanism is justified.
**Complete menu admission and Phase 15 remain open. N1 remains pending and
unimplemented.** This report covers both the remaining-acceptance request and the
additional positioning request; unavailable checks are not counted as passes.

## Confirmed positioning defect and correction

The supplied recording was inspected before diagnosis. The actual Counter source
was copied byte-for-byte into the separate generated fixture; the owner's Counter
Dart and Xcode files were not edited. The receiving Android ellipsis control was
`NativelyConfiguredButton`, frame `(421,1233)–(565,1377)` physical pixels, size144²,
density3. Its screen and window origins were both `(421,1233)`. It was neither the
neighboring text button nor an AppBar/parent anchor.

`TextView`/`MaterialButton` had internally scrolled its **content** to `scrollX=524288`.
`getLocalVisibleRect` therefore returned `(524288,0)–(524432,144)`. Adding that to
the button's window origin supplied the native provider the false rectangle
`(524709,1233)–(524853,1377)`. The official provider correctly edge-clamped this
invalid offscreen anchor to popup origin `(839,1377)` in its1280×2628 available
window. The resulting menu appeared by the neighboring text control.

`NativelyAppBarMenu.updateBounds` now uses the existing Android visible **frame**
contract: `getGlobalVisibleRect` (root-relative, ancestor clipping included) plus
`rootView.getLocationInWindow`. It does not add the control's internal content
scroll or use `globalOffset` as a frame origin. The corrected rectangle is
`(421,1233)–(565,1377)`; the same official provider produces `(421,1377)` for the
417×300 popup. Text-button opening independently supplies `(595,1233)–(859,1377)`
and produces `(595,1377)` for its445×444 popup.

System status/nav insets remain156/72px; popup-host origin remains `(0,0)`.
No manual inset subtraction, density compensation, alignment override, arbitrary
offset, sibling anchor or second placement algorithm was added. RTL and native
edge avoidance remain the official provider's responsibility. A left-edge fixture
anchor x0 legitimately produces popup x24; a right-edge avatar legitimately fits
inward. UIKit can overlap/highlight its source: below-the-button placement is not
a cross-platform promise.

![Actual Counter before/fixed; independent official native probe](evidence/android-position-comparison.png)

The third panel is an **independent probe**, not implemented Natively support. A
real MaterialButton at the same421/1233 frame opens official Material3
1.5.0-beta02 `DropdownMenuPopup` in the same dark Expressive theme with matching
labels, font icons and states. It supplies the same rectangle directly and gets
the same417×300 popup at421/1377. Its surrounding page chrome differs; only the
matched trigger/menu area establishes the coordinate comparison. Source:
[sources/NativePositionReferenceActivity.kt.txt](sources/NativePositionReferenceActivity.kt.txt).
Raw before/fixed/provider records are in [evidence](evidence/).

Primary contracts reused: Android
[View.getGlobalVisibleRect](https://developer.android.com/reference/android/view/View#getGlobalVisibleRect(android.graphics.Rect,%20android.graphics.Point)),
[Compose popup positioning](https://developer.android.com/reference/kotlin/androidx/compose/ui/window/PopupPositionProvider),
and the official pinned Material3 source jars retained in the external artifact
manifest. No new dependency or change to the approved Compose/UIKit mappings.

## Rapid contact: exact authority boundary

The prior report stopped at the native handler. Bounded logging was added only
to the isolated source copy at native delivery, engine registration, mounted-root
authority and application callback. The final builds remove those hooks and their
host/framework sources match the repository byte-for-byte.

| Timestamp (epoch seconds) | Observed outcome |
| --- | --- |
|1793834224.849209 | Native Push B handler; registered, not search-held/staged, dispatcher present. |
|4224.849747–.850100 | Dart engine receives node8; current root callback and route authority true; application push intent runs. |
|4224.918223–.918941 | Second native handler and Dart engine both receive node8. Callback remains registered. Active Dart transaction is non-native, outgoing lifetime1 matches source; root authority is false and action is rejected. |
|4228.935486 | UIKit accepts Back. |
|4229.049380 | A leading contact reaches Dart during return while committed top is still B; root rejects its action. |
|4229.443205 | A commits as current route. |
|4230.899325 onward | Fresh A avatar request is eligible; menu displays, current selection fires once, and completion closes that controller. |

This is **not lost callback registration, publication loss or failure to reach
Dart**. It is the existing committed-route/action-authority policy, including its
Dart-transaction exclusion. The preimplementation AppBar specification required
current committed-route authority before menu code existed; see
[stage_2_native_app_bar_api_preimplementation.md](../../../stage_2_native_app_bar_api_preimplementation.md).
Owners: `mounted_host.dart` current-generation closure → `native_control.dart`
root action gate → application callback. Lifecycle completion is intentionally
allowed for covered owners. We did not broaden the policy or alter navigation.
The pinned Flutter route source does not establish this exact Natively gate, so
this report does not claim Flutter conformance for every transition contact.

New per-platform Dart regressions change authority **without rebuilding** the
subtree, reject press/selection while ineligible, allow native close observation,
then replace the callback retaining node/token and invoke only current intent
once after authority returns. These protect the observed contract; they do not
promise UIKit accepts every contact during transitions.

### Exact eligible overlap now captured with actual input

The previous XCTest contacts preceded B eligibility and remain failed coverage
attempts. A subsequent public desktop-input run captured **five strict sequences**:
body live-avatar A→B, body icon B→A, AppBar avatar in both directions, and AppBar
icon→body live-avatar. Every recorded fresh touch-down follows route commit and
settlement; its ordinary callback and new native display precede the old dismissal
completion. Older completions leave the newer controller/presentation intact;
current selections fire once. The final attempts were executed by the agent.
No manual participation is still needed for this check.

[Exact timestamps, presentation identities, traces and inspected captures](eligible-overlap-keyboard.md)
separate this actual application evidence from reused deterministic held-completion
R2 tests. No production timing, route eligibility, animation or navigation mechanism
was changed. N1 is unrelated to this successful interval and remains unimplemented.

## Fresh checks and reused evidence

| Requirement | Evidence and precise status |
| --- | --- |
|Body icon/text/live avatar, independent neighboring anchors | Fresh actual Android input and UIKit26.4/27.0; inspected correct source/menu areas. Avatar uses supported ClipOval/live subtree. |
|AppBar leading/actions after scroll | Fresh Android and both UIKit runtimes; inspected menus at native toolbar sources. Prior T1 contextual fitting, painted bounds, single-background and glyph-contrast comparisons reused unchanged. |
|Vertical/horizontal scrolling | Fresh Android lower avatar after vertical scroll; horizontal icon before and avatar after horizontal scroll. Both UIKit runtimes lower/avatar after vertical scroll;27.0 horizontal avatar/submenu and returned icon. Native menus retain their platform placement. |
|RTL and edges/constrained triggers | Fresh Android text RTL/check state, left icon and right avatar; UIKit RTL text and edge avatar. Bounded48/104px-equivalent controls. A separate complete narrow-window/Dynamic Type matrix is reused only where already recorded; no new broad coverage claim. |
|Nested entry/selection and Back | Fresh Android child Back preserves parent, root Back dismisses; nested selection fires once. Fresh UIKit icon/text/avatar submenu selections. |
|Disabled/checked/current callbacks | Fresh Android disabled-row attempted activation does not invoke; checked reopen and RTL check. Whole-trigger disabling prevents avatar open. Callback replacement gen1 fires once before and after return to retained A. UIKit current/disabled rows and selections exercised; existing stale-row/retained identity suites reused. |
|Movement/removal and open updates | Fresh Android and UIKit27.0 actual onOpen→setState fixture: retained source movement, row disabling/removal, owner removal. Android tracks the moved source and keeps a snapshot; stale selections close but invoke nothing. UIKit updates rows in place; disabled activation keeps the menu open, removal removes the row. Native source-preview movement comparison is recorded below. Owner teardown dismisses without delivering onClose to a disposed declaration. |
|Rapid navigation/retention | Fresh Android menu A→B, B menu, Back to A state1/gen1/current callback; two quick push contacts admit one push and return. Fresh UIKit continuous contacts and settled return. Prior closed/open/opening/dismissing navigation flows reused. Five fresh eligible overlap sequences now pass with actual input and timestamps as linked above. |
|Android keyboard/D-pad | Fresh matched independent official Compose/application input verifies Down focus, disabled-row skipping, Space/Enter activation, submenu entry/selection, Back return, root Escape and restored-trigger Enter. Right does not enter and Left does not return in either implementation; Enter/Back work. See [comparison](eligible-overlap-keyboard.md). No external keyboard-device claim. |
|Android TalkBack | Fresh real emulator touch exploration, swipe traversal through checked/disabled rows and submenu, disabled double-tap nonactivation, nested selection once, focus restored to body icon; AppBar live avatar activation/selection/focus restoration and body text opening. Visual focus and application traces inspected. Speech/audio not assessed. Temporary settings restored to services=null, accessibility_enabled0, touch_exploration_enabled0. Other UiAutomation session untouched. |
|UIKit accessibility | Existing unfiltered description/trait audit passes for body idle controls and submenu; native disabled-row accessibility queried in fresh input. Full VoiceOver speech/rotor/traversal/activation/focus restoration remains outstanding. The owner explicitly chose “Continue; record manual check as outstanding”. |
|UIKit keyboard | Fresh three-way Natively/controlled UIKit/automatic UIKit delivery comparison: arrows, Space and Tab reach UIWindow but do not move menu focus under unchanged settings in any case. XCTest Return/Escape do not deliver HID40/41. This resolves classification as matched conditions/driver limitations, not a demonstrated Natively defect or universal native limitation. Actual hardware-keyboard acceptance remains unverified. See [delivery evidence](eligible-overlap-keyboard.md). |
|Older runtime/fallback | Installed runtime inventory includes26.4/27.0/27.1, no16–17.3 target. Only authorized26.4/27.0 used. No creation/physical operation. Modern forced-fallback/reference tests cannot establish older execution or resolve direct-opening conflict. Owner explicitly refuses providing/downloading older iOS; no eligible authorized target exists and no further request is pending. |
|Automatic overflow | Existing AppCompat/native Toolbar and UIKit approved navigation-bar anchor contract unchanged. Reused accepted overflow application/reference/keyboard evidence. No new overflow placement claim from visible-button screenshots. |
|Search/progress/composition | Prior valid regressions and explicit-icon-search actual input reused. N1 automatic-search destination-preparation failure remains separate, pending and unimplemented. No result host, search, progress, ordinary button or navigation mapping changed. |
|Reload/restart | Reused rapid-navigation final application evidence: resident reload71ms/restart96ms with retained/current callback checks as documented. This coordinate-only follow-up adds no lifecycle contract. |

![UIKit26.4 lower avatar; UIKit27 RTL text and scrolled leading](evidence/ios-position-sheet.png)

![Light UIKit horizontal scroll and returned anchor](evidence/ios-horizontal-light-final.png)

![Android states, TalkBack focus and retained callback](evidence/android-states-sheet.png)

The actual light27.0 horizontal sequence uses explicit **app-window-only** light
configuration. The earlier “light” driver omitted that argument and inherited dark
system appearance; its successful test is dark evidence only. No simulator theme
setting was changed. Fresh screenshots are inspected; property equality alone is
not used as visual acceptance.

## Movement while open: independent UIKit comparison

The task-only onOpen fixture moves the retained source down120pt through ordinary
Dart setState/layout. Android's existing native pre-draw tracking moves the popup
with its source. UIKit retains the original native preview/menu position during
that presentation; it does not follow the moved live row. This is not treated as
proof of stale Natively association.

A separate public UIKit UIButton/UIMenu reference starts at y269, requests its
ordinary next view layout from willDisplay, and moves the same UIButton to y389.
It likewise keeps the first menu at the original source. After selection/dismissal,
reopening uses y389. The actual Natively test independently asserts retained
button frame originalY+120, reopens at the new source, and selects twice with
opens2/closes2/current callbacks2. Both tests pass on27.0. This is a timing-matched
native reference, not implemented Natively support or a second presentation path.
No timer, dispatch queue, polling or replay was added to either integration.

![UIKit layout movement and reopening; Natively current-source reopening](evidence/ios-native-movement-comparison.png)

![Android tracks movement; UIKit moved-source snapshot and disabled update](evidence/movement-native-sheet.png)

The earlier probe moved the native frame synchronously inside willDisplay and
therefore let UIKit lay out the first menu at the new location. It is preserved
as an explicitly different timing experiment, not used as a matched comparison.
The final reference uses viewDidLayoutSubviews; source and full result provenance
are retained. These probes establish this movement case, not every interrupted
transition or all UIKit runtimes. No geometry promise is broadened.

## Regression results, failures and build boundary

- Android red: old coordinate conversion,6 tests/1 failure; expected independent
  frame140/316–188/364, actual524428/333–524476/381 after content scroll524288/17.
- Android green:7 menu tests, plus4 subtree,4 icon metrics and122 Android-host
  tests: **137 passing**, no failures/skips. Covers positive/negative content
  scrolling; ancestor clipping/scroll; RTL; retained translation; offscreen/removal.
- Dart: **196 passing** across menu, AppBar icon button, button state and navigation
  transaction/commit suites. New authority tests run for each platform. Targeted
  analysis passes and edited Dart test is formatted.
- Actual UIKit:27.0 body-positioning and cross-page-contact cases2 pass;26.4
  positioning1 pass;27.0 horizontal light1 pass;27.0 movement/row/owner lifecycle1
  pass;27.0 retained-movement reopening1 pass, plus the independent UIKit movement
  probe1 pass. These earlier counts alone do not imply exact overlap. The continuation separately captures five strict actual-input overlap sequences and three passing observational keyboard tests; those tests do not claim hardware-keyboard acceptance.
- Normal generated-project debug builds pass through the CLI for Android and
  simulator iOS with diagnostic hooks removed. Generated project uses approved
  Compose1.5.0-beta02/compileSdk37/Kotlin2.4.10/AGP9.1.1/Gradle9.3.1 baseline.
  Existing tooling future-version warnings retained; no build/dependency change.

Failures are preserved externally and indexed in the artifact manifest: wrong
initial test filenames (loading errors), missing mutation acknowledgement in the
new test fixture (staged commands were incorrectly treated as drained), initial
18-contact request beyond XCTest's10-tap limit,26.4 selection using27.0 derived
data (zero tests; not a pass), horizontal full-height scroll moving its source
outside viewport, mislabeled dark capture, and concurrent CLI asset sync causing
one iOS directory-deletion failure. The initial movement fixture used a Column
with controls obscured by the navigation bar; the task-only fixture now uses the
existing ListView inset path. A later iOS assertion incorrectly expected a newly
disabled native row to dismiss when tapped; the screenshot/hierarchy show a
disabled row, no callback and an open menu. The corrected fixture asserts all
three, then uses outside input to dismiss. Its removed-row case asserts UIKit
actually removes that row. The original failures remain retained. Corrected
selection/fixtures and sequential
builds pass. No valid semantic assertion was removed. Early closed/transition
captures and unmatched glyph probes are excluded from visual acceptance.

## Change inventory and ownership

The initial correction changed the **Android native host**,
`native/android/src/main/kotlin/com/natively/android/NativelyNativeMenu.kt`:
existing updateBounds delegates to frame conversion helper in the same owner.
Tests changed: `native/android/tests/NativeMenuTest.kt` two coordinate regressions;
`packages/natively_widgets/test/app_bar_native_menu_test.dart` two dynamic route
eligibility/lifecycle/current-callback regressions. Documentation: this task
ledger/evidence plus bounded supported-surface/ADR/roadmap links. No iOS production change.
The eligible-overlap/keyboard continuation changes only task evidence, isolated
fixtures and bounded documentation. The first [preservation record](evidence/eligible-overlap-keyboard/checkout-preservation.json)
finds all 280 checked files unchanged. The [final check](evidence/eligible-overlap-keyboard/final-preservation.json)
finds framework/native sources still unchanged and one protected Counter example
changed concurrently, outside this chat. That file is left untouched.
The isolated logging builds are distinguished from the earlier clean generated
builds; diagnostics only observe existing dispatch and lifecycle owners.

Existing abstractions inspected:
- NativelyAppBarMenu presenter, existing public Compose position provider and
  pre-draw anchor tracking, menu snapshot/selection validators.
- NativelyAndroidHost/NativelyAppBar current View and overflow association;
  native body subtree/configured control hosting and retained measurement.
- UIKit retained UIButton/menu interaction, configured fitting/grouping and
  existing dismissal-completion owner.
- Engine callback registry, NativeTreeRoot action/lifecycle dispatch,
  NavigationActivity and mounted route authority; MenuController association.

Reason a new abstraction is necessary:
- None. A small helper makes the existing owner's frame contract directly
  testable; it is not a new presenter, coordinator or public abstraction.

Ownership analysis:
- Dart owns: application intent, current callbacks, checked declarations,
  explicit controller requests and eligible route lifetime.
- Natively owns: retained association, valid current row/owner selection,
  root-to-window anchor conversion and guarded event delivery.
- Native platform owns: content scroll, menu layout/edge avoidance, drawing,
  animation, focus, accessibility, keyboard, Back and dismissal.

Platform requirement being satisfied: official popup provider receives a visible
View **frame in window coordinates**, not scrolled text-content coordinates.
Why existing ownership is insufficient: ownership was correct; its coordinate
adapter used the wrong rectangle. Correct the adapter rather than take placement
away from Compose or alter ordinary button content/configuration.

Flutter API verified: reused complete MenuAnchor/MenuController/MenuItemButton/
CheckboxMenuButton/SubmenuButton audits; no constructor or public promise added.
Flutter baseline:3.47.2/Dart3.13.2, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`.
Intentional deviations: bounded native rows and native open observations/snapshots,
platform popup placement, documented older fallback limitations and current route
authority. Ordinary null-callback buttons remain disabled; no ordinary-button
`nativeMenu` property is restored.

## Costs, provenance and readiness

No new dependency or integration-size change is introduced by this correction.
Earlier actual matched-release integration delta remains **770,420 APK bytes**
(21,133,163→21,903,583,+3.65%); it predates body/submenu extensions and is reused
with that limitation. **831,146 bytes remains probe-only evidence**. No fresh
release-size, startup or memory result is claimed here. Prior measured limits
remain in the original implementation report; debug test timings are not launch
benchmarks.

The coordinate correction and focused authority coverage are ready for scoped
review with the passing checks above. **The complete native-menu slice is not
commit-ready as fully accepted**: full UIKit assistive/hardware-keyboard acceptance,
older16–17.3 execution/direct-opening admission and
the separate N1 preparation issue remain explicit. Phase15 stays open.
Protected Counter/example/Xcode and unrelated/concurrent source hashes are checked
against the turn-start snapshot. No staging, commits, pushes, cross-chat messages,
new device creation or settings left changed.

[Reproduction](reproduction.md) records the isolated fixtures, build/test commands
and authorized target IDs. The [artifact manifest](artifact-manifest.json) hashes
the retained sources/evidence and indexes external raw captures, failed logs,
official source jars and full result bundles. The [eligible-overlap and keyboard
addendum](eligible-overlap-keyboard.md) records the fresh checks, input limitations
and exact outstanding prerequisites. A result bundle's existence alone
does not establish a pass; the paired log and classifications above are decisive.
