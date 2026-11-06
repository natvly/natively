# AppBar menu surface regression — 4 November 2026

## Finding and correction

The owner's `Screenshot 2026-11-04 at 19.44.58.png` shows a real visible difference,
but its three buttons do not request equivalent iOS appearances. Read-only
inspection of Counter found `IconButton.filledTonal` for the leading menu,
`filledTonal(ios: IOSBarItemStyle.standalone())` for camera, and
`filledTonal(ios: IOSBarItemStyle.prominent(fill: ...))` for plus. The first selects
the existing configured glass factory; the others request native toolbar surfaces.
The protected example was not edited. With matching implicit filled-tonal
configuration, ordinary and menu icons both paint the same shorter oval. This
factory difference is not evidence that attaching MenuAnchor changes that shape.

A separate, confirmed defect appeared in the **matched** comparison:
`filledTonal + IOSBarItemStyle.standalone/prominent` produced a wider menu
background than its equivalent ordinary control, in both leading and actions.
Before correction on iOS27, isolated menu paint measured **167×132 pixels**, beside
an ordinary **132×132** circle. Removing the leading association restored its
circle while the still-associated action remained wide.

The [previous contextual-fitting correction](../content-only-fitting-2026-11-04/README.md)
already separates toolbar content from standalone configured backgrounds. Its
predicate admitted implicit default/filled profiles, but missed menu-only
promotion of other profiles with an explicit *semantic bar style*. Dart also
marked that semantic request as an explicit native button factory solely because
the menu required UIButton hosting. The plain factory consequently supplied
standalone horizontal insets before UIKit fitted the toolbar surface.

Body-anchor support did **not** redirect these controls into the body path.
`_ConfiguredButtonElement.hosted` still selects AppBar configuration; native
`AppBarIconButton` preparation still calls `hostedButtonConfiguration`, while body
buttons call `buttonConfiguration`. Body and toolbar subtree allocation remain
separate. The regression exposed an uncovered contextual-fitting combination in
the earlier correction, rather than a new body-specific default or measurement
algorithm.

The correction extends those existing owners:

- Dart distinguishes an already-required configured host from a host required only
  by menu association. Only the latter omits the explicit-factory marker for a
  semantic bar request. **Ordinary controls retain their established mapping.**
- The existing native contextual-fitting predicate admits that semantic plain
  content across constructor profiles. The retained UIButton supplies native
  content fitting; the toolbar supplies its surface and placement.
- Explicit factories, geometry, borders and state palettes remain configured.
  Ineligible contextual content and pre-glass runtimes keep the existing plain
  factory's color/border semantics. Clearing restores eligible contextual fitting.
- Already-configured/avatar controls retain their previous factory semantics.
  Application-owned avatar clipping, images, badges and decoration are preserved.

No offsets, forced dimensions, background drawing, new menu styling mechanism,
ordinary-button promotion, private UIKit access, timer or replay mechanism is
introduced. The resolved prominent-image glyph contrast correction is unchanged.
Resolved glass factories still suppress the redundant toolbar background and
remain singleton groups; ordinary neighboring items keep their native grouping.

## Regression boundaries

The AppBar fixture contains equivalent ellipsis buttons in leading and actions,
with **no body MenuAnchor**. It switches the leading association and cycles default,
implicit filled-tonal, explicit glass/plain, semantic standalone/prominent/shared,
and filled styles. Matching content, toolbar context and appearance are supplied
to the independent UIKit fixture, which imports no Natively code. Native window
appearance, rather than only a Dart theme value, selects each light/dark run.

New Dart tests compare the ordinary/menu native inputs separately in leading and
actions across eight configurations; composed-avatar comparisons protect existing
configured factory/host/subtree semantics. Existing Android equivalence, ordinary
null-disabled, current callback and retained-content tests remain intact.

