# AppBar native menus — current task ledger

Owner approved Compose mapping/build on 2026-11-03 and MenuAnchor **D1–D4** on 2026-11-04. D5 is not approved. Branch remains `phase/15-theme-adaptive-design`, inspected HEAD `f98b218b2deb5e50b9140cb88ce71763717ddd91`. No branch switch, staging, commits or pushes.

- [Current accepted ADR-0047](../../adr/0047-appbar-application-native-menus.md)
- [Current MenuAnchor examples](proposed-api.md)
- [Implementation, evidence, inventory and remaining acceptance](implementation/README.md)
- [Complete pinned API classification](api-compatibility-review-2026-11-04/menu-anchor-surface.md), with historical [baseline audit](api-compatibility-review-2026-11-04/baseline-audit.md)
- [Approved exact D1–D4 amendment](api-compatibility-review-2026-11-04/menu-anchor-adr-proposal.md) and [two native mapping decisions](api-compatibility-review-2026-11-04/two-decisions.md)
- [Completed Compose assessment](../app_bar_native_menu_compose_assessment_2026-11-03/README.md)

Ordinary buttons have **no nativeMenu parameter or internal configuration input**. Null onPressed disables them. MenuAnchor owns declarations, association and current callback validation; native components own presentation. Android automatic overflow remains AppCompat. UIKit earlier-runtime/overflow uses a native wrapper with an extra activation.

The original api-audit.md, proposal checks, pre-MenuAnchor test archive and implementation/history are **historical**; any obsolete NativeMenu examples there are not executable/current API. The current signature/classification document supersedes them. Existing valid native presenter/reference evidence is reused with provenance, not represented as replacement-API acceptance.

Actual older-iOS16–17.3 application acceptance remains a hard gate; no authorized installed runtime is available. Phase15 stays open. Protect Counter Dart, sample application, Xcode and unrelated/concurrent changes. Only the required Counter Android build configuration and exhaustive test encoder case are task changes.
