# Older-iOS direct-opening boundary — 5 November 2026

Status: **unresolved; no production mapping change**. This is a narrow follow-up to
the commit review, not a new admission or approval. F1 remains rejected. The owner
has declined provision/download of an older runtime; no access request is repeated.

## Exact conflict

`NativelyMeasurementHost.swift:2059–2062` reports menu protocol3 on iOS16+.
`NativelyIosHost.swift:6901–6916` uses direct UIButton primary action from17.4,
otherwise UIEditMenuInteraction. Its delegate at6950–6960 returns a non-inline
wrapper containing application rows. Opening that wrapper takes another activation.
That is a concrete conflict with ADR-0047's accepted visible-trigger direct-opening
contract, independent of whether its older-runtime implementation happens to work.
The existing implementation is preserved, not endorsed as a compliant fallback.

The current protocol number cannot repair the native limitation. Silently changing
the number, rejecting essential actions, raising the OS floor or documenting a new
no-op would change the accepted contract, not resolve this finding.

## Public-native alternatives examined

Fresh read-only inspection used the installed iPhoneSimulator27.1 public UIKit
headers, alongside the existing independent probes. Availability annotations show
declared API boundaries; they are not execution evidence on iOS16–17.3.

| Candidate | Public capability | Consequence for the accepted contract |
| --- | --- | --- |
| UIButton / UIControl primary action | `UIControl.h:116` declares `performPrimaryAction` from17.4. | Existing direct path fits explicit callback intent; it is unavailable on16–17.3. No back-deployment claim is made. |
| UIButton automatic primary menu | `UIControl.h:139`, iOS14+, `showsMenuAsPrimaryAction`; UIKit opens on native activation. | Does not wait for the ordinary Dart callback's explicit open/decline decision and supplies no older imperative opener for an arbitrary later controller request. Enabling this permanently changes callback authority. |
| UIBarButtonItem menu | Public menu association supports UIKit-owned automatic activation. | No corresponding older public imperative opener was established in the completed toolbar assessment. Replacing ordinary mapping or relying on automatic activation does not implement callback-controlled opening. |
| UIContextMenuInteraction | `UIContextMenuInteraction.h:32–75` exposes creation, location, update of an already-visible menu and dismissal. | No public imperative presentation method in the inspected API. `updateVisibleMenu` expressly does nothing before presentation. Native long-press initiation would change the required activation contract. |
| UIEditMenuInteraction, flat/inline rows | `UIEditMenuInteraction.h:49–94`, iOS16+, exposes present/dismiss/reload/position. Configuration exposes source point and arrow direction, not a vertical-menu-style switch. | Can satisfy explicit direct presentation, but existing26.4 flat/inline probes did not display the required checks/icons. There is no verified public configuration restoring these essential row semantics. This is empirical evidence on26.4, **not proof of identical failure on16–17.3**. |
| UIEditMenuInteraction wrapper | Existing independent probe preserves vertical checked/icon/disabled rows inside a submenu. | Extra activation is rejected. Not proposed again. |
| UIAlertController action sheet | `UIAlertController.h:32–43` gives public action title, style, enabled flag and handler. | Public actions lack menu image/check-state/recursive-UIMenu properties. It is not a faithful alternative for the admitted declarations. Encoding state into labels or sequential sheets would change semantics/interaction. |
| Custom table/popover; synthetic activation | Could construct another interaction implementation or invoke synthetic input. | Outside authorization and native menu ownership. Not investigated or implemented. |

No examined public mapping has been established to satisfy **all** requirements on
16–17.3. This is a bounded negative result, not a claim that every conceivable
UIKit composition has been proved impossible. No implementation-ready alternative
or approval-ready compatible architecture was found. A proposal to retain the
wrapper would simply repeat rejected F1; a proposal to drop checks/icons or callback
authority would contradict the current request. Neither is offered for approval.

If a concrete public direct-opening alternative is identified later, its exact
opening/closing/observation, row-state and live-anchor mapping must be proposed and
validated before replacing the current path. Until then P1 remains a blocker under
the current ADR; experimental labeling does not waive it.

## Evidence and availability

Re-inspected existing native26.4 images (not fresh captures or older-runtime proof):

- [Flat large commands](../../api-compatibility-review-2026-11-04/two-decisions-probe/images/uikit-flat-large.png).
- [Inline large commands](../../api-compatibility-review-2026-11-04/two-decisions-probe/images/uikit-inline-large.png).
- [Wrapper rows](../../api-compatibility-review-2026-11-04/two-decisions-probe/images/uikit-overflow-rows.png).

The flat/inline images show horizontal text commands without the checked/icon row
presentation; wrapper rows show the native vertical row treatment, including checks,
icons and disabled Export. These images motivate the limitation; they do not show a
compliant solution. Full source, logs and original hashes remain in the probe manifest.

Fresh `xcrun simctl list runtimes` inspection found only26.4,27.0,27.1. No device was
created or operated. Actual16–17.3 execution requires an existing authorized target
and compatible Xcode/runtime. That prerequisite is unavailable by owner decision.
The previously authorized iOS18 XS does not establish this boundary; it was not
operated in this continuation. Forced newer-runtime fallback and deployment-target
compilation remain supplemental only.

Official references (read with the installed public SDK declarations):

- [UIControl.performPrimaryAction](https://developer.apple.com/documentation/uikit/uicontrol/performprimaryaction()).
- [UIContextMenuInteraction](https://developer.apple.com/documentation/uikit/uicontextmenuinteraction).
- [UIEditMenuInteraction](https://developer.apple.com/documentation/uikit/uieditmenuinteraction).
- [UIKit menus, WWDC2020](https://developer.apple.com/videos/play/wwdc2020/10052/).

The three documentation pages expose JavaScript shells to the available text
reader. Exact method/availability findings above were verified in the installed
public headers; no claim depends on extracting unavailable page text. Native design
guidance and generic menu availability do not establish an imperative opener.
