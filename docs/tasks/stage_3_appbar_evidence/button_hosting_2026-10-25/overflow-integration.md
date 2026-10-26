# Focused custom-view overflow integration — 2026-10-25

## Answer

The proposed `UIBarButtonItem.customView` mapping can remain actionable in
UIKit overflow, **with an explicit `UIBarButtonItemGroup.menuRepresentation`**.
Custom view alone, item title/image/target/action metadata, and item-level
`menuRepresentation` alone did not expose Share in the tested narrow fixture.
An explicit fixed group with a `UIAction` menu representation did. No capacity
allocator or complete-bar admission mechanism is needed for this result.

This is a disposable plain-UIKit mapping probe, not an implemented Natively
projection or validation of all seven constructors. It reuses the earlier
260-point Edit-leading / Share-trailing text-and-image fixture. No broad matrix
was repeated. Source HEAD was c437785 plus the pre-existing working changes.

| Runtime / configuration | Label | Updated disabled/enabled | Current callback | Result |
| --- | --- | --- | --- | --- |
| iOS 26.4, 260-point bar, no Add | Share → Current Share | reflected in native menu | initial +1, updated +10; final count 11 | 1 test passed, 18.974 s |
| iOS 27.0, same bar plus six system Add fillers to force overflow | Share → Current Share | reflected in native menu | initial +1, updated +10; final count 11 | 1 test passed, 21.402 s |

The initial 27.0 run without fillers retained Share visibly, so it failed the
probe's overflow-acquisition assertion; it is **not** a menu-integration failure.
The failed custom mappings on 26.4 justified a standard-item control: standard
Share plus six Add fillers appeared in the menu and invoked its callback
(1 test passed). No other standard comparison was run.

Checks used real XCUITest menu taps, menu accessibility labels and isEnabled,
and callback counts. On update, the item/group and custom button were retained;
title, enabled state and menu action were refreshed. The menu handler invokes the
current callback behavior. Disabled status was read from the actual menu; the
probe did not try to force a disabled action to execute.

## Minimum contract adjustment

Let UIKit decide which actions remain in the bar and which enter overflow.
Replace the proposed all-controls-simultaneously-visible admission requirement
with native overflow admission. Supply a semantic menu representation at the
native item-group boundary, synchronized with the current label, image, enabled
state and callback identity through existing configuration/event paths.
Do not implement aggregate-width allocation, hidden trial publication, capacity
rejection, custom overflow or a new coordination mechanism.

A native overflow entry is a menu action, not the original custom UIButton:
filled/outlined/glass backgrounds, button layout and multi-part label formatting
are not reproduced in the menu. It has a semantic title/image and menu-native
interaction. Long-press, focus and custom-control-specific interaction equivalence
are not established by this check. The amendment must state this presentation
adaptation explicitly; it must not promise identical button visuals in overflow.
Leading/back behavior and action grouping retain their existing contracts; this
probe establishes a single hidden trailing group's menu representation, not
leading overflow, every grouping combination or automatic-back transitions.

## Reproduce / retained evidence

Apply [disposable Control patch](overflow-control-probe.patch) to the restored
Control source. Select ControlTests/testHostedOverflowIntegration on the existing
simulator. The retained patch defaults to the final 27.0 crowded configuration;
remove only `-overflow-crowding` from that test's launch arguments to reproduce
the passing 26.4 narrow case. No fixed fitting cap is used.

- [26.4 passing group trace](overflow264-group.excerpt.log)
- [27.0 passing group trace](overflow27-group.excerpt.log)
- [26.4 custom-only failure](overflow264-custom.excerpt.log)
- [26.4 metadata-only failure](overflow264-metadata.excerpt.log)
- [26.4 item-menu-only failure](overflow264-item-menu.excerpt.log)
- [26.4 standard reference](overflow264-standard.excerpt.log)
- [27.0 attempt without overflow acquisition](overflow27-no-overflow.excerpt.log)

Full build logs and Xcode result bundles are local-only, not Git evidence.
The patch contains the disposable independent UIKit controller and tests, not
production code. Both Control files were restored byte-for-byte (SHA-256):
AppDelegate e30e482f69e1c99b7b98f17076cdc8854458a5bef223a29253978c590c8f295c;
ControlTests 2341dad36210b2b4e1651223e23b80dc4d4776abaa234c91a43153c12b81c556.
Owner example SHA-1 remains a345ac4e9e3f3dc548f158f2535f1a761f33de00.
No simulator was created; no XCTestDevices clones remain. No physical device,
production changes, staging, commit or push. Phase 15 remains open.

Ownership: Dart owns composition, identity and callback configuration; Natively
translates current semantic action data; UIKit owns placement, overflow selection,
menu rendering and interaction. Existing button factory/fitting, bar-item/group
projection and event routing were inspected. No production abstraction was added.
Full hosting implementation/acceptance remains outstanding; the existing pinned
Flutter 3.47.2 audit was reused, with no new compatibility claim.
