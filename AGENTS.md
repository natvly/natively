# AGENTS.md

This file defines mandatory operating rules for AI coding agents working
on Natively. These rules are part of the architecture.

## Required reading order

Before modifying framework code, read:

1.  `README.md`
2.  `NATIVELY_CONTEXT.md`
3.  `ARCHITECTURE.md`
4.  `QUALITY_BAR.md`
5.  `CONTRIBUTING.md`
6.  `docs/MODULE_BOUNDARIES.md`
7.  `docs/NODE_MODEL.md`
8.  `docs/RECONCILIATION.md`
9.  `docs/LAYOUT.md`
10. `docs/FFI_ABI.md`
11. `docs/NATIVE_HOSTS.md`
12. `docs/TESTING.md`
13. `docs/COMPATIBILITY.md`
14. `docs/SUPPORTED_SURFACE.md`
15. every ADR relevant to the task

For a scoped task, also read the task specification before editing code.

`NATIVELY_CONTEXT.md` preserves project history, architectural intent,
lessons from completed work, and stop conditions from work under review.
It is required context, but it does not override normative architecture
documents or accepted ADRs.

## Pre-implementation hard gate

Before creating production framework code, read
`docs/PRE_IMPLEMENTATION_GATE.md`.

The Flutter Zero spike under `spikes/flutter_zero/` MUST be completed
first.

If `spikes/flutter_zero/RESULTS.md` does not contain `GATE: PASSED` or
`GATE: PASSED WITH ACCEPTED LIMITATIONS`, do not implement production
Natively framework code.

The spike is disposable evidence. Do not treat its implementation as
production architecture.

## Prime directive

Do not optimise for the screenshot.

Optimise for the framework contract.

A patch that visually fixes one example while violating layout,
reconciliation, ABI, module, lifecycle, ownership, or native-platform
invariants is incorrect.

### Native ownership directive

**Do not fight the platform.**

Natively keeps Dart and Flutter-style ergonomics while using real UIKit
and Android UI.

Flutter-compatible public semantics do not require reproducing Flutter's
internal implementation.

When UIKit or Android legitimately owns an active interaction, Natively
MUST NOT continuously replay stale Dart state over that interaction.

When Natively and the platform disagree, first determine whether
Natively is trying to own something it should not own.

Before adding a guard, queue, epoch, state machine, reconciliation path,
replay rule, or other synchronisation mechanism, determine:

-   what observable requirement forces the mechanism to exist;
-   whether that requirement is imposed by UIKit/Android;
-   whether it is required by Natively's public compatibility contract;
-   or whether it exists only because of another Natively abstraction.

Prefer correcting ownership over adding synchronisation machinery.

## Required architecture investigation order

This investigation is **task-scoped, not open-ended research**. Its purpose
is to answer the specific contract, ownership, or mapping question that can
change the implementation. It is not a requirement to survey every mature
framework before every feature.

Before designing or changing a substantial framework mechanism:

1.  Verify the UIKit/Android behaviour and documented contract relevant to
    the exact change. Prefer primary platform documentation.
2.  Consult mature-framework precedent only where it can clarify that
    boundary, ownership model, or public-semantic mapping. Flutter, React
    Native, Kotlin/Compose, or another framework may be relevant; do not
    inspect all of them by default.
3.  If documentation and existing verified evidence still leave a material
    uncertainty that could change the architecture, run a narrow empirical
    probe that answers that specific question.
4.  Identify ownership explicitly: Dart, Natively, UIKit, Android, or
    another native component.
5.  Design the minimum Natively abstraction required.
6.  Implement once the contract, ownership boundary, and minimum mapping are
    clear enough to proceed safely.
7.  Validate intended Flutter semantics and actual native behaviour
    independently.

Research stops when the implementation-relevant question is answered. Do
not keep expanding the survey merely because more frameworks, documents, or
edge cases could be investigated.

If an accepted Natively specification or recent reproducible evidence
already establishes the relevant platform contract and the task does not
change that ownership boundary, reuse that evidence rather than repeating
the investigation.

Do not use implementation iterations as a substitute for the necessary
research, but do not use research as a substitute for implementation once
the necessary question is resolved.

A disposable empirical probe is evidence, not production architecture.

If empirical evidence contradicts the current architecture, question the
architecture before working around the platform.

## Before adding anything

Before creating a new:

-   class
-   interface
-   package
-   service
-   bridge
-   transport
-   abstraction
-   widget
-   layout primitive
-   native view type
-   mutation opcode

