# MenuItemButton styling continuation — 5 November 2026

Status: **native mapping and API audit complete; S1–S3 await owner approval**.
No styling implementation or new public compatibility promise is admitted by this
report. The exact bounded [ADR-0047 amendment](proposed-amendment.md) is reviewable
before production changes. This is a continuation of the existing menu owners,
not a replacement menu architecture. Phase 15 remains open; N1 stays pending and
unimplemented.

## Request and current acceptance

Owner request: attachment
`7b714c7a-142b-4c32-bab0-b2757c06bcf1/Pasted text.txt` in this chat. It authorizes
implementation **after** approval of compatibility/descriptor/capability changes.
It also explicitly says: “I confirm that the manual keyboard and VoiceOver
behavior worked satisfactorily.” This is **owner-confirmed manual acceptance**.
No additional model, keyboard, key sequence, announcement, focus result, recording
or automated log is inferred. Those checks are not blockers to starting styling
and will not be repeated without a concrete styling regression reason.

Earlier reports recording keyboard/VoiceOver as outstanding remain historical
evidence of their dates, not the current owner acceptance decision. In particular,
the external `manual-iphone-acceptance-20261105/current-voiceover-matrix.md` records
the prior detailed observations and their narrower limits. The new general owner
acceptance does not manufacture missing per-case observations in that matrix.
Actual iOS 16–17.3 menu execution is still unverified and outside the accepted
initial availability. Android 24+/UIKit 17.4+ availability is unchanged.

## Findings and bounded recommendation

1. **An approval boundary remains, not an implementation defect.** ADR-0047's
   accepted constructor has no `style`, and its complete audit explicitly does
   not admit row ButtonStyle. Current `native_menu.dart:102–126` agrees. The
   request expressly requires approval before changing that compatibility promise.
2. **The native components already offer the necessary limited facilities.**
   Android's pinned Expressive `DropdownMenuItem` accepts `MenuItemColors`, a
   public text/icon slot and `contentPadding`. Its public eight-color copy includes
   enabled/disabled container colors. UIKit `UIAction` has an image but no public
   arbitrary row-font, padding, background, shape or text-color property. Image
   tint already goes through the existing supported UIImage path.
3. **The descriptor must be versioned.** Both existing parsers require exact
   keys and versions 2/3. Adding styling keys at3 would break that contract. The
   proposed version4/capability 4 is explicit; it changes no binary mutation/event
   layout, measurement record, command, threading or presentation lifecycle.
4. **No existing styling implementation was found in the inspected sources.**
   Searches of task reports, Dart declarations, native row descriptors/presenters,
   and bounded external task directories found the existing icon tint and old
   “not admitted” classifications, rather than a separate row-style implementation.
   This does not claim that another chat has no private work; no chat was contacted.

Recommend one `MenuItemButton.style: ButtonStyle?` parameter. Use six Android
projections: foreground, background, icon color, typography, padding and icon
size. UIKit projects image tint only. Other valid existing ButtonStyle properties
have explicit contextual no-op behavior, with native defaults preserved. No new
ButtonStyle fields, style class, row View, renderer, input listener, coordinator,
state observation channel or dependency is needed. See the
[complete baseline classifications](api-audit.md) and exact defaults/state/clearing
rules in the amendment. No semantic destructive API is proposed or inferred from
a red color.

## Supplemental corrections are part of the continuation baseline

The sealed candidate is external:
`/Users/binemmanuel/.codex/tmp/natively-menu-candidate-20261105`, snapshot
`2c108f27c461edc5f317121ac51244bc0e68074bb19bbd40b0442fb3422cf051`.
It must not be mistaken for the latest corrected iOS source.

The required supplemental overlay is
`manual-iphone-acceptance-20261105/retained-correction/` under that bundle,
snapshot `622332fc09130bdf482319f86a1a22dd3d8df81a20e348d024a758a4a8b74040`.
Its `supplemental-correction.patch` SHA-256 is
`b0b1ca2256042200e8771260b8200b767509d93fd53a619a096a9b18c60b517a`.
The retained manifest/verification describes exactly four source/test files:

- `NativelyAppBarSearch.swift`: retain grouped actions while adding/removing only
  search's own entry group; preserve legacy behavior where applicable.