The strengthened native fitting test compares against an independent content-only
UIButton, exercises profiles1–4, explicit factory insertion/clearing, padding,
standalone exclusion, retained identity and preserved native menu contents. It
failed **28 assertions before correction**. The wire-level regression additionally
checks explicit background/state color semantics and clearing. Existing background
ownership/grouping, glyph contrast, native menu and body-parent tests also run.

Actual input asserts direct leading/action opening, disabled rows, selection exactly
once, outside dismissal, reopening, and association removal/readdition. Screenshot
pixel/edge analysis checks circular **painted backgrounds**, separately from
accessibility frames. Explicit configured/shared surfaces are compared visually;
they are not forced circular. These checks do not claim complete accessibility,
older-runtime, keyboard, body-menu or Phase15 acceptance.

## Fresh results and inspected visuals

| Check | Result and provenance |
| --- | --- |
| Dart focused regressions | **198 passed**: menu, IconButton AppBar, subtree and button-state suites. Includes Android configuration equivalence and null-disabled behavior. |
| iOS native regressions | **34 passed on each iOS26.4 and27.0**: fitting, menu, subtree, background/grouping and body-parent ownership. |
| Production generated application | Normal `natively build ios --simulator --debug` passed; copied SDK configuration/fitting source hashes match this checkout. |
| Application input | Complete eight-style, two-theme, leading-association on/off flow passed on both runtimes. No body MenuAnchor in this fixture. |
| Independent UIKit | Complete eight-style/two-theme flow passed on26.4; focused standalone/prominent flow passed on27.0. These are probes, not Natively support claims. |
| Strengthened pale-surface check | Fresh application + independent UIKit runs passed on26.4, measuring the light native rim rather than just glyphs. |
| Analysis and whitespace | Changed Dart production/test files and current application `lib/main.dart` analyze cleanly; scoped `git diff --check` passes. Whole generated-project analysis remains failed on unrelated stale scaffold entrypoints; see failure ledger. |

All results above are fresh for this correction. Earlier accepted background,
glyph-contrast, avatar-decoration and body/menu ownership evidence is reused with
its original provenance; this fixture does not repeat their entire acceptance.
Raw logs/result bundles remain in the external workspace identified in
[reproduce.md](reproduce.md); compact excerpts, sources and checksums are retained
here. Failed checks are retained and classified, not replaced with passing logs.

Measured background bounds, using original 3× screenshot pixels:

| Configuration | Leading menu / action menu / ordinary action |
| --- | --- |
| Before,27.0 dark, tonal + standalone/prominent bar | **167×132 /167×132 /132×132** |
| Corrected,26.4 dark/light, standalone/prominent bar | **132×132 /132×132 /132×132** |
| Corrected,27.0 dark, standalone/prominent bar | **132×132 /132×132 /132×132** |
| Corrected,27.0 light, standalone bar | **136×133 /136×133 /136×133** including faint native outline |
| Corrected,27.0 light, prominent bar | **136×136 /136×136 /136×136** |
| Implicit filledTonal,27.0 dark, before and after | **132×104 /132×104 /132×104**, deliberately unchanged |

The independent UIKit standalone/prominent bounds agree with each corrected row
on the same runtime/theme. Native outline/shadow paint differs between OS versions;
the measurement does not impose one platform-independent diameter. The retained
[48 measurement records](evidence/painted-bounds.jsonl) include method, source image,
threshold and painted-center offsets. The26.4 light standalone surface needs a
four-axis bright-rim edge measurement: a dark-pixel threshold alone sees the glyph.
Painted-center offsets agree across leading/menu action/ordinary action and the
independent native reference in every measured runtime/theme/style group. No
shadow/tap target is substituted for the surface. Retained [check excerpts](evidence/checks.txt),
[source/artifact checksums](evidence/manifest.json) and [reproduction sources](sources/ControlTests.swift.txt)
make the distinction between native input, native property assertions and pixel
evidence explicit.

Inspected matched before/after and independent references (leading menu, action
menu, ordinary action, left to right):

![Matched semantic toolbar backgrounds](evidence/matched-semantic-bar.png)

