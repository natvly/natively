# Contextual icon and live-avatar fitting — 4 November 2026

**Modern-iOS fitting correction implemented and exercised on 26.4/27.0. The complete menu slice is not commit-ready; Phase 15 remains open.** F1 remains rejected. F2, ordinary-button promotion and a replacement public menu API were not implemented.

## Cause and correction

MenuAnchor legitimately selects the existing UIButton host for public callback-controlled `performPrimaryAction()`. The error was then selecting a **standalone** glass configuration merely because the icon needed that host. Ordinary simple icons remain system UIBarButtonItems. Live avatars already use the existing configured/subtree host even without a menu; their implicit default likewise acquired standalone glass fitting, including 12pt horizontal insets. Consequently the menu icon had a different persistent surface and the avatars acquired 56pt pills around 32pt content.

The October 26 contextual toolbar correction already assigns the surface to the bar for semantic prominent content. Extend that existing policy to implicit default/semantic-filled icon-family content on iOS 26+. `ButtonConfiguration.usesToolbarContentOnlyIcon` resolves both construction and background classification. The existing UIButton supplies its native image/content fitting without a standalone configuration; the existing toolbar supplies its shared or prominent surface. Native symbol metrics remain native. Tag 0 is the **actual composed-avatar wire shape**; tag 2/4 cover empty/native-size symbol content. Explicit symbol geometry, factories, insets, border/shape or state palettes retain configured ownership.

Clearing explicit configuration clears its update handler and restores content-only fitting on the same UIButton. Entering an explicit configuration clears a previously inherited tint before applying the native factory. Semantic prominence retains the earlier resolved-image contrast correction. No Dart production, native menu presenter, ABI, dependency, public constructor, structural-layout or identity-rule change was necessary.

The doubled-background correction remains authoritative: resolved glass factories 9–12 suppress their redundant shared toolbar background **and remain singleton groups**. Implicit contextual content resolves as plain content instead of masquerading as a glass factory. Ordinary neighboring items retain normal shared backgrounds. Avatar clipping, color, image and badge are application-owned decoration, never a signal to suppress legitimate content.

## Retained direction input correction

Actual pointer input found a second existing-owner defect after an LTR→RTL update:
the compact bar moved its controls, but its navigation container retained an LTR
layout-direction trait. A public-window diagnostic in the disposable generated app
observed the tap reaching the bar container instead of the visible enabled button.
The button accepted local hit testing; programmatic controller opening still
presented the actual rows. This was a direction-context failure.

