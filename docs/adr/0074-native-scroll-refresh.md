# ADR-0074: Native pull-to-refresh on an ordinary scroll

**Status:** Bounded native slice and managed Android dependency approved
3 December 2026. Public admission follows the pinned and native verification.
See the [mapping audit and cancellation data](../tasks/remaining_public_apis_2026-12-02/refresh-indicator-decision.md).

## Attached scroll and native ownership

Associate one direct, forward vertical ordinary `SingleChildScrollView` or
`ListView`. The retained scroll remains the native scroll owner. On iOS a
transparent viewport node attaches `UIRefreshControl` to that exact
`UIScrollView`. Android uses a stock AndroidX `SwipeRefreshLayout` over that
same native scroll instance. The viewport forwards its sole child's layout.
The Android stock container lays out its one child at the same local origin
and size Dart supplied. Preserve current scroll IDs, geometry, content and
offset through compatible updates.

On Android this slice uses direct stock interception with the ordinary
non-nested scroll. The stock scroll-up test reads that child's actual offset.
The API 24 probe established that nested release and nested cancellation can
both activate AndroidX 1.2.0. Direct interception activates on release and
drops cancellation. Collapsing AppBar and Material sheet associations keep
their established nested behavior. Refresh is unavailable on such deferred
placements in this slice. Keep grouped-table owners and reversed or horizontal
scrolls outside the initial attachment.

UIKit and AndroidX own thresholds, drag, cancellation, indicator layout and
animation. Natively owns the association and event and property projection.
Dart owns the asynchronous `onRefresh` operation. Multiple starts for the
same active attachment share one pending operation. On settlement the native
presentation ends, including on errors. A completion from a superseded
attachment cannot affect its replacement. Disposing an attachment detaches
its native presentation while giving any caller its original Future outcome.

An optional attached `RefreshController` starts the same operation through
an existing native menu or button, including direct accessibility activation.
It is a Natively extension for the top refresh presentation. The controller
does not insert a visible or accessible action by itself. Progress and
programmatic visibility remain attached to the existing scroll.

## Capability and transport

Reserve the optional symbol `natively_<platform>_refresh_indicator_abi_version()`
with capability 1. This changes neither the overall mutation protocol version
nor the measurement protocol. Use the `NativeRefreshIndicator` node with
exactly one direct native scroll child. `refreshing` is a Boolean property.
It starts or ends the stock indicator programmatically. `refreshRequested`
is an empty-payload terminal native activation. The usual native observation
path adopts `refreshing=true` before running the Dart callback. This lets a
quick completion produce the necessary end even if Dart never committed a
separate active frame. Compatible updates carry the same attached node and
avoid introducing any per-gesture samples or offsets to Dart.

AndroidX SwipeRefreshLayout 1.2.0 is pinned by the SDK Gradle dependency
script. The managed Counter template includes that script and the normal
Kotlin host compiles its refresh viewport with the stock AndroidX type.
The current CLI distributes matching Dart, native and platform integration
sources together under ADR-0010. Project generation relocates the Gradle
reference into the vendored SDK. A previously generated project remains on
its existing snapshot until an explicit framework and platform integration
upgrade. An earlier host binary without the optional symbol reports
capability 0. Capability measures the binary independently of Android API level.

## Required verification

Exercise matched stock pulls, canceled and short pulls, ordinary scrolling,
programmatic activation through an accessible native action and an in-flight
disposal. Test fast and failed Futures, duplicate triggers, replacement of
the associated scroll and unchanged ordinary nested behavior. Build and run
a generated debug and minified release app with capability 1 and verify
the supported source snapshot upgrade of an earlier generated app. Verify
actual iOS and Android runtimes and record the supported placement boundary.