you MUST search the repository for an existing abstraction that already
owns that responsibility.

The task report must include:

``` text
Existing abstractions inspected:
- ...
- ...
Reason a new abstraction is necessary:
- ...
```

If an existing abstraction can be extended cleanly, do that instead.

For synchronisation or lifecycle work, the report must additionally
include:

``` text
Ownership analysis:
- Dart owns:
- Natively owns:
- Native platform owns:
Platform requirement being satisfied:
Why existing ownership is insufficient:
```

## Architecture changes

An AI agent MUST NOT silently change architecture.

The following require a new or updated ADR before implementation:

-   dependency direction
-   package boundaries
-   layout ownership
-   runtime threading model
-   ABI shape
-   native measurement ownership
-   reconciliation identity rules
-   mutation semantics
-   plugin loading model
-   runtime foundation
-   public compatibility promises
-   native interaction ownership boundaries
-   navigation ownership/reconciliation model
-   new third-party framework dependency

The agent may draft an ADR, but it must not treat its own ADR as
automatic approval.

## Forbidden shortcuts

Never:

-   make layout depend on FFI
-   make layout depend on UIKit, Android Views, Swift, Kotlin, JNI, or
    platform channels
-   implement Row/Column/Flex semantics with UIKit Auto Layout or
    Android LinearLayout
-   add Yoga unless an approved ADR reverses ADR-0001
-   use a second rendering path for development mode
-   make the development bridge interpret widgets differently from the
    FFI path
-   add public widgets that ignore parameters without an explicit, documented
    and tested platform/runtime compatibility contract
-   expose a public widget before conformance tests exist
-   claim "matches Flutter" without a conformance test
-   hide invalid layout behind fallback sizes
-   return arbitrary default geometry when constraints are invalid
-   swallow layout exceptions to keep an example running
-   combine Element identity, layout state, native view state, and
    transport state in one object
-   pass ephemeral pointers to asynchronous callbacks
-   create a second text-measurement algorithm in Dart when native text
    measurement is required
-   copy proprietary third-party implementation code
-   infer proprietary behaviour from reverse engineering and reproduce
    it
-   introduce a new dependency merely because it makes a single task
    easier
-   simulate a native interaction already correctly owned by UIKit or
    Android merely to make Dart authoritative
-   preserve a framework mechanism solely because existing tests encode
    it
-   add another state machine as the default response to a
    synchronisation problem
-   turn an exploratory platform probe into production architecture
    without reevaluation

## Layout rules

The authoritative specification is `docs/LAYOUT.md`.

The short form is:

``` text
Constraints go down.
Sizes go up.
Parents set positions.
Native leaf measurement provides intrinsic information only.
Native layout systems do not own Natively structural layout.
```

Every successful child size must satisfy the constraints given to that
child.

Unbounded constraints must be handled intentionally. They must never
accidentally turn into zero, a magic constant, or the device size.

## Reconciliation rules

The authoritative specification is `docs/RECONCILIATION.md`.

Important invariants:

-   Widgets are immutable configuration.
-   Elements persist identity.
-   Compatible widget updates replace `element.widget` before
    rebuilding.
-   State persists across compatible updates.
-   State sees the latest widget before `didUpdateWidget` and rebuild.
-   Native identity is preserved when semantic identity is preserved.
-   Rebuild, relayout, and native synchronisation are separate
    invalidation domains.
-   `setState` marks work. It does not directly mutate native views.

Reconciliation does not imply that Dart owns every transient native
interaction. Where a native subsystem legitimately owns an interaction,
reconciliation MUST respect that ownership boundary.

## Runtime/tooling rules

Flutter Zero is Natively's initial runtime/tooling substrate.

AI agents MUST:

-   access Flutter Zero-specific behaviour through the runtime adapter
-   keep framework/layout/native-model packages independent of Flutter
    Zero internals
-   treat hot reload as framework reassembly, not application reset
-   preserve compatible State and native identity during hot reload
-   treat hot restart as a full Dart application reset plus Natively
    native-host reset
-   add lifecycle tests when changing reload/restart behaviour

AI agents MUST NOT:

-   import Flutter Zero engine/runtime internals throughout framework
    packages
-   put Natively layout semantics into the runtime adapter
-   recreate Flutter build/device/debug tooling inside Natively without
    an approved ADR
