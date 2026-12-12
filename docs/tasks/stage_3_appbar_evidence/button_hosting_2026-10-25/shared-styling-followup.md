# Shared styling, hosted press feedback and Android crowded actions

25 October 2026. This supersedes the outstanding mapping/API defects in
[reacceptance.md](reacceptance.md), without declaring owner visual acceptance or
Phase 15 complete. It reuses the retained independent native references and
previously passing constructor, navigation and overflow evidence.

## Corrections and approved contract

- The owner approved shared IOSButtonConfiguration, IOSButtonStyle and
  IOSButtonAppearance, with deprecated IconButton-name aliases. Button,
  TextButton/TextButton.icon and all four IconButton constructors share existing
  projection, native configuration/factories, fitting and event paths. These seven
  constructors are the current verification scope, not a permanent whitelist.
- Unstyled hosted image/text uses native UIButton.Configuration.plain(), with
  adaptive UIColor.label for the symbol and label. Independent UIKit references
  establish the plain toolbar-context presentation; no nested glass or fixed
  white/black foreground was introduced. Standalone TextButton defaults remain.
- Explicit iOS configuration retains the established precedence over shared
  ButtonStyle/theme. Explicit iOS foreground overrides Icon.color and label runs;
  omit it for independent symbol and text colors. Verified native original-color
  symbol images preserve explicit colors. Glass/clearGlass with literal background
  requests reject actionably rather than claiming an unverified fill mapping.
- Explicit system prominent(fill:) remains a UIBarButtonItem request, isolated
  from mixed custom groups. Removing the last custom control restores ordinary
  items and clears semantic menu representations without replacing retained items.
- Owner-approved Android IF_ROOM delegates visibility/overflow to Toolbar. Fitted
  action dimensions remain finite; natural leading uses WRAP_CONTENT so Toolbar
  measures it against its menu, preventing overlapping action/leading hit regions.
  Navigation behavior is unchanged. No aggregate capacity allocator was added.

### Pressed blue: reproduced and corrected

Before correction, a nil base foreground looked appropriate at rest but UIKit
resolved the highlighted text to RGB **0, 0.533333, 1**, alpha 0.75: the standalone
blue accent ([before excerpt](pressed-before.excerpt.log)). Supplying dynamic
UIColor.label for otherwise unstyled hosted plain configuration keeps UIKit's
normal pressed fade, without that color substitution. Explicit foreground/state
colors and other appearances keep their own resolution; standalone construction
is unchanged. No new state or press handler was added.

The native regression checks light and dark, normal/highlighted/released, plus
clearing an explicit style. Real held presses check default, purple override and
clearing back to default on both runtimes. The iOS 27 dark recording shows white,
native gray fade, then white; iOS 26.4 light shows black, fade, then black. No blue
appears in the inspected press/release sequences. This is bounded observation,
not a claim about every possible appearance or state combination.

![iOS 27 default: before, held press, released](pressed27-default-sequence.png)

## Fresh validation

| Check | Result |
| --- | --- |
| Full iOS 27.0 NativelyIos suite | 158 tests, 1 skipped, 0 failures; 24.176 s |
| Full iOS 26.4 NativelyIos suite | 158 tests, 1 skipped, 0 failures; 21.990 s |
| iOS 27 light, seven constructors/shared styles + mixed toolbar | 2 tests, 0 failures; 190.120 s |
| iOS 26.4 dark, seven constructors/shared styles | 1 test, 0 failures; 203.776 s |
| iOS 27 dark, real press default/override/clearing | 1 test, 0 failures; 16.937 s |
| iOS 26.4 light, press + mixed toolbar | 2 tests, 0 failures; 42.186 s |
| Android host unit suite | 234 tests, 0 failures/errors |
| Fold real input, seven constructors/both slots + crowded 320 dp LTR/RTL | 1 test, pass; Gradle 29 s |
| Dart natively_widgets / natively / natively_ffi / natively_layout | 981 / 110 / 110 / 292 passed |
| Root test/tool | 34 passed |
| Analysis of those four packages | No errors/warnings; 6 informational deprecated-alias uses in compatibility exports/tests |

