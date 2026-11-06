# Native application captures

All images are actual production-host application captures, resized proportionally
to at most1000 pixels with sips. Full originals/attachment manifests remain in the
external xcresults; no visual elements were added or removed. Date:4 November2026.

| Files | Source / inspected meaning |
| --- | --- |
| ios26-body-avatar-root.png, ios26-body-avatar-deep.png, ios26-owners-removed.png | input-26-owned-subtree.xcresult, testBodyHierarchy. Native body-avatar root/two-level menu and successful single-subtree removal after RTL/text-scale1.8. |
| ios27-body-avatar-root.png, ios27-body-avatar-deep.png, ios27-owners-removed.png | input-27-owned-subtree.xcresult, same flow. Avatar is live Dart composition hosted inside the actual native button. |
| ios27-light-controls-idle.png, ios27-dark-controls-idle.png | Same run, local NativeApp palette/control configuration before/after themeMode change. OS-native environment remains dark; these do not establish OS-light acceptance. |
| ios27-rtl-large-avatar-root.png | Same run, RTL/text-scale1.8 and changed live badge B1. Narrow/screen-edge matrix remains open. |
| ios27-body-only-before-scroll.png, ios27-body-only-clipped.png, ios27-body-only-revealed-menu.png | input-27-body-only.xcresult, no AppBar. Actual scroll concealment and revealed-avatar opening. The final input-27-hidden repeat additionally checks a refused clipped-anchor controller request; these earlier images do not themselves prove that assertion. |
| ios27-reopened-checked.png, ios27-empty-branch-disabled.png | input-27-reopen.xcresult. Inspected native checkmark after reopening, and emptied Options branch disabled while Profile stays enabled. Root observation remains1 while navigating children. |
| ios27-native-transitions.mp4 | Source ios27-owned-menu-transitions.mov, seconds2–20. AVFoundation medium-quality export only. Actual UIKit root opening, nested navigation, selection and dismissal. Inspected source contact frames. No matched independent body-reference motion claim. |
| android-idle-after-glyph-fix.png | Final generated APK installed on emulator5554 before qemu crash. Idle body icon/text/avatar; does not display corrected submenu arrow. |
| android-root-before-glyph-fix.png | Earlier application root menu with wrong legacy alarm glyph in the submenu affordance. Preserved negative evidence; not final visual acceptance. Corrected pinned chevron is build-tested, but runtime reinspection is blocked. |

The light local menu/control configuration can contrast poorly with the existing
dark native toolbar/background. The framework's NativeApp theme contract does not
change the OS-global style. No claim is made that this mixed-environment fixture
establishes complete light/dark contrast acceptance. Independent matched native
body-menu/reference sizing and transition comparisons remain open.

Existing independent Expressive component captures are in
[the probe ledger](../../evidence/README.md). They are not Natively screenshots.