-   assume Dart hot reload reloads Swift, Kotlin, Objective-C, Java, C,
    or C++ code

Flutter Zero is infrastructure. Its available mechanisms do not
automatically define Natively's framework semantics.

## Native boundary rules

The authoritative specification is `docs/FFI_ABI.md`.

The FFI layer is a transport, not a renderer.

Platform-neutral mutations are produced before transport selection.

Correct:

``` text
Framework -> MutationBatch -> FFI transport -> native host
                           -> Dev transport
```

Incorrect:

``` text
Framework -> FFI renderer
Framework -> Dev renderer with different behaviour
```

Transport ownership and native interaction ownership are separate
concerns. A platform-neutral mutation model does not require Natively to
emulate transient interactions that UIKit or Android should own.

## Phase 13 ownership lesson

The Phase 13 text-input work established a reusable architectural
lesson.

During native iOS text-selection interactions, including behaviour
around the native Look Up UI, replaying Dart selection while UIKit
legitimately owned the interaction could interfere with native
selection/highlight behaviour.

The correct lesson is not "build a better replay mechanism."

The rule is:

> Do not replay state while the native platform legitimately owns the
> interaction.

Apply this lesson beyond text input whenever native focus, selection,
gestures, navigation, presentation, animation, or another
platform-managed interaction temporarily becomes authoritative.

## Phase 14 navigation stop condition

Phase 14 navigation is under architectural review.

Do NOT blindly continue Phase 14 from the last implementation state
merely because the current tests pass or because existing mechanisms
already depend on one another.

Before extending major navigation coordination machinery, audit each
mechanism and answer:

1.  What exact observable requirement does it satisfy?
2.  Is that requirement imposed by UIKit/Android?
3.  Is it required by Natively's Flutter-compatibility contract?
4.  Or does it exist because of another Natively mechanism?
5.  How does the native platform represent the lifecycle?
6.  Which mature-framework precedent, if any, materially clarifies the
    equivalent lifecycle?
7.  Who owns state at each stage?
8.  Can corrected ownership remove or simplify the mechanism?
9.  If a material uncertainty remains, what focused empirical probe would
    distinguish competing explanations?
10. Which tests encode required behaviour and which merely encode the
    current implementation?

Classify each major mechanism as:

-   **keep** --- demonstrably necessary;
-   **simplify** --- necessary problem, excessive abstraction;
-   **replace** --- real requirement, incorrect current ownership/model;
-   **remove** --- compensates for Natively-created complexity.

Existing concepts such as command queues, session epochs, route metrics,
content/preparation gating, rollback/restore, acknowledgement,
settlement, ownership transitions, and page-back guards are
implementation under review, not architectural truth.

The historical green test counts at the Phase 14 stop point
(approximately 507 Dart, 13 iOS, and 91 Android tests) are evidence of
coverage, not proof that the architecture is correct.

### Page-back guard

Empirical evidence showed that simply removing protection could permit
another pop while a blocked gesture was still active. Do not ignore that
evidence.

However, do not automatically respond by making the guard more
sophisticated.

First determine how the native platform models the lifecycle, consult only
the mature-framework precedent needed to clarify that boundary, identify
who owns the gesture at each point, and determine whether the guard expresses
a genuine platform invariant or repairs Natively-created coordination
complexity.

## Task execution process

For every non-trivial task:

1.  Read the relevant specs.
2.  Read the relevant history/stop conditions in `NATIVELY_CONTEXT.md`.
3.  Search for existing abstractions.
4.  For lifecycle/native-interaction work, perform the required
    architecture investigation and ownership analysis.
5.  If the task adds, changes, or completes a Flutter-like public API,
    perform the mandatory API-fidelity audit from `docs/API_FIDELITY.md`
    before implementation.
6.  State the module that owns the change.
7.  Write or update tests first when practical.
8.  Implement the smallest complete semantic slice.
9.  Run unit tests.
10. Run invariant/property tests if layout or reconciliation changed.
11. Run conformance tests if public semantics changed.
12. Run ABI/native integration tests if the native boundary changed.
13. Repeat the API-fidelity audit before claiming the public surface or
    phase complete; every baseline parameter/property must be
    classified.
14. Update `docs/SUPPORTED_SURFACE.md` only after tests pass.
15. Update an ADR if architecture changed.
16. Report remaining deferred and not-admitted behaviour explicitly and
    separately.

## Definition of done

A task is not done because:

