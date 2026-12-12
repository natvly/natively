# Android construction-theme correction and results-publication decision — 28 October 2026

**Theme exception approved and implemented; complete search acceptance blocked.**
The owner approved search-native reconstruction only on effective construction-theme
changes, including IME composition restart and settling interrupted motion at its
destination. [ADR-0044 records the scope](../../../../adr/0044-adaptive-native-appbar-search.md#accepted-amendment--android-construction-theme-refresh-28-october-2026).
**Publication status superseded by the [fresh nested-entry follow-up](nested-publication-followup.md).** ADR-0026 is now approved and implemented for fresh nested entries. The historical 83-pass/3-failure bootstrap result below is retained as failing-before evidence, not current status. Fresh bootstrap is 88/88; later retained-row exits remain rejected and block complete application acceptance.

## Source, environment and existing cause

Source base `773cd7c91fa65eb6a8d41a43684c5dec1389f297`, branch
`phase/15-android-page-transition`, plus the ongoing uncommitted search implementation.
Fresh Android checks use MDC **1.14.0**, Material3Expressive Light/Dark NoActionBar
with the existing AppBar-with-search/contained integration, Robolectric SDK **34**
and Pixel_9_Pro_Fold **API 37**, explicit `emulator-5554`, **Debug**. Pinned Flutter
Zero and JDK 17 were used. No performance or physical-device claim.

Before correction the owner copied editor defaults from a fresh themed control
but retained original SearchBar/SearchView surfaces. An independent MDC comparison
rendered their interiors, including public configuration/elevation/reassociation
attempts. The retained surfaces stayed light:

| Interior ARGB | Original light | Independent fresh dark | Before: retained after dark | After correction |
| --- | --- | --- | --- | --- |
| SearchBar | `fff3edf7` | `ff211f26` | `fff3edf7` | `ff211f26` |
| SearchView | `fff7f2fa` | `ff1d1b20` | `fff7f2fa` | `ff1d1b20` |

The [historical characterization source](SearchThemeProbeTest.kt.txt) and
[before output](android-theme-comparison.log) are retained unchanged. That test
originally proved the blocker; its green result was not correction acceptance.
The current regression now compares corrected output with independently constructed
MDC components. Public sources explain construction-time resources:
[SearchView](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/search/SearchView.java),
[SearchBar](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/search/SearchBar.java).
This is not a claim that every conceivable public recoloring approach is impossible.

## Exact correction and lifecycle

The existing `NativelyAppBarSearch` owner keys reconstruction on effective native
construction resources (theme values/styles, font scale, density, locale), not
Context object identity, editing, callbacks or ordinary styling. It transfers
actual native text and valid UTF-16 selection, the **same results-root View**, and
current explicit intent. The route root, toolbar, leading/actions, Dart controller,
search/results Elements and registry IDs are not replaced. Same-theme updates
retain SearchBar/SearchView/editor identity.

Composing characters are preserved verbatim as committed text; the old composition
span/session ends. Exactly one editing-value notification reports a real composing
range ending. There is no duplicate text/submission notification, and retired
editors cannot deliver application events. Actual IME visibility controls whether
focus restoration requests an IME; a keyboard the user dismissed is not reopened.
Partial font/color requests merge with fresh native defaults; clearing restores
the new theme rather than remembered old values.

SHOWING/SHOWN settles SHOWN and HIDING/HIDDEN settles HIDDEN on theme replacement.
Existing activity deduplication reports the terminal destination once when needed,
without a synthetic close/open pair. No new observer, queue, timer or replay.

A mounted closing test exposed an implementation error: disconnecting with
`setupWithSearchBar(null)` made MDC's still-finishing contained animation dereference
a missing SearchBar. The correction removes application listeners/keyboard/modal
behavior and detaches the old pair but retains their internal native association
until the animation releases it. Public detachment unregisters back/touch-mode
associations. The replacement is not linked to that retired pair. See
[MDC's public animation helper source](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/search/SearchViewAnimationHelper.java).
No restricted animation-cancellation API is used.

## Fresh validation and inspected visuals

| Check | Actual result | Scope |
| --- | --- | --- |
| `AppBarSearchTest` | **4 passed**, 5.297 s | Native composition/text/selection transfer, retained results/toolbar/route structure, activity and retired-event checks; ordinary-update identity; partial styles/clearing; independent bar placement. |
| `SearchThemeProbeTest` | **1 passed**, 0.206 s | Corrected rendered surfaces compared with fresh independent MDC controls, not copied expected palette constants. |
| `SearchThemeAcceptanceTest.mountedThemeTransferRetainsResultsAndEditing` | **1 passed**, 12.357 s | Ten same-owner applications: dark/light for closed, editing, keyboard-dismissed, opening, closing. Native editor input connection, valid selection/composition, retained actual results View and toolbar, retired callbacks, current-theme editor colors, dismissed IME stays dismissed. |
| Real bootstrap results checks | **3 failed**, same guard | Android context, iOS context and ordinary non-search content. Shared admission blocker below. |
| Full `bootstrap_test.dart` | **83 passed, 3 failed** | Only the three new reproductions failed. This is not a green suite. |
| Targeted Dart analysis | **No issues** | `packages/natively/test/bootstrap_test.dart`. |

[Fresh concise Android outcomes](android-theme-refresh-tests.log) ·
[Three failures and boundary diagnostic](async-results-publication.log).
JUnit durations are test durations, not performance measurements.

The mounted check installs the real native search owner into MainActivity with a
native TextView results fixture. It **does not** drive Dart → transport → results
publication. Selection/composition are exercised through the actual editor's
public InputConnection, not a user IME candidate interaction. Accessibility focus,
real predictive-back, page/sheet removal during theme switching and composition
continuity through a real IME restart remain unverified.

![Same-owner native editor dark/light crops](android-theme-editor-pair.png)

These are crops of actual API-37 captures after theme replacement (light return on
left, dark on right), scaled uniformly with no color substitution. The inspected
native query, surface and selection respond to the theme and preserve the same
text/selection. This is **not** a before/after native-reference motion comparison.
The retained native-only results TextView was constructed light and is deliberately
not rethemed by the search owner: its dark capture has low-contrast result text.
That fixture limitation must not be represented as accepted application results
appearance. The closed fixture also overlays an unrelated existing page; it is
not an accepted AppBar arrangement. Full Dart results theme/layout, polished
resting/opening/closing comparisons and owner visual acceptance remain open.

Source tests retained in the checkout:
`examples/counter/android/app/src/test/kotlin/com/natively/android/AppBarSearchTest.kt`,
`SearchThemeProbeTest.kt` alongside it, and
`examples/counter/android/app/src/androidTest/kotlin/com/natively/android/SearchThemeAcceptanceTest.kt`.
Reproduce from the example Android project with JDK 17:

```sh
./gradlew app:testDebugUnitTest --tests com.natively.android.AppBarSearchTest \
  --tests com.natively.android.SearchThemeProbeTest
./gradlew app:assembleDebug app:assembleDebugAndroidTest
adb -s emulator-5554 install -r ../build/app/outputs/apk/debug/app-debug.apk
adb -s emulator-5554 install -r ../build/app/outputs/apk/androidTest/debug/app-debug-androidTest.apk
adb -s emulator-5554 shell am instrument -w \
  -e class com.natively.android.SearchThemeAcceptanceTest \
  com.natively.counter.test/androidx.test.runner.AndroidJUnitRunner
```

## Historical application-results integration blocker (before nested-entry approval)

Typing `report` in the separate realistic Dart application left the loading label
visible. The exception is reproduced without bypassing bootstrap, materialization
or publication resolution. The new tests mount `_AsyncSearchResults`, dispatch the
actual search environment to allocate results, then complete application-owned
work that removes `Searching documents…` and adds ListView children in one layout.
The same update fails with an ordinary decorated native ancestor **without search**.
An unwrapped non-search root did not hit this physical-boundary restriction; that
is why the final control includes the ordinary native ancestor.

Diagnostic projection (IDs are evidence, not constants):

- Physical boundary: ordinary results root **4**.
- Removed loading root: **6**.
- Retained scroll host **7**: same type and parent **4**, children `[]` → **[8, 9]**.
- `NativeControlRootElement._captureCoupledRemovalGeometry.visit` rejects the
  retained-child change **before any native batch**.

The accepted October 18 exception admits trailing fresh entries directly under a
lazy-scroll publication boundary. This nested retained-scroll case falls outside
it. The restriction is general publication admission, not an MDC or UIKit defect.
The disposable richer diagnostic error message was restored byte-for-byte; the
production guard and both native validators remain intact.

At the owner's explicit draft-only authorization, ADR-0026 proposes a narrowly
proved admission for fresh ordinary entries under a retained scroll descendant,
with the old loading removal/reflow in one canonical publication. It prohibits
retained reorders/exits/reparenting, foreign or leased/staged/presentation-owned
entries and boundary escape. It proposes existing ABI-7 framing with strict
before-effect validation on both hosts, subject to owner approval and proof; it
does not silently change the protocol. No implementation of that extension is
retained. The three tests intentionally expose the unresolved requirement rather
than replacing the guard with a permissive path or hiding loading content.

Run from `packages/natively` using pinned Dart:

```sh
dart test test/bootstrap_test.dart --name 'asynchronous.*loading removal'
dart test test/bootstrap_test.dart --reporter expanded
dart analyze test/bootstrap_test.dart
```

**Next decision:** owner review of ADR-0026's exact nested-entry admission and
unchanged-framing proposal. Until approval, loading → populated results acceptance
cannot pass. Later stale-query, empty-result, close/reopen, interactive-results and
cross-platform atomic handoff checks cannot be claimed from current widget/native
passes. Do not weaken the guard to unblock them.

## Reused validation, ownership and restoration

Historical, not freshly rerun: the affected Dart/transport selection passed **224**;
iOS native search checks passed **2 on 27.0, 2 on 26.4**. These predate the new
bootstrap reproductions and do not establish asynchronous application readiness.
The exact accepted iOS 26.4 native title/subtitle transition limitation is unchanged.
Local full logs under `/tmp/search-*` and emulator screenshot files are not Git
artifacts or durable links. Only the compact excerpts and crop above are retained.

Existing abstractions inspected: native search apply/attach/teardown and editor
suppression; themed MDC factory; existing environment/activity delivery; bootstrap
materializer, NativeControl publication admission/held projection, NativeDiffer
and host PUBLISH validators. Reason a new abstraction is necessary: **none**.
The approved bounded native identity exception extends the search owner. The
publication extension is only a proposal for existing owners.

Ownership analysis:
- Dart owns editing intent, current application results/State and structural layout.
- Natively owns native resource association, current event routing/listener
  retirement, and existing atomic-publication admission/held projection.
- MDC/Android owns native themes, editing, IME, focus, back and ordinary motion.
Platform requirement: current native resources after a theme change, with native
editing preserved. Existing construction-themed controls did not refresh their
complete resource configuration; only that scoped identity relaxation is approved.
The publication guard remains necessary; its nested-entry restriction needs a
separate reviewed admission change, not another results coordinator.

Flutter API verified: existing complete AppBar/controller audit reused; this work
adds no Flutter parameter. Flutter baseline: **3.47.2**. Intentional deviations:
AppBar.search/results-local presentation is a Natively extension, not a claim of
Flutter SearchAnchor/SearchDelegate equivalence.

Protected hashes before/after still match:

- `examples/counter/lib/icon_button.dart`:
  `1ba23d1a48942493e9ef0ba791282a1f20b66bf4a5ff96ff8892fe8fd7cc6eab`
- `examples/counter/ios/Runner.xcodeproj/project.pbxproj`:
  `3a52ef51eadd37f7061aa5ef45c3cf4c692346dda24f7761f5a6f23d99a09eb8`

No physical-device operation, staging, commit or push. All six areas remain in the
[joint progress matrix](../../../../reports/joint_appbar_capability_audit_2026-10-27.md).
Search acceptance and Phase 15 remain open.


## Current integration checkpoint — 28 October 2026

The later results-publication blocker was resolved under separately approved ADR-0026/ABI 8, not by widening this theme exception. [Fresh bootstrap/native/application evidence](retained-exit-publication-followup.md) and [originating-page geometry comparison](originating-page-search-geometry.md) supersede earlier blocker wording. The five unit and one mounted theme checks above are reused evidence; real IME candidate restart, system predictive-back cancellation, screen-reader focus restoration and theme-time page/sheet teardown remain unverified. Complete theme/motion acceptance is not inferred from passing async results.
