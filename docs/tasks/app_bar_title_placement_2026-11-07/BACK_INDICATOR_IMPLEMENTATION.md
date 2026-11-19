# Native Back indicator text — implementation and sizing correction

7 November 2026. The bounded contract was approved, implemented and applied to Chat.
The owner's subsequent rejection of the smaller arrow exposed a real mapping defect;
it is corrected. This is not full repository or complete Chat-reference acceptance.
[Actual Chat acceptance](../chat_example_2026-11-07/BACK_INDICATOR_VALIDATION.md)
keeps application captures separate from the independent UIKit comparison.

## Causes and correction

Two distinct native mapping defects were demonstrated:

1. UIKit retained an earlier Back image after a per-item appearance update. The
   existing route chrome owner now invalidates that representation once when its
   inputs change, using the demonstrated synchronous public display-mode change.
   Clearing restores its saved item appearances and predecessor display mode.
2. The first implementation rasterized a regular body-font chevron before UIKit
   applied its ordinary Back symbol configuration. The base image was 12.67×17.33
   points, while an independent native button's displayed image measured
   **16.33×23**. The native button reports emphasized-body, semibold, large symbol
   configuration. The corrected owner resolves the existing appearance's indicator
   with preferred body sizing, semibold weight and large symbol scale before
   composing the count. The resolved image matches that independent native bound.
   An empty count contributes zero text extent; raster artwork is preserved when
   it does not accept a symbol configuration.

The correction uses natural native image/font extents, not a fixed arrow width or
height, a transform, clipping, a recreated button background or a replacement Back.
It copies each existing item appearance, preserving unrelated styling. The
original indicator artwork remains the source. RTL reverses native artwork and
places the decorative text on the corresponding side. Native current traits
invalidate the existing owned image; no delayed trait cache is introduced.

## Public contract and representation

`IOSAppBarStyle.backIndicatorText` is an experimental **Natively iOS extension**,
not a Flutter parameter. Default/null restores ordinary UIKit appearance; an empty
string requests arrow-only minimal presentation. Other values decorate the Back
indicator on this destination. The previous route's title and backButtonTitle are
not changed. Root routes do not manufacture Back; Android ignores the iOS style.
UIKit announces Back, not the decorative count. This accessibility limitation was
explicitly accepted; spoken VoiceOver was not executed.

The existing AppBar property model carries optional string iosBackIndicatorText.
The existing host projection and route owner apply/clear it. AppBar-content
capability 4 gates use; capabilities 1–4 all retain subtitle support with the
existing OS gate. No opcode, measurement transport or navigation command is added.
The public APIs used are available throughout the iOS 16+ deployment range;
actual runtime execution in this continuation is iOS 27 only.

`AppBar.title` and centerTitle:false remain shared application intent. Title
placement is the separately approved browser-style mapping. No leading slot,
leadingOverflow, custom Back callback or additional transition owner is used.

## Validation

- **58 focused Dart tests pass**: retained projection, count changes/clearing,
  capability gating, Android ignore, title identity and existing Chat/list cases.
  Focused analysis is clean; four Dart files formatted with no changes and reviewed.
- **10 native iOS tests pass**: nine AppBar subtree tests and the retained indicator
  regression. The latter compares arrow-only dimensions with a separately created
  ordinary UIKit button's imageView bounds; it covers count changes/clearing,
  history/title identity, appearance restoration, dynamic text and RTL.
- Independent public UIKit probe records the preferred symbol configuration and
  resolves 16.33×23. The original red log compares a weaker raw-image expectation;
  it is not mislabeled as the final independent visible-size regression.
- Actual retained Natively fixture: **38.194 seconds**, 3→4→12→128→empty→null→3,
  plain/composed title, RTL and dark, native count-side pop. The cleared native
  label returns to Local chat lab; active decorative states use native Back.
- Final normal Chat: **75.219 seconds**, light/dark, 1.6× text, RTL, details/menu
  return, interactive cancellation/completion, native history and real count-side
  taps. The full 93.292-second recording and dense cancellation/hold crops were
  inspected. Contact title survives the final integrated cancellation; the earlier
  independent probe's negative capture remains historical evidence.

