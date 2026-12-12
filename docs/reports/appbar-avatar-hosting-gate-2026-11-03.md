# AppBar avatar hosting: approved gate and acceptance status

2026-11-03; inspected baseline `f759107`. The owner explicitly approved
[ADR-0045](../adr/0045-native-subtree-hosting-for-appbar-composition.md)'s four
scoped decisions: reusable hosting, its independent versioned protocol, passive
leading/compact title and passive native-button content, and the foreground
feedback limitation. This is not approval for unrelated architecture changes.
Flutter Zero's prerequisite remains `GATE: PASSED WITH ACCEPTED LIMITATIONS`.

The four initial cases are implemented as an **experimental** slice: decorative
image/initials leading, actionable leading, actionable actions with native semantic
overflow, and avatar/name/status standard compact title. No public avatar class,
widget whitelist, renderer, gesture recognizer, navigation coordinator or scheduler
was added. Broader AppBar composition and Phase 15 remain open.

The full [implementation and evidence report](../tasks/app_bar_avatar_2026-11-03/README.md)
records owners, reused abstractions, exact contracts, test results, native fitting
references, application input, visual inspection, reproduction and limitations.
The repeated [API audit](appbar-avatar-api-audit-2026-11-03.md) covers all 34 AppBar
entries, four 26-entry IconButton constructors, styleFrom and relevant properties.

## Contract proved and limitations observed

The native compact row supplies a finite offer. Existing Dart layout calculates a
preferred size, native fitting supplies the final allocation, and the same nodes
receive tight final constraints. Initial empty reservations, repeated fitting,
compression, content updates, hidden retention and explicit teardown are covered.
Only final frames publish; allocation does not feed back as preferred size.

Independent UIKit and MDC references use no Natively factories/fitter. The UIKit
reference repeats 268×40 title fitting, then compresses it to 96×40 in a 260-point
bar; MDC compresses a preferred 320dp title to 156dp in a 260dp row. The UIKit
matched follow-up finds a Natively allocation bug: subtracting nominal UIKit
insets produced32×22, whereas native fitting retains32×32 inside 56×36. The existing
configured button now reserves preferred extent with an empty native image; the
existing slot uses the public native imageView allocation. Both positions retain
square geometry when space permits. Explicit smaller bounds still constrain/clip.
No offsets or synthesized foreground effects were added. Preferred-height changes
when removing title status use existing retained-boundary geometry publication;
unrelated mutations remain rejected. See the red/green regressions and inspected
before/after captures in the report.

Composed controls preserve the existing named primary button and native background
feedback. Overflow contains current names, enabled/selected state and one primary
action; it does not contain avatar pixels. Decorative content adds no action.
Unsupported nested control/event content, unnamed actions, long press, unsupported
foreground inheritance and custom expanded titles reject before native effects.

## Acceptance matrix

| Target | Fresh result / remaining boundary |
| --- | --- |
| Four avatar cases | iOS 26.4 application input and visual review; Android API 24/36 emulator input and visual review; separate dedicated widget classes |
| Constraints / State / callbacks | Pinned Flutter 3.47.2 oracle passes; widget/layout/framework suites pass; retained root/control observations and callback counters through 51 on both applications |
| Protocol | Exact v19 measurement/48-byte event fixtures, independent capability rejection, malformed input and graph validation tests pass; old mutation header/opcodes unchanged |
| Images | Existing native image loaders tested for success/error, pending replacement and late completion after removal; fixture asset image and initials inspected |
| Environments / styles | Light/dark, internal RTL, long/2× text, native button style clearing; Android narrow application viewport; UIKit 260-point independent reference |
| Search / overflow / native title | Search hides and restores retained slots; native semantic overflow input passes; ordinary-title scroll captures preserve avatars. Existing UIKit title-transition appearance limitations remain separate |
| Native tests | Android 146 pass; iOS 203 pass, excluding the existing clipboard permission-prompt test |
| Bootstrap baseline | 132 pass / 2 failures; the same two search-publication error-message failures reproduce unchanged at HEAD in a disposable test-only archive |
| Application lifecycle | Actual VM source hot reload retains native root/control objects on iOS 26.4 and AndroidAPI 36; restart releases old objects. Earlier actual VM runs establish retained Dart State/latest widget and reset/disposal. Ordinary removal tears down roots/callbacks. |
| Older OS execution | AndroidAPI 24 Android 7.0 application input/geometry passes. Only iOS 26.4/27.0/27.1 simulators installed; iOS 16–25 execution remains open, not classified unsupported solely by availability. |
| Accessibility | Actual API 36 TalkBack traversal/activation/disabled/search restoration passes, with decorative initials excluded and title readable. Existing empty Text semantics/clearing corrected against pinned oracle. Full VoiceOver execution remains open; native properties/XCTest are separate evidence. |
| Already-open menu | Both platforms pass stale disabled/removed-action protection and current callback once. Android refreshes visible rows. UIKit snapshots until dismissal/reopen, independently reproduced in a UIKit-only app; reopening refreshes current label/enabled/selected. |
| Transport | Production FFI application execution and exact shared protocol tests verified. No executable Live Dev consumer exists; none invented or claimed tested. |
| Further composition | Custom expanded-title morphing, multiple essential interactions in one action and nested controls/editors/scrollables are not admitted. Other composition scope requires separate acceptance |

The owner authorized a scoped local commit of the experimental implementation
with full VoiceOver and iOS 16–25 execution still open. Packaging does not establish
full acceptance. No physical-device operations are authorized. Unaffected initial suites are reused explicitly;
fresh follow-up includes 1110 widget tests, 3 oracle tests and 17 tool inventory tests.

## Registration and protected work

Existing Android source sets, SwiftPM discovery, already registered AppBarContent
and RunnerTests files, and existing acceptance-selection tooling suffice. No
protected Xcode-project registration was needed. The owner's icon_button.dart,
Xcode project and unrelated changes are preserved. The subsequent packaging pass
is authorized to stage and commit only this reviewed slice. No physical devices
or pushes are authorized.

Existing abstractions inspected, reason for the private adapter and explicit
ownership analysis are recorded in ADR-0045 and the implementation report.
Dart owns application composition/State/internal layout; Natively owns association,
validation/publication/event translation; UIKit/MDC own outside placement,
control appearance/input, search, overflow and native scroll interactions.

Flutter API verified: AppBar and all four IconButton constructors/styleFrom;
complete classifications are in the audit. Flutter baseline: 3.47.2 / Dart 3.13.2,
framework `d3b14c876900e553bc736ca19295fc09e3853e8e`.
Intentional deviations: native finite fitting/clipping/overflow, explicit named
primary action, standard-only custom titles and native background feedback without
composed foreground fading/tint inheritance. See the implementation report.
