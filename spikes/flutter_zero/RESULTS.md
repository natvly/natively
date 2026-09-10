# Flutter Zero Spike Results

**Status:** NOT RUN

**Gate:** BLOCKED UNTIL COMPLETED

## Revisions

```text
Flutter Zero revision:
Flutter tooling revision:
Dart SDK:
Date tested:
Tester:
```

## Environment

```text
macOS:
Xcode:
iOS simulator:
iOS physical device:
Android SDK:
NDK:
JDK:
Android emulator:
Android physical device:
```

## Results

| Capability | iOS | Android | Notes |
|---|---|---|---|
| Debug build | not run | not run | |
| Release build | not run | not run | |
| Launch | not run | not run | |
| Dart -> native FFI | not run | not run | |
| Native -> Dart callback | not run | not run | |
| UI-thread behaviour | not run | not run | |
| Hot reload | not run | not run | |
| Hot restart | not run | not run | |
| Native host reset | not run | not run | |

## Threading observations

Record actual thread names/IDs and observations.

## Reentrancy observations

Record what happens during:

```text
native event
  -> Dart callback
    -> immediate native call
```

Do not infer framework policy from this result alone. Framework policy is specified in `docs/RUNTIME_LIFECYCLE.md`.

## Problems found

None yet.

## Accepted limitations

None yet.

## Decision

```text
GATE: NOT EVALUATED
```

Valid final values:

```text
GATE: PASSED
GATE: PASSED WITH ACCEPTED LIMITATIONS
GATE: FAILED
```

If limitations affect architecture, reference an ADR.
