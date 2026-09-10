# Plugin System

## Goal

Allow third-party packages to extend Natively without granting them unrestricted access to framework internals.

## Principles

- plugin contracts are versioned
- plugins use public extension points
- plugins do not patch the reconciler
- plugins do not import internal package paths
- plugin native code communicates through defined provider/ABI contracts
- plugin lifecycle is explicit
- plugin memory and threading rules match the core ABI

## Plugin shape

A plugin may contain:

```text
Dart API
    |
    v
platform-neutral plugin descriptor
    |
    v
plugin mutation/event contract
    |
    +----------------------+
    |                      |
    v                      v
iOS provider          Android provider
```

## Native widget plugin

A plugin that introduces a native control must define:

- stable plugin type ID or namespaced identifier
- public Dart widget/API
- native logical properties
- event contract
- measurement contract if intrinsic sizing is required
- iOS provider
- Android provider
- integration tests

## Namespacing

Plugin-defined native types and property IDs must not collide with core IDs.

Use an explicit namespace allocation scheme.

## iOS loading

The implementation may use statically linked provider registration or C-exported registration entry points.

Do not expose Swift ABI directly as the cross-language contract.

## Android loading

Android plugins may require:

- a native `.so`
- JNI registration
- Kotlin/Java provider code

The loading sequence must be deterministic and version checked.

## No layout bypass

A plugin may provide intrinsic measurement for its native leaf.

It may not take ownership of ancestor structural layout.

## Compatibility

Every plugin declares:

- minimum Natively API version
- minimum ABI version
- supported platforms

## Security

Plugins are trusted native code from the application's perspective.

Natively should still validate mutation/property schemas at the framework boundary where practical.
