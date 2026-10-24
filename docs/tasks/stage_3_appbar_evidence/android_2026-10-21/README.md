# Android IconButton/AppBar public flow — 2026-10-21

Device: `Pixel_9_Pro_Fold` AVD (`emulator-5554`, API 37, 2076×2152 unfolded).
Test: `CounterAcceptanceTest.iconButtonAppBarPublicDemo` with
`-Ptarget=lib/icon_button_app_bar_demo.dart`.

**Product behaviour was correct; the harness had two orchestration defects.**

| File | What it shows |
|---|---|
| `unmodified_failures.txt` | Two unmodified reruns failing at "Removed action cleaned up". |
| `removal_diagnostics.txt` | State-only diagnostics (no added waits). Zero Dart toggle lines, so the callback never ran. The same Toolbar was shown, with three items. `NativelyScrollView` moved from `scrollY` 129 to 134 between the injected DOWN and UP, with no MOVE events. |
| `lazy_sheet_entries.txt` | After the first correction, the flow stopped at "Dismiss sheet". The sheet's lazy ListView materialises rows only up to "Toggle selection". |
| `sheet_lazy_viewport.png` | The sheet at that point (scaled capture). |
| `corrected_passes.txt` | Two consecutive passes after both corrections. |

The temporary diagnostics have been removed from the test and the demo.
