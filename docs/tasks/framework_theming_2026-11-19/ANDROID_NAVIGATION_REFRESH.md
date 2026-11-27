# Retained Android navigation appearance refresh

19 November 2026. Scoped fix; the broader semantic-theme consumer matrix remains
unfinished. No geometry, inset, navigation-selection, or destination API change.

## Finding and correction

The Activity handles uiMode changes without recreation. Retained navigation
controls did not refresh their resolved Material appearance. Reusing their old
DayNight ContextThemeWrapper also reused its original light/dark parent.

Both existing navigation wrappers now consume Android's onConfigurationChanged
callback and resolve a fresh Material3Expressive reference in the current
configuration (or the explicit palette brightness). They copy native paint
through public setters, retaining the BottomNavigationView, menu items, selection,
and background drawable. MaterialShapeDrawable.fillColor and its native elevation
overlay must be refreshed: default backgroundTintList is null on this runtime.
Palette clearing restores current native defaults rather than creation-time ones.

Existing abstractions inspected:
- NativelyNavigationBar and NativelyTabShell retained native controls.
- NativelyThemePalette native appearance projection.
- NativelyAndroidHost's existing fresh-context AppBar/text refresh.
- BottomNavigationView public paint setters and MaterialShapeDrawable fill/overlay.

Reason a new abstraction is necessary:
- None; the existing owners handle the update. The new runtime test is evidence,
  not a new production owner or synchronization mechanism.

Ownership analysis:
- Dart owns an optional immutable explicit palette.
- Natively owns mapping that palette and refreshing retained paint defaults.
- Native platform owns configuration delivery, rendering, item states and selection.

Platform requirement being satisfied: Android delivers a configuration change to
retained Views when an Activity handles uiMode itself. Defaults resolved at creation
must be refreshed by their existing owner. Why existing ownership is insufficient:
these two wrappers had no configuration refresh. No navigation coordination was
added. UiModeManager.setNightMode is a public system-wide switch on API24:
https://developer.android.com/reference/android/app/UiModeManager#setNightMode(int)

## Evidence

Existing NativelyAvatarApi24 emulator, emulator-5554, Android API24; Material
Components 1.14.0; counter debug instrumentation, 20:29 local time. No new device.
One retained standalone NativelyNavigationBar was attached to the Activity and
real system appearance was changed with UiModeManager, without relaunching it.

`NavigationThemeRuntimeTest.retainedBarTracksSystemAppearanceAndClearsPalette`
passed, comparing a separately constructed native Material control in each current
configuration. Checked ordinary/selected/disabled/pressed color-state queries,
indicator, ripple, background fill and rendered background pixel, retained menu
item/background identity and selected item 2.

| Transition | Rendered surface ARGB | Ordinary icon ARGB | Selected item |
| --- | --- | --- | --- |
| Dark initial | ff211f26 | ffcac4d0 | 2 |
| Light | fff3edf7 | ff49454f | 2 |
| Dark again | ff211f26 | ffcac4d0 | 2 |
| Explicit light palette through light and dark | explicit ffb2dfdb tint retained | explicit checked ff00332b retained | 2 |
| Clear in dark | ff211f26 | ffcac4d0 | 2 |
| Light after clearing | fff3edf7 | ff49454f | 2 |

The first runtime test checked nullable tint lists but omitted drawable fill;
it was insufficient evidence for surface refresh. The final run above includes
both native fill and rendered surface comparison. Seven focused Android unit tests
also pass. Paired shell uses the same refresh but this runtime test exercises the
standalone control that exhibited the reported defect; it does not establish
paired-shell navigation acceptance or public Dart palette capability admission.

Reproduction (existing approved device only; global appearance changes):

```sh
cd examples/counter/android
./gradlew :app:assembleDebug :app:assembleDebugAndroidTest
adb -s emulator-5554 install -r ../build/app/outputs/apk/debug/app-debug.apk
adb -s emulator-5554 install -r ../build/app/outputs/apk/androidTest/debug/app-debug-androidTest.apk
adb -s emulator-5554 shell am instrument -w -r -e navigationTheme true \
  -e class com.natively.android.NavigationThemeRuntimeTest \
  com.natively.counter.test/androidx.test.runner.AndroidJUnitRunner
```

Original ui_night_mode=1 was restored in finally and verified afterward. No trace,
screen recording, or screenshot was created. Test-owned view was removed; no
measurement loop remains. The ordinary counter build remains part of ongoing theme
work; raw console logs are disposable under /tmp/natively-theme-probe.
