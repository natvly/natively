# Natively Engineering Context

> Historical engineering context for humans and coding agents working on
> Natively. Status captured: 1 October 2026.

## Why Natively exists

Natively preserves the declarative Dart/Flutter-style developer
experience while using real UIKit and Android views. The goal is not to
recreate Flutter's renderer. Native controls should retain native
behaviour, accessibility, focus, text editing, gestures, navigation
mechanics and platform conventions.

Flutter compatibility means preserving promised public semantics and
making existing Flutter knowledge/code transfer with as little
conceptual rewriting as practical. It does not require copying Flutter
internals when the native platform can satisfy the contract correctly.

## Prime principle: do not fight the platform

Before inventing framework machinery:

1.  Define the required public semantics.
2.  Verify UIKit and Android APIs/lifecycle.
3.  Study how mature frameworks solve the equivalent problem, including
    Flutter, React Native and KMP/Compose where relevant.
4.  Separate documentation from empirical runtime evidence.
5.  Run a narrow disposable probe when documentation is insufficient.
6.  Identify who owns state at each stage.
7.  Design the minimum Natively abstraction.
8.  Implement only after ownership is understood.
9.  Test public semantics and native behaviour.

A green test suite is evidence, not proof that the architecture is
correct. If one Natively mechanism exists mainly to compensate for
another, question the earlier abstraction before adding another layer.

### Research must be scoped, not exhaustive

The investigation order above is a guard against inventing the wrong
architecture, not a requirement to perform a broad framework survey for
every task. Research should be proportional to the uncertainty and the
architectural risk of the change.

For ordinary implementation work where the Natively contract, ownership
boundary and native mapping are already established, read the relevant
project specification and native API contract, then implement. Do not
re-study Flutter, React Native and KMP/Compose merely to repeat a decision
that the project has already settled.

For work that touches a new native interaction, lifecycle boundary,
compatibility promise or architectural mechanism:

1.  Ask the smallest concrete question that must be answered before
    implementation.
2.  Check the relevant UIKit/Android primary documentation and existing
    Natively decisions first.
3.  Consult only the mature framework implementations that are useful for
    that question. It is not mandatory to inspect every framework on every
    task.
4.  Use a narrow empirical probe only when documentation and existing
    evidence leave a material uncertainty.
5.  Stop researching when ownership, required public semantics and the
    minimum native mapping are sufficiently understood to implement and
    test the change.

A deeper comparison across several frameworks is justified when Natively
is choosing or revising a foundational abstraction, not as routine work
for every widget or bug fix. The purpose of research is to reduce
implementation risk and prevent framework-created complexity; it must not
become an excuse to postpone implementation after the relevant question
has been answered.

## Architectural boundaries

Natively's public surface is `package:natively`. Third parties should
not depend on engine, runtime, FFI, native-host or Flutter Zero
internals.

Conceptually:

`Widget -> Element -> NativeNode -> canonical mutation -> UIKit / Android`

Natively owns framework semantics and structural reconciliation. Native
platforms own behaviour that properly belongs to their controls and
presentation systems. Dart owning structural framework state does not
mean Dart should overwrite transient native state during a native-owned
interaction.

### Flutter Zero

Flutter Zero is an internal substrate/tooling layer, not the authority
for Natively's semantics. Natively owns its reconciliation, layout,
ownership and native-behaviour contracts.

## Earlier foundation

Early phases established strict package/dependency boundaries. By Phase
12, Natively had native rich-text/selection foundations including
`InlineSpan`/`TextSpan`, `Text.rich`, `SelectableText.rich`, UTF-16
range indexing, attributed-text transport and preservation of native
view/selection identity. Unsupported and deferred features were
deliberately distinguished rather than silently approximated.

## Phase 13: text editing, forms, autofill and decoration

Phase 13 expanded native text editing substantially: `TextField`,
`TextFormField`, styling, `InputDecoration`, hint/fill/padding/borders,
deterministic focus and Next/Previous traversal, `onSubmitted` ordering,
autofill, composing/selection synchronisation, native focus requests,
input formatters, max-length enforcement and multiline behaviour.
ADR-0022 captured reconciliation decisions.

### The selection ownership lesson

During a native selection interaction, UIKit can temporarily become
authoritative. Replaying a recorded Dart selection while UIKit owns the
interaction interfered with native behaviour, visibly around the native
Look Up flow.

The lesson was not "replay selection more cleverly." It was:

**Do not replay Dart state while UIKit legitimately owns the
interaction.**

An apparent synchronisation bug may actually be an ownership bug. Ask
whether Natively is asserting authority at the wrong time before adding
reconciliation machinery.

## Phase 14: navigation and routing

Phase 14's intended contract includes:

-   Dart owns authoritative framework navigation stack/state.
-   Native platforms perform native presentation, transitions, back
    gestures and platform mechanics below that contract.
-   `Navigator.of(context)` is the canonical widget-tree navigation API.
-   Direct/path/named operations should not require global
    Navigator/router state.
-   Scope includes guards, deep links, page/modal/sheet presentation,
    native dismissal, route results, basic `ShellRoute` and third-party
    router extension.
-   Phase 15 is visual chrome; Phase 14 should not be bypassed merely to
    continue the roadmap.

ADR-0023 records navigation ownership and predictive-back decisions.

## Phase 14 preflight

Navigation lifecycle was not to be guessed. Platform/API verification
was required before empirical probing, with documentation kept distinct
from runtime evidence.

