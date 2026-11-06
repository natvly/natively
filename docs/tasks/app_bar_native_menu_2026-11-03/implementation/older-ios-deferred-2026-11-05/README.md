# P1 continuation: deferred root rows — 5 November 2026

**NOT COMMIT-READY. P1 remains unresolved.** This continuation tested one new
public-native candidate, without modifying production code or the accepted P2/P3
repairs. A root `UIDeferredMenuElement.uncached` does not restore the required
check/icon presentation in a directly presented touch edit menu on the tested
iOS26.4 runtime. This is a bounded negative finding, not proof that every possible
public UIKit composition is impossible, and not execution evidence on16–17.3.

## Exact boundary and candidate

The current source still selects `performPrimaryAction()` for visible17.4+
buttons at `NativelyIosHost.swift:6901–6908`. The older branch at6909–6916 uses
`UIEditMenuInteraction.presentEditMenu(with:)`; its delegate at6950–6960 returns
one non-inline wrapper around the application menu. That wrapper preserves the
vertical rows but introduces the rejected extra activation. Capability3 at
`NativelyMeasurementHost.swift:2059–2062` describes the protocol, not proof that
this runtime mapping satisfies the accepted contract. See the accepted
[P1/P2/P3 resolution](../commit-review-resolution-2026-11-05/README.md) and
[older boundary assessment](../commit-review-resolution-2026-11-05/older-ios-boundary.md).

The unanswered question was narrower than the completed alternatives survey:
**does UIKit resolve a deferred root into a full application menu differently
from identical eager root rows?** The independent native probe compares:

1. Eager root actions.
2. A root uncached deferred element completed immediately.
3. The same element completed once on the next main-queue turn.

All use the same actual UIButton, target rectangle, labels, SF Symbols, `.on`
check state, disabled Export and Account/Profile submenu. The ordinary UIButton
callback explicitly presents the menu or declines. No wrapper, automatic primary
menu, gesture layer, hidden anchor or Natively runtime is linked. The asynchronous
provider is only a disposable test of the public completion API; it is not a
proposed production queue, timer, retry or presentation loop.

Public SDK inspection: UIDeferredMenuElement exists from14; its uncached provider
from15; UIEditMenuInteraction from16. Deferred loading supplies elements, not a
documented presentation-style override. Apple's edit-menu guidance distinguishes
compact touch commands from context-menu presentation under other input conditions.
That guidance explains the observed form; it does not validate missing application
row semantics or authorize weakening ADR-0047.

Official references, read alongside the installed public SDK declarations:

- [UIDeferredMenuElement](https://developer.apple.com/documentation/uikit/uideferredmenuelement).
- [Uncached provider](https://developer.apple.com/documentation/uikit/uideferredmenuelement/uncached%28_%3A%29).
- [UIEditMenuInteraction](https://developer.apple.com/documentation/uikit/uieditmenuinteraction).
- [Apple edit-menu guidance](https://developer.apple.com/design/human-interface-guidelines/edit-menus).

Header and current-host identities are retained in [source-identities.json](source-identities.json).
The documentation was read through Apple's public Markdown endpoints; external
copies are scratch only. No proprietary implementation was inspected or copied.

## Fresh native evidence: independent probe only

Owner explicitly authorized use of the existing26.4 simulator in this chat. Test
target: iPhone17ProMax, `21D1D23A-4F67-45D6-8002-4522F9BC3403`, iOS26.4/23E244,
Xcode27.1/27A9275, SDK27.1. No new target/clone was created. iOS27 was left alone;
Counter files/settings and physical devices were untouched. The probe ran in the
simulator's existing dark appearance, without changing appearance or input settings.

| Required semantic | Actual observation | Classification |
| --- | --- | --- |
| One activation, explicit callback authorization | Trigger tap calls ordinary callback once, then presents directly; decline calls callback once and never resolves/presents a menu. | Demonstrated in independent native probe, not Natively integration. |
| Checked state and supported root icons | All three modes render horizontal Completed / Export / Account, without the supplied checkmark or icons. Same result after checked=true becomes false. | Candidate fails the required row presentation. |
| Disabled row activation | Export is dimmed. Supplemental immediate-provider test taps it; menu remains, selected count stays0 and disabled handler never logs. | Actual native input passed. |
| Disabled accessibility/tool exposure | Root Export `XCUIElement.isEnabled` reports true in all three modes. | Three retained diagnostic failures in independent UIKit; cannot attribute to Natively or claim AX acceptance. |
| Selection, dismissal and reopening | Completed handler fires once, toggles true→false; matching dismissal completes. Explicit reopening resolves provider again; second presentation/dismissal completes. | Demonstrated, with native callback/completion trace. |
| Application submenu | Account opens native vertical Profile row, including its supplied icon; Profile selection dismisses. | Demonstrated; choosing a declared submenu is distinct from adding a wrapper before application rows. |
| Current callback replacement, owner removal and stale completion protection | Probe does not exercise Natively's validators or retained owners. | Existing evidence reused; no new mapping claim. |
| AppBar leading/actions, live avatars, fitting and retained State/native identity | Probe deliberately tests only the root presentation boundary, with a body UIButton. | Not demonstrated for this candidate; integration was not attempted after its required row semantics failed. |
| Older runtime and accessibility acceptance | Only26.4 executed; no VoiceOver/keyboard acceptance run. | Remain unverified separately. |

Inspected original full-frame captures, without generated mockups or image edits:

| Matched root | Selection/update and interaction |
| --- | --- |
| [Eager](images/eager-root.png) | [Declined callback, no menu](images/declined.png) |
| [Immediate deferred](images/deferred-immediate-root.png) | [Reopened after check changes](images/deferred-immediate-reopened.png) |
| [Asynchronous deferred](images/deferred-async-root.png) | [Native submenu](images/deferred-immediate-submenu.png), [dismissed](images/deferred-immediate-dismissed.png) |

[Image provenance](image-provenance.json) identifies original XCTest attachments
and hashes. Raw recordings and result bundles remain external; their locations
and selected raw-file hashes are in [external-artifacts.json](external-artifacts.json).
Settled images establish the row-form failure. Timestamped native transitions and
XCTest input are retained in [native-trace.txt](native-trace.txt) and the native
logs; no animation-fidelity or production visual-acceptance claim is made.

Selected final immediate-provider sequence, epoch seconds, from the native trace:

| Event | Timestamp |
| --- | --- |
| Explicit authorized trigger callback |1793871361.687890 |
| Provider completes |1793871361.700513 |
| willPresent / presentation completion |1793871361.719398 /1793871362.124443 |
| Disabled Export tap |Between presentation and Completed selection; XCTest log, no disabled-handler invocation. |
| Completed selection, current handler1 |1793871364.688294 |
| willDismiss / dismissal completion |1793871364.688923 /1793871365.152061 |
| Fresh authorized callback, provider completes |1793871365.471040 /1793871365.472481 |
| Second presentation completion |1793871365.875276 |
| Profile selection |1793871369.896439 |
| Second dismissal completion |1793871371.496908 |

The async case resolves after willPresent but before presentation completion;
willPresent alone must not be interpreted as completed deferred content loading.
The probe logs counters, not a production MenuController implementation.

## Failures, reproduction and independent checks

The diagnostic run is **not green**: [summary](diagnostic-summary.json),
[source](probe/ControlTests-disabled-ax-diagnostic.swift.txt),
[log](logs/native-disabled-ax-diagnostic.log.txt): three failed `isEnabled` assertions,
decline passed. These assertions remain preserved; none was removed from production
tests. A separate [actual disabled-input test](probe/ControlTests.swift.txt) passed
1/1 for the immediate provider: [summary](input-summary.json),
[log](logs/native-disabled-input.log.txt). Its Export tap verifies behavior rather than
relabeling the failed AX assertion as a pass. Eager/async disabled activation was
not separately tapped in this final supplemental run.

Earlier disposable-fixture failures are retained externally with hashes: explicit
Swift self-capture compile error, then a root query using `.buttons` instead of
UIKit's exposed `.menuItems` (three failures, decline passed). Correcting those
probe errors enabled the later evidence; they are not Natively defects. Both
historical test sources remain in `probe/`. Current XCTest libraries also produce
17.0-linkage warnings against the probe's16.0 deployment setting, and the legacy
probe AppDelegate produces a UIScene warning. A deployment setting does not turn
this toolchain/run into16.x acceptance.

The independent project template was reused from the existing native reference;
only a separate scratch project was changed. Retained sources/project/scheme are
text evidence, never registered in production. [reproduce.sh](reproduce.sh)
materializes them into a new external output directory and targets only an
explicitly supplied existing, authorized simulator; parallel testing is disabled.
`diagnostic` is expected to reproduce the native AX failures; `input` runs the
separate immediate-provider activation test. Do not run on another task's occupied
target or create/download a device to reproduce this evidence.

Fresh independent checks of the unchanged framework snapshot:

| Check | Result |
| --- | --- |
| Menu/button/navigation-authority Dart tests |214 passed, including42 menu tests; do not add these totals together. |
| MenuActive/body-subtree transport tests |4 passed. |
| Menu test analysis |No issues. |
| Output-only Dart formatting |1 file,0 changes. |
| Accepted P2/P3 verifier |60 historical entries,4 explicit revisions,55 unchanged probe entries;21 repairs byte-reversible;91 retained/447 raw acceptance hashes match. |

Logs are retained in `logs/`; the exact package-local commands are in the accepted
[resolution report](../commit-review-resolution-2026-11-05/README.md#validation-and-remaining-gates).
The two retained native logs have only trailing line whitespace removed; original
external logs/hashes are preserved. [Log provenance](log-provenance.json) records
both identities and the exact normalization.
New evidence whitespace, manifests, links and initial-checkout fingerprints are
checked separately by [verify.rb](verify.rb). See [integrity.json](integrity.json).
The initial evidence-wrapper inventory/placeholder errors and their correction
are preserved in [verification-notes.txt](verification-notes.txt), separately from
native/test failures. Logs use `.log.txt` under the owner's existing ignore policy;
no ignore rule was edited.

Read-only evidence verification, without operating a device:

```sh
ruby docs/tasks/app_bar_native_menu_2026-11-03/implementation/older-ios-deferred-2026-11-05/verify.rb --external
```

Reused, not repeated: the **five eligible cross-page overlap sequences** and
accepted Android keyboard comparison in
[eligible-overlap-keyboard.md](../remaining-acceptance-2026-11-05/eligible-overlap-keyboard.md),
existing modern application input and fitting/tonal/background/contrast/positioning/
R1/R2/live-avatar regressions, and unchanged prior native builds. Automatic
overflow is a separate accepted entry path; its wrapper behavior does not establish
compliance for a visible older-runtime button. No automatic-overflow implementation
or evidence was changed.

The concurrent Android same-host extraction matches the accepted
[dependency inventory](../commit-review-resolution-2026-11-05/android-dependency-inventory.json),
as freshly checked by [the accepted verifier result](reused-evidence-verification.json).
It remains another task's dependency; this continuation did not rewrite it or
validate a hypothetical isolated commit/export. Current green Dart checks do not
prove an eventual isolated menu snapshot with that dependency removed.

## Ownership and disposition

Existing abstractions inspected:

- MenuAnchor/MenuController, current declaration/callback validation and native events.
- Existing retained UIButton/AppBar/body association and menu presentation record.
- UIEditMenuInteraction explicit presentation/delegates and prior eager/inline probes.
- Existing independent UIKit probe project and source/acceptance inventories.

Reason a new abstraction is necessary: none in production. The only new native
class is disposable probe evidence isolating deferred root resolution; it does not
become a framework renderer, owner or coordination mechanism.

Ownership analysis:

- Dart owns: application open/decline intent, declarations, checked state and callbacks.
- Natively owns: association/validation, current callback authority, retained identity
  and matching native lifecycle observation through existing owners.
- Native platform owns: rendering, placement, input, focus, animation and dismissal.
- Platform requirement being satisfied: a public imperative presenter must preserve
  admitted application rows after callback authorization.
- Why existing ownership is insufficient: ownership is not the defect; the older
  chosen presenter's direct root treatment has no verified complete row mapping.

No compliant correction or approval-ready architectural change was established.
No production fix, production regression-before/after claim, API/capability/floor
change, action omission or new no-op is introduced. F1 remains rejected/closed;
F2 is not implemented. No rejected trade-off is reoffered for approval.

The precise open question is a **public16–17.3 explicit presentation path or
configuration that preserves root application checks/icons and recursive rows
under touch after open/decline authorization**, without another activation or
synthetic input. Progress requires concrete public API documentation or a native
reproducer establishing that combination. Deferred loading alone is now tested
and supplies no such evidence. Further broad alternatives research is stopped.

Actual16–17.3 execution is a separate requirement even if a mapping is later
established. No eligible runtime is installed; the owner refuses its provision or
download, and no repeated access request is made. iOS18/modern forced-fallback
execution cannot close it. UIKit hardware-keyboard interaction remains unverified;
manual VoiceOver remains explicitly deferred. N1 is pending/unimplemented.

Flutter API verified: completed MenuAnchor/MenuController/MenuItemButton/
CheckboxMenuButton/SubmenuButton audits reused; no public API changed here.
Flutter baseline:3.47.2 / Dart3.13.2, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`.
Intentional deviations: unchanged accepted native lifecycle/snapshot and bounded
controller semantics. Missing direct root state is a failed candidate, not a newly
admitted deviation. Phase15 remains open and the accumulated menu remains
**not commit-ready under the current accepted contracts**.

Continuation inventory: only this task-owned evidence directory is added.
Production/native tests, accepted P2/P3 files, Counter/example/sample/Xcode/signing,
MenuItemButton styling and all other concurrent work are excluded and preserved.
External probe app/builds/result bundles/recordings remain disposable outputs;
there was no staging, commit, push or cross-chat communication.