The existing `NativelyPageNavigation.applyChrome` direction owner now applies its
public iOS17+ trait override for compact and expanded AppBars. Clearing removes
the override. It already applies matching semantic attributes. No new coordinator,
input forwarding, gesture or presentation mechanism was introduced. The approved
ambient-direction rule in ADR-0042 is unchanged. Apple documents
[trait overrides](https://developer.apple.com/documentation/uikit/uitraitoverrides-swift.struct)
as changes for an object and its descendants, and
[layoutDirection](https://developer.apple.com/documentation/uikit/uitraitcollection/layoutdirection)
as the environment's direction. Documentation establishes those public APIs;
failed-before/passing-after input establishes this particular hit-region defect.

The strengthened compact-direction native test failed before the change. All
geometry comparisons remain: their independent native controller now receives the
same public direction trait. The initial subsequent run's seven failures included
an obsolete assertion that compact bars remove the override and six reference x
positions measured with different direction traits. Those failures are retained.
No painted-geometry assertions were deleted.

A separate leading-placement fixture failure attempted to transfer one external
MenuController between two different anchors before the old one detached. This
violated the existing one-attachment contract. The corrected fixture gives the
separate leading anchor its own controller. Real leading opening and selection
then pass. This does not change controller ownership rules. Disposable input
instrumentation was removed before the final normal generated build; diagnostic
and trial-SDK runs are not application acceptance.

![Fresh direct opening in RTL actions and leading placement](evidence/directional-input.png)

These final application frames follow real taps with local text scale 1.8, retained direction changes, selected state and an individually disabled action. Selection counts advance exactly once; outside dismissal and reopening are asserted. The enlarged initials are application-owned live content, not a second native button surface.

## Matched visual evidence

![Before, corrected application and independent UIKit controls](evidence/matched-default.png)

Each row orders menu icon, ordinary icon, menu avatar, ordinary avatar. The ordinary simple icon is still a real system bar item; the other controls use the required public UIButton/live-content path. The independent UIKit app imports no Natively code. It uses identical native-size ellipsis,32pt live avatar reservation, toolbar grouping, theme and public direct-menu activation. It establishes fitting/appearance, not Dart controller conformance. The owner's direct-toolbar reproduction remains a separate system-item visual reference.

| Painted measurement, light/default | Natively26.4 / independent26.4 | Natively27 / independent27 |
| --- | --- | --- |
| Menu ellipsis total ink |58×11px, top247px|58×11px, top247px|
| Ordinary system ellipsis total ink |58×11px, top248px|58×11px, top248px|
| Both avatar discs |96×96px, top204px|96×96px, top204px|
| Avatar center |84pt|84pt|

Screenshots are 3×. The 1px (⅓pt) symbol raster alignment difference is present in the independent native reference too; no artificial offset is applied. Avatar paint is exactly 32×32pt, including after content reservation updates. [Pixel component measurements](evidence/painted-bounds.jsonl) are separate from [accessibility frames](evidence/frames.txt). Default menu icon AX36×18 and ordinary AX≈36×36 do **not** imply different painted icons. AX frames alone were insufficient to detect the original persistent surface difference.

![Filled, explicit glass and independent semantic prominence](evidence/matched-styles.png)

Default and semantic filled now use the matching native toolbar surfaces. Explicit plain/glass pairs remain matched configured controls. UIKit26.4 and 27 have different factory fitting; explicit glass avatars retain native 56pt outer width for 32pt content. This is a deliberate explicit-factory request, not a reason to force all avatars to a fabricated button dimension. Both control types preserve live content allocation. The iOS 26.4 ordinary prominent system glyph's cyan tint versus the configured prominent white glyph also occurs in the independent same-configuration reference; the previously corrected black configured glyph has not returned.

[Actual application direct-opening film](evidence/application-direct.mp4) and [independent UIKit film](evidence/independent-uikit-direct.mp4) show idle, native press feedback, direct application rows, outside dismissal and restored toolbar surfaces. Both use the same three rows/check/disabled state. Temporary native stretching, blur and pressed avatar lightening occur in the independent reference; no second persistent toolbar capsule is introduced. The application film is20–32s of its raw recording; the independent film is51–62s of its separate recording, cropped equally and scaled to 660px. They are independent interactions, not synchronized animations.

![Retained live content and styling/clearing](evidence/retained-content.png)

The fixture uses actual supported asset `DecorationImage`/ClipOval composition, initials, a live badge, local text scale 1.8, and explicit button styling. Foreground styling of arbitrary composed descendants is intentionally rejected by the existing API; avatar descendants keep their own styling. Native factory transformations are distinct from requested base color values. See the color comparison/limitations ledger below. Owner removal is checked for actual dismissal and no additional selection, not merely disappearance of an anchor property.

![Explicit native factories with the same base colors](evidence/color-comparison.png)

The narrow color comparison supplies the same green foreground (`#008000`, symbols only) and yellow background (`#ffcc00`) to public UIKit configuration properties. Both applications retain neutral glass surfaces for the explicit glass factory, while the filled factory displays yellow surfaces. Toolbar glyphs remain dark in both independent/native-host controls despite the supplied green base foreground. The native property assertions verify correct forwarding; they do not establish literal painted-color fidelity. Avatar images versus initials are intentionally different content in this color-only comparison; their 32pt allocation and outer factory are equivalent. These captures are visual checks, not pixel-identical color/animation measurements. No custom color transformer or background drawing was introduced to override UIKit. Clearing restores contextual fitting and preserves the same live avatar State.

## Regression and input results

| Fresh check | Result / evidence boundary |
| --- | --- |
| Native fitting/subtree/menu/navigation/icon/host suites |72 passed on **each** 26.4 and 27.0 after fitting and direction corrections. Strengthened host and color checks also passed on each. |
| Actual generated Dart application |3 tests passed on **each** runtime: light/dark × default/plain/filled/glass, direct icon tap/avatar press, disabled row, dismissal/reopening, replacement callback exactly once, association clearing, four null-disabled triggers; separate larger-text/RTL/leading opening and selection checks. |
| Retained application/controller flow |Repeated final retained test on each: callback decline produces no menu/lifecycle; programmatic open yields actual rows and observed isOpen; dismissal observes false; State count remains 2 through initials→image/badge/style updates; selection once; removal asserts menu dismissal and no stale selection. |
| Independent UIKit |Native reference test passed on each: light/dark × implicit default/semantic prominence, ordinary/menu icon/avatar input. Separate matching three-row transition and retained RTL activation tests passed on each. The RTL reference retains an unchecked row after selection; it is input evidence, not a matched checked-state visual oracle. |
| Focused Dart |191 passed: app_bar_native_menu, icon_button_app_bar, app_bar_subtree and button_state. No public semantics changed. |
| Focused Android |149 passed: host 122, icon metrics 4, measurement 23. Current production descriptor tests 3 passed in an isolated generated project. No Android production changes in this follow-up. |
| Normal generated iOS build / fixture analysis |Normal `natively build ios --simulator --debug` succeeds; no alternate renderer or diagnostic production-host modifications. Fixture analysis has no issues. |

`testHostedDefaultIconsUseToolbarContentAndRetainExplicitConfiguration` compares intrinsic fitting against an independent content-only UIButton, then exercises explicit factory/foreground/background/state palette/insets, clearing, native menu preservation and stable identity. `testDefaultAvatarFittingKeepsLiveContentAndToolbarOwnership` checks actual tag 0 reservation, intrinsic fitting and **imageView allocation** for 32→40→24→32pt with live root/badge identity and disabled hit testing. `testMenuAnchorBackgroundOwnershipRetainsIconAvatarAndOrdinaryGroups` covers default/plain/filled/all four glass factories, menu add/update/remove, actual avatar wire properties, background/group ownership and retained controls.

Before correction the initial icon test failed configuration/intrinsic assertions. Its first run also included invalid UIMenu object-identity expectations (UIKit copies menus); those fixture failures are not production failures. An initial tag 2 avatar test missed the actual wire shape. Strengthening to tag 0 produced **12 failures** (including 56×56 versus 32×32 fitting) before admitting tag 0 in the existing policy. That strengthened test, not the earlier green tag 2 run, establishes failing-before evidence. No valid semantic assertion was removed.

Failed evidence is retained: an interim family-routing mistake exposed 4 symbol-font failures and 8 outdated background expectations before correction; the 29-test interim suites are not final acceptance. Android's first test filter named an unregistered test, an isolated duplicate test path failed compilation, and the first isolated descriptor run used a stale v1 generated SDK. Those are invocation/fixture failures; the copied **current production v2** descriptor passed 3 tests. The first application color fixture also attempted unsupported composed foreground styling and its captures did not prove applied colors; corrected supported fixtures supersede those captures. Full raw logs/xcresults remain under `/tmp/natively-menu-fitting-followup-20261104/`, with compact retained excerpts and hashes alongside this report. Final native/application/reference runs supersede diagnostics and interrupted attempts. A full-tree whitespace check finds only the owner’s existing trailing whitespace at Counter lines 100–101; the scoped changed-file check passes, and the protected file was left untouched.

## Ownership and exact scope

Existing abstractions inspected:

- `_ConfiguredButtonElement._hostedControl`, `_hostedBarStyle`, immutable `_ButtonConfiguration`, IconButton constructor/profile/style resolution.
- `NativelyMeasurementHost` native factory, state colors, intrinsic fitting and retained configuration application.
- `NativelySubtreeSlot` live attachment, native imageView allocation and disabled hit testing; hosted AppBar content sizing.
- `NativelyIosHost` prepared button/item projection, `hidesSharedBackground`, singleton group partition, current callbacks and existing menu presenter/lifecycle.
- `NativelyPageNavigation.applyChrome` existing semantic/trait direction context, including its expanded-title correction.

Reason a new abstraction is necessary: **none**. The owning modules are the existing iOS measurement/configuration host and navigation-container direction application. A computed contextual-fitting predicate extends the same immutable input used by construction and background ownership. No menu-specific button style system was introduced.

Ownership analysis:

- Dart owns: live widget content/State, application checked/enabled state, explicit styling and callback intent (including declining to open).
- Natively owns: faithful contextual configuration, association, retained button/content identity, allocation publication and current-action validation.
- Native platform owns: button fitting/surfaces, transient press feedback, menu rendering/placement/motion/focus/accessibility/dismissal and observed native lifecycle.

Platform requirement being satisfied: requiring a real UIButton for public imperative menu opening must not choose a standalone factory for otherwise contextual toolbar content. Why existing ownership is insufficient: **it is sufficient**; the icon family bypassed the existing contextual policy. No synchronization, renderer, controller replay, static avatar projection, private access, synthetic production input or forced button dimensions were added.

Current-follow-up production changes: `native/ios/Sources/NativelyIos/NativelyMeasurementHost.swift` and the existing direction application in `NativelyPageNavigation.swift`. Tests: the two fitting/subtree methods, strengthened existing host/background test, and compact/expanded direction/independent-geometry checks in `NavigationPageTests.swift`. Documentation: this report/artifacts, ADR-0047, ADR-0042, NATIVE_HOSTS, SUPPORTED_SURFACE, ROADMAP and supersession links in earlier fitting/implementation reports. The raw incremental patch identifies these hunks separately from the large pre-existing dirty tree. Android selector/contrast/background implementation and other concurrent changes were preserved.

Flutter API verified: reuse the completed MenuAnchor/MenuController/MenuItemButton/CheckboxMenuButton and IconButton audits in [the bounded surface review](../../api-compatibility-review-2026-11-04/menu-anchor-surface.md). No public signature or baseline classification changed.

Flutter baseline: **3.47.2 / Dart 3.13.2**, framework `d3b14c876900e553bc736ca19295fc09e3853e8e`.

Intentional deviations: native fitting/appearance and asynchronous native controller observations remain approved bounded semantics. Null ordinary-button callbacks remain disabled; no ordinary button has a nativeMenu constructor/configuration input. F1, F2 and direct automatic UIBarButtonItem.menu substitution were not implemented.

## Remaining acceptance boundaries

- This modern-iOS correction does not change the 16–17.3 path. No authorized installed older runtime was available; its wrapper's additional activation conflicts with the latest direct-opening requirement. No claim of complete cross-floor admission.
- Fresh actual Android input is **reused**, not rerun here: the [preceding fitting report](../trigger-fitting-2026-11-04/README.md) records API 36 icon/avatar, D-pad/Enter, Back, callback replacement, association clearing and retained identity. Current follow-up adds fresh focused Android unit coverage, not new TalkBack or independent Android trigger-reference evidence.
- RTL/leading/text-scale now have actual direct-opening and selection checks, in addition to captures. Full keyboard/VoiceOver traversal, interruption, theme changes during an open snapshot, search coexistence, reload/restart and constrained-width/automatic-overflow application acceptance are not completed by these fitting checks. No conditional overflow test is counted as coverage; this follow-up makes **no fresh overflow claim**.
- Existing valid release-cost evidence is reused: actual integration APK delta 770,420 bytes; 831,146 bytes remains explicitly a disposable-probe result. No new startup/memory estimate is represented as a measurement.
- The owner Counter example changed concurrently during validation; it was neither edited nor restored by this task. Owner Xcode configuration remained unchanged from the recorded starting hash. No sample application, staging, commits, pushes, Python, cross-chat messages, physical-device operations or device creation.

Verdict: the identified iOS 26+ fitting and retained-RTL input defects are corrected through existing owners, with matched native paint and real application input. The **complete MenuAnchor slice remains not commit-ready** until the separate runtime/accessibility/integration gates are resolved. Phase 15 remains open.

Reproduction: [commands and boundaries](reproduce.md), [source hashes](source-manifest.json), [artifact hashes](artifact-manifest.json), [raw-log hashes](evidence/raw-log-manifest.json) and [compact outcomes](evidence/validation.txt).
