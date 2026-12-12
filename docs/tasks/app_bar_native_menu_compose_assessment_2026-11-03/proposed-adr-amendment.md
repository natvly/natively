# Proposed ADR-0047 amendment — official Android Expressive menus

**Proposed only. No implementation authorization.** 2026-11-03.
This is an exact bounded replacement/addition proposal for review, kept separate
from the shared ADR to preserve concurrent work. It does not approve the original
ADR-0047 public/wire contract or alter its UIKit mapping.

## Replacement decision text

Replace ADR-0047's Android visible-trigger AppCompat mapping and its statement
that this slice adds no dependency with:

> Visible Android AppBar application-menu triggers use Google's official Compose
> Material3 Expressive menu component from
> `androidx.compose.material3:material3:1.5.0-beta02`, with its resolved Compose
> 1.12.0 libraries. This is an explicit Android-host-only dependency exception to
> ADR-0045's existing MDC/AppCompat-only implementation, bounded to native menu
> presentation. The artifact is beta; the selected menu declarations need no
> experimental opt-in in that version. Pin the artifact and compiler plugin;
> upgrades require the normal compatibility checks, not an implicit latest version.
>
> Use `DropdownMenuPopup`, `DropdownMenuGroup`, the expressive `DropdownMenuItem`
> overload, and `CheckableDropdownMenuItem`, with Google's MenuDefaults shape,
> color, typography, geometry and native expressive motion. Checked commands use
> the public trailing-content slot for a decorative checkmark. No custom row
> drawing, native focus/dismissal replacement or Dart popup renderer is permitted.
>
> Android automatic overflow remains the existing Toolbar/AppCompat native menu
> and native SubMenu. The same application-menu descriptor and guarded callbacks
> project all essential actions into that native submenu. A visible Expressive
> popup and an overflow submenu can have different appearance/motion. No hidden
> Toolbar presenter API, overflow-row reflection or cross-stack submenu bridge.

Add the following bounded native-host contract:

> The existing retained NativelyAppBar owns at most one active application popup
> and one lazily attached passive ComposeView. The actual retained native button,
> including a button hosting avatar content, remains its trigger. The existing
> native click listener opens the menu; no overlay gesture or Compose replacement
> button is added. No AppBar, search/results host, Dart content root or structural
> layout algorithm is replaced.
>
> A private public-API adapter supplies that View's current window rectangle to
> `MenuDefaults.rememberDropdownMenuPopupPositionProvider`. Google's provider owns
> placement, RTL alignment, edge fitting and transform origin. Compose's native
> popup/window owns clipping, insets, focus, keyboard/accessibility, Back/outside
> dismissal and animation. While open, native anchor movement can update its
> rectangle; there is no Dart presentation/position replay loop.
>
> Only popup internals use native Compose measurement/layout. The prohibition on
> Compose determining Natively structural layout remains intact. The passive
> ComposeView contributes no Natively geometry or intrinsic measurement and is
> not a public native node/view type. Use official foundation scrolling within
> native menu constraints for long menus; no Dart row heights or menu width.
>
> Reuse existing View-tree lifecycle and saved-state owners, with
> DisposeOnViewTreeLifecycleDestroyed and explicit owner cleanup. Button/AppBar
> removal, search concealment, route-view detachment and host reset invalidate
> actions immediately and request native dismissal. AppBar removal/reset disposes
> the composition and native listeners/references. Reattachment may recreate the
> passive composition while retaining compatible Dart State and native buttons.
> Do not manufacture a LifecycleOwner, navigation owner or presentation state
> machine. A new requirement beyond this boundary returns for approval.

Add compatibility/defaults text:

> The selected Android artifact supports API 24+, matching the pinned runtime's
> minSdk. It requires compileSdk 37 and AGP at least 9.1.0; retain targetSdk 36 and
> minSdk 24. Use the Kotlin Compose compiler plugin matching Kotlin 2.4.0 with the
> current AGP 9 built-in Kotlin path. Generated Android builds must receive these
> declarations through CreateCommand's existing generated-destination build-file
> transforms and their tests. The current source template is the protected Counter
> Android app; do not edit it. Existing apps receive documented equivalent build
> configuration. No template extraction or whole-application Compose migration
> is authorized. No Dart package or
> runtime foundation change, iOS dependency or application-signing change.
>
> Counter directly compiles the shared Android host source set. Its protected
> Android Gradle configuration would also need the approved compiler/dependency
> and compile-SDK declarations before shared Compose imports can land. Generated
> app transforms do not solve that consumer. With Counter protected, production
> work remains blocked pending the separate build-consumer decision below;
> do not silently edit Counter or introduce reflection/package extraction.
>
> MaterialExpressiveTheme receives the current native brightness, choosing
> expressiveLightColorScheme or darkColorScheme. The remaining native defaults
> are omitted. No custom MDC-to-Compose palette, dynamic-color policy, dimensions
> or focus/motion policy is introduced. ButtonStyle continues to affect only the
> trigger. An explicit row iconColor maps to native Icon tint; omission/clearing
> restores LocalContentColor/native disabled treatment with an untinted resource.
>
> Opening may snapshot content/theme/check/tint decoration until dismissal.
> Reopening uses current configuration. Existing ADR-0047 current owner,
> continuous-membership token, enabled-state, callback and route-activity guards
> remain required; do not capture stale application callbacks. Checked selection
> notifies the current callback once and closes; application State owns any toggle.
>
> Native behavior is the compatibility promise. Material guidance on initial
> focus, disabled-item discovery and typeahead is not an invented implementation
> guarantee. Preserve the official component's semantics and test its actual
> behavior. No custom traversal/typeahead loop is admitted to force the guide.
> iosPreferredElementSize stays an intentional Android no-op. Essential actions
> are never no-ops. Missing host capability is handled by the existing proposed
> negotiation, not by silently publishing menu triggers without actions.

## Public-contract consequences

No new Dart class, constructor parameter, menu model, property/event version,
capability version or ABI shape beyond the already-proposed ADR-0047 contract.
No public Compose API leaks into Dart. The original complete Flutter audit and
icon/avatar examples remain the public-surface review inputs; final admission
must update the Android mapping sentences after implementation/tests pass.

Explicit consequences requiring approval: beta Android dependency; compile-SDK
increase; passive Compose hosting exception bounded to menu internals; native
theme selection; default checkmark content slot; and intentional visible-popup /
automatic-overflow visual difference. UIKit, native resource identity, snapshot
validity guards and application-controlled checked state are preserved.

## Minimum implementation inventory after approval

| Existing owner | Change |
| --- | --- |
| `native/android/.../NativelyAppBar.kt` | Retained passive menu composition, native anchor bounds, current brightness/direction context, existing lifecycle cleanup. One private presenter helper may be extracted if file organization warrants; no service/registry duplication. |
| `native/android/.../NativelyAndroidHost.kt` / NativeItem | Feed existing proposed descriptor/resource projection into the AppBar-owned popup; retain native click/guard/dispatch paths and native SubMenu overflow. Invalidate on existing delete/reset/search/route paths. |
| Existing `NativelyTextStyleResolver.bundledGlyph` / resolved AppBar icon projection | Reuse the native glyph bitmap returned as BitmapDrawable, adapting it with public ImageBitmap/BitmapPainter for Icon; preserve resource direction and explicit tint/clearing. No second font catalogue, custom row renderer or Accompanist drawable dependency. Verify actual bundled glyphs in integration; probe framework drawable IDs are only independent presentation references. |
| `packages/natively_cli/lib/src/commands/create.dart` existing generated build-file transform and `packages/natively_cli/test/create_test.dart` | Pin Material3/Compose plugin and compileSdk 37 in generated destinations; preserve built-in Kotlin, min/target SDK and signing. It currently copies `examples/counter/android`: leave that source untouched. Generate a separate task app for full runtime validation; document equivalent settings for existing apps. No new template package. |
| Protected `examples/counter/android/settings.gradle.kts` and `app/build.gradle.kts` consumer | **No edit authorized.** Shared host imports would require Compose compiler/plugin, dependencies and compileSdk 37 here too. This must be explicitly authorized later or resolved by a separately approved bounded build integration before production can proceed. No Counter Dart/UI/sample/Xcode changes. |
| Existing native-host/compatibility docs | Record bounded Compose popup use and exact runtime/dependency/default/overflow behavior. No structural-layout exception. |
| Original ADR-0047 Dart, transport, capability and UIKit inventory | Remains proposed as before; do not expand it for Compose. Implement only if that separate full slice is authorized. |

