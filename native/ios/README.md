# iOS Native Host

The iOS native host maps platform-neutral mutations into real UIKit objects.

## Ownership

Per `docs/NATIVE_HOSTS.md` and `docs/FFI_ABI.md`:

- Host view controller and lifecycle management
- Native object registry: `NodeId -> UIView` / `PlatformObject`
- UIKit control creation (`UILabel`, `UIButton`, `UITextField`, `UISwitch`, `UIImageView`, `UIScrollView`, `UITableView`)
- Applying logical frames to native frames
- Property application (text, color, state)
- Intrinsic leaf measurement (e.g. `UILabel` size with exact font/weight/metrics)
- Native event handling and C function pointer invocation (`@convention(c)`)
- Hot restart host reset: `natively_reset()` clears node registrations and resets hierarchy

## Non-responsibilities

The iOS host does NOT own:

- Structural layout algorithms (Row, Column, Flex, Padding, Align, Stack, SizedBox are Dart-owned per ADR-0001)
- Element lifecycle or Widget reconciliation
- Flutter-like constraint propagation
- Auto Layout as a replacement for Natively structural layout

## Architecture (Phase 4 Vertical Slice)

- **C ABI**: Canonical signatures exported via `@_cdecl` defined in `include/natively_ios.h`.
- **Two-Phase Commit**:
  1. `Phase A`: Decodes and validates buffer structure, node IDs, parent-child relations, and indices.
  2. `Phase B`: Applies validated commands to UIKit on the main thread (`Thread.isMainThread`).
- **Object Registry**: `[UInt64: UIView]` maps `NativeNodeId` to live `UIView` instances. Stable across compatible updates.
- **Event Forwarding**: `UITapGestureRecognizer` bridges native interactions to Dart via registered C callback (`natively_event_dispatcher_t`).

## Building & Testing

### Building the Dynamic Library (macOS/Simulator)
```bash
swift build --package-path native/ios
```
This produces `libNativelyIos.dylib` under `native/ios/.build/arm64-apple-macosx/debug/` for direct Dart FFI integration testing.

### Running Native Host Tests
On macOS:
```bash
swift test --package-path native/ios
```

On iOS Simulator (e.g. iPhone 17):
```bash
xcodebuild test -scheme NativelyIos -destination 'platform=iOS Simulator,name=iPhone 17'
```
