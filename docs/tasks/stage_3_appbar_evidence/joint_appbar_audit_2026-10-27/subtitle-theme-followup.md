# Android retained subtitle theme follow-up — 27 October 2026

**Verdict:** the reported Android subtitle theme defect is corrected. The bounded
subtitle/alignment slice is ready for commit review, including this correction.
This is not whole-AppBar, accessibility, older-runtime or Phase 15 acceptance.
Nothing was staged, committed or pushed.

## Confirmed causes and smallest correction

Dart's plain-Text subtitle projection already preserves optional typography and
color. Its v15 intrinsic key includes subtitle metrics/direction and the current
measurement context. Mounted properties use `appBarLabel`/`metricTitle` spans.
No forced Dart subtitle color, missing capability negotiation or stale measurement
result caused the reproduced theme defect.

1. `NativelyAndroidHost.updateEnvironment` already recognizes brightness/contrast
   changes and calls the existing `liveAppBarTheme` → `NativelyAppBar.refreshTheme`
   path. Title/control updates were handled, but the retained Toolbar subtitle
   TextView kept the text appearance/color resolved at construction. Standard bars
   returned before any refresh; rebuilding the expanded CTL alone did not refresh
   that retained compact view. Reopening a page constructed it under the new theme.
2. Visual inspection during acceptance exposed an additional retained-style defect.
   MDC 1.14.0's expanded subtitle cache compares characters, so replacing or
   clearing spans on identical text did not update its drawn subtitle. Checking
   only Toolbar properties missed this. Initial explicit color could be ignored;
   after theme reconstruction captured it, later partial/clear updates retained it.
   Those initial passing property checks are superseded by the final rendered and
   actual-CTL-content checks below.

`NativelyAppBar.refreshTheme` now reapplies the current native Toolbar subtitle
text appearance and full ColorStateList through public setters, before the
standard-bar return. It resolves the native toolbar style, then its text
appearance/default TextView colors; no hardcoded palette or flattened state list.
Explicit projected spans continue to override only the requested fields.

`NativelyAppBar.configure` clears and reapplies CTL's subtitle through its public
setter when characters are unchanged but styled content differs. Both operations
happen synchronously in the existing configuration call. No extra observer, state,
queue, frame, renderer or page/control replacement is introduced. Unchanged
content retains the existing cache. No title, scrolling, ABI or iOS path changed.

Primary API/source evidence:

- [AndroidX Toolbar](https://github.com/androidx/androidx/blob/androidx-main/appcompat/appcompat/src/main/java/androidx/appcompat/widget/Toolbar.java):
  retained subtitle appearance/color and public `setSubtitleTextAppearance` /
  `setSubtitleTextColor(ColorStateList)`.
- [MDC 1.14.0 CTL public subtitle setter](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/appbar/CollapsingToolbarLayout.java).
- [MDC 1.14.0 text-helper cache](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/internal/CollapsingTextHelper.java):
  `setText` uses `TextUtils.equals`. Source explains the defect; production invokes
  no internal/restricted method.

## Regressions and validation actually run

| Check | Evidence/result |
| --- | --- |
| New native retained-theme regression, original implementation | Failed. Dark compact subtitle retained light color; independent MDC reference differed. |
| New expanded same-text/style regression, before cache correction | Failed. CTL did not replace the requested foreground span. |
| Full focused `StaticAppBarMeasurementTest`, final | **13 passed**, zero failures/errors/skips, 10.742 s, Robolectric API 34. Includes existing independent fitting/v15 framing checks. |
| Original-path application theme reproduction | Failed the compact dark-color assertion, matching the reported appearance. |
| Final application acceptance | **2 passed**, 41.583 s, Pixel_9_Pro_Fold emulator, API 37 / Android 17, MDC 1.14.0 Expressive, debug, outer 1080 × 2424 display. |
| Separate Dart fixture analyzer | No issues. |

[Retained failure/final excerpts and observations](subtitle-theme.excerpt.log).
Prior full Dart/native slice suites in [the initial report](subtitle-alignment.md)
are reused evidence, not freshly rerun or a fully green repository claim.

**Native-only comparisons:** fresh independent `MaterialToolbar` controls under
Expressive Light/Dark are the default ColorStateList, text-size and typeface
oracles, including enabled/disabled/pressed state arrays. Fresh independent
medium/large CTLs receive each styled subtitle once, establishing expected spans
without Natively's update cache. Two override/clear cycles preserve CTL and
Toolbar identity. Expected colors are queried from those independent controls,
not Natively's resolver. Observed defaults here were light `#49454F`, dark
`#CAC4D0`; these are observations, not framework constants or a universal palette.

**Complete application path:** the retained fixture runs real Dart AppBar
projection, real context/capability negotiation, synchronous v15 intrinsic
measurement over JNI, and mounted native configuration. A brief decoder-version
trace in an earlier diagnostic run confirmed actual `NATM version=15` crossings;
that instrumentation was restored before final build/run. The final run retains
only test-side observations. There are no mocked metrics or manual native bars in
this application flow. The independent MDC controls serve assertions only.

- Static large light → dark → light; standard compact light → dark → light;
  collapsing large expanded and real-touch collapsed light → dark → light.
- Explicit magenta/weight override, then size-only 18 partial styling, then clear
  back to native defaults in static and collapsing expanded configurations.
- Subtitle text change, removal/restoration, including a theme change while absent.
- Compact center/expanded start, compact start/expanded center, then clearing;
  RTL update beside leading/actions.
- Same AppBar, Toolbar and Lead/Save native controls throughout compatible updates.
  The explicit static ↔ collapsing mode change intentionally rebaselines identity;
  it is not claimed to retain the same bar across that representation change.
- Real touch: callbacks 1/1, replacement callbacks 11/11, disabled controls produce
  no additional callbacks, re-enabled Save reaches 21 after theme/RTL updates.
- Real touch collapses the envelope. Final body allocation matches Dart's requested
  height within one physical pixel. Subtitle line-height bounds and control visible
  hit rectangles are checked; captures verify the actual CTL-drawn content.

The `bar=0x0` entries in envelope-mode logs identify the non-presentational registry
marker, not the visible AppBarLayout. The `subtitle=0x39` entries in expanded mode
identify the hidden Toolbar subtitle, not CTL glyph bounds. They are not offered
as proof of visible content fitting; the drawn content captures and public CTL
subtitle assertions cover that separately.

## Inspected visual evidence

![Compact before/after same-mounted theme updates](subtitle-theme-before-after.jpg)

Before dark: subtitle stays dark on the dark surface. After: it adopts the native
light foreground in dark and returns to the native dark foreground in light,
without leaving the page.

![Static and collapsing updates and clearing](subtitle-theme-updates.jpg)

Final captures show readable native subtitle defaults in expanded and compact
states, explicit magenta taking effect, size-only styling without stale magenta,
and clearing restoring native defaults. No clipped subtitle or overlap was
observed in these fixture captures; this is not exhaustive width/large-text or
animation-frame acceptance. The final RTL compact capture is a native transition
settlement observation, not a pixel-color equivalence claim. No fresh quantitative
contrast or accessibility certification is implied.

Screenshots are UIAutomation captures after a 700 ms settled observation delay.
Contact sheets crop/resize them for compact evidence; they are not performance,
frame-pacing or physical-device measurements. Raw screenshots/logs remain local
under `/tmp/subtitle-theme-followup/`, are not included in Git and may expire.

## Reproduction and precise follow-up inventory

Sources retained without editing the owner's example:

- [Dart fixture](../../../../examples/counter/lib/subtitle_theme_acceptance.dart).
- [Application input test](../../../../examples/counter/android/app/src/androidTest/kotlin/com/natively/android/SubtitleThemeAcceptanceTest.kt).
- [Native regressions](../../../../examples/counter/android/app/src/test/kotlin/com/natively/android/StaticAppBarMeasurementTest.kt):
  only the two new tests named above belong to this follow-up; the file's fitting
  and v15 changes predate it.
- [Production correction](../../../../native/android/src/main/kotlin/com/natively/android/NativelyAppBar.kt):
  only the style-only CTL subtitle reapplication in `configure` and retained
  subtitle appearance/color refresh in `refreshTheme` belong to this follow-up.
  The surrounding subtitle/alignment implementation predates it.
- This report, two contact sheets, one named excerpt, evidence log whitelist and
  linked report/matrix/task checkpoints. No new transport or measurement code.

Base `0566e9c`, branch `phase/15-android-page-transition`, with the existing
uncommitted approved subtitle/alignment implementation. Baseline status and
byte backups are local in `/tmp/subtitle-theme-followup/`. They distinguish this
follow-up from the larger working diff; the whole diff is not this bug fix.

Use pinned Flutter Zero runtime
`~/.natively/runtimes/0.1.0-c61ae743ad8c7cf5ebd3152dd62442708f9987c7-f98b486b54eb4fa6237be0c29842fd0ef5c76412/flutter-zero`,
JDK 17, and the already installed Fold. This run used explicit serial
`emulator-5556`; `emulator-5554` was a different AVD and was not operated.
From `examples/counter/android`:

```sh
./gradlew assembleDebug assembleDebugAndroidTest testDebugUnitTest \
  --tests com.natively.android.StaticAppBarMeasurementTest \
  -Ptarget=lib/subtitle_theme_acceptance.dart
adb -s emulator-5556 install -r ../build/app/outputs/apk/debug/app-debug.apk
adb -s emulator-5556 install -r ../build/app/outputs/apk/androidTest/debug/app-debug-androidTest.apk
adb -s emulator-5556 shell am force-stop com.natively.counter
adb -s emulator-5556 shell am instrument -w -r \
  -e class com.natively.android.SubtitleThemeAcceptanceTest \
  com.natively.counter.test/androidx.test.runner.AndroidJUnitRunner
```

The test restores the original system night mode. Temporary native version logging
was restored byte-for-byte; no production diagnostic logging remains. The separate
fixture/test are intentionally retained for reproducibility, not copied into the
owner's example. No physical devices, iOS simulator or XCTest clone was used.

## Ownership, abstraction and compatibility report

Existing abstractions inspected:
- AppBar Element/plain-Text projection and optional subtitle metric/cache inputs.
- `appBarLabel` / `metricTitle`, host `updateEnvironment` / `liveAppBarTheme`.
- `NativelyAppBar.configure` / `refreshTheme`, retained MaterialToolbar/CTL.
- Existing v15 intrinsic service/cache/JNI codec and detached native fitting factory.

Reason a new abstraction is necessary: none. Both omissions are repaired in the
existing native theme/configuration owner.

Ownership analysis:
- Dart owns optional developer styling, compatible widget identity, constraints
  and structural placement.
- Natively owns projecting that intent, refreshing retained themed native controls
  and supplying current native component configuration to fitting/rendering.
- Android/MDC owns native defaults, internal text layout/caching, placement and
  interaction.

Platform requirement being satisfied: retained native components must use current
themed defaults and current attributed content. Why existing ownership is
insufficient: it is sufficient; two missing updates, not a missing scheduler or
ownership layer, caused the defects. No new lifecycle or coordination contract.

Flutter API verified: existing complete AppBar parameter classification reused;
no public parameter or constructor changed. Flutter baseline: pinned 3.47.2.
Intentional deviations: shared subtitle and dual Android alignment remain approved
Natively extensions; no portable line-count or exact-platform appearance promise.

## Remaining limits

Fresh results are API-37 Android emulator/debug only. No physical-device timing,
older Android/iOS execution, fresh generated project, comprehensive accessibility,
large-font rendered matrix, crowded/open-overflow or search-coexistence acceptance.
Existing iOS/scroll-under/capability/golden suites are historical evidence reused
where unchanged. Search remains Proposed. Overall AppBar and Phase 15 remain open.

### Final preservation check

The requested before/after SHA-256 values match exactly:

| File | Before and after SHA-256 |
| --- | --- |
| `examples/counter/lib/icon_button.dart` | `e197e5b48e99f3fac7abea1a0d1597612a6333cec5655ee3339a354fe4a193a0` |
| `examples/counter/ios/Runner.xcodeproj/project.pbxproj` | `3a52ef51eadd37f7061aa5ef45c3cf4c692346dda24f7761f5a6f23d99a09eb8` |

No external change to either protected file was detected. Temporary measurement
logging source matches its byte backup. Index remains empty; unrelated pre-existing
changes remain in the checkout. `git diff --check` passes. Only the task-started
Fold emulator was stopped after validation; no AVD or user artifact was deleted.