-   the example compiles
-   the screenshot looks correct
-   one platform works
-   a unit test written from the implementation passes
-   the API exists
-   the AI believes the behaviour is equivalent to Flutter
-   all current tests are green

A task is done only when it satisfies `docs/DEFINITION_OF_DONE.md`,
respects the ownership model, and does not introduce unexamined
framework-created complexity.

## Tests must be independent

Expected values must not be produced by the same implementation under
test.

Bad:

``` dart
expect(actualWidth, RenderText.measureTextWidth(input));
```

when `actualWidth` also uses `RenderText.measureTextWidth`.

Prefer:

-   externally recorded conformance fixtures
-   manually reasoned invariants
-   independent native measurement results
-   Flutter oracle output for behaviour Natively claims to match
-   property tests

Different evidence answers different questions:

-   Flutter oracle tests establish intended public semantics.
-   Native tests establish UIKit/Android behaviour.
-   Focused probes answer uncertain architectural questions.
-   Natively tests protect requirements once those requirements are
    understood.

Do not mistake any one category for proof of the others.

## Comments

Comments must describe contracts or non-obvious reasoning.

Do not write comments such as:

``` text
Exactly matches Flutter.
```

unless a linked conformance test proves the claim.

## Public API policy

A public API must be one of:

-   `supported`
-   `experimental`
-   `unsupported`

The authoritative status is recorded in `docs/SUPPORTED_SURFACE.md`.

Every admitted public API must define its behavior on supported platforms and
runtime versions, including versions where the preferred native API is absent.
That behavior may be a validated native fallback or an explicitly documented
and tested no-op. A documented no-op is a supported compatibility behavior, not
an implementation omission or grounds for an automatic exception.

Do not throw solely because the current OS lacks a newer native API. Document
the availability boundary, what falls back or has no effect, and any resulting
content or functional limitation. Provide capability information when callers
need to choose an alternative. Tests must cover the declared behavior on both
sides of the availability boundary.

No-op behavior must be intentional and part of the API contract; agents must
not invent it to hide missing implementation. In particular, do not silently
drop actions, security guarantees or essential functionality. Invalid arguments,
unsupported requests outside the declared compatibility contract and broken
framework invariants must still fail clearly during development.

