# Android Native Host

The Android native host maps platform-neutral mutations into real Android View objects via C/C++ FFI and JNI.

## Ownership

Per `docs/NATIVE_HOSTS.md` and `docs/FFI_ABI.md`:

- C/C++ native shim interfacing with Dart FFI
- JNI bridging between native C++ and JVM Kotlin/Java host
- Host Activity/View lifecycle management
- Native object registry: `NodeId -> View` / `PlatformObject`
- Android View control creation (`TextView`, `Button`, `EditText`, `Switch`, `ImageView`, `ScrollView`, `RecyclerView`)
- Density conversion from Dart logical units to device pixels
- Property application (text, color, state)
- Intrinsic leaf measurement (e.g. `TextView` size with exact font/weight/metrics)
- Native event listener dispatch through JNI to Dart function pointer
- Hot restart host reset: `natively_reset()` clears node registrations and resets hierarchy

## Non-responsibilities

The Android host does NOT own:

- Structural layout algorithms (Row, Column, Flex, Padding, Align, Stack, SizedBox are Dart-owned per ADR-0001)
- Element lifecycle or Widget reconciliation
- Flutter-like constraint propagation
- LinearLayout or ConstraintLayout as a replacement for Natively structural layout
