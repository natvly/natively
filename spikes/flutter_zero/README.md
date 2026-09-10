# Flutter Zero Feasibility Spike

## Purpose

This spike is the **mandatory first engineering task in Natively**.

No production Natively framework implementation may begin until this spike has been completed and its acceptance criteria have passed or an architecture decision explicitly replaces Flutter Zero.

The spike exists to prove that Flutter Zero can serve as Natively's runtime, build, debug, hot-reload, hot-restart, and platform-integration substrate before Natively is built on top of it.

## Scope

Build the smallest possible experimental application inside this directory.

The spike must NOT implement the Natively framework.

It may contain only enough temporary code to prove the substrate.

Conceptual test application:

```text
Flutter Zero app
    |
    v
Dart main()
    |
    v
small temporary FFI binding
    |
    +-----------------------+
    |                       |
    v                       v
iOS host                Android host
UILabel/UIButton        TextView/Button
```

The spike should verify the following independently:

```text
Dart executes
Dart -> native synchronous FFI
native -> Dart UI event callback
debug build
release build
hot reload
hot restart
iOS simulator
iOS physical device when available
Android emulator
Android physical device when available
```

## Important rule

Do not use this spike as the future architecture.

Temporary proof code may be intentionally small and disposable.

After the spike, production implementation must follow:

- `ARCHITECTURE.md`
- `docs/MODULE_BOUNDARIES.md`
- `docs/FFI_ABI.md`
- `docs/RUNTIME_LIFECYCLE.md`

## Required experiment

Create a native screen with:

- one native text control
- one native button

Initial state:

```text
Counter: 0
[Increment]
```

Button event:

```text
native button tap
    |
    v
native -> Dart callback
    |
    v
Dart counter increments
    |
    v
Dart -> native FFI
    |
    v
native text becomes "Counter: 1"
```

The purpose is not UI quality. It is proving bidirectional synchronous interop and lifecycle/tooling behaviour.

## Hot reload experiment

Change a Dart-only value or function body while the application is running.

Verify:

- reload completes through the Flutter Zero/Flutter tooling flow
- Dart execution continues
- existing native host process remains alive
- the updated Dart code can affect the native UI
- application state behaves according to the reload experiment being performed

Record exactly what is preserved.

## Hot restart experiment

Trigger hot restart.

Verify:

- Dart application state is reset
- a native host reset hook can be invoked
- old callback registrations can be cleared
- stale native node/object registrations do not survive unintentionally
- the application bootstraps again cleanly

Flutter Zero currently contains hot-restart-related runtime work, but Natively must prove the exact lifecycle it can rely on rather than assume it.

## Threading experiment

Record:

- thread used for Dart execution
- thread used for native UI calls
- thread used for native -> Dart UI callbacks
- whether synchronous native -> Dart -> native reentrancy is possible
- whether the host requires explicit scheduling to avoid nested commits

Flutter Zero currently documents that Dart runs on the platform thread. The spike must verify the behaviour of the pinned revision used by Natively.

## Build matrix

At minimum:

| Platform | Debug | Release | Hot reload | Hot restart | FFI | Native -> Dart |
|---|---:|---:|---:|---:|---:|---:|
| iOS simulator | required | required where supported | required | required | required | required |
| iOS device | target | target | target | target | target | target |
| Android emulator | required | required | required | required | required | required |
| Android device | target | target | target | target | target | target |

If physical devices are unavailable during the first pass, record that explicitly rather than marking them passed.

## Failure policy

If a required capability fails:

1. document the exact failure
2. identify whether it is:
   - Flutter Zero limitation
   - tooling configuration
   - platform setup
   - incorrect experiment
3. do not patch Natively architecture to hide the problem
4. create an ADR if the runtime strategy needs to change

## Exit gate

Production framework code may begin only when `RESULTS.md` states one of:

```text
GATE: PASSED
```

or:

```text
GATE: PASSED WITH ACCEPTED LIMITATIONS
ADR: <link>
```

`GATE: FAILED` blocks framework implementation.