At ordinary text size, 3/4/12 keep the native 44×44 allocation; 128 naturally expands
it to about 48.67×44. Native pressed/history expansion is visible in both the supplied
native reference and Chat. It must not be clipped or treated as a settled sizing
failure. The previous count-title mapping's 81.33×44 and historical probe's roughly
45-point wide-count result are not current measurements.

## Ownership and existing abstractions

Existing abstractions inspected:
- IOSAppBarStyle/AppBar immutable configuration, equality and shadow properties.
- Existing AppBar subtree capability/context and native host property validation.
- NativelyPageNavigation route chrome, item appearance, trait and teardown owners.
- UIKit UINavigationItem/UINavigationBarAppearance and ordinary native Back button.

Reason a new abstraction is necessary:
- No new owner, service, coordinator, native view type or transport was necessary.
  The approved optional style value extends the existing responsible abstractions.

Ownership analysis:
- Dart owns: declarative optional text and retained title/widget configuration.
- Natively owns: projection, per-route appearance configuration/restoration and
  natural native image composition when that configuration changes.
- Native platform owns: Back target, hit bounds, accessibility, history, press/hold,
  navigation, interactive transition and transient visible expansion.

Platform requirement being satisfied:
- Decorate the existing native indicator while preserving the actual history title
  and ordinary arrow proportions without replacing native interaction.

Why existing ownership is insufficient:
- Existing title fields couple visible title and history; they cannot represent an
  independent decorative count. Existing owners are sufficient once the approved
  optional image decoration is projected and its native symbol sizing preserved.

Flutter API verified: complete existing AppBar audit plus all five IOSAppBarStyle
fields; no invented Flutter parameter. Flutter baseline: 3.47.2 / Dart 3.13.2,
framework d3b14c876900e553bc736ca19295fc09e3853e8e.
Intentional deviations: this iOS-only extension; decorative count is not announced.

## Reproduction and evidence

From the repository root:

```sh
dart test packages/natively_widgets/test/app_bar_subtree_test.dart packages/natively_widgets/test/app_bar_center_title_test.dart test/unit/chat_example_identity_test.dart

dart analyze packages/natively_widgets/lib/src/app_bar.dart packages/natively_layout/lib/src/intrinsic_measurement.dart packages/natively_widgets/test/app_bar_subtree_test.dart examples/chat/lib/features/chat/presentation/chat_screen.dart
```

From native/ios, only on the already approved available simulator:

```sh
xcodebuild test -scheme NativelyIos -destination 'platform=iOS Simulator,id=394B2939-328F-412D-9199-74C45E9164E6' -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1 -only-testing:NativelyIosTests/NavigationPageTests/testDecorativeBackIndicatorRetainsHistoryAndRestoresOwnedAppearance -only-testing:NativelyIosTests/AppBarSubtreeTests
```

[Framework proof ledger](evidence/indicator-implementation/PROVENANCE.json) contains
source snapshots, native probe and final logs, with exact source paths/hashes.
Historical [proposal/probe ledger](evidence/indicator-owner/PROVENANCE.json) is
unchanged. Probe sources are disposable evidence, not production architecture.
On 18 November 2026 the iPhone XS reproduced an undersized decorated arrow at
extra-small Dynamic Type. UIKit renders its ordinary Back symbol at least at the
standard body size. The retained item appearance composition now applies this
minimum to the symbol alone. The label still uses the current text size. UIKit
retains its existing view, hit target, navigation, history and accessibility.
The independent UIKit image-size assertion failed before the change on iOS 26.4,
then passed on iOS 26.4 and 27.0. The corrected actual Chat and UIKit arrows
both occupied 32 × 56 physical pixels on iOS 18.7.11. The same test passed
count-side tap, history selection and interactive cancellation. Earlier iOS
runtimes and broader fitting remain open. [Current Chat evidence](../chat_example_2026-11-07/REMAINING_WORK.md).

Three historical native integration fixtures
were refreshed and pass; the fresh broader class run has three assertions across
two failing tests (105 tests, one skip), without an isolated baseline establishing
prior status. [Fixture changes, fresh logs and remaining failures](../interactive_keyboard_geometry_2026-11-07/INTEGRATION_FIXTURE_VALIDATION.md)
preserve the historical five-test failure evidence separately.
