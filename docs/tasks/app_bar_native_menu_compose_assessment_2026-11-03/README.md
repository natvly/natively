# Official Compose Expressive menu assessment

2026-11-03. **Assessment and proposed amendment only; no production approval.**
Branch: `phase/15-theme-adaptive-design`, inspected HEAD
`180ecfdb1b93c4b8e4f9482cf88cb81a053ea240`. Phase 15 remains open.

Recommendation: **adopt Google's official Compose Expressive menu for visible
Android AppBar menu triggers**, subject to explicit approval of the bounded
dependency/hosting amendment and the remaining acceptance gates below. Retain
AppCompat's native submenu for automatic overflow. The baseline proposal was an
alternative under review, not an approved Android design decision. UIKit's
proposed mapping remains unchanged.

This delivers the requested Expressive component rather than an approximation
through a View theme. It does introduce Compose and requires compile SDK 37;
those costs need an explicit decision. No technical finding requires replacing
the AppBar, trigger, avatar subtree, search host, runtime or Dart layout.

## Exact component, version and availability

The assessed artifact is `androidx.compose.material3:material3:1.5.0-beta02`,
released October 21, 2026. Stable remains 1.4.0 on the assessment date. The
Expressive menu was introduced in the 1.5 alpha series; its public APIs were
promoted during that series. **API promotion does not make the containing beta
artifact a stable release.** See [official release notes](https://developer.android.com/jetpack/androidx/releases/compose-material3).

| Public API in the exact published source | Purpose / status |
| --- | --- |
| `DropdownMenuPopup` | Expressive popup, native Compose animation and dismissal request. No experimental opt-in on this declaration in beta02. |
| `DropdownMenuGroup`, `MenuDefaults.groupShape` | Native grouped container, shape, color, elevation and padding defaults. No experimental opt-in on these declarations. |
| `DropdownMenuItem(onClick, text, shape, …)` | New expressive action overload; required `shape` distinguishes it from the ordinary overload. Uses native Button role. |
| `CheckableDropdownMenuItem(checked, onCheckedChange, text, shapes, …)` | Independent checked action; native Checkbox role and checked presentation. Callback proposes the opposite value; application need not accept it. |
| `SelectableDropdownMenuItem(selected, onClick, text, shapes, …)` | Radio-style selection; available but unnecessary for ADR-0047's independent checks. |
| `MenuDefaults.itemShape`, `rememberDropdownMenuPopupPositionProvider`, `DropdownMenuPopupPositionProvider`, `MenuAnchorPosition` | Official row shapes and placement/transform origin, including below/end anchoring. |
| `MaterialExpressiveTheme` | Expressive native theme/motion defaults. Does not convert ordinary `DropdownMenu` into the new implementation. |

The old `DropdownMenu` plus its ordinary item overload is a different path. A
generic Expressive theme, the design illustration, or an old experimental sample
annotation is not evidence that a particular overload implements the new menu.
The probe compiles the exact APIs above **without opt-in annotations**. Some
official samples retain opt-ins for other APIs in the same sample.

Exact source: [beta02 sample revision](https://android.googlesource.com/platform/frameworks/support/+/e4d933c98df7baa7ea2b83eea6e086915961e0ff/compose/material3/material3/samples/src/main/java/androidx/compose/material3/samples/MenuSamples.kt)
and [published source JAR](https://dl.google.com/dl/android/maven2/androidx/compose/material3/material3-android/1.5.0-beta02/material3-android-1.5.0-beta02-sources.jar)
(`Menu.kt`, `MenuDefaults.kt`, `MaterialTheme.kt`, `internal/MenuPosition.kt`,
`AndroidMenu.android.kt`). The published JAR, rather than a moving API reference,
is authoritative for this version assessment.

Published Android AAR manifest: **minSdk 24**. Material3 beta02 and resolved
Compose UI 1.12.0 AAR metadata both require **compileSdk 37, AGP ≥9.1.0**; no
core-library desugaring requirement is recorded. Source/API availability does
not establish execution on every API level.

Natively's pinned Flutter Zero declares minSdk 24, targetSdk 36, compileSdk 36 in
`/Users/binemmanuel/development/flutter_zero/packages/flutter_tools/gradle/src/main/kotlin/FlutterExtension.kt`.
The inspected Android template/application uses AGP 9.1.1, Gradle 9.3.1,
Kotlin 2.4.0 and JDK 17. The isolated probe successfully compiles with those
versions and an explicit **compileSdk 37 override**, retaining target 36/min 24.
This is build compatibility evidence, not a completed Flutter Zero integration
build. API 36 is the only executed runtime in this assessment.

## Comparison and native boundary

| Concern | Official Compose Expressive | Proposed AppCompat baseline |
| --- | --- | --- |
| Appearance | Official grouped rounded surface; checked row's native selected shape/color; expressive motion. | Native popup list/check indicator under MDC 1.14's Expressive-compatible View theme; not the newer Expressive menu design. |
| Size/placement | Compose measures only popup internals. Public position provider fits native window bounds and computes transform origin. View rectangle adapter needed. | Direct View anchor; AppCompat measures and positions its popup. |
| Selection | Checkable API supplies semantic state and selected styling. Visible check glyph uses the documented content slot; selection closes through one host callback. | `MenuItem.isCheckable/isChecked`; close-on-command selection. |
| Dismissal/input | Focusable native Compose popup handles Back/Escape/outside; host accepts dismissal request. Compose owns focus and animation. | Native PopupMenu owns those interactions, including dismissal. |
| View/avatar integration | Passive `ComposeView` attached to existing native chrome; actual retained button remains the click/focus/AX owner. No trigger overlay. | Existing button's native click opens PopupMenu directly. |
| Automatic overflow | No public anchor to Toolbar's hidden overflow row. Keep existing native SubMenu projection; intentional visual difference. | Native SubMenu is the same stack as ordinary overflow. |
| Dependency/build cost | New Material3/Compose runtime, compiler plugin and SDK 37 compile requirement. | Existing MDC/AppCompat dependencies; no Compose. |
| Verified execution | Independent debug probe on existing `emulator-5554`, API 36. Older min 24 is artifact-supported, not executed here. | Same device and matched probe harness. Older runtime execution remains an admission gate. |
| Natively integration | Proposed only; no production application input, State-retention, search or transport acceptance yet. | Proposed only; earlier approval prompt did not settle the decision. |

The baseline follows [pinned MDC 1.14.0 menu documentation](https://github.com/material-components/material-components-android/blob/1.14.0/docs/components/Menu.md),
which maps View dropdown/overflow presentation to the native menu APIs. Its
Expressive-compatible theme is not the new Compose component.

Existing abstractions inspected:

- `NativelyAppBar` native assembly/brightness/theme owner, Toolbar popup theme,
  retained leading/action controls and composed subtree slots.
- `NativelyAndroidHost.PlatformNode.NativeItem`, current registry/event dispatch,
  guarded overflow actions, deletion/reset, native glyph/image resource factory.
- `NativelyRouteFragment.onDestroyView`, existing View-tree lifecycle/saved-state
  owners and FragmentActivity-based Android embedding.
- Existing configured-button Element, callback/route activity gate, resolved
  resource descriptors, native property/event transport and accepted ADR-0045.
- `NativelyTextStyleResolver.bundledGlyph` and the existing AppBar icon projection:
  native glyphs are already resolved to BitmapDrawable; public BitmapPainter can
  adapt that bitmap for Icon. No Accompanist dependency or second glyph catalogue.

Reason a new abstraction is necessary: the existing owners should be extended;
only a private Compose menu composition and public View-bounds-to-position-provider
adapter are new. AppCompat cannot produce the official new component. There is
no need for a second menu data model, presentation service or navigation owner.

Ownership analysis:

- Dart owns: requested rows, checked values, latest callbacks and compatible
  application State, as already proposed in ADR-0047.
- Natively owns: validation/descriptor projection, current membership guards,
  actual View rectangle, a single popup's open/dismiss request, theme environment
  and cleanup through the existing AppBar/button/route owners.
- Native platform owns: popup measurement/drawing, placement/edge avoidance,
  insets/window integration, highlight/check treatment, focus/accessibility,
  keyboard handling, dismissal mechanics and animation.

Platform requirement being satisfied: Compose's popup expects a Compose anchor
rectangle, while Natively already owns a real View button. Public interop and a
position provider permit supplying that rectangle without replacing the control.
Why existing ownership is insufficient: the AppCompat presenter cannot instantiate
Compose content; the existing AppBar owner can host that content without creating
another lifecycle owner.

Use one lazily attached, passive ComposeView per retained AppBar, not one per row.
Read the actual button's `getLocationInWindow` and dimensions; delegate the whole
placement calculation and transform origin to Google's provider. Observe native
anchor movement only while open. Never calculate offsets/edge rules in Dart.
Compose's popup uses the existing window token and visible window frame; native
clipping/inset behavior remains enabled. Do not subtract system bars a second time.

Reuse the existing View-tree LifecycleOwner/SavedStateRegistryOwner, with
`DisposeOnViewTreeLifecycleDestroyed`; also explicitly dismiss/dispose on AppBar
removal/reset and clear native anchor/listener references. Route-view detachment
must close an open popup; reattachment may recreate only the passive composition.
No fabricated lifecycle owner, new navigation coordinator or Dart presentation loop.
See [official Compose-in-Views lifecycle guidance](https://developer.android.com/develop/ui/compose/migrate/interoperability-apis/compose-in-views).

## Feature mapping, defaults and limitations

Read and applied [Apple's menus HIG](https://developer.apple.com/design/human-interface-guidelines/menus)
and [Material's overview](https://m3.material.io/components/menus/overview) and
[accessibility guidance](https://m3.material.io/components/menus/accessibility).
Material explicitly marks Expressive Compose menus available and Expressive View
menus unavailable. Design guidance informs selection of the component; it does
not prove every suggested keyboard/assistive behavior is implemented.

Apple's guidance informs meaningful command labels, purposeful standard symbols
and consistent icon treatment within a group; application authors supply that
content. The preserved UIKit mapping uses UIAction title/image/disabled attributes
and state inside UIMenu, presented by
[UIButton.menu](https://developer.apple.com/documentation/uikit/uibutton/menu)
with primary-action presentation or
[UIBarButtonItem.menu](https://developer.apple.com/documentation/uikit/uibarbuttonitem/menu).
UIKit retains its native arrangement and checkmark treatment;
its public preferred-element-size preference does not promise exact dimensions.
No new UIKit implementation or visual acceptance is claimed by this Android probe.
Material's recommended visible selection indicator maps to the public checkmark
content slot below; its typography, spacing, motion and accessibility recommendations
are evaluated against the actual official component, not recreated when absent.

| Requirement / design recommendation | Concrete mapping and limit |
| --- | --- |
| Labels and decorative icons | Official Text/Icon slots, existing Natively glyph resources; native metrics via MenuDefaults. No custom menu row renderer. Probe uses identical framework drawable identities in both variants; they are test resources, not a new product icon catalogue. |
| Disabled/current state | `enabled`, checkable `checked`; labels always required. All-disabled menus may open. No automatic application-state toggle or radio grouping. |
| Visible selection indicator | Official checkable API owns native shape/color and semantics. It does not automatically insert a check glyph when its optional icon slots are empty. Add a decorative native check Icon through `trailingContent`, preserving the application's leading icon. No nested interactive checkbox. |
| Explicit tint | Set only the row's native Icon tint when requested. Omitted/cleared uses LocalContentColor/default native disabled treatment and a fresh untinted glyph resource. Do not tint row text/background. Explicit tint may affect disabled appearance; do not promise a custom disabled alpha. |
| Theme changes | Use MaterialExpressiveTheme and its native defaults. Its default is expressive light; explicitly choose native `darkColorScheme()` for dark. It does not inherit MDC's View palette automatically. Existing brightness environment selects native schemes; custom theme color translation/dynamic-color policy is outside this slice. |
| Updates while open | An opening snapshot may remain, including labels/checks/tint/theme. Next opening uses current descriptor/environment. Re-resolve current owner/id/membership/enabled state before dispatch; callback lookup remains current. Do not continuously replay Dart state into the active menu. |
| Activation | Existing native button click only, including avatar content and explicit leading control. Compose popup's onDismissRequest and row callback set expanded false once. No gesture layer, public controller, second primary action or programmatic Dart open loop. |
| Long content | New Popup/Group is not automatically a scrolling list. Use official foundation verticalScroll/rememberScrollState around the group content so native popup constraints can scroll long menus. This is native component composition, not Dart row layout. Long-list execution remains an acceptance gate. |
| RTL / large text | Native layout direction, typography, MenuDefaults spacing and provider alignment. Existing resource direction resolution remains authoritative. No fixed menu width or identical OS geometry promise. |
| Keyboard / D-pad | Native focus traversal and activation. Material recommends initial first-item focus, letter navigation and discoverable disabled rows; not all are guaranteed by these APIs. Do not add a custom focus/typeahead engine to force the design guide. Validate reference behavior, including disabled rows and focus restoration. |
| TalkBack | Native semantics remain intact; decorative Icons have null descriptions. Independent API 36 hierarchy observed checkable=true/checked=true for the checked row. Ordinary action also exposed checkable=true/checked=false despite source Button role; do not rewrite that tree based only on a design expectation. Spoken output and traversal remain an explicit acceptance gate. |
| Rich leading controls | Native popup can anchor the existing native whole button containing passive avatar content. No arbitrary menu-row widgets or interactive leading descendants are admitted. |
| Overflow / submenus | New APIs can compose cascading popups (official sample), but do not replace Toolbar overflow internally. Same descriptor/current guards feed native AppCompat SubMenu when a trigger overflows. All actions survive. Appearance/motion can differ between visible trigger and overflow; no cross-stack submenu emulation. |
| Older runtime | Compose artifact supports API 24+, matching Natively's Android floor. No API 36-only action loss or runtime throw is proposed. API <24 is outside the pinned runtime. Library/build absence is a build/capability issue, not permission to silently discard actions. Existing host capability negotiation still fails a requested unsupported contract clearly before publication. |
| iOS-only size | Existing proposed iosPreferredElementSize stays an intentional Android no-op; menu actions work. UIKit menu/button presentation and fallback behavior are unchanged. |

Unsupported/not admitted here: arbitrary row content, application submenus,
multi-select menus that stay open, mixed state, shortcut registration, visual
parity, custom focus order/typeahead or a Compose replacement of automatic
overflow. Deferred native paths must be separately approved; none are silently
approximated through extra Dart properties.

## Dependency and practical cost

The isolated project uses AGP 9.1.1's built-in Kotlin support, adding only
`org.jetbrains.kotlin.plugin.compose` version 2.4.0 (matching Kotlin) and
`buildFeatures.compose=true`. Do not apply the old kotlin-android plugin on the
AGP 9 module. Dependencies resolve Material3 beta02 with Compose runtime/UI/
foundation/animation 1.12.0, plus normal AndroidX transitive libraries. Existing
Activity 1.10.1 and Fragment 1.9.1 are retained. Lifecycle resolves 2.10.0 and Kotlin
stdlib 2.4.0. ComposeView does not require a direct activity-compose declaration,
but Material3 brings activity-compose transitively, resolving to 1.10.1 in this
graph. Compose Navigation is absent. See [compiler setup](https://developer.android.com/develop/ui/compose/setup-compose-dependencies-and-compiler),
[AGP 9.1 requirements](https://developer.android.com/build/releases/agp-9-1-0-release-notes)
and [built-in Kotlin migration](https://developer.android.com/build/migrate-to-built-in-kotlin).

Matched unsigned release APKs use the same min/target SDK, code/resource shrinking,
R8 optimization, common activity/View harness and MDC dependencies. Neither
changes application signing. The baseline's Compose runtime is compile-only
(compiler initialization) and is absent from its packaged runtime. Exact sizes,
hashes and resolved dependencies are in the evidence record. The observed increase
is approximately **0.79 MiB compressed APK**. It is a two-probe comparison, not an
AAB download-size or real Natively application delta.

Startup/memory impact is **not measured** here. Expect additional class/runtime
initialization on first Compose menu and retained composition allocations while
hosted; magnitude is unknown. A lazy host keeps that work out of applications
that never use menus, but does not eliminate packaged bytes. Do not extrapolate
debug launch time, one emulator's PSS or a generic Compose benchmark into a
production budget. A matched release cold/first-open measurement in a task-owned
generated Natively app belongs to implementation acceptance if this is approved.

The dependency stays in the Android host source/build boundary. The existing
CreateCommand currently copies `examples/counter/android`; changing that template
would violate this task's protected-file boundary. The bounded proposed path is
to extend CreateCommand's existing generated-destination build-file transforms
to add the approved plugin/dependencies/compile-SDK override, with CLI generation
tests. This preserves the Counter source. Existing applications need the same
documented Android build settings. This build integration is proposed, not tested
in a generated Natively app. No Dart framework/layout dependency, new renderer,
ABI shape or iOS/Xcode change is required by the Compose mapping itself.

There is a separate protected-consumer blocker: Counter's app Gradle source set
compiles the shared Android host Kotlin directly. A production host importing
Compose would therefore need the same dependency/compiler/compile-SDK settings
in Counter's Android build. Generated-destination transforms alone do not solve
that. Under the current instruction to preserve Counter, production implementation
must wait for an explicit decision authorizing those narrowly bounded Android
build-settings edits, or a separately reviewed build integration that preserves
the consumer. Do not break Counter, add reflection to evade the dependency, or
silently extract a new Android package. This assessment edits none of those files.

## Evidence, approval and readiness

All screenshots, motion and input records here are **independent native probes,
not implemented Natively support**. The common probe creates native Material
buttons and a text avatar; it imports no Natively production implementation.
See [reproduction instructions](probe/README.md), [evidence record](evidence/assessment.json)
and [bounded ADR amendment](proposed-adr-amendment.md).

Inspected native [side-by-side comparison](evidence/comparison.png): matching
light/avatar and dark/icon cases show the native AppCompat list versus Google's
rounded Expressive group/selected row. Native icon/avatar opening and dismissal
are retained in [AppCompat motion](evidence/baseline-motion.mp4) and
[Compose motion](evidence/expressive-motion.mp4), with sampled
[AppCompat frames](evidence/baseline-motion-frames.png) and
[Compose frames](evidence/expressive-motion-frames.png). These are screen recordings,
not frame-time/performance measurements. RTL at 2× text, tint snapshot/clearing
and disposed-owner frames were also inspected. No identical platform dimensions
or colors are inferred from these references.

The [run ledger](evidence/runs.md) separates the completed initial input run from
the corrected-theme capture run. The latter stopped when
`dev.natively.centertitleacceptance/.MainActivity` took the foreground; no further
device input followed. One failed Compose light/icon opening frame is excluded.
The comparison uses valid light/avatar frames instead. Standalone unchecked-state
reopening and outside-tap cases added to the reproduction script were not executed
before that interruption. Snapshot/current-action assertions from the completed
run remain independent feasibility evidence, not production acceptance.
The replacement probe reads a current handler-generation field; actual Dart
callback replacement and continuous-membership token handling remain untested.

Existing UiAutomation service registration prevented an independent dump session.
It was not killed/reset. After the owner's instruction, no further access was made
to its endpoint; subsequent input uses bounds logged by the probe's own native
View tree, guarded by foreground package checks. Emulator continuation was
explicitly authorized in this chat. No new device, clone or physical device.

Pending production gates: real Natively input/transport, retained State/native
identity, search/overflow/progress coexistence, long menus, narrow AppBars,
TalkBack speech/traversal and focus return, API 24-era execution on an approved
device, lifecycle teardown/reset and release startup/memory. Probe snapshot guards
are evidence of feasibility, not proof of framework dispatch correctness.

Flutter API verified: reuse the complete [ADR-0047 API audit](../app_bar_native_menu_2026-11-03/api-audit.md)
and its concrete [icon/avatar examples](../app_bar_native_menu_2026-11-03/proposed-api.md).
Flutter baseline: 3.47.2 / Dart 3.13.2. Intentional deviations: native menu
presentation, snapshot behavior and Natively-specific nativeMenu data API remain
as proposed; this assessment changes only Android mapping/dependencies and adds
no public Dart parameter. The prior baseline mapping sentence in that audit is
superseded only in this **proposed** alternative, not silently edited/accepted.

Verdict: assessment/amendment ready for owner review after evidence inspection;
production implementation remains unapproved and not commit-ready. Shared ADR,
roadmap, Counter/sample/Xcode and concurrent source files are untouched by this
assessment. No staging, commits or pushes.