The screenshot's shorter oval is reproducible equally on ordinary and menu
controls when they request the same implicit factory. It remains native:

![Unchanged configured tonal geometry](evidence/configured-tonal.png)

Direct menu opening and dismissed state, with the same native reference:

![Native application menu and dismissal](evidence/direct-menu-dismissal.png)

These are crops of actual captured pixels, not generated illustrations or motion
evidence. Fresh input verifies direct opening, selection, outside dismissal and
reopening. This follow-up does not claim a new pressed-animation, accessibility,
RTL or larger-text acceptance matrix.

Verdict: the confirmed semantic-bar fitting defect is corrected and focused
acceptance passes. The original mixed-configuration screenshot is explained;
its implicit factory appearance was not changed to match differently styled
neighbors. Complete menu/Phase15 acceptance is **not** claimed.

## Ownership and scope

Existing abstractions inspected:

- `_ConfiguredButtonElement._hostedControl`, `_hostedBarStyle`, immutable
  `_ButtonConfiguration` and existing constructor/style resolution.
- `NativelyMeasurementHost.ButtonConfiguration.usesToolbarContentOnlyIcon`, native
  configuration, state palettes, intrinsic fitting and retained application.
- `NativelyIosHost` AppBar/body preparation, item projection, background suppression
  and singleton grouping; existing live subtree slots and menu association owner.
- Existing independent UIKit and actual application contextual-fitting evidence.

Reason a new abstraction is necessary: **none**. The owners are the existing widgets
configuration adapter and iOS native fitting host. No native presenter, transport,
capability, dependency, public API, ABI or architecture change is made.

Ownership analysis:

- Dart owns: application declarations/content, checked/enabled state, styling and
  callback intent.
- Natively owns: faithful contextual configuration, association/validation and
  compatible native/content identity.
- Native platform owns: fitting, painted surfaces, placement, pressed feedback,
  menu rendering/motion/focus/accessibility/dismissal and native lifecycle.

Platform requirement being satisfied: needing a real UIButton for direct menu
opening must not select standalone insets for equivalent contextual toolbar
content. Why existing ownership is insufficient: it is sufficient; the
configuration marker and contextual predicate omitted this combination.

Production inventory for this follow-up:

- `packages/natively_widgets/lib/src/text_button.dart`: preserve ordinary host
  selection and distinguish menu-only semantic bar promotion.
- `native/ios/Sources/NativelyIos/NativelyMeasurementHost.swift`: extend existing
  contextual fitting and preserve explicit-style fallback semantics.
- `packages/natively_widgets/test/app_bar_native_menu_test.dart`: AppBar icon/avatar
  configuration regressions, independent from body triggers.
- `native/ios/Tests/NativelyIosTests/ConfiguredButtonFittingTests.swift`: independent
  fitting, wire-style clearing and native identity/menu preservation regressions.

Flutter API verified: reuse the completed IconButton/MenuAnchor/MenuController and
row audits in the [API review](../../api-compatibility-review-2026-11-04/menu-anchor-surface.md).
No constructor/property classification changes.

Flutter baseline: **3.47.2 / Dart3.13.2**, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`.

Intentional deviations: accepted native appearance/fitting and asynchronous native
menu observations remain. Ordinary null callbacks remain disabled; no `nativeMenu`
button property is restored. The rejected intermediate edit menu is not used.

The original Counter/example, sample application, Xcode changes and unrelated
concurrent work were left untouched. Task-owned generated fixtures alone contain
the environmental window-style override. No device creation, physical-device
operation, cross-chat communication, staging, commits, pushes or Python.

Phase15 and the complete menu acceptance remain open. The older iOS16–17.3 direct
opening conflict, unavailable Android runtime, publication sibling-removal conflict
and broader body/accessibility/lifecycle/performance gates retain the scope and
provenance recorded in the [E1–E4 ledger](../../body-submenus-2026-11-04/implementation.md).