iOS work covered UIKit navigation ownership, interactive/native pop,
`viewIsAppearing(_:)`, initial bounds, synchronous entry, detent
relayout, prepare/attach/push/native-pop/acknowledgement and
rollback/restoration.

Android work covered API 34-36 predictive back, Fragment page/modal
presentation, Material sheets, predictive start/progress/cancel/commit,
route-local insets, three-button navigation/rotation, outside-tap
dismissal ownership, hidden-state composition and acknowledgement
lifecycle.

An early DialogFragment route was blocked because predictive visual
dismissal did not meet the contract. Later preflight approved
full-screen AndroidX Fragment modals and a narrow sheet design where one
Natively native callback forwards predictive events to public
`BottomSheetBehavior` APIs while Material owns visuals. Dart-driven
animation, reflection, polling and private APIs were not the intended
solution.

## Page-back guard: evidence, not final philosophy

A probe removing the page-back guard failed: while an active gesture
awaited acknowledgement, removing protection allowed a second page pop.
This is real runtime evidence.

A narrow amendment therefore allowed a temporary public AndroidX
callback to consume additional back while acknowledgement is pending,
through the active gesture's terminal event. FragmentManager remains
owner of accepted transitions and visuals.

Do not overgeneralise this result. It proves protection was required in
that tested lifecycle. It does not prove increasingly elaborate guards
are the correct long-term architecture. Revisit why the acknowledgement
window exists and whether ownership can be simplified before expanding
the guard.

## Where Phase 14 began to feel wrong

Phase 14 accumulated command queues, session epochs,
preparation/content-ready gating, route metrics, acknowledgement,
rollback/restoration, guards, settlement, reset/teardown ordering and
ownership transitions.

Some may reflect real platform constraints. Others may exist because of
earlier Natively choices. The concern was recursive complexity: a
mechanism introduced for one edge case could create another state
problem and invite another guard or reconciliation rule.

**Passing tests does not convert a workaround into architecture.**

## Test results and status

Test counts changed over time and must not be merged across checkpoints.
Known checkpoints include 463 passing tests with clean analysis after
teardown/reset work, and later history recording 507 Dart tests, 13 iOS
tests and 91 Android tests.

These show coverage and progress, not architectural correctness.

Before the pause, work included native-release-before-Dart-disposal
ordering, retaining Dart resources on failed resets and reset-failure
reporting. Mounted `Navigator` ownership/integration remained
unfinished.

## Why development paused

The core Natively idea was not abandoned. The pause was an architectural
stop condition.

Phase 14 appeared at risk of drifting from the established method:
investigate native platforms and mature frameworks first, determine
ownership, then build the minimum abstraction. Continuing later phases
could harden accidental complexity into the foundation.

The restart point is therefore not "continue from the last TODO." It is
an architectural audit of Phase 14.

## Required Phase 14 audit

For every significant navigation mechanism, answer:

1.  What exact problem does it solve?
2.  Is the problem imposed by UIKit/Android, promised Natively
    semantics, or Natively's current architecture?
3.  What do native APIs document?
4.  What has been empirically verified, and on which OS/API versions?
5.  How do mature frameworks handle the equivalent lifecycle?
6.  Who owns state at each point?
7.  Does Natively need to mirror state while native owns the
    interaction?
8.  Could correcting ownership remove the mechanism?
9.  If it remains, what is the smallest sufficient contract?
10. What test proves the platform/public requirement rather than merely
    our implementation?

Do not discard confirmed runtime evidence. Do not preserve a workaround
merely because tests depend on it.

## Rules for future framework work

Do verify native APIs first, prefer primary documentation, study
established frameworks, use disposable probes where necessary, separate
facts from hypotheses/design decisions, preserve native ownership,
preserve promised Flutter semantics, prefer the smallest bridge, treat
failed probes as evidence and stop implementation when a prerequisite
ownership question is unresolved.

Do not assume existing code is correct because it exists; add state
machines/guards/queues/replay mechanisms before identifying the
ownership problem; reimplement native behaviour in Dart merely for
easier state management; drive native transition visuals from Dart when
native can own them; reach for private APIs/reflection/polling; copy
Flutter internals when only public semantics are required; or treat
green tests as sufficient architectural validation.

## Source-of-truth hierarchy

When sources disagree, prefer:

1.  Current verified native-platform behaviour and public API contracts.
2.  Accepted Natively ADR decisions that remain consistent with
    evidence.
3.  Natively's current public compatibility contract.
4.  Reproducible empirical probes.
5.  Production implementation.
6.  Tests exercising the implementation.
7.  Historical assumptions/conversation notes.

Implementation and tests intentionally sit below verified contracts
because they can encode a wrong assumption.

## Restart protocol for Codex

Before changing Phase 14:

1.  Read `AGENTS.md`.
2.  Read this document completely.
3.  Read ADR-0023 and relevant amendments.
4.  Inspect the current Phase 14 implementation and tests.
5.  Produce an architecture audit mapping each major mechanism to
    required semantic, platform constraint, mature-framework precedent,
    ownership, empirical evidence, current implementation and a
    retain/simplify/replace/investigate recommendation.
6.  Verify unresolved platform questions before architectural changes.
7.  Use narrow disposable probes where needed.
8.  Amend ADRs only after evidence/reasoning are explicit.
9.  Resume production work only from the audited architecture.

## What success looks like

Natively succeeds when it feels familiar to Flutter developers while
remaining genuinely native underneath. The architecture should be
explainable through clear ownership boundaries, not a growing collection
of compensating state machines.

**Study first. Identify ownership. Use the platform. Add only what
Natively truly needs.**
