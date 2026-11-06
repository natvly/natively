# Button variants — 6 November 2026

This continuation checks the existing admitted styling surface, not a new button
API. Two confirmed defects are corrected through existing owners. Destructive
menu actions are now separately approved and implemented: [DSTR1–DSTR3](../destructive-action-2026-11-06/proposed-amendment.md)
are documented in their own implementation report. C1, S1–S3, T1/R2 and the
accepted menu availability boundary remain unchanged. N1 is pending and
unimplemented; Phase 15 stays open.

## Defects and corrections

1. `IconButton._localStyle` merged the component theme before giving a local
   `foregroundColor` its icon fallback. A theme icon color therefore overrode a
   local foreground on every constructor. Pinned Flutter promotes the local
   foreground into local iconColor **before** the theme merge. The existing Dart
   owner now does that; explicit icon color, explicit Icon.color and existing iOS
   overrides retain their precedence. Twenty-four semantic cases fail before
   the change. No constructor, transport or native mapping changes.
2. The actual UIKit application then exposed a second defect: body glass buttons
   received `baseForegroundColor`, but UIKit could still draw their template
   symbol black. The independent public UIKit reference with the same glass
   factory and an explicitly tinted original image draws the requested color.
   `NativelyMeasurementHost.iconConfiguration` now applies its existing
   explicit-image color path to family2 body icons as well as prominent AppBar
   icons. The existing native state-color handler also rebuilds that image for
   explicit iOS palettes. Omitted colors retain template images/native adaptive
   defaults; clearing returns to them on the same UIButton. Twelve assertions in
   the new native regression fail before, then pass afterward. No surface,
   factory, fitting, background, native feedback or menu association is replaced.

The second defect was found by inspecting actual pixels after otherwise passing
input tests. The intermediate green-to-red AppBar captures are valid evidence for
the Dart correction, but their black body symbols are explicitly superseded by
the final application run. Property/input assertions alone were insufficient.

## Coverage matrix

F = fresh this continuation; R = reused unchanged evidence with provenance;
G = remaining gap. The bounded matrix varies distinct native paths rather than
repeating every possible property combination on every device.

| Existing surface/path | Public/state/clearing checks | Native rendering/input | Classification |
| --- | --- | --- | --- |
| TextButton | R: complete constructor/styleFrom/ButtonStyle audit, rendered oracle, child Text and textStyle precedence, local/theme/native/iOS precedence, retained clearing/current callback tests | R: independent UIKit/MDC and actual application light/dark/larger/RTL, title/glyph bounds, disabled input. F: shared UIKit fitting/tint suite rerun after new image correction | Existing admitted content styling verified; no new TextButton behavior patch |
| TextButton.icon | Same R evidence includes independent explicit Icon.color and title/image separation, font weight/style and child text overrides | R: larger-text clipping correction, native tint clearing, iOS26.4/27 and Android state comparisons; F shared native regressions | Same |
| IconButton | F: local foreground/theme icon precedence; ordinary/MenuAnchor descriptor equality; pressed/focused/selected/disabled, explicit icon/iOS, replacement, removal and clearing | F: body/leading/actions actual application input, light/dark/larger/RTL; independent body UIKit/MDC controls and explicit painted bounds. R: matched AppBar contextual surface evidence | Both confirmed color corrections apply |
| IconButton.filled | F: same distinct constructor in every semantic/input/reference run | F: UIKit prominent-glass body and native AppBar; MDC filled body; explicit color/padding/border and clearing | Verified within declared native mappings |
| IconButton.filledTonal | F: same; R: T1 approved contextual AppBar fitting | F: body and AppBar state/input; R: independent T1 ordinary/menu AppBar surface bounds and identity | T1 not replaced by standalone body fitting |
| IconButton.outlined | F: same, including explicit side/iconSize/padding | F: body native outline/reference; leading/actions preserve existing fitting and grouping | Native platform profiles need not share Flutter-painted visuals |
| Live avatar/composed content | F: both ordinary/menu body controls update live descendant text under ClipOval, RTL and native input; R: State/native identity, badges, retained subtree and AppBar icon/avatar replacement | F: four button profiles, light/dark/larger/disabled; R: AppBar matched fitting/background and accepted live-avatar input evidence | Descendant decoration/text styling only; **no whole-subtree ButtonStyle typography/foreground admission**; not rasterized |
| MenuItemButton | R: approved complete S1 audit, six Android projections, UIKit image tint; foreground/icon state maps, explicit child icon, enabling/disabling, clearing, callback replacement/removal | R: actual app/native reference light/dark root/submenu and icon/live-avatar triggers; disabled item no callback. F: focused Dart menu suite included | Native titles stay native on UIKit; no arbitrary label tint promise |
| Natively Button | F: enabled input once and disabled input zero in each application run; R: generic restoration/tint and original smoke checks | F: native shared-host regression rerun; no invented Flutter ButtonStyle property | Native-specific control, not a Flutter ButtonStyleButton |
| CheckboxMenuButton / SubmenuButton | F: complete baseline audit reused/rechecked | R: existing native checked/recursive branch/input tests | No style API currently admitted; absence is recorded, not treated as dropped styling or silently implemented |