## Acceptance-plan amendment

Reuse the original ADR-0047 acceptance plan with these replacements/additions:

1. Build a task-owned generated Natively app with the pinned Flutter Zero runtime,
   compile 37/min 24/target 36 and exact resolved dependencies; verify both native
   FFI and shared Dev property/event contracts. Independent native probe success
   is not that integration gate.
2. Compare the production visible popup against the retained official Compose
   reference, and overflow against the retained AppCompat reference. Inspect
   native light/dark, RTL, larger text, long menus and narrow AppBars; do not assert
   identical platform geometry or copy screenshot measurements into Dart.
3. Actual native touch on all supported triggers, including a stateful composed
   avatar/leading button, then keyboard/D-pad/Enter/Space, Escape/Back and outside
   dismissal. Verify native identity and compatible State, repeat opening without
   stacked windows/listeners, focus return and disabled-row traversal.
4. TalkBack traversal/activation and spoken labels/check/disabled state. The
   independent API36 hierarchy exposed an ordinary action as checkable=true,
   checked=false despite its source Button role; record the exact behavior and
   native reference comparison. Do not assume that a source role proves spoken
   output. If essential accessibility fails, return with a precise blocker rather
   than invent an accessibility renderer.
5. Current callback replacement; reorder; removal/re-add; disabling, emptying and
   clearing while open; owner/search/route removal and full host reset. Old native
   snapshots must not activate new memberships or stale callbacks. Snapshot pixels
   need not refresh; reopening must. Capture absence of orphan native windows.
6. Tint/default/theme changes and clearing, with disabled/checked rows. Ensure
   existing resource resolution and native default colors are used, including a
   fresh native scheme after brightness change; no force-refresh of open pixels.
7. Prove overflow still exposes every essential child action and preserves native
   search/navigation/progress/ordinary-button behavior. Existing fitting and
   measurement versions/records remain unchanged.
8. Execute on an existing approved older Android runtime (API24-era preferred) if
   available; never create a device automatically. Until then, distinguish artifact
   minSdk/source evidence from runtime acceptance. No unavailable-new-API throw.
9. Matched release startup/first-open and retained-memory comparison in the
   generated Natively app if needed for budget acceptance. Retain R8/AAB size
   provenance; independent APK delta is not a production budget. Run only focused
   framework/native/transport regressions and repeat the API audit before admission.

## Exact approval decisions before production work

1. Adopt the official **beta02** Expressive visible-menu mapping and its exact
   Android dependency/compiler/compile-SDK requirements, or explicitly reject
   those costs and choose the baseline alternative. The previous baseline prompt
   is not approval of either choice.
2. Approve the bounded native-host composition/anchor/lifecycle/theme contract
   above, including native defaults, snapshot behavior and AppCompat automatic
   overflow alternative. No wider Compose migration is authorized.
3. Separately approve ADR-0047's proposed public API and additive wire/capability
   contract with this Android amendment if production implementation is desired.
   Assessment approval alone is not implementation authorization.
4. Resolve the protected Counter build consumer: explicitly authorize only the
   required Android Gradle plugin/dependency/compile-SDK edits in the two files
   identified above, or request review of a bounded alternative. Current Counter
   protection remains in force. Without this decision a shared-host Compose
   implementation cannot proceed safely, even if decisions 1–3 are approved.

The acceptance gaps above remain gates after authorization, not a request to
declare the feature supported now. Phase 15 stays open.
