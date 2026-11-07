# Overflow follow-up reproduction

See [findings and acceptance](../overflow-followup.md). These are retained diagnostic
sources, not a second production renderer or additional app API.

## Independent native reference

Create a single-module Android application using JDK 17, Gradle 9.3.1 and the
adjacent `reference/build.gradle.kts`. Resolve plugins from Google/Maven Central/
Gradle Plugin Portal and dependencies from Google/Maven Central. Put
`OverflowActivity.java` under `src/main/java/dev/natively/leadingprobe`, the manifest
at `src/main/AndroidManifest.xml`, styles at `src/main/res/values/styles.xml`, and
`OverflowReferenceTest.java` under `src/androidTest/java/dev/natively/leadingprobe`.
Build/install the debug application and androidTest APKs on an emulator.

```sh
adb shell wm size 960x2142
adb shell am instrument -w -r -e class dev.natively.leadingprobe.OverflowReferenceTest dev.natively.leadingprobe.test/androidx.test.runner.AndroidJUnitRunner
adb pull /sdcard/Android/data/dev.natively.leadingprobe/files reference-captures
adb shell wm size reset
```

The test changes system night mode, retains the same Toolbar through the update,
waits for actual configuration delivery and a committed UI frame, and records
native popup-row defaults. This isolates menu appearance; its compact native
reference does not purport to reproduce Natively's expanded title geometry.

## Full Dart application

Create a separate project using this checkout's normal `natively create` command
and replace its generated `lib/main.dart` with `application/main.dart.txt`. Use normal
`natively build apk --debug` so canonical native SDK sources/resources and fonts
are included. Add `OverflowAcceptanceTest.kt` under
`android/app/src/androidTest/kotlin/com/natively/android`; use AndroidX runner 1.6.2
and JUnit 4.13.2. Build/install both APKs, then run each method in a separate
instrumentation invocation:

```sh
adb shell am instrument -w -r -e class 'com.natively.android.OverflowAcceptanceTest#overflowThemeDefaultsExplicitClearingAndInput' com.example.leadingacceptance.test/androidx.test.runner.AndroidJUnitRunner
adb shell am instrument -w -r -e class 'com.natively.android.OverflowAcceptanceTest#coldDarkOverflow' com.example.leadingacceptance.test/androidx.test.runner.AndroidJUnitRunner
adb shell am instrument -w -r -e class 'com.natively.android.OverflowAcceptanceTest#explicitVisibleActionStyleAndClearing' com.example.leadingacceptance.test/androidx.test.runner.AndroidJUnitRunner
```

Adjust only the application/test package if the generated project has another
name. The driver resets viewport and night mode in `finally`; record/restore any
pre-existing emulator configuration when reproducing. Test pointer coordinates
come from the actual visible target's screen location, including popup windows.
Captures wait for UI idle and a hardware frame commit, not an assumed transition
duration. No raw recordings/build products are packaged here.

## Contrast sampling

`contrast-samples.json` records exact opaque flat-surface and core-glyph RGB
samples in the original screenshots, before contact-sheet scaling. The old image
is `../application-overflow-observation.png`. New image sample coordinates include
the 120-pixel status region: background x700…800/y220…250; Save ink x405…525/y255…300.
Old image coordinates subtract 120 from y. Select the modal surface RGB and modal
non-surface core ink RGB; exclude anti-aliased edge blends. Compute sRGB relative
luminance and `(lighter + .05) / (darker + .05)`. New Natively and reference yield
12.574:1; old Save yields 1.055:1. This checks this enabled text/surface pair against
the ordinary 4.5:1 text threshold, not full accessibility certification. Disabled
controls are intentionally dimmed and excluded; explicit application palettes need
their own contrast assessment.

## Source packaging note — 3 November 2026

The linked `.dart.txt` sources preserve the recorded Dart bytes. Copy their
contents to the `.dart` destination when reproducing. Historical manifest entries
retain their original paths and hashes; the [supplementary migration manifest and
validation](../../../dart_analysis_2026-11-03/README.md) explicitly resolve them. Recorded native evidence was
not regenerated.
