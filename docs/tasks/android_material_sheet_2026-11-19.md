# Android Material sheet surface and edge-to-edge correction

Historical first-pass record. The owner's subsequent stock-dialog ownership and
editor-contrast requirements supersede the custom-wrapper implementation below;
see [follow-up](android_material_sheet_2026-11-19_followup.md).

Status: scoped Android host correction implemented and verified; no commit or push.
This does not close Phase 14 or claim complete editor dark-theme acceptance.

## Cause and native contract

`NativelySheetFragment` constructed `BottomSheetBehavior(context, null)` on a
white FrameLayout under `Theme_Translucent_NoTitleBar`. MDC 1.14's constructor
reads shape/tint/elevation/max-width from the supplied attributes; a null
attribute set does not select the modal view's `bottomSheetStyle`. The route
also painted the ordinary activity background over its presentation parent.
The dialog did not opt into edge-to-edge.

The official [MDC 1.14 bottom-sheet documentation](https://github.com/material-components/material-components-android/blob/1.14.0/docs/components/BottomSheet.md)
links the owner's [M3 design reference](https://m3.material.io/components/bottom-sheets/overview).
The exact dependency uses `Widget.Material3.BottomSheet.Modal` under the
Expressive theme; there is no separately selected Expressive sheet renderer.
Its native surface is surfaceContainerLow, its top shape uses the extra-large
corner token, and its maximum width is the Material resource. The optional drag
handle is not automatically supplied by BottomSheetDialog and is not added here.
Values are resolved from native styles, not duplicated as Natively constants.
Sources: [behavior](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/bottomsheet/BottomSheetBehavior.java),
[styles](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/bottomsheet/res/values/styles.xml),
[dialog](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/bottomsheet/BottomSheetDialog.java).

The named owner recording was not found in Desktop, Downloads, Movies or the
Spotlight filename query. No claim of reviewing that recording is made.

## Ownership and scope

Owning module: Android native presentation host.

Existing abstractions inspected:
- NativelySheetFragment: approved modal scrim, outside target and single Back forwarding owner.
- Material BottomSheetBehavior: surface, shape, native motion and terminal hidden state.
- NativelyRouteFragment: clipped route viewport, preparation and ordinary metrics publication.
- NativelyAndroidHost.sampleEnvironment: dialog-local system/IME overlap.
- Scaffold, SafeArea and NativeApp's explicit Theme tokens: content avoidance and optional app colors.

Reason a new abstraction is necessary:
- None. A styled Android layout resource configures the existing native sheet.
  Added example/test classes are acceptance fixtures, not framework abstractions.

Ownership analysis:
- Dart owns: route state, application layout, explicit colors and SafeArea/Scaffold inset consumption.
- Natively owns: modal window/scrim, metrics conversion, route binding and existing transaction observations.
- Native platform owns: Material surface/shape/elevation/width, dragging, hiding,
  predictive visuals and IME/system-bar information.
Platform requirement being satisfied: configure the native component using its
documented styled attributes and allow full-window drawing while preserving
usable route content through existing inset consumers.
Why existing ownership is insufficient: ownership is sufficient; configuration
bypassed it. No new synchronization, motion, transaction or navigation machinery.

ADR-0023's approved Material composition and clipped viewport clarification remain
the authority. The stock dialog is an independent test reference, not a replacement
for Natively's admitted scrim/Back composition. ABI, public API and iOS are unchanged.

## Change

- Resolve the app's bottomSheetDialogTheme and inflate the actual sheet with
  bottomSheetStyle, allowing Material to install its drawable and behavior.
- Clip children to that native outline and leave the sheet's route background
  transparent. Explicit Dart backgrounds remain authoritative content.
- Configure the dialog edge-to-edge with transparent system bars (an opaque black
  navigation bar before API 26 preserves contrast with white-only icons). Native sheet
  padding/margins do not consume system insets; existing route media does so once.
- Resolve current native surface and dim tokens on configuration change without
  replacing the drawable, behavior, route or editor. Set system-bar icon appearance
  for the current surface.
- Preserve native hidden settlement, outside dismissal, predictive forwarding,
  staged reconciliation and release paths.

Flutter API verified: no Flutter-like class/constructor/property changed.
Flutter baseline: existing 3.47.2 / Dart 3.13.2 classification unchanged.
Intentional deviations: native Material presentation remains intentional; this is
not Flutter pixel equivalence. No new deferred or not-admitted public API.

## Validation

The new surface assertion failed before production changes with
`Material must own the sheet surface`.

- 51 focused unit tests passed: 45 page-navigation, 3 transaction, and 3 appearance
  tests. Independent BottomSheetDialog comparisons cover light/dark surface, shape,
  elevation and maximum width on API 34, plus API 24 legacy navigation-bar contrast.
  The API 24 simulated inflater did not retain XML clipToOutline; explicitly setting
  the same view property makes the clipping contract testable on that runtime too.
- Three device integration tests passed on the already-running emulator-5556,
  API 37, folded Pixel Fold (1080 x 2424). No device was created or booted.
  The public fixture checked actual stock Material color/corner/width, full-window
  geometry, SafeArea clearance, keyboard appearance/avoidance, Back hiding the IME
  first, retained editor text and native identity through light/dark/light, and
  programmatic, outside-tap, drag and system-Back dismissal.
- The two existing Phase 14 runtime tests passed: presenter attachment/visibility
  and predictive Back cancellation/commit. The presenter test now compares against
  its independently captured pixel and the stock native dim token, replacing old
  assumptions of a white presenter and fixed 60% scrim. Identity assertions remain.
- Observed geometry: window 1080 x 2424, initial sheet top 607, native top corner
  68 physical pixels, navigation inset 59, action bottom 2326. With the keyboard,
  the action bottom was 1566 above the keyboard top 1604.
- Dart analysis and git diff whitespace checks passed. Android app and test APK
  builds passed. Native motion remains owned by Material; duplicate dialog-window
  animations are disabled so they cannot animate the host scrim or add another exit.

Reproduction: build the counter app with `-Ptarget=lib/android_sheet_appearance_main.dart`
and run `NativelySheetRuntimeTest` with instrumentation argument `sheetAppearance=true`
from light mode. The Phase 14 tests use `lib/navigation_sheet_main.dart` and arguments
`mountedSheetPresenter=true` / `mountedSheetPredictive=true`.

Normal framework fixture: `examples/counter/lib/android_sheet_appearance_main.dart`.
It uses NativeApp, Router/NativeRoute.sheet, Scaffold, SafeArea, TextField and TextButton,
with a visible dismissal count and route-local safe/keyboard inset labels.

## Limitations and cleanup

Light/dark sheet surfaces, corners and system bars were visually inspected. The
editor hint/underline has poor contrast after a live dark-mode switch, although
typed text and native editor identity survive. This is a separately observed
content-theme issue; its baseline cause was not established here. No claim of full
editor dark-theme correctness is made, and no Chat workaround was added.

Older-OS physical/emulator rendering, large-screen width rendering, TalkBack spoken
behavior and the owner's missing recording were not verified. API 24 unit evidence
does not replace a device check. No new deferred/not-admitted public API is introduced.

Compact screenshots and passing test summaries are under
`android_material_sheet_2026-11-19/evidence/`. No traces, recordings or memory dumps
were created. Disposable screenshot copies and downloaded reference sources are
removed after export; normal counter build products are retained for reproduction.
No Chat files were edited by this task. Concurrent changes are preserved.
The emulator was restored to light mode and no instrumentation/recording process
remained active at handoff. The installed counter fixture remains available.
