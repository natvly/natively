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
