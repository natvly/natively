# Menu trigger fitting follow-up — 4 November 2026

**Historical fitting investigation.** The subsequent [existing-owner content-only correction](../content-only-fitting-2026-11-04/README.md) supersedes the unresolved modern-iOS fitting finding and its earlier captures below. Android/contrast evidence remains valid. F1 stays rejected; F2 is unapproved and unimplemented. Phase15 remains open.

## Cause and correction

1. **Android association selected the wrong existing host.** `_ConfiguredButtonElement._hostedControl` treated any MenuAnchor as requiring a configured button. Android already anchors the actual Toolbar item View in `NativelyAndroidHost.presentMenuAnchor`; no replacement was required. Restrict the association-only requirement to the existing iOS mapping. Android now resolves content/style/focus through the ordinary selector. Plain menu and ordinary icons both use ActionMenuItemView, rather than a configured button beside an ActionMenuItemView. Composed avatars already require the existing configured/subtree path and retain it. No Android presenter change.
2. **Configured iOS prominent icons missed the existing foreground correction.** The October26 [toolbar-context correction](../../../stage_3_appbar_evidence/button_hosting_2026-10-25/toolbar-context-followup.md) makes semantic prominence content-only inside a prominent bar item. The menu icon received white baseForegroundColor, but UIKit still painted its template glyph black. The text-and-icon family already resolves the image color independently. Extend that same policy to prominent icon-family content in `NativelyMeasurementHost`, including native state colors. Preserve explicit tint; clearing restores the existing white prominence default, and clearing prominence restores a template image/native default. An internal parsed-configuration flag carries the existing bar prominence into image construction; no new wire/public field.
3. **The remaining iOS size difference is a representation conflict.** The October26 [filled-hosting correction](../../../stage_3_appbar_evidence/button_hosting_2026-10-25/filled-hosting-consistency.md) deliberately keeps simple ordinary icons as system UIBarButtonItems. MenuAnchor forces a configured UIButton so a current callback can request direct opening through public performPrimaryAction. The system item has no equivalent public imperative opener. Native automatic item.menu activation bypasses that callback's decision. This is an unexplained difference introduced by the current association selector, not acceptable equivalence just because both controls are native. It remains a defect in the current mapping.

No arbitrary sizing, offset, custom surface, private UIKit access, timer, gesture layer or interaction replay was added. F1's intermediate menu was **not implemented**. The [F2 amendment](ios-configured-button-alternative.md) instead proposes using the existing configured UIButton for ordinary and menu-bearing AppBar IconButtons from initial mount, changing the ordinary baseline. Its independent native probe demonstrates direct flat opening and matched controls; it still requires approval because it supersedes the accepted system-item policy.

The earlier [doubled-background correction](../ios-background-2026-11-04/README.md) is unchanged: configured glass appearances9…12 own their surface, set hidesSharedBackground and stay in singleton groups. Plain/shared content and semantic prominent bar surfaces retain their existing ownership. Avatar decoration remains application content.

## Matched visual and geometry evidence

![Current implementation, correction, and explicitly labelled F2 native probe](evidence/matched-ios.png)

Rows compare identical native-sized regular ellipsis, AppBar context and theme; pairs have the same Dart appearance/content. The independent UIKit reference imports no Natively code and uses public UIButton factories, UIBarButtonItem grouping and passive32pt avatar content. Its reference phases distinguish the current mixed representation from F2. The filled reference phase does not claim to establish the corrected foreground default; the accepted October26 prominence reference supplies that policy.

| Idle case | Menu icon | Ordinary icon | Menu / ordinary avatars |
| --- | --- | --- | --- |
| iOS27 default |44×34⅔pt|36×36pt|both56×44pt|
| iOS26.4 default |36×34⅔pt|36×36pt|both56×44pt|
| Explicit plain, both runtimes |47⅔×34⅔pt|47⅔×34⅔pt|both56×36pt|
| Contextual filled, both |47⅔×34⅔pt|36×36pt|both56×36pt|
| Explicit glass,27 /26.4 |44 /36×34⅔pt|same|both56×44pt|
| F2 independent configured-default probe,27 /26.4 |44 /36×34⅔pt|same|both56×44pt|

All measured pair centers are y84pt. Widths here are native accessibility frames, not forced production geometry. [Recorded frames](evidence/frames.txt) and [painted avatar bounds](evidence/painted-bounds.jsonl) are separate evidence. Across16 actual idle images (two runtimes × two themes × four appearances), each purple avatar disc is96×96px =32×32pt, top204px, center y84pt. The retained transparent image reservation and **actual imageView allocation** already preserve the disc. Subtracting nominal configuration insets or shrinking the disc would regress the earlier avatar correction. The different native outer size for a32pt avatar versus an ellipsis is not evidence of a distorted avatar.