The fresh IconButton semantic matrix has 96 tests: 24 local foreground/theme icon
checks, 24 ordinary/menu configuration comparisons, and 48 retained state/style
updates (two platforms × four profiles × three slots, ordinary/menu). Native-owned
AppBar frames are intentionally not asserted to be Dart frames. Public semantics
and native painted geometry are separate evidence.

## Exact styling boundary

See the [complete API recheck](api-audit.md), the [parent precedence table](../README.md#precedence-and-clearing)
and [MenuItemButton state-color contract](../menu-state-colors/README.md). Local
foreground now supplies IconButton's icon fallback before the component theme;
explicit image/child/iOS inputs retain their established priority. Native APIs
still own state feedback, typography defaults, shape, motion and accessibility.
Clearing recomputes applicable sources; it does not replay saved defaults.

An explicit native iOS state palette remains authoritative during native states.
Shared WidgetState properties resolve in the existing Dart owner and current
state transport; this patch adds no state observer or synchronization machinery.
Menu rows resolve only enabled/disabled snapshots, not transient native pressed,
hovered or focused styling. Open menus may retain a snapshot while Dart validates
current membership/enabled/callback authority at selection. Android overflow
remains AppCompat and may differ from visible-trigger Expressive menus.

Flutter API verified: TextButton/.icon, all four IconButton constructors,
ButtonStyle/component themes, MenuItemButton, CheckboxMenuButton and SubmenuButton.
Flutter baseline: **3.47.2 / Dart3.13.2**, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`.
Intentional deviations: native drawing/fitting/feedback and the bounded styling
projections above; Natively-specific iOS precedence and composition grammar.
No full Flutter theme compatibility claim: `ThemeData.iconButtonTheme` remains a
pre-existing unresolved admission decision, explicitly recorded by API_FIDELITY.
Nearest `IconButtonTheme` is implemented/tested. This continuation does not approve
or hide that historical gap.

## Ownership and inventory

Existing abstractions inspected:
- IconButton `_localStyle` / component theme merge and configured-button projection.
- TextButton `_ButtonConfiguration.resolve`, state properties and native metric inputs.
- UIKit `iconConfiguration`, `installStateColors`, retained `applyConfiguredButton`.
- Existing AppBar subtree/content-only fitting, background suppression and grouping.
- Android configured MaterialButton factory/application and native menu row presenter.
- Menu declarations/descriptor/current callback validation and live subtree host.

Reason a new abstraction is necessary: none. Only existing owners are corrected;
task-only fixture widget classes keep test composition separate from production.

Ownership analysis:
- Dart owns application style inputs, state resolution, composition and callbacks.
- Natively owns source precedence/projection, validation, fitting requests and
  retained association/identity.
- Native platform owns drawing, native defaults, transient feedback, menu
  presentation/selection/accessibility and native measurement of leaf content.
Platform requirement being satisfied: explicit admitted image colors must survive
public UIButton configuration while omitted colors stay adaptive.
Why existing ownership is insufficient: it is sufficient; the existing color
path omitted the body-icon branch. No new lifecycle or interaction owner.

Task-owned production hunks: `_localStyle` and its adjacent API comment in
`packages/natively_widgets/lib/src/icon_button.dart`; the family2 color condition
and corresponding existing state-color branch in
`native/ios/Sources/NativelyIos/NativelyMeasurementHost.swift`.
New regression: `testIconExplicitImageColorSurvivesGlassAndClearsOnRetainedControl`
in `ConfiguredButtonFittingTests.swift`; new `button_styling_variants_test.dart`;
four pinned oracle cases in `../oracle/test/icon_variants_test.dart`; this report,
fixtures, compact evidence and manifests. Whole-file diffs include other approved
or concurrent changes and are **not** this task's inventory.

No Android production, dependency, capability, ABI, ordinary-button mapping or
menu presenter change. Counter/sample/Xcode/signing/concurrent edits are excluded.
No staging, commits, pushes, new devices, phone operations or cross-chat messages.

## Results, provenance and limitations

Final fresh results and retained visual/bounds details are recorded in
[checks](checks/) and [visual evidence](evidence/README.md); exact commands are in
[reproduction](reproduce.md). The isolated validation root is
`/Users/binemmanuel/.codex/tmp/natively-button-variants-20261106`.

Reused evidence:
- [Parent ordinary typography/tint/larger-text correction](../README.md), with its
  own source and artifact manifests: TextButton native rendering and iOS27 inputs.
- [MenuItemButton state colors](../menu-state-colors/README.md), 37-asset manifest:
  actual enabled/disabled label/image behavior and UIKit's native title limitation.
- [Accepted T1/R2](../../app_bar_native_menu_2026-11-03/implementation/rapid-tonal-2026-11-04/README.md):
  equivalent native AppBar backgrounds (26.4:132×132; 27 dark:132×132, light native
  halo136×133), single-background grouping and motion; live avatar retention.
- Existing five eligible cross-page sequences and menu lifecycle acceptance are
  reused unchanged, **not repeated** and not evidence for a new styling claim.

The occupied iOS27 Counter session was left untouched. This continuation's new
body-icon fix is executed on26.4; prior unchanged iOS27 text/button/AppBar evidence
is reused, **not** labelled fresh verification of the new family2 image branch.
No new older-runtime or physical-device execution. UIKit hardware-keyboard menu
checks and any still-unverified accessibility/runtime cases retain their recorded
status; completed XS VoiceOver observations are not generalized to these new
styling variants. No claim of full Phase15/menu acceptance or whole dirty-checkout
commit readiness.

Historical failed and superseded evidence remains labelled. Fixture mistakes
(JNI package prefix, driver labels, independent reference insets/pixel rounding,
wrong working directory/target) are separate from the two production defects.
The initial independent Android explicit-padding reference retained resource
vertical insets; it was not equivalent to the admitted explicit-padding mapping.
Only the disposable reference was corrected, using public inset setters and the
same declared logical padding/pixel rounding. Its old mode3 captures remain
excluded from matching-geometry claims. No production dimensions were changed.

## Consolidated fresh result

375 focused Dart cases (subsequent destructive suite extends this unchanged set),
23 FFI checks, seven pinned Flutter oracle cases,34 UIKit fitting/subtree tests,
eight Android native tests and both generated application builds passed. Final
application runs: three themes/configurations per platform,34 current callbacks
and32 disabled inputs per run; four iOS application tests and two independent
UIKit reference tests passed. Android independent MDC references cover all four
profiles plus corrected explicit-padding comparisons. Logs/result summaries are
retained. Dart analysis and selected formatting checks pass. These counts belong
to this variant snapshot; the destructive report records its later expanded set.

Verdict: the two bounded ordinary styling corrections are implemented and verified
within this recorded native scope. Full Phase15/menu acceptance and an isolated
whole-checkout commit are not claimed. New-body-branch iOS27 execution remains
unverified because that target's Counter session was occupied.