- `NativelyIosHost.swift`: removing obsolete avatar content restores the existing
  prepared UIButton instead of clearing its customView and breaking the batch.
- `NativelyAppBarSearchTests.swift` and `NavigationPageTests.swift`: the corresponding
  failing-before/passing-after regressions.

The corrected runtime comparison has two changed Swift owners and 200 unchanged
runtime files relative to the sealed parent. The supplemental report records 60
UIKit tests, normal simulator/device builds and real application input; these are
**reused evidence**, not newly executed here. Styling must be layered onto this
corrected baseline, with current concurrent hunks reviewed before integration.
Do not overwrite the overlay, rebuild the sealed input from this dirty checkout,
or drop the corrections when preparing a later candidate. The Android host
extraction remains a separate prerequisite change; styling must not claim it as
menu-owned or validate a different hypothetical snapshot.

## Owners and proposed implementation inventory

Existing abstractions inspected:
- `MenuItemButton`, `_MenuRowElement`, `_MenuAnchorScopeElement._descriptor/_row`
  and `_select` in `packages/natively_widgets/lib/src/native_menu.dart`.
- Existing `ButtonStyle`, `TextStyle`, `WidgetStateProperty`, Icon resource and
  direction resolution. Ordinary `_ButtonConfiguration` remains trigger-only.
- Android `NativelyNativeMenu.Row/parse`, `NativelyAppBarMenu.MenuRows`, existing
  View anchor positioning, AppBar/body presentation and selection authority.
- UIKit `NativelyNativeMenu.Row/parse/menu` in `NativelyIosHost+Validation.swift`,
  retained UIButton/menu slots, direct presentation and native More representation.
- Existing capability export/context and pre-effect native validation on both hosts.
- Supplemental search/grouped-action and retained-control cleanup owners above.

Reason a new abstraction is necessary:
- None. Extend the declaration's projection and immutable native row payload.
  A small internal value record for decoded style is data, not another presenter.

Ownership analysis:
- Dart owns the explicit style, application enabled/checked state and callbacks.
- Natively owns validation, direction/state resolution into a snapshot, association
  and current-authority selection delivery.
- Native platform owns popup/row layout, interaction feedback, accessibility,
  focus, placement, animation, scrolling, dismissal and open snapshot behavior.

Platform requirement being satisfied:
- Supply supported explicit native row inputs while leaving omitted values and
  transient interaction authoritative in the platform components.

Why existing ownership is insufficient:
- Ownership is sufficient. The admitted descriptor lacks row-style fields; it
  needs a bounded data extension, not synchronization or a different renderer.

After approval, anticipated changed owners:

| Owner | Bounded change |
| --- | --- |
| `packages/natively_widgets/lib/src/native_menu.dart` | Add `style`, validate/resolve the subset, emit4 for styled anchors, negotiate known 4, retain current declarations/tokens/callback authority. Public Dartdoc contains the complete per-property contract. |
| `native/android/.../NativelyNativeMenu.kt` | Parse4, carry immutable style, supply public Expressive row inputs for command leaves only; preserve checkbox/submenu/default paths. |
| `native/ios/.../NativelyIosHost+Validation.swift` | Parse/validate4 and project final image tint; accept documented no-op values without replacing UIAction rows. |
| `native/android/src/main/cpp/natively_android_jni.cpp`; `native/ios/Sources/NativelyIos/NativelyMeasurementHost.swift`; existing exact capability checks in `NativelyIosHost.swift` and `NativelyIosHost+Validation.swift` | Advertise/accept known 4 only on admitted menu runtimes. No changed C signature or binary record. |
| Existing capability/API docs, ADR-0047, public menu doc, supported surface, roadmap | Approved classifications, no-ops, version negotiation and acceptance provenance only; Phase 15 stays open. |
| Existing widget/native/transport tests plus task-owned application/reference fixtures | Matrix below; preserve old assertions and all valid historical evidence. |

No planned ordinary button constructor/configuration, native trigger fitting,
navigation handshake, measurement/ABI shape, generated-project dependency or
source-registration change. The changed native file already ships through the
approved source registration. If implementation reveals another boundary, stop
that dependent change and present its exact decision.

## Approval-dependent validation plan

