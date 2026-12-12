# Native collapsing-title animation — 27 October 2026

## Correction and independent expectation

Removed only the explicit `TITLE_COLLAPSE_MODE_SCALE` assignment and its obsolete
explanation from `NativelyAppBar.configure`. Medium and large construction, including
`refreshTheme` reconstruction, now leave the setting unspecified. There is **no**
replacement FADE assignment, Dart animation, new ABI or native scrolling change.
No accepted ADR required scale; ADR-0042 now records native-default ownership.

Official source: [MDC 1.14.0 AppBar styles](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/appbar/res/values/styles.xml).
The Expressive themed medium/large components inherit the native collapse mode.
The independent reference, rather than a Natively constant, supplies expectations.
Two other acceptance-reference builders previously imposed SCALE; those assignments
are removed. Historical disposable probe sources are not rewritten as fresh evidence.

## Method and results

Pixel_9_Pro_Fold AVD, explicitly emulator-5554, Android API 37, folded viewport
1080 × 2424, debug instrumentation, MDC **1.14.0**, official
`Theme.Material3Expressive.Light/Dark.NoActionBar`. No physical device use.

`AppBarNativeTitleTransitionTest` mounts Natively above an independently assembled
MaterialToolbar → CollapsingToolbarLayout → AppBarLayout → CoordinatorLayout,
with public native nested-scroll behavior. The reference does not call Natively's
factory, title resolver or configure method. Both use the equivalent theme,
published native dimensions, title/style request and pinned toolbar configuration.
Native fractions advance in 12 steps separated by 16 ms (test pacing, **not** a
frame-performance claim), with 120 ms endpoint settling. Both directions actually
reach each requested offset; this assertion prevents a shared failed reversal
from masquerading as a successful comparison.

| Coverage | Result |
|---|---|
| Medium / large; default / explicit 22 dp title; text scale 1.3 | All paired comparisons pass |
| Light → dark → light; retained Toolbar and action | Identity retained; native collapse mode matches reference |
| Fractions 0 → .25 → .60 → .35 → 1 → .60 → 0 | 84 settled samples, **0 differing pixels** per paired AppBar bitmap |
| Real Save taps after theme cycles | Four callbacks, exactly one per tap |
| New native-theme regression with old forced SCALE | Fails before correction; independent native mode differs |
| Focused static/native fitting suite after correction | 12 pass |
| Full Android host unit suite | 253 pass, 0 failures/errors, 12 suites |
| Matching real Dart list fixture | Two acceptance tests pass (37.871 s) |

The real Dart fixture is `lib/app_bar_title_acceptance.dart`. Its focused tests
exercise list-driven collapse/expansion, finite fling settlement, repeated rapid
flicks, large-title RTL, implied up, retained controls, system insets and live dark
mode. Its finite-fling requirement is independently justified in the existing
[fling comparison](fling-followup.md); no production scrolling is altered to
force zero. The paired comparison itself is native-driven rather than a real
finger fling, and complements that real-input check.

## Visual evidence and limits

[Compact transition clip](native-title-transition.gif) shows upper Natively / lower
independent MDC through reversal/collapse/expansion. [Contact sheet](native-title-transition.png)
shows expanded, partial and collapsed positions: medium/default/light (top),
large/explicit/dark (bottom). The native fade is visible at intermediate positions;
inspection found no additional duplicate title, clipping or mismatched title
position relative to the reference. This does not assert every title/scale combination.

[Selected observations and results](native-title-transition.excerpt.log).
Reproducible source: `AppBarNativeTitleTransitionTest.kt` under the example's
Android instrumentation tests; run `nativeTransitionsSurviveReversalAndThemeReconstruction`
with the example installed. For the two Dart list tests build the matching fixture
first; they cannot be judged against an unrelated fixture APK.

Local-only full recording: `/tmp/native-title-transition-v6.mp4` (74.472 s); not
included in Git. GIF is a 4.8 s cropped/scaled excerpt at 12 fps, not timing evidence.
Paired reconstruction deliberately retains the same originally light Toolbar and
Save item in **both** panes; dark Save/body colors in that fixture do not establish
whole-toolbar palette acceptance. Title colors/configuration are reconstructed
identically. The real Dart theme test separately covers production live resources.
No exhaustive RTL/text-scale matrix, older Android, display-hitch or physical-device
claim. Existing static fitting/palette evidence remains scoped to its own checks.

## Ownership and scope

Existing abstractions inspected: `NativelyAppBar.configure/refreshTheme`, existing
AppBar envelope and nested scrolling, themed MDC styles, native fitting and retained
Toolbar/control owners. Reason a new abstraction is necessary: **none**.
Dart owns requested typography/constraints/identity and structural placement;
Natively translates configuration and retains controls; MDC owns default title
animation and pinned scrolling behavior. Existing ownership was sufficient; the
explicit SCALE override displaced its native default. No synchronization mechanism.

Flutter API verified: reused the complete pinned **Flutter 3.47.2** AppBar audit.
This native title animation is an intentional platform mapping, not a claim to
reproduce Flutter sliver animation internals. No public surface changes.
Migration and Phase 15 remain open; generic Button policy remains separate.