Painted inspection confirms the remaining simple-icon surface difference, matching configured pairs, the corrected prominent glyph, and preservation of single glass surfaces. [Actual application opening/dismissal film](evidence/ios-actual-direct.mp4) and [avatar press sequence](evidence/ios-avatar-press.png) include native feedback, the directly opened application rows and post-dismissal restoration. A native press deformation/blur is present in the independent UIKit reference too; it is distinct from the removed persistent outer shared capsule. Settled property assertions alone are not visual acceptance.

[F2 independent native direct-opening film](evidence/f2-native-direct.mp4) and [open icon frame](evidence/f2-native-icon-open.png) show the materially different proposal: one activation of the existing configured control opens the application menu, without an intermediate menu. **Probe only, not implemented Natively support.** The film is18–29s of the retained independent recording, with the toolbar crop scaled for compact presentation.

![Android before/after matching existing native hosts](evidence/matched-android.png)

Android default icon frames were48×48dp both before and after: equal frames had concealed the different native representation. Afterward both are ActionMenuItemView; composed avatars remain56×56dp configured controls. [Full avatar menu](evidence/android-avatar-open.png), [view/input observations](evidence/android-input.txt) and [retained identities](evidence/android-avatar-identity.txt) supplement the idle crop. Earlier independent [Expressive/AppCompat native references](../../../app_bar_native_menu_compose_assessment_2026-11-03/README.md) remain menu appearance/motion evidence. A new independent Android trigger-fitting reference application was **not** run; this follow-up's fresh trigger comparison uses the actual ordinary toolbar item beside the associated one. Do not confuse the older independent menu reference with that missing trigger-reference check.

## Tests and actual input

| Fresh check | Result and scope |
| --- | --- |
| Widget regression | New Android whole-configuration equivalence test failed before the selector change;15 menu tests passed after. Icon/avatar × enabled/disabled × omitted/explicit padding. |
| Focused widget suites |195 passed: menu, icon AppBar, subtree, composition and button-state suites. Current callback/removal/retained identity tests preserved. |
| Native iOS |48 passed on **each** approved26.4 and27.0 simulator: menu, navigation, adaptive icons, background ownership and menu/appearance validation. Added prominent-image assertion failed four times before correction; style/state/tint clearing and existing grouping/identity assertions pass afterward. |
| Actual iOS generated app | One actual-input test on each runtime (121.640s on27 and121.412s on26.4) passed after the final native correction. Each checks both themes × default/plain/filled/glass; direct icon tap and avatar press opening, disabled row, outside dismissal, replacement callback once, clearing/restoring association, null-disabled whole triggers, RTL and leading placement. |
| Independent UIKit | One test each on26.4/27 passed; five reference configurations × both themes, icon/avatar native input and dismissal. F2 is explicitly a reference phase. |
| Android native regressions |3 passed,0 failures/errors: common hosted construction/single activation, ordinary item retention/removal, configured preparation/updates. Existing Counter test source/configuration was not edited for this follow-up. |
| Actual Android generated app | Existing5554/API36: four appearances, icon/avatar pairs, pointer opening, D-pad/Enter selection, Back dismissal, repeated opening, null-disabled trigger, RTL/leading. Two icon selections and two avatar selections each invoke generation0 then the current generation1 callback exactly once. Association clear/restore retains all9 configured control identities. |
| Build / analysis | Final uninstrumented generated simulator build32.0s; final Android paired build4.1s. Focused Dart analysis:0 errors/warnings, five existing informational lints. Dart formatting passed. No new dependency/build/API/ABI change in this follow-up. |

Fresh source snapshots (Dart formatting and XCTest indentation normalized after execution, with no semantic changes), compact pass/failure excerpts and input logs are in [sources](sources/) and [validation](evidence/validation.txt). Full raw logs, xcresults, original images, APKs and movies remain at `/tmp/natively-menu-geometry-20261104/`; hashes/provenance are in [manifest](evidence/manifest.json). The final production app contains no diagnostic host changes. The temporary earlier diagnostic copy only established that the requested foreground was already white.

Failures are preserved: the useful four-assertion native failure and Dart selector failure; earlier foreground-only assertions **passed despite the black painted icon** and are not mislabelled failing-before evidence. A wrong-directory build and nonexistent test-path command are fixture failures. Android's initial own-foreground guard rejected a launch before it settled; the guarded retry passed. Initial independent reference accessibility/UILabel-decoration fixtures were corrected in the disposable probe; they are not production defects. No existing semantic assertion was removed to make these tests pass.

