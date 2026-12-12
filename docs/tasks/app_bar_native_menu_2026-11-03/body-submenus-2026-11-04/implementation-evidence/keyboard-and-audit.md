# Bounded iOS audit and Escape comparison

Existing authorized iOS27.0 simulator, no accessibility/keyboard settings changed.
Public XCTest declarations were verified in the installed XCUIAutomation framework:
XCUIApplication.performAccessibilityAudit(for:issueHandler:) (iOS17+) and
XCUIElement.typeKey(_:modifierFlags:), XCUIKeyboardKeyEscape.

## Passing audit

`testBodyAccessibilityDescriptionsAndTraits` passes
performAccessibilityAudit(for:[.sufficientElementDescription,.trait]) on the
body-only application's idle icon/text/avatar controls and on the two-level native
submenu. It then selects Show Completed and observes one current callback/check
update. No issues were filtered or ignored. This does not test contrast, hit-region,
Dynamic Type, VoiceOver speech/order/activation or focus restoration.
Source:ControlTests.swift.txt; log:logs/input-27-ax.log.txt; full result:
`/Users/binemmanuel/.codex/tmp/natively-body-menu-20261104/input-27-ax.xcresult`.

## Failed application Escape expectation

`testBodyKeyboardEscape` opens the actual body menu and sends
app.typeKey(.escape,modifierFlags:[]). The root stays visible/isOpen1; expected root
dismissal assertions fail. Later child-navigation steps cascade from that failed
precondition and are not independent evidence. Original assertions remain in the
driver; log:logs/input-27-key.log.txt, result:input-27-key.xcresult externally.

## Independent native comparison

[UIKit-keyboard-reference.swift.txt](UIKit-keyboard-reference.swift.txt) has no
Natively imports. Two actual UIButton.system controls use Configuration.glass,
medium buttonSize, ellipsis image and nested UIMenu/UIAction with the same deep
checked/disabled labels. One callback sets showsMenuAsPrimaryAction=true, calls
performPrimaryAction(), then restores false, matching the essential approved
opening calls. The other is an ordinary automatic native menu button with
showsMenuAsPrimaryAction=true throughout. The reference includes older toolbar
fitting content from the isolated reference harness; only these body controls are
used for the Escape comparison. No matched appearance/geometry claim follows.

`testIndependentUIKitKeyboardEscape` observes, for **both** controls:

```text
INDEPENDENT UIKIT ESC Reference controlled menu remains=true
INDEPENDENT UIKIT ESC Reference automatic menu remains=true
```

Outside input then dismisses each native menu. Log:
logs/input-27-native-key.log.txt; result:input-27-native-key.xcresult externally.
This observational reference test passes, but is **not** a passing Natively
Escape test. It does not distinguish a simulator/input-delivery limitation from
UIKit's behavior in this environment. No Natively-specific defect is established.
Native keyboard interaction remains authoritative; no synthetic Escape dismissal,
focus inference, replay or custom key handler was added.

## Reproduction

Use the isolated Control XCUITest project described in the ledger. Retained
ControlTests.swift.txt includes all three test methods. For the native reference,
also replace only that isolated project's AppDelegate.swift with the retained
reference. Its application bundle ID is dev.natively.bodydriver20261104. The
production body fixture bundle ID is dev.natively.bodymenu. Use an explicit
existing authorized destination and -parallel-testing-enabled NO. Run each with
the ledger's test-without-building command, changing only the test selector and
unique result path. Do not change simulator settings or create devices.
