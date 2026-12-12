# E1–E4 change inventory

This is a responsibility/hunk inventory, not ownership of every dirty file in the
shared checkout. Earlier flat-menu changes and unrelated concurrent edits remain.

| Owner/files | E1–E4 changes |
| --- | --- |
| `packages/natively_widgets/lib/src/native_menu.dart` | Restricted SubmenuButton declaration; recursive retained row Elements; current enabled ancestor/leaf authority; body eligibility and menu3 negotiation; hierarchical closeChildren rejection. |
| `packages/natively_widgets/lib/src/text_button.dart`, `native_subtree_host.dart` | Existing configured button/content owners extended to passive body IconButton content; finite constraints, separate preferred/native allocation, body subtree2; generic Button retains its factory. Ordinary callback configuration is unchanged by association. |
| `packages/natively/lib/natively.dart`, `lib/src/ffi_measurement_service.dart` | SubmenuButton export; propagate paired preferred extent through existing measurement service. |
| `packages/natively_layout/lib/src/intrinsic_measurement.dart` | Paired preferred extent validation and measurement-cache identity. |
| `packages/natively_ffi/lib/src/wire/measurement_encoder.dart`, `measurement_decoder.dart`, `transport/ffi_measurement_transport.dart` | NATM/NATR23 encoding, complete response validation and ordered mixed-version exchange. No new ABI symbol/opcode. |
| `native/android/src/main/kotlin/com/natively/android/NativelyNativeMenu.kt` | Strict recursive model; existing Expressive presenter generalized to native root/body bounds; native nested popups, disposal, membership validation and corrected pinned chevron glyph. |
| `NativelyAndroidHost.kt`, `NativelyHostValidation.kt`, `NativelyAppBar.kt`, `NativelyMeasurementHost.kt` in the same native package | Body control registry association/availability, current selection validation, existing subtree/fitting and measurement23. |
| `native/android/src/main/cpp/natively_android_jni.cpp`, `native/android/include/natively_android.h` | Existing capability functions advertise menu3/subtree2; protocol comments. |
| `native/ios/Sources/NativelyIos/NativelyIosHost+Validation.swift`, `NativelyIosHost.swift` | Strict recursive descriptors/native UIMenu; retained body UIButton association and existing R1/presentation/selection owners; corrected body slot attachment preserves actual parent. |
| `NativelyIosHost+AppBarContent.swift`, `NativelyMeasurementHost.swift`, `NativelyScrolling.swift` in the same iOS module | Passive body slots, rectangular native fitting, actual bounds/clipping recheck; no ancestor accessibility cycle. |
| `native/ios/include/natively_ios.h` | Protocol comments for existing symbols/capabilities. |
| Widget menu tests, FFI v23/configured measurement tests, layout cache tests | Current callbacks/removed ancestors, flat compatibility, disabled semantics, finite fitting/capability/strict wire coverage. |
| `native/android/tests/NativeMenuTest.kt`; iOS `NativeMenuTests.swift`, `AppBarSubtreeTests.swift`, `NativelyIosTests.swift` | Recursive native hierarchy/closed validation; body parent/frame/identity/update/removal; independent platform defaults. Existing fitting/background tests retained. |
| ADR-0045/0047, `FFI_ABI.md`, `NATIVE_HOSTS.md`, `SUPPORTED_SURFACE.md`, `ROADMAP.md` | Approval provenance, exact protocol/ownership and experimental status; Phase15 remains open. |
| This task directory | Complete API classification, runnable dedicated fixture, acceptance ledger, failed and passing evidence. |

No new framework dependency, source registration unit, build-template configuration,
compiler requirement or deployment floor is introduced by this extension. The
previous approved Compose integration configuration is reused. Normal generated
Android/iOS builds include the changed shared sources.

Protected Counter Dart, sample app and Xcode project were not edited for E1–E4.
Counter Android and other prior/concurrent diffs are not claimed as this extension.