## Ownership, inventory and compatibility

Existing abstractions inspected:
- `_ConfiguredButtonElement`, `_hostedBarStyle`, IconButton's existing host selector, immutable button configuration and native measurement.
- Android actual Toolbar item/View lookup and existing Compose presenter.
- UIKit configuration/state-color construction, retained bar items, NativelySubtreeSlot image allocation, hidesSharedBackground/group partition, MenuAnchor association and current selection validation.

Reason a new abstraction is necessary: **none**. Extend the existing selector and prominent-image policy. Production changes in this follow-up are confined to `text_button.dart`, `NativelyMeasurementHost.swift`, the menu widget test and the existing iOS background/retention test. The earlier background policy in NativelyIosHost remains intact. This report/curated fixtures and rejected-F1/F2 proposal records are task-owned documentation.

Ownership analysis:
- Dart owns: callback intent, enabled/checked state, content and explicit styling.
- Natively owns: resolving the same configuration/host for equivalent content, association, retained identity and current action validation.
- Native platform owns: actual fitting/allocation, drawing, press feedback, menu placement/motion/focus/accessibility/dismissal.

Platform requirement being satisfied: Android does not require a configured replacement to anchor its popup; semantic iOS prominent content needs its resolved glyph contrast to survive toolbar tint application.

Why existing ownership is insufficient: it is sufficient. The defects were bypassing existing owners or omitting an existing family from a correction. No synchronization mechanism was added. F2 would reuse the same configured owner from initial mount rather than switching identity on association.

Flutter API verified: reuse the complete [MenuAnchor/controller/row audit](../../api-compatibility-review-2026-11-04/menu-anchor-surface.md) and earlier complete IconButton audit; no public signature added or changed.

Flutter baseline:3.47.2 / Dart3.13.2, framework `d3b14c876900e553bc736ca19295fc09e3853e8e`.

Intentional deviations: native fitting/appearance/interaction and asynchronous lifecycle observations as already admitted by D1–D4. Ordinary null onPressed remains disabled. No `nativeMenu` on ordinary constructors/configuration. The remaining association-dependent iOS simple-icon appearance is **not** classified as an acceptable deviation.

## Reproduction and remaining gates

Use the existing approved devices only, exact destinations with `-parallel-testing-enabled NO`; no device cloning. Restore the task-owned [Dart fixture](sources/main.dart.txt) into a normal generated project, copy current host/SDK sources through existing generation, build using the pinned managed Flutter Zero runtime. Android uses `--dart-define=MATCH_PAIR_ONLY=true` so native IF_ROOM overflow does not hide half the comparison; iOS uses all four actions. The [SceneDelegate](sources/SceneDelegate.swift.txt) supplies per-window light/dark appearance without changing simulator settings. The [application XCTest](sources/ApplicationTests.swift.txt), [Android drivers](sources/android-input.rb) and [independent UIKit source/project](sources/ReferenceAppDelegate.swift.txt) preserve exact input/configuration. Native xcodebuild selections and package test commands are recorded in validation.txt.

**Not commit-ready.** F1 is closed, not pending. [F2](ios-configured-button-alternative.md) requires approval before changing the ordinary iOS baseline. It resolves the modern native conflict without extra activation; it does not solve direct flat imperative opening on16–17.3. The previously implemented wrapper on that range adds activation and does not satisfy the latest unconditional direct-opening requirement. No older runtime was available or created, and no essential action was silently discarded. A separate compatible runtime contract must be settled before admission; no automatic floor increase or hidden fallback.

The broader outstanding menu acceptance remains: old-runtime execution, full TalkBack/VoiceOver traversal/speech/focus restoration, wrapper/interruption cases where still relevant, all automatic-overflow transitions and production reload/restart input. Existing larger-text/narrow/search/overflow evidence is [reused with its original scope](../README.md), not newly accepted here. Fresh matched tests use default text scale; larger-text paired fitting, a full leading-slot matrix and a fresh independent Android trigger reference remain unverified. Release cost remains the earlier actual integration measurement (+770,420APK bytes); the831,146-byte assessment result remains **probe evidence**. No new performance claim is made from these fitting changes.

Branch stayed `phase/15-theme-adaptive-design`. Counter icon_button.dart and Xcode project hashes match the start-of-follow-up snapshots. No staging, commits, pushes, Python, new devices, physical-device operations or cross-chat messages.