| Requirement | Focused independent check |
| --- | --- |
| Public constructor/state resolution | Pinned Flutter oracle only for parameter type, null-disabled behavior, explicit icon precedence and empty/disabled resolver inputs. Full Flutter row rendering is not claimed. |
| Colors/typography/padding/icon size | Direct official Expressive reference versus production host, identical declarations/theme/scale/direction; idle/highlight/disabled frames in light/dark, RTL and larger text. Inspect painted bounds, not only frames. |
| UIKit no-ops/tint | Ordinary UIAction/UIMenu independent reference versus production host, same symbols/tint/disabled state. Unsupported row properties must leave native text/background/geometry unchanged. |
| All menu sources | Real Dart body, AppBar leading/actions, an application submenu leaf, and an action reached through automatic overflow. The automatic overflow container itself is not styled. |
| Defaults/clearing | Null style, empty style, null state result, field clear and whole-style clear; compare to freshly unstyled native reference after reopening. |
| Snapshot/current authority | Update style/label/enabled/callback while open; allow native snapshot; disabled/removed item cannot deliver a stale action; reopen uses latest style, current callback fires once. |
| Other declarations | Checkbox selected/disabled and SubmenuButton arrow/child behavior unchanged; no style argument silently added to either. |
| Identity/lifecycle | Stable trigger/declaration State/native identity, no fitting changes, opening/selection/dismissal/reopen, removal/reset/reload; reuse unchanged R1/R2 and the five completed eligible overlap sequences. |
| Protocol | Valid4 nested leaves, strict unknown-key/type/range rejection before effects, no style on branch/checked rows,2/3 unchanged, known 4 context round trip, old/unknown host diagnostics. |

Use only existing approved, available simulators/emulators after checking occupancy.
This continuation has not operated any device, changed settings, or requested
phone access. Do not repeat owner-confirmed manual AX/keyboard sequences as a
styling-start condition. Actual styled application/native-reference screenshots,
input and clearing regressions remain **not run pending S1–S3**; no visual acceptance
is claimed from the source audit or baseline tests.

## Fresh checks and reproducibility

Branch `phase/15-theme-adaptive-design`; HEAD
`f98b218b2deb5e50b9140cb88ce71763717ddd91`. Dirty concurrent checkout retained.
Fresh execution SDK: Dart 3.13.5 stable on macOS arm64. The **compatibility source
baseline remains Flutter 3.47.2 / Dart 3.13.2**; these commands are not a new oracle.

From `packages/natively_widgets`:

```sh
dart test test/app_bar_native_menu_test.dart test/button_state_test.dart --reporter expanded
dart analyze lib/src/native_menu.dart lib/src/button_style.dart lib/src/widget_state.dart
```

From the repository root:

```sh
dart format --output=none --set-exit-if-changed packages/natively_widgets/lib/src/native_menu.dart packages/natively_widgets/lib/src/button_style.dart packages/natively_widgets/lib/src/widget_state.dart
```

Fresh results: **48 tests pass**, analysis reports no issues, formatting checks 3
files/0 changed. Compact unchanged logs are retained in `checks/`. These are
baseline tests of existing menus/states, not tests of proposed styling or an
isolated production commit snapshot. No tests were removed or rewritten.
Read-only source/tool identities are in `source-provenance.json`.

The proposed example's existing ButtonStyle, state-property, directional-inset
and Icon inputs also compile and resolve using the actual public exports. This
small input check does **not** construct a styled MenuItemButton or claim new API
support. Reproduce from the repository root:

```sh
dart --packages=.dart_tool/package_config.json docs/tasks/app_bar_native_menu_2026-11-03/menu-item-styling-2026-11-05/checks/proposal-inputs.dart
```

Its source and captured output are retained in `checks/`. The three inspected
declaration/presenter/parser files, AGENTS.md and the Git index retain their
pre-documentation hashes. This is a bounded identity check, not a full proof of
all concurrent checkout contents or a validated isolated integration snapshot.

Current verdict: **styling is not implemented or commit-ready**. The actionable
prerequisite is approval of S1–S3 in the linked amendment, rather than another
native alternatives survey, repeated accessibility checklist or environment setup.
No production code, protected example/sample/Xcode/signing file, supplemental
overlay, sealed candidate, branch or index was intentionally changed. No staging,
commit, push, Python, cross-chat communication or device operation occurred.