[27 excerpt](shared-ios27.excerpt.log), [26.4 excerpt](shared-ios264.excerpt.log),
[Android excerpt](shared-android.excerpt.log), [Dart excerpt](shared-dart.excerpt.log).
The native suite skip is retained; these counts do not imply every possible
native capability or visual combination was exercised.

Android crowded input verifies full visible action rectangles do not intersect
leading, and visible controls retain native minimum hit sizing. Actions overflow
with current labels/callbacks, and a disabled overflow entry is disabled. Distinct
counters finish leading=2, action=4, system=0, extras=4/4/4/4; wrong-target
activation=0. LTR and RTL are covered. Earlier disposable input attempts sometimes
tapped an adjacent entry while the popup was still opening; the retained driver
waits for the target's public accessibility bounds to settle before tapping.
No production delay or menu workaround was added. The temporary viewport override
is restored by the driver's finally block.

## Reproduction and artifact scope

Use the pinned Flutter Zero runtime to build
`examples/counter/lib/app_bar_button_hosting_acceptance.dart` into the Runner/app;
the owner's icon_button.dart is not the driver fixture and was left unchanged.
ControlTests.testNativelyHostedButtons, testNativelyMixedToolbarForeground and
testNativelyHostedToolbarPressForeground exercise the generated app. Android's
AppBarButtonHostingAcceptanceTest targets explicit emulator-5554 (Pixel_9_Pro_Fold),
including a temporary 320 dp viewport. iOS runtime evidence is **26.4 and 27.0**.

Source checkpoint: HEAD `c437785` plus the uncommitted hosting changes;
[retained-source hashes](shared-source-manifest.txt). Simulator/debug application
builds and debug Android instrumentation establish behavior, not release performance.

Full logs, result bundles, independent-reference exports and recordings are local
only at `/tmp/natively-shared-button-20261025/`; they are **not included in Git**.
The retained excerpts above and small image are the repository evidence.
Recordings: press27-dark.mov (21.10 s), press26-light.mov (85.17 s). Disposable
reference probes/diagnostic prints were removed; permanent drivers/regressions
remain. No physical device was operated, and nothing was staged, committed or
pushed. The owner's current example is preserved.

## Ownership, abstractions and API audit

Existing abstractions inspected: shared button content/configuration projection,
native button factories and fitting, bar-item projection/grouping, existing event
routing and semantic menu representation. The shared public types generalize
icon-exclusive configuration with compatibility aliases; no per-variant hosting
mechanism or new coordination abstraction is needed.

Dart owns composition, explicit configuration, constraints and semantic identity.
Natively translates/configures/fits native controls and maintains semantic menu
entries. UIKit/Android own toolbar placement, visibility, overflow and interaction;
native buttons own internal fitting and feedback. The platform requirement is
usable native controls and menu actions. The former ALWAYS policy and fixed
natural-leading allocation fought Toolbar's native capacity measurement. Corrected
ownership reuses IF_ROOM and WRAP_CONTENT, without aggregate allocation.

Flutter API verified: the retained complete AppBar/button audit was reused against
pinned Flutter 3.47.2 (`d3b14c876900e553bc736ca19295fc09e3853e8e`). Shared iOS
configuration and native hosting/overflow are intentional Natively extensions and
rendering deviations; this does not claim identical Flutter toolbar rendering.

## Remaining limitations

- Owner visual acceptance remains open, as does Phase 15.
- Already-open menu metadata refresh/removal is not verified. Current callback
  routing alone does not prove the visible open menu refreshes.
- Native menu entries preserve primary semantic activation, labels and enabled
  state, not custom backgrounds/composed visual layout or long-press/hover/focus
  equivalence. No unsupported secondary interaction is claimed.
- Exhaustive narrow-width/large-text glyph-ink containment and full accessibility
  acceptance remain open. Focused tests cover duplicate targets, order, disabled
  state, geometry and real input; they are not universal capacity guarantees.
- iOS 16–25 and hosted CI wiring for the new drivers remain unverified.
- No inheritance refactor, scrolling behavior change or broader button family was
  included.