Before classifying a feature as unsupported because a preferred API is absent,
apply the framework-wide native-alternative assessment in
[`docs/COMPATIBILITY.md`](docs/COMPATIBILITY.md#native-alternatives-across-platforms-and-runtime-versions)
and the admission rules in `docs/PLATFORM_CAPABILITIES.md` (ADR-0006 amendment).
Prefer validated native fallbacks preserving essential semantics and ownership;
an availability annotation alone is not sufficient. This does not authorize
custom rendering, interaction emulation or unapproved architecture changes.
The assessment must consider documented no-op behavior as well as native
fallbacks; it must not default to rejecting older runtimes. Record the selected
behavior in `docs/SUPPORTED_SURFACE.md` and the relevant API documentation.

## Simulator and emulator creation

Agents MUST obtain the owner's explicit approval before creating any new
simulator or emulator, including temporary devices, clones, Android AVDs,
and devices created automatically by test tooling.

Authorization to implement a feature or run tests does not authorize device
creation. Reuse existing approved devices. Configure test tooling to avoid
automatic device creation or cloning; if a new device is necessary, explain
why and request approval before proceeding with that creation.

## Instrumentation and measurement cleanup

Instruments traces, device screenshots/recordings, crash or memory dumps
and similar measurement artifacts are large. A single Instruments trace can
exceed several gigabytes. Agents MUST clean up after instrumentation:

-   Check free disk space before starting a recording or a batch of
    recordings, and stop rather than start one when space is low.
-   Export only the tables or summaries the task needs, then delete each
    raw trace (`.trace`, `.xcresult`, `.hprof`, screen recordings and
    similar) as soon as its numbers are recorded. Never let traces
    accumulate across runs.
-   `xctrace`/Instruments also leaves a raw `instruments*.ktrace` copy of
    every recording (often more than 10 GB) in the system temporary
    directory (`$TMPDIR`), separate from the `--output` trace. Deleting the
    `.trace` does not remove it. Delete these after each recording once no
    `xctrace` process is running, and confirm free space recovered.
-   Keep measurement artifacts in the session's scratch or temporary
    directory, never in the repository, unless the owner asks for specific
    evidence to be retained; retained evidence must be the compact export,
    not the raw trace.
-   Remove disposable build products created only for measurement (for
    example, probe-only builds or test-driver projects) when the
    measurement work ends, and report what was removed.
-   Before handing the device to the owner, or starting a recording the
    owner will drive, confirm that no earlier measurement, launch or UI-test
    loop is still running against that device. Never run two measurement
    sessions against the same device at once.
-   If an interrupted run leaves a partial trace behind, delete it before
    continuing.

## Cross-chat communication

Agents MUST obtain the owner's explicit approval before sending prompts,
instructions, task context, handoffs, or coordination messages to another chat,
thread, or conversation, including through automated tools or delegated agents.

Authorization to work on a task, review another chat, or assess whether tasks
can run concurrently does not authorize sending messages between chats.
Coordination to avoid shared-file or device conflicts also requires approval.
Approval applies only to the recipients and purpose explicitly authorized;
do not infer blanket permission for further cross-chat communication.

Without that approval, keep the work and discussion in the current chat.
Provide any proposed follow-up prompt here for the owner to deliver themselves.

## Scope control

Prefer one complete vertical slice over ten partial APIs.

For example, implementing `Text` completely is better than adding
`Text`, `RichText`, `SelectableText`, `EditableText`, and `TextField`
with approximate semantics.

For architecture work, prefer one correctly understood ownership
boundary over several layers of compensating coordination machinery.

## Clean-room rule

Natively may study:

-   public standards
-   official Dart and Flutter documentation
-   open-source software under compatible licences
-   observable behaviour
-   public API documentation

Natively must not copy proprietary source or implementation details
obtained through unauthorised reverse engineering.

When in doubt, stop and document the uncertainty.

Studying mature frameworks means studying legally available
documentation, compatible open-source implementations, public APIs, and
observable behaviour. It does not weaken this clean-room rule.

## Additional required specifications

Read these whenever the task touches the relevant domain:

-   `docs/RUNTIME_LIFECYCLE.md` for events, scheduling, reentrancy,
    reload/restart
-   `docs/PLATFORM_CAPABILITIES.md` before introducing a public UI
    capability
-   `docs/TEXT_INPUT.md` before text editing/focus/IME work
-   `docs/ANIMATIONS.md` before animation work
-   `docs/COMPATIBILITY_BASELINE.md` before Flutter conformance work
-   `docs/LICENSE_DECISION.md` before publishing/licensing/contribution
    setup

## API fidelity rules

Read `docs/API_FIDELITY.md` before adding or documenting any
Flutter-like public API.

If compatibility is claimed, verify the actual API against the pinned
Flutter baseline.

For every Flutter-like class or constructor touched by a task, audit the
complete pinned-baseline public surface rather than only the parameters
requested in the prompt. Every constructor parameter and relevant public
property must be recorded as one of:

-   **admitted now** --- implemented with a verified native/platform
    mapping,
-   **deferred** --- a concrete native implementation path exists but
    belongs to an explicitly named later subsystem/phase, or
-   **not admitted** --- no approved native mapping exists, or matching
    Flutter semantics would require Natively-owned emulation/custom
    rendering or interaction.

A phase must not be marked complete while unaudited Flutter parameters
remain. Missing from Natively is never evidence by itself that a Flutter
API is unsupported.

Never invent Flutter-looking convenience parameters from memory.

Never use architectural pseudocode as evidence of the desired public
Dart API.

For compatibility-sensitive tasks, the final task report must state:

``` text
Flutter API verified:
Flutter baseline:
Intentional deviations:
```

## Research document authority

Documents under `docs/research/` are informational background only.

They may explain history, alternatives, and reasoning, but they are not
normative.

`NATIVELY_CONTEXT.md` is also historical/architectural context rather
than a substitute for accepted normative specifications. It is required
reading because it records lessons and stop conditions that must inform
investigation.

If research or historical context conflicts with:

1.  `AGENTS.md`
2.  `ARCHITECTURE.md`
3.  an accepted ADR
4.  a normative domain specification under `docs/`

the higher-authority document wins.

Do not implement exploratory research ideas merely because they appear
in a research report or historical context document.

## Human-readable source formatting

Code must be formatted for human scanning, not merely formatter validity.

Use vertical whitespace to separate semantically distinct groups within classes and
functions.

For Dart classes, prefer grouping such as:

- constructor(s)
- immutable/public fields
- private backing state
- computed/public getters
- related state/query helpers
- lifecycle or mutation methods
- larger behavioral methods

Leave one blank line between semantic groups.

Do not place long runs of unrelated fields, getters, state variables, and methods
directly adjacent merely because `dart format` permits it.

Within large methods, use blank lines to separate logical stages of the algorithm,
for example:

1. establish inputs/state
2. compute retained/removed entries
3. build mutations
4. validate
5. return/commit

Avoid excessive blank lines: whitespace must communicate structure.

`dart format` is the mechanical baseline, not the full readability standard.
After formatting, review source visually and preserve meaningful single blank lines
between semantic sections.

When editing existing code, match or improve its surrounding visual organization
rather than compressing declarations together.

### Required widget-tree formatting

These rules apply to widget composition created or modified in framework code,
examples and tests. They are requirements, not optional style preferences:

- Use a block-bodied `build()` with an explicit `return` for a multiline widget
  tree. Do not use `=>` for a deeply nested or multiline tree. Simple one-line
  expressions may remain compact.
- Leave one blank line between sibling widget entries in a multiline `children`
  list, including spacer widgets such as `SizedBox`.
- Separate scalar/configuration properties from nested composition properties
  (`child`, `children`, `body`, `appBar`, and similar slots) with one blank line.
  Separate distinct multiline composition slots with one blank line as well.
- Leave one blank line between a multiline callback and the following widget
  property. Inside callbacks, separate distinct logical steps, such as creating
  a controller and initiating navigation, with one blank line.
- Keep related short configuration properties together. Do not insert blank
  lines after opening delimiters, before closing delimiters, or between every
  scalar argument. Use a single blank line, never repeated blank lines.
- Put reusable widget components in their own appropriately named files within
  the owning feature/layer. Use dedicated widget classes, not widget-returning
  helper methods. Small private components used only by one screen may remain
  alongside that screen when they are not independently reusable.
- Run `dart format`, then visually inspect the resulting widget trees against
  these rules. Formatter success alone does not satisfy the readability check.
  Preserve meaningful spacing without disabling formatting.

Avoid this packed composition:

```dart
Widget build(BuildContext context) => Scaffold(
  appBar: const AppBar(title: Text('Local chat lab')),
  body: Padding(
    padding: const EdgeInsets.all(20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Garden plans'),
        const SizedBox(height: 12),
        TextButton(
          onPressed: () {
            final controller = createConversation();
            openConversation(context, controller);
          },
          child: const Text('Open garden chat'),
        ),
      ],
    ),
  ),
);
```

Use explicit structure and spacing instead (application helpers are illustrative):

```dart
Widget build(BuildContext context) {
  return Scaffold(
    appBar: const AppBar(title: Text('Local chat lab')),

    body: Padding(
      padding: const EdgeInsets.all(20),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          const Text('Garden plans'),

          const SizedBox(height: 12),

          TextButton(
            onPressed: () {
              final controller = createConversation();

              openConversation(context, controller);
            },

            child: const Text('Open garden chat'),
          ),
        ],
      ),
    ),
  );
}
```

Apply this to the task's changed composition only; it does not authorize a
repository-wide formatting or file-extraction sweep.

### Widget-class composition

Whenever creating or modifying widget composition in framework code, examples,
tests or approved refactoring, agents MUST implement extracted widget subtrees
as dedicated widget classes, not functions or methods returning widgets. This
includes extracted reusable or semantically distinct subtrees.

Prefer private `StatelessWidget` classes. Use `StatefulWidget` when the extracted
component genuinely owns mutable state. Keep each component's responsibility
clear, pass dependencies through its constructor rather than capturing parent-local
state, and prefer `const` constructors wherever possible.

Extraction MUST preserve keys and existing reconciliation behaviour, including
compatible State and native identity. Keep composition readable and follow the
source-formatting conventions above. Simple inline widget expressions do not
require extraction or additional classes.

Normal framework-required `build()` methods remain permitted. Builder callbacks
required by framework APIs also remain permitted, but MUST NOT be used as a
workaround for avoiding dedicated widget classes.

Migrate existing widget-returning helpers only when directly relevant to an
approved implementation or refactoring task. Do not automatically refactor the
repository to enforce this convention.

## Repository tooling language policy

Do not add or retain Python scripts in this repository, including probes, evidence
helpers, and scripts disguised as `.py.txt` files. Use existing Dart tooling or
appropriate native/shell tooling instead. Retain compact evidence without adding
Python dependencies or Python-based reproduction requirements.
